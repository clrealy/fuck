#!/usr/bin/env python3
"""Mounts the OPENCORE USB if needed, then stops the OpenCore menu from timing out.
Usage: python3 notimer.py [/path/to/config.plist]"""
import os, plistlib, subprocess, sys

DEV = "/dev/disk/by-label/OPENCORE"

def mountpoint():
    r = subprocess.run(["findmnt", "-nro", "TARGET", "-S", os.path.realpath(DEV)],
                       capture_output=True, text=True)
    return r.stdout.splitlines()[0] if r.stdout.strip() else None

if len(sys.argv) > 1:
    path = sys.argv[1]
else:
    if not os.path.exists(DEV):
        sys.exit("Can't find a USB named OPENCORE. Is it plugged in?")
    if not mountpoint():
        subprocess.run(["udisksctl", "mount", "-b", os.path.realpath(DEV)], check=True)
    path = os.path.join(mountpoint(), "EFI/OC/config.plist")

with open(path, "rb") as f:
    c = plistlib.load(f)
c["Misc"]["Boot"]["Timeout"] = 0            # wait forever
c["Misc"]["Boot"]["HideAuxiliary"] = False  # show hidden entries
data = plistlib.dumps(c, sort_keys=False)   # build it all before touching the file
with open(path, "wb") as f:
    f.write(data)
    f.flush()
    os.fsync(f.fileno())
print("Timer's dead:", path)
