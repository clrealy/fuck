#!/usr/bin/env python3
"""Sets the UHD 620 graphics properties on the OPENCORE USB and turns -igfxvesa off.
Usage: python3 gfxfix.py v5|1|2 [/path/to/config.plist]
  v5  copy them from the T480s v5 EFI extracted somewhere in ~/Downloads
  1   ig-platform-id 0000C087 + framebuffer memory patches
  2   ig-platform-id 00001659 + framebuffer memory patches"""
import glob, os, plistlib, shutil, subprocess, sys, time

DEV = "/dev/disk/by-label/OPENCORE"
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
GPU = "PciRoot(0x0)/Pci(0x2,0x0)"
h = bytes.fromhex

def mountpoint():
    r = subprocess.run(["findmnt", "-nro", "TARGET", "-S", os.path.realpath(DEV)],
                       capture_output=True, text=True)
    return r.stdout.splitlines()[0] if r.stdout.strip() else None

def load(p):
    with open(p, "rb") as f:
        return plistlib.load(f)

if len(sys.argv) < 2 or sys.argv[1] not in ("v5", "1", "2"):
    sys.exit(__doc__)
mode = sys.argv[1]
if len(sys.argv) > 2:
    path = sys.argv[2]
else:
    if not os.path.exists(DEV):
        sys.exit("Can't find a USB named OPENCORE. Is it plugged in?")
    if not mountpoint():
        subprocess.run(["udisksctl", "mount", "-b", os.path.realpath(DEV)], check=True)
    path = os.path.join(mountpoint(), "EFI/OC/config.plist")
c = load(path)

extra = []
if mode == "v5":
    found = []
    for p in sorted(glob.glob(os.path.expanduser("~/Downloads/**/OC/config.plist"), recursive=True)):
        d = load(p)
        props = next((v for k, v in d["DeviceProperties"]["Add"].items() if k.lower() == GPU.lower()), None)
        if props and "AAPL,ig-platform-id" in props:
            found.append((p, d, props))
    if not found:
        sys.exit("No v5 config with graphics settings in ~/Downloads, nothing changed. Try: python3 gfxfix.py 1")
    if len(found) > 1:
        print("Found more than one, nothing changed. Leave only the v5 one in ~/Downloads:")
        sys.exit("\n".join(p for p, _, _ in found))
    src, d, props = found[0]
    print("Copying from", src)
    their_args = d["NVRAM"]["Add"].get(GUID, {}).get("boot-args", "").split()
    extra = [a for a in their_args if a.lstrip("-").startswith("igfx") and a != "-igfxvesa"]
else:
    props = {
        "AAPL,ig-platform-id": h("0000C087" if mode == "1" else "00001659"),
        "device-id": h("16590000"),
        "framebuffer-patch-enable": h("01000000"),
        "framebuffer-stolenmem": h("00003001"),
        "framebuffer-fbmem": h("00009000"),
    }

# start clean: drop graphics args from an earlier try
nv = c["NVRAM"]["Add"][GUID]
args = [a for a in nv["boot-args"].split() if not a.lstrip("-").startswith("igfx")]
nv["boot-args"] = " ".join(args + extra)
c["DeviceProperties"]["Add"][GPU] = dict(props)

backup = os.path.expanduser(time.strftime("~/config-backup-%Y%m%d-%H%M%S.plist"))
shutil.copyfile(path, backup)
data = plistlib.dumps(c, sort_keys=False)
with open(path, "wb") as f:
    f.write(data)
    f.flush()
    os.fsync(f.fileno())
print("Graphics settings now:")
for k, v in props.items():
    print("  ", k, "=", v.hex().upper() if isinstance(v, bytes) else v)
print("boot-args:", nv["boot-args"])
print("Backup:", backup)
