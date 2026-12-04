#!/usr/bin/env python3
"""Test de fuzzy woord-detectie (src/shared/*.lua) met echte Lua via lupa.

Draait dezelfde code die in Roblox komt. Gebruik: python3 tools/test_fuzzy.py
"""
import sys, os, time
import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHARED = os.path.join(ROOT, "src", "shared")

lua = lupa.LuaRuntime(unpack_returned_tuples=False)
lua.execute(f'package.path = "{SHARED}/?.lua;" .. package.path')

def require(name):
    mod = lua.eval(f'require("{name}")')
    # Lua 5.4 geeft (module, pad) terug; wij willen alleen de module
    return mod[0] if isinstance(mod, tuple) else mod

Fuzzy = require("Fuzzy")
Resolver = require("WordResolver")

resolver = Resolver.new()
_resolve = lua.eval('function(r, q, lvl) return r:resolve(q, { level = lvl }) end')
print(f"database: {resolver.count} woorden geladen")

fails = []


def check(query, expected, level=99, expect_status=None):
    res = _resolve(resolver, query, level)
    status = res["status"]
    word = res["word"]
    slug = word["slug"] if word is not None else None
    if isinstance(expected, tuple):
        ok = slug in expected
    else:
        ok = slug == expected
    if expect_status and status != expect_status:
        ok = False
    if not ok:
        matches = []
        for i in range(1, 7):
            m = res["matches"][i]
            if m is None:
                break
            matches.append(f"{m['word']['slug']}={m['score']:.3f}")
        fails.append((query, expected, slug, status, matches))
        print(f"FAIL  {query!r:28} -> {slug!r} ({status})  verwacht {expected!r}  [{', '.join(matches)}]")
    else:
        print(f"ok    {query!r:28} -> {slug!r} ({status}, {res['score'] or 0:.3f})")


print("\n=== exact ===")
check("bugy", "bugy")
check("fly", "fly")

print("\n=== typefouten (de kern van de feature) ===")
check("bugi", "bugy")
check("bugey", "bugy")
check("buggy", "bugy")
check("bugyy", "bugy")
check("bugy.", "bugy")
check("BUGY", "bugy")
check(" bugy ", "bugy")
check("flly", "fly")
check("fyl", "fly")
check("b lackhole", "blackhole")
check("blakchole", "blackhole")
check("minecraf", "minecraft")
check("creativ", "creative")

print("\n=== spaties & streepjes ===")
check("buff speed jesse", "buff-speed-jesse")
check("buffspeedjesse", "buff-speed-jesse")
check("buff-speed-jesi", "buff-speed-jesse")
check("apoc fire tim", "apoc-fire-tim")
check("apocfiretim", "apoc-fire-tim")
check("drone mini zorro", "drone-mini-zorro")
check("mech titan jan", "mech-titan-jan")

print("\n=== synoniemen (Nederlands/Engels) ===")
check("vliegtuig", "plane")
check("auto", ("vehicle-car", "vehicle-car-cosmic"))
check("hack", "iq")
check("basis", ("base domain expention", "base domain expansion"))
check("superstrong", "superstrengt")

print("\n=== level-gating ===")
# zoek een woord met een echte level-eis
locked_slug = None
for i in range(1, resolver.count + 1):
    e = lua.eval('function(r, i) return r:get(i) end')(resolver, i)
    if e is not None and (e["level"] or 0) > 0:
        locked_slug = e["slug"]
        locked_level = e["level"]
        break
check(locked_slug, locked_slug, level=0, expect_status="locked")
check(locked_slug, locked_slug, level=locked_level + 5, expect_status="cast")

print("\n=== onzin moet GEEN match geven ===")
for garbage in ["asdfghjkl", "qqqqqq", "zzzzzzzz"]:
    r = _resolve(resolver, garbage, 99)
    if r["status"] != "none":
        w = r["word"]["slug"] if r["word"] is not None else None
        fails.append((garbage, None, w, r["status"], []))
        print(f"FAIL  {garbage!r} gaf onterecht {w!r}")
    else:
        print(f"ok    {garbage!r:28} -> none")

print("\n=== snelheid: 2000 willekeurige typefouten ===")
samples = []
for i in range(1, 2001):
    e = lua.eval('function(r, i) return r:get(i) end')(resolver, i)
    if e is None:
        continue
    slug = e["slug"]
    if len(slug) < 6:
        continue
    # typische fout: haal een letter weg + zet er eentje bij
    pos = len(slug) // 2
    typo = slug[:pos] + slug[pos + 1:] + "x"
    samples.append((slug, typo))

t0 = time.time()
good = 0
for original, typo in samples:
    r = _resolve(resolver, typo, 99)
    w = r["word"]
    if w is not None and w["slug"] == original:
        good += 1
dt = time.time() - t0
rate = 100.0 * good / max(len(samples), 1)
print(f"{good}/{len(samples)} typefouten correct herkend ({rate:.1f}%) in {dt*1000:.0f} ms "
      f"({dt*1000/max(len(samples),1):.2f} ms per zoekopdracht)")

if fails:
    print(f"\n{len(fails)} test(s) gefaald")
    sys.exit(1)
print("\nAlle tests geslaagd.")
