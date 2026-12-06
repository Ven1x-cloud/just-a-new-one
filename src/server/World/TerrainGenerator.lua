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
local Decor = require(script.Parent.Decor)

local TerrainGenerator = {}
TerrainGenerator.__index = TerrainGenerator

local TILES = 8
local BOTTOM_Y = -180 -- onderkant van de wereld: hier begint elke kolom -- 8x8 blokken per chunk (512 / 8 = 64 studs per blok)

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

--- Terrain eenmalig mooi instellen (water, geen losse voxel-randjes).
local function styleTerrain(terrain)
	if terrain:GetAttribute("RealityStyled") then
		return
	end
	terrain:SetAttribute("RealityStyled", true)
	terrain.WaterColor = Color3.fromRGB(40, 112, 190)
	terrain.WaterWaveSize = 0.35
	terrain.WaterWaveSpeed = 9
	terrain.WaterReflectance = 0.12
	terrain.WaterTransparency = 0.22
	terrain.Decoration = true
end

--- Vult één chunk met echte Terrain-voxels. Geeft de regio terug (voor ClearRegion).
function TerrainGenerator:fillTerrain(cx, cz, biomeIndex, biome)
	local terrain = workspace.Terrain
	styleTerrain(terrain)

	local size = Config.World.chunkSize
	local voxel = math.max(4, Config.World.terrainVoxel or 8)
	local seaLevel = Config.World.seaLevel or 2
	local columns = math.floor(size / voxel)
	local originX = cx * size
	local originZ = cz * size
	local material = Enum.Material[biome.material] or Enum.Material.Grass
	local waterMaterial = Enum.Material.Water

	local maxTop = -math.huge

	for ix = 0, columns - 1 do
		for iz = 0, columns - 1 do
			local wx = originX + (ix + 0.5) * voxel
			local wz = originZ + (iz + 0.5) * voxel
			local h = self:heightAt(wx, wz, biomeIndex)

			if h > BOTTOM_Y then
				local height = h - BOTTOM_Y
				terrain:FillBlock(
					CFrame.new(wx, BOTTOM_Y + height / 2, wz),
					Vector3.new(voxel, height, voxel),
					material
				)
			end

			-- oceaan: water van de grond tot seaLevel
			if biomeIndex == 6 and h < seaLevel then
				local waterHeight = seaLevel - h
				if waterHeight > 1 then
					terrain:FillBlock(
						CFrame.new(wx, h + waterHeight / 2, wz),
						Vector3.new(voxel, waterHeight, voxel),
						waterMaterial
					)
				end
			end

			if h > maxTop then
				maxTop = h
			end
		end
	end

	local top = math.max(maxTop, seaLevel) + 8
	return {
		minX = originX,
		minY = BOTTOM_Y - 8,
		minZ = originZ,
		maxX = originX + size,
		maxY = top,
		maxZ = originZ + size,
	}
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

	if (Config.World.terrainMode or "parts") == "smooth" then
		model:SetAttribute("TerrainMode", "smooth")
		local region = self:fillTerrain(cx, cz, biomeIndex, biome)
		Decor.populate(self, model, cx, cz, biomeIndex)
		return model, region
	end

	model:SetAttribute("TerrainMode", "parts")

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

			-- kleurvariatie per tegel: minder "eenheidsworst", meer terrein
			local shade = 0.90 + Noise.hash2(cx * 8 + ix, cz * 8 + iz, self.propSeed) * 0.20
			local baseColor = biome.topColor
			local tileColor = Color3.new(
				math.clamp(baseColor.R * shade, 0, 1),
				math.clamp(baseColor.G * shade, 0, 1),
				math.clamp(baseColor.B * shade, 0, 1)
			)

			local top = makePart(
				model,
				"Tile_" .. ix .. "_" .. iz,
				Vector3.new(tile, thickness, tile),
				CFrame.new(wx, y, wz),
				tileColor,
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

	-- decor: 3D-gras, unieke bomen, rotsen en stuivend zand
	Decor.populate(self, model, cx, cz, biomeIndex)

	return model
end

--- Korte omschrijving voor de HUD: "Chunk 4,-2 · Oerwoud".
function TerrainGenerator:describe(cx, cz)
	local biome = Config.Biomes[self:biomeAt(cx, cz)]
	return string.format("Chunk %d,%d · %s", cx, cz, biome and biome.name or "?")
end

return TerrainGenerator
