# In Studio krijgen — 3 routes (van meest naar minst zeker)

De plugin werkt, maar **Studio laadt losse `.lua`-bestanden uit de Plugins-map
niet altijd**. Daarom zijn er nu drie routes. Begin bij route 1 als je gewoon
wilt spelen.

---

## Route 1 — Kant-en-klaar place-bestand (gegarandeerd, 30 seconden)

`place/Reality10001.rbxlx` is een **compleet Roblox-place-bestand** met alle 29
scripts al op de juiste plek.

1. Download:
   `https://github.com/Ven1x-cloud/just-a-new-one/blob/arena/565bd773-just-a-new-one/place/Reality10001.rbxlx`
   (knop **Download raw file**)
2. Dubbelklik het bestand (of: Studio → **File → Open from File**).
3. Druk op **Play**. Klaar.

Je hoeft niets te installeren. De server bouwt zelf de wereld, de GUI en de
woorddetectie.

---

## Route 2 — Command Bar (1 minuut, geen installatie)

Werkt in je **eigen** place (bijv. een lege Baseplate).

1. Open je place in Studio.
2. **View → Command Bar** (onderin).
3. Open `plugin/CommandBarSync.lua`, selecteer alles (Ctrl+A), kopieer.
4. Plak in de Command Bar, druk **Enter**.
5. Wacht op `[Sync] klaar: 29 nieuw…` in Output. Daarna **Play**.

Het haalt de nieuwste code rechtstreeks van GitHub. Bij een update plak je het
opnieuw.

> Werkt dit niet? Zet **Game Settings → Security → Allow HTTP Requests** aan en
> probeer opnieuw.

---

## Route 3 — De plugin (voor herhaald syncen)

Gebruik de **`.rbxmx`**-versie, niet de `.lua`:

1. Download `plugin/RealitySync.rbxmx`.
2. Studio → tab **PLUGINS** → **Plugins Folder**.
3. Sleep `RealitySync.rbxmx` in die map.
4. Studio **herstarten**.
5. Bovenin: knop **REALITY 10001** → paneel → **1. Sync nu**.

### Zo weet je of de plugin geladen is
In **View → Output** moet bij het starten van Studio staan:

```
[RealitySync] plugin geladen — GUI wordt opgebouwd…
[RealitySync] klaar. Toolbar 'REALITY 10001' → knop 'Sync van GitHub'.
```

Zie je die regels niet, dan is het bestand niet als plugin geladen (verkeerde
map, verkeerde extensie, of Studio niet herstart).

### In het paneel
| Veld/knop | Betekenis |
|---|---|
| Repo | `Ven1x-cloud/just-a-new-one` |
| Branch | `arena/565bd773-just-a-new-one` (na de merge: `main`) |
| Alleen controleren | laat zien wat er zou gebeuren, plaatst niets |
| 1. Sync nu | haalt alle scripts op |
| 2. Maak spawn + lighting | SpawnLocation + verlichting (eenmalig) |

Per bestand zie je: `+` nieuw, `~` bijgewerkt, `=` ongewijzigd, `!` conflict,
`x` ophalen mislukt.

---

## Wat de plugin/het script precies doet

| Stap | Detail |
|---|---|
| Manifest | `plugin/manifest.json` uit de repo (geen GitHub-API-limiet) |
| Bestanden | `raw.githubusercontent.com`, met de GitHub-API als fallback |
| Naam | `Hud.client.lua` → LocalScript `Hud` in `StarterPlayerScripts` |
| Mappen | `World/Seed.lua` → Folder `World` → ModuleScript `Seed` |
| Overschrijven | alleen als de broncode echt anders is |
| Veiligheid | plaatst alleen tekst in scripts, voert niets uit buiten Studio |

Wat het **niet** doet: geen `.rbxm`-modellen, textures of geluid. Alle
gebouwen, voertuigen en GUI's worden in code gemaakt.

---

## Wat er in deze versie gefixt is

| Bug | Gevolg | Fix |
|---|---|---|
| `local button` werd twee keer gebruikt (toolbar-knop én UI-hulpje) | plugin crashte op `button.Click` → leeg paneel | hulpje heet nu `makeButton`, toolbar-knop `toolbarButton` |
| LocalScripts stonden in een **Folder** die `StarterPlayerScripts` heette | client-scripts draaiden nooit → geen GUI | place-generator gebruikt nu de echte StarterPlayerScripts |
| `Enum.Font.GothamMedium` bestaat niet in elke Studio-versie | hele GUI-builder kon crashen | `safeFont()` met fallback in `Config.lua` |

Beide fouten worden nu automatisch getest:
`tools/test_plugin_runtime.py` (start de plugin met een nagebootste Studio) en
`tools/test_place.py` (controleert de scriptstructuur).

---

## Problemen oplossen

| Verschijnsel | Oorzaak | Oplossing |
|---|---|---|
| Er gebeurt niets, geen toolbar | `.lua` in Plugins-map wordt niet geladen | Gebruik `RealitySync.rbxmx` (route 3) of route 1 |
| Geen `[RealitySync]` in Output | plugin niet geladen | Plugins-map controleren + Studio herstarten |
| `HTTP 404 voor …manifest.json` | branch-veld klopt niet | Branch exact overnemen uit GitHub |
| `Mislukt: HttpService…` | HTTP-aanvragen uit | Game Settings → Security → Allow HTTP Requests |
| `conflict` bij een bestand | er staat al iets met die naam dat geen script is | Dat object hernoemen of verwijderen |
| Alles `=` maar niets gebeurt | je bent niet op **Play** gegaan | Op Play drukken: scripts draaien alleen in een sessie |
| Wereld is leeg bij Play | chunks streamen per frame | 1-2 seconden wachten; check Output op `[Boot] ServerSeed` |
| Geen GUI tijdens Play | client-scripts draaien niet | kijk naar de rode balk met de foutmelding (Boot-diagnose) en naar `[Client]` in Output |

---

## Waarom niet alleen Rojo?

Rojo is de professionele route en werkt met dezelfde bestanden
(`default.project.json` staat in de root). Maar Rojo vereist Node en een
terminal. Deze drie routes hebben dat niet nodig. Ze kunnen naast elkaar
bestaan.
