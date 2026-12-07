# REALITY 10001

Een chaotische, realistische FFA PvPvPvP-vechter in Roblox waarin je **typt** in
plaats van knoppen indrukt. De Reality Bar begrijpt wat je bedoelt, ook als je
een woord verkeerd schrijft.

* **10.001 woorden** — elke woord is een ding: voertuig, drone, mech, buff,
  apocalyps, wapen, gebouw of macht.
* **Fuzzy typo-detectie** — `bugi`, `buggy`, `bugy.` en `BU GY` worden allemaal
  `bugy`. Getest op 2.000 gesimuleerde typefouten: **98,7%** correct.
* **Elke server een eigen wereld** — `ServerSeed` bepaalt terrein, biomes en
  props. Dezelfde chunk komt altijd identiek terug.
* **Total Freeze** — chunks die uit zicht gaan worden bevroren (positie,
  snelheid, scriptfase) en gaan later exact verder.
* **50-stud Spawn safezone** — onverwoestbaar, 0 schade.

## Status

Stage 2/3: het systeem werkt, de content is compleet, de art is nog placeholder.

| Onderdeel | Status |
|---|---|
| Woordenlijst (10.001, met namen/persoonlijkheid) | ✅ |
| Fuzzy matcher + synoniemen | ✅ |
| Reality Bar (GUI + server, 3 charges / 30s) | ✅ |
| Seed-wereld + chunks + biomes | ✅ |
| Total Freeze + safezone | ✅ |
| Effect-handlers per woordsoort | ✅ |
| Parkour (`Shift`, `C`, slide, roll, vault, wallrun) | ✅ |
| `"iq"` / `"hack"` overlay | ✅ |
| Laadscherm met echte laadstappen (1/7 … 7/7) | ✅ |
| Thumbnail-ID ingesteld (`Config.Loading.imageId`) | ✅ |
| Reality Bar in "frost"-stijl: witte bel, zwarte letters, rode stippen + timer | ✅ |
| Geen woordsuggesties meer tijdens typen (zelf bedenken) | ✅ |
| Verb-engine: élk woord doet echt iets (96% een eigen actie) | ✅ |
| Voertuigen die echt rijden (buggy met rolkooi, wielen, koplampen + snelheidsmeter) | ✅ |
| NPC's met zwaartekracht, achtervolging, aanvallen en automatische spawn | ✅ |
| Blackhole/void/tornado zuigen écht naar binnen en doen schade | ✅ |
| Bomen met collision (stammen) | ✅ |
| Winkelknop rechtsboven (inhoud volgt) | ✅ |
| 3D-gras dat waait, unieke bomen, stuivend zand | ✅ |
| Combat-hitreg, shop, 3D-assets | ⏳ stage 3 |

## Besturing

| Actie | Toets |
|---|---|
| Casten | klik de balk onderaan, typ een woord, **Enter** |
| Suggestie kiezen (bij twijfel) | **1** – **4** |
| Sprint | **Shift** (ingedrukt houden) |
| Liggen / kruipen | **C** |
| Slide | **Shift + C** |
| **Dash** | **Q** (of dubbel **W**) — 40 studs in 2,2 s, met trail; ook in de lucht en met "fly" |
| Vault | dash + **Space** |
| Wallrun | dash + **A/D** + **Space** |

De dash stel je in met `Config.Movement.dashDistance` (40 studs),
`dashGlideTime` (2,2 s) en `dashCooldown` (1,15 s): je glijdt gelijkmatig vooruit
in plaats van te "snappen". Vliegen gebruikt `flySpeed` (38) en `flyAccel` (8),
zodat je niet meer automatisch naar voren schiet.

## Voertuigen, NPC's en beweging

**Rijden.** `src/server/Systems/Drive.lua` leest `ThrottleFloat`/`SteerFloat` van
de `VehicleSeat` en zet elke frame de snelheid + draaisnelheid van het
voertuig. De auto rust op zijn wielen (die dus ook echt onderdelen zijn), kiept
zichzelf terug als hij op zijn kop ligt, remt af als je uitstapt en stopt
zichzelf na een tijdje. De buggy (`«bugy»`) heeft een open frame, rolkooi,
dikkere achterwielen, spoiler, koplampen en een kentekenplaat — en je stapt er
automatisch in. Rechtsonder verschijnt een **snelheidsmeter** zodra je in een
voertuig zit (km/h + balkje).

**NPC's.** `src/server/Systems/Npc.lua` bouwt een echte R6-rig met
`Motor6D`-gewrichten, dus zwaartekracht, lopen en springen werken. Een NPC ziet
je vanaf `Config.Testing.npcAggroRange` (400 studs), rent sneller als je ver
weg bent, springt over obstakels, slaat binnen `npcAttackRange` met
`npcDamage`, en cast soms een van zijn woorden. Met
`Config.Testing.autoSpawnNpcs = true` spawnen ze automatisch rond spelers
(elke `autoSpawnInterval` seconden, max `autoSpawnMax`).

**Beweging.** `src/server/Systems/Movement.lua` is de enige plek die
status-effecten zet: `Frozen` (bevriezen), `Levitated` (zwaartekracht/
blackhole) en `SlowScale` (tijdvertraging). Een watchdog zet elke halve seconde
alles terug wat niet bij een actief effect hoort, ook na een dood — een speler
kan dus nooit meer "random" vast komen te zitten. De buff-aura is nu
`Massless`, want een zware bol aan je karakter maakte je loodzwaar (dat voelde
als bevriezen).

**Blackhole.** `apoc-void-*`, `blackhole`, `tornado` e.d. gebruiken de
`pull`-verb: een echte aantrekkingskracht die omgekeerd evenredig met de
afstand is (dus harder dichtbij), met een draaiende vortex, tilkracht, schade
over tijd en een implosie aan het eind. NPC's worden ook meegesleurd.

## Wat doet een woord nu echt?

Elk woord krijgt een **werkwoord** (verb). `src/shared/VerbTable.lua` kiest het
op basis van de familie (`apoc-fire-…`, `weapon-gun2-…`, `buff-ice-…`) of op
trefwoorden; `src/server/Systems/effects/verb.lua` voert het uit. Geen dode
bollen meer: het effect duurde vroeger maar 1 seconde omdat woorden zonder
eigen `duration` met 0 werden opgeruimd.

| Verb | Wat je ziet/voelt |
|---|---|
| `slash` | zwaai: alles vóór je krijgt schade + knockback |
| `shoot` | projectiel dat inslaat en ontploft |
| `explode` | explosie met krater in het terrein |
| `beam` | laserstraal die alles op de lijn raakt |
| `strike` | meteoren/aanval uit de lucht, per inslag een krater |
| `weather` | regen van vuur, ijs, bliksem, zuur of zand |
| `quake` | aardbeving: kraters + spelers weggeblazen |
| `flood` | water stijgt in het gebied (en zakt daarna weer) |
| `summon` | metgezel (draak, pet, monster, robot, geest) valt je vijanden aan |
| `clone` | kopieën van jezelf die naar vijanden vliegen en ontploffen |
| `freeze` | vijanden vast in ijs |
| `plague` | gifwolk met schade over tijd |
| `gravity` | vijanden zweven hulpeloos |
| `pull` | zuigkracht naar één punt (void/blackhole/tornado) |
| `time` | iedereen behalve jij gaat traag |
| `mind` | vijanden oplichten + markeren (scan/hack) |
| `invisible` | je wordt doorschijnend |
| `buff` | snelheid, kracht, verdediging, genezing, sprong of element-aura |
| `blink` | flits vooruit (teleport) |
| `flight` | tijdelijk vliegen met vleugels |
| `heal` / `loot` | genezen / munten & schatten om op te rapen |
| `soundwave` / `lightshow` / `sport` | schokgolf / vuurwerk / stuiterende bal |
| `prop` | het voorwerp zelf gooien (fles, laptop, koelkast…) |
| `mutate` / `supernova` / `elementburst` | groot & sterk worden, alles tegelijk, of één element dat ontploft |
| `dispel` | tegen-woorden zetten vijandelijke effecten uit |
| `build` / `vehicle` / `aircraft` / `device` / `weapon_tool` | bestaande handlers: huis, auto, vliegtuig, val, wapen in je hand |

De Reality Bar laat nu ook zien wát je castte: `«apoc-fire-tim» → Weer`.

## Testen zonder levels

In `Config.Testing` staat het testgereedschap:

| Instelling | Wat het doet |
|---|---|
| `unlockAllWords = true` | ieder woord werkt, ongeacht Word Level |
| `spawnNpcButton = true` | knop **NPC +** rechtsboven: spawnt een NPC met 3 random woorden |
| `maxNpcs`, `npcLifetime` | hoeveel NPC's tegelijk / hoe lang ze blijven |
| `npcDamage`, `npcAttackRange`, `npcAttackCooldown`, `npcHealth` | gevechtsgedrag |
| `npcAggroRange`, `npcWalkSpeed`, `npcChaseSpeed` | wanneer een NPC je ziet en hoe snel hij jaagt |
| `autoSpawnNpcs`, `autoSpawnInterval`, `autoSpawnMax` | automatisch NPC's laten spawnen rond spelers |

De wereld is echt Roblox **Terrain** (`Config.World.terrainMode = "smooth"`):
glooiende heuvels, water in de oceaan-biome. Zet je hem op `"parts"`, dan
krijg je de oude blokkenwereld terug.

## Thumbnail op het laadscherm zetten (2 minuten, geen code)

Het laadscherm is er al. Alleen de afbeelding ontbreekt nog.

1. Ga in Studio naar **View → Asset Manager** → **Images** → **Import** (of
   **Create → Upload Asset** op de website) en kies
   `concepts/06_thumbnail_blackhole_and_elements.png`.
2. Roblox geeft je een **Asset ID** (bijvoorbeeld `1234567890`).
3. Zet in Studio een **Attribute** op `ReplicatedStorage`:
   naam `LoadingImageId`, type `string`, waarde `rbxassetid://1234567890`.
   (Een `StringValue` met dezelfde naam werkt ook.)
4. Druk op Play. Het plaatje staat nu 16:9 op het laadscherm.

Liever in code? Dat mag ook — één regel in `src/shared/Config.lua`:

```lua
Config.Loading.imageId = "rbxassetid://1234567890",
```

Zonder ID toont het scherm een geanimeerde sterrenhemel, dus het werkt altijd.

**De ID staat er nu al in** (`Config.Loading.imageId = "rbxassetid://127306154718958"`).
Zie je een leeg vlak, dan heb je waarschijnlijk de **Decal**-ID en niet de
**Image**-ID: open de afbeelding in Asset Manager, klik op de drie puntjes →
"Copy Asset ID", of gebruik de ID uit de URL van de afbeelding zelf.

## Snel starten

### Zonder terminal — 3 routes

**Route 1 (gegarandeerd):** download `place/Reality10001.rbxlx`, dubbelklik,
druk op **Play**. Alle 34 scripts zitten er al in.

**Route 2 (eigen place):** kopieer `plugin/CommandBarSync.lua` in
**View → Command Bar** en druk Enter. Haalt de code van GitHub.

**Route 3 (plugin):** zet `plugin/RealitySync.rbxmx` in de **Plugins Folder**
en herstart Studio → toolbar **REALITY 10001**.

Volledige uitleg en probleemoplossing: [`plugin/README.md`](plugin/README.md)

### Met terminal (Rojo of tests)

```bash
python3 tools/build_word_database.py   # WORDS_*.md -> WordDatabase.lua
python3 tools/test_fuzzy.py            # typo-tolerantie testen
python3 tools/gen_manifest.py          # plugin/manifest.json verversen
python3 tools/build_place.py          # place/Reality10001.rbxlx opnieuw bouwen
./tools/test_all.sh                    # alle tests in één keer
rojo serve                             # of: Rojo -> Connect in Studio
```

## Projectstructuur

```
src/
  shared/          ReplicatedStorage.shared   (werkt op server én client)
    WordDatabase.lua   10.001 woorden (GEGENEREERD)
    WordResolver.lua   "wat bedoelde de speler?"
    Fuzzy.lua          typo-tolerantie (Damerau-Levenshtein, fonetisch, trigram)
    Synonyms.lua       auto -> vehicle-car, hack -> iq, ...
    Config.lua         alle tunbare getallen
    Remotes.lua        alle client<->server kanalen
    Build.lua          helper om parts/labels/deeltjes te maken
  server/          ServerScriptService
    Main.server.lua    opstarten
    World/             Seed, Noise, TerrainGenerator, ChunkStreamer, SafeZone
    Systems/           PlayerState, RealityBar, Effects + effects/*
  client/          StarterPlayer.StarterPlayerScripts
    RealityBar.client.lua   de typ-GUI
    Hud.client.lua          level, xp, sector, buffs
    Parkour.client.lua      sprint, prone, slide, roll, vault, wallrun
    Iq.client.lua           hack-overlay met X-Ray
plugin/
  RealitySync.plugin.lua   bron van de plugin (GitHub -> Studio)
  RealitySync.rbxmx        installeerbare plugin (GEGENEREERD)
  CommandBarSync.lua       noodoplossing: plak in de Command Bar
  manifest.json            bestandslijst (GEGENEREERD)
  README.md                installatie + probleemoplossing
place/
  Reality10001.rbxlx       compleet place-bestand (GEGENEREERD)
tools/
  build_word_database.py   WORDS_*.md -> WordDatabase.lua
  gen_manifest.py          src/ -> plugin/manifest.json
  test_fuzzy.py            50+ typo-tests + 2.000 typefouten benchmark
  test_corpus.py           alle 10.001 woorden vinden zichzelf
  test_plugin.py           pad-classificatie + manifest-freshness
  build_place.py           src/ -> place/Reality10001.rbxlx
  build_plugin_model.py    plugin/.lua -> plugin/.rbxmx
docs/
  PROJECT_MAP.md           "welk ding heet hoe en waar staat het?"
GAME_DESIGN.md             het volledige design (Nederlands)
WORDS_INDEX.md             overzicht van alle 20 woordenlijsten
```

## De Reality Bar in het kort

1. Je typt iets in de balk onderaan (Enter = casten).
2. De server matcht het tegen 10.001 woorden op zes niveaus: exact → alias →
   zonder spaties → tokens → fonetisch → fuzzy (met synoniemen als vangnet).
3. Bij twijfel krijg je een top-6 keuzemenu (toets 1-6).
4. Woorden boven je Word Level geven "nog op slot" met het benodigde level.
5. Elke cast kost 1 charge; je hebt er 3 en krijgt er elke 30s één terug.

## Licentie / herkomst

Design en woordenlijst: eigen werk. Roblox API-gebruik volgens de
Roblox Terms of Use.
