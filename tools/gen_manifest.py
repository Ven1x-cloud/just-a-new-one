#!/usr/bin/env python3
"""Genereert plugin/manifest.json: de lijst die de Studio-plugin inleest.

Draai dit na elke wijziging in src/:
    python3 tools/gen_manifest.py
"""
import json, os, glob, hashlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

FILES = []
for path in sorted(glob.glob("src/**/*.lua", recursive=True)):
    source = open(path, encoding="utf-8").read()
    FILES.append({
        "path": path.replace(os.sep, "/"),
        "bytes": len(source.encode("utf-8")),
        "lines": source.count("\n") + 1,
        "sha1": hashlib.sha1(source.encode("utf-8")).hexdigest()[:12],
    })

manifest = {
    "name": "reality-10001",
    "version": "1.0.0",
    "generated": "tools/gen_manifest.py",
    "fileCount": len(FILES),
    "totalLines": sum(f["lines"] for f in FILES),
    "files": FILES,
}

os.makedirs("plugin", exist_ok=True)
with open("plugin/manifest.json", "w", encoding="utf-8") as handle:
    json.dump(manifest, handle, indent=2)
    handle.write("\n")

print(f"plugin/manifest.json: {len(FILES)} bestanden, {manifest['totalLines']} regels")
