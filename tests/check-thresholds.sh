#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Test the plugin without accessing BAT0.
set -e
cd "$(dirname "$0")/.."
. ./45-apple

is_uint() { printf '%s\n' "$1" | grep -Eq "^[0-9]{1,$2}$"; }
is_within_bounds() { [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }
echo_debug() { :; }
batdrv_read_threshold() {
    case "$1" in
        start) echo 0 ;;
        stop) echo 50 ;;
    esac
}
write_sysf() { writes="$writes $2=$1"; }

_bm_thresh=natacpi
_bf_stop=stop
_bf_start=start
_bt_def_stop=100
check_stop() {
    writes=
    status=0
    batdrv_write_thresholds 0 "$1" 0 "" || status=$?
    if [ "$status" != "$2" ] || [ "$writes" != "$3" ]; then
        echo "stop=$1: status=$status writes=$writes" >&2
        exit 1
    fi
}

for value in 0 1 9 101 256 -1 bad ""; do
    check_stop "$value" 2 ""
done
check_stop 10 0 " stop=10"
check_stop 50 0 ""
check_stop 100 0 " stop=100"
check_stop DEF 0 " stop=100"
echo "PASS TLP stop thresholds"
