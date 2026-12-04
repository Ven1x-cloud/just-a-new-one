#!/usr/bin/env python3
"""Bouwt build/Reality10001.rbxlx: een compleet Roblox-place-bestand.

Waarom dit bestaat:
    De Studio-plugin moet eerst geïnstalleerd worden (Plugins-map, herstart).
    Een .rbxlx bestand hoef je alleen te openen: dubbelklikken en klaar.

Output:
    place/Reality10001.rbxlx   <- openen in Studio en op Play drukken

Gebruik:
    python3 tools/build_place.py
"""
import os, glob, html

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

OUT = "place/Reality10001.rbxlx"

# ---------------------------------------------------------------- verzamelen
def classify(rel_path):
    """src/shared/Fuzzy.lua -> (chain, name, className)"""
    parts = rel_path.split("/")
    root = parts[1]
    rest = "/".join(parts[2:])
    if not rest.endswith(".lua"):
        return None

    if rest.endswith(".server.lua"):
        cls = "Script"
        rest = rest[: -len(".server.lua")]
    elif rest.endswith(".client.lua"):
        cls = "LocalScript"
        rest = rest[: -len(".client.lua")]
    else:
        cls = "ModuleScript"
        rest = rest[: -len(".lua")]

    segments = rest.split("/")
    name = segments[-1]
    folders = segments[:-1]

    if root == "shared":
        chain = ["ReplicatedStorage", "shared"] + folders
    elif root == "server":
        chain = ["ServerScriptService"] + folders
    elif root == "client":
        chain = ["StarterPlayer", "StarterPlayerScripts"] + folders
    else:
        return None
    return chain, name, cls


files = []
for path in sorted(glob.glob("src/**/*.lua", recursive=True)):
    path = path.replace(os.sep, "/")
    info = classify(path)
    if info is None:
        continue
    chain, name, cls = info
    files.append({
        "path": path,
        "chain": chain,
        "name": name,
        "class": cls,
        "source": open(path, encoding="utf-8").read(),
    })

print(f"{len(files)} scripts gevonden")

# ---------------------------------------------------------------- XML-bouw
class Node:
    """Klein hulpje: een Roblox-instance in XML."""

    _ref = 0

    def __init__(self, cls, name=None, props=None):
        Node._ref += 1
        self.ref = f"RBX{Node._ref:08X}"
        self.cls = cls
        self.name = name or cls
        self.props = props or {}
        self.children = []

    def add(self, child):
        self.children.append(child)
        return child

    def to_xml(self, indent=0):
        pad = "\t" * indent
        lines = [f'{pad}<Item class="{self.cls}" referent="{self.ref}">', f"{pad}\t<Properties>"]
        lines.append(f'{pad}\t\t<string name="Name">{html.escape(self.name)}</string>')
        for tag, value in self.props.items():
            lines.append(f"{pad}\t\t{value}")
        lines.append(f"{pad}\t</Properties>")
        for child in self.children:
            lines.append(child.to_xml(indent + 1))
        lines.append(f"{pad}</Item>")
        return "\n".join(lines)


def prop_source(source):
    return f'<ProtectedString name="Source">{html.escape(source)}</ProtectedString>'


def prop_bool(name, value):
    return f'<bool name="{name}">{"true" if value else "false"}</bool>'


def prop_vector3(name, x, y, z):
    return f'<Vector3 name="{name}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z></Vector3>'


def prop_cframe(name, x, y, z):
    return (
        f'<CoordinateFrame name="{name}">'
        f"<X>{x}</X><Y>{y}</Y><Z>{z}</Z>"
        "<R00>1</R00><R01>0</R01><R02>0</R02>"
        "<R10>0</R10><R11>1</R11><R12>0</R12>"
        "<R20>0</R20><R21>0</R21><R22>1</R22>"
        "</CoordinateFrame>"
    )


# services
workspace = Node("Workspace", "Workspace")

spawn = Node("SpawnLocation", "Spawn")
spawn.props["Anchored"] = prop_bool("Anchored", True)
spawn.props["Neutral"] = prop_bool("Neutral", True)
workspace.add(spawn)

replicated = Node("ReplicatedStorage", "ReplicatedStorage")
server = Node("ServerScriptService", "ServerScriptService")
starter_player = Node("StarterPlayer", "StarterPlayer")
starter_scripts = Node("StarterPlayerScripts", "StarterPlayerScripts")
starter_player.add(starter_scripts)

TARGETS = {
    "ReplicatedStorage": replicated,
    "ServerScriptService": server,
    "StarterPlayer": starter_player,
}

# Bestaande services die al een echte Instance hebben (geen Folder maken!)
EXISTING = {
    ("StarterPlayer", "/StarterPlayerScripts"): starter_scripts,
}

folders = {}
for entry in files:
    parent = TARGETS[entry["chain"][0]]
    chain_rest = entry["chain"][1:]
    path_key = ""
    for segment in chain_rest:
        path_key += "/" + segment
        key = (entry["chain"][0], path_key)
        if key not in folders:
            existing = EXISTING.get(key)
            if existing is not None:
                folders[key] = existing
            else:
                folder = Node("Folder", segment)
                parent.add(folder)
                folders[key] = folder
        parent = folders[key]

    script = Node(entry["class"], entry["name"])
    script.props["Source"] = prop_source(entry["source"])
    parent.add(script)

root = (
    '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
    'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
    'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
    + workspace.to_xml(1) + "\n"
    + replicated.to_xml(1) + "\n"
    + server.to_xml(1) + "\n"
    + starter_player.to_xml(1) + "\n"
    + "</roblox>\n"
)

os.makedirs("place", exist_ok=True)
with open(OUT, "w", encoding="utf-8") as handle:
    handle.write(root)

size_kb = os.path.getsize(OUT) // 1024
print(f"{OUT}: {size_kb} KB, {len(folders)} folders, {len(files)} scripts")
