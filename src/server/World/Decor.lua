--[[
	Decor.lua  —  3D-gras, unieke bomen en stuivend zand

	Alles hier is deterministisch (seed + chunkcoördinaten), dus een chunk die
	terugkomt ziet er exact hetzelfde uit.

	Drie soorten decor:
	  1. GRAS   — graspolletjes van één part, met Attributes zodat de client ze
	              kan laten waaien (Sway, SwayX/Y/Z, SwayHeight, SwayPhase).
	  2. BOMEN  — elke boom uniek: random stamhoogte, 2-4 takken, 3-6 bladeren
	              met eigen kleur en grootte. Bladeren waaien mee.
	  3. ZAND   — onzichtbare emitter-parts met ParticleEmitters die stof over
	              de grond laten stuiven (alleen in woestijn/maan-biomes).

	Waarom Attributes en geen serverloop: de server zet de data één keer neer,
	de client doet de animatie (zie src/client/Wind.client.lua). Dat scheelt
	permanente CPU op de server en werkt ook als de chunk bevroren is.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.shared.Config)
local Noise = require(script.Parent.Noise)

local Decor = {}

local GRASS_COLORS = {
	Color3.fromRGB(74, 132, 62),
	Color3.fromRGB(88, 148, 70),
	Color3.fromRGB(64, 118, 56),
	Color3.fromRGB(96, 156, 78),
}

local LEAF_COLORS = {
	Color3.fromRGB(58, 128, 62),
	Color3.fromRGB(72, 146, 68),
	Color3.fromRGB(48, 112, 56),
	Color3.fromRGB(92, 158, 74),
}

local function makePart(parent, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

--- Graspol: één part, met de basis als draaipunt voor het waaien.
function Decor.grass(parent, x, y, z, rnd, rnd2)
	local height = 1.6 + rnd2 * 2.6
	local width = 0.22 + rnd * 0.2
	local color = GRASS_COLORS[1 + math.floor(rnd2 * #GRASS_COLORS) % #GRASS_COLORS]
	local yaw = rnd * math.pi * 2

	local part = makePart(
		parent,
		"Gras",
		Vector3.new(width, height, width),
		CFrame.new(x, y + height / 2, z) * CFrame.Angles(0, yaw, 0),
		color,
		Enum.Material.Grass
	)
	part.CastShadow = false

	-- data voor de client
	part:SetAttribute("Sway", true)
	part:SetAttribute("SwayX", x)
	part:SetAttribute("SwayY", y)
	part:SetAttribute("SwayZ", z)
	part:SetAttribute("SwayHeight", height)
	part:SetAttribute("SwayPhase", rnd * math.pi * 2)
	part:SetAttribute("SwayAmount", 0.6 + rnd2 * 0.8)
	part:SetAttribute("SwayYaw", yaw)
	return part
end

--- Unieke boom: random stam, takken en bladeren.
function Decor.tree(parent, x, groundY, z, rnd, rnd2, biomeIndex)
	local height = 16 + rnd * 34
	local trunkWidth = 1.8 + rnd2 * 3.4

	local trunk = makePart(
		parent,
		"Stam",
		Vector3.new(trunkWidth, height, trunkWidth),
		CFrame.new(x, groundY + height / 2, z),
		Color3.fromRGB(86 + math.floor(rnd * 30), 60 + math.floor(rnd2 * 20), 40),
		Enum.Material.Wood
	)
	-- een boom waar je tegenaan kan lopen / op kan klimmen
	trunk.CanCollide = true
	trunk.CanQuery = true
	trunk.Massless = false

	trunk:SetAttribute("Sway", true)
	trunk:SetAttribute("SwayX", x)
	trunk:SetAttribute("SwayY", groundY)
	trunk:SetAttribute("SwayZ", z)
	trunk:SetAttribute("SwayHeight", height)
	trunk:SetAttribute("SwayPhase", rnd2 * math.pi * 2)
	trunk:SetAttribute("SwayAmount", 0.12) -- stam beweegt maar een beetje
	trunk:SetAttribute("SwayYaw", 0)

	-- takken
	local branchCount = 2 + math.floor(rnd * 3)
	for i = 1, branchCount do
		local branchRnd = (rnd + i * 0.37) % 1
		local angle = branchRnd * math.pi * 2
		local length = 5 + branchRnd * 10
		local branchY = groundY + height * (0.45 + 0.4 * ((i / branchCount) % 1))
		local dir = Vector3.new(math.cos(angle), 0.55, math.sin(angle))
		local center = Vector3.new(x, branchY, z) + dir * (length / 2)
		local branch = makePart(
			parent,
			"Tak",
			Vector3.new(0.8, length, 0.8),
			CFrame.lookAt(center, center + dir) * CFrame.Angles(math.rad(90), 0, 0),
			Color3.fromRGB(78, 58, 38),
			Enum.Material.Wood
		)
		branch:SetAttribute("Sway", true)
		branch:SetAttribute("SwayX", x)
		branch:SetAttribute("SwayY", branchY)
		branch:SetAttribute("SwayZ", z)
		branch:SetAttribute("SwayHeight", length)
		branch:SetAttribute("SwayPhase", (rnd + i) % (math.pi * 2))
		branch:SetAttribute("SwayAmount", 0.4)
		branch:SetAttribute("SwayYaw", angle)
	end

	-- bladeren
	local leafCount = 3 + math.floor(rnd2 * 4)
	for i = 1, leafCount do
		local leafRnd = (rnd2 + i * 0.29) % 1
		local angle = leafRnd * math.pi * 2
		local radius = 4 + leafRnd * 9
		local leafY = groundY + height * (0.7 + 0.35 * ((i / leafCount) % 1))
		local size = 6 + leafRnd * 10
		local colorIndex = 1 + math.floor(leafRnd * #LEAF_COLORS) % #LEAF_COLORS
		local leaf = makePart(
			parent,
			"Blad",
			Vector3.new(size, size * 0.8, size),
			CFrame.new(x + math.cos(angle) * radius, leafY, z + math.sin(angle) * radius),
			LEAF_COLORS[colorIndex],
			Enum.Material.Grass
		)
		leaf.Shape = Enum.PartType.Ball
		leaf:SetAttribute("Sway", true)
		leaf:SetAttribute("SwayX", x)
		leaf:SetAttribute("SwayY", height * 0.5 + groundY)
		leaf:SetAttribute("SwayZ", z)
		leaf:SetAttribute("SwayHeight", leafY - groundY)
		leaf:SetAttribute("SwayPhase", leafRnd * math.pi * 2)
		leaf:SetAttribute("SwayAmount", 0.9)
		leaf:SetAttribute("SwayYaw", angle)
	end

	if biomeIndex == 2 then
		trunk.Color = Color3.fromRGB(120, 118, 112)
	end
	return trunk
end

--- Rots, voor de rotsachtige biomes.
function Decor.rock(parent, x, groundY, z, rnd, rnd2)
	local size = Vector3.new(6 + rnd * 18, 4 + rnd2 * 10, 6 + rnd2 * 16)
	local rock = makePart(
		parent,
		"Rots",
		size,
		CFrame.new(x, groundY + size.Y / 2 - 1, z) * CFrame.Angles(rnd * 0.4, rnd2 * 6, rnd * 0.3),
		Color3.fromRGB(104 + math.floor(rnd * 24), 102 + math.floor(rnd2 * 22), 100),
		Enum.Material.Rock
	)
	rock.CanCollide = true
	return rock
end

--- Stuivend zand / stof: onzichtbare emitter-part.
function Decor.dust(parent, x, groundY, z, rnd)
	local emitterPart = Instance.new("Part")
	emitterPart.Name = "ZandWind"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CanTouch = false
	emitterPart.CanQuery = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(40, 2, 40)
	emitterPart.Position = Vector3.new(x, groundY + 1.5, z)
	emitterPart.Parent = parent

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Stof"
	emitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	emitter.Rate = 6 + rnd * 10
	emitter.Lifetime = NumberRange.new(2.5, 5)
	emitter.Speed = NumberRange.new(2, 6)
	emitter.SpreadAngle = Vector2.new(35, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-30, 30)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2 + rnd * 3),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Color = ColorSequence.new(Color3.fromRGB(206, 186, 146))
	emitter.Acceleration = Vector3.new(3, 0.4, 1.6)
	emitter.LightEmission = 0.1
	emitter.Parent = emitterPart

	return emitterPart
end

--- Vult een chunk met decor. Wordt vanuit TerrainGenerator aangeroepen.
function Decor.populate(generator, model, cx, cz, biomeIndex)
	local size = Config.World.chunkSize
	local originX = cx * size
	local originZ = cz * size
	local seed = generator.propSeed

	local grassy = biomeIndex == 1 or biomeIndex == 5 or biomeIndex == 7
	local desert = biomeIndex == 2 or biomeIndex == 4
	local moon = biomeIndex == 8

	-- gras (alleen groene biomes)
	if grassy then
		for i = 1, Config.Decor.grassPerChunk do
			local rnd = Noise.hash2(cx * 31 + i * 7, cz * 17 + i, seed)
			local rnd2 = Noise.hash2(cx * 13 + i, cz * 23 + i * 3, seed)
			local gx = originX + rnd * size
			local gz = originZ + rnd2 * size
			local gy = generator:heightAt(gx, gz, biomeIndex)
			Decor.grass(model, gx, gy, gz, rnd, rnd2)
		end
	end

	-- bomen
	for i = 1, Config.Decor.treesPerChunk do
		local rnd = Noise.hash2(cx * 19 + i * 5, cz * 29 + i * 11, seed)
		local rnd2 = Noise.hash2(cx * 7 + i * 13, cz * 37 + i, seed)
		local tx = originX + rnd * size
		local tz = originZ + rnd2 * size
		local ty = generator:heightAt(tx, tz, biomeIndex)
		if not desert and not moon then
			Decor.tree(model, tx, ty, tz, rnd, rnd2, biomeIndex)
		end
	end

	-- rotsen
	for i = 1, Config.Decor.rocksPerChunk do
		local rnd = Noise.hash2(cx * 41 + i, cz * 43 + i * 9, seed)
		local rnd2 = Noise.hash2(cx * 47 + i * 7, cz * 53 + i, seed)
		local rx = originX + rnd * size
		local rz = originZ + rnd2 * size
		local ry = generator:heightAt(rx, rz, biomeIndex)
		Decor.rock(model, rx, ry, rz, rnd, rnd2)
	end

	-- stuivend zand in woestijn, vulkaan en op de maan
	if desert or moon or biomeIndex == 3 then
		for i = 1, Config.Decor.windParticlesPerChunk do
			local rnd = Noise.hash2(cx * 59 + i, cz * 61 + i, seed)
			local rnd2 = Noise.hash2(cx * 67 + i * 3, cz * 71 + i, seed)
			local px = originX + rnd * size
			local pz = originZ + rnd2 * size
			local py = generator:heightAt(px, pz, biomeIndex)
			Decor.dust(model, px, py, pz, rnd)
		end
	end
end

return Decor
