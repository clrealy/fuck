#!/bin/bash
# Finds out why the installed kernel shows no boot text.
# Run as root from the live USB, NOT in the chroot. Changes nothing on the drive.
# Usage: bash check.sh [root partition]   (default: /dev/nvme0n1p3)
M=${MNT:-/mnt/gentoo}
P=${1:-/dev/nvme0n1p3}
[ "$(id -u)" = 0 ] || { echo "STOP: run 'sudo su' first"; exit 1; }
if [ ! -d "$M/usr/src" ]; then
    mkdir -p "$M"
    mount "$P" "$M" || { echo "STOP: couldn't mount $P"; exit 1; }
fi
OPTS="FB FRAMEBUFFER_CONSOLE DRM_FBDEV_EMULATION DRM_SIMPLEDRM"
S=$M/usr/src/linux
[ -d "$S/" ] || S=$(ls -d "$M"/usr/src/linux-* 2>/dev/null | tail -1)

echo "time now: $(date)"
echo
echo "=== 1. kernels in /boot ==="
for k in "$M"/boot/vmlinuz*; do
    [ -f "$k" ] || { echo "none!"; continue; }
    echo "${k#"$M"}"
    echo "   $(file -bL "$k" | grep -o 'version [^,]*')"
done

echo
echo "=== 2. config you edited ==="
src=ok
for o in $OPTS; do
    grep -qs "^CONFIG_$o=y" "$S/.config" && echo "$o on" || { echo "$o OFF"; src=bad; }
done

echo
echo "=== 3. kernel you just built ==="
new=$S/arch/x86/boot/bzImage
built=bad
if [ -f "$new" ]; then
    echo "   $(file -bL "$new" | grep -o 'version [^,]*')"
    if grep -qs ' fbcon_init$' "$S/System.map"; then built=ok; echo "screen text: yes"; else echo "screen text: NO"; fi
else
    echo "none!"
fi

echo
echo "=== 4. is that one installed? ==="
inst=bad
for k in "$M"/boot/vmlinuz*; do
    if [ -f "$new" ] && cmp -s "$new" "$k"; then inst=ok; echo "yes: ${k#"$M"}"; fi
done
[ $inst = ok ] || echo "NO"

echo
echo "=== 5. what GRUB boots ==="
grep -E '^[[:space:]]*(linux|initrd)[[:space:]]' "$M/boot/grub/grub.cfg" | sed 's/^[[:space:]]*//' | sort -u

echo
if [ $src = bad ]; then echo "ANSWER: A - the config never got the fix"
elif [ $built = bad ]; then echo "ANSWER: B - the config is right but the build is old"
elif [ $inst = bad ]; then echo "ANSWER: C - built right but never installed"
else echo "ANSWER: D - the right kernel is installed, it's something else"; fi
