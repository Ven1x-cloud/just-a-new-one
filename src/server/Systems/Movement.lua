--[[
	Movement.lua  —  Status-effecten én de bewaking daarvan

	Waarom dit bestaat: effecten als "bevriezen", "zwaartekracht" en
	"tijdvertraging" zetten de speler tijdelijk vast (Anchored / PlatformStand
	/ WalkSpeed). Als er ook maar iets misgaat (speler sterft, effect wordt
	opgeruimd, twee effecten tegelijk) bleef zo'n speler "bevroren" hangen.

	Nu is er één plek die dat regelt:
	  • Movement.freeze(player, seconden)      → staat stil, root Anchored
	  • Movement.levitate(player, seconden)    → zweeft (PlatformStand)
	  • Movement.slow(player, factor, seconden)→ trager (attribuut SlowScale)
	  • Movement.release(player)               → alles meteen uit

	Een watchdog (elke Config.Movement.statusWatchdog seconden) zet alles
	terug wat niet bij een actief status-effect hoort: geen enkele speler
	blijft ooit "random" vastzitten.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage").shared.Config)

local Movement = {}

local BASE_WALK = Config.Movement.walkSpeed
local MAX_WALK = Config.Movement.maxWalkSpeed or 90

local state = {} -- [Player] = { freeze = deadline, levitate = deadline, slow = { factor, until } }

local function entry(player)
	local data = state[player]
	if not data then
		data = {}
		state[player] = data
	end
	return data
end

local function parts(player)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
end

local function now()
	return Workspace:GetServerTimeNow()
end

--- De veilige zone hangt als attribuut op het *character* (zie World/SafeZone.lua),
--- niet op de Player. Beide controleren, zodat de zone altijd gerespecteerd wordt.
local function inSafeZone(player)
	local character = player.Character
	if character and character:GetAttribute("InSafeZone") then
		return true
	end
	return player:GetAttribute("InSafeZone") == true
end

--- Alles terug naar normaal (ook na een dood of een kapot effect).
function Movement.resetCharacter(player)
	local humanoid, root = parts(player)
	if humanoid then
		pcall(function()
			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
			humanoid.WalkSpeed = BASE_WALK
			humanoid.JumpPower = 50
		end)
	end
	if root then
		pcall(function()
			root.Anchored = false
		end)
	end
end

--- Zet alle status-effecten van deze speler uit.
function Movement.release(player)
	state[player] = nil
	player:SetAttribute("Frozen", nil)
	player:SetAttribute("Levitated", nil)
	player:SetAttribute("Slowed", nil)
	player:SetAttribute("SlowScale", nil)
	Movement.resetCharacter(player)
end

function Movement.freeze(player, seconds)
	if inSafeZone(player) then
		return false
	end
	local data = entry(player)
	data.freeze = math.max(data.freeze or 0, now() + seconds)
	local humanoid, root = parts(player)
	if humanoid then
		humanoid.WalkSpeed = 0
	end
	if root then
		root.Anchored = true
		root.AssemblyLinearVelocity = Vector3.zero
	end
	player:SetAttribute("Frozen", true)
	task.delay(seconds + 0.05, function()
		Movement.refresh(player)
	end)
	return true
end

function Movement.levitate(player, seconds)
	if inSafeZone(player) then
		return false
	end
	local data = entry(player)
	data.levitate = math.max(data.levitate or 0, now() + seconds)
	local humanoid = parts(player)
	if humanoid then
		humanoid.PlatformStand = true
	end
	player:SetAttribute("Levitated", true)
	task.delay(seconds + 0.05, function()
		Movement.refresh(player)
	end)
	return true
end

function Movement.slow(player, factor, seconds)
	if inSafeZone(player) then
		return false
	end
	local data = entry(player)
	data.slow = { factor = math.clamp(factor, 0.1, 1), ends = now() + seconds }
	player:SetAttribute("SlowScale", data.slow.factor)
	player:SetAttribute("Slowed", true)
	task.delay(seconds + 0.05, function()
		Movement.refresh(player)
	end)
	return true
end

--- Kijkt of de actieve deadlines nog gelden en zet anders alles terug.
function Movement.refresh(player)
	local data = state[player]
	local stamp = now()
	local frozen = data and data.freeze and data.freeze > stamp
	local levitated = data and data.levitate and data.levitate > stamp
	local slow = data and data.slow and data.slow.ends > stamp

	player:SetAttribute("Frozen", frozen and true or nil)
	player:SetAttribute("Levitated", levitated and true or nil)
	if not frozen then
		local humanoid, root = parts(player)
		if root and root.Anchored then
			root.Anchored = false
		end
		if humanoid and not levitated and humanoid.PlatformStand then
			humanoid.PlatformStand = false
		end
	end
	if not levitated then
		local humanoid = parts(player)
		if humanoid and humanoid.PlatformStand and not frozen then
			humanoid.PlatformStand = false
		end
	end
	if slow then
		player:SetAttribute("SlowScale", data.slow.factor)
		player:SetAttribute("Slowed", true)
	else
		player:SetAttribute("SlowScale", nil)
		player:SetAttribute("Slowed", nil)
	end
end

--- De vangnetten: niets blijft hangen zonder dat er een status voor is.
local function watchdog()
	local stamp = now()
	for _, player in ipairs(Players:GetPlayers()) do
		local data = state[player]
		local humanoid, root = parts(player)

		if humanoid and humanoid.Health > 0 then
			local frozen = data and data.freeze and data.freeze > stamp
			local levitated = data and data.levitate and data.levitate > stamp
			local slowUntil = data and data.slow and data.slow.ends > stamp

			-- 1. losse anchoring
			if root and root.Anchored and not frozen then
				root.Anchored = false
			end
			-- 2. losse PlatformStand
			if humanoid.PlatformStand and not (levitated or frozen) then
				humanoid.PlatformStand = false
			end
			-- 3. wandelsnelheid die op 0 staat zonder reden
			if humanoid.WalkSpeed <= 0.05 and not (frozen or levitated) then
				humanoid.WalkSpeed = BASE_WALK
			end
			-- 4. onzinnig hoge snelheid
			if humanoid.WalkSpeed > MAX_WALK then
				humanoid.WalkSpeed = MAX_WALK
			end
			-- 5. attributen die niet meer kloppen
			if not slowUntil and player:GetAttribute("Slowed") then
				player:SetAttribute("Slowed", nil)
				player:SetAttribute("SlowScale", nil)
			end
			if not frozen and player:GetAttribute("Frozen") then
				player:SetAttribute("Frozen", nil)
			end
			if not levitated and player:GetAttribute("Levitated") then
				player:SetAttribute("Levitated", nil)
			end
		elseif humanoid and humanoid.Health <= 0 then
			Movement.release(player)
		end
	end
end

local function track(player)
	state[player] = state[player] or {}
	player.CharacterAdded:Connect(function()
		state[player] = {}
		Movement.resetCharacter(player)
	end)
	player.CharacterRemoving:Connect(function()
		state[player] = {}
	end)
end

local accumulator = 0
function Movement.init()
	for _, player in ipairs(Players:GetPlayers()) do
		track(player)
	end
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		accumulator = accumulator + dt
		if accumulator >= (Config.Movement.statusWatchdog or 0.5) then
			accumulator = 0
			local ok, err = pcall(watchdog)
			if not ok then
				warn("[Movement] watchdog: " .. tostring(err))
			end
		end
	end)
	print("[Movement] statusbewaking actief (geen vastzittende spelers)")
end

return Movement
