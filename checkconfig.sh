#!/usr/bin/env bash
# Checks an OpenCore config.plist with the official ocvalidate tool.
# Usage: ./checkconfig.sh [/path/to/config.plist]
config="${1:-/run/media/$USER/OPENCORE/EFI/OC/config.plist}"
[ -f "$config" ] || { echo "Can't find $config (is the USB mounted?)"; exit 1; }

tool="$(find ~ -name ocvalidate.linux -print -quit 2>/dev/null)"
[ -n "$tool" ] || { echo "Can't find ocvalidate.linux. Extract the OpenCore zip somewhere in your home folder."; exit 1; }

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
cp "$tool" "$tmp" && chmod +x "$tmp"
echo "Using $tool"
"$tmp" "$config"
