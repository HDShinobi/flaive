#!/usr/bin/env python3
"""Package each extension reproducibly and refresh registry.json.

Usage: python3 extensions/build.py [--check]
"""

import hashlib
import io
import json
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent
RAW = "https://raw.githubusercontent.com/HDShinobi/flaive/main/extensions"


def package(source):
    buffer = io.BytesIO()
    with ZipFile(buffer, "w") as archive:
        for name in ("manifest.json", "index.js", "icon.png"):
            entry = ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, (source / name).read_bytes(), ZIP_DEFLATED, 9)
    return buffer.getvalue()


def main():
    outputs, entries = {}, []
    for source in sorted(path.parent for path in ROOT.glob("*/manifest.json")):
        manifest = json.loads((source / "manifest.json").read_text())
        name = manifest["name"]
        data = package(source)
        outputs[ROOT / "packages" / f"{name}.sflx"] = data
        entries.append({
            "id": name,
            "name": name,
            "display_name": manifest["displayName"],
            "version": manifest["version"],
            "description": manifest["description"],
            "download_url": f"{RAW}/packages/{name}.sflx",
            "sha256": hashlib.sha256(data).hexdigest(),
            "icon_url": f"{RAW}/{source.name}/icon.png",
            "category": "download",
            "min_app_version": manifest["minAppVersion"],
        })
    registry = {"version": 1, "extensions": entries}
    outputs[ROOT / "registry.json"] = (json.dumps(registry, indent=2) + "\n").encode()
    stale = [path for path, data in outputs.items() if not path.exists() or path.read_bytes() != data]
    if "--check" in sys.argv[1:]:
        for path in stale:
            print(f"stale: {path.relative_to(ROOT)}")
        return bool(stale)
    for path in stale:
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(outputs[path])
        print(f"wrote {path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
