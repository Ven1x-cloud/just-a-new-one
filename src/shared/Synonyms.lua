--[[
	Synonyms.lua  —  "ik bedoelde eigenlijk..." woordenboek

	Spelers typen niet altijd de slug. Ze typen wat ze in hun hoofd hebben:
	"auto", "vliegtuig", "hack", "vriend", "base". Deze module vertaalt dat naar
	de canonieke slug (of naar een zoekterm die de resolver wél kan vinden).

	Alles is plain Lua. Sortering is niet nodig: de resolver probeert eerst de
	ruwe invoer en pas daarna de synoniemen, zodat een echte slug altijd wint.
]]

local Synonyms = {}

-- synoniem -> canonieke slug (of meerdere slugs, gescheiden door "|")
Synonyms.MAP = {
	-- mobiliteit & vliegen
	["vlieg"] = "fly",
	["vliegen"] = "fly",
	["vleugels"] = "fly",
	["vleugel"] = "fly",
	["buggy"] = "bugy",
	["buggie"] = "bugy",
	["auto"] = "vehicle-car",
	["autos"] = "vehicle-car",
	["car"] = "vehicle-car",
	["voertuig"] = "vehicle-car",
	["vliegtuig"] = "plane",
	["vliegtuigen"] = "plane",
	["straaljager"] = "f-15",
	["jet"] = "f-15",
	["helikopter"] = "helicopter",
	["boot"] = "boat",
	["schip"] = "boat",
	["jetski"] = "jetski",
	["raket"] = "rocket",
	["trein"] = "train",
	["tank"] = "tank",
	["drone"] = "drone-mini",
	["mech"] = "mech-light",
	["robot"] = "creature-robot",
	["ufo"] = "saucer",
	["schotel"] = "saucer",
	["hover"] = "hovercraft",

	-- hacken / info
	["hack"] = "iq",
	["hacker"] = "iq",
	["hacking"] = "iq",
	["cheat"] = "iq",
	["cheats"] = "iq",
	["info"] = "iq",
	["xray"] = "iq",
	["rondkijken"] = "iq",

	-- base / bouwen
	["base"] = "base domain expansion",
	["basis"] = "base domain expansion",
	["domain"] = "base domain expansion",
	["domein"] = "base domain expansion",
	["bouw"] = "creative",
	["bouwen"] = "creative",
	["blokken"] = "creative",
	["minecraft"] = "minecraft",
	["creatief"] = "creative",
	["creative"] = "creative",

	-- natuur & rampen
	["tornado"] = "tornado",
	["wervelwind"] = "tornado",
	["aardbeving"] = "earthquake",
	["vulkaan"] = "volcano",
	["overstroming"] = "flood",
	["vuur"] = "fire",
	["ijs"] = "ice",
	["bliksem"] = "lightning",
	["storm"] = "storm",
	["zwartgat"] = "blackhole",
	["blackhole"] = "blackhole",
	["meteoor"] = "meteor",
	["tsunami"] = "tsunami",
	["nuke"] = "nuke",
	["atoombom"] = "nuke",

	-- vechten
	["zwaard"] = "weapon-blade",
	["gun"] = "weapon-gun",
	["pistool"] = "weapon-gun",
	["geweer"] = "weapon-gun",
	["bazooka"] = "weapon-explosive",
	["raketwerper"] = "weapon-explosive",
	["bom"] = "weapon-explosive",
	["schild"] = "shield-barrier",
	["barrier"] = "shield-barrier",
	["teleport"] = "power-teleport",
	["portaal"] = "portal-warp",
	["portal"] = "portal-warp",

	-- buffs
	["buff"] = "buff-god",
	["snelheid"] = "buff-speed",
	["speed"] = "buff-speed",
	["kracht"] = "buff-strength",
	["sterk"] = "buff-strength",
	["verdediging"] = "buff-defense",
	["defense"] = "buff-defense",
	["healing"] = "buff-healing",
	["genezing"] = "buff-healing",
	["springen"] = "buff-jump",
	["jump"] = "buff-jump",
	["onsterfelijk"] = "buff-god",
	["god"] = "buff-god",

	-- wezens
	["hond"] = "creature-pet",
	["kat"] = "creature-pet",
	["huisdier"] = "creature-pet",
	["pet"] = "creature-pet",
	["draak"] = "creature-dragon",
	["dragon"] = "creature-dragon",
	["monster"] = "creature-monster",
	["zombie"] = "apoc-undead",

	-- apocalypsen
	["apocalypse"] = "apoc-ultimate",
	["apocalyps"] = "apoc-ultimate",
	["ramp"] = "apoc-ultimate",
	["einde"] = "apoc-ultimate",
	["doomsday"] = "apoc-ultimate",
	["clone"] = "apoc-clone",
	["kloon"] = "apoc-clone",
	["verspreiden"] = "apoc-clone",
	["spread"] = "apoc-clone",

	-- bewegen / parkour
	["slide"] = "slide",
	["roll"] = "roll",
	["wallrun"] = "wallrun",
	["klimmen"] = "climb",
	["prone"] = "prone",
	["liggen"] = "prone",
	["superstrengt"] = "superstrengt",
	["superkracht"] = "superstrengt",
	["grip"] = "grip",
	["robotarms"] = "robotarms",
}

-- Meerdere schrijfwijzen die allemaal hetzelfde betekenen
Synonyms.EXTRA = {
	["buggy"] = "bugy",
	["bugi"] = "bugy",
	["bugey"] = "bugy",
	["buggie"] = "bugy",
	["flyy"] = "fly",
	["fliegen"] = "fly",
	["bleckhol"] = "blackhole",
	["blakhole"] = "blackhole",
	["superstrong"] = "superstrengt",
	["superstrength"] = "superstrengt",
	["base domain expansion"] = "base domain expansion",
	["base domain expantion"] = "base domain expansion",
	["base domain expention"] = "base domain expansion",
	["base domain expenshun"] = "base domain expansion",
	["mincraft"] = "minecraft",
	["minecraf"] = "minecraft",
	["creativ"] = "creative",
	["creatieve"] = "creative",
	["iq hack"] = "iq",
	["hacken"] = "iq",
}

--- Geeft de canonieke slug(s) voor een synoniem, of nil.
function Synonyms.lookup(text)
	local key = string.lower(text or "")
	key = key:gsub("^%s+", ""):gsub("%s+$", "")
	return Synonyms.MAP[key] or Synonyms.EXTRA[key]
end

--- Alle synoniemen voor een slug (voor autocomplete in de UI).
function Synonyms.forSlug(slug)
	local out = {}
	for word, target in pairs(Synonyms.MAP) do
		if target == slug then
			out[#out + 1] = word
		end
	end
	table.sort(out)
	return out
end

return Synonyms
