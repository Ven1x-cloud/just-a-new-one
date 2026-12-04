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
	["blackhole"] = true,
	["tornado"] = true,
}

local function playerCharacter(player)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid")
end

-- === "bugy" ===============================================================
local function spawnBugy(ctx)
	local character, humanoid = playerCharacter(ctx.player)
	local origin = character and character:FindFirstChild("HumanoidRootPart")
	local base = origin and origin.CFrame * CFrame.new(0, 3, -8) or CFrame.new(0, 10, 0)

	local model = Instance.new("Model")
	model.Name = "Bugy_" .. ctx.player.Name
	model.Parent = ctx.folder

	local chassis = Build.part({
		parent = model,
		name = "Chassis",
		size = Vector3.new(6, 2.4, 11),
		cframe = base,
		color = Color3.fromRGB(255, 176, 40),
		material = Enum.Material.Metal,
		canCollide = true,
		anchored = false,
		canTouch = true,
		massless = false,
	})
	chassis:SetAttribute("Hydroplane", true)
	chassis:SetAttribute("SelfRighting", true)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "Bestuurder"
	seat.Size = Vector3.new(3, 0.6, 3)
	seat.CFrame = base * CFrame.new(0, 1.6, 0)
	seat.Anchored = false
	seat.Massless = true
	seat.Parent = model
	seat:SetAttribute("WordSlug", "bugy")

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = chassis
	weld.Part1 = seat
	weld.Parent = chassis

	for i, offset in ipairs({ Vector3.new(-3, -1, 3.4), Vector3.new(3, -1, 3.4), Vector3.new(-3, -1, -3.4), Vector3.new(3, -1, -3.4) }) do
		local wheel = Build.part({
			parent = model,
			name = "Wiel" .. i,
			size = Vector3.new(0.8, 2.6, 2.6),
			cframe = base * CFrame.new(offset),
			color = Color3.fromRGB(30, 30, 34),
			material = Enum.Material.Rubber,
			shape = Enum.PartType.Cylinder,
			anchored = false,
			massless = true,
		})
		wheel.Orientation = Vector3.new(0, 0, 90)
		local wheelWeld = Instance.new("WeldConstraint")
		wheelWeld.Part0 = chassis
		wheelWeld.Part1 = wheel
		wheelWeld.Parent = chassis
	end

	-- zelfrechter: zachte align naar "wielen onder"
	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.MaxTorque = 40000
	align.Responsiveness = 12
	align.Parent = chassis
	local attach = Instance.new("Attachment")
	attach.Parent = chassis

	Build.label(chassis, "«bugy» " .. (ctx.player.DisplayName or ctx.player.Name), Color3.fromRGB(255, 200, 90))
	Build.particles(chassis, {
		rate = 12,
		color = ColorSequence.new(Color3.fromRGB(255, 210, 120)),
		sizeStart = 0.6,
		glow = 0.4,
	})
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
	elseif slug == "blackhole" or slug == "tornado" then
		local disaster = Effects.handlers.disaster
		if disaster then
			return disaster.spawn(ctx)
		end
	end
	return false
end

Effects.register("core", Core)
return Core
