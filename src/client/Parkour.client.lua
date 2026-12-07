--[[
	Parkour.client.lua  —  Bewegen, dash en vliegen

	Toetsen:
	  Shift               sprint (1.6x)
	  C (ingedrukt)       prone: laag, kruipen door gaten
	  Shift + C           slide
	  Q (of 2x W)         dash: 40 studs vooruit, verdeeld over 2,2 seconden,
	                      met trail + FOV-kick als "animatie"
	  dash + Space        vault
	  dash + A/D + Space  wallrun (verlengbaar met "grip"/"robotarms")

	Fly is gefixt: vroeger duwde de client je elke frame naar voren (12 studs/s
	blijvende versnelling → je schoot automatisch weg). Nu geldt:
	  • geen toets = blijven hangen
	  • W/A/S/D = vliegen in die richting, max `Config.Movement.flySpeed`
	  • Space = stijgen, LeftControl = dalen
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local M = Config.Movement

print("[Parkour] client gestart")

local player = Players.LocalPlayer

local mode = "normal"
local lastWTap = 0
local wallrunUntil = 0
local slideUntil = 0
local wasDashing = false
local dashStart = -math.huge
local dashUntil = -math.huge
local dashCooldownUntil = 0

local function humanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid"), character
end

local function setMode(newMode)
	mode = newMode
	player:SetAttribute("ParkourMode", newMode)
	local hum = humanoid()
	if not hum then
		return
	end
	if newMode == "prone" then
		hum.WalkSpeed = M.walkSpeed * M.proneMultiplier
		hum.HipHeight = 0.6
		hum.CameraOffset = Vector3.new(0, 1.2, 0)
	elseif newMode == "slide" then
		hum.WalkSpeed = M.walkSpeed * M.slideBoost
		hum.HipHeight = 0.8
		hum.CameraOffset = Vector3.new(0, 1.5, 0)
	elseif newMode == "sprint" then
		hum.WalkSpeed = M.walkSpeed * M.sprintMultiplier
		hum.HipHeight = 2
		hum.CameraOffset = Vector3.new(0, 0, 0)
	else
		hum.WalkSpeed = M.walkSpeed * (player:GetAttribute("BuffSpeed") or 1)
		hum.HipHeight = 2
		hum.CameraOffset = Vector3.new(0, 0, 0)
	end
end

--- Trail tussen twee attachments op de HumanoidRootPart (de dash-"animatie").
local function buildTrail(hrp)
	local existing = hrp:FindFirstChild("DashTrail")
	if existing then
		return existing
	end

	local front = Instance.new("Attachment")
	front.Name = "DashFront"
	front.Position = Vector3.new(0, 0.7, 0.4)
	front.Parent = hrp

	local back = Instance.new("Attachment")
	back.Name = "DashBack"
	back.Position = Vector3.new(0, -0.7, -0.4)
	back.Parent = hrp

	local trail = Instance.new("Trail")
	trail.Name = "DashTrail"
	trail.Attachment0 = front
	trail.Attachment1 = back
	trail.Lifetime = 0.32
	trail.MinLength = 0.1
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 200, 255))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = hrp
	return trail
end

--- Dash: 40 studs vooruit, gelijkmatig over 2,2 seconden (Config.Movement).
local function dash()
	local now = os.clock()
	if now < dashCooldownUntil then
		return
	end

	local hum, character = humanoid()
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not (hrp and hum) then
		return
	end

	dashCooldownUntil = now + (M.dashCooldown or 1.1)
	dashStart = now
	dashUntil = now + (M.dashGlideTime or 2.2)
	wasDashing = true
	player:SetAttribute("Dashing", true)

	-- animatie 1: trail
	local trail = buildTrail(hrp)
	if trail then
		trail.Enabled = true
	end

	-- animatie 2: korte FOV-kick
	local camera = Workspace.CurrentCamera
	if camera then
		local baseFov = camera.FieldOfView
		TweenService:Create(camera, TweenInfo.new(0.16, Enum.EasingStyle.Quad), {
			FieldOfView = baseFov + 6,
		}):Play()
		task.delay(0.2, function()
			TweenService:Create(camera, TweenInfo.new(0.7, Enum.EasingStyle.Quad), {
				FieldOfView = baseFov,
			}):Play()
		end)
	end

	task.delay(M.dashGlideTime or 2.2, function()
		wasDashing = false
		player:SetAttribute("Dashing", false)
		if trail then
			trail.Enabled = false
		end
		if mode == "normal" then
			setMode("normal")
		end
	end)
end

UserInputService.InputBegan:Connect(function(inputObject, processed)
	if processed then
		return
	end
	local key = inputObject.KeyCode
	if key == Enum.KeyCode.Q then
		dash()
		return
	end
	if key == Enum.KeyCode.LeftShift then
		if mode == "prone" then
			setMode("slide")
			slideUntil = os.clock() + 0.9
		else
			setMode("sprint")
		end
	elseif key == Enum.KeyCode.C then
		if mode == "sprint" then
			setMode("slide")
			slideUntil = os.clock() + 0.9
		else
			setMode("prone")
		end
	elseif key == Enum.KeyCode.Space then
		local grip = player:GetAttribute("WallRunGrip") or 1
		if os.clock() < wallrunUntil then
			-- wallrun verlengen met grip/robotarms
			wallrunUntil = wallrunUntil + 0.6 * grip
		elseif wasDashing then
			-- vault: landing op volle snelheid, daarna slide
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				hrp.AssemblyLinearVelocity = hrp.CFrame.LookVector * (M.walkSpeed * M.rollBoost)
			end
			setMode("slide")
			slideUntil = os.clock() + 1.1
		end
	elseif key == Enum.KeyCode.W then
		local now = os.clock()
		if now - lastWTap < 0.3 then
			-- dubbele W = zelfde dash als Q
			dash()
		end
		lastWTap = now
	end
end)

UserInputService.InputEnded:Connect(function(inputObject)
	if inputObject.KeyCode == Enum.KeyCode.LeftShift then
		if mode == "sprint" then
			setMode("normal")
		end
	elseif inputObject.KeyCode == Enum.KeyCode.C then
		if mode == "prone" or mode == "slide" then
			setMode("normal")
		end
	end
end)

RunService.Heartbeat:Connect(function(dt)
	if slideUntil > 0 and os.clock() > slideUntil then
		slideUntil = 0
		setMode("normal")
	end

	local hum, character = humanoid()
	if not (hum and character) then
		return
	end

	-- Snelheid altijd actueel houden: sprint/prone/slide × BuffSpeed × SlowScale.
	-- (Server-status-effecten zoals "tijdvertraging" komen binnen als attribuut,
	--  dus de client hoeft nooit zelf iets te bevriezen.)
	local modeMultiplier = 1
	if mode == "sprint" then
		modeMultiplier = M.sprintMultiplier
	elseif mode == "prone" then
		modeMultiplier = M.proneMultiplier
	elseif mode == "slide" then
		modeMultiplier = M.slideBoost
	end
	local targetSpeed = (M.walkSpeed or 18)
		* modeMultiplier
		* (player:GetAttribute("BuffSpeed") or 1)
		* (player:GetAttribute("SlowScale") or 1)
	targetSpeed = math.clamp(targetSpeed, 4, M.maxWalkSpeed or 90)
	if player:GetAttribute("Frozen") or player:GetAttribute("Levitated") then
		targetSpeed = 0
	end
	if math.abs(hum.WalkSpeed - targetSpeed) > 0.15 then
		hum.WalkSpeed = targetSpeed
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end

	-- dash-glide: 40 studs in 2,2 s, snel beginnend en vloeiend afremmend
	local now = os.clock()
	if now < dashUntil then
		local total = M.dashGlideTime or 2.2
		local progress = math.clamp((now - dashStart) / total, 0, 1)
		local peakSpeed = 2 * (M.dashDistance or 40) / total
		local desired = peakSpeed * (1 - progress)

		local current = hrp.AssemblyLinearVelocity
		local look = hrp.CFrame.LookVector
		local target = Vector3.new(look.X * desired, 0, look.Z * desired)
		local horizontal = Vector3.new(current.X, 0, current.Z)
		local blended = horizontal:Lerp(target, math.clamp(dt * 9, 0, 1))
		hrp.AssemblyLinearVelocity = Vector3.new(blended.X, current.Y, blended.Z)
	elseif wasDashing and dashUntil > -math.huge then
		wasDashing = false
	end

	-- "fly": gecontroleerd vliegen, niet automatisch vooruit schieten
	if player:GetAttribute("Flying") then
		local speed = (M.flySpeed or 38) * (player:GetAttribute("AirSpeedMultiplier") or 1) * 0.6
		local direction = hum.MoveDirection
		local current = hrp.AssemblyLinearVelocity
		local target

		if direction.Magnitude > 0.05 then
			target = direction * speed
		else
			target = Vector3.new(0, math.min(current.Y, 0), 0)
		end

		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			target = Vector3.new(target.X, speed * 0.7, target.Z)
		elseif UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			target = Vector3.new(target.X, -speed * 0.7, target.Z)
		end

		hrp.AssemblyLinearVelocity = current:Lerp(target, math.clamp(dt * (M.flyAccel or 8), 0, 1))
	end

	-- "fly": oneindig springen
	if player:GetAttribute("InfiniteJump") and hum:GetState() ~= Enum.HumanoidStateType.Jumping then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) and hum:GetState() == Enum.HumanoidStateType.Freefall then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end
end)
