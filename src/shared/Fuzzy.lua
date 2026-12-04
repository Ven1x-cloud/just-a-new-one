--[[
	Fuzzy.lua  —  Typo-tolerante matching (gedeeld door server en client)

	Waarom dit bestaat:
	  Spelers typen in een gevecht. Ze typen "buggy", "bugi", "bugg", "bugyy",
	  "buffy" of "bugy". De Reality Bar moet ALTIJD begrijpen wat ze bedoelen.

	Wat het doet:
	  1. normaliseert tekst (hoofdletters, accenten, streepjes, dubbele spaties)
	  2. kent QWERTY-buurtoetsen (een typefout op de toets naast telt half)
	  3. Damerau-Levenshtein afstand (insert/delete/substitute/transpose)
	  4. fonetische sleutel voor Nederlandse spellingverwarring (ij/y, c/k, z/s, v/f)
	  5. trigram-index + voorbereide (gecachete) woorden => ~0,1 ms per zoekopdracht

	Conventie: plain Lua (geen Luau-types) zodat tools/test_fuzzy.py hetzelfde
	bestand kan draaien dat in Roblox draait.
]]

local Fuzzy = {}

Fuzzy.DEFAULTS = {
	autoAccept = 0.90,
	minScore = 0.55,
	maxSuggestions = 6,
	keyboardPenalty = 0.55,
	transposeCost = 0.85,
	prefilter = 40,
}

local DIACRITICS = {
	["á"] = "a", ["à"] = "a", ["ä"] = "a", ["â"] = "a", ["ã"] = "a", ["å"] = "a",
	["é"] = "e", ["è"] = "e", ["ë"] = "e", ["ê"] = "e",
	["í"] = "i", ["ì"] = "i", ["ï"] = "i", ["î"] = "i",
	["ó"] = "o", ["ò"] = "o", ["ö"] = "o", ["ô"] = "o", ["õ"] = "o",
	["ú"] = "u", ["ù"] = "u", ["ü"] = "u", ["û"] = "u",
	["ç"] = "c", ["ñ"] = "n", ["ß"] = "ss",
}

-- QWERTY-buren: een typefout op de toets ernaast is een échte typefout
local KEYBOARD = {
	q = "wa", w = "qeas", e = "wrd", r = "etf", t = "ryg", y = "tuh", u = "yij",
	i = "uok", o = "ipl", p = "ol", a = "qsz", s = "awdx", d = "sefc", f = "drgv",
	g = "fthb", h = "gyjn", j = "hukm", k = "jil", l = "kop", z = "asx",
	x = "zsdc", c = "xdfv", v = "cfgb", b = "vghn", n = "bhjm", m = "njk",
	["1"] = "2q", ["2"] = "13qw", ["3"] = "24we", ["4"] = "35er", ["5"] = "46rt",
}

local function lower(s)
	return string.lower(s)
end

--- Normaliseert vrije tekst: "  Buggy!! " -> "buggy"
function Fuzzy.normalize(text)
	if type(text) ~= "string" then
		return ""
	end
	local s = lower(text)
	s = s:gsub("[%z\1-\127\194-\244][\128-\191]*", function(ch)
		return DIACRITICS[ch] or ch
	end)
	s = s:gsub("[^%w]+", " ")
	s = s:gsub("%s+", " ")
	s = s:gsub("^%s*(.-)%s*$", "%1")
	return s
end

--- Zonder spaties/streepjes: "buff speed jesse" -> "buffspeedjesse"
function Fuzzy.squash(text)
	return (Fuzzy.normalize(text):gsub(" ", ""))
end

--- Splitst in tokens.
function Fuzzy.tokens(text)
	local out = {}
	for token in string.gmatch(Fuzzy.normalize(text), "%S+") do
		out[#out + 1] = token
	end
	return out
end

local function tokenKeyFromTokens(tokens)
	local copy = {}
	for i = 1, #tokens do
		copy[i] = tokens[i]
	end
	table.sort(copy)
	return table.concat(copy, " ")
end

--- Sorteert tokens zodat "speed buff jesse" == "buff jesse speed".
function Fuzzy.tokenKey(text)
	return tokenKeyFromTokens(Fuzzy.tokens(text))
end

local function isNeighbour(a, b)
	local neighbours = KEYBOARD[a]
	return neighbours ~= nil and string.find(neighbours, b, 1, true) ~= nil
end

--- Fonetische sleutel op een al gesquashte string.
local function soundFromSquash(s)
	if s == "" then
		return ""
	end
	s = s:gsub("ij", "i")
	s = s:gsub("y", "i")
	s = s:gsub("ph", "f")
	s = s:gsub("ck", "k")
	s = s:gsub("sch", "s")
	s = s:gsub("c", "k")
	s = s:gsub("z", "s")
	s = s:gsub("v", "f")
	s = s:gsub("x", "ks")
	s = s:gsub("qu", "k")
	s = s:gsub("(.)%1+", "%1")
	s = s:gsub("[^%w]", "")
	return s
end

--- Fonetische sleutel: vangt Nederlandse spellingverwarring.
function Fuzzy.soundKey(word)
	return soundFromSquash(Fuzzy.squash(word))
end

--- Voorbereid (gecachet) woord; dit is wat de index per woord opslaat.
function Fuzzy.prepare(text)
	local norm = Fuzzy.normalize(text)
	local sq = norm:gsub(" ", "")
	local tokens = {}
	for token in string.gmatch(norm, "%S+") do
		tokens[#tokens + 1] = token
	end
	return {
		raw = text,
		norm = norm,
		squash = sq,
		tokens = tokens,
		tokenKey = tokenKeyFromTokens(tokens),
		sound = soundFromSquash(sq),
		first = sq:sub(1, 1),
		len = #sq,
	}
end

--- Damerau-Levenshtein met gewichten (buurtoets-fout kost minder).
function Fuzzy.distance(a, b, weights)
	weights = weights or Fuzzy.DEFAULTS
	if a == b then
		return 0
	end
	local la, lb = #a, #b
	if la == 0 then
		return lb
	end
	if lb == 0 then
		return la
	end
	local prev2, prev = {}, {}
	for j = 0, lb do
		prev[j] = j
	end
	local cur = {}
	for i = 1, la do
		cur = { [0] = i }
		local ca = a:sub(i, i)
		for j = 1, lb do
			local cb = b:sub(j, j)
			local cost
			if ca == cb then
				cost = 0
			elseif isNeighbour(ca, cb) then
				cost = weights.keyboardPenalty
			else
				cost = 1
			end
			local del = prev[j] + 1
			local ins = cur[j - 1] + 1
			local sub = prev[j - 1] + cost
			local best = del
			if ins < best then
				best = ins
			end
			if sub < best then
				best = sub
			end
			cur[j] = best
		end
		if i > 1 then
			for j = 2, lb do
				if a:sub(i, i) == b:sub(j - 1, j - 1) and a:sub(i - 1, i - 1) == b:sub(j, j) then
					local t = prev2[j - 2] + weights.transposeCost
					if t < cur[j] then
						cur[j] = t
					end
				end
			end
		end
		prev2 = prev
		prev = cur
	end
	return prev[lb]
end

--- Score 0..1 met voorbereide query en kandidaat (snelste pad).
function Fuzzy.scorePrepared(q, c, weights)
	weights = weights or Fuzzy.DEFAULTS
	if q.squash == "" or c.squash == "" then
		return 0
	end
	if q.squash == c.squash then
		return 1
	end
	if q.norm == c.norm then
		return 0.995
	end
	if q.tokenKey == c.tokenKey then
		return 0.98
	end

	local score = 0

	-- afstand (gesquasht)
	local dist = Fuzzy.distance(q.squash, c.squash, weights)
	local ratio = 1 - (dist / math.max(q.len, c.len, 1))
	if ratio > score then
		score = ratio
	end

	-- deelfrase: "speedboat" in "speedboat-jesse"
	if string.find(c.norm, q.norm, 1, true) then
		local bonus = 0.66 + 0.30 * (q.len / math.max(c.len, 1))
		if bonus > score then
			score = bonus
		end
	end

	-- alle query-tokens komen voor in de kandidaat
	local tokenHits = 0
	for i = 1, #q.tokens do
		if string.find(c.norm, q.tokens[i], 1, true) then
			tokenHits = tokenHits + 1
		end
	end
	if tokenHits > 0 and tokenHits == #q.tokens then
		local bonus = 0.72 + 0.20 * (tokenHits / math.max(#q.tokens, 1))
		if bonus > score then
			score = bonus
		end
	end

	-- fonetisch gelijk
	if q.sound == c.sound then
		local bonus = 0.93
		if bonus > score then
			score = bonus
		end
	end

	if q.first == c.first then
		score = math.min(1, score + 0.02)
	end

	return score
end

--- Score 0..1 voor losse strings (handig voor client-side previews).
function Fuzzy.score(query, candidate, weights)
	return Fuzzy.scorePrepared(Fuzzy.prepare(query), Fuzzy.prepare(candidate), weights)
end

-- === Trigram-index ==========================================================

local function trigrams(s)
	local set = {}
	local padded = "_" .. s .. "_"
	for i = 1, #padded - 2 do
		set[padded:sub(i, i + 2)] = true
	end
	return set
end

--- Bouwt een zoekindex. `items` = lijst met { key = "typ-woord", aliases = {...} }.
function Fuzzy.buildIndex(items)
	local index = {
		items = items,
		exact = {},
		squash = {},
		token = {},
		sound = {},
		trigram = {},
	}
	for i, item in ipairs(items) do
		local prep = Fuzzy.prepare(item.key)
		item.prep = prep
		index.exact[prep.norm] = i
		index.squash[prep.squash] = i
		if index.token[prep.tokenKey] == nil then
			index.token[prep.tokenKey] = i
		end
		if index.sound[prep.sound] == nil then
			index.sound[prep.sound] = i
		end
		for gram in pairs(trigrams(item.key)) do
			local bucket = index.trigram[gram]
			if bucket == nil then
				bucket = {}
				index.trigram[gram] = bucket
			end
			bucket[#bucket + 1] = i
		end
	end
	return index
end

--- Kandidaat-id's op basis van trigram-overlap.
function Fuzzy.candidates(index, query, limit)
	limit = limit or 60
	local q = Fuzzy.squash(query)
	if q == "" then
		return {}
	end
	local counts = {}
	for gram in pairs(trigrams(q)) do
		local bucket = index.trigram[gram]
		if bucket then
			for k = 1, #bucket do
				local id = bucket[k]
				counts[id] = (counts[id] or 0) + 1
			end
		end
	end
	local ranked = {}
	for id, count in pairs(counts) do
		ranked[#ranked + 1] = { id = id, count = count }
	end
	table.sort(ranked, function(a, b)
		if a.count == b.count then
			return a.id < b.id
		end
		return a.count > b.count
	end)
	local out = {}
	for i = 1, math.min(limit, #ranked) do
		out[i] = ranked[i].id
	end
	return out
end

local function aliasScore(q, item, weights)
	local best = 0
	if not item.aliasPrep then
		item.aliasPrep = {}
		for i, alias in ipairs(item.aliases or {}) do
			item.aliasPrep[i] = Fuzzy.prepare(alias)
		end
	end
	for i = 1, #item.aliasPrep do
		local s = Fuzzy.scorePrepared(q, item.aliasPrep[i], weights)
		if s > best then
			best = s
		end
	end
	return best - 0.01
end

local function sortHits(a, b)
	if math.abs(a.score - b.score) < 0.0001 then
		return a.id < b.id
	end
	return a.score > b.score
end

--- Zoekt de beste matches voor `query`.
function Fuzzy.search(index, query, opts)
	opts = opts or {}
	local weights = opts.weights or Fuzzy.DEFAULTS
	local maxResults = opts.maxResults or weights.maxSuggestions
	local minScore = opts.minScore or weights.minScore
	local q = Fuzzy.prepare(query)

	local found = {}
	local seen = {}

	local function add(id, score)
		if id == nil or seen[id] then
			return
		end
		seen[id] = true
		found[#found + 1] = { item = index.items[id], score = score, id = id }
	end

	-- Snelste pad: exacte match, meteen klaar (geen 40 kandidaten scoren)
	if index.exact[q.norm] then
		return { { item = index.items[index.exact[q.norm]], score = 1, id = index.exact[q.norm] } }
	end
	if index.squash[q.squash] then
		add(index.squash[q.squash], 0.995)
	end
	if index.token[q.tokenKey] then
		add(index.token[q.tokenKey], 0.98)
	end
	if index.sound[q.sound] then
		add(index.sound[q.sound], 0.94)
	end

	local ids = Fuzzy.candidates(index, query, opts.prefilter or weights.prefilter)
	for k = 1, #ids do
		local id = ids[k]
		if not seen[id] then
			local item = index.items[id]
			local s = Fuzzy.scorePrepared(q, item.prep, weights)
			if item.aliases and #item.aliases > 0 then
				local sa = aliasScore(q, item, weights)
				if sa > s then
					s = sa
				end
			end
			if s >= minScore then
				add(id, s)
			end
		end
	end

	table.sort(found, sortHits)

	local out = {}
	for i = 1, math.min(maxResults, #found) do
		out[i] = found[i]
	end
	return out
end

--- Volledige scan (fallback). Twee passes: eerst woorden met dezelfde
--- beginletter (meestal raak), daarna pas alles.
function Fuzzy.searchDeep(index, query, opts)
	opts = opts or {}
	local weights = opts.weights or Fuzzy.DEFAULTS
	local maxResults = opts.maxResults or weights.maxSuggestions
	local minScore = opts.minScore or weights.minScore
	local q = Fuzzy.prepare(query)
	local found = {}
	local seen = {}

	local function scan(onlySameFirstChar)
		for id, item in ipairs(index.items) do
			if not seen[id] then
				local prep = item.prep
				if math.abs(prep.len - q.len) <= 3 then
					if (not onlySameFirstChar) or prep.first == q.first then
						local s = Fuzzy.scorePrepared(q, prep, weights)
						if item.aliases and #item.aliases > 0 then
							local sa = aliasScore(q, item, weights)
							if sa > s then
								s = sa
							end
						end
						if s >= minScore then
							seen[id] = true
							found[#found + 1] = { item = item, score = s, id = id }
						end
					end
				end
			end
		end
	end

	scan(true)
	local strong = false
	for i = 1, #found do
		if found[i].score >= weights.minScore + 0.2 then
			strong = true
			break
		end
	end
	if not strong then
		scan(false)
	end

	table.sort(found, sortHits)

	local out = {}
	for i = 1, math.min(maxResults, #found) do
		out[i] = found[i]
	end
	return out
end

return Fuzzy
