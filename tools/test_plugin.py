#!/usr/bin/env python3
"""Test de Studio-plugin zonder Studio: pad-classificatie + manifest-freshness."""
import os, sys, json, hashlib
import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)

lua = lupa.LuaRuntime()
src = open("plugin/RealitySync.plugin.lua", encoding="utf-8").read()
P = lua.eval("function(s) return (load(s, 'plugin'))() end")(src)

fails = []

def classify(path):
    return lua.eval("function(P, p) return P.classify(p) end")(P, path)

cases = {
    "src/shared/Fuzzy.lua": ("ReplicatedStorage/shared/Fuzzy", "ModuleScript"),
    "src/shared/WordDatabase.lua": ("ReplicatedStorage/shared/WordDatabase", "ModuleScript"),
    "src/server/Main.server.lua": ("ServerScriptService/Main", "Script"),
    "src/server/World/Seed.lua": ("ServerScriptService/World/Seed", "ModuleScript"),
    "src/server/Systems/effects/core.lua": ("ServerScriptService/Systems/effects/core", "ModuleScript"),
    "src/client/Hud.client.lua": ("StarterPlayer/StarterPlayerScripts/Hud", "LocalScript"),
}

for path, (expected_chain, expected_class) in cases.items():
    info = classify(path)
    if info is None:
        fails.append(f"{path}: geen classificatie")
        continue
    chain = "/".join(info["chain"][i] for i in range(1, len(info["chain"]) + 1))
    full = f"{chain}/{info['name']}"
    ok = full == expected_chain and info["className"] == expected_class
    print(("ok   " if ok else "FAIL ") + f"{path:44} -> {full} ({info['className']})")
    if not ok:
        fails.append(f"{path}: {full} ({info['className']}) != {expected_chain} ({expected_class})")

for path in ["README.md", "docs/PROJECT_MAP.md", "WORDS_500.md", "tools/gen_manifest.py"]:
    info = classify(path)
    ok = info is None
    print(("ok   " if ok else "FAIL ") + f"{path:44} -> {'overgeslagen' if ok else 'ONTERECHT GEÏMPORTEERD'}")
    if not ok:
        fails.append(f"{path} had overgeslagen moeten worden")

# manifest-freshness: elk bestand in src/ moet in het manifest staan met juiste sha
manifest = json.load(open("plugin/manifest.json"))
by_path = {f["path"]: f for f in manifest["files"]}
actual = []
for dirpath, _, names in os.walk("src"):
    for name in names:
        if name.endswith(".lua"):
            actual.append(os.path.join(dirpath, name).replace(os.sep, "/"))

missing = [p for p in actual if p not in by_path]
stale = []
for path, entry in by_path.items():
    if not os.path.exists(path):
        stale.append(path + " (bestaat niet meer)")
        continue
    sha = hashlib.sha1(open(path, "rb").read()).hexdigest()[:12]
    if sha != entry["sha1"]:
        stale.append(path + " (sha verschilt)")

print(f"\nmanifest: {len(by_path)} bestanden, repo heeft {len(actual)} .lua bestanden")
if missing:
    fails.append("niet in manifest: " + ", ".join(missing))
if stale:
    fails.append("verouderd manifest: " + ", ".join(stale))
print("manifest up-to-date:", not missing and not stale)

# plan: alle manifest-bestanden moeten een geldige bestemming hebben
plan = lua.eval("""
function(P, paths)
	local manifest = { files = {} }
	for i, path in ipairs(paths) do
		manifest.files[i] = { path = path }
	end
	return P.planFromManifest(manifest)
end
""")(P, lua.table_from(list(by_path.keys())))
print(f"plan: {len(plan)} van {len(by_path)} bestanden hebben een bestemming")
if len(plan) != len(by_path):
    fails.append("plan mist bestanden")

if fails:
    print("\n" + str(len(fails)) + " probleem(en):")
    for f in fails:
        print(" -", f)
    sys.exit(1)
print("\nAlle plugin-tests geslaagd.")
