--[[
	device.lua  —  Valstrikken, portals, shields en gadgets

	Vier families, elk met een eigen gedrag:
	  trap-*    : schade als een vijand de trigger raakt (eenmalig, daarna weg)
	  portal-*  : teleporteert iedereen die erin loopt naar de andere kant
	  shield-*  : blokkeert schade binnen een straal rond de eigenaar
	  gadget-*  : geeft de eigenaar een tijdelijke stat (scanner, booster)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Device = {}

local function spawnTrap(ctx, origin, family)
	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder

	local plate = Build.part({
		parent = model,
		name = "Trigger",
		size = Vector3.new(10, 0.6, 10),
		position = origin + Vector3.new(0, 0.6, 0),
		color = Color3.fromRGB(200, 60, 60),
		material = Enum.Material.Neon,
		anchored = true,
		canTouch = true,
	})
	plate.Transparency = 0.35

	local spikes = {}
	for i = 1, 8 do
		local angle = math.rad(i * 45)
		spikes[i] = Build.part({
			parent = model,
			name = "Spike" .. i,
			size = Vector3.new(1, 8, 1),
			position = origin + Vector3.new(math.cos(angle) * 4, 1, math.sin(angle) * 4),
			color = Color3.fromRGB(200, 200, 210),
			material = Enum.Material.Metal,
			anchored = true,
			canCollide = false,
			transparency = 1,
		})
	end

	local armed = true
	plate.Touched:Connect(function(hit)
		if not armed then
			return
		end
		local character = hit:FindFirstAncestorOfClass("Model")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local player = character and Players:GetPlayerFromCharacter(character)
		if humanoid and player and player ~= ctx.player and not character:GetAttribute("InSafeZone") then
			armed = false
			humanoid:TakeDamage(family == "laser" and 45 or 30)
			for _, spike in ipairs(spikes) do
				spike.Transparency = 0
			end
			plate.Color = Color3.fromRGB(120, 120, 120)
			task.delay(2, function()
				model:Destroy()
			end)
		end
	end)
	return model
end

local function spawnPortal(ctx, origin)
	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder

	local entry = Build.part({
		parent = model,
		name = "Ingang",
		size = Vector3.new(12, 20, 2),
		position = origin + Vector3.new(0, 10, 0),
		color = Color3.fromRGB(120, 90, 255),
		material = Enum.Material.Neon,
		transparency = 0.25,
		anchored = true,
		canTouch = true,
	})
	local exit = Build.part({
		parent = model,
		name = "Uitgang",
		size = Vector3.new(12, 20, 2),
		position = origin + Vector3.new(0, 10, -60),
		color = Color3.fromRGB(80, 255, 220),
		material = Enum.Material.Neon,
		transparency = 0.25,
		anchored = true,
	})

	entry.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.CFrame = exit.CFrame * CFrame.new(0, 0, -4)
		end
	end)

	Build.particles(entry, {
		rate = 90,
		color = ColorSequence.new(Color3.fromRGB(150, 110, 255)),
		sizeStart = 1.6,
		glow = 1,
	})
	return model
end

local function spawnShield(ctx, origin)
	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder

	local shield = Build.part({
		parent = model,
		name = "Schild",
		size = Vector3.new(24, 24, 24),
		position = origin,
		color = Color3.fromRGB(90, 190, 255),
		material = Enum.Material.ForceField,
		shape = Enum.PartType.Ball,
		transparency = 0.7,
		anchored = true,
		canCollide = false,
	})
	shield:SetAttribute("ShieldRadius", 12)
	shield:SetAttribute("OwnerName", ctx.player.Name)
	return model
end

function Device.spawn(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position or Vector3.new(0, 5, 0)
	local kind = ctx.word.kind

	if kind == "trap" then
		return spawnTrap(ctx, origin, ctx.word.slug:find("laser") and "laser" or "spike")
	elseif kind == "portal" then
		return spawnPortal(ctx, origin)
	elseif kind == "shield" then
		return spawnShield(ctx, origin)
	elseif kind == "gadget" then
		local isScanner = ctx.word.slug:find("scanner") ~= nil
		ctx.player:SetAttribute("GadgetScanner", isScanner)
		ctx.player:SetAttribute("GadgetBoost", not isScanner)
		task.delay(ctx.word.duration or 30, function()
			ctx.player:SetAttribute("GadgetScanner", nil)
			ctx.player:SetAttribute("GadgetBoost", nil)
		end)
		return true
	end

	return false
end

Effects.register("trap", Device)
Effects.register("portal", Device)
Effects.register("shield", Device)
Effects.register("gadget", Device)

return Device
