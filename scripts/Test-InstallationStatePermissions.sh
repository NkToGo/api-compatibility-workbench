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

expect_rejection() {
    expected=$3
    if result=$(check_as "$1" "$2" 2>&1); then fail "Expected $expected"; else status=$?; fi
    [ "$status" = 1 ] && [ "$result" = "NOT_READY $expected" ] || fail "Wrong response for $expected"
}

[ "$(check_as "$alpha_uid" "$alpha")" = READY ] || fail 'Alpha state preflight.'
[ "$(check_as "$alpha_uid" "$alpha/")" = READY ] || fail 'Equivalent absolute path.'
[ "$(check_as "$beta_uid" "$beta")" = READY ] || fail 'Beta state preflight.'
expect_rejection "$alpha_uid" "$beta" STATE_OWNER_MISMATCH
expect_rejection "$beta_uid" "$alpha" STATE_OWNER_MISMATCH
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
expect_rejection "$alpha_uid" "$alpha" STATE_MODE_NOT_0700
chmod 0700 "$alpha"
chmod 0775 "$sandbox"
expect_rejection "$alpha_uid" "$alpha" ANCESTOR_WRITABLE
chmod 0755 "$sandbox"

install -d -m 0755 "$sandbox/foreign"
install -d -m 0700 "$sandbox/foreign/state"
chown "+$beta_uid:+$beta_uid" "$sandbox/foreign"
chown "+$alpha_uid:+$alpha_uid" "$sandbox/foreign/state"
expect_rejection "$alpha_uid" "$sandbox/foreign/state" ANCESTOR_OWNER_MISMATCH

ln -s "$alpha" "$sandbox/alias"
expect_rejection "$alpha_uid" "$sandbox/alias" INVALID_STATE_PATH
as_account "$alpha_uid" install -d -m 0700 "$alpha/nested"
expect_rejection "$alpha_uid" "$sandbox/alias/nested" INVALID_STATE_PATH
expect_rejection "$alpha_uid" '' INVALID_STATE_PATH
expect_rejection "$alpha_uid" local-state INVALID_STATE_PATH
expect_rejection "$alpha_uid" "$sandbox/missing" INVALID_STATE_PATH
install -d -m 0700 "$checkout/state"
chown "+$alpha_uid:+$alpha_uid" "$checkout/state"
expect_rejection "$alpha_uid" "$checkout/state" STATE_OVERLAPS_CHECKOUT
expect_rejection "$alpha_uid" "$sandbox" STATE_OVERLAPS_CHECKOUT
if result=$(WORKBENCH_INSTALLATION_STATE_DIRECTORY="$alpha" sh "$checker" 2>&1); then
    fail 'Root preflight succeeded.'
fi
[ "$result" = 'NOT_READY PRIVILEGED_IDENTITY' ] || fail 'Wrong response for privileged identity.'

printf '%s\n' 'Linux installation preflight and two-account filesystem separation verified.'
