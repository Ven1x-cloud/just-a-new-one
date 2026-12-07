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
local TweenService = game:GetService("TweenService")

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

-- === winkel-knop (rechtsboven) ============================================
-- Zelfde stijl als de Reality Bar: mat-doorzichtig wit, witte rand, zwarte letters.
-- De inhoud van de winkel komt in stage 4; de knop doet nu al iets zichtbaars.
local shopButton = Instance.new("TextButton")
shopButton.Name = "ShopButton"
shopButton.AnchorPoint = Vector2.new(1, 0)
shopButton.Position = UDim2.new(1, -16, 0, 16)
shopButton.Size = UDim2.fromOffset(136, 46)
shopButton.BackgroundColor3 = UI.frost
shopButton.BackgroundTransparency = 0.16
shopButton.BorderSizePixel = 0
shopButton.AutoButtonColor = false
shopButton.Font = UI.fontBold
shopButton.TextSize = 15
shopButton.TextColor3 = UI.ink
shopButton.Text = Config.Shop.label .. "   ▸"
shopButton.Parent = gui

local shopCorner = Instance.new("UICorner")
shopCorner.CornerRadius = UDim.new(0, 12)
shopCorner.Parent = shopButton

local shopStroke = Instance.new("UIStroke")
shopStroke.Color = UI.strokeWhite
shopStroke.Thickness = 2
shopStroke.Transparency = 0.08
shopStroke.Parent = shopButton

local shopGlass = Instance.new("UIGradient")
shopGlass.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 230, 240)),
})
shopGlass.Rotation = 90
shopGlass.Parent = shopButton

-- klein donkerrode puntje als "er is nog niets gekocht"-indicator
local shopDot = Instance.new("Frame")
shopDot.Name = "Dot"
shopDot.AnchorPoint = Vector2.new(1, 0)
shopDot.Position = UDim2.new(1, -10, 0, 10)
shopDot.Size = UDim2.fromOffset(8, 8)
shopDot.BackgroundColor3 = UI.chargeDot
shopDot.BorderSizePixel = 0
shopDot.Parent = shopButton

local shopDotCorner = Instance.new("UICorner")
shopDotCorner.CornerRadius = UDim.new(1, 0)
shopDotCorner.Parent = shopDot

shopButton.MouseEnter:Connect(function()
	TweenService:Create(shopButton, TweenInfo.new(0.15), { BackgroundTransparency = 0.04 }):Play()
end)

shopButton.MouseLeave:Connect(function()
	TweenService:Create(shopButton, TweenInfo.new(0.2), { BackgroundTransparency = 0.16 }):Play()
end)

-- testknop: spawnt een NPC met een paar random woorden (alleen voor testen)
local spawnNpcEvent = Remotes.get("RemoteEvent", "Debug/SpawnNpc")

local npcButton = Instance.new("TextButton")
npcButton.Name = "NpcButton"
npcButton.AnchorPoint = Vector2.new(1, 0)
npcButton.Position = UDim2.new(1, -16, 0, 70)
npcButton.Size = UDim2.fromOffset(136, 38)
npcButton.BackgroundColor3 = UI.frost
npcButton.BackgroundTransparency = 0.16
npcButton.BorderSizePixel = 0
npcButton.AutoButtonColor = false
npcButton.Font = UI.fontBold
npcButton.TextSize = 14
npcButton.TextColor3 = UI.ink
npcButton.Text = "NPC   +"
npcButton.Parent = gui

local npcCorner = Instance.new("UICorner")
npcCorner.CornerRadius = UDim.new(0, 12)
npcCorner.Parent = npcButton

local npcStroke = Instance.new("UIStroke")
npcStroke.Color = UI.strokeWhite
npcStroke.Thickness = 2
npcStroke.Transparency = 0.08
npcStroke.Parent = npcButton

npcButton.MouseButton1Click:Connect(function()
	if spawnNpcEvent then
		spawnNpcEvent:FireServer()
		print("[Test] NPC-spawn aangevraagd")
		npcButton.Text = "NPC   …"
		task.delay(0.8, function()
			npcButton.Text = "NPC   +"
		end)
	else
		warn("[Test] Debug/SpawnNpc remote niet gevonden")
	end
end)

shopButton.MouseButton1Click:Connect(function()
	print("[Shop] knop ingedrukt — inhoud komt in stage 4")
	shopButton.Text = Config.Shop.hint
	TweenService:Create(shopButton, TweenInfo.new(0.12), { BackgroundTransparency = 0 }):Play()
	task.delay(1.4, function()
		shopButton.Text = Config.Shop.label .. "   ▸"
		TweenService:Create(shopButton, TweenInfo.new(0.3), { BackgroundTransparency = 0.16 }):Play()
	end)
end)

-- === snelheidsmeter (alleen zichtbaar als je in een voertuig zit) ==========
-- Frost-balkje rechtsonder met de echte snelheid van het voertuig, zodat je
-- tijdens het rijden ziet hoe hard je gaat (geen losse "classic speed GUI").
local speedo = Instance.new("Frame")
speedo.Name = "Speedometer"
speedo.AnchorPoint = Vector2.new(1, 1)
speedo.Position = UDim2.new(1, -16, 1, -16)
speedo.Size = UDim2.fromOffset(150, 54)
speedo.BackgroundColor3 = UI.frost
speedo.BackgroundTransparency = 0.16
speedo.BorderSizePixel = 0
speedo.Visible = false
speedo.Parent = gui

local speedoCorner = Instance.new("UICorner")
speedoCorner.CornerRadius = UDim.new(0, 14)
speedoCorner.Parent = speedo

local speedoStroke = Instance.new("UIStroke")
speedoStroke.Color = UI.strokeWhite
speedoStroke.Thickness = 2
speedoStroke.Transparency = 0.1
speedoStroke.Parent = speedo

local speedoValue = Instance.new("TextLabel")
speedoValue.Name = "Value"
speedoValue.Position = UDim2.fromOffset(10, 6)
speedoValue.Size = UDim2.fromOffset(130, 28)
speedoValue.BackgroundTransparency = 1
speedoValue.Font = UI.fontBold
speedoValue.TextSize = 24
speedoValue.TextColor3 = UI.ink
speedoValue.TextXAlignment = Enum.TextXAlignment.Left
speedoValue.Text = "0"
speedoValue.Parent = speedo

local speedoUnit = Instance.new("TextLabel")
speedoUnit.Name = "Unit"
speedoUnit.Position = UDim2.new(1, -44, 0, 14)
speedoUnit.Size = UDim2.fromOffset(38, 14)
speedoUnit.BackgroundTransparency = 1
speedoUnit.Font = UI.fontBold
speedoUnit.TextSize = 11
speedoUnit.TextColor3 = UI.textDim
speedoUnit.Text = "km/h"
speedoUnit.Parent = speedo

local speedoBarBack = Instance.new("Frame")
speedoBarBack.Position = UDim2.fromOffset(10, 38)
speedoBarBack.Size = UDim2.fromOffset(130, 8)
speedoBarBack.BackgroundColor3 = Color3.fromRGB(210, 214, 224)
speedoBarBack.BorderSizePixel = 0
speedoBarBack.Parent = speedo

local speedoBarCorner = Instance.new("UICorner")
speedoBarCorner.CornerRadius = UDim.new(0, 4)
speedoBarCorner.Parent = speedoBarBack

local speedoFill = Instance.new("Frame")
speedoFill.Name = "Fill"
speedoFill.Size = UDim2.fromScale(0, 1)
speedoFill.BackgroundColor3 = UI.chargeDot or Color3.fromRGB(150, 30, 40)
speedoFill.BorderSizePixel = 0
speedoFill.Parent = speedoBarBack

local speedoFillCorner = Instance.new("UICorner")
speedoFillCorner.CornerRadius = UDim.new(0, 4)
speedoFillCorner.Parent = speedoFill

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		speedo.Visible = false
		return
	end
	local seat = humanoid.SeatPart
	if seat and seat:IsA("VehicleSeat") then
		local assembly = seat.AssemblyLinearVelocity
		local speed = math.floor(assembly.Magnitude * 3.2)
		speedo.Visible = true
		speedoValue.Text = tostring(speed)
		speedoFill.Size = UDim2.fromScale(math.clamp(assembly.Magnitude / 120, 0, 1), 1)
	else
		speedo.Visible = false
	end
end)
