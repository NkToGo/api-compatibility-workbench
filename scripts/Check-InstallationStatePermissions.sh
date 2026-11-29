#!/bin/sh
# Check the Linux state directory as the account that runs the workbench.
set -eu

fail() {
    printf 'NOT_READY %s\n' "$1" >&2
    exit 1
}

uid=$(id -u 2>/dev/null) || fail IDENTITY_UNAVAILABLE
case $uid in
    ''|*[!0-9]*) fail IDENTITY_UNAVAILABLE ;;
    0) fail PRIVILEGED_IDENTITY ;;
esac

configured=${WORKBENCH_INSTALLATION_STATE_DIRECTORY-}
case $configured in
    *'
'*) fail INVALID_STATE_PATH ;;
    /*) ;;
    *) fail INVALID_STATE_PATH ;;
esac
state=$(realpath -ms -- "$configured" 2>/dev/null) || fail INVALID_STATE_PATH
physical=$(realpath -e -- "$state" 2>/dev/null) || fail INVALID_STATE_PATH
[ "$state" = "$physical" ] && [ "$state" != / ] && [ -d "$state" ] || fail INVALID_STATE_PATH

script=$(realpath -e -- "$0" 2>/dev/null) || fail CHECKOUT_UNAVAILABLE
scripts=${script%/*}
checkout=${scripts%/*}
case $state in
    "$checkout"|"$checkout"/*) fail STATE_OVERLAPS_CHECKOUT ;;
esac
case $checkout in
    "$state"/*) fail STATE_OVERLAPS_CHECKOUT ;;
esac

# The effective group class must be empty at the state root. Parent directories
# must be controlled by the account or root and closed to group/other writes.
metadata=$(stat -c '%u:%a' -- "$state" 2>/dev/null) || fail STATE_METADATA_UNAVAILABLE
[ "${metadata%%:*}" = "$uid" ] || fail STATE_OWNER_MISMATCH
[ "${metadata#*:}" = 700 ] || fail STATE_MODE_NOT_0700
[ -r "$state" ] && [ -w "$state" ] && [ -x "$state" ] || fail STATE_ACCESS_DENIED

parent=$state
while [ "$parent" != / ]; do
    parent=${parent%/*}
    parent=${parent:-/}
    metadata=$(stat -c '%u:%a' -- "$parent" 2>/dev/null) || fail ANCESTOR_METADATA_UNAVAILABLE
    owner=${metadata%%:*}
    mode=${metadata#*:}
    [ "$owner" = 0 ] || [ "$owner" = "$uid" ] || fail ANCESTOR_OWNER_MISMATCH
    case $mode in
        ''|*[!0-7]*) fail ANCESTOR_METADATA_UNAVAILABLE ;;
    esac
    [ "$((0$mode & 022))" -eq 0 ] || fail ANCESTOR_WRITABLE
done

printf '%s\n' READY
