#!/usr/bin/env python3
"""Saves your wifi inside itlwm.kext on the OPENCORE USB, so it auto-connects
in the macOS installer. Asks for the name and password, nothing goes in this repo.
Usage: python3 wifi.py [/path/to/itlwm.kext]
The password is stored in plain text on the USB, so don't upload that kext."""
import getpass, os, plistlib, subprocess, sys

DEV = "/dev/disk/by-label/OPENCORE"

def mountpoint():
    r = subprocess.run(["findmnt", "-nro", "TARGET", "-S", os.path.realpath(DEV)],
                       capture_output=True, text=True)
    return r.stdout.splitlines()[0] if r.stdout.strip() else None

if len(sys.argv) > 1:
    kext = sys.argv[1]
else:
    if not os.path.exists(DEV):
        sys.exit("Can't find a USB named OPENCORE. Is it plugged in?")
    if not mountpoint():
        subprocess.run(["udisksctl", "mount", "-b", os.path.realpath(DEV)], check=True)
    kext = os.path.join(mountpoint(), "EFI/OC/Kexts/itlwm.kext")

path = os.path.join(kext, "Contents/Info.plist")
with open(path, "rb") as f:
    c = plistlib.load(f)
itlwm = c["IOKitPersonalities"]["itlwm"]

ssid = input("Wifi name (exact, capitals matter): ")
pw = getpass.getpass("Password (won't show while you type): ")
if not ssid:
    sys.exit("No wifi name, nothing changed.")
if pw and not 8 <= len(pw) <= 63:
    sys.exit("Wifi passwords are 8 to 63 characters, nothing changed.")
if pw != getpass.getpass("Password again: "):
    sys.exit("Those didn't match, nothing changed.")

# replaces the example networks that ship with itlwm
itlwm["WiFiConfig"] = {"WiFi_1": {"ssid": ssid, "password": pw}}
data = plistlib.dumps(c, sort_keys=False)
with open(path, "wb") as f:
    f.write(data)
    f.flush()
    os.fsync(f.fileno())
print(f"Saved. itlwm will try to join '{ssid}' by itself.")
