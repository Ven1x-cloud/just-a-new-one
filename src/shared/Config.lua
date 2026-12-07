--[[
	Config.lua  —  Alle tunbare getallen op één plek.

	Regel: geen enkel magic number in de systems. Als een designer "de cooldown
	moet 20 seconden zijn" zegt, pas je alleen dit bestand aan.
]]

local Config = {}

-- === Reality Bar ============================================================
Config.RealityBar = {
	cooldown = 30, -- seconden per charge
	maxCharges = 3, -- stapelbaar tot 3
	chargeRegen = 30, -- zelfde als cooldown, los gehouden voor tuning
	typingDebounce = 0.15, -- (niet meer gebruikt) oude autocomplete-vertraging
	hintAfterChars = 2, -- (niet meer gebruikt) oude hint-drempel
	liveHints = false, -- GEEN woorden laten zien tijdens het typen; jij bedenkt ze zelf
	castLockout = 0.35, -- anti-dubbel-typen na een cast
}

-- === Woord-Level ===========================================================
Config.WordLevel = {
	startLevel = 0,
	maxLevel = 50,
	xpPerLevel = 100, -- basis; schaalt meetkundig
	xpGrowth = 1.25,
	xpPerKill = 12,
	xpPerChunk = 2, -- nieuwe chunk ontdekt
	xpPerMinuteAlive = 4,
}

-- === Wereld / chunks =======================================================
Config.World = {
	chunkSize = 512, -- studs
	viewDistance = 2, -- chunks in elke richting rond de speler
	maxLoadedChunks = 400,
	chunkBuildBudgetMs = 4, -- per frame bouwen, daarna verder volgende frame
	seedMin = 1,
	seedMax = 9007199254740, -- blijft veilig binnen Lua-double precisie
	worldLimit = 10000000000000000, -- 10 quadriljoen studs (Virtual Sector Coordinates)
	edgeStitch = 64, -- studs overlap voor naadloze chunk-randen
	spawnSafezoneRadius = 50, -- studs, onverwoestbaar, 0 schade

	-- Terrein: "smooth" = echte Roblox Terrain (glooiende voxels),
	-- "parts" = de oude blokken (fallback / vergelijken).
	terrainMode = "smooth",
	terrainVoxel = 16, -- kolombreedte in studs (kleiner = fijner maar trager)
	seaLevel = 2, -- studs: hieronder vult Terrain water in de oceaan-biome
}

-- Tijdens ontwikkelen: levels uit, testknoppen aan.
Config.Testing = {
	unlockAllWords = true, -- ieder woord werkt, ongeacht Word Level
	spawnNpcButton = true, -- knop "NPC" in de HUD
	maxNpcs = 6,
	npcHealth = 120,
	npcDamage = 8,
	npcAttackRange = 10,
	npcAttackCooldown = 1.2,
	npcLifetime = 300, -- seconden; daarna ruimt de server hem op
	npcWords = 3, -- aantal random woorden dat een NPC kent
	npcAggroRange = 400, -- vanaf hier ziet een NPC je en komt hij op je af
	npcWalkSpeed = 19,
	npcChaseSpeed = 26,
	npcJump = true,

	-- Automatisch NPC's blijven spawnen rond spelers (testen zonder knop)
	autoSpawnNpcs = true,
	autoSpawnInterval = 15, -- seconden tussen twee spawns
	autoSpawnMax = 5, -- nooit meer dan dit aantal automatische NPC's
	autoSpawnMinDistance = 70, -- niet meteen bovenop de speler
	autoSpawnMaxDistance = 220,
}

-- === Voertuigen =============================================================
-- De server bestuurt voertuigen met echte physics (zie Systems/Drive.lua).
Config.Vehicle = {
	maxSpeed = 90, -- studs/s bij vol gas
	reverseSpeed = 35,
	accel = 7, -- hoe snel je op snelheid bent (hoger = sneller)
	brake = 10, -- afremmen zonder gas
	turnRate = 2.6, -- draaisnelheid (rad/s bij volle stuuruitslag)
	grip = 14, -- zijwaartse grip (hoger = minder glijden)
	stopAfterSeconds = 6, -- auto stopt vanzelf als er niemand in zit
	buggyMaxSpeed = 70,
	buggyAccel = 12,
	buggyTurnRate = 3.4,
}

-- === Laadscherm =============================================================
-- Winkel: knop staat er al, de inhoud komt in stage 4.
Config.Shop = {
	label = "SHOP",
	hint = "winkel opent in stage 4",
}

Config.Loading = {
	-- Zet hier je Roblox-asset-ID neer zodra je de thumbnail hebt geüpload,
	-- bijvoorbeeld "rbxassetid://1234567890". Leeg = geanimeerde sterrenachtergrond.
	imageId = "rbxassetid://127306154718958",
	title = "REALITY 10001",
	subtitle = "typ de wereld bij elkaar",
	minDuration = 3.5, -- seconden; nooit korter, ook al is de server sneller
	holdDuration = 1, -- seconde wachten op "100%" voordat het faden begint
	fadeDuration = 2.5, -- fade-duur (ruim binnen 5 seconden)
	tips = {
		"Typ fout — het systeem snapt je toch. bugi = bugy.",
		"3 charges, 30 seconden per charge. Spaar ze op.",
		"apocalypse heeft een bereik van 0,5 tot 5 chunks.",
		"base domain expansion: breek de 4 cores zodra de eigenaar dood is.",
		"Shift = sprint, C = liggen, Shift+C = slide, Shift+2xW = roll.",
		"Q = dash (ook in de lucht en met fly). Dubbel-W werkt ook.",
		"iq / hack / cheat geven een blauwe tactische HUD.",
		"Elke server heeft een eigen seed. Dezelfde chunk komt altijd terug.",
	},
}

-- === Decoratie (3D gras, zand, unieke bomen) ===============================
Config.Decor = {
	grassPerChunk = 18, -- graspolletjes per chunk (1 part per pol)
	treesPerChunk = 3, -- unieke bomen per chunk
	rocksPerChunk = 2,
	swayEnabled = true,
	swayAmplitude = 0.14, -- radialen
	swaySpeed = 1.3,
	swayRadius = 900, -- alleen binnen deze afstand animeren (performance)
	windParticlesPerChunk = 4, -- zand/stof-emitters in woestijn/biomes
	ambientLighting = true,
}

-- === Sfeer / biome =========================================================
Config.Biomes = {
	{ name = "Grasvlakte", material = "Grass", topColor = Color3.fromRGB(86, 130, 70), rock = "Slate" },
	{ name = "Woestijn", material = "Sand", topColor = Color3.fromRGB(214, 190, 140), rock = "Sandstone" },
	{ name = "Sneeuw", material = "Snow", topColor = Color3.fromRGB(235, 240, 245), rock = "Ice" },
	{ name = "Vulkanisch", material = "Basalt", topColor = Color3.fromRGB(60, 55, 55), rock = "Basalt" },
	{ name = "Oerwoud", material = "LeafyGrass", topColor = Color3.fromRGB(52, 110, 60), rock = "Mud" },
	{ name = "Kristal", material = "Glass", topColor = Color3.fromRGB(150, 210, 230), rock = "Glass" },
	{ name = "Oceaan", material = "Sand", topColor = Color3.fromRGB(200, 190, 150), rock = "Sandstone" },
	{ name = "Maan", material = "Rock", topColor = Color3.fromRGB(150, 150, 155), rock = "Rock" },
}

-- === Effects ===============================================================
Config.Effects = {
	-- Verb-effecten leven langer dan de oude 1-seconde-orbs (tot ~2 min voor
	-- gebouwen), dus de cap staat ruimer: anders zit je na 12 casts op slot.
	hardCapPerPlayer = 30, -- max gelijktijdige eigen effecten (serverperformance)
	globalCapPerServer = 140,
	maxRangeChunks = 5, -- grootste apocalyps (uit de woordenlijst)
	chunkStuds = 512,
	debrisLifetime = 300,
}

-- === Combat ================================================================
Config.Combat = {
	defaultHealth = 100,
	respawnTime = 3,
	friendlyFire = true, -- FFA PvPvPvP: iedereen is een doelwit
	killXp = 12,
}

-- === Movement ==============================================================
Config.Movement = {
	walkSpeed = 18,
	sprintMultiplier = 1.6, -- Shift
	proneMultiplier = 0.35, -- C
	slideBoost = 1.25, -- Shift+C
	rollBoost = 1.45, -- Shift + 2x W
	airSpeedMultiplier = 3, -- "fly"
	jumpBonus = 2, -- "fly"
	dashJumpMultiplier = 6, -- "fly" jump-dash
	dashCooldown = 1.15, -- seconden tussen twee dashes (Q of dubbel-W)
	dashSpeed = 1.45, -- (oud) snelheidsfactor, nu vervangen door afstand/tijd
	dashAirBoost = 1.8, -- extra boost in de lucht / met "fly"
	dashDuration = 0.4, -- (oud) korte burst
	-- Status-effecten (bevriezen, zweven, vertragen) en hun bewaking
	maxWalkSpeed = 90, -- harde bovengrens, ook met buffs
	statusWatchdog = 0.5, -- seconden tussen twee controles op "vast" zitten
	dashDistance = 40, -- studs die een dash je vooruit brengt
	dashGlideTime = 2.2, -- seconden waarin die 40 studs verdeeld worden (glooiend)
	flySpeed = 38, -- topsnelheid met "fly" (was: oneindig versnellen)
	flyAccel = 8, -- hoe snel je die snelheid haalt
	wallRunGripBonus = 1.35, -- "grip" / "robotarms"
}

-- === UI ====================================================================
-- Fonts veilig opvragen: niet elke Studio-versie kent elk Enum.Font-lid.
-- Zonder deze guard crasht de hele GUI-builder op een onbekende fontnaam.
local function safeFont(name, fallback)
	local ok, value = pcall(function()
		return Enum.Font[name]
	end)
	if ok and value then
		return value
	end
	return fallback or Enum.Font.Gotham
end

Config.UI = {
	accent = Color3.fromRGB(90, 200, 255),
	accentWarm = Color3.fromRGB(255, 150, 70),
	danger = Color3.fromRGB(255, 80, 80),
	ok = Color3.fromRGB(110, 230, 140),
	panel = Color3.fromRGB(16, 18, 24),
	panelLight = Color3.fromRGB(28, 32, 42),
	text = Color3.fromRGB(235, 240, 250),
	textDim = Color3.fromRGB(150, 160, 180),
	font = safeFont("GothamMedium", safeFont("Gotham")),
	fontBold = safeFont("GothamBold", safeFont("Gotham")),
	mono = safeFont("Code", safeFont("Gotham")),

	-- Reality Bar-stijl: zwarte letters in een mat-doorzichtige bel met witte rand
	frost = Color3.fromRGB(240, 243, 248),
	frostTransparency = 0.16,
	strokeWhite = Color3.fromRGB(255, 255, 255),
	ink = Color3.fromRGB(16, 16, 18),
	inkSoft = Color3.fromRGB(92, 96, 106),
	chargeDot = Color3.fromRGB(124, 18, 24),
	chargeDotEmpty = Color3.fromRGB(58, 24, 26),
}

return Config
