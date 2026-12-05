--[[
	Wind.client.lua  —  Laat gras, bladeren en takken écht bewegen

	De server zet alleen Attributes op de decor-parts (SwayX/Y/Z = draaipunt,
	SwayPhase, SwayAmount). Deze client doet de animatie:

	  • verzamelt swayable parts uit Workspace.Chunks
	  • onthoudt hun rust-CFrame
	  • elke frame: draai ze om hun basis met een sinusgolf
	  • alleen binnen Config.Decor.swayRadius van de camera
	  • maximaal 480 parts per frame (performance-plafond)

	Zo kost het de server 0 CPU en ziet het er toch levend uit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

print("[Wind] client gestart")

local DECOR = Config.Decor
if not DECOR.swayEnabled then
	return
end

local MAX_PARTS = 360
local UPDATE_HZ = 30

local entries = {} -- [part] = { rest = CFrame, pivot = Vector3, phase, amount }

local function addPart(part)
	if entries[part] then
		return
	end
	if part:GetAttribute("Sway") ~= true then
		return
	end
	local px = part:GetAttribute("SwayX")
	local py = part:GetAttribute("SwayY")
	local pz = part:GetAttribute("SwayZ")
	if not (px and py and pz) then
		return
	end
	entries[part] = {
		rest = part.CFrame,
		pivot = Vector3.new(px, py, pz),
		phase = part:GetAttribute("SwayPhase") or 0,
		amount = part:GetAttribute("SwayAmount") or 1,
	}
end

local function scan(container)
	for _, descendant in ipairs(container:GetDescendants()) do
		if descendant:IsA("BasePart") then
			addPart(descendant)
		end
	end
end

local chunkFolder = Workspace:WaitForChild("Chunks", 30)
if chunkFolder then
	scan(chunkFolder)
	chunkFolder.DescendantAdded:Connect(function(descendant)
		if descendant:IsA("BasePart") then
			addPart(descendant)
		end
	end)
	chunkFolder.DescendantRemoving:Connect(function(descendant)
		entries[descendant] = nil
	end)
end

local clock = 0
local accumulator = 0
local interval = 1 / UPDATE_HZ

local function update(dt)
	accumulator = accumulator + dt
	if accumulator < interval then
		return
	end
	local step = accumulator
	accumulator = 0
	clock = clock + step

	local focus = camera and camera.CFrame.Position or Vector3.new()
	local radiusSq = DECOR.swayRadius * DECOR.swayRadius
	local budget = MAX_PARTS

	for part, entry in pairs(entries) do
		if budget <= 0 then
			break
		end
		if not part.Parent then
			entries[part] = nil
		else
			-- Vector3 heeft géén MagnitudeSquared (dat is Unity): zelf kwadrateren.
			local gap = part.Position - focus
			if gap.X * gap.X + gap.Y * gap.Y + gap.Z * gap.Z <= radiusSq then
				local angle = math.sin(clock * DECOR.swaySpeed + entry.phase)
					* DECOR.swayAmplitude
					* entry.amount
				local axis = Vector3.new(math.cos(entry.phase), 0, math.sin(entry.phase))
				local rotation = CFrame.fromAxisAngle(axis, angle)
				part.CFrame = CFrame.new(entry.pivot) * rotation * (entry.rest - entry.pivot)
				budget = budget - 1
			end
		end
	end
end

RunService.Heartbeat:Connect(update)
print("[Wind] gras en bladeren waaien (" .. MAX_PARTS .. " parts budget)")
