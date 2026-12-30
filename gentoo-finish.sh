#!/bin/bash
# Last steps of a Gentoo + OpenRC install: sudo, fstab, hostname, services,
# passwords and GRUB. Run it as root INSIDE the chroot, after the kernel is
# installed. It never formats or partitions anything.
# Usage: bash gentoo-finish.sh [username] [hostname]
set -euo pipefail

NEWUSER=${1:-clearly124}
NEWHOST=${2:-pompompurin}
die() { echo "STOP: $*" >&2; exit 1; }
say() { echo; echo "=== $* ==="; }

[ "$(id -u)" = 0 ] || die "run this as root"
[ -f /etc/gentoo-release ] || die "this isn't Gentoo"
for c in sudo visudo grub-install grub-mkconfig blkid findmnt lsblk rc-update; do
    command -v "$c" >/dev/null || die "$c is missing, emerge it first"
done
ls /boot/vmlinuz-* >/dev/null 2>&1 || die "no kernel in /boot, build it first"

say "Finding your drives"
ROOT=$(findmnt -nro SOURCE / || true)
case "$ROOT" in
    /dev/*) ;;
    *) die "/ is '$ROOT', not a real drive. Are you in the chroot?" ;;
esac
[ "$(findmnt -nro FSTYPE /)" = ext4 ] || die "/ isn't ext4, write fstab by hand"
DISK=/dev/$(lsblk -ndo PKNAME "$ROOT")

# first partition of a given type on the same drive as /
find_part() {
    local p
    for p in $(lsblk -nrpo NAME "$DISK"); do
        if [ "$(blkid -s TYPE -o value "$p" || true)" = "$1" ]; then echo "$p"; return; fi
    done
}

if ! findmnt /efi >/dev/null; then
    EFI=$(find_part vfat)
    [ -n "$EFI" ] || die "no EFI partition found on $DISK"
    mkdir -p /efi
    mount "$EFI" /efi
fi
EFI=$(findmnt -nro SOURCE /efi)
[ "/dev/$(lsblk -ndo PKNAME "$EFI")" = "$DISK" ] || die "/efi is on a different drive than /"
SWAP=$(find_part swap)

uuid() {
    local u
    u=$(blkid -s UUID -o value "$1") && [ -n "$u" ] || die "no UUID for $1"
    echo "$u"
}
ROOT_ID=$(uuid "$ROOT")
EFI_ID=$(uuid "$EFI")
SWAP_ID=""
if [ -n "$SWAP" ]; then SWAP_ID=$(uuid "$SWAP"); fi
echo "root: $ROOT"
echo "efi:  $EFI"
echo "swap: ${SWAP:-none}"
read -rp "Look right? [y/N] " a
[ "$a" = y ] || die "nothing was changed"

say "fstab"
if [ -f /etc/fstab ]; then cp /etc/fstab /etc/fstab.before; fi
{
    echo "UUID=$ROOT_ID / ext4 noatime 0 1"
    echo "UUID=$EFI_ID /efi vfat umask=0077 0 2"
    if [ -n "$SWAP_ID" ]; then echo "UUID=$SWAP_ID none swap sw 0 0"; fi
} > /etc/fstab
cat /etc/fstab

say "sudo"
mkdir -p /etc/sudoers.d
chmod 0750 /etc/sudoers.d
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 0440 /etc/sudoers.d/wheel
grep -q '^[@#]includedir /etc/sudoers.d' /etc/sudoers ||
    echo '@includedir /etc/sudoers.d' >> /etc/sudoers
visudo -c

say "Name and services"
echo "$NEWHOST" > /etc/hostname
for s in dbus NetworkManager; do
    if [ -e "/etc/init.d/$s" ]; then rc-update add "$s" default
    else echo "WARNING: $s isn't installed"; fi
done
if [ -e /etc/init.d/elogind ]; then rc-update add elogind boot; fi

say "Root password"
until passwd; do echo "Try again."; done
say "Password for $NEWUSER"
if id "$NEWUSER" >/dev/null 2>&1; then
    usermod -aG wheel,audio,video,usb "$NEWUSER"
else
    useradd -m -G wheel,audio,video,usb -s /bin/bash "$NEWUSER"
fi
until passwd "$NEWUSER"; do echo "Try again."; done

say "GRUB"
grub-install --target=x86_64-efi --efi-directory=/efi
grub-mkconfig -o /boot/grub/grub.cfg
grep -q 'vmlinuz-' /boot/grub/grub.cfg || die "GRUB didn't find your kernel, don't reboot"

say "DONE"
echo "Now: exit, then umount -R /mnt/gentoo, then reboot and pull the USB."
