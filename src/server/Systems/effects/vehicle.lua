--[[
	vehicle.lua  —  Auto's, boten, treinen, tanks, raketten, bikes, bouwvoertuigen

	Eén parametrisch model voor alle 1.500+ voertuigwoorden. Het uiterlijk en de
	physics hangen af van de soort:
	  car / construction / tank : 4 wielen, zwaar, hoge mass
	  boat / jetski             : platte romp, geen wielen, drijft op water
	  train                     : lang, rail-snelheid, geen sturen
	  rocket                    : neus + boost, verticaal
	  bike                      : 2 wielen, snel, licht

	Alles krijgt Attributes zodat de "iq"-HUD het kan taggen:
	  WordSlug, Owner, VehicleType, MaxSpeed, Hydroplane
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)
local Drive = require(script.Parent.Parent.Drive)

local Vehicle = {}

local function weldTo(basePart, part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = basePart
	weld.Part1 = part
	weld.Parent = basePart
	return weld
end

local SPECS = {
	car = { size = Vector3.new(7, 2.6, 15), speed = 90, wheels = 4, color = Color3.fromRGB(220, 60, 60) },
	construction = { size = Vector3.new(9, 3.4, 13), speed = 35, wheels = 4, color = Color3.fromRGB(240, 190, 40) },
	tank = { size = Vector3.new(10, 3.6, 16), speed = 45, wheels = 4, color = Color3.fromRGB(80, 100, 60) },
	boat = { size = Vector3.new(8, 2.2, 18), speed = 80, wheels = 0, color = Color3.fromRGB(240, 245, 255) },
	train = { size = Vector3.new(8, 3.4, 30), speed = 120, wheels = 0, color = Color3.fromRGB(60, 70, 90) },
	rocket = { size = Vector3.new(6, 6, 26), speed = 200, wheels = 0, color = Color3.fromRGB(230, 230, 235) },
	bike = { size = Vector3.new(2.4, 2.4, 8), speed = 110, wheels = 2, color = Color3.fromRGB(40, 40, 45) },
}

function Vehicle.spawn(ctx)
	local spec = SPECS[ctx.word.kind] or SPECS.car
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local base = root and root.CFrame * CFrame.new(0, 3, -10) or CFrame.new(0, 10, 0)

	local model = Instance.new("Model")
	model.Name = string.format("%s_%s", ctx.word.slug, ctx.player.Name)
	model.Parent = ctx.folder
	model:SetAttribute("VehicleType", ctx.word.kind)
	model:SetAttribute("MaxSpeed", spec.speed)
	model:SetAttribute("WordSlug", ctx.word.slug)

	local chassis = Build.part({
		parent = model,
		name = "Chassis",
		size = spec.size,
		cframe = base,
		color = spec.color,
		material = Enum.Material.Metal,
		anchored = false,
		canCollide = true,
		canTouch = true,
	})

	local seat = Instance.new("VehicleSeat")
	seat.Name = "Bestuurder"
	seat.Size = Vector3.new(2.4, 0.6, 2.4)
	seat.CFrame = base * CFrame.new(0, spec.size.Y / 2 + 0.4, 0)
	seat.Anchored = false
	seat.Massless = true
	seat.MaxSpeed = spec.speed
	seat.Torque = 20
	seat.Parent = model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = seat
	weld.Parent = chassis

	-- wielen
	for i = 1, spec.wheels do
		local side = (i % 2 == 0) and 1 or -1
		local front = (i <= 2) and 1 or -1
		local wheel = Build.part({
			parent = model,
			name = "Wiel" .. i,
			size = Vector3.new(0.7, spec.size.Y * 0.75, spec.size.Y * 0.75),
			cframe = base * CFrame.new(side * spec.size.X / 2, -spec.size.Y / 2, front * spec.size.Z / 3),
			color = Color3.fromRGB(25, 25, 28),
			material = Enum.Material.Rubber,
			shape = Enum.PartType.Cylinder,
			anchored = false,
			massless = false,
			canCollide = true,
			canTouch = true,
		})
		local wheelWeld = Instance.new("WeldConstraint")
		wheelWeld.Part0 = chassis
		wheelWeld.Part1 = wheel
		wheelWeld.Parent = chassis
	end

	-- cabine, ruit, lampen en spoiler (zodat het geen "blok + wielen" is)
	local cabin = Build.part({
		parent = model,
		name = "Cabine",
		size = Vector3.new(spec.size.X * 0.82, spec.size.Y * 0.9, spec.size.Z * 0.42),
		cframe = base * CFrame.new(0, spec.size.Y * 0.75, -spec.size.Z * 0.08),
		color = Color3.fromRGB(45, 50, 62),
		material = Enum.Material.SmoothPlastic,
		anchored = false,
		canCollide = false,
	})
	weldTo(chassis, cabin)

	local glass = Build.part({
		parent = model,
		name = "Ruit",
		size = Vector3.new(spec.size.X * 0.72, spec.size.Y * 0.55, 0.4),
		cframe = base * CFrame.new(0, spec.size.Y * 0.95, -spec.size.Z * 0.28) * CFrame.Angles(math.rad(-18), 0, 0),
		color = Color3.fromRGB(150, 210, 255),
		material = Enum.Material.Glass,
		transparency = 0.35,
		anchored = false,
		canCollide = false,
	})
	weldTo(chassis, glass)

	for side = -1, 1, 2 do
		local headlight = Build.part({
			parent = model,
			name = "Koplamp" .. side,
			size = Vector3.new(1.1, 0.6, 0.4),
			cframe = base * CFrame.new(side * spec.size.X * 0.32, 0, -spec.size.Z / 2 - 0.1),
			color = Color3.fromRGB(255, 245, 200),
			material = Enum.Material.Neon,
			anchored = false,
			canCollide = false,
		})
		local spot = Instance.new("SpotLight")
		spot.Angle = 65
		spot.Range = 70
		spot.Brightness = 2
		spot.Face = Enum.NormalId.Front
		spot.Color = Color3.fromRGB(255, 240, 200)
		spot.Parent = headlight
		weldTo(chassis, headlight)

		local taillight = Build.part({
			parent = model,
			name = "Achterlamp" .. side,
			size = Vector3.new(0.9, 0.5, 0.3),
			cframe = base * CFrame.new(side * spec.size.X * 0.32, 0, spec.size.Z / 2 + 0.1),
			color = Color3.fromRGB(255, 70, 70),
			material = Enum.Material.Neon,
			anchored = false,
			canCollide = false,
		})
		weldTo(chassis, taillight)
	end

	local spoiler = Build.part({
		parent = model,
		name = "Spoiler",
		size = Vector3.new(spec.size.X * 0.9, 0.3, 1.2),
		cframe = base * CFrame.new(0, spec.size.Y * 0.9, spec.size.Z * 0.42),
		color = spec.color,
		material = Enum.Material.Metal,
		anchored = false,
		canCollide = false,
	})
	weldTo(chassis, spoiler)

	-- boten en raketten: geen wielen, wel een straal/boeggolf
	if spec.wheels == 0 then
		local thruster = Build.part({
			parent = model,
			name = "Motor",
			size = Vector3.new(spec.size.X * 0.6, spec.size.Y * 0.6, 2),
			cframe = base * CFrame.new(0, 0, spec.size.Z / 2),
			color = Color3.fromRGB(90, 200, 255),
			material = Enum.Material.Neon,
			anchored = false,
			massless = true,
		})
		local tw = Instance.new("WeldConstraint")
		tw.Part0 = chassis
		tw.Part1 = thruster
		tw.Parent = chassis
		Build.particles(thruster, {
			rate = 80,
			color = ColorSequence.new(Color3.fromRGB(120, 220, 255)),
			sizeStart = 1.4,
			glow = 1,
		})
	end

	if ctx.word.kind == "boat" then
		chassis:SetAttribute("Hydroplane", true)
		chassis:SetAttribute("FloatsOnWater", true)
	end

	Build.label(chassis, ctx.word.persona ~= "" and ctx.word.persona or ("«" .. ctx.word.slug .. "»"), Color3.fromRGB(240, 245, 255))

	model:SetAttribute("DespawnAfter", 900)

	-- rijden: throttle/steer van de VehicleSeat -> echte physics
	Drive.attach(model, chassis, seat, {
		maxSpeed = spec.speed,
		turnRate = spec.wheels == 0 and 2.0 or 2.6,
		grip = spec.wheels == 0 and 6 or 14,
	})
	return model
end

Effects.register("vehicle", Vehicle)
Effects.register("car", Vehicle)
Effects.register("boat", Vehicle)
Effects.register("train", Vehicle)
Effects.register("tank", Vehicle)
Effects.register("bike", Vehicle)
Effects.register("rocket", Vehicle)
Effects.register("construction", Vehicle)

return Vehicle
