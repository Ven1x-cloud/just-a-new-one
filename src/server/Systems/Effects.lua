--[[
	Effects.lua  —  De brug tussen "speler typte iets" en "de wereld verandert"

	Elke soort woord (kind) heeft een handler:
	  vehicle   -> VehicleVehicle  (auto, boot, trein, tank, raket, bike)
	  aircraft  -> AircraftHandler (vliegtuig, drone, mech, UFO, hovercraft)
	  disaster  -> DisasterHandler (apocalypsen, tornado, blackhole, meteoor)
	  buff      -> BuffHandler     (1.000 buffs met zieke animaties)
	  structure -> StructureHandler(huizen, kastelen, domeinen, shops)
	  weapon    -> WeaponHandler   (zwaarden, guns, explosieven, energie)
	  trap      -> DeviceHandler   (valstrikken, portals, shields, gadgets)
	  power     -> PowerHandler    (teleport, iq, time, invisibility...)
	  summon    -> SummonHandler   (pets, monsters, draken, robots)
	  counter   -> CounterHandler  (anti-vlucht, verzwakken, undo)
	  generic   -> GenericHandler  (alles wat geen eigen soort heeft)

	Speciale slugs (bugy, fly, iq, base domain expention, minecraft, creative,
	physics, superstrengt, ...) gaan altijd naar CoreHandler, zodat het design
	uit GAME_DESIGN.md exact werkt zoals beschreven.

	Alle handlers zijn "fire and forget": ze zetten Attributes op hun model
	(EndsAt, WordSlug, Owner) zodat Total Freeze de voortgang kan bewaren.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local VerbTable = require(ReplicatedStorage.shared.VerbTable)

local Effects = {}

local folder = Workspace:FindFirstChild("Effects")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = Workspace
end
Effects.folder = folder

local active = {} -- [model] = { owner = Player, endsAt = number, slug = string }
local perPlayer = {} -- [Player] = aantal actieve effecten

local handlers = {}
Effects.handlers = handlers

function Effects.register(kind, handler)
	handlers[kind] = handler
end

--- Laadt alle handlers één keer (require doet de registratie).
function Effects.init()
	require(script.Parent.effects.core)
	require(script.Parent.effects.vehicle)
	require(script.Parent.effects.aircraft)
	require(script.Parent.effects.disaster)
	require(script.Parent.effects.buff)
	require(script.Parent.effects.structure)
	require(script.Parent.effects.weapon)
	require(script.Parent.effects.device)
	require(script.Parent.effects.generic)
	-- De verb-engine is het standaardpad: ieder woord krijgt een echte actie.
	require(script.Parent.effects.verb)
end

local function announce(word, player, extra)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local event = remotes and remotes:FindFirstChild("Effects")
	event = event and event:FindFirstChild("Announce")
	if not event then
		return
	end
	event:FireAllClients({
		slug = word.slug,
		persona = word.persona,
		category = word.category,
		playerName = player.Name,
		extra = extra,
	})
end

Effects.announce = announce

local function countActive(player)
	return perPlayer[player] or 0
end

--- Spawnt het effect van een woord. Retourneert ok, message.
function Effects.play(player, word, ctx)
	ctx = ctx or {}
	ctx.player = player
	ctx.word = word
	ctx.effects = Effects
	ctx.folder = folder

	-- Wat moet dit woord doen? (VerbTable is puur data, dus testbaar)
	local verb, verbSpec = VerbTable.classify(word)
	ctx.verb = verb
	ctx.verbSpec = verbSpec

	local kind = word.kind or "generic"
	local handler = handlers[kind] or handlers.generic

	-- Speciale slugs (fly, iq, bugy, ...) hebben voorrang;
	-- daarna gaat ALLES door de verb-engine zodat elk woord echt iets doet.
	local core = handlers.core
	if core and core.handles and core.handles[word.slug] then
		handler = core
	elseif handlers.verb then
		handler = handlers.verb
	end

	if not handler then
		return false, "Geen handler voor dit woord."
	end

	if countActive(player) >= Config.Effects.hardCapPerPlayer then
		return false, "Te veel actieve effecten. Wacht tot er een afloopt."
	end

	local ok, result = pcall(handler.spawn, ctx)
	if not ok then
		warn("[Effects] fout bij " .. word.slug .. ": " .. tostring(result))
		return false, "Er ging iets mis bij het uitvoeren."
	end
	if result == false then
		return false, "Dit woord kan hier niet."
	end

	perPlayer[player] = countActive(player) + 1
	announce(word, player, { verb = verb, label = VerbTable.label(verb) })

	-- Woorden zonder eigen duration leven anders maar 1 seconde (dat was de
	-- reden dat veel effecten "niets leken te doen"). Gebruik de verb-duur.
	local duration = word.duration
	if not duration or duration < 1 then
		duration = verbSpec and verbSpec.duration or 20
	end
	local model = typeof(result) == "Instance" and result or nil
	-- Een handler mag zelf een langere levensduur opgeven (bv. de buggy).
	if model then
		local custom = model:GetAttribute("DespawnAfter")
		if custom and custom > duration then
			duration = custom
		end
	end

	if model then
		model:SetAttribute("EndsAt", workspace:GetServerTimeNow() + duration)
		model:SetAttribute("WordSlug", word.slug)
		model:SetAttribute("Owner", player.Name)
		active[model] = {
			owner = player,
			endsAt = workspace:GetServerTimeNow() + duration,
			slug = word.slug,
		}
	end

	-- Altijd de teller verlagen, ook als het effect geen model is (bv. "fly").
	task.delay(math.max(duration, 1), function()
		perPlayer[player] = math.max(0, countActive(player) - 1)
		if model and model.Parent then
			model:Destroy()
		end
		if model then
			active[model] = nil
		end
	end)

	return true, result
end

--- Ruimt effecten op die over tijd heen zijn (bv. na Total Freeze).
function Effects.sweep()
	local now = workspace:GetServerTimeNow()
	for model, info in pairs(active) do
		if not model.Parent or now >= info.endsAt then
			if model.Parent then
				model:Destroy()
			end
			active[model] = nil
			perPlayer[info.owner] = math.max(0, countActive(info.owner) - 1)
		end
	end
end

function Effects.stats()
	return {
		active = #folder:GetChildren(),
		handlers = (function()
			local names = {}
			for kind in pairs(handlers) do
				names[#names + 1] = kind
			end
			table.sort(names)
			return names
		end)(),
	}
end

return Effects
