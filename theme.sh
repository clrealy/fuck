#!/bin/bash
# Gives OpenCore the graphical Mac-style boot menu. Run this in macOS.
# Also names the Mac pompompurin.
# Only touches OpenCore on the internal drive, so the USB stays a working backup.
# Usage: bash theme.sh [internal EFI partition, default disk0s1]
set -eu
part="${1:-disk0s1}"
want=108
name=pompompurin
pb=/usr/libexec/PlistBuddy

die() { echo "$1"; exit 1; }

# OpenCanopy has to be the exact same version as OpenCore
ver="$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version 2>/dev/null || true)"
case "$ver" in
  *-$want-*) ;;
  *) die "This is made for OpenCore 1.0.8, but you booted: ${ver:-unknown}. Nothing changed." ;;
esac

mnt="$(diskutil info "$part" | sed -n 's/^ *Mount Point: *//p')"
if [ -z "$mnt" ]; then
  sudo diskutil mount "$part"
  mnt="$(diskutil info "$part" | sed -n 's/^ *Mount Point: *//p')"
fi
oc="$mnt/EFI/OC"
[ -f "$oc/config.plist" ] || die "No OpenCore on $part yet. Copy your EFI folder there first. Nothing changed."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
echo "Downloading..."
curl -fL --progress-bar -o "$tmp/oc.zip" https://github.com/acidanthera/OpenCorePkg/releases/download/1.0.8/OpenCore-1.0.8-RELEASE.zip
curl -fL --progress-bar -o "$tmp/res.zip" https://github.com/acidanthera/OcBinaryData/archive/refs/heads/master.zip
unzip -q "$tmp/oc.zip" 'X64/EFI/OC/Drivers/OpenCanopy.efi' -d "$tmp"
unzip -q "$tmp/res.zip" '*/Resources/Image/*' '*/Resources/Font/*' '*/Resources/Label/*' -d "$tmp"

# edit a copy, and only swap it in if it's still a valid plist
new="$tmp/config.plist"
cp "$oc/config.plist" "$new"
i=0; found=""
while path="$($pb -c "Print :UEFI:Drivers:$i:Path" "$new" 2>/dev/null)"; do
  [ "$path" = OpenCanopy.efi ] && found=$i
  i=$((i+1))
done
if [ -n "$found" ]; then
  $pb -c "Set :UEFI:Drivers:$found:Enabled true" "$new"
else
  d=":UEFI:Drivers:$i"
  $pb -c "Add $d dict" \
      -c "Add $d:Arguments string" -c "Add $d:Comment string" \
      -c "Add $d:Enabled bool true" -c "Add $d:HideVerbose bool false" \
      -c "Add $d:LoadEarly bool false" -c "Add $d:Path string OpenCanopy.efi" "$new"
fi
$pb -c "Set :Misc:Boot:PickerMode External" \
    -c "Set :Misc:Boot:PickerVariant Default" \
    -c "Set :Misc:Boot:PickerAttributes 17" "$new"
plutil -lint -s "$new" || die "The edited config came out broken, so nothing changed."

mkdir -p "$oc/Resources"
cp "$tmp/X64/EFI/OC/Drivers/OpenCanopy.efi" "$oc/Drivers/"
cp -R "$tmp"/OcBinaryData-master/Resources/{Image,Font,Label} "$oc/Resources/"
backup="$HOME/config-backup-$(date +%Y%m%d-%H%M%S).plist"
cp "$oc/config.plist" "$backup"
cp "$new" "$oc/config.plist"
sync

echo "Picker: $($pb -c 'Print :Misc:Boot:PickerMode' "$oc/config.plist"), $($pb -c 'Print :Misc:Boot:PickerVariant' "$oc/config.plist")"
for key in ComputerName LocalHostName HostName; do
  sudo scutil --set "$key" "$name"
done
echo "Hostname: $(scutil --get HostName)"
echo "Done, reboot to see it. Backup: $backup"
