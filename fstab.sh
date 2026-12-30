#!/bin/bash
# Writes /etc/fstab for a Gentoo install and does nothing else.
# Run it as root INSIDE the chroot: bash fstab.sh
set -euo pipefail
die() { echo "STOP: $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run this as root"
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
uuid() {
    local u
    u=$(blkid -s UUID -o value "$1") && [ -n "$u" ] || die "no UUID for $1"
    echo "$u"
}

EFI=$(find_part vfat)
SWAP=$(find_part swap)
[ -n "$EFI" ] || die "no EFI partition found on $DISK"
ROOT_ID=$(uuid "$ROOT")
EFI_ID=$(uuid "$EFI")
NEW="UUID=$ROOT_ID / ext4 noatime 0 1
UUID=$EFI_ID /efi vfat umask=0077 0 2"
if [ -n "$SWAP" ]; then
    SWAP_ID=$(uuid "$SWAP")
    NEW="$NEW
UUID=$SWAP_ID none swap sw 0 0"
fi

if [ -f /etc/fstab ]; then cp /etc/fstab /etc/fstab.before; fi
echo "$NEW" > /etc/fstab
echo "root: $ROOT   efi: $EFI   swap: ${SWAP:-none}"
echo
cat /etc/fstab
echo
echo "Done. That's all this does."
