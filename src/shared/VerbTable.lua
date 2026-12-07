--[[
	VerbTable.lua  —  "wat moet dit woord DOEN?"

	De database heeft 10.001 woorden. Ze zijn bijna allemaal gegroepeerd in
	families van 50 (apoc-fire-tim, weapon-gun2-zoe, buff-ice-nova, ...). In
	plaats van 10.001 aparte effecten te schrijven, kent elk woord een *werkwoord*
	(verb) met een paar parameters. Eén verb = één echte gameplay-actie:

	  slash       zwaai die alles voor je raakt (schade + knockback)
	  shoot       projectiel dat inslaat en ontploft
	  explode     explosie met krater in het terrein
	  beam        laserstraal die alles op de lijn raakt
	  strike      vallende meteoren/aanval uit de lucht
	  weather     regen van vuur/ijs/bliksem/zuur in een gebied
	  quake       aardbeving: kraters + weggeblazen spelers
	  flood       water dat in het gebied stijgt
	  summon      metgezel die achter je vijanden aan gaat
	  clone       kopieën van jezelf die ontploffen
	  freeze      vijanden vast in ijs
	  plague      gifwolk met schade over tijd
	  gravity     vijanden zweven hulpeloos
	  pull        zuigkracht naar één punt (void/blackhole)
	  time        vertraging voor iedereen behalve jij
	  mind        vijanden oplichten + markeren (scan/hack)
	  invisible   stealth: je wordt doorschijnend
	  buff        snelheid/kracht/verdediging/genezing/lucht-element
	  blink       flits vooruit (teleport)
	  flight      tijdelijk vliegen
	  heal        genezing voor jou en wie dichtbij staat
	  loot        munten/schatten die je kan oprapen
	  soundwave   schokgolf van geluid (knockback)
	  lightshow   vuurwerk/disco (geen schade, wel spektakel)
	  sport       stuiterende bal met echte physics
	  mutate      jezelf groot en sterk maken
	  elementburst ontploffing van één element met status-effect
	  supernova   alles tegelijk: grote schade + alle statussen
	  dispel      vijandelijke effecten uit zetten (counter-woorden)
	  pulse       laatste redmiddel: bol die vijanden blijft prikken
	  build/vehicle/aircraft/device/weapon_tool  → bestaande handlers

	Deze module is puur data + string-matching (geen Roblox-API's), zodat
	tools/test_verbs.py hem buiten Roblox kan testen op alle 10.001 woorden.
]]

local VerbTable = {}

-- label = voor de UI/docs, color = standaardkleur, kind = soort actie
VerbTable.VERBS = {
	slash = { label = "Slash", color = "wit" },
	shoot = { label = "Schot", color = "oranje" },
	explode = { label = "Explosie", color = "oranje" },
	beam = { label = "Straal", color = "cyaan" },
	strike = { label = "Aanval uit de lucht", color = "rood" },
	weather = { label = "Weer", color = "cyaan" },
	quake = { label = "Aardbeving", color = "bruin" },
	flood = { label = "Overstroming", color = "blauw" },
	summon = { label = "Summon", color = "groen" },
	clone = { label = "Kloon", color = "paars" },
	freeze = { label = "Bevriezen", color = "ijs" },
	plague = { label = "Plaag", color = "groen" },
	gravity = { label = "Zwaartekracht", color = "paars" },
	pull = { label = "Zuigkracht", color = "paars" },
	time = { label = "Tijdvertraging", color = "geel" },
	mind = { label = "Mind-scan", color = "blauw" },
	invisible = { label = "Onzichtbaar", color = "grijs" },
	buff = { label = "Buff", color = "goud" },
	blink = { label = "Blink", color = "cyaan" },
	flight = { label = "Vliegen", color = "wit" },
	heal = { label = "Genezing", color = "groen" },
	loot = { label = "Buit", color = "goud" },
	soundwave = { label = "Geluidsgolf", color = "roze" },
	lightshow = { label = "Lichtshow", color = "roze" },
	sport = { label = "Sport", color = "wit" },
	mutate = { label = "Mutatie", color = "groen" },
	elementburst = { label = "Element", color = "cyaan" },
	supernova = { label = "Supernova", color = "wit" },
	dispel = { label = "Tegen-effect", color = "grijs" },
	prop = { label = "Voorwerp gooien", color = "staal" },
	build = { label = "Bouwen", color = "bruin" },
	vehicle = { label = "Voertuig", color = "rood" },
	aircraft = { label = "Luchtvaartuig", color = "wit" },
	device = { label = "Apparaat", color = "grijs" },
	weapon_tool = { label = "Wapen in je hand", color = "staal" },
}

VerbTable.COLORS = {
	wit = { 240, 245, 255 },
	rood = { 255, 90, 90 },
	oranje = { 255, 160, 70 },
	geel = { 255, 225, 90 },
	groen = { 110, 225, 120 },
	cyaan = { 110, 230, 255 },
	blauw = { 90, 140, 255 },
	paars = { 180, 130, 255 },
	roze = { 255, 130, 200 },
	bruin = { 165, 120, 80 },
	staal = { 190, 200, 215 },
	grijs = { 170, 175, 185 },
	ijs = { 190, 235, 255 },
	goud = { 255, 205, 90 },
}

-- === 1. families: "eerste twee woorden van de slug" -> verb ==================
local FAMILY = {
	-- rampen (1.300 woorden)
	["apoc fire"] = "weather:fire",
	["apoc ice"] = "freeze",
	["apoc storm"] = "weather:lightning",
	["apoc flood"] = "flood",
	["apoc earth"] = "quake",
	["apoc plague"] = "plague",
	["apoc undead"] = "summon:undead",
	["apoc ghost"] = "summon:ghost",
	["apoc robot"] = "summon:robot",
	["apoc alien"] = "strike",
	["apoc magic"] = "beam:magic",
	["apoc war"] = "strike",
	["apoc void"] = "pull:blackhole",
	["apoc time"] = "time",
	["apoc clone"] = "clone",
	["apoc mutate"] = "mutate",
	["apoc nature"] = "summon:nature",
	["apoc sonic"] = "soundwave",
	["apoc gravity"] = "gravity",
	["apoc ultimate"] = "supernova",

	-- buffs (1.001 woorden)
	["buff speed"] = "buff:speed",
	["buff strength"] = "buff:damage",
	["buff defense"] = "buff:defense",
	["buff healing"] = "buff:heal",
	["buff jump"] = "buff:jump",
	["buff fire"] = "buff:fire",
	["buff ice"] = "buff:ice",
	["buff lightning"] = "buff:lightning",
	["buff shadow"] = "buff:shadow",
	["buff light"] = "buff:light",
	["buff nature"] = "buff:nature",
	["buff cosmic"] = "buff:cosmic",
	["buff tech"] = "buff:tech",
	["buff time"] = "buff:time",
	["buff size"] = "mutate",
	["buff luck"] = "buff:luck",
	["buff sonic"] = "buff:sonic",
	["buff water"] = "buff:water",
	["buff air"] = "buff:air",
	["buff god"] = "buff:god",

	-- wapens (600 woorden)
	["weapon blade"] = "slash",
	["weapon gun"] = "shoot",
	["weapon explosive"] = "explode",
	["weapon magic"] = "beam:magic",
	["weapon energy"] = "beam:energy",

	-- voertuigen, vliegtuigen, drones, mechs
	["vehicle car"] = "vehicle:car",
	["vehicle boat"] = "vehicle:boat",
	["vehicle train"] = "vehicle:train",
	["vehicle tank"] = "vehicle:tank",
	["vehicle bike"] = "vehicle:bike",
	["vehicle rocket"] = "vehicle:rocket",
	["vehicle hover"] = "vehicle:hover",
	["vehicle plane"] = "aircraft:plane",
	["vehicle ufo"] = "aircraft:ufo",
	["vehicle drone"] = "aircraft:drone",
	["vehicle mech"] = "aircraft:mech",
	["time car"] = "vehicle:car",
	["time ship"] = "vehicle:boat",
	["toy car"] = "vehicle:car",
	["hover saucer"] = "aircraft:ufo",

	-- gebouwen (250) + apparaten
	["building house"] = "build",
	["building castle"] = "build",
	["building tower"] = "build",
	["building shop"] = "build",
	["building trap"] = "device:trap",
	["trap spike"] = "device:trap",
	["trap laser"] = "beam:laser",
	["portal warp"] = "device:portal",
	["shield barrier"] = "device:shield",
	["gadget booster"] = "flight",
	["gadget scanner"] = "mind",

	-- powers (450)
	["power teleport"] = "blink",
	["power mind"] = "mind",
	["power element"] = "elementburst",
	["power time"] = "time",
	["power stealth"] = "invisible",
	["power ultimate"] = "supernova",

	-- wezens (200), items (200), events (250)
	["creature pet"] = "summon:pet",
	["creature monster"] = "summon:monster",
	["creature dragon"] = "summon:dragon",
	["creature robot"] = "summon:robot",
	["item tool"] = "weapon_tool",
	["item potion"] = "heal",
	["item treasure"] = "loot",
	["item key"] = "loot",
	["event weather"] = "weather:rain",
	["event festival"] = "lightshow",
	["event sport"] = "sport",
	["event music"] = "soundwave",
}

-- Eén-token families (als het tweede woord onbekend is)
local FAMILY_ONE = {
	apoc = "explode",
	buff = "buff:speed",
	weapon = "shoot",
	vehicle = "vehicle",
	drone = "aircraft",
	mech = "aircraft",
	building = "build",
	power = "blink",
	creature = "summon",
	item = "loot",
	event = "lightshow",
	trap = "device:trap",
	portal = "device:portal",
	shield = "device:shield",
	gadget = "shoot",
	hover = "aircraft",
	toy = "sport",
	time = "time",
}

-- === 2. losse woorden: keyword -> verb ======================================
-- Volgorde is belangrijk: specifieke woorden eerst.
local KEYWORDS = {
	{ "blackhole", "pull:blackhole" }, { "black hole", "pull:blackhole" }, { "singularity", "pull:blackhole" },
	{ "void", "pull:void" }, { "zeropoint", "pull:void" },
	{ "tornado", "pull:tornado" }, { "hurricane", "pull:tornado" }, { "cyclone", "pull:tornado" },
	{ "whirlpool", "pull:tornado" }, { "vortex", "pull:tornado" },
	{ "gravity", "gravity" }, { "levitat", "gravity" }, { "antigrav", "gravity" }, { "zerog", "gravity" },
	{ "supernova", "supernova" }, { "realityshatter", "supernova" }, { "apocalypse", "supernova" },
	{ "earthquake", "quake" }, { "quake", "quake" }, { "seismic", "quake" }, { "tremor", "quake" },
	{ "tsunami", "flood" }, { "flood", "flood" }, { "wave", "flood" }, { "tide", "flood" },
	{ "volcano", "weather:fire" }, { "eruption", "weather:fire" }, { "lava", "weather:fire" },
	{ "snowstorm", "weather:snow" }, { "hailstorm", "weather:snow" }, { "sandstorm", "weather:sand" },
	{ "firestorm", "weather:fire" }, { "thunderstorm", "weather:lightning" }, { "icestorm", "freeze" },
	{ "meteor", "strike" }, { "comet", "strike" }, { "asteroid", "strike" }, { "airstrike", "strike" },
	{ "orbitalstrike", "strike" }, { "lightning", "weather:lightning" }, { "thunder", "weather:lightning" },
	{ "storm", "weather:lightning" }, { "tempest", "weather:lightning" },
	{ "iceage", "freeze" }, { "blizzard", "freeze" }, { "frost", "freeze" }, { "freeze", "freeze" },
	{ "freezer", "freeze" }, { "cryo", "freeze" }, { "permafrost", "freeze" }, { "glacier", "freeze" },
	{ "snowglobe", "weather:snow" },
	{ "acidrain", "weather:acid" }, { "acid", "weather:acid" }, { "toxic", "plague" },
	{ "plague", "plague" }, { "virus", "plague" }, { "poison", "plague" }, { "gas", "plague" },
	{ "radiation", "plague" }, { "radiationburst", "plague" },
	{ "clone", "clone" }, { "mirrorimage", "clone" }, { "decoy", "clone" }, { "duplicate", "clone" },
	{ "time", "time" }, { "slowmo", "time" }, { "slow", "time" }, { "stasis", "time" },
	{ "rewind", "time" }, { "hourglass", "time" }, { "timeanchor", "time" },
	{ "invisib", "invisible" }, { "stealth", "invisible" }, { "cloak", "invisible" },
	{ "smoke", "invisible" }, { "disguise", "invisible" }, { "phase", "blink" },
	{ "teleport", "blink" }, { "blink", "blink" }, { "warp", "blink" }, { "telekin", "pull" },
	{ "mind", "mind" }, { "iq", "mind" }, { "hack", "mind" }, { "scan", "mind" }, { "psy", "mind" },
	{ "jetpack", "flight" }, { "jetwing", "flight" }, { "wingsuit", "flight" }, { "wing", "flight" },
	{ "glider", "flight" }, { "paraglid", "flight" }, { "fly", "flight" }, { "flight", "flight" },
	{ "hover", "flight" }, { "rocketboots", "flight" }, { "jetboots", "flight" }, { "balloon", "flight" },
	{ "heal", "heal" }, { "medkit", "heal" }, { "medicine", "heal" }, { "potion", "heal" },
	{ "apple", "heal" }, { "banana", "heal" }, { "steak", "heal" }, { "pizza", "heal" },
	{ "cake", "heal" }, { "popcorn", "heal" }, { "soup", "heal" }, { "waterbottle", "heal" },
	{ "coin", "loot" }, { "treasure", "loot" }, { "chest", "loot" }, { "loot", "loot" },
	{ "gift", "loot" }, { "key", "loot" }, { "crystal", "loot" }, { "geode", "loot" },
	{ "dispel", "dispel" }, { "cleanse", "dispel" }, { "antidote", "dispel" }, { "purge", "dispel" },
	{ "counter", "dispel" }, { "unspawn", "dispel" }, { "unmake", "dispel" }, { "cancel", "dispel" },
	{ "music", "soundwave" }, { "song", "soundwave" }, { "sonic", "soundwave" }, { "drum", "soundwave" },
	{ "piano", "soundwave" }, { "harp", "soundwave" }, { "guitar", "soundwave" }, { "horn", "soundwave" },
	{ "speaker", "soundwave" }, { "shout", "soundwave" }, { "scream", "soundwave" },
	{ "firework", "lightshow" }, { "festival", "lightshow" }, { "disco", "lightshow" },
	{ "party", "lightshow" }, { "spotlight", "lightshow" }, { "lantern", "lightshow" },
	{ "aurora", "lightshow" }, { "lasershow", "lightshow" }, { "stage", "lightshow" },
	{ "ball", "sport" }, { "sport", "sport" }, { "goal", "sport" }, { "skateboard", "sport" },
	{ "snowboard", "sport" }, { "basketball", "sport" }, { "football", "sport" },
	{ "jetpack", "flight" }, { "rocket", "shoot" }, { "missile", "shoot" }, { "launcher", "shoot" },
	{ "cannon", "shoot" }, { "railgun", "beam:energy" }, { "laser", "beam:laser" }, { "beam", "beam" },
	{ "plasma", "beam:energy" }, { "gun", "shoot" }, { "rifle", "shoot" }, { "pistol", "shoot" },
	{ "sniper", "shoot" }, { "shotgun", "shoot" }, { "bow", "shoot" }, { "crossbow", "shoot" },
	{ "archery", "shoot" }, { "turret", "shoot" }, { "minigun", "shoot" }, { "netgun", "shoot" },
	{ "grenade", "explode" }, { "bomb", "explode" }, { "dynamite", "explode" }, { "tnt", "explode" },
	{ "c4", "explode" }, { "mine", "device:trap" }, { "minefield", "explode" },
	{ "sword", "slash" }, { "blade", "slash" }, { "katana", "slash" }, { "axe", "slash" },
	{ "hammer", "slash" }, { "spear", "slash" }, { "lance", "slash" }, { "staff", "slash" },
	{ "scythe", "slash" }, { "dagger", "slash" }, { "knife", "slash" }, { "kunai", "slash" },
	{ "shuriken", "slash" }, { "club", "slash" }, { "whip", "slash" }, { "fist", "slash" },
	{ "punch", "slash" }, { "kick", "slash" }, { "headbutt", "slash" }, { "claw", "slash" },
	{ "jaws", "slash" }, { "fangs", "slash" },
	{ "speedboat", "vehicle" }, { "jetski", "vehicle" }, { "hovercraft", "vehicle" },
	{ "snowmobile", "vehicle" }, { "motorbike", "vehicle" }, { "motorcycle", "vehicle" },
	{ "firetruck", "vehicle" }, { "ambulance", "vehicle" }, { "bulldozer", "vehicle" },
	{ "excavator", "vehicle" }, { "forklift", "vehicle" }, { "tractor", "vehicle" },
	{ "schoolbus", "vehicle" }, { "limo", "vehicle" }, { "segway", "vehicle" },
	{ "ferry", "vehicle" }, { "yacht", "vehicle" }, { "canoe", "vehicle" }, { "kayak", "vehicle" },
	{ "raft", "vehicle" }, { "sailboat", "vehicle" }, { "submarine", "vehicle" },
	{ "minecart", "vehicle" }, { "tram", "vehicle" }, { "monorail", "vehicle" },
	{ "aeroplane", "aircraft" }, { "airplane", "aircraft" }, { "seaplane", "aircraft" },
	{ "biplane", "aircraft" }, { "glider", "flight" }, { "daedalus", "vehicle" },
	{ "iceberg", "freeze" }, { "icesheet", "freeze" }, { "rainbow", "lightshow" },
	{ "umbrella", "device:shield" }, { "jackhammer", "slash" }, { "sandcastle", "build" },
	{ "snowman", "build" }, { "igloo", "build" }, { "hurdle", "sport" }, { "dodgeball", "sport" },
	{ "bowling", "sport" }, { "juggl", "sport" }, { "tightrope", "sport" }, { "gymnast", "sport" },
	{ "barbell", "sport" }, { "treadmill", "sport" }, { "coffee", "heal" }, { "honey", "heal" },
	{ "burger", "heal" }, { "sushi", "heal" }, { "cookie", "heal" }, { "chocolate", "heal" },
	{ "sandwich", "heal" }, { "icecream", "heal" }, { "bread", "heal" }, { "cheese", "heal" },
	{ "walrus", "summon" }, { "camel", "summon" }, { "albatross", "summon" }, { "mammoth", "summon" },
	{ "horse", "summon" }, { "cow", "summon" }, { "pig", "summon" }, { "sheep", "summon" },
	{ "chicken", "summon" }, { "duck", "summon" }, { "goose", "summon" }, { "owl", "summon" },
	{ "fox", "summon" }, { "deer", "summon" }, { "rabbit", "summon" }, { "mouse", "summon" },
	{ "whale", "summon" }, { "dolphin", "summon" }, { "octopus", "summon" }, { "squid", "summon" },
	{ "jellyfish", "summon" }, { "turtle", "summon" }, { "lizard", "summon" },
	{ "crocodile", "summon" }, { "dino", "summon" }, { "raptor", "summon" }, { "bee", "summon" },
	{ "ant", "summon" }, { "worm", "summon" }, { "snail", "summon" }, { "panda", "summon" },
	{ "koala", "summon" }, { "penguin", "summon" }, { "seal", "summon" }, { "otter", "summon" },
	{ "cheetah", "summon" }, { "leopard", "summon" }, { "gorilla", "summon" }, { "rhino", "summon" },
	{ "hippo", "summon" }, { "elephant", "summon" }, { "giraffe", "summon" }, { "zebra", "summon" },
	{ "kangaroo", "summon" }, { "zwaard", "slash" }, { "bijl", "slash" }, { "hamer", "slash" }, { "speer", "slash" },
	{ "mes", "slash" }, { "knots", "slash" }, { "sabel", "slash" }, { "houw", "slash" },
	{ "pistool", "shoot" }, { "geweer", "shoot" }, { "kanon", "shoot" }, { "boog", "shoot" },
	{ "pijl", "shoot" }, { "bom", "explode" }, { "granaat", "explode" },
	{ "vuur", "weather:fire" }, { "vlam", "weather:fire" }, { "ijs", "freeze" }, { "vorst", "freeze" },
	{ "sneeuw", "freeze" }, { "bliksem", "weather:lightning" }, { "donder", "weather:lightning" },
	{ "windstoot", "soundwave" }, { "wervelwind", "pull:tornado" }, { "zandstorm", "weather:sand" },
	{ "vleugel", "flight" }, { "vlieg", "flight" }, { "vliegtuig", "aircraft" },
	{ "helikopter", "aircraft" }, { "raket", "vehicle" }, { "auto", "vehicle" }, { "boot", "vehicle" },
	{ "schip", "vehicle" }, { "trein", "vehicle" }, { "tank", "vehicle" }, { "fiets", "vehicle" },
	{ "schild", "device:shield" }, { "poort", "device:portal" }, { "valstrik", "device:trap" },
	{ "genezing", "heal" }, { "genez", "heal" }, { "drankje", "heal" }, { "eten", "heal" },
	{ "tijd", "time" }, { "klok", "time" }, { "zwaartekracht", "gravity" }, { "zwartgat", "pull" },
	{ "aardbeving", "quake" }, { "beving", "quake" }, { "overstroming", "flood" }, { "vloed", "flood" },
	{ "draak", "summon:dragon" }, { "monster", "summon:monster" }, { "robot", "summon:robot" },
	{ "geest", "summon:ghost" }, { "skelet", "summon:undead" }, { "beest", "summon" },
	{ "goud", "loot" }, { "schat", "loot" }, { "sleutel", "loot" }, { "munt", "loot" },
	{ "magie", "beam:magic" }, { "spreuk", "beam:magic" }, { "vloek", "plague" }, { "gif", "plague" },
	{ "onzichtbaar", "invisible" }, { "teleporteer", "blink" }, { "flits", "blink" },
	{ "snelheid", "buff:speed" }, { "kracht", "buff:damage" }, { "verdediging", "buff:defense" },
	{ "sprong", "buff:jump" }, { "huis", "build" }, { "kasteel", "build" }, { "toren", "build" },
	{ "muur", "build" }, { "brug", "build" }, { "deur", "build" },
	{ "muziek", "soundwave" }, { "geluid", "soundwave" }, { "disco", "lightshow" },
	{ "feest", "lightshow" }, { "vuurwerk", "lightshow" }, { "bal", "sport" },
	{ "voetbal", "sport" }, { "basketbal", "sport" }, { "tennis", "sport" }, { "hockey", "sport" },
	{ "soccer", "sport" }, { "basket", "sport" }, { "volley", "sport" }, { "baseball", "sport" },
	{ "handball", "sport" }, { "puck", "sport" }, { "racket", "sport" },
	{ "dragon", "summon:dragon" }, { "hydra", "summon:dragon" }, { "phoenix", "summon:fire" },
	{ "wolf", "summon:wolf" }, { "bear", "summon" }, { "lion", "summon" }, { "tiger", "summon" },
	{ "spider", "summon" }, { "snake", "summon" }, { "frog", "summon" }, { "shark", "summon" },
	{ "crab", "summon" }, { "bat", "summon" }, { "hawk", "summon" }, { "eagle", "summon" },
	{ "ghost", "summon:ghost" }, { "zombie", "summon:undead" }, { "skeleton", "summon:undead" },
	{ "undead", "summon:undead" }, { "golem", "summon:robot" }, { "titan", "mutate" },
	{ "giant", "mutate" }, { "beast", "summon" }, { "monster", "summon:monster" },
	{ "pet", "summon:pet" }, { "robot", "summon:robot" }, { "automaton", "summon:robot" },
	{ "alien", "summon:alien" }, { "demon", "summon" }, { "angel", "summon" },
	{ "slime", "summon" }, { "unicorn", "summon" }, { "cat", "summon:pet" }, { "dog", "summon:pet" },
	{ "hamster", "summon:pet" }, { "bunny", "summon:pet" }, { "monkey", "summon" },
	{ "mutate", "mutate" }, { "hulk", "mutate" }, { "size", "mutate" }, { "grow", "mutate" },
	{ "speed", "buff:speed" }, { "haste", "buff:speed" }, { "sprint", "buff:speed" },
	{ "nitro", "buff:speed" }, { "boost", "buff:speed" }, { "accel", "buff:speed" },
	{ "strength", "buff:damage" }, { "power", "buff:damage" }, { "rage", "buff:damage" },
	{ "berserk", "buff:damage" }, { "fury", "buff:damage" },
	{ "defense", "buff:defense" }, { "armor", "buff:defense" }, { "shield", "device:shield" },
	{ "barrier", "device:shield" }, { "dome", "device:shield" }, { "bubble", "device:shield" },
	{ "regen", "buff:heal" }, { "recovery", "buff:heal" },
	{ "jump", "buff:jump" }, { "leap", "buff:jump" }, { "spring", "buff:jump" },
	{ "bounce", "buff:jump" }, { "trampoline", "buff:jump" },
	{ "portal", "device:portal" }, { "gate", "device:portal" }, { "doorway", "device:portal" },
	{ "trap", "device:trap" }, { "spike", "device:trap" }, { "bear trap", "device:trap" },
	{ "snare", "device:trap" }, { "net", "device:trap" }, { "cage", "device:trap" },
	{ "house", "build" }, { "castle", "build" }, { "tower", "build" }, { "fort", "build" },
	{ "bunker", "build" }, { "bridge", "build" }, { "wall", "build" }, { "fence", "build" },
	{ "ramp", "build" }, { "platform", "build" }, { "stairs", "build" }, { "ladder", "build" },
	{ "base", "build" }, { "shop", "build" }, { "turret", "build" }, { "moat", "flood" },
	{ "car", "vehicle" }, { "truck", "vehicle" }, { "bus", "vehicle" }, { "van", "vehicle" },
	{ "boat", "vehicle" }, { "ship", "vehicle" }, { "train", "vehicle" }, { "tank", "vehicle" },
	{ "bike", "vehicle" }, { "motorbike", "vehicle" }, { "scooter", "vehicle" },
	{ "cart", "vehicle" }, { "sled", "vehicle" }, { "crane", "vehicle" }, { "tractor", "vehicle" },
	{ "plane", "aircraft" }, { "helicopter", "aircraft" }, { "ufo", "aircraft" }, { "saucer", "aircraft" },
	{ "jet", "aircraft" }, { "blimp", "aircraft" }, { "drone", "aircraft" }, { "mech", "aircraft" },
	{ "fire", "weather:fire" }, { "flame", "weather:fire" }, { "burn", "weather:fire" },
	{ "inferno", "weather:fire" }, { "ice", "freeze" }, { "frozen", "freeze" }, { "snow", "freeze" },
	{ "water", "flood" }, { "rain", "weather:rain" }, { "earth", "quake" }, { "rock", "slash" },
	{ "sand", "weather:sand" }, { "wind", "soundwave" }, { "air", "flight" },
	{ "sun", "weather:fire" }, { "moon", "gravity" }, { "star", "supernova" }, { "cosmic", "supernova" },
	{ "space", "gravity" }, { "dimension", "blink" }, { "chaos", "explode" }, { "magic", "beam:magic" },
	{ "mana", "beam:magic" }, { "arcane", "beam:magic" }, { "spell", "beam:magic" },
	{ "curse", "plague" }, { "bless", "heal" }, { "energy", "beam:energy" },
}

-- === 3. per soort (als er niets matcht) ====================================
local KIND_DEFAULT = {
	weapon = "shoot",
	vehicle = "vehicle",
	car = "vehicle",
	boat = "vehicle",
	train = "vehicle",
	tank = "vehicle",
	bike = "vehicle",
	rocket = "vehicle",
	construction = "vehicle",
	aircraft = "aircraft",
	drone = "aircraft",
	mech = "aircraft",
	structure = "build",
	disaster = "explode",
	buff = "buff:speed",
	element = "elementburst",
	power = "blink",
	summon = "summon",
	creature = "summon",
	item = "loot",
	event = "lightshow",
	mobility = "buff:speed",
	counter = "dispel",
	gadget = "shoot",
	trap = "device:trap",
	portal = "device:portal",
	shield = "device:shield",
	active = "prop",
	generic = "prop",
}

-- === 4. kleur per element ==================================================
local ELEMENT_WORDS = {
	fire = "oranje", flame = "oranje", lava = "oranje", burn = "oranje", inferno = "oranje",
	ice = "ijs", frost = "ijs", snow = "ijs", freeze = "ijs", cryo = "ijs", blizzard = "ijs",
	water = "blauw", flood = "blauw", wave = "blauw", tsunami = "blauw", rain = "blauw",
	lightning = "geel", thunder = "geel", storm = "geel", bolt = "geel",
	nature = "groen", plant = "groen", vine = "groen", heal = "groen", poison = "groen", acid = "groen",
	shadow = "paars", void = "paars", dark = "paars", gravity = "paars", cosmic = "paars",
	light = "wit", holy = "wit", angel = "wit", sun = "geel", star = "wit",
	tech = "staal", robot = "staal", mech = "staal", cyber = "staal", laser = "cyaan", energy = "cyaan",
	time = "geel", clock = "geel", hourglass = "geel",
	sound = "roze", sonic = "roze", music = "roze", disco = "roze",
	earth = "bruin", rock = "bruin", sand = "bruin",
}

local function normalise(text)
	text = (text or ""):lower()
	text = text:gsub("[%-_]+", " ")
	text = text:gsub("[^%w%s]", " ")
	text = text:gsub("%s+", " ")
	return text:gsub("^%s*(.-)%s*$", "%1")
end

--- Tokens zonder cijfers: "weapon-gun2-zoe" -> {"weapon","gun","zoe"}
local function tokens(slug)
	local out = {}
	for token in normalise(slug):gmatch("%S+") do
		local stripped = (token:gsub("%d+$", ""))
		if stripped ~= "" then
			out[#out + 1] = stripped
		end
	end
	return out
end

local function hash01(text, salt)
	local hash = 5381 + (salt or 0) * 131
	for i = 1, #text do
		hash = (hash * 33 + text:byte(i)) % 2147483647
	end
	return (hash % 1000) / 1000
end

--- Woord gevonden? Korte woorden (<= 4 letters) moeten een heel woord zijn,
--- langere mogen ook een begin zijn ("invisib" -> invisible, "vlieg" -> vliegtuig).
local function contains(haystack, word)
	if #word >= 5 then
		return haystack:find("%f[%a]" .. word) ~= nil
	end
	return haystack:find("%f[%a]" .. word .. "%f[%A]") ~= nil
end

local function splitVerb(spec)
	local verb, param = spec:match("^(.-):(.*)$")
	if not verb then
		return spec, nil
	end
	return verb, param
end

--- Duur per verb (seconden); de executor gebruikt dit voor opruimen.
local DURATION = {
	slash = 0.8, shoot = 3, explode = 2.5, beam = 1.2, strike = 6, weather = 12,
	quake = 5, flood = 14, summon = 45, clone = 20, freeze = 8, plague = 12,
	gravity = 7, pull = 8, time = 10, mind = 14, invisible = 12, buff = 22,
	blink = 1, flight = 25, heal = 5, loot = 60, soundwave = 2.5, lightshow = 12,
	sport = 60, mutate = 25, elementburst = 3.5, supernova = 6, dispel = 1,
	prop = 12, build = 120, vehicle = 90, aircraft = 90, device = 90, weapon_tool = 120,
}

-- === 5. de classifier ======================================================
--- Geeft (verb, spec). spec bevat power/radius/duration/count/element/color.
function VerbTable.classify(word)
	word = word or {}
	local slug = word.slug or ""
	local haystack = " " .. normalise(slug)
	if word.persona and word.persona ~= "" then
		haystack = haystack .. " " .. normalise(word.persona)
	end
	for _, alias in ipairs(word.aliases or {}) do
		haystack = haystack .. " " .. normalise(alias)
	end
	haystack = haystack .. " "

	-- meervoud erbij: "tanks" moet ook "tank" vinden
	local singular = {}
	for word2 in haystack:gmatch("%S+") do
		local stripped = word2:gsub("s$", "")
		if stripped ~= word2 and #stripped > 3 then
			singular[#singular + 1] = stripped
		end
	end
	if #singular > 0 then
		haystack = haystack .. table.concat(singular, " ") .. " "
	end

	local tokenList = tokens(slug)
	local source, spec
	if #tokenList >= 2 then
		spec = FAMILY[tokenList[1] .. " " .. tokenList[2]]
		if spec then
			source = "family"
		end
	end
	if not spec and tokenList[1] and FAMILY_ONE[tokenList[1]] then
		spec = FAMILY_ONE[tokenList[1]]
		source = "family"
	end
	if not spec then
		for _, rule in ipairs(KEYWORDS) do
			if contains(haystack, rule[1]) then
				spec = rule[2]
				source = "keyword"
				break
			end
		end
	end
	-- lange slugs: probeer ook de losse tokens ("mega-swordxtra")
	if not spec then
		for _, token in ipairs(tokenList) do
			for _, rule in ipairs(KEYWORDS) do
				if token == rule[1] then
					spec = rule[2]
					source = "keyword"
					break
				end
			end
			if spec then
				break
			end
		end
	end
	if not spec and word.kind and KIND_DEFAULT[word.kind] then
		spec = KIND_DEFAULT[word.kind]
		source = "kind"
	end
	if not spec then
		spec = "prop"
		source = "fallback"
	end

	local verb, param = splitVerb(spec)

	-- kleur: eerst uit de slug, dan per verb
	local color = nil
	for word2, colorName in pairs(ELEMENT_WORDS) do
		if contains(haystack, word2) then
			color = colorName
			break
		end
	end
	if not color and param and ELEMENT_WORDS[param] then
		color = ELEMENT_WORDS[param]
	end
	if not color then
		local meta = VerbTable.VERBS[verb]
		color = meta and meta.color or "wit"
	end

	local seed = hash01(slug, 3)
	local duration = (DURATION[verb] or 6) * (0.85 + 0.3 * hash01(slug, 7))
	if word.duration and word.duration > duration then
		duration = word.duration
	end

	return verb, {
		verb = verb,
		param = param,
		source = source,
		power = 0.75 + hash01(slug, 11) * 0.9,
		radius = 8 + hash01(slug, 13) * 10,
		duration = duration,
		count = 2 + math.floor(hash01(slug, 17) * 4),
		color = color,
		rgb = VerbTable.COLORS[color] or VerbTable.COLORS.wit,
		seed = seed,
	}
end

function VerbTable.label(verb)
	local meta = VerbTable.VERBS[verb]
	return meta and meta.label or tostring(verb)
end

return VerbTable
