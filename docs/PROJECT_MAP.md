# Project Map — "welk ding heet hoe en waar staat het?"

Dit is de afspraak tussen **designnamen** (zoals ze in `GAME_DESIGN.md` staan) en
de **echte bestanden** in de repo. Alles wat in het spel bestaat heeft precies
één naam en één eigenaar.

---

## 1. Waarom geen losse `script.txt` / `gui.txt` bestanden?

Jij stelde voor: *"naam van de dinges + hoe het in de game gaat heten (dinges2,
script.txt)"*. Dat werkt, maar het heeft drie nadelen:

| Losse txt-bestanden | Rojo + `.lua` (wat we nu doen) |
|---|---|
| Je moet handmatig partijen/GUI's in Studio namaken | Bestanden worden automatisch de juiste `Script` / `LocalScript` / `ModuleScript` |
| Naam en bestand raken uit sync | De bestandsnaam *is* de naam in de game |
| Geen syntax-check, geen tests | `tools/test_fuzzy.py` draait de échte code |

Daarom gebruiken we **Rojo**, met deze conventies:

| Bestandssuffix | Wordt in Roblox | Voorbeeld |
|---|---|---|
| `*.server.lua` | `Script` (server) | `Main.server.lua` → `ServerScriptService.Main` |
| `*.client.lua` | `LocalScript` (client) | `RealityBar.client.lua` → `StarterPlayerScripts.RealityBar` |
| `*.lua` | `ModuleScript` | `Fuzzy.lua` → `ReplicatedStorage.shared.Fuzzy` |

**Parts bestaan niet als bestand.** Ze worden in code gemaakt met
`shared/Build.lua` (`Build.part{...}`). Daarom hoef je nooit een `.part` of
`.rbxm` te exporteren — de code is de bron van waarheid. Dat is ook de reden dat
Total Freeze werkt: elk deel is een Instance met Attributes.

---

## 2. De volledige naam-tabel

### GUI's en knoppen (client)

| In-game naam | Soort | Bestand | Wat het doet |
|---|---|---|---|
| `RealityBarGui` | `ScreenGui` | `src/client/RealityBar.client.lua` | Hoofd-GUI van de Reality Bar |
| `RealityBarGui.Panel` | `Frame` | idem | Het balkje **boven-midden** (top-center, `AnchorPoint 0.5,0`) |
| `RealityBarGui.Panel.Charges` | `Frame` | idem | 3 pips + cooldown-tekst |
| `RealityBarGui.Panel.Charges.Pip1..3` | `Frame` (rond) | idem | Donkerrode charge-stip |
| `RealityBarGui.Panel.Charges.Cooldown` | `TextLabel` | idem | Timer onder de stippen: "volgende charge over 12.4s" |
| `HudGui.ShopButton` | `TextButton` | `src/client/Hud.client.lua` | Winkelknop rechtsboven (inhoud = stage 4) |
| `HudGui.ShopButton.Dot` | `Frame` | idem | Donkerrood indicator-stipje |
| `RealityBarGui.Panel.Input` | `TextBox` | idem | Hier typ je het woord |
| `RealityBarGui.Panel.Hints.Hint1..6` | `TextButton` | idem | Keuzemenu bij twijfel (1-6) |
| `RealityBarGui.Panel.Toast` | `TextLabel` | idem | Resultaat / foutmelding |
| `RealityBarGui.FuzzyBadge` | `TextLabel` | idem | "fuzzy match 87% → bugy" |
| `HudGui` | `ScreenGui` | `src/client/Hud.client.lua` | Level, xp, geld, sector |
| `HudGui.LevelPanel` | `Frame` | idem | Word Level + xp-balk |
| `HudGui.WorldPanel` | `Frame` | idem | `Sector 3,-2 · lokaal …` |
| `HudGui.NpcButton` | `TextButton` | idem | Testknop "NPC +": spawnt een NPC (zie `Npc.lua`) |
| `HudGui.Speedometer` | `Frame` + `Value`/`Unit`/`Fill` | idem | Snelheid in km/h zodra je in een `VehicleSeat` zit |
| `HudGui.Buffs` | `Frame` | idem | Buff-chips per element |
| `IqGui` | `ScreenGui` | `src/client/Iq.client.lua` | Blauwe hack-overlay |
| `IqGui.Panel` | `Frame` | idem | Tactische info |
| `IqGui.SpeedSlider` | `Frame` | idem | Snelheids-slider boven 6x |
| `IqGui.*.IqTag` | `BillboardGui` | idem | Naamkaartje boven effecten |
| `IqGui.*.IqHighlight` | `Highlight` | idem | X-Ray door muren (Lv. 8+) |
| `LoadingGui` | `ScreenGui` | `src/client/LoadingScreen.client.lua` | Laadscherm (sterren + thumbnail + voortgang) |
| `LoadingGui.Background` | `Frame` | idem | Donkere ruimte met 90 sterren |
| `LoadingGui.Thumbnail` | `Frame` + `ImageLabel.Art` | idem | Jouw thumbnail (16:9, `LoadingImageId`) |
| `LoadingGui.BarBack` / `.Fill` | `Frame` | idem | Voortgangsbalk (1/7 … 7/7) |
| `LoadingGui.Step` / `.Percent` / `.Tip` | `TextLabel` | idem | Huidige stap, %, wisselende tip |
| `Config.Loading.holdDuration` | getal (code) | `src/shared/Config.lua` | Seconden op 100% blijven staan vóór het faden |
| `Config.Loading.fadeDuration` | getal (code) | idem | Fade-duur (2,5 s) |

### Wereld (server)

| In-game naam | Soort | Bestand | Wat het doet |
|---|---|---|---|
| `Workspace.Spawn` | `SpawnLocation` | `src/server/Main.server.lua` | Spawnpunt, op de echte terreinhoogte van chunk 0,0 |
| `Workspace.SpawnSafeZone` | `Model` | `src/server/World/SafeZone.lua` | 50-stud zone, 0 schade |
| `Workspace.SpawnSafeZone.SafeZoneRing` | `Part` (cilinder) | idem | Paarse ring |
| `Workspace.Chunks` | `Folder` | `src/server/World/ChunkStreamer.lua` | Alle geladen chunks |
| `Workspace.Chunks.Chunk_<x>_<z>` | `Model` | `src/server/World/TerrainGenerator.lua` | Eén chunk (512 studs): decor + attributen |
| `Workspace.Terrain` | `Terrain` | idem (`terrainMode = "smooth"`) | Glooiende voxels: per kolom van 16 studs een `FillBlock` van bodem tot hoogte; water tot `seaLevel` in de oceaan-biome. Wordt bij ontladen met `ClearRegion` opgeruimd |
| `Workspace.Chunks.Chunk_x_z.Tile_<i>_<j>` | `Part` | idem (`terrainMode = "parts"`) | Fallback-modus: terreinblok van 64 studs |
| `Workspace.Chunks.Chunk_x_z.Water` | `Part` | idem (`terrainMode = "parts"`) | Fallback-water in oceaan-biome |
| `Workspace.Chunks.Chunk_x_z.Gras` | `Part` | `src/server/World/Decor.lua` | Graspol (waait via Attributes) |
| `Workspace.Chunks.Chunk_x_z.Stam` | `Part` | idem | Boomstam, per boom uniek |
| `Workspace.Chunks.Chunk_x_z.Tak` | `Part` | idem | 2–4 takken per boom |
| `Workspace.Chunks.Chunk_x_z.Blad` | `Part` (Ball) | idem | 3–6 bladeren per boom |
| `Workspace.Chunks.Chunk_x_z.Rots` | `Part` | idem | Rots (alleen rotsbiomes) |
| `Workspace.Chunks.Chunk_x_z.ZandWind` | `Part` + `ParticleEmitter` | idem | Stuivend zand/stof |
| `Lighting.Atmosphere` | `Atmosphere` | `src/server/Main.server.lua` | Lucht, haze, diepte |
| `Lighting.RealityBloom` / `RealityGrade` | `BloomEffect` / `ColorCorrectionEffect` | idem | Gloed + filmische kleur |
| `Workspace.TestNPC_<n>` | `Model` (R6-rig) | `src/server/Systems/Npc.lua` | Test-NPC met Motor6D-gewrichten, woorden boven zijn hoofd |
| `Workspace.Effects` | `Folder` | `src/server/Systems/Effects.lua` | Alle actieve effecten |
| `Workspace.Effects.<slug>_<speler>` | `Model` | `src/server/Systems/effects/verb.lua` | Eén actief woord (verb-model: vlammen, ijs, klonen, buit, …) |

### Effecten per soort

| Woord-soort | In-game model-naam | Bestand |
|---|---|---|
| `bugy`, `fly`, `iq`, `minecraft`, `creative`, `physics`, `base domain expansion`, `superstrengt` | `Bugy_<speler>`, `Vleugels_<speler>`, `Domain_<speler>`, `Element_<speler>` | `effects/core.lua` |
| auto / boot / trein / tank / raket / bike | `<slug>_<speler>` met `Chassis`, `Wiel1..4`, `Bestuurder` | `effects/vehicle.lua` |
| vliegtuig / drone / mech / UFO | `<slug>_<speler>` met `Romp`, `Vleugel`, `Piloot` / `Body`, `Rotor1..4` | `effects/aircraft.lua` |
| apocalyps / tornado / blackhole | `<slug>_<speler>` met `Core`, `Ring`, `Clones` | `effects/disaster.lua` |
| buffs | `BuffAura` (in het karakter) | `effects/buff.lua` |
| gebouwen | `<slug>_<speler>` met `Fundering`, `Muur1..4`, `Dak` | `effects/structure.lua` |
| wapens | `Tool` in de Backpack met `Handle` | `effects/weapon.lua` |
| traps / portals / shields / gadgets | `Trigger`, `Ingang`, `Uitgang`, `Schild` | `effects/device.lua` |
| al het overige (8.000+ woorden) | `Orb` met `Aura` | `effects/generic.lua` |

### Remotes (client ⇄ server)

| Remote | Type | Richting | Payload |
|---|---|---|---|
| `Remotes.RealityBar.Cast` | `RemoteEvent` | client → server | `raw: string` |
| `Remotes.RealityBar.Result` | `RemoteEvent` | server → client | `{status, word, score, fuzzy, matches}` |
| `Remotes.RealityBar.Hint` | `RemoteEvent` | server → client | live hint |
| `Remotes.RealityBar.Charges` | `RemoteEvent` | server → client | `{charges, secondsToCharge}` |
| `Remotes.RealityBar.Autocomplete` | `RemoteFunction` | client → server | `{slug, persona, locked, score}[]` |
| `Remotes.Player.State` | `RemoteEvent` | server → client | level, xp, geld, kills |
| `Remotes.Player.GetState` | `RemoteFunction` | client → server | volledige state |
| `Remotes.World.Seed` | `RemoteEvent` | server → client | `{seed, chunkSize, safezone}` |
| `Remotes.Boot.Progress` (`Boot/Progress`) | `RemoteEvent` | server → alle clients | `{index, total, label, state}` — state `step`/`ready`/`error` |
| `Remotes.World.ChunkInfo` | `RemoteEvent` | server → client | debug/kaart |
| `Remotes.Effects.Announce` | `RemoteEvent` | server → alle clients | wie gebruikte welk woord (ook test-NPC's) |
| `Remotes.Debug.SpawnNpc` (`Debug/SpawnNpc`) | `RemoteEvent` | client → server | leeg; server spawnt een test-NPC bij de speler (`Config.Testing`) |

### Attributes (het contract tussen server en client)

De server is de baas; de client leest alleen. Deze attributen zijn de "API":

| Attribuut | Op | Betekenis |
|---|---|---|
| `WordLevel`, `Currency`, `Charges` | Player | voortgang |
| `Flying`, `InfiniteJump`, `AirSpeedMultiplier`, `JumpDashMultiplier` | Player | `"fly"` |
| `IqActive`, `IqLevel`, `IqXray`, `IqFlightMultiplier` | Player | `"iq"` / `"hack"` |
| `UiTheme`, `Creative`, `CreativeFlySpeed` | Player | `"minecraft"` / `"creative"` |
| `BuffElement`, `BuffSpeed`, `BuffDamage`, `BuffDefense`, `BuffRegen` | Player | buffs |
| `GripStrength`, `GripHoldTime`, `WallRunGrip` | Player | `"superstrengt"`, `"grip"` |
| `ParkourMode` | Player | `normal` / `sprint` / `prone` / `slide` |
| `Dashing` | Player | `true` zolang een dash (Q / dubbel-W) loopt |
| `Sway`, `SwayX`, `SwayY`, `SwayZ`, `SwayHeight`, `SwayPhase`, `SwayAmount`, `SwayYaw` | Gras / Stam / Tak / Blad | draaipunt + fase voor `Wind.client.lua` |
| `LoadingImageId` | ReplicatedStorage (Attribute of StringValue) | thumbnail-ID; leeg = sterrenachtergrond |
| `InSafeZone` | Character | 0 schade in de 50-stud zone |
| `WordSlug`, `Owner`, `EndsAt`, `VehicleType`, `Radius` | Effect-model | wat het is + hoe lang |
| `ChunkX`, `ChunkZ`, `Biome`, `ServerSeed` | Chunk-model | wereldinfo |
| `Terrain`, `Height` | Tile-part (parts-modus) | terrein-data |
| `TerrainMode`, `Biome` | Chunk-model | `smooth` of `parts` + biome van de chunk |
| `Verb`, `WordSlug`, `Owner` | Effect-model | welk werkwoord dit woord deed (voor de "iq"-HUD) |
| `DespawnAfter` | Effect-/voertuigmodel | hoe lang dit model mag blijven (buggy: 40 min) |
| `Frozen`, `Levitated`, `SlowScale`, `Slowed` | Player | status-effecten (zie `src/server/Systems/Movement.lua`) |
| `IsTestNpc`, `WheelRadius` | NPC-model / wiel | herkenning voor AI en sleep-effecten |
| `IsTestNpc` | NPC-model | herkenbare test-NPC (`src/server/Systems/Npc.lua`) |

---

## 3. Van woordenlijst naar code

```
WORDS_*.md  (20 bestanden, 10.001 woorden, leesbaar voor mensen)
      │
      │  python3 tools/build_word_database.py
      ▼
src/shared/WordDatabase.lua  (646 KB, compacte rijen, automatisch)
      │
      │  WordResolver.new()
      ▼
index in het geheugen: exact + squash + tokens + fonetisch + trigrammen
      │
      │  WordResolver:resolve("apock fire tim")
      ▼
{ status = "cast", word = { slug = "apoc-fire-tim", ... }, score = 0.94 }
```

De database wordt **gegenereerd**, nooit met de hand aangepast. Pas je een
woord aan? Wijzig de `.md`, run het script, klaar.

---

## 4. Testen zonder Roblox

```bash
python3 tools/build_word_database.py   # database opnieuw genereren
python3 tools/test_fuzzy.py            # 50+ typo-tests + 2.000 typefouten
```

`test_fuzzy.py` draait de échte `Fuzzy.lua` en `WordResolver.lua` via een
Lua-runtime, dus een typefout die daar slaagt, slaagt ook in Roblox.

Huidige score: **98,7%** van de gesimuleerde typefouten wordt correct herkend,
~2 ms per zoekopdracht over alle 10.001 woorden.

---

## 5. Stage 2/3 — wat er nu staat en wat nog komt

**Klaar (deze commit):**
- fuzzy woorddetectie + 10.001-woorden database + synoniemen
- Reality Bar server + GUI met charges en cooldown
- seed-gebaseerde chunk-generatie met biomes, water en props
- Total Freeze (snapshot van CFrames/velocity/attributes)
- 50-stud safezone met 0 schade
- effect-handlers voor voertuigen, vliegtuigen, drones, mechs, rampen,
  buffs, gebouwen, wapens, devices en een generic fallback
- level/xp/currency/charges (PlayerState)
- parkour (sprint, prone, slide, roll, vault, wallrun)
- `"iq"`-overlay met tags, trail en X-Ray

**Voertuigen, NPC's en beweging (deze commit):**
- `src/server/Systems/Drive.lua` — arcade-besturing op `ThrottleFloat`/`SteerFloat`
  met grip, zelfrechtdraaien en automatisch stoppen; de buggy is herbouwd
  (open frame, rolkooi, dikke achterwielen, spoiler, koplampen, kenteken) en
  voertuigen hebben nu een cabine, ruit en lampen
- `src/server/Systems/Npc.lua` — echte R6-rig met `Motor6D`, zwaartekracht,
  achtervolgen vanaf 400 studs, slaan binnen `npcAttackRange`, automatische spawn
- `src/server/Systems/Movement.lua` — alle status-effecten op één plek plus een
  watchdog die vastzittende spelers altijd bevrijdt
- buff-aura is `Massless` (fix voor "ik bevries bij speed")
- blackhole/void/tornado: `pull` trekt nu echt naar binnen, met schade en
  implosie (de disaster-handler duwde alleen omhoog en is losgekoppeld)
- bomen hebben collision; de HUD heeft een snelheidsmeter voor voertuigen

**Verb-engine:**
- `src/shared/VerbTable.lua` — 35 werkwoorden; familie- en trefwoordregels kiezen
  per woord wat het doet (testbaar buiten Roblox met `tools/test_verbs.py`)
- `src/server/Systems/effects/verb.lua` — de uitvoerders: schade, knockback,
  bevriezen, zweven, vliegen, terrein wegblazen, water, buit, metgezellen
- `Effects.lua` stuurt elk woord door de verb-engine (core-woorden als `fly`,
  `iq`, `bugy` houden hun eigen handler) en gebruikt de verb-duur in plaats van
  `duration or 0` — daardoor verdwenen effecten eerst na 1 seconde
- de Reality Bar toont het werkwoord in de toast

**Stage 3.7:**
- Reality Bar staat boven-midden; toast + fuzzy-badge hangen aan het paneel
- safezone-GUI uit de HUD (op verzoek weg)
- test-NPC's: knop "NPC +", eigen woorden boven het hoofd, lopen naar je toe,
  slaan met `npcDamage`/`npcAttackCooldown`, casten soms een woord, ruimen op
  na `npcLifetime` (max `maxNpcs`)
- `Config.Testing.unlockAllWords`: Word Level blokkeert niets meer tijdens testen
- dash = 40 studs in 2,2 s (`dashDistance`/`dashGlideTime`) met trail + FOV-kick
- fly gefixt: snelheid loopt naar `flySpeed` met `flyAccel`, geen automatische
  versnelling meer
- wereld = echte Roblox Terrain (`terrainMode = "smooth"`), `parts` blijft als
  fallback

**Volgende stage:**
- combat-service met echte hitreg + knockback-waarden per wapen
- shop-GUI die currency uitgeeft aan Word Level-unlocks
- chunk-BLIP-kaart en waypoints
- echte 3D-assets voor de populairste 200 woorden
- server-authoritative vehicle physics (nu Roblox-standaard)
```

---

## 6. De Studio-plugin (`plugin/`)

Naast Rojo is er een kant-en-klare plugin die de repo **direct uit GitHub** in
Studio zet. Geen terminal nodig.

| In-game resultaat | Bron | Plugin-bestand |
|---|---|---|
| `ReplicatedStorage.shared.*` (ModuleScripts) | `src/shared/*.lua` | `plugin/RealitySync.plugin.lua` |
| `ServerScriptService.*` (Scripts) | `src/server/**/*.lua` | idem |
| `StarterPlayer.StarterPlayerScripts.*` (LocalScripts) | `src/client/*.client.lua` | idem |
| `Workspace.Spawn` + Lighting | gegenereerd door de plugin | idem |
| Bestandslijst die de plugin leest | `plugin/manifest.json` (gegenereerd) | `tools/gen_manifest.py` |

**Naamgeving in de plugin:**

| Bestand | Wordt in Studio |
|---|---|
| `src/shared/Fuzzy.lua` | `ReplicatedStorage.shared.Fuzzy` (ModuleScript) |
| `src/server/Main.server.lua` | `ServerScriptService.Main` (Script) |
| `src/server/World/Seed.lua` | `ServerScriptService.World.Seed` (ModuleScript) |
| `src/client/Hud.client.lua` | `StarterPlayer.StarterPlayerScripts.Hud` (LocalScript) |
| `src/client/LoadingScreen.client.lua` | `StarterPlayer.StarterPlayerScripts.LoadingScreen` (LocalScript) |
| `src/client/Wind.client.lua` | `StarterPlayer.StarterPlayerScripts.Wind` (LocalScript) |

Het manifest wordt **gegenereerd**, niet met de hand geschreven:

```bash
python3 tools/gen_manifest.py   # src/ -> plugin/manifest.json
python3 tools/test_plugin.py    # test pad-classificatie + manifest-freshness
```

### Drie manieren om de code in Studio te krijgen

| Route | Bestand | Wat je doet |
|---|---|---|
| 1. Kant-en-klaar place | `place/Reality10001.rbxlx` | dubbelklikken, Play |
| 2. Command Bar | `plugin/CommandBarSync.lua` | plakken in View → Command Bar |
| 3. Plugin | `plugin/RealitySync.rbxmx` | in de Plugins-map, Studio herstarten |

Route 1 en 3 worden **gegenereerd**:

```bash
python3 tools/build_place.py          # src/ -> place/Reality10001.rbxlx
python3 tools/build_plugin_model.py   # plugin/.lua -> plugin/.rbxmx
```

Installatie-instructies en probleemoplossing: zie `plugin/README.md`.
