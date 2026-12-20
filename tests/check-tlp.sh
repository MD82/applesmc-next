#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# Run a TLP source or installed tree's real helpers against a fake battery.
set -e
tlp=$(cd "${1:-/usr/share/tlp}" && pwd)
base=$tlp/tlp-func-base
[ -f "$base" ] || base=$base.in
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
bat=$tmp/ps/BAT0
mkdir -p "$bat" "$tmp/plugins"
cp "$(dirname "$0")/../45-apple" "$tmp/plugins/"
sed 's|@TLP_BATD@/|"$tmp/plugins"/|;s|/usr/share/tlp/bat.d/|"$tmp/plugins"/|' "$base" > "$tmp/base"
sed 's|^readonly ACPIBATDIR=.*|readonly ACPIBATDIR="$tmp/ps"|' "$tlp/func.d/35-tlp-func-batt" > "$tmp/batt"
. "$tmp/base"
. "$tmp/batt"
. "$tlp/func.d/tlp-func-stat"
[ "$ACPIBATDIR" = "$tmp/ps" ] || exit 1
echo_debug() { :; }
echo 1 > "$bat/present"
echo 0 > "$bat/charge_control_start_threshold"
echo 90 > "$bat/charge_control_end_threshold"
echo 42 > "$bat/cycle_count"
echo Discharging > "$bat/status"
echo 5000000 > "$bat/charge_full_design"
echo 4000000 > "$bat/charge_full"
echo 2000000 > "$bat/charge_now"
X_BAT_PLUGIN_SIMULATE=applesmc
NATACPI_ENABLE=1
START_CHARGE_THRESH_BAT0=35
STOP_CHARGE_THRESH_BAT0=80
# TLP helpers use nonzero returns for optional features.
set +e
select_batdrv
[ "$_batdrv_selected" = applesmc ] || exit 1
batdrv_apply_configured_thresholds || exit 1
[ "$(cat "$bat/charge_control_end_threshold")" = 80 ] || exit 1
setcharge_battery 45 70 BAT0 || exit 1
set -e
[ "$(cat "$bat/charge_control_end_threshold")" = 70 ]
[ "$(cat "$bat/charge_control_start_threshold")" = 0 ]
for led in absent present; do
    [ "$led" = absent ] || echo 68 > "$bat/charge_control_full_threshold"
    batdrv_show_battery_data 1 > "$tmp/status" 2> "$tmp/errors" || exit 1
    if [ -s "$tmp/errors" ]; then cat "$tmp/errors" >&2; exit 1; fi
    grep -q 'cycle_count.*42' "$tmp/status"
    grep -q 'status.*Discharging' "$tmp/status"
    grep -q 'charge_control_end_threshold.*70' "$tmp/status"
    if [ "$led" = present ]; then
        grep -q 'charge_control_full_threshold.*68' "$tmp/status"
    elif grep -q charge_control_full_threshold "$tmp/status"; then
        exit 1
    fi
done
echo "PASS TLP helpers: $tlp"
