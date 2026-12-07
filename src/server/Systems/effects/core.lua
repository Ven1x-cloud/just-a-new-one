--[[
	core.lua  —  De "hoofdwoorden" uit GAME_DESIGN.md

	Deze woorden zijn geen categorie maar een systeem. Ze hebben daarom een
	eigen handler die precies doet wat er in het design staat:

	  bugy                zelfrechter-buggy, water/ijs, hydroplanen
	  fly                 vleugels + oneindig springen + 3x lucht + 6x dash
	  iq / hack / cheat   blauwe tactische HUD die meeschaalt met Word Level
	  minecraft           pixel-UI en item-textures
	  creative            creative-menu + 2x vliegen
	  physics             elementen + temperatuur-slider
	  base domain expansion  domain die bondgenoten heelt en vijanden sloopt
	  superstrengt        5 minuten vasthouden i.p.v. 90 seconden
	  grip / robotarms    langere wallrun en betere grab

	Elke functie zet Attributes op de speler of op het model. De client leest
	die attributes en tekent de bijbehorende UI/animatie.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local Build = require(ReplicatedStorage.shared.Build)

local Effects = require(script.Parent.Parent.Effects)
local Drive = require(script.Parent.Parent.Drive)

local Core = {}
Core.handles = {
	["bugy"] = true,
	["fly"] = true,
	["iq"] = true,
	["hack"] = true,
	["hacker"] = true,
	["cheat"] = true,
	["minecraft"] = true,
	["creative"] = true,
	["physics"] = true,
	["base domain expansion"] = true,
	["superstrengt"] = true,
	["grip"] = true,
	["robotarms"] = true,
	-- blackhole/tornado gaan bewust NIET meer via de disaster-handler: die
	-- duwde spelers alleen maar omhoog. Ze gebruiken nu de verb-engine (pull).
}

local function playerCharacter(player)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid")
end

-- === "bugy" ===============================================================
-- Een echte buggy: open frame, rolkooi, dikke achterwielen, spoiler, koplampen
-- en (belangrijk) échte besturing via Systems/Drive.lua, zodat hij rijdt.
local function weldTo(parent, pieces)
	for _, piece in ipairs(pieces) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = parent
		weld.Part1 = piece
		weld.Parent = parent
	end
end

local function spawnBugy(ctx)
	local character, humanoid = playerCharacter(ctx.player)
	local origin = character and character:FindFirstChild("HumanoidRootPart")
	local base = (origin and origin.CFrame * CFrame.new(0, 3.2, -11)) or CFrame.new(0, 12, 0)

	local model = Instance.new("Model")
	model.Name = "Bugy_" .. ctx.player.Name
	model.Parent = ctx.folder

	local function piece(name, size, cframe, color, material, collide)
		local part = Build.part({
			parent = model,
			name = name,
			size = size,
			cframe = cframe,
			color = color,
			material = material or Enum.Material.Wood,
			anchored = false,
			canCollide = collide and true or false,
			canTouch = collide and true or false,
		})
		return part
	end

	local frameColor = Color3.fromRGB(255, 176, 40)
	local darkMetal = Color3.fromRGB(52, 56, 64)
	local rubber = Color3.fromRGB(24, 24, 28)

	-- hoofdframe (draagt alles)
	local chassis = piece("Chassis", Vector3.new(5.4, 1, 9.6), base, frameColor, Enum.Material.Metal, false)
	chassis:SetAttribute("Hydroplane", true)
	chassis:SetAttribute("SelfRighting", true)
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.2, 0.05, 1, 1)

	-- neus + bumper
	local nose = piece("Neus", Vector3.new(5, 1.2, 2.4), base * CFrame.new(0, 0.2, -5.2) * CFrame.Angles(math.rad(-8), 0, 0), frameColor, Enum.Material.Metal)
	local bumper = piece("Bumper", Vector3.new(6, 0.8, 0.8), base * CFrame.new(0, -0.2, -6.3), darkMetal, Enum.Material.Metal)
	local skid = piece("SkidPlate", Vector3.new(4.6, 0.5, 3), base * CFrame.new(0, -0.6, -4.4), darkMetal, Enum.Material.Metal)

	-- rolkooi: vier buizen + dakbalk
	local cageParts = {}
	for side = -1, 1, 2 do
		local post = piece(
			"Kooi" .. side,
			Vector3.new(0.35, 3.6, 0.35),
			base * CFrame.new(side * 2.1, 1.6, 0.6) * CFrame.Angles(math.rad(-10), 0, math.rad(side * -6)),
			darkMetal,
			Enum.Material.Metal
		)
		table.insert(cageParts, post)
		local brace = piece(
			"KooiBeugel" .. side,
			Vector3.new(0.3, 0.3, 3.4),
			base * CFrame.new(side * 2.1, 3.1, -0.9),
			darkMetal,
			Enum.Material.Metal
		)
		table.insert(cageParts, brace)
	end
	local roofBar = piece("KooiDak", Vector3.new(4.6, 0.3, 0.3), base * CFrame.new(0, 3.4, 0.6), darkMetal, Enum.Material.Metal)

	-- bestuurdersstoel
	local seat = Instance.new("VehicleSeat")
	seat.Name = "Bestuurder"
	seat.Size = Vector3.new(2.2, 0.5, 2.2)
	seat.CFrame = base * CFrame.new(0, 0.8, 0.4)
	seat.Color = Color3.fromRGB(40, 44, 52)
	seat.Material = Enum.Material.Fabric
	seat.Anchored = false
	seat.CanCollide = false
	seat.Parent = model

	-- achterkant: motorblok + spoiler
	local engine = piece("Motor", Vector3.new(3.4, 1.8, 2.2), base * CFrame.new(0, 0.5, 4), darkMetal, Enum.Material.Metal)
	local spoiler = piece("Spoiler", Vector3.new(5.2, 0.3, 1.4), base * CFrame.new(0, 2.2, 4.4) * CFrame.Angles(math.rad(8), 0, 0), frameColor, Enum.Material.Metal)
	for side = -1, 1, 2 do
		local strut = piece("SpoilerPoot" .. side, Vector3.new(0.3, 1.6, 0.3), base * CFrame.new(side * 1.9, 1.3, 4.3), darkMetal, Enum.Material.Metal)
		table.insert(cageParts, strut)
	end

	-- koplampen
	local lights = {}
	for side = -1, 1, 2 do
		local lamp = piece("Koplamp" .. side, Vector3.new(1, 0.7, 0.4), base * CFrame.new(side * 1.7, 0.5, -6.1), Color3.fromRGB(255, 245, 200), Enum.Material.Neon)
		local light = Instance.new("SpotLight")
		light.Angle = 70
		light.Range = 60
		light.Brightness = 2
		light.Face = Enum.NormalId.Front
		light.Color = Color3.fromRGB(255, 240, 190)
		light.Parent = lamp
		table.insert(lights, lamp)
		local tail = piece("Achterlamp" .. side, Vector3.new(0.8, 0.5, 0.3), base * CFrame.new(side * 1.7, 0.6, 5.1), Color3.fromRGB(255, 60, 60), Enum.Material.Neon)
		Build.particles(tail, {
			rate = 4,
			color = ColorSequence.new(Color3.fromRGB(255, 90, 90)),
			sizeStart = 0.4,
			glow = 1,
		})
	end

	-- wielen: voor klein, achter dik. CanCollide = true, daar rust de buggy op.
	local wheelSpecs = {
		{ name = "VoorLinks", x = -3.1, z = -3.3, radius = 1.15 },
		{ name = "VoorRechts", x = 3.1, z = -3.3, radius = 1.15 },
		{ name = "AchterLinks", x = -3.2, z = 3.4, radius = 1.45 },
		{ name = "AchterRechts", x = 3.2, z = 3.4, radius = 1.45 },
	}
	local wheels = {}
	for _, spec in ipairs(wheelSpecs) do
		local wheel = piece(
			"Wiel" .. spec.name,
			Vector3.new(1.1, spec.radius * 2, spec.radius * 2),
			base * CFrame.new(spec.x, -1.15, spec.z),
			rubber,
			Enum.Material.Rubber,
			true
		)
		wheel.CustomPhysicalProperties = PhysicalProperties.new(1.4, 0.55, 0.1, 1, 1)
		wheel:SetAttribute("WheelRadius", spec.radius)
		local hub = piece(
			"Naaf" .. spec.name,
			Vector3.new(1.2, 0.7, 0.7),
			base * CFrame.new(spec.x * 0.92, -1.15, spec.z),
			Color3.fromRGB(190, 195, 205),
			Enum.Material.Metal,
			false
		)
		table.insert(wheels, wheel)
		table.insert(cageParts, hub)
	end

	-- alles aan het frame vast
	local welded = { nose, bumper, skid, roofBar, engine, spoiler, seat }
	for _, list in ipairs({ cageParts, lights, wheels }) do
		for _, part in ipairs(list) do
			welded[#welded + 1] = part
		end
	end
	weldTo(chassis, welded)

	-- uitlaat met deeltjes
	local exhaust = piece("Uitlaat", Vector3.new(0.8, 0.8, 1.6), base * CFrame.new(1.6, 0.2, 5.4), darkMetal, Enum.Material.Metal)
	Build.particles(exhaust, {
		rate = 20,
		color = ColorSequence.new(Color3.fromRGB(220, 220, 225)),
		sizeStart = 0.7,
		glow = 0,
	})
	weldTo(chassis, { exhaust })

	-- naambordje achterop
	local plate = Instance.new("SurfaceGui")
	plate.Name = "Kenteken"
	plate.Face = Enum.NormalId.Back
	plate.CanvasSize = Vector2.new(200, 80)
	plate.Parent = engine
	local plateLabel = Instance.new("TextLabel")
	plateLabel.Size = UDim2.fromScale(1, 1)
	plateLabel.BackgroundColor3 = Color3.fromRGB(245, 245, 240)
	plateLabel.BorderSizePixel = 0
	plateLabel.Font = Config.UI.fontBold
	plateLabel.TextScaled = true
	plateLabel.TextColor3 = Color3.fromRGB(30, 30, 30)
	plateLabel.Text = "BUGY"
	plateLabel.Parent = plate

	Build.label(chassis, "«bugy» " .. (ctx.player.DisplayName or ctx.player.Name), frameColor)
	Build.particles(chassis, {
		rate = 10,
		color = ColorSequence.new(Color3.fromRGB(255, 210, 120)),
		sizeStart = 0.5,
		glow = 0.3,
	})

	model:SetAttribute("DespawnAfter", 2400)

	-- dít maakt hem rijdbaar
	Drive.attach(model, chassis, seat, {
		maxSpeed = Config.Vehicle.buggyMaxSpeed,
		accel = Config.Vehicle.buggyAccel,
		turnRate = Config.Vehicle.buggyTurnRate,
		grip = 16,
	})

	-- autostart: spring er meteen in
	task.delay(0.35, function()
		if humanoid and character and character.Parent and seat.Parent then
			pcall(function()
				seat:Sit(humanoid)
			end)
		end
	end)

	return model
end

-- === "fly" =================================================================
local function activateFly(ctx)
	local character, humanoid = playerCharacter(ctx.player)
	if not character then
		return false
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	ctx.player:SetAttribute("Flying", true)
	ctx.player:SetAttribute("AirSpeedMultiplier", Config.Movement.airSpeedMultiplier)
	ctx.player:SetAttribute("JumpBonus", Config.Movement.jumpBonus)
	ctx.player:SetAttribute("InfiniteJump", true)
	ctx.player:SetAttribute("JumpDashMultiplier", Config.Movement.dashJumpMultiplier)

	-- vleugels
	local wings = Instance.new("Model")
	wings.Name = "Vleugels_" .. ctx.player.Name
	wings.Parent = ctx.folder
	for side = -1, 1, 2 do
		local wing = Build.part({
			parent = wings,
			name = "Vleugel",
			size = Vector3.new(7, 0.4, 3.4),
			cframe = (root and root.CFrame or CFrame.new()) * CFrame.new(side * 3.6, 1.2, 1.6) * CFrame.Angles(0, math.rad(side * 25), math.rad(side * -12)),
			color = Color3.fromRGB(210, 235, 255),
			material = Enum.Material.Glass,
			transparency = 0.25,
			anchored = false,
			massless = true,
		})
		wing.CanCollide = false
		Build.particles(wing, {
			rate = 26,
			color = ColorSequence.new(Color3.fromRGB(180, 230, 255)),
			sizeStart = 0.9,
			glow = 0.9,
		})
	end

	if root then
		for _, wing in ipairs(wings:GetChildren()) do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = wing
			weld.Parent = wing
		end
	end

	if humanoid then
		humanoid.UseJumpPower = true
		humanoid.JumpPower = 100
	end
	wings:SetAttribute("DespawnAfter", 7200) -- vleugels blijven bij het "fly"-woord
	return wings
end

-- === "iq" / hack / cheat ==================================================
local function activateIq(ctx)
	local level = ctx.word.level or 0
	local wordLevel = ctx.player:GetAttribute("WordLevel") or 0
	local effective = math.max(level, wordLevel)
	ctx.player:SetAttribute("IqActive", true)
	ctx.player:SetAttribute("IqLevel", effective)
	ctx.player:SetAttribute("IqXray", effective >= 8)
	ctx.player:SetAttribute("IqFlightMultiplier", 1 + effective * 0.15)
	return true
end

-- === "minecraft" / "creative" =============================================
local function activateTheme(ctx)
	local slug = ctx.word.slug
	ctx.player:SetAttribute("UiTheme", slug == "creative" and "creative" or "minecraft")
	if slug == "creative" then
		ctx.player:SetAttribute("Creative", true)
		ctx.player:SetAttribute("CreativeFlySpeed", 2)
	end
	return true
end

-- === "physics" ============================================================
local function spawnElement(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = (root and root.CFrame * CFrame.new(0, 0, -6).Position) or Vector3.new(0, 12, 0)

	local model = Instance.new("Model")
	model.Name = "Element_" .. ctx.player.Name
	model.Parent = ctx.folder

	local orb = Build.part({
		parent = model,
		name = "Element",
		size = Vector3.new(3, 3, 3),
		position = position,
		color = Color3.fromRGB(120, 220, 255),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = false,
	})
	orb:SetAttribute("Temperature", -273.15)
	orb:SetAttribute("Element", "O")
	Build.label(orb, "Element: O  •  -273.15°C", Color3.fromRGB(150, 220, 255))
	Build.particles(orb, {
		rate = 60,
		color = ColorSequence.new(Color3.fromRGB(120, 200, 255)),
		sizeStart = 1.2,
		glow = 1,
	})
	return model
end

-- === "base domain expansion" =============================================
local function spawnDomain(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local center = (root and root.Position) or Vector3.new(0, 6, 0)

	local model = Instance.new("Model")
	model.Name = "Domain_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("Phase", "active")
	model:SetAttribute("Owner", ctx.player.Name)
	model:SetAttribute("Radius", 120)

	local dome = Build.part({
		parent = model,
		name = "Dome",
		size = Vector3.new(240, 240, 240),
		position = center,
		color = Color3.fromRGB(90, 120, 255),
		material = Enum.Material.ForceField,
		shape = Enum.PartType.Ball,
		transparency = 0.82,
	})
	dome.CanCollide = false
	Build.particles(dome, {
		rate = 80,
		color = ColorSequence.new(Color3.fromRGB(120, 160, 255)),
		sizeStart = 2,
		glow = 1,
	})

	-- 4 cores op de uiterste grenzen (pas breekbaar als de eigenaar dood is)
	for i = 1, 4 do
		local angle = math.rad((i - 1) * 90)
		local core = Build.part({
			parent = model,
			name = "Core" .. i,
			size = Vector3.new(10, 10, 10),
			position = center + Vector3.new(math.cos(angle) * 110, 10, math.sin(angle) * 110),
			color = Color3.fromRGB(255, 90, 90),
			material = Enum.Material.Neon,
			anchored = true,
			canCollide = true,
		})
		core:SetAttribute("Core", true)
		core:SetAttribute("Indestructible", true) -- pas false als de eigenaar sterft
		core:SetAttribute("Health", 100)
		Build.label(core, "CORE " .. i, Color3.fromRGB(255, 140, 140))
	end

	-- eigenaar dood? -> 2 minuten raid-window
	local deathConn
	deathConn = ctx.player.CharacterAdded:Connect(function()
		model:SetAttribute("Phase", "raid_window")
		model:SetAttribute("RaidEndsAt", workspace:GetServerTimeNow() + 120)
		for _, part in ipairs(model:GetChildren()) do
			if part:GetAttribute("Core") then
				part:SetAttribute("Indestructible", false)
			end
		end
		if deathConn then
			deathConn:Disconnect()
		end
	end)

	return model
end

-- === "superstrengt" / grip / robotarms ===================================
local function activateGrip(ctx)
	local slug = ctx.word.slug
	if slug == "superstrengt" then
		ctx.player:SetAttribute("GripStrength", 300) -- 5 min i.p.v. 90s
		ctx.player:SetAttribute("GripHoldTime", 300)
	else
		ctx.player:SetAttribute("GripStrength", 90)
		ctx.player:SetAttribute("GripHoldTime", 90)
		ctx.player:SetAttribute("WallRunGrip", Config.Movement.wallRunGripBonus)
	end
	return true
end

-- === dispatcher ===========================================================
function Core.spawn(ctx)
	local slug = ctx.word.slug
	if slug == "bugy" then
		return spawnBugy(ctx)
	elseif slug == "fly" then
		return activateFly(ctx)
	elseif slug == "iq" or slug == "hack" or slug == "hacker" or slug == "cheat" then
		return activateIq(ctx)
	elseif slug == "minecraft" or slug == "creative" then
		return activateTheme(ctx)
	elseif slug == "physics" then
		return spawnElement(ctx)
	elseif slug == "base domain expansion" then
		return spawnDomain(ctx)
	elseif slug == "superstrengt" or slug == "grip" or slug == "robotarms" then
		return activateGrip(ctx)
	end
	return false
end

Effects.register("core", Core)
return Core
