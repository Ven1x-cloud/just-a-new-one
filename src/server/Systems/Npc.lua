--[[
	Npc.lua  —  Test-NPC's met een eigen woordenschat en een attack-bot

	Waarom: je wil kunnen testen zonder tegen een echte speler te vechten.
	Een NPC:
	  • heeft een klein setje random woorden (Config.Testing.npcWords)
	  • laat die woorden boven zijn hoofd zien (BillboardGui)
	  • loopt op je af en slaat je als je binnen bereik staat
	  • "cast" af en toe een van zijn woorden (visueel element + knockback)

	Alleen actief als Config.Testing.spawnNpcButton aan staat.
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

local function makePart(parent, name, size, color, shape)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	if shape then
		part.Shape = shape
	end
	return part
end

local function pickWords(count)
	local words = {}
	local rows = WordDatabase.ROWS
	for _ = 1, count do
		local row = rows[math.random(1, #rows)]
		if row and row[1] then
			words[#words + 1] = row[1]
		end
	end
	return words
end

local function buildRig(name, position, words)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("IsTestNpc", true)

	local root = makePart(model, "HumanoidRootPart", Vector3.new(2, 2, 1), Color3.fromRGB(255, 255, 255))
	root.Transparency = 1
	root.CanCollide = false
	root.CFrame = CFrame.new(position)

	local torso = makePart(model, "Torso", Vector3.new(2, 2, 1), Color3.fromRGB(70, 80, 110))
	torso.CFrame = root.CFrame

	local head = makePart(model, "Head", Vector3.new(1.6, 1.6, 1.6), Color3.fromRGB(235, 210, 190), Enum.PartType.Ball)
	head.CFrame = torso.CFrame * CFrame.new(0, 1.9, 0)

	local armLeft = makePart(model, "LeftArm", Vector3.new(1, 2, 1), Color3.fromRGB(70, 80, 110))
	armLeft.CFrame = torso.CFrame * CFrame.new(-1.5, 0, 0)
	local armRight = makePart(model, "RightArm", Vector3.new(1, 2, 1), Color3.fromRGB(70, 80, 110))
	armRight.CFrame = torso.CFrame * CFrame.new(1.5, 0, 0)
	local legLeft = makePart(model, "LeftLeg", Vector3.new(1, 2, 1), Color3.fromRGB(45, 50, 70))
	legLeft.CFrame = torso.CFrame * CFrame.new(-0.55, -2, 0)
	local legRight = makePart(model, "RightLeg", Vector3.new(1, 2, 1), Color3.fromRGB(45, 50, 70))
	legRight.CFrame = torso.CFrame * CFrame.new(0.55, -2, 0)

	for _, piece in ipairs({ torso, head, armLeft, armRight, legLeft, legRight }) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = piece
		weld.Parent = piece
	end

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.DisplayName = name
	hum.MaxHealth = T.npcHealth
	hum.Health = T.npcHealth
	hum.WalkSpeed = 15
	hum.HipHeight = 2
	hum.JumpPower = 45
	hum.UseJumpPower = true
	hum.BreakJointsOnDeath = false
	hum.Parent = model

	model.PrimaryPart = root
	model.Parent = Workspace

	-- woorden boven het hoofd
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NpcWords"
	billboard.Size = UDim2.fromOffset(230, 44)
	billboard.StudsOffset = Vector3.new(0, 2.4, 0)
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

	local labelCorner = Instance.new("UICorner")
	labelCorner.CornerRadius = UDim.new(0, 8)
	labelCorner.Parent = label

	local labelStroke = Instance.new("UIStroke")
	labelStroke.Color = Color3.fromRGB(255, 255, 255)
	labelStroke.Thickness = 1.5
	labelStroke.Parent = label

	return model, hum, head, words
end

--- Kleine visuele klap: een neon bol die meteen weer verdwijnt.
local function burst(position, color)
	local ball = Instance.new("Part")
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(3, 3, 3)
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

local function nearestTarget(npcRoot)
	local bestPlayer, bestDistance = nil, math.huge
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local hum = character and character:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local distance = (hrp.Position - npcRoot.Position).Magnitude
			if distance < bestDistance then
				bestPlayer, bestDistance = player, distance
			end
		end
	end
	return bestPlayer, bestDistance
end

local function removeOldest()
	local entry = table.remove(active, 1)
	if entry and entry.model then
		entry.model:Destroy()
	end
end

function Npc.spawn(position, name)
	if #active >= (T.maxNpcs or 3) then
		removeOldest()
	end

	local words = pickWords(T.npcWords or 3)
	local npcName = name or ("TestNPC_" .. math.random(100, 999))
	local model, hum, head, npcWords = buildRig(npcName, position, words)
	local root = model.PrimaryPart

	local entry = {
		model = model,
		humanoid = hum,
		root = root,
		head = head,
		words = npcWords,
		bornAt = os.clock(),
		nextAttack = 0,
		nextCast = os.clock() + math.random(5, 8),
	}
	table.insert(active, entry)

	hum.Died:Connect(function()
		task.delay(1.5, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	print(string.format("[Npc] %s gespawnd met woorden: %s", npcName, table.concat(npcWords, ", ")))
	return entry
end

--- Spawnt een NPC een stukje voor de speler.
function Npc.spawnForPlayer(player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local origin = hrp and hrp.Position or Vector3.new(0, 10, 0)
	local look = hrp and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)
	local spot = origin + Vector3.new(look.X, 0, look.Z).Unit * 18 + Vector3.new(0, 6, 0)
	return Npc.spawn(spot)
end

local function update()
	local now = os.clock()
	for index = #active, 1, -1 do
		local entry = active[index]
		local model = entry.model
		local hum = entry.humanoid
		local root = entry.root

		if not model.Parent or not hum or hum.Health <= 0 then
			table.remove(active, index)
		elseif now - entry.bornAt > (T.npcLifetime or 240) then
			model:Destroy()
			table.remove(active, index)
		else
			local target, distance = nearestTarget(root)
			if target then
				local targetHrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
				if targetHrp then
					if distance > (T.npcAttackRange or 9) * 0.8 then
						hum:MoveTo(targetHrp.Position)
					else
						hum:MoveTo(root.Position)

						-- sla de speler
						if now > entry.nextAttack then
							entry.nextAttack = now + (T.npcAttackCooldown or 1.2)
							local targetHum = target.Character:FindFirstChildOfClass("Humanoid")
							if targetHum then
								targetHum:TakeDamage(T.npcDamage or 8)
								burst(targetHrp.Position, Color3.fromRGB(255, 90, 90))
							end
						end

						-- cast af en toe een van zijn woorden
						if now > entry.nextCast then
							entry.nextCast = now + math.random(7, 11)
							local word = entry.words[math.random(1, #entry.words)]
							if word and targetHrp then
								burst(targetHrp.Position + Vector3.new(0, 2, 0), Color3.fromRGB(120, 200, 255))
								local push = (targetHrp.Position - root.Position)
								push = Vector3.new(push.X, 0, push.Z).Unit * 40
								targetHrp.AssemblyLinearVelocity = targetHrp.AssemblyLinearVelocity + push
								local announce = Remotes.serverEvent("Effects/Announce")
								announce:FireAllClients({
									playerName = model.Name,
									slug = word,
								})
								print(string.format("[Npc] %s gebruikte «%s»", model.Name, word))
							end
						end
					end
				end
			end
		end
	end
end

function Npc.init()
	if not T.spawnNpcButton then
		return
	end

	local remote = Remotes.serverEvent("Debug/SpawnNpc")
	remote.OnServerEvent:Connect(function(player)
		Npc.spawnForPlayer(player)
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator = accumulator + dt
		if accumulator >= 0.2 then
			accumulator = 0
			update()
		end
	end)

	print("[Npc] test-NPC's actief (knop NPC rechtsboven)")
end

function Npc.count()
	return #active
end

return Npc
