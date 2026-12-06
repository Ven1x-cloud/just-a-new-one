#!/usr/bin/env python3
"""Zoekt naar Roblox-API-fouten die je pas in Studio ziet.

Deze test bestaat omdat een verkeerde eigenschap (zoals MagnitudeSquared, dat
Unity is en geen Roblox) elke frame een error spammt en de game onbruikbaar
maakt. Beter hier falen dan in Studio.
"""
from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src"

BANNED = {
    "MagnitudeSquared": "bestaat niet op Vector3; gebruik dx*dx+dy*dy+dz*dz",
    "Vector3.Unit": "bestaat niet; gebruik v.Unit (hoofdletter U op de vector)",
    ".magnitude": "Lua is hoofdlettergevoelig: gebruik .Magnitude",
    "WaitForChild()": "WaitForChild heeft een naam nodig",
    "game.Workspace.CurrentCamera;": "camera kan wisselen; pak hem via Workspace.CurrentCamera",
}

failures: list[str] = []

for path in sorted(SRC.rglob("*.lua")):
    text = path.read_text(encoding="utf-8")
    for token, hint in BANNED.items():
        for lineno, line in enumerate(text.splitlines(), 1):
            stripped = line.strip()
            if token in line and not stripped.startswith("--"):
                # commentaar-regels slaan we over, code niet
                if token == "MagnitudeSquared" and "--" in line.split(token)[0]:
                    continue
                failures.append(f"{path.relative_to(ROOT)}:{lineno}: '{token}' -> {hint}")

# Het laadscherm moet zichzelf altijd kunnen opruimen.
loading = (SRC / "client" / "LoadingScreen.client.lua").read_text(encoding="utf-8")
for required in ("destroyNow", "fadeOutAndDestroy", "task.delay"):
    if required not in loading:
        failures.append(f"LoadingScreen.client.lua mist '{required}' (laadscherm kan blijven staan)")

# Elke Tween moet door de fade()-helper lopen, anders crasht hij op een
# eigenschap die het object niet heeft.
if "function fade(" not in loading:
    failures.append("LoadingScreen.client.lua mist de fade()-helper met eigenschap-filter")

# Dash moet bestaan en op Q + dubbel-W zitten (speler vroeg hier expliciet om).
parkour = (SRC / "client" / "Parkour.client.lua").read_text(encoding="utf-8")
config = (SRC / "shared" / "Config.lua").read_text(encoding="utf-8")
for required in ("Enum.KeyCode.Q", "local function dash()"):
    if required not in parkour:
        failures.append(f"Parkour.client.lua mist '{required}' (dash weggevallen?)")
for required in ("dashCooldown", "dashSpeed", "dashAirBoost"):
    if required not in config:
        failures.append(f"Config.lua mist '{required}'")

if failures:
    print("API-fouten gevonden:")
    for failure in failures:
        print("  - " + failure)
    sys.exit(1)

print(f"geen bekende API-fouten in {len(list(SRC.rglob('*.lua')))} scripts")
print("laadscherm heeft fade-filter + noodrem")
