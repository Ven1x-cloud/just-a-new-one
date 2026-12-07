--[[
	Npc.lua  —  Test-NPC's met een eigen woordenschat en een echte attack-bot

	Wat er eerst mis was:
	  • de rig had geen echte joints, alleen welds → de Humanoid kon niet lopen
	    en de NPC hing/lag in de lucht in plaats van op de grond
	  • de NPC alleen bewoog als je al bijna tegen hem aan stond
	  • aanvallen deden niets omdat hij nooit in bereik kwam

	Nu:
	  • echte R6-rig met Motor6D-gewrichten (zoals een speler) → zwaartekracht,
	    lopen en springen werken; armen en benen zwaaien mee tijdens het lopen
	  • de NPC ziet je vanaf `Config.Testing.npcAggroRange` en komt op je af,
	    rent sneller als hij ver weg is, springt over obstakels
	  • binnen `npcAttackRange` slaat hij met `npcDamage` (cooldown per NPC)
	  • hij kent een paar random woorden (boven zijn hoofd) en cast ze soms
	  • automatische spawning rond spelers (Config.Testing.autoSpawnNpcs)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local WordDatabase = require(ReplicatedStorage.shared.WordDatabase)
local Remotes = require(ReplicatedStorage.shared.Remotes)

local Npc = {}

local T = Config.Testing
local active = {}

local RNG = Random.new()

-- === hulpjes ===============================================================

local function makePart(parent, name, size, color, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.Parent = parent
	if shape then
		part.Shape = shape
	end
	return part
end

local function makeJoint(name, part0, part1, c0, c1)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = part0
	return motor
end

local function pickWords(count)
	local words = {}
	local rows = WordDatabase.ROWS
	for _ = 1, count do
		local row = rows[RNG:NextInteger(1, #rows)]
		if row and row[1] then
			words[#words + 1] = row[1]
		end
	end
	return words
end

local function groundBelow(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {}
	for _, name in ipairs({ "Effects", "Chunks" }) do
		local found = Workspace:FindFirstChild(name)
		if found then
			ignore[#ignore + 1] = found
		end
	end
	-- spelers en andere NPC's zijn ook geen grond
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			ignore[#ignore + 1] = child
		end
	end
	params.FilterDescendantsInstances = ignore

	-- Bladeren/takken/stammen zijn geen grond: daar zakken we doorheen.
	local origin = position + Vector3.new(0, 260, 0)
	for _ = 1, 5 do
		local hit = Workspace:Raycast(origin, Vector3.new(0, -520, 0), params)
		if not hit then
			break
		end
		local instance = hit.Instance
		local name = instance and instance.Name or ""
		local passing = name == "Stam" or name == "Tak" or name == "Blad" or name == "Gras" or name == "ZandWind"
		if passing then
			origin = hit.Position - Vector3.new(0, 0.5, 0)
		else
			return hit.Position
		end
	end
	return position
end

-- === de rig ===============================================================

local function buildRig(name, position, words)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("IsTestNpc", true)

	local function part(partName, size, color, offset, shape)
		local instance = makePart(model, partName, size, color, shape)
		instance.CFrame = CFrame.new(position + offset)
		return instance
	end

	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Color3.fromRGB(255, 255, 255), Vector3.zero)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false

	local torso = part("Torso", Vector3.new(2, 2, 1), Color3.fromRGB(66, 78, 110), Vector3.zero)
	torso.CanCollide = true
	torso.Material = Enum.Material.SmoothPlastic

	local head = part("Head", Vector3.new(2, 1, 1), Color3.fromRGB(236, 213, 190), Vector3.new(0, 1.5, 0))
	local leftArm = part("Left Arm", Vector3.new(1, 2, 1), Color3.fromRGB(236, 213, 190), Vector3.new(-1.5, 0, 0))
	local rightArm = part("Right Arm", Vector3.new(1, 2, 1), Color3.fromRGB(236, 213, 190), Vector3.new(1.5, 0, 0))
	local leftLeg = part("Left Leg", Vector3.new(1, 2, 1), Color3.fromRGB(44, 52, 72), Vector3.new(-0.5, -2, 0))
	local rightLeg = part("Right Leg", Vector3.new(1, 2, 1), Color3.fromRGB(44, 52, 72), Vector3.new(0.5, -2, 0))
	-- Benen botsen wél (zoals bij een echte R6-speler), anders kan de Humanoid
	-- op oneffen terrain door de grond zakken. Onderling botsen ze niet, want
	-- ze zitten met een Motor6D aan de torso vast.
	for _, leg in ipairs({ leftLeg, rightLeg }) do
		leg.CanCollide = true
		leg.CanTouch = false
	end

	makeJoint("RootJoint", root, torso, CFrame.new(), CFrame.new())
	makeJoint("Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.5, 0))
	local leftShoulder = makeJoint("Left Shoulder", torso, leftArm, CFrame.new(-1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	local rightShoulder = makeJoint("Right Shoulder", torso, rightArm, CFrame.new(1.5, 0.5, 0), CFrame.new(0, 0.5, 0))
	local leftHip = makeJoint("Left Hip", torso, leftLeg, CFrame.new(-0.5, -1, 0), CFrame.new(0, 1, 0))
	local rightHip = makeJoint("Right Hip", torso, rightLeg, CFrame.new(0.5, -1, 0), CFrame.new(0, 1, 0))

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	humanoid.DisplayName = name
	humanoid.MaxHealth = T.npcHealth
	humanoid.Health = T.npcHealth
	humanoid.WalkSpeed = T.npcWalkSpeed
	humanoid.JumpPower = 55
	humanoid.UseJumpPower = true
	humanoid.HipHeight = 2
	humanoid.MaxSlopeAngle = 80
	humanoid.BreakJointsOnDeath = false
	humanoid.Parent = model

	model.PrimaryPart = root
	model.Parent = Workspace

	-- woorden boven het hoofd
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NpcWords"
	billboard.Size = UDim2.fromOffset(240, 46)
	billboard.StudsOffset = Vector3.new(0, 2.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	billboard.Parent = head

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(240, 243, 248)
	label.BackgroundTransparency = 0.15
	label.Font = Config.UI.fontBold
	label.TextSize = 12
	label.TextColor3 = Config.UI.ink
	label.TextWrapped = true
	label.Text = table.concat(words, "  ·  ")
	label.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Thickness = 1.5
	stroke.Parent = label

	return model, {
		humanoid = humanoid,
		root = root,
		torso = torso,
		head = head,
		leftShoulder = leftShoulder,
		rightShoulder = rightShoulder,
		leftHip = leftHip,
		rightHip = rightHip,
	}
end

-- === effecten =============================================================

local function burst(position, color, size)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(size or 3, size or 3, size or 3)
	ball.Position = position
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.Material = Enum.Material.Neon
	ball.Color = color
	ball.Parent = Workspace
	task.delay(0.18, function()
		ball:Destroy()
	end)
end

local function nearestPlayer(fromPosition, range)
	local bestPlayer, bestRoot, bestDistance = nil, nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and root and humanoid.Health > 0 then
			local distance = (root.Position - fromPosition).Magnitude
			if distance <= range and distance < bestDistance then
				bestPlayer, bestRoot, bestDistance = player, root, distance
			end
		end
	end
	return bestPlayer, bestRoot, bestDistance
end

-- === spawnen ==============================================================

local function removeOldest()
	local entry = table.remove(active, 1)
	if entry and entry.model then
		entry.model:Destroy()
	end
end

function Npc.spawn(position, name, options)
	options = options or {}
	local mobs = 0
	for _, entry in ipairs(active) do
		if entry.auto then
			mobs = mobs + 1
		end
	end
	if #active >= (T.maxNpcs or 6) or (options.auto and mobs >= (T.autoSpawnMax or 5)) then
		removeOldest()
	end

	local words = pickWords(T.npcWords or 3)
	local npcName = name or ("TestNPC_" .. RNG:NextInteger(100, 999))
	local ground = groundBelow(position)
	local spawnAt = ground + Vector3.new(0, 4, 0)
	local model, rig = buildRig(npcName, spawnAt, words)

	local entry = {
		model = model,
		humanoid = rig.humanoid,
		root = rig.root,
		rig = rig,
		words = words,
		bornAt = os.clock(),
		nextAttack = 0,
		nextCast = os.clock() + RNG:NextNumber(5, 8),
		lastPosition = spawnAt,
		stuckFor = 0,
		auto = options.auto and true or false,
		targetName = nil,
	}
	table.insert(active, entry)

	rig.humanoid.Died:Connect(function()
		task.delay(1.5, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	print(string.format("[Npc] %s gespawnd met woorden: %s", npcName, table.concat(words, ", ")))
	return entry
end

--- Spawnt een NPC een stukje voor de speler (knop "NPC +").
function Npc.spawnForPlayer(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position or Vector3.new(0, 20, 0)
	local look = root and root.CFrame.LookVector or Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(0, 0, -1)
	end
	local spot = origin + flat.Unit * 20
	return Npc.spawn(spot)
end

--- Automatisch een NPC in de buurt van een willekeurige speler.
function Npc.spawnAutomatic()
	local players = Players:GetPlayers()
	if #players == 0 then
		return nil
	end
	local player = players[RNG:NextInteger(1, #players)]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local angle = RNG:NextNumber(0, math.pi * 2)
	local distance = RNG:NextNumber(T.autoSpawnMinDistance or 70, T.autoSpawnMaxDistance or 220)
	local spot = root.Position + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
	return Npc.spawn(spot, nil, { auto = true })
end

-- === gedrag ===============================================================

local function animate(entry, moving, speed)
	local rig = entry.rig
	local clock = os.clock()
	local swing = moving and math.sin(clock * (6 + math.min(speed, 26) * 0.35)) * 0.65 or 0
	rig.leftShoulder.Transform = CFrame.Angles(swing, 0, 0)
	rig.rightShoulder.Transform = CFrame.Angles(-swing, 0, 0)
	rig.leftHip.Transform = CFrame.Angles(-swing, 0, 0)
	rig.rightHip.Transform = CFrame.Angles(swing, 0, 0)
end

local function attack(entry, target, targetRoot, now)
	entry.nextAttack = now + (T.npcAttackCooldown or 1.2)
	local humanoid = target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if target.Character:GetAttribute("InSafeZone") then
		return
	end

	-- armzwaai als "animatie"
	entry.rig.rightShoulder.Transform = CFrame.Angles(-2.2, 0, 0)
	entry.rig.leftShoulder.Transform = CFrame.Angles(0.6, 0, 0)
	task.delay(0.22, function()
		if entry.model.Parent then
			entry.rig.rightShoulder.Transform = CFrame.Angles(0, 0, 0)
			entry.rig.leftShoulder.Transform = CFrame.Angles(0, 0, 0)
		end
	end)

	local defense = target:GetAttribute("BuffDefense") or 1
	local damage = (T.npcDamage or 8) / math.max(defense, 1)
	humanoid:TakeDamage(damage)

	burst(targetRoot.Position + Vector3.new(0, 1, 0), Color3.fromRGB(255, 80, 80), 4)
	local push = targetRoot.Position - entry.root.Position
	push = Vector3.new(push.X, 0, push.Z)
	if push.Magnitude > 0.1 then
		targetRoot.AssemblyLinearVelocity = targetRoot.AssemblyLinearVelocity
			+ push.Unit * 14
			+ Vector3.new(0, 6, 0)
	end
	print(string.format("[Npc] %s slaat %s voor %.0f schade", entry.model.Name, target.Name, damage))
end

local function castWord(entry, target, targetRoot)
	entry.nextCast = os.clock() + RNG:NextNumber(8, 13)
	local word = entry.words[RNG:NextInteger(1, #entry.words)]
	if not (word and targetRoot) then
		return
	end
	burst(targetRoot.Position + Vector3.new(0, 2, 0), Color3.fromRGB(120, 200, 255), 5)
	local push = targetRoot.Position - entry.root.Position
	push = Vector3.new(push.X, 0, push.Z)
	if push.Magnitude > 0.1 then
		targetRoot.AssemblyLinearVelocity = targetRoot.AssemblyLinearVelocity + push.Unit * 26
	end
	local announce = Remotes.serverEvent("Effects/Announce")
	announce:FireAllClients({ playerName = entry.model.Name, slug = word })
	print(string.format("[Npc] %s gebruikte «%s»", entry.model.Name, word))
end

local function updateEntry(entry, now)
	local model = entry.model
	local humanoid = entry.humanoid
	local root = entry.root

	if not model.Parent or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if now - entry.bornAt > (T.npcLifetime or 300) then
		model:Destroy()
		return false
	end

	local target, targetRoot, distance = nearestPlayer(root.Position, T.npcAggroRange or 400)

	-- Spelers in de veilige zone zijn niet te verslaan; jaag er dus ook niet
	-- achteraan (anders staan alle NPC's bij de spawn te duwen).
	if target and target.Character and target.Character:GetAttribute("InSafeZone") then
		target, targetRoot, distance = nil, nil, nil
	end
	entry.targetName = target and target.Name or nil

	if not target then
		humanoid.WalkSpeed = T.npcWalkSpeed or 19
		humanoid:MoveTo(root.Position)
		animate(entry, false, 0)
		return true
	end

	if distance > (T.npcAttackRange or 10) then
		-- achtervolgen
		humanoid.WalkSpeed = distance > 40 and (T.npcChaseSpeed or 26) or (T.npcWalkSpeed or 19)
		humanoid:MoveTo(targetRoot.Position)

		-- vastgelopen? springen
		local travelled = (root.Position - entry.lastPosition).Magnitude
		if travelled < 0.6 then
			entry.stuckFor = entry.stuckFor + 0.2
			if entry.stuckFor > 1.2 and T.npcJump then
				humanoid.Jump = true
				entry.stuckFor = 0
			end
		else
			entry.stuckFor = 0
		end
		entry.lastPosition = root.Position
		animate(entry, true, humanoid.WalkSpeed)
	else
		-- in bereik: stoppen en slaan
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
		animate(entry, false, 0)
		if now > entry.nextAttack then
			attack(entry, target, targetRoot, now)
		end
		if now > entry.nextCast then
			castWord(entry, target, targetRoot)
		end
	end

	return true
end

local function step()
	local now = os.clock()
	for index = #active, 1, -1 do
		local entry = active[index]
		local ok, alive = pcall(updateEntry, entry, now)
		if not ok then
			warn("[Npc] fout: " .. tostring(alive))
			alive = false
		end
		if not alive then
			table.remove(active, index)
		end
	end
end

-- === starten ==============================================================

function Npc.init()
	if T.spawnNpcButton then
		local remote = Remotes.serverEvent("Debug/SpawnNpc")
		remote.OnServerEvent:Connect(function(player)
			Npc.spawnForPlayer(player)
		end)
	end

	local accumulator = 0
	local autoAccumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator = accumulator + dt
		if accumulator >= 0.2 then
			accumulator = 0
			step()
		end

		if T.autoSpawnNpcs then
			autoAccumulator = autoAccumulator + dt
			if autoAccumulator >= (T.autoSpawnInterval or 15) then
				autoAccumulator = 0
				local ok, err = pcall(Npc.spawnAutomatic)
				if not ok then
					warn("[Npc] auto-spawn: " .. tostring(err))
				end
			end
		end
	end)

	print(string.format(
		"[Npc] test-NPC's actief (auto-spawn: %s, max %d)",
		tostring(T.autoSpawnNpcs),
		T.autoSpawnMax or 5
	))
end

function Npc.count()
	return #active
end

function Npc.list()
	return active
end

return Npc
