--[[
	WordResolver.lua  —  "wat bedoelde de speler?"

	Dit is de motor achter de Reality Bar. Input: wat de speler typte.
	Output: het juiste woord uit de 10.001-woorden database, of een top-6
	keuzemenu als het echt dubbelzinnig is.

	Volgorde van proberen (belangrijk! de eerste die slaagt wint):
	  1. exacte slug                        "bugy"
	  2. exacte alias                       "buggy"
	  3. zonder spaties/streepjes           "buff speed jesse"
	  4. tokens in andere volgorde          "jesse speed buff"
	  5. fonetisch gelijk                   "bugi" -> bugy
	  6. synoniem                           "vliegtuig" -> plane
	  7. fuzzy score >= autoAccept          "apock fire tim" -> apoc-fire-tim
	  8. fuzzy score >= minScore            -> keuzemenu
	  9. niets                              -> "geen idee, probeer opnieuw"

	Level-gating: woorden met een hoger Word Level geven status "locked"
	met een duidelijke melding ("nog 3 Word Levels").
]]

-- Laadt een buurmodule zowel in Roblox (Instance) als in de testharness (Lua).
local function import(name)
	if script ~= nil and script.Parent ~= nil then
		return require(script.Parent:FindFirstChild(name))
	end
	return require(name)
end

local WordDatabase = import("WordDatabase")
local Fuzzy = import("Fuzzy")
local Synonyms = import("Synonyms")

-- Optioneel: Config bepaalt of level-gating tijdelijk uit staat (test-modus).
local Config
pcall(function()
	Config = import("Config")
end)

local WordResolver = {}
WordResolver.__index = WordResolver

-- Compatibel met zowel Roblox (script.Parent) als de testharness in Python.
local function makeEntry(id)
	local row = WordDatabase.ROWS[id]
	if not row then
		return nil
	end
	local slug = row[1]
	local catId = row[2] or 0
	local cat = WordDatabase.CATEGORIES[catId] or { title = "Onbekend", kind = "active" }
	local aliases = {}
	if row[6] and row[6] ~= "" then
		for alias in string.gmatch(row[6], "([^|]+)") do
			aliases[#aliases + 1] = alias
		end
	end
	return {
		id = id,
		slug = slug,
		categoryId = catId,
		category = cat.title,
		kind = cat.kind,
		level = row[3] or 0,
		duration = row[4], -- seconden of nil (permanent)
		maxRange = row[5], -- chunks of nil
		aliases = aliases,
		persona = row[7] or "",
	}
end

function WordResolver.new()
	local self = setmetatable({}, WordResolver)
	self._items = {}
	self._entries = {}

	for id, row in ipairs(WordDatabase.ROWS) do
		local entry = makeEntry(id)
		self._entries[id] = entry
		self._items[id] = {
			key = entry.slug,
			aliases = entry.aliases,
			id = id,
		}
	end

	self._index = Fuzzy.buildIndex(self._items)
	self.count = #self._items
	return self
end

function WordResolver:get(id)
	return self._entries[id]
end

function WordResolver:all()
	return self._entries
end

--- Hoeveel woorden zijn er per soort? (voor de UI / balans)
function WordResolver:stats()
	local perKind = {}
	for _, entry in ipairs(self._entries) do
		perKind[entry.kind] = (perKind[entry.kind] or 0) + 1
	end
	return perKind
end

--- Hoofdfunctie. `ctx` = { level = 0, allowLocked = false }
function WordResolver:resolve(input, ctx)
	ctx = ctx or {}
	local level = ctx.level or 0
	local raw = tostring(input or "")

	if Fuzzy.normalize(raw) == "" then
		return { status = "none", input = raw, message = "Type een woord." }
	end

	local results = Fuzzy.search(self._index, raw, { maxResults = 6 })
	local best = results[1]

	-- Een echt synoniem ("auto", "hack", "basis") wint van een toevallige
	-- fuzzy match ("autogyro", "hackdrain", "oasis"). Alleen een bijna-exacte
	-- match (>= 0.97) houdt voorrang, anders zou "auto" nooit een auto worden.
	local viaSynonym = nil
	local canonical = Synonyms.lookup(raw)
	if canonical and (best == nil or best.score < 0.97) then
		local synResults = Fuzzy.search(self._index, canonical, { maxResults = 6 })
		if synResults[1] ~= nil and synResults[1].score >= 0.55 then
			viaSynonym = raw
			results = synResults
			best = synResults[1]
		end
	end

	-- Niets gevonden in de trigram-index? Dan een volledige scan (zeldzaam).
	if best == nil or best.score < 0.55 then
		local deep = Fuzzy.searchDeep(self._index, raw, { maxResults = 6 })
		if deep[1] ~= nil then
			results = deep
			best = deep[1]
		end
	end

	if best == nil or best.score < 0.55 then
		return {
			status = "none",
			input = raw,
			message = "Geen woord gevonden dat daarop lijkt.",
			matches = {},
		}
	end

	-- Bouw nette resultaten met entry-info
	local matches = {}
	for _, hit in ipairs(results) do
		local entry = self:get(hit.id)
		if entry then
			local locked = entry.level > level
			-- Tijdens het testen (Config.Testing.unlockAllWords) is alles vrij.
			if Config and Config.Testing and Config.Testing.unlockAllWords then
				locked = false
			end
			matches[#matches + 1] = {
				word = entry,
				score = hit.score,
				locked = locked,
			}
		end
	end

	local top = matches[1]
	local autoAccept = (top.score >= Fuzzy.DEFAULTS.autoAccept) or (#matches == 1)

	local testingUnlocked = Config and Config.Testing and Config.Testing.unlockAllWords

	if autoAccept then
		if top.word.level > level and not testingUnlocked then
			return {
				status = "locked",
				input = raw,
				word = top.word,
				level = top.word.level,
				message = string.format(
					"«%s» is nog op slot. Nodig: Word Level %d (jij hebt %d).",
					top.word.slug,
					top.word.level,
					level
				),
				matches = matches,
				viaSynonym = viaSynonym,
			}
		end
		return {
			status = "cast",
			input = raw,
			word = top.word,
			score = top.score,
			message = string.format("«%s» — %s", top.word.slug, top.word.persona),
			matches = matches,
			viaSynonym = viaSynonym,
		}
	end

	-- Dubbelzinnig: spelers kiezen uit een korte lijst
	return {
		status = "suggest",
		input = raw,
		word = top.word,
		score = top.score,
		message = "Bedoelde je een van deze?",
		matches = matches,
		viaSynonym = viaSynonym,
	}
end

return WordResolver
