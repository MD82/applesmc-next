# Arch Linux DKMS snapshot

From the repository root, run `bash packaging/arch/build.sh` as a regular user
with base-devel, git and dkms installed. The script archives committed HEAD
and writes a checksummed PKGBUILD and package under `packaging/arch/out/`.
Bump pkgrel for packaging changes or pkgver for new driver snapshots before
building another version. Keep the previous package for rollback.

Install matching headers for every kernel first. Use `sudo pacman -U <package-file>`
and review the conflict prompt. The package owns TLP's 45-apple and conflicts
with applesmc-next-dkms. Leave the stock TLP plugin in place.
Linux 7 uses stock SBS. Linux 6 builds an SBS override as well.
Check `dkms status` for every kernel before rebooting. If a build fails,
install the saved previous package with `sudo pacman -U <previous-package-file>`
and verify DKMS again before rebooting.
