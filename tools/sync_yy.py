"""Brings GMRGB.yy up to date after an extgen run (extgen's patch mode owns only the native file's function list).

What it sets, every time (safe to run again): Windows, macOS and Linux only; the library of each, and gmrgb_guard.exe,
which must travel next to GMRGB.dll.

Run:  python tools/sync_yy.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YY = os.path.join(ROOT, "source", "GMRGB_gml", "extensions", "GMRGB", "GMRGB.yy")

MAC, WINDOWS, LINUX = 2, 64, 128          # copyToTargets bits
DESKTOP = MAC | WINDOWS | LINUX


def proxy(name, bit):
    return {"$GMProxyFile": "", "%Name": name, "name": name, "resourceType": "GMProxyFile", "resourceVersion": "2.0",
            "TargetMask": bit}


def main():
    with open(YY, encoding="utf-8") as f:
        d = json.load(f)
    native = next(f for f in d["files"] if f["filename"] == "GMRGB.ext")
    native["copyToTargets"] = DESKTOP
    native["ProxyFiles"] = [proxy("GMRGB.dll", 6), proxy("libGMRGB.dylib", 1), proxy("libGMRGB.so", 7)]
    # A file of its own: as a second proxy for Windows the runner would load it instead of the DLL
    guard = dict({'$GMExtensionFile': 'v1', '%Name': '', 'constants': [], 'final': '', 'functions': [], 'init': '', 'kind': 1, 'origname': '', 'ProxyFiles': [], 'resourceType': 'GMExtensionFile', 'resourceVersion': '2.0', 'uncompress': False, 'usesRunnerInterface': False}, copyToTargets=WINDOWS, filename="gmrgb_guard.exe", name="gmrgb_guard.exe")
    d["files"] = [native, guard]
    d["copyToTargets"] = DESKTOP
    d["supportedTargets"] = DESKTOP
    with open(YY, "w", encoding="utf-8", newline="\n") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print("GMRGB.yy: %d functions, desktop targets only" % len(native["functions"]))


if __name__ == "__main__":
    main()
