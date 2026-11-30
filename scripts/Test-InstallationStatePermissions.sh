#!/bin/sh
# Use transient numeric identities and synthetic records on a Linux filesystem.
set -eu

fail() { printf 'FAIL %s\n' "$1" >&2; exit 1; }

[ "$(id -u)" = 0 ] || fail 'The test requires an administrator to launch temporary unprivileged processes.'
scripts=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd -P)
sandbox=$(mktemp -d /run/acw-installation-check.XXXXXXXXXX)
case $sandbox in
    /run/acw-installation-check.??????????) ;;
    *) fail 'Unexpected temporary directory.' ;;
esac
trap 'rm -rf -- "$sandbox"' EXIT
trap 'exit 1' HUP INT TERM
chmod 0755 "$sandbox"

alpha_uid=62101
beta_uid=62102
alpha=$sandbox/alpha
beta=$sandbox/beta
checkout=$sandbox/checkout
checker=$checkout/scripts/Check-InstallationStatePermissions.sh
install -d -m 0755 "$checkout/scripts"
install -m 0644 "$scripts/Check-InstallationStatePermissions.sh" "$checker"
install -d -m 0700 "$alpha" "$beta"
chown "+$alpha_uid:+$alpha_uid" "$alpha"
chown "+$beta_uid:+$beta_uid" "$beta"

as_account() {
    account=$1
    shift
    setpriv --reuid "$account" --regid "$account" --clear-groups \
        --inh-caps=-all --ambient-caps=-all --bounding-set=-all --no-new-privs \
        env -i PATH=/usr/bin:/bin LC_ALL=C "$@"
}

check_as() {
    as_account "$1" WORKBENCH_INSTALLATION_STATE_DIRECTORY="$2" sh "$checker"
}

check_app_as() {
    as_account "$1" WORKBENCH_INSTALLATION_STATE_DIRECTORY="$2" \
        WORKBENCH_GITHUB_APP_PRIVATE_KEY_FILE="$3" sh "$checker" --github-app-key
}

expect_rejection() {
    expected=$1
    shift
    if result=$("$@" 2>&1); then fail "Expected $expected"; else status=$?; fi
    [ "$status" = 1 ] && [ "$result" = "NOT_READY $expected" ] || fail "Wrong response for $expected"
}

[ "$(check_as "$alpha_uid" "$alpha")" = READY ] || fail 'Alpha state preflight.'
[ "$(check_as "$alpha_uid" "$alpha/")" = READY ] || fail 'Equivalent absolute path.'
[ "$(check_as "$beta_uid" "$beta")" = READY ] || fail 'Beta state preflight.'
expect_rejection STATE_OWNER_MISMATCH check_as "$alpha_uid" "$beta"
expect_rejection STATE_OWNER_MISMATCH check_as "$beta_uid" "$alpha"
for fixture in "$alpha_uid:$alpha" "$beta_uid:$beta"; do
    as_account "${fixture%%:*}" sh -eu -c 'printf synthetic > "$1/record"; test "$(cat "$1/record")" = synthetic' sh "${fixture#*:}"
done
for other in "$alpha_uid:$beta" "$beta_uid:$alpha"; do
    identity=${other%%:*}
    directory=${other#*:}
    if as_account "$identity" cat "$directory/record" >/dev/null 2>&1; then fail 'Cross-account read succeeded.'; fi
    if as_account "$identity" touch "$directory/other-record" >/dev/null 2>&1; then fail 'Cross-account write succeeded.'; fi
done

chmod 0750 "$alpha"
expect_rejection STATE_MODE_NOT_0700 check_as "$alpha_uid" "$alpha"
chmod 0700 "$alpha"
chmod 0775 "$sandbox"
expect_rejection ANCESTOR_WRITABLE check_as "$alpha_uid" "$alpha"
chmod 0755 "$sandbox"

install -d -m 0755 "$sandbox/foreign"
install -d -m 0700 "$sandbox/foreign/state"
chown "+$beta_uid:+$beta_uid" "$sandbox/foreign"
chown "+$alpha_uid:+$alpha_uid" "$sandbox/foreign/state"
expect_rejection ANCESTOR_OWNER_MISMATCH check_as "$alpha_uid" "$sandbox/foreign/state"

ln -s "$alpha" "$sandbox/alias"
expect_rejection INVALID_STATE_PATH check_as "$alpha_uid" "$sandbox/alias"
as_account "$alpha_uid" install -d -m 0700 "$alpha/nested"
expect_rejection INVALID_STATE_PATH check_as "$alpha_uid" "$sandbox/alias/nested"
expect_rejection INVALID_STATE_PATH check_as "$alpha_uid" ''
expect_rejection INVALID_STATE_PATH check_as "$alpha_uid" local-state
expect_rejection INVALID_STATE_PATH check_as "$alpha_uid" "$sandbox/missing"
install -d -m 0700 "$checkout/state"
chown "+$alpha_uid:+$alpha_uid" "$checkout/state"
expect_rejection STATE_OVERLAPS_CHECKOUT check_as "$alpha_uid" "$checkout/state"
expect_rejection STATE_OVERLAPS_CHECKOUT check_as "$alpha_uid" "$sandbox"
if result=$(WORKBENCH_INSTALLATION_STATE_DIRECTORY="$alpha" sh "$checker" 2>&1); then
    fail 'Root preflight succeeded.'
fi
[ "$result" = 'NOT_READY PRIVILEGED_IDENTITY' ] || fail 'Wrong response for privileged identity.'

credentials=$sandbox/credentials
install -d -m 0755 "$credentials"
alpha_key="$credentials/alpha app.pem"
beta_key=$credentials/beta.pem
printf '%s\n' synthetic > "$alpha_key"
printf '%s\n' synthetic > "$beta_key"
chown "+$alpha_uid:+$alpha_uid" "$alpha_key"
chown "+$beta_uid:+$beta_uid" "$beta_key"
chmod 0400 "$alpha_key"
chmod 0600 "$beta_key"

[ "$(check_app_as "$alpha_uid" "$alpha" "$alpha_key")" = READY ] || fail 'Alpha key preflight.'
[ "$(check_app_as "$beta_uid" "$beta" "$beta_key")" = READY ] || fail 'Beta key preflight.'
[ "$(as_account "$alpha_uid" WORKBENCH_INSTALLATION_STATE_DIRECTORY="$alpha" \
    WORKBENCH_GITHUB_APP_PRIVATE_KEY_FILE="$sandbox/missing" sh "$checker")" = READY ] || fail 'State-only preflight.'
expect_rejection INVALID_ARGUMENT as_account "$alpha_uid" sh "$checker" --unknown
expect_rejection KEY_OWNER_MISMATCH check_app_as "$alpha_uid" "$alpha" "$beta_key"
expect_rejection KEY_OWNER_MISMATCH check_app_as "$beta_uid" "$beta" "$alpha_key"
for other in "$alpha_uid:$beta_key" "$beta_uid:$alpha_key"; do
    identity=${other%%:*}
    file=${other#*:}
    if as_account "$identity" cat "$file" >/dev/null 2>&1; then fail 'Cross-account key read succeeded.'; fi
    if as_account "$identity" sh -c 'printf changed >> "$1"' sh "$file" 2>/dev/null; then
        fail 'Cross-account key write succeeded.'
    fi
done
[ "$(as_account "$alpha_uid" cat "$alpha_key")" = synthetic ] || fail 'Alpha key contents changed.'
[ "$(as_account "$beta_uid" cat "$beta_key")" = synthetic ] || fail 'Beta key contents changed.'

chmod 0644 "$alpha_key"
expect_rejection KEY_MODE_NOT_PRIVATE check_app_as "$alpha_uid" "$alpha" "$alpha_key"
chmod 0400 "$alpha_key"
chmod 0775 "$credentials"
expect_rejection KEY_ANCESTOR_WRITABLE check_app_as "$alpha_uid" "$alpha" "$alpha_key"
chmod 0755 "$credentials"
ln "$alpha_key" "$credentials/additional-link"
expect_rejection KEY_HAS_HARD_LINKS check_app_as "$alpha_uid" "$alpha" "$alpha_key"
rm -- "$credentials/additional-link"
ln -s "$alpha_key" "$credentials/key-link"
ln -s "$credentials" "$sandbox/credentials-link"
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" "$credentials/key-link"
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" "$sandbox/credentials-link/alpha app.pem"
mkfifo "$credentials/special-file"
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" "$credentials/special-file"
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" "$credentials"
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" ''
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" local.pem
expect_rejection INVALID_KEY_PATH check_app_as "$alpha_uid" "$alpha" "$credentials/missing"

for misplaced in "$alpha/app.pem" "$checkout/app.pem" "$sandbox/foreign/state/app.pem"; do
    install -m 0400 "$alpha_key" "$misplaced"
    chown "+$alpha_uid:+$alpha_uid" "$misplaced"
done
expect_rejection KEY_OVERLAPS_CHECKOUT_OR_STATE check_app_as "$alpha_uid" "$alpha" "$alpha/app.pem"
expect_rejection KEY_OVERLAPS_CHECKOUT_OR_STATE check_app_as "$alpha_uid" "$alpha" "$checkout/app.pem"
expect_rejection KEY_ANCESTOR_OWNER_MISMATCH check_app_as "$alpha_uid" "$alpha" "$sandbox/foreign/state/app.pem"

printf '%s\n' 'Linux state and GitHub App key permissions verified under two unprivileged identities.'
