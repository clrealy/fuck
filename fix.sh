#!/bin/bash
# Turns on the kernel options that draw boot text on the screen.
# Only edits the config. It does not build or install anything.
set -e
cd "${1:-/usr/src/linux}"
[ -f .config ] || { echo "STOP: no .config here, run t480s-kernel.sh first"; exit 1; }
OPTS="FB FRAMEBUFFER_CONSOLE DRM_FBDEV_EMULATION SYSFB_SIMPLEFB DRM_SIMPLEDRM"
for o in $OPTS; do ./scripts/config -e "$o"; done
make olddefconfig
echo
for o in $OPTS; do
    v=$(./scripts/config -s "$o")
    echo "$o = $v"
    [ "$v" = y ] || bad=1
done
if [ -n "$bad" ]; then echo "STOP: something above isn't y"; exit 1; fi
echo "All 5 good. Now build it."
