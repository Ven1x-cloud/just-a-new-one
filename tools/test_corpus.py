#!/usr/bin/env python3
"""Regressietest: elk van de 10.001 woorden moet zichzelf exact terugvinden."""
import os, sys, time
import lupa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHARED = os.path.join(ROOT, "src", "shared")

lua = lupa.LuaRuntime()
lua.execute(f'package.path = "{SHARED}/?.lua;" .. package.path')

def require(name):
    mod = lua.eval(f'require("{name}")')
    return mod[0] if isinstance(mod, tuple) else mod

Resolver = require("WordResolver")
resolver = Resolver.new()
resolve = lua.eval('function(r, q, lvl) return r:resolve(q, { level = lvl }) end')
get = lua.eval('function(r, i) return r:get(i) end')

total = resolver.count
fails = []
t0 = time.time()
for i in range(1, total + 1):
    entry = get(resolver, i)
    if entry is None:
        continue
    slug = entry["slug"]
    res = resolve(resolver, slug, 99)
    word = res["word"]
    got = word["slug"] if word is not None else None
    if got != slug or res["status"] != "cast":
        fails.append((slug, got, res["status"]))

dt = time.time() - t0
print(f"{total - len(fails)}/{total} woorden exact teruggevonden in {dt:.1f}s")
for f in fails[:20]:
    print("FAIL", f)
sys.exit(1 if fails else 0)
