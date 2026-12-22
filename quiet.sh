#!/bin/bash
# Hides the scrolling text at boot (or brings it back). Run this in macOS.
# Only touches OpenCore on the internal drive, so the USB stays a working backup.
# Usage: bash quiet.sh on|off [internal EFI partition, default disk0s1]
set -eu
mode="${1:-}"
part="${2:-disk0s1}"
pb=/usr/libexec/PlistBuddy
args=":NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args"

die() { echo "$1"; exit 1; }
case "$mode" in on|off) ;; *) die "Usage: bash quiet.sh on|off" ;; esac

mnt="$(diskutil info "$part" | sed -n 's/^ *Mount Point: *//p')"
if [ -z "$mnt" ]; then
  sudo diskutil mount "$part"
  mnt="$(diskutil info "$part" | sed -n 's/^ *Mount Point: *//p')"
fi
config="$mnt/EFI/OC/config.plist"
[ -f "$config" ] || die "No OpenCore on $part yet. Copy your EFI folder there first. Nothing changed."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
new="$tmp/config.plist"
cp "$config" "$new"

# keep every other boot-arg (sound, graphics) as it is
keep=""
for a in $($pb -c "Print $args" "$new"); do
  case "$a" in -v|debug=0x100|keepsyms=1) ;; *) keep="$keep $a" ;; esac
done
if [ "$mode" = on ]; then
  debug=false; target=3      # 3 = no log files piling up on the EFI partition
else
  keep="-v debug=0x100 keepsyms=1$keep"; debug=true; target=67
fi
keep="${keep# }"
$pb -c "Set $args $keep" -c "Set :Misc:Debug:AppleDebug $debug" -c "Set :Misc:Debug:Target $target" "$new"
[ "$($pb -c "Print $args" "$new")" = "$keep" ] || die "boot-args didn't save right, so nothing changed."
plutil -lint -s "$new" || die "The edited config came out broken, so nothing changed."

backup="$HOME/config-backup-$(date +%Y%m%d-%H%M%S).plist"
cp "$config" "$backup"
cp "$new" "$config"
sync
echo "boot-args are now: $keep"
echo "Done, reboot to see it. Backup: $backup"
