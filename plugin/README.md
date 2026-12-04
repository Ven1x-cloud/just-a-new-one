# RealitySync — de Studio-plugin

Deze plugin haalt de code **direct uit GitHub** en zet hem op de juiste plek in
Roblox Studio. Je hebt geen Node, geen Rojo en geen terminal nodig: één
bestand, één knop.

```
GitHub (deze repo)
   plugin/manifest.json     ← lijst met 29 bestanden + waar ze heen gaan
   src/shared/*.lua         ← worden ModuleScripts in ReplicatedStorage.shared
   src/server/*.lua         ← worden Scripts in ServerScriptService
   src/client/*.lua         ← worden LocalScripts in StarterPlayerScripts
            │
            ▼
   RealitySync.plugin.lua  (in Studio)
            │
            ▼
   Studio-place: alles staat klaar, druk op Play
```

---

## Installeren (3 minuten, eenmalig)

1. **Download het plugin-bestand**
   Open in je browser:
   `https://github.com/Ven1x-cloud/just-a-new-one/blob/arena/565bd773-just-a-new-one/plugin/RealitySync.plugin.lua`
   Klik rechtsboven op **Download raw file** (of `Raw` → rechtermuisknop →
   *Save as…*). Je krijgt `RealitySync.plugin.lua`.

2. **Open Studio** → bovenin de tab **PLUGINS** → knop **Plugins Folder**.
   Er opent een map op je computer (meestal
   `…\Roblox\Plugins`).

3. **Sleep het bestand in die map.** Klaar.

4. **Studio herstarten** (of het bestand verversen via *Plugins Folder*).
   Bovenin verschijnt de toolbar **REALITY 10001** met een knop.

> Alternatief: in Studio kun je het bestand ook in de Explorer zetten en
> rechtermuisknop → **Save as Local Plugin**. Het effect is hetzelfde.

---

## Gebruiken

1. Klik op de knop **Sync van GitHub** in de toolbar.
2. Rechts opent het paneel. Controleer:
   * **Repo**: `Ven1x-cloud/just-a-new-one`
   * **Branch**: `arena/565bd773-just-a-new-one`
     (zet dit op `main` zodra de branch is samengevoegd)
3. Klik **1. Sync nu**. Je ziet per bestand wat er gebeurt:

   | Teken | Betekenis |
   |---|---|
   | `+` | nieuw aangemaakt |
   | `~` | bijgewerkt (code was anders) |
   | `=` | ongewijzigd (overgeslagen) |
   | `!` | conflict: er staat iets met die naam dat geen script is |
   | `x` | ophalen mislukt (meestal een verkeerde branch) |

4. Klik **2. Maak spawn + lighting** (eenmalig): zet een SpawnLocation op
   (0,0,0) en zet de verlichting goed.
5. Druk op **Play**. De server bouwt zelf de chunk-wereld rond de spawn.

### Alleen controleren
Vink **"Alleen controleren"** aan om te zien wat er *zou* gebeuren zonder iets
te plaatsen. Handig als je bang bent dat je eigen wijzigingen overschreven
worden.

---

## Wat de plugin precies doet

| Stap | Detail |
|---|---|
| Manifest ophalen | `plugin/manifest.json` uit de repo (geen GitHub-API-limiet) |
| Bestand ophalen | `raw.githubusercontent.com/...`, met de GitHub-API als fallback |
| Naam bepalen | `Hud.client.lua` → LocalScript `Hud` in `StarterPlayerScripts` |
| Mappen maken | `World/Seed.lua` → Folder `World` → ModuleScript `Seed` |
| Overschrijven | alleen als de inhoud écht anders is (vergelijkt de broncode) |
| Veiligheid | plaatst alleen tekst in scripts; voert niets uit buiten Studio |

Wat het **niet** doet: geen `.rbxm`-modellen, geen textures, geen geluid. Alle
gebouwen, voertuigen en GUI's worden in code gemaakt (`shared/Build.lua`), dus
die heb je ook niet nodig.

---

## Als er iets misgaat

| Melding | Oorzaak / oplossing |
|---|---|
| `HTTP 404 voor …manifest.json` | Branch-veld klopt niet. Controleer de branch-naam in GitHub. |
| `Mislukt: HttpService…` | Zet in Studio: **Game Settings → Security → Allow HTTP Requests** aan (de plugin probeert dit zelf al). |
| `conflict` bij een bestand | Er staat al iets met die naam dat geen script is (bv. een Folder). Hernoem of verwijder dat object. |
| Alles `=` maar het spel werkt niet | Je bent vergeten op **Play** te drukken; de scripts draaien pas in een sessie. |
| Plugin verschijnt niet in de toolbar | Bestand staat niet in de Plugins-map, of Studio is niet herstart. |

---

## Voor de liefhebber: waarom geen Rojo?

Rojo is de professionele route (`rojo serve` + de Rojo-plugin) en werkt met
dezelfde bestanden. Dit project ondersteunt het ook: `default.project.json`
staat in de root.

Het verschil:

| | RealitySync-plugin | Rojo |
|---|---|---|
| Installatie | 1 bestand in de Plugins-map | Node installeren + `rojo serve` |
| Bron | GitHub (altijd de laatste versie) | je lokale map |
| Werkt zonder terminal | ✅ | ❌ |
| Live reload tijdens coderen | ❌ (opnieuw syncen) | ✅ |

Beide kunnen naast elkaar bestaan.
