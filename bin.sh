#!/bin/bash
# Run from the Gentoo live USB, as root, OUTSIDE the chroot.
# Mounts the installed Gentoo, chroots in, installs the prebuilt kernel, updates GRUB.
# Does not format or delete anything. Your own kernel stays as a backup choice.
set -euo pipefail

ROOT=/dev/nvme0n1p3
EFI=/dev/nvme0n1p1
M=${M:-/mnt/gentoo}

die() { echo; echo "STOPPED: $*"; exit 1; }
trap 'echo; echo "STOPPED at line $LINENO. Send a pic of the screen."' ERR

[ "$(id -u)" = 0 ] || die "run it as root (sudo su)"
[ -b "$ROOT" ] && [ -b "$EFI" ] || die "can't find $ROOT or $EFI"
getent hosts gentoo.org >/dev/null || die "no internet, get on wifi first"

echo "== Mounting"
mkdir -p "$M"
mountpoint -q "$M" || mount "$ROOT" "$M"
[ -e "$M/etc/gentoo-release" ] || die "$M isn't your Gentoo install"
mkdir -p "$M/efi"
mountpoint -q "$M/efi" || mount "$EFI" "$M/efi"
mountpoint -q "$M/proc" || mount -t proc proc "$M/proc"
for d in sys dev run; do
  mountpoint -q "$M/$d" || { mount --rbind "/$d" "$M/$d"; mount --make-rslave "$M/$d"; }
done
cp -L /etc/resolv.conf "$M/etc/resolv.conf"

echo "== Going into the chroot"
chroot "$M" /bin/bash -s <<'IN'
set -eo pipefail
source /etc/profile
mkdir -p /etc/portage/package.use
echo "sys-kernel/installkernel dracut grub" > /etc/portage/package.use/zz-installkernel
emerge --ask=n --oneshot --changed-use --autounmask-continue sys-kernel/installkernel </dev/null
emerge --ask=n --autounmask-continue sys-kernel/gentoo-kernel-bin </dev/null
grub-mkconfig -o /boot/grub/grub.cfg </dev/null
IN

echo "== Checking"
ls "$M"/boot | grep -E '^(vmlinuz|kernel)-.*dist' || die "the new kernel isn't in /boot"
ls "$M"/boot | grep -E '^initramfs-.*dist' || die "the new initramfs isn't in /boot"
grep -q -- '-dist' "$M/boot/grub/grub.cfg" || die "GRUB doesn't list the new kernel"
sync

echo
echo "DONE. Type: reboot"
echo "In GRUB: Advanced options, then the one with -dist in the name."
