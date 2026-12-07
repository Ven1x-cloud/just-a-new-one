#!/usr/bin/env python3
"""Test de verb-engine: doet élk woord echt iets?

Draait de echte src/shared/VerbTable.lua via een Lua-runtime over alle 10.001
woorden en controleert:
  * ieder woord krijgt een verb (geen dode woorden, geen "fallback")
  * iedere verb heeft een echte uitvoerder in effects/verb.lua
  * de families doen wat hun naam zegt (apoc-fire = vuur, weapon-gun = schot, ...)
  * losse woorden met een soort vallen terug op het gedrag van die soort
  * duur/kleur/parameters zijn zinvol
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHARED = ROOT / "src" / "shared"
VERB_LUA = ROOT / "src" / "server" / "Systems" / "effects" / "verb.lua"

try:
    import lupa
except ImportError:
    print("lupa ontbreekt; installeer met: pip install lupa --break-system-packages")
    sys.exit(1)

lua = lupa.LuaRuntime(unpack_returned_tuples=False)
lua.execute(f'package.path = "{SHARED}/?.lua;" .. package.path')
lua.execute('VerbTable = require("VerbTable")')
lua.execute('WordDatabase = require("WordDatabase")')
VerbTable = lua.globals().VerbTable
WordDatabase = lua.globals().WordDatabase

failures = []

# --- woorden inlezen -------------------------------------------------------
rows = WordDatabase.ROWS
catalog = {}
for m in re.finditer(r'\[(\d+)\] = \{ title = "(.*?)", kind = "(\w+)" \}', (SHARED / "WordDatabase.lua").read_text(encoding="utf-8")):
    catalog[int(m.group(1))] = (m.group(2), m.group(3))

words = []
for i in range(1, len(rows) + 1):
    row = rows[i]
    if row is None:
        continue
    cat_id = int(row[2] or 0)
    title, kind = catalog.get(cat_id, ("Onbekend", "active"))
    words.append({
        "slug": row[1],
        "kind": kind,
        "aliases": [],
        "persona": row[7] or "",
    })

# --- uitvoerders die echt in verb.lua staan --------------------------------
verb_source = VERB_LUA.read_text(encoding="utf-8")
executors = set(re.findall(r"function VERBS\.(\w+)\(", verb_source))
declared = set(VerbTable.VERBS.keys())
missing = declared - executors
if missing:
    failures.append(f"geen uitvoerder in verb.lua voor: {', '.join(sorted(missing))}")
if "function Verb.spawn" not in verb_source:
    failures.append("verb.lua heeft geen dispatcher (Verb.spawn)")

# --- alle woorden classificeren -------------------------------------------
from collections import Counter

def classify(slug, kind, persona=""):
    word = lua.table_from({"slug": slug, "kind": kind, "persona": persona})
    verb, spec = VerbTable.classify(word)
    return verb, spec

per_verb = Counter()
per_source = Counter()
dead = []
bad_spec = []
for w in words:
    verb, spec = classify(w["slug"], w["kind"], w["persona"])
    per_verb[verb] += 1
    per_source[spec["source"]] += 1
    if verb not in executors:
        dead.append(f'{w["slug"]} -> {verb}')
    if spec["source"] == "fallback":
        dead.append(f'{w["slug"]} -> fallback')
    if not (0 < spec["duration"] <= 600):
        bad_spec.append(f'{w["slug"]}: duur {spec["duration"]}')
    if not (0.5 <= spec["power"] <= 2.0):
        bad_spec.append(f'{w["slug"]}: power {spec["power"]}')
    if spec["color"] not in list(VerbTable.COLORS.keys()):
        bad_spec.append(f'{w["slug"]}: kleur {spec["color"]}')

if dead:
    failures.append(f"{len(dead)} woorden doen niets: " + ", ".join(dead[:10]))
if bad_spec:
    failures.append(f"{len(bad_spec)} woorden met onzin-parameters: " + ", ".join(bad_spec[:5]))

unused = executors - set(per_verb.keys())
if unused:
    failures.append(f"uitvoerders die nooit gebruikt worden: {', '.join(sorted(unused))}")

# --- families doen wat hun naam zegt --------------------------------------
expectations = [
    ("apoc-fire-tim", "kind:disaster", "weather", "fire"),
    ("apoc-ice2-nova", "kind:disaster", "freeze", None),
    ("apoc-storm-jesse", "kind:disaster", "weather", "lightning"),
    ("apoc-void-bas", "kind:disaster", "pull", None),
    ("apoc-gravity-zoe", "kind:disaster", "gravity", None),
    ("apoc-clone-piet", "kind:disaster", "clone", None),
    ("apoc-earth-kees", "kind:disaster", "quake", None),
    ("apoc-flood-max", "kind:disaster", "flood", None),
    ("apoc-plague-emma", "kind:disaster", "plague", None),
    ("buff-speed-nova", "kind:buff", "buff", "speed"),
    ("buff-ice-sam", "kind:buff", "buff", "ice"),
    ("buff-healing-jan", "kind:buff", "buff", "heal"),
    ("weapon-blade2-hugo", "kind:weapon", "slash", None),
    ("weapon-gun-kees", "kind:weapon", "shoot", None),
    ("weapon-explosive-robin", "kind:weapon", "explode", None),
    ("weapon-energy-bas", "kind:weapon", "beam", "energy"),
    ("building-house-piet", "kind:structure", "build", None),
    ("building-castle-god", "kind:structure", "build", None),
    ("creature-dragon-god", "kind:creature", "summon", "dragon"),
    ("creature-pet-zorro", "kind:creature", "summon", "pet"),
    ("power-teleport-klaas", "kind:power", "blink", None),
    ("power-stealth-groot", "kind:power", "invisible", None),
    ("power-ultimate-kees", "kind:power", "supernova", None),
    ("item-potion-milo", "kind:item", "heal", None),
    ("item-treasure-sem", "kind:item", "loot", None),
    ("event-music-nova", "kind:event", "soundwave", None),
    ("event-weather-thijs", "kind:event", "weather", None),
    ("vehicle-boat-ijs", "kind:vehicle", "vehicle", "boat"),
    ("vehicle-plane-jan", "kind:vehicle", "aircraft", "plane"),
    ("trap-spike-eva", "kind:trap", "device", "trap"),
    ("shield-barrier-max", "kind:shield", "device", "shield"),
    ("gadget-booster-nova", "kind:gadget", "flight", None),
    ("dragon", "kind:summon", "summon", "dragon"),
    ("vliegtuig", "kind:vehicle", None, None),
    ("teleport", "kind:power", "blink", None),
    ("invisible", "kind:power", "invisible", None),
    ("tornado", "kind:disaster", "pull", "tornado"),
    ("blackhole", "kind:disaster", "pull", "blackhole"),
    ("apoc-void-jax", "kind:disaster", "pull", "blackhole"),
    ("earthquake", "kind:disaster", "quake", None),
    ("laser", "kind:weapon", "beam", "laser"),
    ("meteor", "kind:weapon", "strike", None),
    ("zwaard", "kind:weapon", "slash", None),
    ("pizza", "kind:active", "heal", None),
    ("potion", "kind:item", "heal", None),
    ("speed", "kind:mobility", "buff", "speed"),
    ("wall", "kind:structure", "build", None),
    ("piano", "kind:event", "soundwave", None),
    ("soccerball", "kind:event", "sport", None),
    ("firetruck", "kind:active", "vehicle", None),
    ("speedboat", "kind:active", "vehicle", None),
    ("walrus", "kind:active", "summon", None),
    ("fridge", "kind:active", "prop", None),
    ("coffee", "kind:active", "heal", None),
    ("tanks", "kind:active", "vehicle", None),
    ("iceberg", "kind:active", "freeze", None),
    ("rainbow", "kind:active", "lightshow", None),
]

for slug, kind_tag, want_verb, want_param in expectations:
    kind = kind_tag.split(":", 1)[1]
    verb, spec = classify(slug, kind)
    if want_verb and verb != want_verb:
        failures.append(f"{slug}: verwacht {want_verb}, kreeg {verb}")
    if want_param and spec["param"] != want_param:
        failures.append(f"{slug}: verwacht param {want_param}, kreeg {spec['param']}")

# --- rapport ---------------------------------------------------------------
print(f"woorden: {len(words)}  verb's: {len(per_verb)}  bronnen: " +
      ", ".join(f"{k}={v}" for k, v in per_source.most_common()))
print("top verb's: " + ", ".join(f"{v}({c})" for v, c in per_verb.most_common(12)))
real = len(words) - per_verb.get("prop", 0)
print(f"woorden met een eigen actie: {real}/{len(words)} ({100 * real / len(words):.1f}%)")

if failures:
    print("\nVerb-fouten:")
    for failure in failures:
        print("  - " + failure)
    sys.exit(1)

print("elk woord doet iets: classificatie + uitvoerder kloppen")
