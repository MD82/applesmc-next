# Arch Linux DKMS snapshot

From the repository root, run `bash packaging/arch/build.sh` as a regular user
with base-devel, git and dkms installed. The script archives committed HEAD
and writes a checksummed PKGBUILD and package under `packaging/arch/out/`.
For each MD82 release, use the tag without its leading `v` as `pkgver`
and reset `pkgrel` to 1. For packaging-only changes, increment `pkgrel`.
For example, `v0.1.8` produces `applesmc-next-dkms 0.1.8-1`.
The package name is shared with upstream. Check the package URL before
switching sources because pacman compares versions independently of origin. Keep the previous package for rollback.

Install matching headers for every kernel first. Use `sudo pacman -U <package-file>`
for an in-place upgrade of `applesmc-next-dkms`. This build owns TLP’s `45-apple`
and conflicts with the earlier `applesmc-next-md82-dkms` package.
Leave the stock TLP plugin in place.
Linux 7 uses stock SBS. Linux 6 builds an SBS override as well.
Check `dkms status` for every kernel before rebooting. If a build fails,
install the saved previous package with `sudo pacman -U <previous-package-file>`
and verify DKMS again before rebooting.
