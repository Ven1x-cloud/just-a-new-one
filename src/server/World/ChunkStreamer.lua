--[[
	ChunkStreamer.lua  —  Laden, ontladen en "Total Freeze"

	Werkwijze per Heartbeat (met tijdsbudget, nooit een hapering):
	  1. bepaal in welke chunk elke speler zit
	  2. sorteer ontbrekende chunks op afstand
	  3. bouw chunks tot het budget (Config.World.chunkBuildBudgetMs) op is
	  4. chunks buiten viewDistance gaan "in de vriezer":

	Total Freeze (belangrijk detail):
	  Een chunk die ontladen wordt is niet "weg". We bewaren:
	    - de exacte CFrame van elk niet-verankerd deel
	    - AssemblyLinearVelocity / AssemblyAngularVelocity
	    - alle Attributes (daar zit de voortgang van scripts in, bv. "Phase" en
	      "ElapsedSeconds")
	  Bij herladen zetten we die staat terug en gaat de fase verder waar hij was.
	  Daarom gebruiken effecten GEEN task.wait()-coroutines maar een klok in
	  Attributes: tijd = echt verstreken tijd, ook als de chunk 10 minuten
	  bevroren was.
]]

local Config = require(game:GetService("ReplicatedStorage").shared.Config)
local Seed = require(script.Parent.Seed)
local TerrainGenerator = require(script.Parent.TerrainGenerator)

local ChunkStreamer = {}
ChunkStreamer.__index = ChunkStreamer

function ChunkStreamer.new(parent)
	local self = setmetatable({}, ChunkStreamer)
	self.parent = parent
	self.generator = TerrainGenerator.new(Seed.get())
	self.chunks = {} -- key -> chunk record
	self.frozen = {} -- key -> snapshot
	self.queue = {}
	self.loadedCount = 0
	return self
end

--- Record voor één chunk (ook als hij nog niet gebouwd is).
function ChunkStreamer:record(cx, cz)
	local key = Seed.chunkKey(cx, cz)
	local rec = self.chunks[key]
	if not rec then
		rec = {
			key = key,
			cx = cx,
			cz = cz,
			model = nil,
			state = "unloaded", -- unloaded | building | loaded | frozen
			terrainRegion = nil, -- smooth-modus: welke Terrain-regio bij deze chunk hoort
			playersInside = 0,
			lastFreeze = nil,
		}
		self.chunks[key] = rec
	end
	return rec
end

function ChunkStreamer:chunkAt(worldX, worldZ)
	local cx, cz = Seed.chunkOf(worldX, worldZ)
	return self:record(cx, cz)
end

--- Snapshot van alle dynamiek in een chunk (voor Total Freeze).
function ChunkStreamer:snapshot(model)
	local snap = { parts = {}, attributes = {} }
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local entry = {
				path = part:GetFullName(),
				name = part.Name,
				cframe = part.CFrame,
				velocity = part.AssemblyLinearVelocity,
				angular = part.AssemblyAngularVelocity,
				anchored = part.Anchored,
				attributes = {},
			}
			for attrName, value in pairs(part:GetAttributes()) do
				entry.attributes[attrName] = value
			end
			snap.parts[#snap.parts + 1] = entry
		end
	end
	snap.clock = os.clock()
	return snap
end

--- Herstelt een snapshot na het opnieuw laden van de chunk.
function ChunkStreamer:restore(model, snap)
	if not snap then
		return
	end
	local byName = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			byName[part.Name] = part
		end
	end
	for _, entry in ipairs(snap.parts) do
		local part = byName[entry.name]
		if part then
			part.CFrame = entry.cframe
			if not entry.anchored then
				part.AssemblyLinearVelocity = entry.velocity
				part.AssemblyAngularVelocity = entry.angular
			end
			for attrName, value in pairs(entry.attributes) do
				part:SetAttribute(attrName, value)
			end
		end
	end
end

--- Bouwt één chunk (of herstelt hem uit de vriezer).
function ChunkStreamer:load(rec)
	if rec.state == "loaded" then
		return
	end
	rec.state = "building"
	local model, region = self.generator:build(rec.cx, rec.cz, self.parent)
	rec.model = model
	rec.terrainRegion = region

	local snap = self.frozen[rec.key]
	if snap then
		self:restore(model, snap)
		self.frozen[rec.key] = nil
	end

	rec.state = "loaded"
	rec.visited = true
	self.loadedCount = self.loadedCount + 1
	return model
end

--- Ontlaadt een chunk en vriest hem in.
function ChunkStreamer:unload(rec)
	if rec.state ~= "loaded" or not rec.model then
		return
	end
	self.frozen[rec.key] = self:snapshot(rec.model)
	rec.model:Destroy()
	rec.model = nil

	-- smooth-modus: ook de Terrain-voxels van deze chunk weghalen
	if rec.terrainRegion then
		local r = rec.terrainRegion
		pcall(function()
			workspace.Terrain:ClearRegion(
				Vector3.new(r.minX, r.minY, r.minZ),
				Vector3.new(r.maxX, r.maxY, r.maxZ)
			)
		end)
		rec.terrainRegion = nil
	end
	rec.state = "frozen"
	self.loadedCount = math.max(0, self.loadedCount - 1)
end

--- Total Freeze voor één chunk: fysica stopt, klok blijft lopen in Attributes.
function ChunkStreamer:totalFreeze(rec, reason)
	if rec.state ~= "loaded" or not rec.model then
		return
	end
	for _, part in ipairs(rec.model:GetDescendants()) do
		if part:IsA("BasePart") and not part.Anchored then
			part.Anchored = true
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	rec.model:SetAttribute("Frozen", true)
	rec.model:SetAttribute("FrozenReason", reason or "unload")
	rec.model:SetAttribute("FrozenAt", workspace:GetServerTimeNow())
	rec.state = "frozen"
end

--- Heartbeat-update: laadt wat nodig is, ontlaadt wat te ver weg is.
function ChunkStreamer:update(playerPositions)
	if #playerPositions == 0 then
		return
	end

	local needed = {}
	local wanted = {}
	local radius = Config.World.viewDistance

	for _, pos in ipairs(playerPositions) do
		local pcx, pcz = Seed.chunkOf(pos.X, pos.Z)
		for dx = -radius, radius do
			for dz = -radius, radius do
				local key = Seed.chunkKey(pcx + dx, pcz + dz)
				if not wanted[key] then
					wanted[key] = true
					needed[#needed + 1] = {
						cx = pcx + dx,
						cz = pcz + dz,
						dist = dx * dx + dz * dz,
					}
				end
			end
		end
	end

	table.sort(needed, function(a, b)
		return a.dist < b.dist
	end)

	-- 1. laden binnen budget (smooth terrain is zwaarder: 1 chunk per frame)
	local budget = Config.World.chunkBuildBudgetMs / 1000
	local smooth = (Config.World.terrainMode or "parts") == "smooth"
	local perFrame = smooth and 1 or math.huge
	local built = 0
	local started = os.clock()
	for _, item in ipairs(needed) do
		if os.clock() - started > budget or built >= perFrame then
			break
		end
		local rec = self:record(item.cx, item.cz)
		if rec.state ~= "loaded" then
			self:load(rec)
			built = built + 1
		end
	end

	-- 2. ontladen buiten viewDistance (met freeze)
	local maxDist = (radius + 1) * (radius + 1)
	for key, rec in pairs(self.chunks) do
		if rec.state == "loaded" and not wanted[key] then
			-- afstand tot dichtstbijzijnde speler
			local nearest = math.huge
			for _, pos in ipairs(playerPositions) do
				local pcx, pcz = Seed.chunkOf(pos.X, pos.Z)
				local d = (rec.cx - pcx) * (rec.cx - pcx) + (rec.cz - pcz) * (rec.cz - pcz)
				if d < nearest then
					nearest = d
				end
			end
			if nearest > maxDist then
				self:unload(rec)
			end
		end
	end
end

function ChunkStreamer:stats()
	local loaded, frozen = 0, 0
	for _, rec in pairs(self.chunks) do
		if rec.state == "loaded" then
			loaded = loaded + 1
		elseif rec.state == "frozen" then
			frozen = frozen + 1
		end
	end
	return { loaded = loaded, frozen = frozen, total = loaded + frozen, seed = self.generator.seed }
end

return ChunkStreamer
