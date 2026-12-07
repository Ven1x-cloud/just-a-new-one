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

# Dash = 40 studs in 2,2 seconden (glooiend, geen snap) en fly moet begrensd zijn.
for required in ("dashDistance = 40", "dashGlideTime = 2.2", "flySpeed = 38", "flyAccel = 8"):
    if required not in config:
        failures.append(f"Config.lua mist '{required}' (dash/fly-tuning weg?)")
for required in ("dashGlideTime", "dashUntil", "flySpeed", "flyAccel", "AssemblyLinearVelocity = current:Lerp"):
    if required not in parkour:
        failures.append(f"Parkour.client.lua mist '{required}' (dash-glide of fly-fix weg?)")

# Fly-bug: geen onbegrensde versnelling per frame meer.
if "12 * multiplier" in parkour:
    failures.append("Parkour.client.lua duwt de speler nog elke frame naar voren (fly-bug terug)")

# HUD: veilige-zone-badge moet weg zijn, NPC-testknop moet er zijn.
hud = (SRC / "client" / "Hud.client.lua").read_text(encoding="utf-8")
if "safeBadge" in hud:
    failures.append("Hud.client.lua heeft nog een safezone-badge (speler wilde die weg)")
for required in ("NpcButton", "Debug/SpawnNpc"):
    if required not in hud:
        failures.append(f"Hud.client.lua mist '{required}' (NPC-testknop weg?)")

# Reality Bar hoort boven-midden te staan, niet onderaan.
bar = (SRC / "client" / "RealityBar.client.lua").read_text(encoding="utf-8")
if "UDim2.new(0.5, 0, 0, 16)" not in bar:
    failures.append("RealityBar.client.lua staat niet boven-midden")
if "UDim2.new(0.5, 0, 1, -24)" in bar:
    failures.append("RealityBar.client.lua hangt nog onderaan")

# NPC-systeem + remote
if not (SRC / "server" / "Systems" / "Npc.lua").exists():
    failures.append("src/server/Systems/Npc.lua ontbreekt")
npc = (SRC / "server" / "Systems" / "Npc.lua").read_text(encoding="utf-8")
for required in ("Humanoid", "MoveTo", "TakeDamage", "npcAttackRange", "npcLifetime", "maxNpcs"):
    if required not in npc:
        failures.append(f"Npc.lua mist '{required}'")
remotes = (SRC / "shared" / "Remotes.lua").read_text(encoding="utf-8")
if "Debug/SpawnNpc" not in remotes:
    failures.append("Remotes.lua mist 'Debug/SpawnNpc'")

# Test-modus: alle woorden vrij.
if "unlockAllWords = true" not in config:
    failures.append("Config.lua: Config.Testing.unlockAllWords staat niet aan")
resolver = (SRC / "shared" / "WordResolver.lua").read_text(encoding="utf-8")
if "unlockAllWords" not in resolver:
    failures.append("WordResolver.lua negeert Config.Testing.unlockAllWords")

# Glooiend terrain: FillBlock bij bouwen, ClearRegion bij ontladen.
terrain_gen = (SRC / "server" / "World" / "TerrainGenerator.lua").read_text(encoding="utf-8")
streamer = (SRC / "server" / "World" / "ChunkStreamer.lua").read_text(encoding="utf-8")
for required in ("FillBlock", "terrainMode", "seaLevel"):
    if required not in terrain_gen:
        failures.append(f"TerrainGenerator.lua mist '{required}' (smooth terrain weg?)")
for required in ("ClearRegion", "terrainRegion"):
    if required not in streamer:
        failures.append(f"ChunkStreamer.lua mist '{required}' (terrain wordt niet opgeruimd)")
if 'terrainMode = "smooth"' not in config:
    failures.append("Config.lua: terrainMode staat niet op \"smooth\"")

# Verb-engine: ieder woord doet echt iets (geen dode bol meer).
verb_table = (SRC / "shared" / "VerbTable.lua").read_text(encoding="utf-8")
verb_lua = (SRC / "server" / "Systems" / "effects" / "verb.lua").read_text(encoding="utf-8")
effects = (SRC / "server" / "Systems" / "Effects.lua").read_text(encoding="utf-8")
main = (SRC / "server" / "Main.server.lua").read_text(encoding="utf-8")
for required in ("function VerbTable.classify", "local FAMILY", "local KEYWORDS", "local KIND_DEFAULT"):
    if required not in verb_table:
        failures.append(f"VerbTable.lua mist '{required}' (classificatie weg?)")
for required in (
    "function Verb.spawn", "Effects.register(\"verb\"",
    "VERBS.slash", "VERBS.shoot", "VERBS.explode", "VERBS.beam", "VERBS.weather",
    "VERBS.quake", "VERBS.flood", "VERBS.summon", "VERBS.freeze", "VERBS.gravity",
    "VERBS.pull", "VERBS.time", "VERBS.mind", "VERBS.invisible", "VERBS.buff",
    "VERBS.blink", "VERBS.flight", "VERBS.heal", "VERBS.loot", "VERBS.soundwave",
    "VERBS.supernova", "VERBS.prop", "VERBS.clone", "VERBS.plague", "VERBS.dispel",
):
    if required not in verb_lua:
        failures.append(f"verb.lua mist '{required}'")
if "VerbTable.classify(word)" not in effects:
    failures.append("Effects.lua gebruikt de verb-engine niet (woorden doen dan niets)")
if "require(script.Parent.effects.verb)" not in effects:
    failures.append("Effects.init laadt verb.lua niet")
if "word.duration or 0" in effects:
    failures.append("Effects.lua gebruikt duration 0: effecten verdwijnen dan na 1 seconde")
if "DespawnAfter" not in effects:
    failures.append("Effects.lua kent geen DespawnAfter (buggy/voertuig verdwijnt dan te snel)")

# === voertuigen: echt rijden ===
drive_path = SRC / "server" / "Systems" / "Drive.lua"
if not drive_path.exists():
    failures.append("src/server/Systems/Drive.lua ontbreekt (voertuigen rijden dan niet)")
drive = drive_path.read_text(encoding="utf-8") if drive_path.exists() else ""
for required in ("ThrottleFloat", "SteerFloat", "AssemblyLinearVelocity", "VectorForce", "AlignOrientation", "Drive.attach"):
    if required not in drive:
        failures.append(f"Drive.lua mist '{required}'")
core = (SRC / "server" / "Systems" / "effects" / "core.lua").read_text(encoding="utf-8")
vehicle = (SRC / "server" / "Systems" / "effects" / "vehicle.lua").read_text(encoding="utf-8")
for name, text in (("core.lua (buggy)", core), ("vehicle.lua", vehicle)):
    if "Drive.attach" not in text:
        failures.append(f"{name} koppelt de besturing niet aan Drive.attach")
    if "VehicleSeat" not in text:
        failures.append(f"{name} heeft geen VehicleSeat")
if "Bugy_" not in core or "Spoiler" not in core:
    failures.append("buggy-model mist onderdelen (het was 'blok + blok + wielen')")

# === NPC's: echte rig, zwaartekracht, achtervolgen, automatisch spawnen ===
npc = (SRC / "server" / "Systems" / "Npc.lua").read_text(encoding="utf-8")
for required in ("Motor6D", "HumanoidRootPart", "RigType", "npcAggroRange", "spawnAutomatic", "MoveTo", "TakeDamage"):
    if required not in npc:
        failures.append(f"Npc.lua mist '{required}'")
if "CanCollide = false\n\troot" not in npc and "root.CanCollide = false" not in npc:
    failures.append("NPC-root botst nog (zwaartekracht/lopen werkt dan niet)")
npc_cfg = (SRC / "shared" / "Config.lua").read_text(encoding="utf-8")
for required in ("autoSpawnNpcs = true", "autoSpawnInterval", "autoSpawnMax", "npcAggroRange", "npcChaseSpeed"):
    if required not in npc_cfg:
        failures.append(f"Config.Testing mist '{required}'")

# === beweging: geen vastzittende spelers meer ===
movement_path = SRC / "server" / "Systems" / "Movement.lua"
if not movement_path.exists():
    failures.append("src/server/Systems/Movement.lua ontbreekt (status-effecten kunnen blijven hangen)")
movement = movement_path.read_text(encoding="utf-8") if movement_path.exists() else ""
for required in ("Movement.freeze", "Movement.levitate", "Movement.slow", "Movement.release", "watchdog"):
    if required not in movement:
        failures.append(f"Movement.lua mist '{required}'")
if "Movement.init()" not in main:
    failures.append("Main.server.lua start de Movement-watchdog niet")
for required in ("Movement.freeze", "Movement.levitate", "Movement.slow"):
    if required not in verb_lua:
        failures.append(f"verb.lua gebruikt '{required}' niet (statussen blijven dan hangen)")
if "massless = true" not in verb_lua:
    failures.append("buff-aura is niet massless: de speler wordt dan loodzwaar ('bevriezen')")

# === blackhole: naar binnen trekken + schade ===
if "2600 / distance" not in verb_lua:
    failures.append("blackhole trekt niet naar het gat toe")
if "style.crush" not in verb_lua:
    failures.append("blackhole doet geen schade")
if 'if core and core.handles and core.handles[word.slug]' not in effects:
    failures.append("Effects.lua core-override ontbreekt")
core_text = (SRC / "server" / "Systems" / "effects" / "core.lua").read_text(encoding="utf-8")
if '[\"blackhole\"] = true' in core_text or '[\"tornado\"] = true' in core_text:
    failures.append("blackhole/tornado gaan nog via de disaster-handler (die duwt alleen omhoog)")

# === bomen: collision ===
decor = (SRC / "server" / "World" / "Decor.lua").read_text(encoding="utf-8")
if "trunk.CanCollide = true" not in decor:
    failures.append("boomstammen hebben geen collision")

# === snelheidsmeter in de HUD ===
hud_text = (SRC / "client" / "Hud.client.lua").read_text(encoding="utf-8")
for required in ("Speedometer", "SeatPart", "VehicleSeat"):
    if required not in hud_text:
        failures.append(f"Hud.client.lua mist '{required}' (snelheidsmeter)")

if failures:
    print("API-fouten gevonden:")
    for failure in failures:
        print("  - " + failure)
    sys.exit(1)

print(f"geen bekende API-fouten in {len(list(SRC.rglob('*.lua')))} scripts")
print("laadscherm heeft fade-filter + noodrem")
