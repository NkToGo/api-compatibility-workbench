#!/bin/sh
# Check Linux installation permissions as the account that runs the workbench.
set -eu

fail() {
    printf 'NOT_READY %s\n' "$1" >&2
    exit 1
}

physical_path() {
    case $1 in
        *'
'*) return 1 ;;
        /*) ;;
        *) return 1 ;;
    esac
    normalized=$(realpath -ms -- "$1" 2>/dev/null) || return 1
    physical=$(realpath -e -- "$normalized" 2>/dev/null) || return 1
    [ "$normalized" = "$physical" ] || return 1
    printf '%s\n' "$physical"
}

check_parents() {
    parent=$1
    prefix=$2
    while [ "$parent" != / ]; do
        parent=${parent%/*}
        parent=${parent:-/}
        metadata=$(stat -c '%u:%a' -- "$parent" 2>/dev/null) || fail "${prefix}ANCESTOR_METADATA_UNAVAILABLE"
        owner=${metadata%%:*}
        mode=${metadata#*:}
        [ "$owner" = 0 ] || [ "$owner" = "$uid" ] || fail "${prefix}ANCESTOR_OWNER_MISMATCH"
        case $mode in
            ''|*[!0-7]*) fail "${prefix}ANCESTOR_METADATA_UNAVAILABLE" ;;
        esac
        [ "$((0$mode & 022))" -eq 0 ] || fail "${prefix}ANCESTOR_WRITABLE"
    done
}

check_key=no
case $# in
    0) ;;
    1) [ "$1" = --github-app-key ] || fail INVALID_ARGUMENT; check_key=yes ;;
    *) fail INVALID_ARGUMENT ;;
esac

uid=$(id -u 2>/dev/null) || fail IDENTITY_UNAVAILABLE
case $uid in
    ''|*[!0-9]*) fail IDENTITY_UNAVAILABLE ;;
    0) fail PRIVILEGED_IDENTITY ;;
esac

state=$(physical_path "${WORKBENCH_INSTALLATION_STATE_DIRECTORY-}") || fail INVALID_STATE_PATH
[ "$state" != / ] && [ -d "$state" ] || fail INVALID_STATE_PATH

script=$(realpath -e -- "$0" 2>/dev/null) || fail CHECKOUT_UNAVAILABLE
scripts=${script%/*}
checkout=${scripts%/*}
case $state in
    "$checkout"|"$checkout"/*) fail STATE_OVERLAPS_CHECKOUT ;;
esac
case $checkout in
    "$state"/*) fail STATE_OVERLAPS_CHECKOUT ;;
esac

# The effective group class must be empty at the state root.
metadata=$(stat -c '%u:%a' -- "$state" 2>/dev/null) || fail STATE_METADATA_UNAVAILABLE
[ "${metadata%%:*}" = "$uid" ] || fail STATE_OWNER_MISMATCH
[ "${metadata#*:}" = 700 ] || fail STATE_MODE_NOT_0700
[ -r "$state" ] && [ -w "$state" ] && [ -x "$state" ] || fail STATE_ACCESS_DENIED
check_parents "$state" ''

if [ "$check_key" = yes ]; then
    key=$(physical_path "${WORKBENCH_GITHUB_APP_PRIVATE_KEY_FILE-}") || fail INVALID_KEY_PATH
    [ -f "$key" ] || fail INVALID_KEY_PATH
    case $key in
        "$checkout"/*|"$state"/*) fail KEY_OVERLAPS_CHECKOUT_OR_STATE ;;
    esac

    metadata=$(stat -c '%u:%a:%h' -- "$key" 2>/dev/null) || fail KEY_METADATA_UNAVAILABLE
    [ "${metadata%%:*}" = "$uid" ] || fail KEY_OWNER_MISMATCH
    permissions=${metadata#*:}
    case ${permissions%:*} in
        400|600) ;;
        *) fail KEY_MODE_NOT_PRIVATE ;;
    esac
    [ "${permissions##*:}" = 1 ] || fail KEY_HAS_HARD_LINKS
    [ -r "$key" ] || fail KEY_ACCESS_DENIED
    check_parents "$key" KEY_
fi

printf '%s\n' READY
