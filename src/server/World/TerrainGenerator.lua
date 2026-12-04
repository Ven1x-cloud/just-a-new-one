--[[
	TerrainGenerator.lua  —  Terrein per server, per chunk, altijd hetzelfde

	Input:  ServerSeed + chunkcoördinaten
	Output: een Model met anchors (geen Roblox Terrain-voxels, want die zijn
	        traag om te schrijven en niet gratis te bevriezen)

	Waarom parts en geen Terrain:FillBlock?
	  - een chunk kan in één frame gebouwd worden zonder de terrain-engine te
	    laten herberekenen
	  - elk blok is een Instance met Attributes, dus "Total Freeze" kan zijn
	    exacte staat opslaan (CFrame + snelheid + fase)
	  - makkelijk te vernietigen door spelers (want: dit is een FFA)

	De vorm van het terrein komt uit Noise.fbm2(seed): bergen, dalen, kusten en
	biomes. Dezelfde seed geeft altijd exact dezelfde wereld.
]]

local Config = require(game:GetService("ReplicatedStorage").shared.Config)
local Noise = require(script.Parent.Noise)
local Seed = require(script.Parent.Seed)

local TerrainGenerator = {}
TerrainGenerator.__index = TerrainGenerator

local TILES = 8 -- 8x8 blokken per chunk (512 / 8 = 64 studs per blok)

local BIOME_RULES = {
	-- naam, hoogte-factor, amplitude, water?
	{ min = 0.00, biome = 7 }, -- maan
	{ min = 0.16, biome = 3 }, -- vulkanisch
	{ min = 0.30, biome = 2 }, -- sneeuw
	{ min = 0.44, biome = 1 }, -- woestijn
	{ min = 0.56, biome = 6 }, -- oceaan
	{ min = 0.66, biome = 4 }, -- oerwoud
	{ min = 0.78, biome = 5 }, -- kristal
	{ min = 0.88, biome = 1 }, -- grasvlakte
}

function TerrainGenerator.new(seed)
	local self = setmetatable({}, TerrainGenerator)
	self.seed = seed or Seed.get()
	self.terrainSeed = Seed.derive("terrain")
	self.propSeed = Seed.derive("props")
	self.biomeSeed = Seed.derive("biome")
	self.cache = {}
	return self
end

--- Welke biome hoort bij deze chunk? (deterministisch)
function TerrainGenerator:biomeAt(cx, cz)
	local key = Seed.chunkKey(cx, cz)
	local cached = self.cache[key]
	if cached then
		return cached.biome
	end
	local v = Noise.unit2(cx * 0.11, cz * 0.11, self.biomeSeed)
	local chosen = BIOME_RULES[1].biome
	for i = 1, #BIOME_RULES do
		if v >= BIOME_RULES[i].min then
			chosen = BIOME_RULES[i].biome
		end
	end
	self.cache[key] = { biome = chosen }
	return chosen
end

--- Hoogte (in studs) op een wereldpositie.
function TerrainGenerator:heightAt(worldX, worldZ, biomeIndex)
	local biome = Config.Biomes[biomeIndex] or Config.Biomes[1]
	local scale = 1 / 900
	local base = Noise.fbm2(worldX * scale, worldZ * scale, self.terrainSeed, 4, 2, 0.5)
	local detail = Noise.fbm2(worldX / 120, worldZ / 120, self.terrainSeed + 7, 2, 2, 0.5)

	local amplitude
	if biome.name == "Vulkanisch" then
		amplitude = 120
	elseif biome.name == "Sneeuw" then
		amplitude = 95
	elseif biome.name == "Oceaan" then
		amplitude = 14
	elseif biome.name == "Maan" then
		amplitude = 70
	elseif biome.name == "Kristal" then
		amplitude = 55
	else
		amplitude = 48
	end

	local h = base * amplitude + detail * 6
	if biome.name == "Oceaan" then
		h = h - 8 -- meeste oppervlak onder water
	end
	return h
end

local function makePart(parent, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeTree(parent, x, y, z, biomeIndex, rnd)
	local forest = biomeIndex == 5 or biomeIndex == 1 or biomeIndex == 7
	if not forest and rnd > 0.35 then
		return
	end
	local height = 18 + rnd * 26
	local trunk = makePart(
		parent,
		"Boomstam",
		Vector3.new(6, height, 6),
		CFrame.new(x, y + height / 2, z),
		Color3.fromRGB(90, 62, 40),
		Enum.Material.Wood
	)
	trunk.CanCollide = false

	local leaves = makePart(
		parent,
		"Bladeren",
		Vector3.new(26, 26, 26),
		CFrame.new(x, y + height + 6, z),
		biomeIndex == 3 and Color3.fromRGB(40, 90, 60) or Color3.fromRGB(60, 140, 70),
		Enum.Material.Grass
	)
	leaves.Shape = Enum.PartType.Ball
	leaves.CanCollide = false
end

local function makeRock(parent, x, y, z, rnd)
	local size = Vector3.new(10 + rnd * 26, 8 + rnd * 14, 10 + rnd * 22)
	local rock = makePart(
		parent,
		"Rots",
		size,
		CFrame.new(x, y + size.Y / 2 - 2, z) * CFrame.Angles(0, rnd * 6, 0),
		Color3.fromRGB(110, 108, 105),
		Enum.Material.Rock
	)
	rock.Shape = Enum.PartType.Block
end

--- Bouwt één chunk. `parent` is meestal een Folder "Chunks".
function TerrainGenerator:build(cx, cz, parent)
	local biomeIndex = self:biomeAt(cx, cz)
	local biome = Config.Biomes[biomeIndex]
	local model = Instance.new("Model")
	model.Name = "Chunk_" .. cx .. "_" .. cz
	model:SetAttribute("ChunkX", cx)
	model:SetAttribute("ChunkZ", cz)
	model:SetAttribute("Biome", biome.name)
	model:SetAttribute("ServerSeed", self.seed)
	model.Parent = parent

	local size = Config.World.chunkSize
	local tile = size / TILES
	local originX = cx * size
	local originZ = cz * size
	local material = Enum.Material[biome.material] or Enum.Material.Grass
	local rockMaterial = Enum.Material[biome.rock] or Enum.Material.Rock

	for ix = 0, TILES - 1 do
		for iz = 0, TILES - 1 do
			local wx = originX + (ix + 0.5) * tile
			local wz = originZ + (iz + 0.5) * tile
			local h = self:heightAt(wx, wz, biomeIndex)
			local thickness = math.max(16, 60 + math.abs(h))
			local y = h - thickness / 2

			local top = makePart(
				model,
				"Tile_" .. ix .. "_" .. iz,
				Vector3.new(tile, thickness, tile),
				CFrame.new(wx, y, wz),
				biome.topColor,
				material
			)
			top:SetAttribute("Terrain", true)
			top:SetAttribute("Height", h)

			-- onderlaag: lava, ijs of gewone rots
			if biomeIndex == 3 then
				top.Color = Color3.fromRGB(70, 55, 50)
				local glow = Instance.new("PointLight")
				glow.Color = Color3.fromRGB(255, 120, 40)
				glow.Range = 26
				glow.Brightness = 1.2
				glow.Parent = top
			elseif biomeIndex == 2 then
				top.Color = Color3.fromRGB(236, 242, 248)
			else
				top.Material = material
			end

			-- water in de oceaan-biome
			if biomeIndex == 6 and ix % 2 == 0 and iz % 2 == 0 then
				local water = makePart(
					model,
					"Water",
					Vector3.new(tile * 2, 2, tile * 2),
					CFrame.new(wx, 2, wz),
					Color3.fromRGB(40, 110, 190),
					Enum.Material.Water
				)
				water.CanCollide = false
				water.Transparency = 0.35
			end
		end
	end

	-- props: bomen & rotsen, deterministisch per chunk
	for i = 1, 6 do
		local px = originX + Noise.hash2(cx * 17 + i, cz * 31, self.propSeed) * size
		local pz = originZ + Noise.hash2(cx * 13, cz * 19 + i * 7, self.propSeed) * size
		local rnd = Noise.hash2(cx * 5 + i * 3, cz * 11 + i, self.propSeed)
		local h = self:heightAt(px, pz, biomeIndex)
		if biomeIndex == 2 or biomeIndex == 3 or biomeIndex == 4 then
			makeRock(model, px, h, pz, rnd)
		else
			makeTree(model, px, h, pz, biomeIndex, rnd)
		end
	end

	return model
end

--- Korte omschrijving voor de HUD: "Chunk 4,-2 · Oerwoud".
function TerrainGenerator:describe(cx, cz)
	local biome = Config.Biomes[self:biomeAt(cx, cz)]
	return string.format("Chunk %d,%d · %s", cx, cz, biome and biome.name or "?")
end

return TerrainGenerator
