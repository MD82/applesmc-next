# applesmc-next
Patches to the Linux kernel that allow setting battery charge thresholds on
Intel Apple devices.

On Linux 7 and later, only the applesmc module is built. Keep the kernel's
own SBS driver enabled. The charge controls attach to BAT0 once it appears.
The LED threshold is optional and requires the BFCL key. When upgrading,
remove any older DKMS override of sbs so the kernel driver can load.

## MD82 development

Starting with [v0.1.8](https://github.com/MD82/applesmc-next/releases/tag/v0.1.8),
MD82 releases use independent `vMAJOR.MINOR.PATCH` tags on `stable`.
Upstream may use the same version numbers. Check the repository URL when
choosing a release. See the [Arch package instructions](packaging/arch/README.md).

Work on this fork lives on `develop`. The `linux7-stock-sbs` branch
tracks [upstream PR #23](https://github.com/c---/applesmc-next/pull/23).

Run `bash tests/check-kernels.sh` with the kernel headers, build tools and
`nm` and `modinfo` installed. By default it checks all installed kernel build trees.
To select releases, pass their exact names, for example
`bash tests/check-kernels.sh 6.18.68-2-lts 7.3.9-arch1-1`.
Each build runs in a temporary directory and checks the module set, DKMS
paths and kernel version. It does not install or load modules.

[GitHub Actions](https://github.com/MD82/applesmc-next/actions/workflows/compatibility.yml?query=branch%3Amd82%2Fdevelop)
checks pushes and pull requests targeting `develop` or `main`. It builds
against the current Arch Linux and LTS headers and tests the plugin against
TLP 1.10.2 and 1.11.0 with simulated batteries. Hardware testing is separate.

## Charge controls

The `45-apple` plugin adapts [Jared Chu's stop-only plugin](https://github.com/c---/applesmc-next/pull/19)
for TLP 1.10 and 1.11. Use one copy at `/usr/share/tlp/bat.d/45-apple`.
If your package manages this path, update the package instead of overwriting it.
Do not install `62-applesmc-next` alongside it.

Set `STOP_CHARGE_THRESH_BAT0=80` in your TLP configuration for an 80% limit.
The plugin ignores start thresholds and displays the optional LED threshold
without changing it. A missing stop attribute lets other plugins handle the
battery. A read failure on an existing attribute prevents a write.

Run `sh tests/check-apple.sh` and `sh tests/check-thresholds.sh` for offline
checks. Run `sh tests/check-tlp.sh` against installed TLP or pass the path to
a TLP source tree. These checks use simulated batteries.

The interface can also be accessed directly via sysfs:
```
/sys/class/power_supply/BAT0/charge_control_end_threshold
/sys/class/power_supply/BAT0/charge_control_full_threshold
/sys/class/power_supply/BAT0/charge_control_start_threshold
```

The stop and LED thresholds accept integers from 10 through 100 percent.
The start threshold is read-only and reports 0 (disabled).

Example:
```
# echo 80 > /sys/class/power_supply/BAT0/charge_control_end_threshold
```

This will cause charging to stop at 80% charge. Note this change is persistent
across power cycles and operating systems unless the SMC is reset.

Setting `charge_control_full_threshold` controls when the charging LED turns
green and is cosmetic only. Generally it doesn't need to be set.

Note that for `charge_control_full_threshold` to work it needs to be set to a
value less than than the end threshold because the battery will tend to float
slightly under the maximum. Subtract at least 2% or more from the end
threshold.

[Arch Linux AUR package](https://aur.archlinux.org/packages/applesmc-next-dkms)

To build on other distributions install the `dkms` package then run something like the following:
```
#!/bin/sh
TAG="$(git ls-remote --tags https://github.com/c---/applesmc-next | grep -oP 'tags/\K[0-9.]+' | tail -n1)"
git clone --depth 1 --branch "$TAG" https://github.com/c---/applesmc-next "/usr/src/applesmc-next-$TAG"
dkms install "applesmc-next/$TAG"
```

### SMC sensor readings

Some SMC temperature keys report relative values. On the tested MacBookAir6,2,
`TH0F` and `TH0R` vary below zero and are consistent with the relative SSD
temperatures listed in [VirtualSMC](https://github.com/acidanthera/VirtualSMC/blob/master/Docs/SMCSensorKeys.txt).
Avoid treating these as absolute temperatures or taking their absolute value.

The driver returns `ENODATA` for the exact sp78 status words `0x8000`,
`0x8100`, `0x8200`, `0x8300` and `0x8400` described in the
[SMC key reference](https://gist.github.com/perfaram/98c4aa99b614ec7728711b1d26485fd0).
The channel labels and indices remain available. With lm-sensors, `sensors -u`
can print `Can't read` for these unavailable inputs. On this machine both
`TH0C` and `TH0c` reported `0x8100` (skipped).
The optional `fanN_safe` file is exposed only for fans with an SMC safe-speed key.

Run `sh tests/check-sensors.sh` with a C compiler to check conversion,
per-fan key detection and cleanup without accessing hardware.
