#!/usr/bin/env python3
"""Turns the -igfxvesa boot-arg on or off (basic graphics, to test if a hang is the GPU).
Mounts the OPENCORE USB if needed.
Usage: python3 vesa.py on|off [/path/to/config.plist]"""
import os, plistlib, subprocess, sys

DEV = "/dev/disk/by-label/OPENCORE"
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"

def mountpoint():
    r = subprocess.run(["findmnt", "-nro", "TARGET", "-S", os.path.realpath(DEV)],
                       capture_output=True, text=True)
    return r.stdout.splitlines()[0] if r.stdout.strip() else None

if len(sys.argv) < 2 or sys.argv[1] not in ("on", "off"):
    sys.exit(__doc__)
if len(sys.argv) > 2:
    path = sys.argv[2]
else:
    if not os.path.exists(DEV):
        sys.exit("Can't find a USB named OPENCORE. Is it plugged in?")
    if not mountpoint():
        subprocess.run(["udisksctl", "mount", "-b", os.path.realpath(DEV)], check=True)
    path = os.path.join(mountpoint(), "EFI/OC/config.plist")

with open(path, "rb") as f:
    c = plistlib.load(f)
nv = c["NVRAM"]["Add"][GUID]
args = [a for a in nv["boot-args"].split() if a != "-igfxvesa"]
if sys.argv[1] == "on":
    args.append("-igfxvesa")
nv["boot-args"] = " ".join(args)
data = plistlib.dumps(c, sort_keys=False)   # build it all before touching the file
with open(path, "wb") as f:
    f.write(data)
    f.flush()
    os.fsync(f.fileno())
print("boot-args are now:", nv["boot-args"])
