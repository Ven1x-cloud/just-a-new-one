#!/usr/bin/env python3
"""Structuurtest voor place/Reality10001.rbxlx.

Vangt de klassieke fout: LocalScripts die in een gewone Folder staan
(ze draaien dan nooit) of een dubbele StarterPlayerScripts.
"""
import os, sys
import xml.etree.ElementTree as ET

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

tree = ET.parse("place/Reality10001.rbxlx")
root = tree.getroot()
fails = []

def name_of(item):
    el = item.find("Properties/string")
    return el.text if el is not None else ""

def walk(item, path=""):
    name = name_of(item)
    p = (path + "/" + name) if name else path
    yield item, (p or "/")
    for child in item.findall("Item"):
        yield from walk(child, p)

nodes = list(walk(root))

# 1. precies één StarterPlayerScripts, van de juiste class
sps = [(i, p) for i, p in nodes if name_of(i) == "StarterPlayerScripts"]
classes = [i.get("class") for i, _ in sps]
print("StarterPlayerScripts:", len(sps), classes)
if len(sps) != 1 or classes[0] != "StarterPlayerScripts":
    fails.append("er moet precies één StarterPlayerScripts (class StarterPlayerScripts) zijn")

# 2. alle LocalScripts daarin
local_path = sps[0][1] if sps else ""
localscripts = [(name_of(i), p) for i, p in nodes if i.get("class") == "LocalScript"]
print(f"LocalScripts: {len(localscripts)}")
for name, path in localscripts:
    print(f"  {name:14} {path}")
    if not path.startswith(local_path + "/"):
        fails.append(f"LocalScript {name} staat niet in StarterPlayerScripts ({path})")

# 3. alle Scripts in ServerScriptService
for i, p in nodes:
    if i.get("class") == "Script":
        print(f"  Script: {name_of(i):14} {p}")
        if not p.startswith("/ServerScriptService"):
            fails.append(f"Script {name_of(i)} staat niet in ServerScriptService")

# 4. module-scripts op de juiste plek
modules = [(name_of(i), p) for i, p in nodes if i.get("class") == "ModuleScript"]
print(f"ModuleScripts: {len(modules)}")
for name, path in modules:
    if not (path.startswith("/ReplicatedStorage/shared/") or path.startswith("/ServerScriptService/")):
        fails.append(f"ModuleScript {name} staat op een onverwachte plek: {path}")

# 5. aantal scripts gelijk aan het manifest
import json
manifest = json.load(open("plugin/manifest.json"))
expected = manifest["fileCount"]
total = len(localscripts) + len(modules) + sum(1 for i, _ in nodes if i.get("class") == "Script")
print(f"scripts in place: {total}, in manifest: {expected}")
if total != expected:
    fails.append(f"place heeft {total} scripts, manifest verwacht {expected}")

if fails:
    print("\n" + str(len(fails)) + " probleem(en):")
    for f in fails:
        print(" -", f)
    sys.exit(1)
print("\nPlace-structuur klopt.")
