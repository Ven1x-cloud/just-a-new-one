#!/usr/bin/env python3
"""Genereert src/shared/WordDatabase.lua uit de 20 WORDS_*.md bestanden."""
import re, glob, os

FILES = ["WORDS_500.md","WORDS_0501_1000.md","WORDS_1001_1500.md","WORDS_1501_2000.md",
         "WORDS_2001_2500.md","WORDS_2501_3000.md","WORDS_3001_3500.md","WORDS_3501_4000.md",
         "WORDS_4001_4500.md","WORDS_4501_5000.md","WORDS_5001_5500.md","WORDS_5501_6000.md",
         "WORDS_6001_6500.md","WORDS_6501_7000.md","WORDS_7001_7500.md","WORDS_7501_8000.md",
         "WORDS_8001_8500.md","WORDS_8501_9000.md","WORDS_9001_9500.md","WORDS_9501_10001.md"]

def kind_for(catnum, title):
    t = title.lower()
    rules = [
        # specifiek eerst
        ("buff", "buff"),
        ("apocalyps", "disaster"),
        ("drone", "drone"),
        ("mech", "mech"),
        ("wapen", "weapon"),
        ("weapons", "weapon"),
        ("gebouw", "structure"),
        ("building", "structure"),
        ("creature", "creature"),
        ("item", "item"),
        ("event", "event"),
        ("trap", "trap"),
        ("portal", "portal"),
        ("shield", "shield"),
        ("gadget", "gadget"),
        ("power", "power"),
        ("mobiliteit", "mobility"),
        ("parkour", "mobility"),
        ("chemie", "element"),
        ("element", "element"),
        ("natuurramp", "disaster"),
        ("basis", "structure"),
        ("iq", "power"),
        ("meme", "summon"),
        ("mythic", "summon"),
        ("motor", "bike"),
        ("fiets", "bike"),
        ("bike", "bike"),
        ("jetski", "boat"),
        ("onderzee", "boat"),
        ("boot", "boat"),
        ("boat", "boat"),
        ("trein", "train"),
        ("metro", "train"),
        ("tram", "train"),
        ("tank", "tank"),
        ("hovercraft", "aircraft"),
        ("vliegtuig", "aircraft"),
        ("luchtvaart", "aircraft"),
        ("vlieg", "aircraft"),
        ("ruimte", "rocket"),
        ("raket", "rocket"),
        ("bouw", "construction"),
        ("voertuig", "vehicle"),
        ("bus", "vehicle"),
        ("auto", "car"),
        ("klassiek", "car"),
        ("offroad", "car"),
    ]
    for key, kind in rules:
        if key in t:
            return kind
    if catnum <= 10:
        return "mobility"
    if catnum <= 20:
        return "vehicle"
    if catnum <= 30:
        return "counter"
    if catnum <= 60:
        return "active"
    if catnum <= 70:
        return "aircraft"
    if catnum <= 90:
        return "vehicle"
    if catnum <= 100:
        return "mech" if catnum >= 96 else "drone"
    if catnum <= 120:
        return "disaster"
    if catnum <= 140:
        return "buff"
    return "active"

categories = {}
rows = []
seen_slugs = set()

for path in FILES:
    text = open(path, encoding="utf-8").read()
    current_cat = None
    for line in text.split("\n"):
        hm = re.match(r"^## (?:Categorie (\d+):)?\s*(.+)$", line)
        if hm and line.startswith("## "):
            num = int(hm.group(1)) if hm.group(1) else 0
            title = hm.group(2).strip()
            title = re.sub(r"\s*\([^)]*\)\s*$", "", title).strip()
            current_cat = num
            categories[num] = {"title": title, "kind": kind_for(num, title)}
            continue
        m = re.match(r"^(\d+)\.\s+(.+)$", line)
        if not m:
            continue
        num = int(m.group(1))
        body = m.group(2)
        slugs = [s.lower() for s in re.findall(r"\*\*`([^`]+)`\*\*", body)]
        if not slugs:
            continue
        slug = slugs[0]
        aliases = [s for s in slugs[1:] if s != slug]

        lvl = None
        lm = re.search(r"\(Lv\.\s*(\d+)\)", body)
        if lm:
            lvl = int(lm.group(1))
        else:
            lm = re.search(r"(?:Vereist:\s*)?Word Level\s*(\d+)\+?", body)
            if lm:
                lvl = int(lm.group(1))

        dur = None
        dm = re.search(r"Duur:\s*(\d+)\s*s", body)
        if dm:
            dur = int(dm.group(1))

        rng = None
        rm = re.search(r"Max Range:\s*([\d.]+)\s*chunks", body)
        if rm:
            rng = float(rm.group(1))

        persona = ""
        pm = re.search(r'Naam:\s*([^\s".]+)\s*"([^"]+)"', body)
        if pm:
            persona = pm.group(1) + ' "' + pm.group(2) + '"'
        else:
            pm = re.search(r"Bijnaam:\s*«([^»]+)»", body)
            if pm:
                persona = "«" + pm.group(1) + "»"

        if slug in seen_slugs:
            raise SystemExit("duplicate slug: " + slug)
        seen_slugs.add(slug)
        rows.append({
            "num": num, "slug": slug, "cat": current_cat, "lvl": lvl, "dur": dur,
            "rng": rng, "alias": aliases, "persona": persona,
        })

print("rows:", len(rows), "categories:", len(categories))

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

out = []
out.append("--!nolint")
out.append("-- WordDatabase.lua  (AUTOMATISCH GEGENEREERD - niet handmatig aanpassen)")
out.append("-- Bron: WORDS_*.md (10.001 woorden). Regenereer met tools/build_word_database.py")
out.append("--")
out.append("-- Rij-formaat (compact, om geheugen te sparen):")
out.append('--   { slug, catId, level, durationSec, maxRangeChunks, "alias1|alias2", persona }')
out.append("")
out.append("local WordDatabase = {}")
out.append("")
out.append("WordDatabase.CATEGORIES = {")
for num in sorted(categories):
    c = categories[num]
    out.append("  [%d] = { title = %s, kind = %s }," % (num, lua_str(c["title"]), lua_str(c["kind"])))
out.append("}")
out.append("")
out.append("WordDatabase.ROWS = {")
for r in rows:
    out.append("  {%s,%d,%s,%s,%s,%s,%s}," % (
        lua_str(r["slug"]), r["cat"] or 0,
        str(r["lvl"]) if r["lvl"] is not None else "nil",
        str(r["dur"]) if r["dur"] is not None else "nil",
        ("%.3f" % r["rng"]) if r["rng"] is not None else "nil",
        lua_str("|".join(r["alias"])),
        lua_str(r["persona"]),
    ))
out.append("}")
out.append("")
out.append("WordDatabase.COUNT = %d" % len(rows))
out.append("")
out.append("return WordDatabase")
out.append("")

os.makedirs("src/shared", exist_ok=True)
open("src/shared/WordDatabase.lua", "w", encoding="utf-8").write("\n".join(out))
print("written src/shared/WordDatabase.lua", os.path.getsize("src/shared/WordDatabase.lua") // 1024, "KB")

# stats
from collections import Counter
print("kinds:", Counter(v["kind"] for v in categories.values()).most_common())
print("with level:", sum(1 for r in rows if r["lvl"] is not None))
print("with duration:", sum(1 for r in rows if r["dur"] is not None))
print("with range:", sum(1 for r in rows if r["rng"] is not None))
print("with persona:", sum(1 for r in rows if r["persona"]))
