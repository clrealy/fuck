#!/usr/bin/env python3
"""Sets the UHD 620 graphics properties on the OPENCORE USB and turns -igfxvesa off.
Usage: python3 gfxfix.py v5|1|2 [/path/to/config.plist]
  v5  copy them from the T480s v5 EFI, found on the USB or in your home folder (zipped or not)
  1   ig-platform-id 0000C087 + framebuffer memory patches
  2   ig-platform-id 00001659 + framebuffer memory patches"""
import os, plistlib, shutil, subprocess, sys, time, zipfile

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

def find_configs(mine, target):
    """Every other OC/*.plist with graphics settings, as (where, config, gpu settings)."""
    roots = [os.path.expanduser("~")]
    if "/EFI/OC/" in os.path.abspath(target):
        roots.append(os.path.abspath(target).split("/EFI/OC/")[0])
    raw = []
    for root in roots:
        for base, dirs, files in os.walk(root):
            dirs[:] = [x for x in dirs if not x.startswith(".")]
            for name in files:
                p = os.path.join(base, name)
                try:
                    if name.endswith(".plist") and os.path.basename(base) == "OC":
                        if not os.path.samefile(p, target):
                            with open(p, "rb") as f:
                                raw.append((p, f.read()))
                    elif name.lower().endswith(".zip"):
                        with zipfile.ZipFile(p) as z:
                            for n in z.namelist():
                                if n.endswith(".plist") and "/OC/" in "/" + n and "/Contents/" not in n:
                                    raw.append((f"{p} > {n}", z.read(n)))
                except (OSError, zipfile.BadZipFile, RuntimeError, NotImplementedError):
                    continue
    out = []
    my_mlb = mine["PlatformInfo"]["Generic"].get("MLB")
    for where, blob in raw:
        try:
            d = plistlib.loads(blob)
            props = next((v for k, v in d["DeviceProperties"]["Add"].items() if k.lower() == GPU.lower()), None)
            own = d["PlatformInfo"]["Generic"].get("MLB") == my_mlb
        except Exception:
            continue  # not an OpenCore config
        if props and "AAPL,ig-platform-id" in props and not own:
            out.append((where, d, props))
    return out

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
    found = find_configs(c, path)
    if not found:
        sys.exit("No v5 config with graphics settings on the USB or in your home folder, "
                 "nothing changed. Try: python3 gfxfix.py 1")
    if len({repr(sorted(f[2].items())) for f in found}) > 1:
        v5 = [f for f in found if "v5" in f[0].lower()]
        if len({repr(sorted(f[2].items())) for f in v5}) != 1:
            print("Found different ones and can't tell which is v5, nothing changed:")
            sys.exit("\n".join(f[0] for f in found))
        found = v5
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
