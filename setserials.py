#!/usr/bin/env python3
"""Generates fake MacBookPro15,2 serials and puts them in config.plist.
Usage: python3 setserials.py /path/to/macserial.linux /path/to/EFI/OC/config.plist
Never upload the finished config.plist: the serials are yours alone."""
import glob, os, plistlib, shutil, subprocess, sys, time, uuid

MODEL = "MacBookPro15,2"
if len(sys.argv) != 3:
    sys.exit(__doc__)
tool, path = map(os.path.abspath, sys.argv[1:])
with open(path, "rb") as f:
    c = plistlib.load(f)
g = c["PlatformInfo"]["Generic"]
if g["SystemProductName"] == MODEL:
    sys.exit("Serials are already set, leaving them alone.")

# run from a temp copy, in case the file isn't marked executable
tmp = os.path.expanduser("~/.macserial-tmp")
shutil.copyfile(tool, tmp)
os.chmod(tmp, 0o700)
try:
    out = subprocess.run([tmp, "-m", MODEL, "-n", "1"], capture_output=True, text=True, check=True).stdout
finally:
    os.remove(tmp)
serial, mlb = (x.strip() for x in out.strip().splitlines()[-1].split("|"))
if len(serial) != 12 or len(mlb) != 17:
    sys.exit(f"macserial printed something weird, nothing changed: {out}")

# ROM = the MAC address of the built-in ethernet port
rom = None
for d in sorted(glob.glob("/sys/class/net/en*")):
    if os.path.exists(d + "/device") and "usb" not in os.path.realpath(d):
        rom = bytes.fromhex(open(d + "/address").read().strip().replace(":", ""))
        break

backup = os.path.expanduser(time.strftime("~/config-backup-%Y%m%d-%H%M%S.plist"))
shutil.copyfile(path, backup)
g.update(SystemProductName=MODEL, SystemSerialNumber=serial, MLB=mlb,
         SystemUUID=str(uuid.uuid4()).upper())
if rom:
    g["ROM"] = rom
with open(path, "wb") as f:
    plistlib.dump(c, f, sort_keys=False)

print("Done, your ThinkPad is now a", MODEL)
print("Serial to check on Apple's site:", serial)
print("ROM:", "set from your ethernet port" if rom else "no ethernet port found, left as is")
print("Backup:", backup)
