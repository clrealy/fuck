#!/bin/bash
# Sets up a kernel .config for a ThinkPad T480s on Gentoo with OpenRC.
# Usage: bash t480s-kernel.sh [kernel source folder]   (default: /usr/src/linux)
# It only writes the config. It does not build or install anything.
set -e
cd "${1:-/usr/src/linux}"

if [ -f .config ]; then
    cp .config .config.before
    echo "Your old config is saved as .config.before"
fi

make defconfig

BUILT_IN="GENTOO_LINUX_INIT_SCRIPT EFI_STUB BLK_DEV_NVME EXT4_FS VFAT_FS
DEVTMPFS_MOUNT DRM_I915 FW_LOADER_COMPRESS FW_LOADER_COMPRESS_XZ
FW_LOADER_COMPRESS_ZSTD WLAN_VENDOR_INTEL E1000E ACPI_BATTERY BT_BREDR
BT_RFCOMM BT_LE MEDIA_SUPPORT_FILTER MEDIA_CAMERA_SUPPORT MEDIA_USB_SUPPORT
FB FRAMEBUFFER_CONSOLE DRM_FBDEV_EMULATION SYSFB_SIMPLEFB DRM_SIMPLEDRM"

MODULES="CFG80211 MAC80211 IWLWIFI IWLMVM SND_HDA_INTEL SND_HDA_CODEC_REALTEK
SND_HDA_CODEC_ALC269 SND_HDA_CODEC_HDMI SND_HDA_CODEC_HDMI_INTEL
THINKPAD_ACPI BT BT_HIDP BT_HCIBTUSB MEDIA_SUPPORT USB_VIDEO_CLASS"

for o in $BUILT_IN; do ./scripts/config -e "$o"; done
for o in $MODULES; do ./scripts/config -m "$o"; done
./scripts/config -d LOCALVERSION_AUTO
make olddefconfig

echo
bad=0
check() {
    want=$1; shift
    for o in "$@"; do
        got=$(./scripts/config -s "$o")
        if [ "$got" = "$want" ]; then
            echo "ok   $o = $got"
        else
            echo "BAD  $o = $got (wanted $want)"
            bad=1
        fi
    done
}
# without these the kernel boots to a frozen-looking screen with no text
check y FB FRAMEBUFFER_CONSOLE DRM_FBDEV_EMULATION SYSFB_SIMPLEFB DRM_SIMPLEDRM
check y BLK_DEV_NVME EXT4_FS EFI_STUB DRM_I915 FW_LOADER_COMPRESS_XZ FW_LOADER_COMPRESS_ZSTD
check m IWLWIFI IWLMVM SND_HDA_INTEL SND_HDA_CODEC_ALC269 THINKPAD_ACPI BT_HCIBTUSB USB_VIDEO_CLASS
if grep -qs GENTOO_LINUX_INIT_SCRIPT distro/Kconfig; then
    check y GENTOO_LINUX_INIT_SCRIPT
fi

echo
if [ "$bad" = 0 ]; then
    echo "All good. Build it with:"
    echo "  make -j$(nproc) && make modules_install && make install"
else
    echo "Fix the BAD lines before you build."
    exit 1
fi
