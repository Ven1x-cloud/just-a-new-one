--[[
	Main.server.lua  —  Opstarten van de hele server

	Volgorde is belangrijk:
	  1. remotes aanmaken (client wacht daarop)
	  2. ServerSeed bepalen (= deze wereld)
	  3. spawn + 50-stud safezone bouwen
	  4. chunk-streamer starten
	  5. per speler PlayerState + seed doorsturen
	  6. RealityBar + effects aanzetten
	  7. Heartbeat: chunks streamen, effecten opruimen
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.shared.Remotes)
local Config = require(ReplicatedStorage.shared.Config)

local Seed = require(script.Parent.World.Seed)
local ChunkStreamer = require(script.Parent.World.ChunkStreamer)
local SafeZone = require(script.Parent.World.SafeZone)

local PlayerState = require(script.Parent.Systems.PlayerState)
local Effects = require(script.Parent.Systems.Effects)
local RealityBar = require(script.Parent.Systems.RealityBar)

-- Kleine helper: elke opstartstap print zijn naam, zodat de Output altijd
-- laat zien waar het misgaat in plaats van stil te blijven.
local function stage(name, fn)
	local ok, result = pcall(fn)
	if ok then
		print("[Boot] " .. name .. " ✓")
		return result
	end
	warn("[Boot] " .. name .. " ✗  " .. tostring(result))
	return nil
end

-- === 1. remotes ============================================================
stage("1/7 remotes aanmaken", function()
	Remotes.initServer()
end)

-- === 2. seed ===============================================================
local serverSeed = Seed.get()
print(string.format("[Boot] ServerSeed = %d", serverSeed))

-- === 3. spawn + safezone ==================================================
local spawnLocation = Workspace:FindFirstChildOfClass("SpawnLocation")
if not spawnLocation then
	spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "Spawn"
	spawnLocation.Size = Vector3.new(60, 1, 60)
	spawnLocation.Position = Vector3.new(0, 0, 0)
	spawnLocation.Anchored = true
	spawnLocation.Neutral = true
	spawnLocation.Material = Enum.Material.Neon
	spawnLocation.Color = Color3.fromRGB(90, 120, 255)
	spawnLocation.Parent = Workspace
end

local safeZone = stage("3/7 spawn + safezone", function()
	return SafeZone.new(Vector3.new(0, 6, 0), Workspace)
end)
print(string.format("[Boot] safezone: %d studs, 0 schade", Config.World.spawnSafezoneRadius))

-- === 4. chunks =============================================================
local chunkFolder = Workspace:FindFirstChild("Chunks")
if not chunkFolder then
	chunkFolder = Instance.new("Folder")
	chunkFolder.Name = "Chunks"
	chunkFolder.Parent = Workspace
end

local streamer = stage("4/7 chunk-streamer", function()
	return ChunkStreamer.new(chunkFolder)
end)

-- === 5. spelers ============================================================
Players.PlayerAdded:Connect(function(player)
	local state = PlayerState.new(player)

	local seedEvent = Remotes.serverEvent("World/Seed")
	seedEvent:FireClient(player, {
		seed = serverSeed,
		chunkSize = Config.World.chunkSize,
		safezone = Config.World.spawnSafezoneRadius,
		worldLimit = Config.World.worldLimit,
	})

	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		humanoid.MaxHealth = Config.Combat.defaultHealth
		humanoid.Health = humanoid.MaxHealth
		humanoid.WalkSpeed = Config.Movement.walkSpeed
		humanoid.JumpPower = 50
		humanoid.UseJumpPower = true
	end)
end)

for _, player in ipairs(Players:GetPlayers()) do
	local state = PlayerState.new(player)
	Remotes.serverEvent("World/Seed"):FireClient(player, {
		seed = serverSeed,
		chunkSize = Config.World.chunkSize,
		safezone = Config.World.spawnSafezoneRadius,
		worldLimit = Config.World.worldLimit,
	})
end

PlayerState.startClock()

-- === 6. effects + reality bar =============================================
stage("6/7 effect-handlers", function()
	Effects.init()
end)
stage("7/7 Reality Bar + woorden-database", function()
	RealityBar.init()
end)

-- === 7. hoofdlus ==========================================================
local sweepClock = 0
RunService.Heartbeat:Connect(function(dt)
	local positions = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		if hrp then
			positions[#positions + 1] = hrp.Position
		end
	end
	if streamer then
		streamer:update(positions)
	end

	sweepClock = sweepClock + dt
	if sweepClock >= 1 then
		sweepClock = 0
		Effects.sweep()
	end
end)

-- === admin/debug ==========================================================

_G.RealityDebug = {
	seed = serverSeed,
	streamer = streamer,
	resolver = function()
		return RealityBar.getResolver()
	end,
	stats = function()
		return streamer:stats()
	end,
}

print("[Server] Klaar. Reality Bar actief met 3 charges, 30s cooldown.")
