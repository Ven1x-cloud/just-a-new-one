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
	typingDebounce = 0.15, -- seconden voordat autocomplete start
	hintAfterChars = 2, -- hoeveel letters voor de eerste hint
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
	hardCapPerPlayer = 12, -- max gelijktijdige eigen effecten (serverperformance)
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
}

return Config
