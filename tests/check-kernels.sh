#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
set -euo pipefail
cd "$(dirname "$0")/.."

if (( $# == 0 )); then
    for tree in /lib/modules/*/build; do
        [[ -f "$tree/Makefile" ]] || continue
        release=${tree%/build}
        set -- "$@" "${release##*/}"
    done
fi
if (( $# == 0 )); then
    echo "No installed kernel headers found" >&2
    exit 1
fi

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
for kernelver in "$@"; do
    (
        # Use a clean source tree and fresh DKMS arrays for every release.
        build=$(mktemp -d "$tmp/build.XXXXXX")
        cp --parents Makefile dkms.conf applesmc/{Makefile,applesmc.c} \
            sbs/{Makefile,sbs.c,sbshc.h,acpi/sbs.h} "$build"
        cd "$build"
        unset CLEAN
        source ./dkms.conf
        if [[ -v CLEAN ]]; then
            echo "Deprecated DKMS CLEAN directive" >&2
            exit 1
        fi
        expected=(applesmc)
        case "$kernelver" in
            4.*|5.*|6.*) expected+=(sbs) ;;
        esac
        if [[ "${BUILT_MODULE_NAME[*]}" != "${expected[*]}" ]]; then
            echo "$kernelver: unexpected DKMS modules: ${BUILT_MODULE_NAME[*]}" >&2
            exit 1
        fi
        make -s KVER="$kernelver"
        symbols=$(nm -u applesmc/applesmc.ko)
        if ! grep -qw hwmon_device_register_with_info <<<"$symbols" ||
            grep -qw hwmon_device_register <<<"$symbols"; then
            echo "$kernelver: unexpected hwmon registration API" >&2
            exit 1
        fi
        shopt -s nullglob
        modules=(*/*.ko)
        if (( ${#modules[@]} != ${#expected[@]} )); then
            echo "$kernelver: unexpected build output: ${modules[*]}" >&2
            exit 1
        fi
        for i in "${!expected[@]}"; do
            file="${BUILT_MODULE_LOCATION[i]}/${expected[i]}.ko"
            magic=$(modinfo -F vermagic "$file")
            if [[ ${magic%% *} != "$kernelver" ]]; then
                echo "$file: expected $kernelver, found $magic" >&2
                exit 1
            fi
        done
        echo "PASS $kernelver: ${modules[*]}"
    )
done
