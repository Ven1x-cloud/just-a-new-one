--[[
	verb.lua  —  Voert elk woord echt uit

	VerbTable bepaalt WAT een woord doet (slash, shoot, weather, summon, ...).
	Dit bestand bepaalt HOE: elke verb is echte gameplay — schade, knockback,
	bevriezen, vliegen, terrein wegblazen, water, munten, een metgezel die je
	vijanden aanvalt. Geen "dode bol" meer.

	Belangrijk: elke verb ruimt zichzelf op (task.delay / loop met deadline) en
	geeft `true` terug, zodat Effects.play het resultaat niet na 1 seconde
	opruimt. Modellen komen in Workspace.Effects en hebben Attributes
	(WordSlug, Owner, Verb) voor de "iq"-HUD en Total Freeze.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)
local Movement = require(script.Parent.Parent.Movement)

local Verb = {}

-- === helpers ===============================================================

local function colorOf(spec)
	local rgb = spec.rgb or { 240, 245, 255 }
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function rootOf(player)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart"), character
end

local function originOf(player)
	local root = rootOf(player)
	return root and root.Position or Vector3.new(0, 10, 0), root
end

local function forwardOf(root, fallback)
	if root then
		local look = root.CFrame.LookVector
		return Vector3.new(look.X, 0, look.Z).Unit
	end
	return fallback or Vector3.new(0, 0, -1)
end

local function newModel(ctx, suffix)
	local model = Instance.new("Model")
	model.Name = string.format("%s_%s%s", ctx.word.slug, ctx.player.Name, suffix or "")
	model:SetAttribute("WordSlug", ctx.word.slug)
	model:SetAttribute("Owner", ctx.player.Name)
	model:SetAttribute("Verb", ctx.verb)
	model.Parent = ctx.folder
	return model
end

local function fadeAndDestroy(part, seconds)
	task.spawn(function()
		local steps = math.max(3, math.floor((seconds or 0.6) / 0.06))
		for _ = 1, steps do
			if not part.Parent then
				return
			end
			part.Transparency = math.min(1, part.Transparency + 1 / steps)
			task.wait((seconds or 0.6) / steps)
		end
		if part.Parent then
			part:Destroy()
		end
	end)
end

local function flash(model, position, color, size, seconds)
	local part = Build.part({
		parent = model,
		name = "Flash",
		size = size or Vector3.new(6, 6, 6),
		position = position,
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = true,
		transparency = 0.15,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = math.max(12, (size and size.X or 6) * 2)
	light.Brightness = 2
	light.Parent = part
	fadeAndDestroy(part, seconds or 0.5)
	return part
end

local function debris(model, position, color, count, speed)
	for i = 1, (count or 8) do
		local piece = Build.part({
			parent = model,
			name = "Debris" .. i,
			size = Vector3.new(1, 1, 1) * (0.4 + math.random()),
			position = position + Vector3.new(math.random(-3, 3), math.random(0, 3), math.random(-3, 3)),
			color = color,
			material = Enum.Material.Slate,
			anchored = false,
			canCollide = false,
		})
		piece.AssemblyLinearVelocity = Vector3.new(
			math.random(-10, 10),
			math.random(6, 14),
			math.random(-10, 10)
		) * (speed or 1)
		piece.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-8, 8), math.random(-8, 8))
		task.delay(2.5, function()
			if piece.Parent then
				piece:Destroy()
			end
		end)
	end
end

local function raycastDown(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, name in ipairs({ "Effects", "Chunks" }) do
		local found = Workspace:FindFirstChild(name)
		if found then
			ignore[#ignore + 1] = found
		end
	end
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -400, 0), params)
	if result then
		return result.Position
	end
	return position
end

local function groundHeight(position)
	return raycastDown(position).Y
end

local function safeZone(character)
	return character and character:GetAttribute("InSafeZone") == true
end

--- Alle spelers (behalve de eigenaar) binnen `radius` van `center`.
local function targetsNear(center, radius, ownerPlayer, includeSelf)
	local out = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if includeSelf or player ~= ownerPlayer then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if humanoid and root and humanoid.Health > 0 then
				local distance = (root.Position - center).Magnitude
				if distance <= radius then
					out[#out + 1] = {
						player = player,
						character = character,
						humanoid = humanoid,
						root = root,
						distance = distance,
					}
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.distance < b.distance
	end)
	return out
end

local function damage(entry, amount, ctx, knockDirection, knockPower)
	if not entry or not entry.humanoid or entry.humanoid.Health <= 0 then
		return 0
	end
	if safeZone(entry.character) then
		return 0
	end
	local defense = entry.player:GetAttribute("BuffDefense") or 1
	local final = amount * (defense > 1 and 1 / defense or 1)
	entry.humanoid:TakeDamage(final)
	if knockDirection and entry.root then
		local dir = knockDirection
		if dir.Magnitude < 0.01 then
			dir = Vector3.new(0, 1, 0)
		end
		entry.root.AssemblyLinearVelocity = entry.root.AssemblyLinearVelocity
			+ dir.Unit * (knockPower or 20)
			+ Vector3.new(0, math.min(30, (knockPower or 20) * 0.4), 0)
	end
	return final
end

local function distanceToSegment(point, a, b)
	local ab = b - a
	local t = math.clamp((point - a):Dot(ab) / math.max(ab:Dot(ab), 0.001), 0, 1)
	return (point - (a + ab * t)).Magnitude
end

local function timedAttribute(player, name, value, seconds, restore)
	player:SetAttribute(name, value)
	task.delay(seconds, function()
		player:SetAttribute(name, restore or 1)
	end)
end

local function loopFor(seconds, step, callback)
	task.spawn(function()
		local deadline = os.clock() + seconds
		while os.clock() < deadline do
			local ok, err = pcall(callback)
			if not ok then
				warn("[Verb] loop: " .. tostring(err))
				return
			end
			task.wait(step)
		end
	end)
end

local function auraOn(ctx, color, rate, duration, size)
	local root = rootOf(ctx.player)
	if not root then
		return nil
	end
	local auraSize = math.min(size or 6, 7)
	local aura = Build.part({
		parent = ctx.player.Character,
		name = "VerbAura",
		size = Vector3.new(auraSize, auraSize, auraSize),
		cframe = root.CFrame,
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		transparency = 0.88,
		anchored = false,
		canCollide = false,
		canTouch = false,
		massless = true, -- essentieel: anders wordt je karakter loodzwaar
	})
	aura.CanQuery = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = aura
	weld.Parent = aura
	Build.particles(aura, {
		rate = rate or 30,
		color = ColorSequence.new(color),
		sizeStart = 1.1,
		glow = 1,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 20
	light.Brightness = 1.6
	light.Parent = aura
	task.delay(duration, function()
		if aura.Parent then
			aura:Destroy()
		end
	end)
	return aura
end

--- Uitdijende ring (schokgolf, explosie, geluid).
local function ringPulse(model, position, color, radius, seconds)
	local part = Build.part({
		parent = model,
		name = "Ring",
		size = Vector3.new(4, 1, 4),
		position = position,
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		anchored = true,
		transparency = 0.35,
	})
	part.CanQuery = false
	part.CanCollide = false
	part.Orientation = Vector3.new(0, 0, 90)
	task.spawn(function()
		local steps = 18
		for _ = 1, steps do
			if not part.Parent then
				return
			end
			local scale = radius / steps
			part.Size = Vector3.new(part.Size.X + scale, 0.6, part.Size.Z + scale)
			part.Transparency = math.min(1, part.Transparency + 0.04)
			task.wait((seconds or 0.6) / steps)
		end
		if part.Parent then
			part:Destroy()
		end
	end)
	return part
end

--- Terrein wegblazen (krater). Alleen als de wereld uit Terrain bestaat.
local function crater(position, radius)
	local ok = pcall(function()
		Workspace.Terrain:FillBall(position, radius, Enum.Material.Air)
	end)
	return ok
end

-- === verb-implementaties ===================================================

local VERBS = {}

-- 1. slash: alles voor je raken --------------------------------------------
function VERBS.slash(ctx, spec)
	local model = newModel(ctx, "_slash")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local reach = 10 + spec.radius * 0.4

	for i = 1, 5 do
		local angle = math.rad(-40 + i * 16)
		local direction = (CFrame.new(Vector3.zero, look) * CFrame.Angles(0, angle, 0)).LookVector
		local arc = Build.part({
			parent = model,
			name = "Arc" .. i,
			size = Vector3.new(0.5, 7, reach),
			cframe = CFrame.new(position + direction * (reach * 0.45) + Vector3.new(0, 1, 0), position + direction * reach),
			color = color,
			material = Enum.Material.Neon,
			anchored = true,
			transparency = 0.35,
		})
		arc.CanQuery = false
		fadeAndDestroy(arc, 0.45)
	end

	local hits = 0
	for _, entry in ipairs(targetsNear(position, reach, ctx.player)) do
		local toTarget = (entry.root.Position - position)
		if toTarget.Magnitude < 0.1 or Vector3.new(toTarget.X, 0, toTarget.Z).Unit:Dot(look) > 0.25 then
			damage(entry, 26 * spec.power, ctx, toTarget, 55 * spec.power)
			hits = hits + 1
		end
	end
	if hits == 0 then
		debris(model, position + look * reach * 0.6, color, 4, 0.8)
	end
	return true
end

-- 2. shoot: projectiel ------------------------------------------------------
function VERBS.shoot(ctx, spec)
	local model = newModel(ctx, "_shot")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local start = position + look * 4 + Vector3.new(0, 1, 0)

	local shell = Build.part({
		parent = model,
		name = "Projectiel",
		size = Vector3.new(1.2, 1.2, 3),
		cframe = CFrame.new(start, start + look),
		color = color,
		material = Enum.Material.Neon,
		anchored = false,
		canCollide = false,
		canTouch = true,
	})
	shell.CanQuery = false
	shell.AssemblyLinearVelocity = look * 240
	Build.particles(shell, {
		rate = 60,
		color = ColorSequence.new(color),
		sizeStart = 0.8,
		glow = 1,
	})

	local exploded = false
	local function impact(where)
		if exploded then
			return
		end
		exploded = true
		flash(model, where, color, Vector3.new(9, 9, 9), 0.4)
		debris(model, where, color, 6, 1)
		for _, entry in ipairs(targetsNear(where, 12, ctx.player)) do
			damage(entry, 30 * spec.power, ctx, entry.root.Position - where, 45)
		end
		if shell.Parent then
			shell:Destroy()
		end
	end

	shell.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and character ~= ctx.player.Character then
			impact(shell.Position)
		elseif hit:IsA("BasePart") and hit.Name ~= "Projectiel" then
			impact(shell.Position)
		end
	end)

	task.delay(3, function()
		if shell.Parent then
			impact(shell.Position)
		end
	end)
	return true
end

-- 3. explode: explosie + krater --------------------------------------------
function VERBS.explode(ctx, spec)
	local model = newModel(ctx, "_boom")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local radius = 14 + spec.radius

	local spot = raycastDown(position + look * 22) + Vector3.new(0, 1.5, 0)
	flash(model, spot, color, Vector3.new(radius, radius, radius), 0.7)
	debris(model, spot, color, 14, 1.6)
	ringPulse(model, spot, color, radius * 2.4, 0.7)

	crater(spot, radius * 0.55)

	for _, entry in ipairs(targetsNear(spot, radius, ctx.player)) do
		local falloff = 1 - (entry.distance / radius) * 0.6
		damage(entry, 55 * spec.power * falloff, ctx, entry.root.Position - spot, 70 * falloff)
	end
	return true
end

-- 4. beam: laserstraal ------------------------------------------------------
function VERBS.beam(ctx, spec)
	local model = newModel(ctx, "_beam")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local length = 140 + spec.radius * 3
	local start = position + Vector3.new(0, 2, 0)
	local finish = start + look * length

	local beam = Build.part({
		parent = model,
		name = "Straal",
		size = Vector3.new(2.4, 2.4, length),
		cframe = CFrame.new(start + look * length / 2, finish),
		color = color,
		material = Enum.Material.Neon,
		anchored = true,
		transparency = 0.25,
	})
	beam.CanQuery = false
	local glow = Build.part({
		parent = model,
		name = "StraalGlow",
		size = Vector3.new(7, 7, length),
		cframe = beam.CFrame,
		color = color,
		material = Enum.Material.ForceField,
		anchored = true,
		transparency = 0.75,
	})
	glow.CanQuery = false
	fadeAndDestroy(beam, 0.7)
	fadeAndDestroy(glow, 0.7)

	for _, entry in ipairs(targetsNear(position, length, ctx.player)) do
		local distance = distanceToSegment(entry.root.Position, start, finish)
		if distance <= 6 then
			damage(entry, 34 * spec.power, ctx, look, 30)
		end
	end
	return true
end

-- 5. strike: aanval uit de lucht -------------------------------------------
function VERBS.strike(ctx, spec)
	local model = newModel(ctx, "_strike")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local center = raycastDown(position + look * 28)
	local count = math.max(3, spec.count)

	for i = 1, count do
		task.delay(i * 0.22, function()
			if not model.Parent then
				return
			end
			local offset = Vector3.new(math.random(-16, 16), 0, math.random(-16, 16))
			local target = center + offset
			local start = target + Vector3.new(0, 130, 0)

			local rock = Build.part({
				parent = model,
				name = "Meteoor" .. i,
				size = Vector3.new(5, 5, 5),
				position = start,
				color = color,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Ball,
				anchored = true,
			})
			rock.CanQuery = false
			Build.particles(rock, {
				rate = 70,
				color = ColorSequence.new(color),
				sizeStart = 1.6,
				glow = 1,
			})

			local steps = 30
			for step = 1, steps do
				if not rock.Parent then
					return
				end
				rock.Position = start:Lerp(target, step / steps)
				task.wait(0.01)
			end
			if rock.Parent then
				rock:Destroy()
			end
			flash(model, target, color, Vector3.new(16, 16, 16), 0.4)
			debris(model, target, color, 10, 1.4)
			crater(target, 6 + spec.radius * 0.3)
			for _, entry in ipairs(targetsNear(target, 16, ctx.player)) do
				damage(entry, 40 * spec.power, ctx, entry.root.Position - target, 55)
			end
		end)
	end
	return true
end


-- 6. weather: regen van vuur/ijs/bliksem/zuur/zand ---------------------------
local WEATHER = {
	fire = { color = Color3.fromRGB(255, 130, 40), damage = 22, status = "burn" },
	lightning = { color = Color3.fromRGB(255, 235, 120), damage = 30, status = "zap" },
	snow = { color = Color3.fromRGB(210, 240, 255), damage = 12, status = "freeze" },
	acid = { color = Color3.fromRGB(150, 255, 110), damage = 18, status = "plague" },
	sand = { color = Color3.fromRGB(230, 200, 130), damage = 14, status = "slow" },
	rain = { color = Color3.fromRGB(130, 190, 255), damage = 10, status = "slow" },
	ice = { color = Color3.fromRGB(190, 235, 255), damage = 12, status = "freeze" },
}

function VERBS.weather(ctx, spec)
	local model = newModel(ctx, "_weather")
	local position = originOf(ctx.player)
	local config = WEATHER[spec.param] or WEATHER.rain
	local color = config.color
	local radius = 46 + spec.radius
	local duration = spec.duration

	-- donkere wolk boven het gebied
	local cloud = Build.part({
		parent = model,
		name = "Wolk",
		size = Vector3.new(radius * 2, 6, radius * 2),
		position = position + Vector3.new(0, 60, 0),
		color = config.color,
		material = Enum.Material.SmoothPlastic,
		anchored = true,
		transparency = 0.55,
	})
	cloud.CanQuery = false
	Build.particles(cloud, {
		rate = 120,
		color = ColorSequence.new(config.color),
		sizeStart = 2.4,
		glow = 0.4,
	})
	task.delay(duration, function()
		if cloud.Parent then
			cloud:Destroy()
		end
	end)

	loopFor(duration, 0.30, function()
		if not model.Parent then
			return
		end
		local offset = Vector3.new(math.random(-radius, radius), 0, math.random(-radius, radius))
		local target = raycastDown(position + offset)
		local drop = Build.part({
			parent = model,
			name = "Drop",
			size = Vector3.new(1.6, 1.6, 1.6),
			position = target + Vector3.new(0, 55, 0),
			color = config.color,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			anchored = true,
		})
		drop.CanQuery = false
		task.spawn(function()
			local steps = 12
			for step = 1, steps do
				if not drop.Parent then
					return
				end
				drop.Position = target + Vector3.new(0, 55 * (1 - step / steps), 0)
				task.wait(0.01)
			end
			if drop.Parent then
				drop:Destroy()
			end
			for _, entry in ipairs(targetsNear(target, 9, ctx.player)) do
				damage(entry, config.damage * spec.power, ctx, nil, 0)
				if config.status == "freeze" then
					entry.player:SetAttribute("Slowed", true)
					task.delay(2, function()
						entry.player:SetAttribute("Slowed", nil)
					end)
				end
			end
		end)
	end)
	return true
end

-- 7. quake -----------------------------------------------------------------
function VERBS.quake(ctx, spec)
	local model = newModel(ctx, "_quake")
	local position = originOf(ctx.player)
	local color = colorOf(spec)

	for i = 1, math.max(3, spec.count) do
		task.delay(i * 0.3, function()
			if not model.Parent then
				return
			end
			local offset = Vector3.new(math.random(-28, 28), 0, math.random(-28, 28))
			local spot = raycastDown(position + offset)
			flash(model, spot, color, Vector3.new(10, 10, 10), 0.5)
			debris(model, spot, color, 12, 1.5)
			crater(spot, 8 + spec.radius * 0.4)
		end)
	end

	for _, entry in ipairs(targetsNear(position, 40, ctx.player)) do
		damage(entry, 18 * spec.power, ctx, Vector3.new(math.random(-1, 1), 1, math.random(-1, 1)), 60)
		entry.root.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), 0, math.random(-6, 6))
	end
	return true
end

-- 8. flood: water stijgt in het gebied -------------------------------------
function VERBS.flood(ctx, spec)
	local model = newModel(ctx, "_flood")
	local position = originOf(ctx.player)
	local ground = groundHeight(position)
	local radius = 34 + spec.radius
	local height = 26
	local color = colorOf(spec)

	-- badkuip: vier doorzichtige wanden zodat het water blijft staan
	for i = 1, 4 do
		local angle = math.rad((i - 1) * 90)
		local wall = Build.part({
			parent = model,
			name = "Dam" .. i,
			size = Vector3.new(3, height + 10, radius * 2),
			cframe = CFrame.new(position + Vector3.new(math.cos(angle), height / 2, math.sin(angle)) * radius)
				* CFrame.Angles(0, angle, 0),
			color = color,
			material = Enum.Material.Glass,
			anchored = true,
			transparency = 0.82,
			canCollide = true,
		})
		wall.CanQuery = false
		task.delay(spec.duration, function()
			if wall.Parent then
				wall:Destroy()
			end
		end)
	end

	local waterMin = Vector3.new(position.X - radius, ground + 1, position.Z - radius)
	local waterMax = Vector3.new(position.X + radius, ground + height, position.Z + radius)
	pcall(function()
		Workspace.Terrain:FillBlock(
			CFrame.new((waterMin + waterMax) / 2),
			waterMax - waterMin,
			Enum.Material.Water
		)
	end)
	task.delay(spec.duration, function()
		pcall(function()
			Workspace.Terrain:ClearRegion(waterMin, waterMax)
		end)
	end)

	-- spelers in het water worden opgetild/meegesleurd
	loopFor(spec.duration, 0.25, function()
		for _, entry in ipairs(targetsNear(position, radius, ctx.player, true)) do
			local root = entry.root
			if root.Position.Y < ground + height then
				local push = (root.Position - position)
				push = Vector3.new(push.X, 0, push.Z)
				if push.Magnitude > 0.1 then
					push = push.Unit * 10
				end
				root.AssemblyLinearVelocity = Vector3.new(push.X, 12, push.Z)
			end
		end
	end)
	return true
end

-- 9. summon: metgezel die je vijanden aanvalt ------------------------------
local SUMMON_STYLE = {
	dragon = { color = Color3.fromRGB(220, 90, 255), size = 4.5, speed = 40, damage = 24 },
	pet = { color = Color3.fromRGB(120, 230, 255), size = 2, speed = 34, damage = 12 },
	monster = { color = Color3.fromRGB(120, 220, 110), size = 3.5, speed = 30, damage = 20 },
	robot = { color = Color3.fromRGB(180, 200, 220), size = 3, speed = 32, damage = 18 },
	ghost = { color = Color3.fromRGB(210, 220, 255), size = 3, speed = 26, damage = 14 },
	undead = { color = Color3.fromRGB(140, 150, 120), size = 2.8, speed = 24, damage = 16 },
	nature = { color = Color3.fromRGB(110, 220, 120), size = 3.2, speed = 22, damage = 15 },
	alien = { color = Color3.fromRGB(160, 255, 180), size = 3, speed = 34, damage = 18 },
	fire = { color = Color3.fromRGB(255, 140, 60), size = 3, speed = 36, damage = 22 },
	wolf = { color = Color3.fromRGB(150, 150, 165), size = 2.4, speed = 42, damage = 16 },
}

function VERBS.summon(ctx, spec)
	local style = SUMMON_STYLE[spec.param or ""] or {
		color = colorOf(spec),
		size = 2.5 + spec.power,
		speed = 30,
		damage = 18,
	}
	local model = newModel(ctx, "_summon")
	local position = originOf(ctx.player)

	local body = Build.part({
		parent = model,
		name = "Lijf",
		size = Vector3.new(style.size, style.size, style.size * 1.4),
		position = position + Vector3.new(0, 6, -6),
		color = style.color,
		material = Enum.Material.Neon,
		anchored = true,
	})
	body.CanQuery = false
	local head = Build.part({
		parent = model,
		name = "Kop",
		size = Vector3.new(style.size * 0.8, style.size * 0.8, style.size * 0.8),
		position = body.Position + Vector3.new(0, style.size * 0.7, -style.size * 0.5),
		color = style.color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = true,
	})
	head.CanQuery = false
	local eyeLeft = Build.part({
		parent = model,
		name = "Oog",
		size = Vector3.new(0.35, 0.35, 0.35),
		position = head.Position + Vector3.new(-style.size * 0.2, 0.1, -style.size * 0.35),
		color = Color3.fromRGB(20, 20, 25),
		anchored = true,
		canCollide = false,
	})
	eyeLeft.CanQuery = false
	local eyeRight = eyeLeft:Clone()
	eyeRight.Position = head.Position + Vector3.new(style.size * 0.2, 0.1, -style.size * 0.35)
	eyeRight.Parent = model

	Build.label(head, string.format("«%s»", ctx.word.slug), style.color)
	Build.particles(body, {
		rate = 30,
		color = ColorSequence.new(style.color),
		sizeStart = 1,
		glow = 0.8,
	})

	model.PrimaryPart = body
	local deadline = os.clock() + spec.duration
	local nextHit = 0

	task.spawn(function()
		while os.clock() < deadline and model.Parent do
			local nearest, nearestDistance
			for _, entry in ipairs(targetsNear(body.Position, 140, ctx.player)) do
				if not nearestDistance or entry.distance < nearestDistance then
					nearest, nearestDistance = entry, entry.distance
				end
			end
			local targetPosition
			if nearest then
				targetPosition = nearest.root.Position
			else
				local root = rootOf(ctx.player)
				targetPosition = (root and root.Position or body.Position) + Vector3.new(0, 6, 0)
			end

			local current = body.Position
			local direction = (targetPosition - current)
			local distance = direction.Magnitude
			if distance > 3 then
				local step = math.min(style.speed * 0.08, distance)
				local newPosition = current + direction.Unit * step
				body.CFrame = CFrame.new(newPosition, targetPosition)
				head.Position = newPosition + Vector3.new(0, style.size * 0.7, 0)
				eyeLeft.Position = head.Position + Vector3.new(-style.size * 0.2, 0.1, -style.size * 0.5)
				eyeRight.Position = head.Position + Vector3.new(style.size * 0.2, 0.1, -style.size * 0.5)
			end

			if nearest and nearestDistance and nearestDistance < 8 and os.clock() > nextHit then
				nextHit = os.clock() + 0.9
				damage(nearest, style.damage * spec.power, ctx, nearest.root.Position - body.Position, 28)
				flash(model, nearest.root.Position, style.color, Vector3.new(5, 5, 5), 0.25)
			end
			task.wait(0.08)
		end
		if model.Parent then
			model:Destroy()
		end
	end)

	return true
end

-- 10. clone: kopieën van jezelf die ontploffen ------------------------------
function VERBS.clone(ctx, spec)
	local model = newModel(ctx, "_clone")
	local position, root = originOf(ctx.player)
	local character = ctx.player.Character
	local bodyColors = character and character:FindFirstChildOfClass("BodyColors")
	local skin = bodyColors and bodyColors.HeadColor3 or Color3.fromRGB(235, 210, 190)
	local shirt = bodyColors and bodyColors.TorsoColor3 or Color3.fromRGB(70, 90, 140)
	local count = math.max(2, math.min(4, spec.count))

	for i = 1, count do
		task.delay(i * 0.4, function()
			if not model.Parent then
				return
			end
			local offset = Vector3.new(math.random(-6, 6), 6, math.random(-6, 6))
			local spawnAt = position + offset
			local torso = Build.part({
				parent = model,
				name = "Kloon" .. i,
				size = Vector3.new(2, 2, 1),
				position = spawnAt,
				color = shirt,
				material = Enum.Material.SmoothPlastic,
				anchored = true,
			})
			torso.CanQuery = false
			local head = Build.part({
				parent = model,
				name = "KloonKop" .. i,
				size = Vector3.new(1.4, 1.4, 1.4),
				position = spawnAt + Vector3.new(0, 1.8, 0),
				color = skin,
				shape = Enum.PartType.Ball,
				anchored = true,
			})
			head.CanQuery = false
			Build.label(head, "KLOON", colorOf(spec))
			Build.particles(torso, {
				rate = 40,
				color = ColorSequence.new(colorOf(spec)),
				sizeStart = 1,
				glow = 0.8,
			})

			-- vliegt naar de dichtstbijzijnde vijand en ontploft
			local deadline = os.clock() + 8
			local exploded = false
			while os.clock() < deadline and model.Parent and not exploded do
				local nearest, nearestDistance
				for _, entry in ipairs(targetsNear(torso.Position, 200, ctx.player)) do
					if not nearestDistance or entry.distance < nearestDistance then
						nearest, nearestDistance = entry, entry.distance
					end
				end
				if not nearest then
					break
				end
				local direction = nearest.root.Position - torso.Position
				local distance = direction.Magnitude
				if distance < 7 then
					exploded = true
					flash(model, torso.Position, colorOf(spec), Vector3.new(14, 14, 14), 0.45)
					debris(model, torso.Position, colorOf(spec), 8, 1.2)
					for _, entry in ipairs(targetsNear(torso.Position, 13, ctx.player)) do
						damage(entry, 34 * spec.power, ctx, entry.root.Position - torso.Position, 50)
					end
					torso:Destroy()
					head:Destroy()
				else
					local step = math.min(distance, 40 * 0.06)
					local newPosition = torso.Position + direction.Unit * step
					torso.Position = newPosition
					head.Position = newPosition + Vector3.new(0, 1.8, 0)
				end
				task.wait(0.06)
			end
			if torso.Parent then
				torso:Destroy()
			end
			if head.Parent then
				head:Destroy()
			end
		end)
	end

	auraOn(ctx, colorOf(spec), 40, 1.2, 6)
	return true
end

-- 11. freeze: vijanden vast in ijs ----------------------------------------
function VERBS.freeze(ctx, spec)
	local model = newModel(ctx, "_freeze")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(190, 235, 255)
	local radius = 26 + spec.radius
	local duration = math.max(3, spec.duration * 0.6)

	for _, entry in ipairs(targetsNear(position, radius, ctx.player)) do
		if not safeZone(entry.character) then
			local ice = Build.part({
				parent = model,
				name = "Ijs",
				size = Vector3.new(6, 8, 6),
				position = entry.root.Position,
				color = color,
				material = Enum.Material.Ice,
				anchored = true,
				transparency = 0.3,
				canCollide = false,
			})
			ice.CanQuery = false
			Movement.freeze(entry.player, duration)
			damage(entry, 6 * spec.power, ctx, nil, 0)
			task.delay(duration, function()
				if ice.Parent then
					ice:Destroy()
				end
			end)
		end
	end

	ringPulse(model, position, color, radius * 2, 0.8)
	task.delay(duration + 1, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 12. plague ---------------------------------------------------------------
function VERBS.plague(ctx, spec)
	local model = newModel(ctx, "_plague")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(130, 230, 120)
	local radius = 22 + spec.radius

	local cloud = Build.part({
		parent = model,
		name = "Gifwolk",
		size = Vector3.new(radius, 14, radius),
		position = position + Vector3.new(0, 6, 0),
		color = color,
		material = Enum.Material.Neon,
		anchored = true,
		transparency = 0.6,
	})
	cloud.CanQuery = false
	cloud.CanCollide = false
	Build.particles(cloud, {
		rate = 100,
		color = ColorSequence.new(color),
		sizeStart = 2,
		glow = 0.8,
	})

	loopFor(spec.duration, 0.8, function()
		if not cloud.Parent then
			return
		end
		for _, entry in ipairs(targetsNear(cloud.Position, radius * 0.8, ctx.player)) do
			damage(entry, 9 * spec.power, ctx, nil, 0)
			entry.player:SetAttribute("Poisoned", true)
			task.delay(1.2, function()
				entry.player:SetAttribute("Poisoned", nil)
			end)
		end
	end)

	task.delay(spec.duration, function()
		if cloud.Parent then
			cloud:Destroy()
		end
	end)
	return true
end

-- 13. gravity: optillen en dan hard neerslaan -----------------------------
function VERBS.gravity(ctx, spec)
	local model = newModel(ctx, "_gravity")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(180, 130, 255)
	local radius = 36
	local liftTime = math.max(2.5, spec.duration * 0.65)

	local victims = {}
	for _, entry in ipairs(targetsNear(position, radius, ctx.player)) do
		if not safeZone(entry.character) then
			Movement.levitate(entry.player, liftTime + 0.2)
			victims[#victims + 1] = entry
		end
	end

	-- zuil van zwaartekracht
	local column = Build.part({
		parent = model,
		name = "Zuil",
		size = Vector3.new(radius, liftTime * 18, radius),
		position = position + Vector3.new(0, liftTime * 9, 0),
		color = color,
		material = Enum.Material.ForceField,
		transparency = 0.85,
		anchored = true,
		canCollide = false,
	})
	column.CanQuery = false
	ringPulse(model, position, color, radius * 2, 0.7)

	-- fase 1: omhoog zweven (met een beetje draai, geen rechte lift)
	loopFor(liftTime, 0.1, function()
		for _, entry in ipairs(victims) do
			if entry.root and entry.root.Parent then
				local drift = (entry.root.Position - position)
				drift = Vector3.new(-drift.Z, 0, drift.X)
				if drift.Magnitude > 0.1 then
					drift = drift.Unit * 6
				end
				entry.root.AssemblyLinearVelocity = drift + Vector3.new(0, 20, 0)
			end
		end
	end)

	-- fase 2: neerslaan
	task.delay(liftTime, function()
		for _, entry in ipairs(victims) do
			if entry.player.Parent then
				Movement.release(entry.player)
			end
			if entry.root and entry.root.Parent then
				entry.root.AssemblyLinearVelocity = Vector3.new(0, -140, 0)
			end
			if entry.humanoid and entry.humanoid.Parent then
				damage(entry, 28 * spec.power, ctx, nil, 0)
			end
		end
		local ground = raycastDown(position)
		flash(model, ground, color, Vector3.new(radius, 8, radius), 0.6)
		ringPulse(model, ground, color, radius * 2.4, 0.8)
		debris(model, ground, color, 14, 1.4)
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 14. pull: blackhole / void / tornado — échte aantrekkingskracht ---------
-- (eerder duwde dit je alleen maar omhoog; nu word je naar het gat gezogen,
--  rondjes gedraaid, en je krijgt schade als je te dichtbij komt)
local PULL_STYLE = {
	blackhole = { color = Color3.fromRGB(150, 110, 255), lift = 4, inward = 1.0, swirl = 16, crush = 10, radius = 110 },
	void = { color = Color3.fromRGB(120, 90, 230), lift = 3, inward = 0.9, swirl = 26, crush = 8, radius = 100 },
	tornado = { color = Color3.fromRGB(160, 205, 255), lift = 38, inward = 0.5, swirl = 70, crush = 5, radius = 90 },
	pull = { color = Color3.fromRGB(150, 120, 255), lift = 6, inward = 0.9, swirl = 20, crush = 7, radius = 90 },
}

--- NPC-modellen met een Humanoid (test-NPC's) in de buurt.
local function mobsNear(center, radius)
	local out = {}
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("Model") and child:GetAttribute("IsTestNpc") then
			local humanoid = child:FindFirstChildOfClass("Humanoid")
			local root = child.PrimaryPart or child:FindFirstChild("HumanoidRootPart")
			if humanoid and root and humanoid.Health > 0 then
				local distance = (root.Position - center).Magnitude
				if distance <= radius then
					out[#out + 1] = { model = child, humanoid = humanoid, root = root, distance = distance }
				end
			end
		end
	end
	return out
end

function VERBS.pull(ctx, spec)
	local style = PULL_STYLE[spec.param or ""] or PULL_STYLE.pull
	local model = newModel(ctx, "_pull")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = style.color
	local center = raycastDown(position + look * 26) + Vector3.new(0, 12, 0)
	local radius = style.radius

	-- de singulariteit
	local hole = Build.part({
		parent = model,
		name = "Kern",
		size = Vector3.new(14, 14, 14),
		position = center,
		color = Color3.fromRGB(12, 8, 26),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = true,
	})
	hole.CanQuery = false
	hole.CanCollide = false
	Build.particles(hole, {
		rate = 180,
		color = ColorSequence.new(color),
		sizeStart = 2,
		glow = 1,
	})

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 60
	light.Brightness = 3
	light.Parent = hole

	-- ringen / slurf die meedraaien
	local rings = {}
	for i = 1, 3 do
		local ring = Build.part({
			parent = model,
			name = "Ring" .. i,
			size = Vector3.new(26 + i * 14, 1.2, 26 + i * 14),
			position = center,
			color = color,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Cylinder,
			transparency = 0.55,
			anchored = true,
			canCollide = false,
		})
		ring.CanQuery = false
		ring.Orientation = Vector3.new(0, 0, 90)
		rings[#rings + 1] = ring
	end

	local duration = spec.duration

	-- de trek zelf
	loopFor(duration, 0.08, function()
		if not model.Parent then
			return
		end
		-- ringen draaien
		for index, ring in ipairs(rings) do
			if ring.Parent then
				ring.CFrame = CFrame.new(center)
					* CFrame.Angles(0, os.clock() * (2 + index), 0)
					* CFrame.Angles(0, 0, math.rad(90))
			end
		end

		local function applyForce(rootPart)
			local offset = center - rootPart.Position
			local distance = math.max(offset.Magnitude, 2)
			if distance > radius then
				return
			end
			local direction = offset.Unit
			-- hoe dichterbij, hoe harder naar binnen
			local strength = math.clamp(2600 / distance, 10, 160) * style.inward
			local tangential = Vector3.new(-direction.Z, 0, direction.X) * style.swirl
			local lift = style.lift * math.clamp(40 / distance, 0.25, 1)
			rootPart.AssemblyLinearVelocity = direction * strength + tangential + Vector3.new(0, lift, 0)
		end

		for _, entry in ipairs(targetsNear(center, radius, ctx.player)) do
			if not safeZone(entry.character) then
				-- PlatformStand via Movement, zodat de watchdog het ook weer netjes
				-- terugzet als het effect voorbij is.
				Movement.levitate(entry.player, 0.6)
				applyForce(entry.root)
			end
		end
		for _, mob in ipairs(mobsNear(center, radius)) do
			applyForce(mob.root)
		end
	end)

	-- schade terwijl je in het gat hangt
	loopFor(duration, 0.4, function()
		for _, entry in ipairs(targetsNear(center, radius * 0.7, ctx.player)) do
			local falloff = 1 - (entry.distance / (radius * 0.7)) * 0.5
			damage(entry, style.crush * spec.power * falloff, ctx, center - entry.root.Position, 0)
			flash(model, entry.root.Position, color, Vector3.new(4, 4, 4), 0.2)
		end
		for _, mob in ipairs(mobsNear(center, radius * 0.7)) do
			mob.humanoid:TakeDamage(style.crush * spec.power)
			flash(model, mob.root.Position, color, Vector3.new(4, 4, 4), 0.2)
		end
	end)

	-- einde: implosie
	task.delay(duration, function()
		flash(model, center, color, Vector3.new(60, 60, 60), 0.7)
		ringPulse(model, center, color, radius * 1.4, 0.9)
		for _, entry in ipairs(targetsNear(center, radius * 0.5, ctx.player)) do
			damage(entry, 55 * spec.power, ctx, center - entry.root.Position, 70)
			pcall(function()
				if entry.humanoid and entry.humanoid.Parent then
					entry.humanoid.PlatformStand = false
				end
			end)
		end
		for _, mob in ipairs(mobsNear(center, radius * 0.5)) do
			mob.humanoid:TakeDamage(55 * spec.power)
		end
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 15. time: alles behalve jij gaat traag ------------------------------------
function VERBS.time(ctx, spec)
	local model = newModel(ctx, "_time")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(255, 225, 90)

	for _, entry in ipairs(targetsNear(position, 90, ctx.player)) do
		if not safeZone(entry.character) then
			-- SlowScale wordt door de client toegepast bovenop de normale
			-- snelheid; de server zet hem na de duur vanzelf terug.
			Movement.slow(entry.player, 0.3, spec.duration)
		end
	end

	local clockFace = Build.part({
		parent = model,
		name = "Klok",
		size = Vector3.new(30, 30, 1),
		position = position + Vector3.new(0, 14, 0),
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Cylinder,
		anchored = true,
		transparency = 0.55,
	})
	clockFace.CanQuery = false
	clockFace.CanCollide = false
	clockFace.Orientation = Vector3.new(0, 0, 90)
	ringPulse(model, position, color, 80, 1)

	task.delay(spec.duration, function()
		for _, entry in ipairs(targetsNear(position, 120, ctx.player, true)) do
			if entry.player.Parent then
				Movement.refresh(entry.player)
			end
		end
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 16. mind: vijanden markeren ----------------------------------------------
function VERBS.mind(ctx, spec)
	local model = newModel(ctx, "_mind")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(90, 170, 255)

	local marked = 0
	for _, entry in ipairs(targetsNear(position, 200, ctx.player)) do
		marked = marked + 1
		local highlight = Instance.new("Highlight")
		highlight.Name = "MindMark"
		highlight.Adornee = entry.character
		highlight.FillColor = color
		highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
		highlight.FillTransparency = 0.7
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Parent = entry.character
		entry.player:SetAttribute("Marked", true)
		task.delay(spec.duration, function()
			entry.player:SetAttribute("Marked", nil)
			if highlight.Parent then
				highlight:Destroy()
			end
		end)
	end

	ringPulse(model, position, color, 120, 0.8)
	task.delay(2, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 17. invisible ------------------------------------------------------------
function VERBS.invisible(ctx, spec)
	local character = ctx.player.Character
	if not character then
		return false
	end
	local stored = {}
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			stored[part] = part.Transparency
			part.Transparency = 0.92
		end
	end
	ctx.player:SetAttribute("Invisible", true)
	local model = newModel(ctx, "_smoke")
	local position = originOf(ctx.player)
	debris(model, position, Color3.fromRGB(220, 230, 245), 10, 0.6)

	task.delay(spec.duration, function()
		ctx.player:SetAttribute("Invisible", nil)
		for part, transparency in pairs(stored) do
			if part.Parent then
				part.Transparency = transparency
			end
		end
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 18. buff -----------------------------------------------------------------
local BUFF_ATTR = {
	speed = { "BuffSpeed", 1.6 },
	damage = { "BuffDamage", 1.9 },
	defense = { "BuffDefense", 2.2 },
	heal = { "BuffRegen", 4 },
	jump = { "BuffSpeed", 1.25 },
	luck = { "BuffLuck", 2 },
}

function VERBS.buff(ctx, spec)
	local param = spec.param or "speed"
	local player = ctx.player
	local color = colorOf(spec)
	local duration = spec.duration

	local attribute = BUFF_ATTR[param]
	if attribute then
		local previous = player:GetAttribute(attribute[1]) or 1
		player:SetAttribute(attribute[1], attribute[2] * spec.power)
		task.delay(duration, function()
			player:SetAttribute(attribute[1], previous)
		end)
	end
	if param == "jump" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.UseJumpPower = true
			humanoid.JumpPower = 110
			task.delay(duration, function()
				if humanoid and humanoid.Parent then
					humanoid.JumpPower = 50
				end
			end)
		end
	end

	player:SetAttribute("BuffElement", param)
	task.delay(duration, function()
		player:SetAttribute("BuffElement", nil)
	end)
	auraOn(ctx, color, 40, duration, 7 + spec.power)
	local model = newModel(ctx, "_buff")
	flash(model, originOf(player) + Vector3.new(0, 2, 0), color, Vector3.new(8, 8, 8), 0.5)
	task.delay(duration, function()
		if model.Parent then
			model:Destroy()
		end
	end)

	-- element-buffs prikken ook vijanden in de buurt
	local offensive = {
		fire = 12, ice = 8, lightning = 14, shadow = 10, light = 8, nature = 8,
		cosmic = 16, tech = 10, sonic = 9, water = 7, air = 6, god = 20,
	}
	if offensive[param] then
		loopFor(duration, 1.4, function()
			local position = originOf(player)
			for _, entry in ipairs(targetsNear(position, 26, player)) do
				damage(entry, offensive[param] * spec.power, ctx, nil, 0)
				flash(ctx.folder, entry.root.Position, color, Vector3.new(4, 4, 4), 0.25)
			end
		end)
	end
	return true
end

-- 19. blink ----------------------------------------------------------------
function VERBS.blink(ctx, spec)
	local model = newModel(ctx, "_blink")
	local position, root = originOf(ctx.player)
	if not root then
		return false
	end
	local look = forwardOf(root)
	local distance = 55 + spec.radius
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ctx.player.Character, ctx.folder }
	local hit = Workspace:Raycast(position, look * distance, params)
	local destination = hit and (hit.Position - look * 4) or (position + look * distance)

	-- sporen
	for i = 1, 6 do
		local ghost = Build.part({
			parent = model,
			name = "Spoor" .. i,
			size = Vector3.new(2, 3, 1),
			position = position:Lerp(destination, i / 7),
			color = colorOf(spec),
			material = Enum.Material.Neon,
			anchored = true,
			transparency = 0.5,
		})
		ghost.CanQuery = false
		fadeAndDestroy(ghost, 0.5)
	end

	root.CFrame = CFrame.new(destination + Vector3.new(0, 4, 0), destination + Vector3.new(0, 4, 0) + look)
	for _, entry in ipairs(targetsNear(destination, 10, ctx.player)) do
		damage(entry, 10 * spec.power, ctx, entry.root.Position - destination, 25)
	end
	task.delay(1.2, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 20. flight ---------------------------------------------------------------
function VERBS.flight(ctx, spec)
	local player = ctx.player
	player:SetAttribute("Flying", true)
	player:SetAttribute("AirSpeedMultiplier", Config.Movement.airSpeedMultiplier)
	player:SetAttribute("InfiniteJump", true)

	local model = newModel(ctx, "_vleugels")
	local root = rootOf(player)
	if root then
		for side = -1, 1, 2 do
			local wing = Build.part({
				parent = model,
				name = "Vleugel",
				size = Vector3.new(8, 0.4, 4),
				cframe = root.CFrame * CFrame.new(side * 4, 1.5, 2) * CFrame.Angles(0, math.rad(side * 25), math.rad(-side * 14)),
				color = colorOf(spec),
				material = Enum.Material.Neon,
				transparency = 0.35,
				anchored = false,
				massless = true,
				canCollide = false,
			})
			wing.CanQuery = false
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = wing
			weld.Parent = wing
			Build.particles(wing, {
				rate = 30,
				color = ColorSequence.new(colorOf(spec)),
				sizeStart = 1,
				glow = 1,
			})
		end
	end

	task.delay(spec.duration, function()
		if player.Parent and not player:GetAttribute("FlyPermanent") then
			player:SetAttribute("Flying", nil)
		end
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 21. heal -----------------------------------------------------------------
function VERBS.heal(ctx, spec)
	local model = newModel(ctx, "_heal")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(110, 230, 130)

	local function healEntry(entry, amount)
		if entry.humanoid and entry.humanoid.Health > 0 then
			entry.humanoid.Health = math.min(entry.humanoid.MaxHealth, entry.humanoid.Health + amount)
			flash(model, entry.root.Position + Vector3.new(0, 2, 0), color, Vector3.new(5, 5, 5), 0.4)
		end
	end

	local selfRoot = rootOf(ctx.player)
	local selfHumanoid = ctx.player.Character and ctx.player.Character:FindFirstChildOfClass("Humanoid")
	if selfHumanoid and selfRoot then
		selfHumanoid.Health = math.min(selfHumanoid.MaxHealth, selfHumanoid.Health + 45 * spec.power)
		flash(model, selfRoot.Position + Vector3.new(0, 2, 0), color, Vector3.new(6, 6, 6), 0.4)
	end
	for _, entry in ipairs(targetsNear(position, 26, ctx.player, true)) do
		healEntry(entry, 30 * spec.power)
	end
	ringPulse(model, position, color, 40, 0.7)

	loopFor(spec.duration, 1, function()
		if not model.Parent then
			return
		end
		for _, entry in ipairs(targetsNear(position, 26, ctx.player, true)) do
			healEntry(entry, 4 * spec.power)
		end
	end)

	task.delay(spec.duration, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 22. loot: munten/schatten om op te pakken --------------------------------
function VERBS.loot(ctx, spec)
	local model = newModel(ctx, "_loot")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(255, 205, 90)
	local count = math.max(4, spec.count + 2)

	for i = 1, count do
		task.delay(i * 0.1, function()
			if not model.Parent then
				return
			end
			local dropAt = position + Vector3.new(math.random(-10, 10), 8, math.random(-10, 10))
			local coin = Build.part({
				parent = model,
				name = "Buit" .. i,
				size = Vector3.new(1.8, 1.8, 0.4),
				position = dropAt,
				color = color,
				material = Enum.Material.Neon,
				shape = Enum.PartType.Cylinder,
				anchored = false,
				canCollide = false,
				canTouch = true,
			})
			coin.CanQuery = false
			coin.Orientation = Vector3.new(0, 0, 90)
			coin.AssemblyAngularVelocity = Vector3.new(0, 12, 0)

			local taken = false
			coin.Touched:Connect(function(hit)
				if taken then
					return
				end
				local character = hit:FindFirstAncestorOfClass("Model")
				local player = character and Players:GetPlayerFromCharacter(character)
				if not player then
					return
				end
				taken = true
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + 15)
				end
				player:SetAttribute("Currency", (player:GetAttribute("Currency") or 0) + 1)
				flash(model, coin.Position, color, Vector3.new(4, 4, 4), 0.3)
				coin:Destroy()
			end)
			task.delay(45, function()
				if coin.Parent then
					coin:Destroy()
				end
			end)
		end)
	end

	task.delay(50, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 23. soundwave ------------------------------------------------------------
function VERBS.soundwave(ctx, spec)
	local model = newModel(ctx, "_sound")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(255, 140, 210)
	local radius = 40

	for i = 1, 3 do
		task.delay(i * 0.12, function()
			if model.Parent then
				ringPulse(model, position, color, radius * (1 + i * 0.3), 0.5)
			end
		end)
	end

	for _, entry in ipairs(targetsNear(position, radius, ctx.player)) do
		local direction = entry.root.Position - position
		damage(entry, 12 * spec.power, ctx, direction, 55)
		if not safeZone(entry.character) then
			Movement.levitate(entry.player, 1.1)
		end
	end

	task.delay(2, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 24. lightshow ------------------------------------------------------------
function VERBS.lightshow(ctx, spec)
	local model = newModel(ctx, "_show")
	local position = originOf(ctx.player)

	for i = 1, 6 do
		task.delay(i * 0.35, function()
			if not model.Parent then
				return
			end
			local color = Color3.fromHSV(((i * 0.13) + spec.seed) % 1, 0.75, 1)
			local start = position + Vector3.new(math.random(-14, 14), 2, math.random(-14, 14))
			local rocket = Build.part({
				parent = model,
				name = "Vuurpijl" .. i,
				size = Vector3.new(1, 1, 4),
				position = start,
				color = color,
				material = Enum.Material.Neon,
				anchored = true,
			})
			rocket.CanQuery = false
			Build.particles(rocket, {
				rate = 80,
				color = ColorSequence.new(color),
				sizeStart = 0.8,
				glow = 1,
			})
			for step = 1, 12 do
				if not rocket.Parent then
					return
				end
				rocket.Position = start + Vector3.new(0, step * 4, 0)
				task.wait(0.02)
			end
			local burst = flash(model, rocket.Position, color, Vector3.new(12, 12, 12), 0.6)
			if burst then
				burst.Material = Enum.Material.Neon
			end
			debris(model, rocket.Position, color, 12, 2)
			rocket:Destroy()
		end)
	end

	task.delay(9, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 25. sport: stuiterende bal ----------------------------------------------
function VERBS.sport(ctx, spec)
	local model = newModel(ctx, "_sport")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = Color3.fromRGB(250, 250, 250)

	local ball = Build.part({
		parent = model,
		name = "Bal",
		size = Vector3.new(3.2, 3.2, 3.2),
		position = position + look * 4 + Vector3.new(0, 2, 0),
		color = color,
		material = Enum.Material.SmoothPlastic,
		shape = Enum.PartType.Ball,
		anchored = false,
		canCollide = true,
		canTouch = true,
	})
	ball.CustomPhysicalProperties = PhysicalProperties.new(0.6, 0.25, 0.95, 1, 1)
	ball.AssemblyLinearVelocity = look * (50 + spec.power * 20) + Vector3.new(0, 12, 0)

	local nextHit = 0
	ball.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player and player ~= ctx.player and humanoid and os.clock() > nextHit then
			nextHit = os.clock() + 0.5
			if not character:GetAttribute("InSafeZone") then
				humanoid:TakeDamage(9 * spec.power)
			end
			local velocity = ball.AssemblyLinearVelocity
			ball.AssemblyLinearVelocity = Vector3.new(-velocity.X * 0.8, math.abs(velocity.Y) + 20, -velocity.Z * 0.8)
		end
	end)

	task.delay(60, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 26. mutate --------------------------------------------------------------
function VERBS.mutate(ctx, spec)
	local model = newModel(ctx, "_mutate")
	local character = ctx.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local position = originOf(ctx.player)
	local color = colorOf(spec)

	if humanoid then
		local old = { humanoid.BodyHeightScale }
		pcall(function()
			humanoid.BodyHeightScale = 1.35
			humanoid.BodyWidthScale = 1.25
			humanoid.BodyDepthScale = 1.25
			humanoid.HeadScale = 1.15
		end)
		task.delay(spec.duration, function()
			pcall(function()
				if humanoid.Parent then
					humanoid.BodyHeightScale = old[1] or 1
					humanoid.BodyWidthScale = 1
					humanoid.BodyDepthScale = 1
					humanoid.HeadScale = 1
				end
			end)
		end)
	end

	timedAttribute(ctx.player, "BuffDamage", 1.8 * spec.power, spec.duration, 1)
	timedAttribute(ctx.player, "BuffDefense", 1.6, spec.duration, 1)
	auraOn(ctx, color, 60, spec.duration, 9)
	flash(model, position, color, Vector3.new(14, 14, 14), 0.6)
	ringPulse(model, position, color, 40, 0.8)

	task.delay(spec.duration + 1, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 27. elementburst --------------------------------------------------------
function VERBS.elementburst(ctx, spec)
	local model = newModel(ctx, "_element")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local spot = raycastDown(position + look * 18)

	flash(model, spot, color, Vector3.new(18, 18, 18), 0.6)
	ringPulse(model, spot, color, 45, 0.7)
	debris(model, spot, color, 10, 1.3)

	for _, entry in ipairs(targetsNear(spot, 20, ctx.player)) do
		damage(entry, 30 * spec.power, ctx, entry.root.Position - spot, 45)
		entry.player:SetAttribute("Slowed", true)
		task.delay(2, function()
			entry.player:SetAttribute("Slowed", nil)
		end)
	end
	return true
end

-- 28. supernova -----------------------------------------------------------
function VERBS.supernova(ctx, spec)
	local model = newModel(ctx, "_nova")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(255, 255, 255)
	local radius = 90

	flash(model, position, color, Vector3.new(radius, radius, radius), 1)
	ringPulse(model, position, color, radius * 2, 1)
	debris(model, position, Color3.fromRGB(255, 210, 150), 26, 2.2)
	crater(position, 26)
	pcall(function()
		Workspace.Terrain:FillBall(position + Vector3.new(0, 3, 0), 18, Enum.Material.CrackedLava)
	end)

	for _, entry in ipairs(targetsNear(position, radius, ctx.player)) do
		damage(entry, 85 * spec.power, ctx, entry.root.Position - position, 90)
		if not safeZone(entry.character) then
			Movement.slow(entry.player, 0.45, 4)
			Movement.levitate(entry.player, 4)
		end
	end

	task.delay(6, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 29. dispel: vijandelijke effecten uit ------------------------------------
function VERBS.dispel(ctx, spec)
	local model = newModel(ctx, "_dispel")
	local position = originOf(ctx.player)
	local color = Color3.fromRGB(210, 215, 225)

	for _, entry in ipairs(targetsNear(position, 60, ctx.player)) do
		local player = entry.player
		for _, name in ipairs({ "BuffSpeed", "BuffDamage", "BuffDefense", "BuffRegen", "BuffElement" }) do
			player:SetAttribute(name, nil)
		end
		player:SetAttribute("Poisoned", nil)
		player:SetAttribute("Marked", nil)
		-- alle status-effecten (bevriezen, zweven, vertraging) in één keer weg
		Movement.release(player)
		Movement.refresh(player)
		-- hun visuele effecten opruimen
		for _, effect in ipairs(ctx.folder:GetChildren()) do
			if effect:GetAttribute("Owner") == player.Name then
				effect:Destroy()
			end
		end
		flash(model, entry.root.Position, color, Vector3.new(6, 6, 6), 0.35)
	end

	ringPulse(model, position, color, 110, 0.9)
	task.delay(2, function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 30. prop: het voorwerp zelf gooien (frutsels, meubels, gereedschap) -----
function VERBS.prop(ctx, spec)
	local model = newModel(ctx, "_prop")
	local position, root = originOf(ctx.player)
	local look = forwardOf(root)
	local color = colorOf(spec)
	local size = 2 + spec.power * 1.6

	local prop = Build.part({
		parent = model,
		name = "Voorwerp",
		size = Vector3.new(size, size * (0.8 + spec.seed * 0.8), size),
		position = position + look * 4 + Vector3.new(0, 2, 0),
		color = color,
		material = Enum.Material.Wood,
		anchored = false,
		canCollide = true,
		canTouch = true,
	})
	prop.CanQuery = false
	prop.CustomPhysicalProperties = PhysicalProperties.new(0.8, 0.4, 0.35, 1, 0.6)
	prop.AssemblyLinearVelocity = look * (55 + spec.power * 15) + Vector3.new(0, 10, 0)
	prop.AssemblyAngularVelocity = Vector3.new(math.random(-6, 6), math.random(-6, 6), math.random(-6, 6))
	Build.label(prop, string.format("«%s»", ctx.word.slug), color)
	Build.particles(prop, {
		rate = 24,
		color = ColorSequence.new(color),
		sizeStart = 0.8,
		glow = 0.5,
	})

	local nextHit = 0
	prop.Touched:Connect(function(hit)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if player and player ~= ctx.player and humanoid and os.clock() > nextHit then
			nextHit = os.clock() + 0.6
			if not character:GetAttribute("InSafeZone") then
				humanoid:TakeDamage(16 * spec.power)
			end
			local velocity = prop.AssemblyLinearVelocity
			prop.AssemblyLinearVelocity = Vector3.new(-velocity.X * 0.5, 26, -velocity.Z * 0.5)
			flash(model, prop.Position, color, Vector3.new(6, 6, 6), 0.3)
		end
	end)

	task.delay(math.max(10, spec.duration), function()
		if model.Parent then
			model:Destroy()
		end
	end)
	return true
end

-- 31. doorgeef-verbs naar de bestaande handlers ---------------------------
local function delegate(ctx, kind, param)
	local handler = Effects.handlers[kind]
	if not handler then
		return false
	end
	local word = {}
	for key, value in pairs(ctx.word) do
		word[key] = value
	end
	word.kind = param or kind
	local subCtx = {}
	for key, value in pairs(ctx) do
		subCtx[key] = value
	end
	subCtx.word = word
	return handler.spawn(subCtx)
end

function VERBS.vehicle(ctx, spec)
	return delegate(ctx, "vehicle", spec.param or "car")
end

function VERBS.aircraft(ctx, spec)
	return delegate(ctx, "aircraft", spec.param or "plane")
end

function VERBS.build(ctx, spec)
	return delegate(ctx, "structure")
end

function VERBS.device(ctx, spec)
	return delegate(ctx, "trap", spec.param or "trap")
end

function VERBS.weapon_tool(ctx, spec)
	return delegate(ctx, "weapon", "blade")
end

-- === dispatcher ===========================================================
function Verb.spawn(ctx)
	local spec = ctx.verbSpec
	if not spec then
		return false
	end
	local executor = VERBS[spec.verb]
	if not executor then
		warn("[Verb] onbekende verb: " .. tostring(spec.verb))
		return false
	end
	local before = {}
	for _, child in ipairs(ctx.folder:GetChildren()) do
		before[child] = true
	end

	local ok, result = pcall(executor, ctx, spec)
	if not ok then
		warn(string.format("[Verb] %s mislukt: %s", tostring(spec.verb), tostring(result)))
		return false
	end

	-- Vangnet: visuele modellen die de verb zelf niet opruimt, verdwijnen na
	-- de duur van het woord. Zo loopt Workspace.Effects niet vol.
	if result == true then
		local keep = (spec.duration or 10) + 5
		for _, child in ipairs(ctx.folder:GetChildren()) do
			if not before[child] and child:IsA("Model") and child:GetAttribute("Verb") == spec.verb then
				task.delay(keep, function()
					if child.Parent then
						child:Destroy()
					end
				end)
			end
		end
	end
	return result
end

Verb.VERBS = VERBS
Effects.register("verb", Verb)
return Verb
