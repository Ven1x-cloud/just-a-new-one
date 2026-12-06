--[[
	Parkour.client.lua  —  Shift, C, slides, rolls, vaults en wallruns

	Combo's uit het design:
	  Shift               sprint (1.6x)
	  C (ingedrukt)       prone: laag hitbox, kruipen door gaten, valt niet van randen
	  Shift + C           slide (1.25x + lage hitbox)
	  Q (of 2x W)         dash — werkt ook in de lucht en met "fly"
	  dash + Space        vault: landing op snelheid, daarna slide
	  dash + A/D + Space  wallrun, verlengbaar met "grip"/"robotarms"

	De client zet alleen Attributes + Humanoid-statistieken; de server blijft
	de baas over schade en effecten.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.shared.Config)
local M = Config.Movement

print("[Parkour] client gestart")

local player = Players.LocalPlayer

local mode = "normal"
local lastWTap = 0
local wallrunUntil = 0
local slideUntil = 0
local wasDashing = false
local dashUntil = 0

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

--- Dash: een korte burst vooruit. Werkt op de grond, in de lucht en met "fly".
local function dash()
	local now = os.clock()
	if now < dashUntil then
		return
	end

	local hum, character = humanoid()
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not (hrp and hum) then
		return
	end

	dashUntil = now + (M.dashCooldown or 1.1)

	local flying = player:GetAttribute("Flying") == true or hum:GetState() == Enum.HumanoidStateType.Freefall
	local boost = M.walkSpeed * (M.dashSpeed or M.rollBoost) * (flying and (M.dashAirBoost or 1) or 1)
	local look = hrp.CFrame.LookVector
	local up = flying and look.Y * boost or math.max(hrp.AssemblyLinearVelocity.Y, 0)
	hrp.AssemblyLinearVelocity = Vector3.new(look.X * boost, up, look.Z * boost)

	if not flying then
		hum.HipHeight = 0.9
	end

	wasDashing = true
	player:SetAttribute("Dashing", true)
	task.delay(M.dashDuration or 0.4, function()
		wasDashing = false
		player:SetAttribute("Dashing", false)
		if mode == "normal" then
			setMode("normal")
		end
	end)
end

local function airSpeed()
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local multiplier = player:GetAttribute("AirSpeedMultiplier") or 1
	local mult = player:GetAttribute("IqFlightMultiplier") or 1
	hrp.AssemblyLinearVelocity = hrp.AssemblyLinearVelocity + hrp.CFrame.LookVector * (12 * multiplier * mult)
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

	-- "fly": lucht-snelheid + oneindig springen
	local hum, character = humanoid()
	if hum and character then
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if hrp and hum:GetState() == Enum.HumanoidStateType.Freefall then
			if player:GetAttribute("Flying") then
				airSpeed()
			end
		end
		if player:GetAttribute("InfiniteJump") and hum:GetState() ~= Enum.HumanoidStateType.Jumping then
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) and hum:GetState() == Enum.HumanoidStateType.Freefall then
				hum:ChangeState(Enum.HumanoidStateType.Jumping)
			end
		end
	end
end)
