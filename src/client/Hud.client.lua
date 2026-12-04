--[[
	Hud.client.lua  —  Level, valuta, seed en actieve buffs

	Kleine GUI linksboven:
	  • Word Level + xp-balk
	  • kills / currency
	  • "Sector X,Y · lokaal ..."  (Virtual Sector Coordinates)
	  • buff-chips (kleur per element) zolang een buff loopt
	  • zone-indicator: "SAFEZONE" zodra je binnen 50 studs van spawn staat
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.shared.Config)
local Remotes = require(ReplicatedStorage.shared.Remotes)

print("[Hud] client gestart")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local UI = Config.UI

local gui = Instance.new("ScreenGui")
gui.Name = "HudGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local function makeFrame(name, position, size, parent)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = UI.panel
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	frame.Parent = parent or gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	return frame
end

-- level-paneel
local levelPanel = makeFrame("LevelPanel", UDim2.fromOffset(16, 16), UDim2.fromOffset(240, 76))

local levelText = Instance.new("TextLabel")
levelText.Name = "LevelText"
levelText.Position = UDim2.fromOffset(14, 8)
levelText.Size = UDim2.fromOffset(200, 24)
levelText.BackgroundTransparency = 1
levelText.Font = UI.fontBold
levelText.TextSize = 17
levelText.TextColor3 = UI.text
levelText.TextXAlignment = Enum.TextXAlignment.Left
levelText.Text = "Word Level 0"
levelText.Parent = levelPanel

local xpBack = Instance.new("Frame")
xpBack.Name = "XpBack"
xpBack.Position = UDim2.fromOffset(14, 38)
xpBack.Size = UDim2.fromOffset(212, 10)
xpBack.BackgroundColor3 = UI.panelLight
xpBack.BorderSizePixel = 0
xpBack.Parent = levelPanel

local xpBackCorner = Instance.new("UICorner")
xpBackCorner.CornerRadius = UDim.new(0, 5)
xpBackCorner.Parent = xpBack

local xpFill = Instance.new("Frame")
xpFill.Name = "XpFill"
xpFill.Size = UDim2.fromScale(0, 1)
xpFill.BackgroundColor3 = UI.accent
xpFill.BorderSizePixel = 0
xpFill.Parent = xpBack

local xpFillCorner = Instance.new("UICorner")
xpFillCorner.CornerRadius = UDim.new(0, 5)
xpFillCorner.Parent = xpFill

local infoText = Instance.new("TextLabel")
infoText.Name = "Info"
infoText.Position = UDim2.fromOffset(14, 52)
infoText.Size = UDim2.fromOffset(212, 18)
infoText.BackgroundTransparency = 1
infoText.Font = UI.mono
infoText.TextSize = 12
infoText.TextColor3 = UI.textDim
infoText.TextXAlignment = Enum.TextXAlignment.Left
infoText.Text = "kills 0  ·  geld 0"
infoText.Parent = levelPanel

-- wereld-paneel
local worldPanel = makeFrame("WorldPanel", UDim2.fromOffset(16, 100), UDim2.fromOffset(240, 30))
worldPanel.BackgroundTransparency = 0.35

local worldText = Instance.new("TextLabel")
worldText.Name = "World"
worldText.Size = UDim2.fromScale(1, 1)
worldText.BackgroundTransparency = 1
worldText.Font = UI.mono
worldText.TextSize = 12
worldText.TextColor3 = UI.textDim
worldText.Text = "Sector 0,0"
worldText.Parent = worldPanel

-- safezone badge
local safeBadge = Instance.new("TextLabel")
safeBadge.Name = "SafeZone"
safeBadge.AnchorPoint = Vector2.new(0.5, 0)
safeBadge.Position = UDim2.new(0.5, 0, 0, 16)
safeBadge.Size = UDim2.fromOffset(180, 30)
safeBadge.BackgroundColor3 = Color3.fromRGB(120, 80, 255)
safeBadge.BackgroundTransparency = 0.35
safeBadge.Font = UI.fontBold
safeBadge.TextSize = 14
safeBadge.TextColor3 = Color3.fromRGB(230, 220, 255)
safeBadge.Text = "SAFEZONE · 0 schade"
safeBadge.Visible = false
safeBadge.Parent = gui

local safeCorner = Instance.new("UICorner")
safeCorner.CornerRadius = UDim.new(0, 8)
safeCorner.Parent = safeBadge

-- buff-chips
local buffFrame = Instance.new("Frame")
buffFrame.Name = "Buffs"
buffFrame.Position = UDim2.fromOffset(16, 138)
buffFrame.Size = UDim2.fromOffset(240, 24)
buffFrame.BackgroundTransparency = 1
buffFrame.Parent = gui

local buffLayout = Instance.new("UIListLayout")
buffLayout.FillDirection = Enum.FillDirection.Horizontal
buffLayout.Padding = UDim.new(0, 6)
buffLayout.Parent = buffFrame

local state = { wordLevel = 0, xp = 0, xpToNext = 100, kills = 0, currency = 0 }
local seedInfo = { seed = 0, safezone = 50 }

local stateEvent = Remotes.get("RemoteEvent", "Player/State")
if stateEvent then
	stateEvent.OnClientEvent:Connect(function(data)
		if data.kind ~= "sync" then
			return
		end
		state = data
		levelText.Text = string.format("Word Level %d", data.wordLevel or 0)
		xpFill.Size = UDim2.fromScale(math.clamp((data.xp or 0) / math.max(data.xpToNext or 1, 1), 0, 1), 1)
		infoText.Text = string.format("kills %d  ·  geld %d", data.kills or 0, data.currency or 0)
	end)
end

local seedEvent = Remotes.get("RemoteEvent", "World/Seed")
if seedEvent then
	seedEvent.OnClientEvent:Connect(function(data)
		seedInfo = data or seedInfo
		worldText.Text = string.format("Seed %d  ·  chunk %d", seedInfo.seed or 0, seedInfo.chunkSize or 0)
	end)
end

local function updateBuffs()
	for _, child in ipairs(buffFrame:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local element = player:GetAttribute("BuffElement")
	if not element then
		return
	end
	local chip = Instance.new("TextLabel")
	chip.BackgroundColor3 = UI.accentWarm
	chip.BackgroundTransparency = 0.3
	chip.Font = UI.fontBold
	chip.TextSize = 12
	chip.TextColor3 = Color3.fromRGB(30, 20, 10)
	chip.Size = UDim2.fromOffset(96, 22)
	chip.Text = string.upper(element)
	chip.Parent = buffFrame

	local chipCorner = Instance.new("UICorner")
	chipCorner.CornerRadius = UDim.new(0, 6)
	chipCorner.Parent = chip
end

local lastBuffCheck = 0
RunService.Heartbeat:Connect(function(dt)
	lastBuffCheck = lastBuffCheck + dt
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")

	if hrp then
		local position = hrp.Position
		local inZone = (Vector2.new(position.X, position.Z)).Magnitude <= (seedInfo.safezone or 50)
		safeBadge.Visible = inZone

		if lastBuffCheck > 1 then
			local sectorX = math.floor(position.X / 1000000)
			local sectorZ = math.floor(position.Z / 1000000)
			local localX = math.floor(position.X - sectorX * 1000000)
			local localZ = math.floor(position.Z - sectorZ * 1000000)
			worldText.Text = string.format("Sector %d,%d · lokaal %d,%d", sectorX, sectorZ, localX, localZ)
		end
	end

	if lastBuffCheck > 0.5 then
		lastBuffCheck = 0
		updateBuffs()
	end
end)
