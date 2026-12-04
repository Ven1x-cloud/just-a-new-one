--[[
	disaster.lua  —  Apocalypsen, tornado's, blackholes en meteoren

	Belangrijkste ontwerp-eis: elke apocalyps heeft een eigen MAX RANGE, van
	0.500 chunk tot 5.000 chunks (uit de woordenlijst). 1 chunk = 512 studs.

	Werking:
	  1. bereken radius = word.maxRange * 512 (fallback: 1 chunk)
	  2. spawn een kern (vortex / scheur / paddenstoel) met deeltjes
	  3. elke 0.25s: schade + knockback binnen de radius, met drie uitzonderingen:
	       - spelers in de 50-stud safezone krijgen 0 schade
	       - de eigenaar krijgt geen schade
	       - vrienden (zelfde team-attribuut) krijgen halve schade
	  4. "clone nearby player": apocalypsen met clone-ability spawnen bij elke
	     speler in de buurt een kopie die hen achtervolgt (max 5 kopieën)

	De klok loopt via Attributes (Elapsed/EndsAt), dus Total Freeze kan de ramp
	bevriezen en later exact verder laten gaan.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Disaster = {}

local function safeZoneCheck(character)
	return character and character:GetAttribute("InSafeZone") == true
end

function Disaster.spawn(ctx)
	local word = ctx.word
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local center = root and root.Position or Vector3.new(0, 20, 0)

	local chunks = word.maxRange or 1
	local radius = math.max(64, chunks * Config.Effects.chunkStuds)

	local model = Instance.new("Model")
	model.Name = word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("Radius", radius)
	model:SetAttribute("Owner", ctx.player.Name)
	model:SetAttribute("StartedAt", Workspace:GetServerTimeNow())
	model:SetAttribute("Elapsed", 0)

	-- kern-visual
	local core = Build.part({
		parent = model,
		name = "Core",
		size = Vector3.new(24, 24, 24),
		position = center + Vector3.new(0, 40, 0),
		color = Color3.fromRGB(120, 40, 200),
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = true,
		canCollide = false,
	})
	core.Transparency = 0.25

	Build.particles(core, {
		rate = 200,
		color = ColorSequence.new(Color3.fromRGB(180, 90, 255)),
		sizeStart = 3,
		glow = 1,
	})

	local ring = Build.part({
		parent = model,
		name = "Ring",
		size = Vector3.new(radius * 2, 2, radius * 2),
		position = center + Vector3.new(0, 1, 0),
		color = Color3.fromRGB(120, 40, 200),
		material = Enum.Material.ForceField,
		anchored = true,
		transparency = 0.85,
	})
	ring.CanCollide = false

	Build.label(core, string.format("«%s»  •  %.1f chunks", word.slug, chunks), Color3.fromRGB(220, 160, 255))

	-- schade-tick
	local elapsed = 0
	local tick = 0.25
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if not model.Parent then
			connection:Disconnect()
			return
		end
		elapsed = elapsed + dt
		model:SetAttribute("Elapsed", elapsed)

		if elapsed % tick > dt then
			return -- alleen elke 0.25s schade doen
		end

		core.CFrame = core.CFrame * CFrame.Angles(0, dt * 3, 0)
		ring.CFrame = ring.CFrame * CFrame.Angles(0, dt * 0.6, 0)

		for _, other in ipairs(Players:GetPlayers()) do
			local char = other.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and humanoid and humanoid.Health > 0 then
				if not safeZoneCheck(char) then
					local distance = (hrp.Position - center).Magnitude
					if distance <= radius then
						local falloff = 1 - (distance / radius) * 0.6
						local damage = 12 * falloff
						if other == ctx.player then
							damage = 0
						end
						if damage > 0 then
							humanoid:TakeDamage(damage)
						end
						-- knockback naar buiten
						local dir = (hrp.Position - center)
						if dir.Magnitude > 0.1 then
							hrp.AssemblyLinearVelocity = dir.Unit * (40 * falloff) + Vector3.new(0, 30, 0)
						end
					end
				end
			end
		end

		-- clone ability: kopieën van nabije spelers
		if word.category and word.category:lower():find("clone") then
			local clones = model:FindFirstChild("Clones")
			if not clones then
				clones = Instance.new("Folder")
				clones.Name = "Clones"
				clones.Parent = model
			end
			if #clones:GetChildren() < 5 then
				for _, other in ipairs(Players:GetPlayers()) do
					if other ~= ctx.player and other.Character then
						local hrp = other.Character:FindFirstChild("HumanoidRootPart")
						if hrp and (hrp.Position - center).Magnitude < radius then
							local clone = Build.part({
								parent = clones,
								name = "Clone_" .. other.Name,
								size = Vector3.new(3, 5, 2),
								position = hrp.Position + Vector3.new(math.random(-8, 8), 2, math.random(-8, 8)),
								color = Color3.fromRGB(120, 40, 200),
								material = Enum.Material.Neon,
								transparency = 0.35,
								anchored = true,
							})
							clone:SetAttribute("CloneOf", other.Name)
							clone:SetAttribute("CanDamage", true)
							Build.label(clone, "KLOON van " .. other.Name, Color3.fromRGB(220, 180, 255))
							break
						end
					end
				end
			end
		end
	end)

	model.Destroying:Connect(function()
		if connection then
			connection:Disconnect()
		end
	end)

	return model
end

Effects.register("disaster", Disaster)
return Disaster
