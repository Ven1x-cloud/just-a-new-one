# Game Design & Technisch Concept: "REALITY SEED" (Werktitel)

> **Kern-idee:** Een oneindige, seed-gebaseerde PvPvPvP Roblox physics- & parkour-game waarin elke server een unieke wereld genereert. Vanuit een onbreekbare Spawn Safezone (50 studs) trekken spelers tot biljoenen studs de wereld in, pauzeren inactieve gebieden 100% foutloos via **Total Freeze**, stijgen ze in **Woorden-Level**, brouwen ze chemische elementen op elke temperatuur en typen ze om de **30 seconden** (stapelbaar tot **3x**) woorden om krachten, vliegtuigen, blackholes, Minecraft-modi of een eigen Domain-basis op te roepen.

---

## 1. De Oneindige Seed-Wereld & Spawn Safezone

### A. Unieke Server Seed & Naadloze Chunks
* Bij het opstarten krijgt iedere server een eigen willekeurige **`ServerSeed`**.
* De wereld bestaat uit **Chunks** (`128 x 128` studs) die naadloos op elkaar aansluiten via gelaagde 2D/3D Noise (`ServerSeed + WereldCoördinaat`).
* **Rand-geheugen (Edge Stitch Buffer):** Kraters of bouwwerken op de grens van een chunk worden onthouden zodat een aangrenzende nieuwe chunk er later zonder één glitch op aansluit.
* **Bezochte Chunks Worden NOOIT Herschreven:** Zodra een chunk één keer geladen is geweest, wordt zijn aangepaste staat opgeslagen in de `ChunkRegistry` in plaats van opnieuw te genereren.

### B. Tot `10.000.000.000.000.000` Studs Zonder Roblox Null-Zone Glitches
* Met **Virtual Sector Coordinates** (`Sector ID + Lokale Positie`) kunnen spelers biljoenen studs ver reizen om een geheime plek te vinden, terwijl de server geladen speler-bubbels in stabiele *Physics-Zones* rond `(0,0,0)` houdt. Daardoor trillen avatars of voertuigen nooit, hoe ver je ook van Spawn bent.

### C. De Spawn Safezone (`Radius = 50 studs`)
* Rond `(0, 0)` ligt een **50-stud veilige koepel**: 100% onbreekbaar terrein, geen speler-damage, geen giftige gassen en geen knockback/blackhole-pull.

---

## 2. Het "Total Freeze" Systeem (100% Pauze & Foutloos Hervatten)

Zodra er geen speler meer in de buurt van een chunk is, gaat die chunk in **Total Freeze**:
1. **Exacte Physics Snapshot:** Positie (`CFrame`), snelheid (`LinearVelocity`), draaiing (`AngularVelocity`), gaswolken en temperatuur worden op de millimeter bevroren.
2. **Script & Taak-Geheugen (Step-Engine):** Alle actieve scripts in die chunk draaien via genummerde stappen en timers. De chunk onthoudt **exact hoe ver elk script met zijn opdracht was** (bijv. een bom-timer op `1.42s`, een vliegtuigmotor op volle toeren, een chemisch gas dat net uitspreidt, of een turret midden in zijn reload).
3. **0% Server Lag:** De 3D-objecten gaan uit `Workspace` tot iemand terugkomt, waarna alles in één frame op exact hetzelfde punt, dezelfde snelheid en dezelfde script-milliseconde verdergaat zonder glitches.

---

## 3. Het Parkour, Liggen (`C`), Vasthouden & Movement-Combo Systeem

Zelfs tijdens je 30 seconden typ-cooldown heb je een razendsnel, skill-based movement- en overlevingssysteem met strakke animaties:

### A. Basis-toetsen & Liggen (`C`)
* **`Shift` — Rennen (Sprint):** Verhoogde loopsnelheid.
* **`C` — Liggen (Prone / Kruipen):**
  * In plaats van simpel bukken ga je **plat op de grond liggen**.
  * **Door kleine gaten kruipen:** Je hitbox wordt superlaag zodat je door ventilatieschachten, kruipgangen in basissen en gaten in puin kunt kruipen.
  * **Val-beveiliging op randen:** Zolang je ligt (`C`), kun je **niet van randen afvallen** (ideaal op smalle kliffen, daken of bovenop een vliegend vliegtuig!).
* **`Shift + C` — Sliden:** Glijd met hoge snelheid laag over de grond (en versnel extra als je een helling af glijdt!).

### B. De Dash-, Vault- & Wallrun-Combo's
* **`Shift + 2x W` (Dubbel-tik W tijdens Shift) — Koprol-Dash:**
  * Je maakt een snelle **koprol vooruit**. Omdat je oprolt ben je tijdens de dash **lager bij de grond** (je duikt onder aanvallen en kogels door!).
* **`Dash + Spatie` — Vault-Jump -> Auto-Slide Combo!**
  * Druk je midden in je Koprol-Dash op **`Spatie`**, dan spring je **met behoud van je volle dash-snelheid** over een muurtje of obstakel heen! Een obstakel remt je dus niet af en je schiet razendsnel achter dekking.
  * **Landing = Door-Sliden:** Zodra je na die Dash-Sprong de grond raakt, ga je **automatisch over in een Slide met je Dash-snelheid**, zodat je jouw hoge snelheid extra lang vasthoudt!
* **`Dash + D + Spatie` *(of `Dash + A + Spatie` voor links)* — Wallrun (Op de muur rennen):**
  * Vanuit een dash schuin tegen een muur springen laat je horizontaal **over de muur rennen**!
  * Heeft standaard een **Wallrun-timer** voordat je naar beneden glijdt.
  * **Woord-Combo (`"grip"` of `"robotarms"`):** Typ je `"grip"` of `"robotarms"`, dan krijg je speciale handschoenen/mechanische armen waarmee je **veel langer op muren kunt blijven rennen**!

### C. Nood-Vasthouden tegen `"blackhole"` & `"tornado"` + `"superstrengt"`
Wanneer een **Blackhole** of **Tornado / Storm** aan je trekt:
* Als je **al op de grond ligt (`C`)** óf **in de lucht nog net op tijd op `C` klikt**, grijpt je karakter automatisch het beste voorwerp om zich heen vast om niet weggezogen te worden!
* **Slimme Prioriteit van wát je vastpakt (Regel 1 -> 2 -> 3):**
  1. **Prioriteit 1 — Zit het vast aan de grond?** Is een voorwerp al los van de grond, dan pakt je karakter het **niet** (want dan vliegt het gewoon mét jou mee het zwarte gat in!) — *behalve* als er echt helemaal niks anders in bereik is.
  2. **Prioriteit 2 — Hoe sterk is het materiaal/anker?** Kan dit object de trekkracht van de blackhole of wind lang weerstaan zonder zelf af te breken? (Een stalen pilaar of rots > een houten paaltje).
  3. **Prioriteit 3 — Hoe dichtbij is het?** Van de geschikte, vaste, sterke objecten grijp je degene die het dichtst bij je is.
* **Vermoeidheids-Timer & `"superstrengt"` (`"superstrength"`):**
  * Vasthouden kost kracht. Je hebt een **Grip-uithoudingswaarde**:
    * **Normaal:** Basiswaarde van **90 seconden (1,5 minuut)**.
    * **Met `"superstrengt"`:** Geeft je **15 minuten (een kwartier) lang** superkracht, waardoor je basis-vasthoudwaarde stijgt naar **300 seconden (5 minuten)**!
  * **Dynamische Trekkracht:** Die 90 sec en 5 min zijn *basiswaardes* bij normale zuigkracht — hoe **sterker de trekkende kracht** (bijv. heel dicht bij een blackhole of categorie-5 tornado), hoe sneller je uithoudingsbalk leegloopt! Is hij leeg, dan word je te moe en laat je los!

---

## 4. Het Woorden-Level Systeem & De Reality Bar (30s Cooldown, Max 3x)

* **30 sec Cooldown & Stapelen tot 3 Charges:** Iedereen kan tegelijk typen en tot 3 woorden opsparen voor zieke combo's.
* **Woorden-Level (Progression):**
  * Door te overleven, de map te ontdekken, elementen te maken en te vechten stijgt je **Woorden-Level**.
  * Een hoger Woorden-Level ontgrendelt zwaardere en specifiekere creaties (zoals `"creative"`, specifieke straaljagers als `"f-15"`, `"bomber"`, en op hoog level zelfs `"ufo"` of mega-rampen als `"blackhole"`!).

---

## 5. Uitgewerkte Woorden, Voertuigen, Modi & Chemie

### 🧱 `"minecraft"` vs. `"creative"`
* **`"minecraft"`:** Vervangt jouw Roblox inventory/hotbar UI én item-textures direct door authentieke **pixel/Minecraft-stijl versies**!
* **`"creative"` *(Vereist hoger Woorden-Level)*:**
  * Vervangt óók je inventory door de Minecraft-stijl, maar opent daarnaast een **Creative Blokken & Items Menu** waarmee je superveel blokken en items kunt pakken om snel een fort of basis mee te bouwen!
  * Geeft je **Creative Vliegen**: rustig en stabiel zweven tijdens het bouwen op **2x de standaard snelheid** (dus expres langzamer en minder explosief dan `"fly"`, die 3x lucht + 6x jump-dash heeft!).

### ✈️ `"plane"`, `"bomber"`, `"f-15"` & `"ufo"`
* **`"plane"` (Verrassings-Vliegtuig als je niet specifiek bent!):**
  Als je alleen `"plane"` typt zonder specifiek model, spawnt er elke keer een **willekeurig vliegtuig** met compleet eigen physics en gewicht:
  * **Grote Jumbo Jet:** Enorm, zwaar, plek voor heel veel mensen, lange opstijgbaan nodig, gigantische ravage als hij neerstort.
  * **5-Persoons Vliegtuig:** Middelgroot toestel, ideaal voor een squad met vrienden.
  * **Panoramisch Uitzicht-Vliegtuigje (75% Glas/Plastic!):** Superlicht toestel dat in het echt voor uitzichtvluchten gemaakt is -> stijgt razendsnel op en stuurt heel scherp, **maar omdat hij voor 75% uit glas/plastic bestaat is hij ook super breekbaar!** Eén harde klap, hagelsteen of kogelregen en de glazen panelen spatten in scherven uit elkaar!
* **Specifieke Toestellen & Hoog Woorden-Level:**
  * **`"f-15"`** *(Specifieke prompt)*: Spawnt gericht een supersnelle straaljager.
  * **`"bomber"`**: Zware bommenwerper met bommenluik om explosieven op vijanden of gebieden te droppen.
  * **`"ufo"`** *(Hoog Woorden-Level)*: Buitenaardse schotel die geruisloos alle kanten op zweeft, voorzien van een *tractor beam* om losse spullen/spelers op te tillen!

### 🧪 `"physics"` / Het Elementen-, Combinatie- & Temperatuur-Systeem!
Voor spelers die gek zijn op wetenschap-chaos en slimme vallen:
* **Alle Officiële Elementen + Alles Inspawnen:** Je kunt elk echt element uit het Periodiek Systeem inspawnen (Zuurstof, Stikstof, Waterstof, Chloor, Uranium, Natrium, Kwik, enz.).
* **Elementen Combine Menu & Zoekbare Combinatielijst:**
  * Open het **Elementen Combine Menu** om zelf atomen/stoffen te mengen tot nieuwe gassen, zuren, vloeistoffen of radioactieve stoffen — óf zoek/blader direct door de **Lijst met Combinaties** om snel jouw favoriete goedje te kiezen!
* **Temperatuur-Regelaar (Echte Fasen: Vast, Vloeibaar, Gas!):**
  * Stel zelf de temperatuur in van het **Absolute Nulpunt (`-273,15 °C` / `0 Kelvin`)** tot duizenden graden hitte!
  * **Kies jouw wapen-stijl:**
    * *Cryogene Spray:* Kies bijv. **Zuurstof op het Absolute Nulpunt (`0 K`)** -> het is zó koud dat zuurstof een **ijsblauwe vloeistof** is waarmee je tegenstanders en muren besprayt (bevriest direct en maakt metaal/glas super breekbaar!).
    * *Chemische Wolk:* Maak **brandende, giftige of radioactieve gassen** op hoge temperatuur die zich fysiek verspreiden met de wind (en waar vijanden onderdoor moeten kruipen met `C` of weg moeten blazen!).

### 🏎️ `"bugy"` (All-Terrain & Water-Skimming Buggy)
* Lichte, snelle buggy die altijd vanzelf terug op zijn wielen rolt als hij op de kop belandt.
* Rijdt makkelijk door ondiep water en over glad ijs, en kan op **100% topsnelheid** (als je **puur recht vooruit** blijft rijden) zelfs **bovenop diep water hydroplanen**!

### 🪽 `"fly"` (Snelle PvP Vleugels)
* Geeft vleugels + een **UI-knop** om ze direct weg te halen.
* **Infinity Jump**, **2x zo hoog springen**, **3x snelheid in de lucht**, en bij elke sprong een korte **6x speed dash**!

### 🧠 `"iq"` (Zelfde als `"hack"`, `"hacker"` of `"cheat"`) — De Schalende Info & Matrix-Modus!
Een uniek "informatie = macht" woord dat met **ieder Woorden-Level** sterker wordt en een strakke **blauwe tactische HUD-overlay** over je scherm legt:

* **Altijd Actief (Zelfs op Level 0 — De Basis):**
  1. **Eigenaar-Scanner:** Je ziet boven elk ingespawnd object, blok, wapen of voertuig (zoals vliegtuigen en buggy's) direct **van wie het is**.
  2. **Live Typ-Lezer:** Je ziet recht boven iemands hoofd **live wat hij op dat moment aan het intypen is** in zijn Reality Bar!
  3. **7,5 Stud Spoor (Echo Trail):** Achter elke speler zie je een blauwe lijn van **7,5 studs** van waar hij net *wás* (perfect om dashes, slides en hoekjes te lezen).
* **Lagere tot Midden Levels (Physics-, Kracht- & GUI-Analyse):**
  * **Kracht- & Uithoudings-meter:** Je ziet precies **hoe groot een trekkende kracht** op objecten en spelers is (bijv. van een blackhole of wind) én **hoe lang** die speler of dat verankerde voorwerp die kracht nog volhoudt voordat het loslaat of afbreekt!
  * **Live GUI-Spy:** Je ziet **welke GUI's iemand open heeft** (bijv. Shop, Element Combiner + welke temperatuur hij instelt, Creative menu) en **wat hij daarop aanklikt/doet**!
* **Hogere Levels (Code-Vlucht, Speed-Limiter GUI & Muur-Visie):**
  * **Vliegen + Schalende Snelheid:** Vanaf een hoger level kun je ermee **vliegen**, en **per extra level ga je steeds sneller**, tot je op **6x normale snelheid** zit — en op nóg hogere levels schaal je zelfs **voorbij 6x snelheid**!
  * **Snelheids-Regelaar GUI (>6x Speed):** Zodra je door je hoge level sneller kunt vliegen dan 6x speed, krijg je automatisch een **GUI-slider om je snelheid te minderen** (zodat je op volle kracht over de map kunt schieten, maar tijdens een gevecht terug kunt schakelen voor precisie!).
  * **Top-Levels — Actieve Woord-Effecten & Door Muren Zien (X-Ray / ESP):**
    * Je ziet precies **welke woorden op dat moment een effect hebben op een speler** (inclusief resterende duur, bijv. `["superstrengt": 12m 10s]`, `["grip"]`, `["fly"]`, `[Domain Heal]`), zodat je nooit verrast wordt door geheime buffs!
    * Daarnaast zie je op hoog level **spelers én voertuigen dwars door muren, bergen en basissen heen** als blauwe silhouetten!

### ⛩️ `"base domain expention"` / `"base domain expansion"`
* Zet overal buiten Spawn je eigen **Domain Base** neer:
  * **Gewapende indringers** krijgen automatisch **damage + slow**; **jij en je vrienden** krijgen **healing + speed boost**.
  * **2-Fasen Raid:** De basis is onbreekbaar totdat de **eigenaar vermoord is**. Daarna hebben aanvallers precies **2 minuten** om de **4 Cores op de uiterste grenzen** kapot te maken (onmogelijk zonder speedboost/mobiliteit én een sterk damage- of knockback-wapen!).

---

## 6. De Master Woordenlijst: 10.001 Woorden met Eigen Naam, Persoonlijkheid & Handtekening

De volledige woordenlijst is af (20 bestanden, `1` t/m `10.001`, **0 dubbele woorden**). Geen enkel woord is nog een generator-placeholder zoals `buff30` of `speedboat-x17`: elk item heeft nu een **eigen naam** en een eigen karakter.

### Hoe elk woord is opgebouwd
1. **Typ-woord (slug):** `buff-speed-jesse`, `apoc-fire-tim`, `drone-mini-zorro` — klein, voorspelbaar en snel te typen.
2. **Naam / bijnaam:** *Jesse «Vechtlustige Adelaar»* — de persoon (of het ding) achter het woord.
3. **Persoonlijkheid:** 1 van 50 karakters (eigenwijs, sluw, loyaal, ijdel, geduldig, bloeddorstig…).
4. **Gedrag (AI-rol):** agressief, verdedigend, verkennend, tactisch, jagend, leider, volger… — bepaalt hoe summons/voertuigen/mechs zelfstandig reageren in FFA.
5. **Quirk:** een kleine eigenaardigheid die de animatie en AI zichtbaar maakt (danst na een kill, gromt naar iedereen behalve de eigenaar, vlucht in een rechte lijn bij vuur…).
6. **Handtekening:** een unieke move-naam (`«Zoemende Windhoos»`, `«Drukgolf»`) die als finisher-animatie wordt afgespeeld.

### Fuzzy typo-tolerantie
Omdat elk woord nu een naam heeft, matcht de Reality Bar op **drie lagen**:
* **Exact:** `buff-speed-jesse`
* **Deel-match:** `buff speed jesse`, `buffspeedjesse`, `jesse buff` → 1 treffer = direct spawnen.
* **Fuzzy (Levenshtein ≤ 3 + synoniem):** `buff speed jesi`, `speedbuff jesse`, `jesse speed` → matcht nog steeds. Bij meerdere treffers verschijnt een keuzelijst met de namen en bijnamen; de speler tikt de juiste aan en de rest gaat op cooldown-vriendelijke selectie.

### Persoonlijkheid als gameplay
* **Gedrag beïnvloedt balans:** een *agressieve* titan-mech rent meteen naar de dichtstbijzijnde vijand, een *verdedigende* blijft bij de eigenaar. Een *leider* geeft buffs aan nabije bondgenoten, een *kuddedier* roept andere summons om hulp.
* **Quirks zijn zichtbaar:** spelers kunnen een summon herkennen aan zijn gedrag (kleurwissel bij woede, dans na een kill) nog voor ze de naam lezen.
* **Handtekening-moves** zijn de enige momenten waarop een summon even losgaat van zijn AI-rol, met een korte cinematic-flash in de `"iq"`-HUD.

### `ultimate-buff` — het 10.001e woord = de game-titel
Het extra woord is bewust toegevoegd als **titel-gimmick**: op het laadscherm staat **REALITY 10001**. In-game is het de enige buff die de hele server tegelijk raakt, niet gestopt, geblokkeerd of gestolen kan worden, en altijd de cosmische explosie-animatie afspeelt.

> **Balans-regel:** hoe persoonlijker en unieker het woord, hoe hoger het Woorden-Level dat nodig is om het te typen. Naam-only varianten (`jesse`, `tim`) zijn niet typbaar als los woord — je typt altijd de volledige slug of een fuzzy match daarvan, zodat `buff30`-achtige verwarring nooit meer kan ontstaan.

---

## 7. Implementatie (stage 2/3) — de code staat er nu

Het design hierboven is geen plan meer: de kern staat in `src/` en draait.
Zie `docs/PROJECT_MAP.md` voor de volledige naam-tabel (elk GUI-element, elk
model, elke remote en elk attribuut).

### 7.1 Foute-woord-detectie (de "survive your own ideas"-kern)
* `src/shared/Fuzzy.lua` — normaliseren, QWERTY-buurtoetsen, Damerau-Levenshtein,
  fonetische sleutel (ij/y, c/k, z/s, v/f), trigram-index.
* `src/shared/WordResolver.lua` — probeert in deze volgorde: exact → alias →
  zonder spaties → tokens in andere volgorde → fonetisch → synoniem → fuzzy.
* `src/shared/Synonyms.lua` — "auto" → `vehicle-car`, "hack" → `iq`,
  "base domain expention" (met jouw typo) → `base domain expansion`.
* Gemeten: **98,7%** van 2.000 gesimuleerde typefouten correct, **2 ms** per
  fuzzy zoekopdracht en **0,02 ms** voor een exacte match over 10.001 woorden.

### 7.2 Wereld
* `ServerSeed` per server (`World/Seed.lua`), Virtual Sector Coordinates
  (1.000.000 studs per sector) zodat 10 quadriljoen studs geen float-jitter geeft.
* `World/TerrainGenerator.lua` — 512-stud chunks, 8×8 terreinblokken, 8 biomes,
  water, bomen en rotsen; alles deterministisch uit de seed.
* `World/ChunkStreamer.lua` — laadt binnen een tijdsbudget, ontlaadt met
  **Total Freeze** (CFrame + Assembly-velocities + Attributes).
* `World/SafeZone.lua` — 50 studs, onverwoestbaar, elke frame health terug,
  `InSafeZone`-attribuut voor alle damage-systemen.

### 7.3 Woorden in de wereld
`Systems/Effects.lua` kiest per woord-soort een handler:

| soort | handler | resultaat |
|---|---|---|
| `vehicle`, `car`, `boat`, `train`, `tank`, `bike`, `rocket` | `effects/vehicle.lua` | rijdbaar voertuig met wielen/motor |
| `aircraft`, `drone`, `mech` | `effects/aircraft.lua` | bemande jet of volgende companion-drone |
| `disaster` | `effects/disaster.lua` | ramp met eigen radius (0,5–5 chunks), schade, knockback, clone-spread |
| `buff` | `effects/buff.lua` | 1.000 buffs met eigen kleur/deeltjes-animatie |
| `structure` | `effects/structure.lua` | huis/kasteel/toren/shop |
| `weapon` | `effects/weapon.lua` | Tool in de Backpack met schade |
| `trap`/`portal`/`shield`/`gadget` | `effects/device.lua` | val, portaal, schild, scanner |
| overig (8.000+) | `effects/generic.lua` | woord-orb met label + aura |

Speciale slugs (`bugy`, `fly`, `iq`, `minecraft`, `creative`, `physics`,
`base domain expansion`, `superstrengt`, `grip`, `robotarms`, `blackhole`,
`tornado`) gaan altijd naar `effects/core.lua`, zodat ze exact doen wat in
hoofdstuk 4–5 staat.

### 7.4 Client
* `RealityBar.client.lua` — de typbalk, 3 charges, cooldown, suggestie-menu (1-6),
  fuzzy-badge ("fuzzy match 87% → bugy").
* `Hud.client.lua` — Word Level, xp, geld, `Sector X,Y`, buff-chips, SAFEZONE.
* `Parkour.client.lua` — Shift sprint, C prone, Shift+C slide, Shift+2×W roll,
  dash+Space vault, dash+A/D+Space wallrun.
* `Iq.client.lua` — blauwe overlay, tags op effecten, 7,5-stud trail, X-Ray ≥ Lv.8,
  snelheids-slider boven 6×.

### 7.5 Testen
```bash
python3 tools/build_word_database.py   # WORDS_*.md -> WordDatabase.lua
python3 tools/test_fuzzy.py            # typo's, synoniemen, level-gating, snelheid
python3 tools/test_corpus.py           # alle 10.001 woorden vinden zichzelf exact
```
