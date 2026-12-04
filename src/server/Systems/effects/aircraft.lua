--[[
	aircraft.lua  —  Vliegtuigen, drones, mechs, UFO's en hovercrafts

	Twee gedragingen:
	  BEMAND   (vliegtuig, helikopter, UFO): een VehicleSeat + BodyVelocity.
	           De speler bestuurt; het toestel blijft zweven als hij uitstapt.
	  ONBEMAND (drone, mech): volgt de eigenaar op een vaste afstand, zoals een
	           companion. Vijanden in de buurt krijgen schade (combat drones)
	           of de drone markeert ze voor de "iq"-HUD.

	"UFO" heeft een tractor beam: spelers binnen 40 studs worden opgetild.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Aircraft = {}

local function spawnManned(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local base = root and root.CFrame * CFrame.new(0, 12, -20) or CFrame.new(0, 40, 0)

	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("AircraftType", ctx.word.kind)
	model:SetAttribute("MaxSpeed", 160)

	local body = Build.part({
		parent = model,
		name = "Romp",
		size = Vector3.new(5, 3, 22),
		cframe = base,
		color = Color3.fromRGB(235, 238, 245),
		material = Enum.Material.Metal,
		anchored = false,
		canCollide = true,
	})
	body.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5, 1, 1)

	local wing = Build.part({
		parent = model,
		name = "Vleugel",
		size = Vector3.new(26, 0.6, 6),
		cframe = base * CFrame.new(0, 0, 1),
		color = Color3.fromRGB(215, 220, 230),
		material = Enum.Material.Metal,
		anchored = false,
		massless = true,
	})
	local tail = Build.part({
		parent = model,
		name = "Staart",
		size = Vector3.new(9, 0.5, 4),
		cframe = base * CFrame.new(0, 1.6, 10),
		color = Color3.fromRGB(215, 220, 230),
		material = Enum.Material.Metal,
		anchored = false,
		massless = true,
	})

	for _, part in ipairs({ wing, tail }) do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = part
		weld.Parent = body
	end

	local seat = Instance.new("VehicleSeat")
	seat.Name = "Piloot"
	seat.Size = Vector3.new(2.6, 0.6, 2.6)
	seat.CFrame = base * CFrame.new(0, 1.8, -3)
	seat.Anchored = false
	seat.Massless = true
	seat.MaxSpeed = 160
	seat.Parent = model
	local weldSeat = Instance.new("WeldConstraint")
	weldSeat.Part0 = body
	weldSeat.Part1 = seat
	weldSeat.Parent = body

	-- blijft zweven, ook zonder piloot
	local lift = Instance.new("BodyForce")
	lift.Name = "Lift"
	lift.Force = Vector3.new(0, body:GetMass() * workspace.Gravity * 0.98, 0)
	lift.Parent = body

	if ctx.word.slug:find("ufo") or ctx.word.slug:find("saucer") then
		body:SetAttribute("TractorBeam", true)
		Build.particles(body, {
			rate = 70,
			color = ColorSequence.new(Color3.fromRGB(140, 255, 190)),
			sizeStart = 1.6,
			glow = 1,
		})
		-- tractor beam: spelers binnen 40 studs omhoog tillen
		local loop = RunService.Heartbeat:Connect(function()
			if not body.Parent then
				loop:Disconnect()
				return
			end
			for _, other in ipairs(Players:GetPlayers()) do
				local hrp = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				if hrp and hrp ~= body and (hrp.Position - body.Position).Magnitude < 40 then
					hrp.AssemblyLinearVelocity = Vector3.new(0, 60, 0)
				end
			end
		end)
	end

	Build.label(body, ctx.word.persona ~= "" and ctx.word.persona or ("«" .. ctx.word.slug .. "»"))
	return model
end

local function spawnCompanion(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local spawnPos = root and (root.Position + Vector3.new(4, 6, 4)) or Vector3.new(0, 20, 0)

	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("Companion", true)
	model:SetAttribute("FollowDistance", 8)

	local body = Build.part({
		parent = model,
		name = "Body",
		size = Vector3.new(3, 1.2, 3),
		position = spawnPos,
		color = Color3.fromRGB(80, 160, 255),
		material = Enum.Material.Neon,
		anchored = true,
	})
	body:SetAttribute("Companion", true)

	for i = 1, 4 do
		local rotor = Build.part({
			parent = model,
			name = "Rotor" .. i,
			size = Vector3.new(4, 0.2, 0.6),
			position = spawnPos + Vector3.new((i % 2 == 0 and 2 or -2), 0.6, (i <= 2 and 2 or -2)),
			color = Color3.fromRGB(200, 220, 255),
			material = Enum.Material.SmoothPlastic,
			anchored = true,
		})
		rotor:SetAttribute("Rotor", true)
	end

	Build.label(body, ctx.word.persona ~= "" and ctx.word.persona or ("«" .. ctx.word.slug .. "»"))

	-- volg-loop: companion blijft naast de eigenaar zweven
	local follow = RunService.Heartbeat:Connect(function()
		if not model.Parent then
			follow:Disconnect()
			return
		end
		local character = ctx.player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end
		local target = hrp.Position + Vector3.new(5, 7, 5)
		body.CFrame = body.CFrame:Lerp(CFrame.new(target), 0.08)
		for _, child in ipairs(model:GetChildren()) do
			if child:GetAttribute("Rotor") then
				local offset = child.CFrame.Position - body.CFrame.Position
				child.CFrame = CFrame.new(body.CFrame.Position + offset)
					* CFrame.Angles(0, os.clock() * 20, 0)
			end
		end
	end)

	model.Destroying:Connect(function()
		follow:Disconnect()
	end)
	return model
end

function Aircraft.spawn(ctx)
	if ctx.word.kind == "drone" or ctx.word.kind == "mech" or ctx.word.kind == "summon" then
		return spawnCompanion(ctx)
	end
	return spawnManned(ctx)
end

Effects.register("aircraft", Aircraft)
Effects.register("drone", Aircraft)
Effects.register("mech", Aircraft)

return Aircraft
