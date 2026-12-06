--[[
	RealityBar.lua  —  De serverkant van de Reality Bar

	Flow:
	  client typt iets  ->  RealityBar/Cast (RemoteEvent)
	  server            ->  valideert (lengte, spam, charges)
	                    ->  WordResolver:resolve(tekst, { level = speler })
	                    ->  cast / suggest / locked / none
	                    ->  Effects.play(...) bij een cast
	                    ->  RealityBar/Result terug naar de client

	Waarom de server beslist: een exploit mag nooit een level-50-woord kunnen
	casten. De client krijgt alleen het resultaat en de suggesties.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.shared.Config)
local Remotes = require(ReplicatedStorage.shared.Remotes)
local WordResolver = require(ReplicatedStorage.shared.WordResolver)
local VerbTable = require(ReplicatedStorage.shared.VerbTable)

local Effects = require(script.Parent.Effects)
local PlayerState = require(script.Parent.PlayerState)

local RealityBar = {}

local resolver = nil
local lastCast = {} -- [Player] = tijdstip

local function resultEvent()
	return Remotes.serverEvent("RealityBar/Result")
end

local function sendResult(player, payload)
	local event = resultEvent()
	if event then
		event:FireClient(player, payload)
	end
end

local function publicWord(word)
	if not word then
		return nil
	end
	return {
		slug = word.slug,
		persona = word.persona,
		category = word.category,
		kind = word.kind,
		level = word.level,
		duration = word.duration,
		maxRange = word.maxRange,
	}
end

--- Suggesties voor de live autocomplete (kost geen charge).
local function buildSuggestions(result)
	local out = {}
	for i, match in ipairs(result.matches or {}) do
		out[i] = {
			slug = match.word.slug,
			persona = match.word.persona,
			category = match.word.category,
			level = match.word.level,
			locked = match.locked,
			score = match.score,
		}
	end
	return out
end

function RealityBar.init()
	resolver = WordResolver.new()
	print(string.format("[RealityBar] %d woorden geladen uit de database", resolver.count))

	local castEvent = Remotes.serverEvent("RealityBar/Cast")
	castEvent.OnServerEvent:Connect(function(player, raw)
		if type(raw) ~= "string" then
			return
		end
		if #raw > 64 then
			sendResult(player, { status = "none", message = "Te lang. Typ één woord." })
			return
		end

		local now = workspace:GetServerTimeNow()
		if lastCast[player] and now - lastCast[player] < Config.RealityBar.castLockout then
			return
		end
		lastCast[player] = now

		local state = PlayerState.get(player)
		if not state then
			return
		end

		local result = resolver:resolve(raw, { level = state.wordLevel })
		state.stats.wordsTyped = state.stats.wordsTyped + 1

		if result.status == "none" then
			sendResult(player, {
				status = "none",
				input = raw,
				message = "Geen woord gevonden. Probeer het opnieuw.",
			})
			return
		end

		if result.status == "locked" then
			state.stats.wordsLocked = state.stats.wordsLocked + 1
			sendResult(player, {
				status = "locked",
				input = raw,
				word = publicWord(result.word),
				message = result.message,
			})
			return
		end

		if result.status == "suggest" then
			sendResult(player, {
				status = "suggest",
				input = raw,
				message = "Bedoelde je een van deze?",
				matches = buildSuggestions(result),
			})
			return
		end

		-- cast!
		if not state:useCharge() then
			sendResult(player, {
				status = "nocharge",
				input = raw,
				message = "Geen charges. Wacht op je cooldown.",
				secondsToCharge = state:secondsToCharge(),
			})
			return
		end

		if result.score and result.score < 0.995 then
			state.stats.wordsFuzzy = state.stats.wordsFuzzy + 1
		end

		local ok, effect = Effects.play(player, result.word, { resolver = resolver })
		local verb, verbSpec = VerbTable.classify(result.word)
		local payload = {
			status = "cast",
			input = raw,
			word = publicWord(result.word),
			score = result.score,
			fuzzy = (result.score or 1) < 0.995,
			viaSynonym = result.viaSynonym,
			verb = verb,
			verbLabel = VerbTable.label(verb),
		}
		if ok then
			payload.message = string.format("«%s» → %s", result.word.slug, VerbTable.label(verb))
		end
		if not ok then
			payload.status = "error"
			payload.message = type(effect) == "string" and effect or "Effect mislukt."
			state.charges = state.charges + 1 -- charge teruggeven
		end
		sendResult(player, payload)
	end)

	local autocomplete = Remotes.serverFunction("RealityBar/Autocomplete")
	autocomplete.OnServerInvoke = function(player, raw)
		if type(raw) ~= "string" or #raw == 0 or #raw > 64 then
			return {}
		end
		local state = PlayerState.get(player)
		local result = resolver:resolve(raw, { level = state and state.wordLevel or 0 })
		return buildSuggestions(result)
	end

	return RealityBar
end

function RealityBar.getResolver()
	return resolver
end

return RealityBar
