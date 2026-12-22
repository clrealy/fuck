#!/usr/bin/env python3
"""Sets the T480s (i7-8650U, UHD 620) settings in an OpenCore config.plist.
Usage: python3 fixconfig.py /path/to/EFI/OC/config.plist
Makes a backup in your home folder first. Does not touch serials."""
import os, plistlib, shutil, sys, time

if len(sys.argv) != 2:
    sys.exit(__doc__)
path = sys.argv[1]
with open(path, "rb") as f:
    c = plistlib.load(f)

backup = os.path.expanduser(time.strftime("~/config-backup-%Y%m%d-%H%M%S.plist"))
shutil.copyfile(path, backup)

dp = c["DeviceProperties"]["Add"]
dp.pop("PciRoot(0x0)/Pci(0x1b,0x0)", None)
dp.setdefault("PciRoot(0x0)/Pci(0x2,0x0)", {}).update({
    "AAPL,ig-platform-id": bytes.fromhex("0000C087"),
    "device-id": bytes.fromhex("16590000"),
})
nv = c["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"]

def put(section, **vals):
    for k, v in vals.items():
        if k not in section:
            sys.exit(f"'{k}' isn't in this config, so nothing was changed. Is this the right file?")
        section[k] = v

put(c["Kernel"]["Quirks"], AppleXcpmCfgLock=True, DisableIoMapper=True,
    PanicNoKextDump=True, PowerTimeoutKernelPanic=True, XhciPortLimit=False)
put(c["Misc"]["Debug"], AppleDebug=True, ApplePanic=True, DisableWatchDog=True, Target=67)
put(c["Misc"]["Security"], AllowSetDefault=True, ScanPolicy=0,
    SecureBootModel="Disabled", Vault="Optional")
put(c["UEFI"]["Quirks"], ReleaseUsbOwnership=True)
nv["boot-args"] = "-v debug=0x100 keepsyms=1 alcid=11"
nv["prev-lang:kbd"] = b"en-US:0"

with open(path, "wb") as f:
    plistlib.dump(c, f, sort_keys=False)

print("Settings done. Backup:", backup)
oc = os.path.dirname(os.path.abspath(path))
print("\nWhat the snapshot put in your config:")
for name, items, key, folder in (
    ("ACPI", c["ACPI"]["Add"], "Path", "ACPI"),
    ("Kexts", c["Kernel"]["Add"], "BundlePath", "Kexts"),
    ("Drivers", c["UEFI"]["Drivers"], "Path", "Drivers")):
    print(f"{name}:")
    for i in items:
        there = os.path.exists(os.path.join(oc, folder, i[key]))
        print("  ", "ok     " if there else "MISSING", i[key], "" if i.get("Enabled", True) else "(disabled)")
