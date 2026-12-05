--[[
	RealityBar.client.lua  —  De GUI waarin je typt

	Stijl (zoals gevraagd):
	  • mat-doorzichtige witte bel met witte rand
	  • zwarte letters erin
	  • daaronder drie donkerrode stippen (charges)
	  • onder de stippen de timer tot de volgende charge
	  • een mini-toetsenbord dat oplicht terwijl je typt

	Belangrijk: er worden GEEN woorden meer gesuggereerd tijdens het typen.
	Je moet zelf op woorden komen. Pas als je op Enter drukt en je typfout is
	dubbelzinnig, krijg je een keuzemenu (dat is de typo-tolerantie, geen hint).

	  Interface-namen (blijven gelijk, zie docs/PROJECT_MAP.md):
	    RealityBarGui.Panel.Input, .Charges.Pip1..3, .Keyboard, .Hints, .Toast
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.shared.Config)
local Remotes = require(ReplicatedStorage.shared.Remotes)

print("[RealityBar] client gestart")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local castEvent = Remotes.get("RemoteEvent", "RealityBar/Cast")
local resultEvent = Remotes.get("RemoteEvent", "RealityBar/Result")
local chargesEvent = Remotes.get("RemoteEvent", "RealityBar/Charges")
local stateEvent = Remotes.get("RemoteEvent", "Player/State")
local announceEvent = Remotes.get("RemoteEvent", "Effects/Announce")

local UI = Config.UI

local PANEL_WIDTH = 540
local PANEL_HEIGHT = 224
local KEY_SIZE = 20
local KEY_GAP = 4
local KEY_STEP = KEY_SIZE + KEY_GAP

-- === GUI bouwen ============================================================
local gui = Instance.new("ScreenGui")
gui.Name = "RealityBarGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- zachte schaduw onder de bel
local shadow = Instance.new("Frame")
shadow.Name = "PanelShadow"
shadow.AnchorPoint = Vector2.new(0.5, 1)
shadow.Position = UDim2.new(0.5, 2, 1, -20)
shadow.Size = UDim2.fromOffset(PANEL_WIDTH + 8, PANEL_HEIGHT)
shadow.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
shadow.BackgroundTransparency = 0.62
shadow.BorderSizePixel = 0
shadow.ZIndex = 1
shadow.Parent = gui

local shadowCorner = Instance.new("UICorner")
shadowCorner.CornerRadius = UDim.new(0, 20)
shadowCorner.Parent = shadow

-- de mat-doorzichtige bel
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(0.5, 1)
panel.Position = UDim2.new(0.5, 0, 1, -24)
panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
panel.BackgroundColor3 = UI.frost
panel.BackgroundTransparency = UI.frostTransparency
panel.BorderSizePixel = 0
panel.ZIndex = 2
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 18)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Name = "WhiteBorder"
stroke.Color = UI.strokeWhite
stroke.Thickness = 2
stroke.Transparency = 0.05
stroke.Parent = panel

local glass = Instance.new("UIGradient")
glass.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 228, 238)),
})
glass.Rotation = 90
glass.Parent = panel

-- kopregel
local header = Instance.new("TextLabel")
header.Name = "Header"
header.Position = UDim2.fromOffset(20, 10)
header.Size = UDim2.fromOffset(220, 16)
header.BackgroundTransparency = 1
header.Font = UI.mono
header.TextSize = 11
header.TextColor3 = UI.inkSoft
header.TextXAlignment = Enum.TextXAlignment.Left
header.Text = "REALITY BAR   ·   typ zelf een woord"
header.ZIndex = 3
header.Parent = panel

local levelLabel = Instance.new("TextLabel")
levelLabel.Name = "Level"
levelLabel.AnchorPoint = Vector2.new(1, 0)
levelLabel.Position = UDim2.new(1, -20, 0, 10)
levelLabel.Size = UDim2.fromOffset(280, 16)
levelLabel.BackgroundTransparency = 1
levelLabel.Font = UI.fontBold
levelLabel.TextSize = 12
levelLabel.TextColor3 = UI.ink
levelLabel.TextXAlignment = Enum.TextXAlignment.Right
levelLabel.Text = "WORD LEVEL 0"
levelLabel.ZIndex = 3
levelLabel.Parent = panel

-- invoerveld: zwarte letters
local input = Instance.new("TextBox")
input.Name = "Input"
input.Position = UDim2.fromOffset(20, 32)
input.Size = UDim2.new(1, -40, 0, 46)
input.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
input.BackgroundTransparency = 0.45
input.BorderSizePixel = 0
input.Font = UI.fontBold
input.TextSize = 22
input.TextColor3 = UI.ink
input.PlaceholderText = "typ een woord…"
input.PlaceholderColor3 = UI.inkSoft
input.Text = ""
input.ClearTextOnFocus = false
input.TextXAlignment = Enum.TextXAlignment.Left
input.ZIndex = 3
input.Parent = panel

local inputCorner = Instance.new("UICorner")
inputCorner.CornerRadius = UDim.new(0, 10)
inputCorner.Parent = input

local inputStroke = Instance.new("UIStroke")
inputStroke.Name = "FieldBorder"
inputStroke.Color = UI.strokeWhite
inputStroke.Thickness = 1.5
inputStroke.Transparency = 0.15
inputStroke.Parent = input

local inputPadding = Instance.new("UIPadding")
inputPadding.PaddingLeft = UDim.new(0, 14)
inputPadding.PaddingRight = UDim.new(0, 14)
inputPadding.Parent = input

-- charges: donkerrode stippen
local chargesFrame = Instance.new("Frame")
chargesFrame.Name = "Charges"
chargesFrame.Position = UDim2.fromOffset(20, 88)
chargesFrame.Size = UDim2.fromOffset(200, 16)
chargesFrame.BackgroundTransparency = 1
chargesFrame.ZIndex = 3
chargesFrame.Parent = panel

local pips = {}
for i = 1, Config.RealityBar.maxCharges do
	local pip = Instance.new("Frame")
	pip.Name = "Pip" .. i
	pip.Position = UDim2.fromOffset((i - 1) * 26, 0)
	pip.Size = UDim2.fromOffset(15, 15)
	pip.BackgroundColor3 = UI.chargeDot
	pip.BorderSizePixel = 0
	pip.ZIndex = 3
	pip.Parent = chargesFrame

	local pipCorner = Instance.new("UICorner")
	pipCorner.CornerRadius = UDim.new(1, 0)
	pipCorner.Parent = pip

	local pipStroke = Instance.new("UIStroke")
	pipStroke.Name = "DotBorder"
	pipStroke.Color = UI.strokeWhite
	pipStroke.Thickness = 1
	pipStroke.Transparency = 0.25
	pipStroke.Parent = pip

	pips[i] = pip
end

-- timer onder de stippen
local cooldownLabel = Instance.new("TextLabel")
cooldownLabel.Name = "Cooldown"
cooldownLabel.Position = UDim2.fromOffset(20, 106)
cooldownLabel.Size = UDim2.fromOffset(320, 16)
cooldownLabel.BackgroundTransparency = 1
cooldownLabel.Font = UI.mono
cooldownLabel.TextSize = 12
cooldownLabel.TextColor3 = UI.chargeDot
cooldownLabel.TextXAlignment = Enum.TextXAlignment.Left
cooldownLabel.Text = ""
cooldownLabel.ZIndex = 3
cooldownLabel.Parent = panel

-- === mini-toetsenbord ======================================================
local keyboard = Instance.new("Frame")
keyboard.Name = "Keyboard"
keyboard.Position = UDim2.fromOffset(20, 126)
keyboard.Size = UDim2.fromOffset(PANEL_WIDTH - 40, 70)
keyboard.BackgroundTransparency = 1
keyboard.ZIndex = 3
keyboard.Parent = panel

local keyFrames = {}
local keyLabels = {}

local function makeKey(letter, x, y, width)
	local key = Instance.new("Frame")
	key.Name = "Key_" .. letter
	key.Position = UDim2.fromOffset(x, y)
	key.Size = UDim2.fromOffset(width or KEY_SIZE, KEY_SIZE)
	key.BackgroundColor3 = UI.ink
	key.BackgroundTransparency = 0.62
	key.BorderSizePixel = 0
	key.ZIndex = 3
	key.Parent = keyboard

	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 5)
	keyCorner.Parent = key

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = UI.fontBold
	label.TextSize = 11
	label.TextColor3 = Color3.fromRGB(245, 246, 250)
	label.Text = letter
	label.ZIndex = 4
	label.Parent = key

	keyFrames[letter] = key
	keyLabels[letter] = label
	return key
end

local ROW1 = "QWERTYUIOP"
local ROW2 = "ASDFGHJKL"
local ROW3 = "ZXCVBNM"

for index = 1, #ROW1 do
	makeKey(ROW1:sub(index, index), (index - 1) * KEY_STEP, 0)
end
for index = 1, #ROW2 do
	makeKey(ROW2:sub(index, index), (index - 1) * KEY_STEP + 12, KEY_STEP)
end
for index = 1, #ROW3 do
	makeKey(ROW3:sub(index, index), (index - 1) * KEY_STEP + 30, KEY_STEP * 2)
end

local backspaceKey = makeKey("⌫", 30 + #ROW3 * KEY_STEP, KEY_STEP * 2, 30)
local enterKey = makeKey("⏎", 30 + #ROW3 * KEY_STEP + 34, KEY_STEP * 2, 44)

local function flashKey(name)
	local key = keyFrames[name]
	if not key then
		return
	end
	local label = keyLabels[name]
	key.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	key.BackgroundTransparency = 0
	if label then
		label.TextColor3 = UI.ink
	end
	task.delay(0.09, function()
		if not key.Parent then
			return
		end
		TweenService:Create(key, TweenInfo.new(0.26, Enum.EasingStyle.Quad), {
			BackgroundTransparency = 0.62,
		}):Play()
		TweenService:Create(key, TweenInfo.new(0.26), {
			BackgroundColor3 = UI.ink,
		}):Play()
		if label then
			TweenService:Create(label, TweenInfo.new(0.26), {
				TextColor3 = Color3.fromRGB(245, 246, 250),
			}):Play()
		end
	end)
end

-- hints (alleen ná een cast, nooit tijdens het typen)
local hints = Instance.new("Frame")
hints.Name = "Hints"
hints.Position = UDim2.fromOffset(20, 204)
hints.Size = UDim2.new(1, -40, 0, 0)
hints.BackgroundTransparency = 1
hints.ClipsDescendants = true
hints.ZIndex = 3
hints.Parent = panel

local hintsLayout = Instance.new("UIListLayout")
hintsLayout.Padding = UDim.new(0, 4)
hintsLayout.SortOrder = Enum.SortOrder.LayoutOrder
hintsLayout.Parent = hints

-- toast: pill boven de bel
local toast = Instance.new("TextLabel")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 1)
toast.Position = UDim2.new(0.5, 0, 1, -252)
toast.Size = UDim2.fromOffset(PANEL_WIDTH, 32)
toast.BackgroundColor3 = UI.frost
toast.BackgroundTransparency = 1
toast.Font = UI.fontBold
toast.TextSize = 15
toast.TextColor3 = UI.ink
toast.TextTransparency = 1
toast.Text = ""
toast.ZIndex = 5
toast.Parent = gui

local toastCorner = Instance.new("UICorner")
toastCorner.CornerRadius = UDim.new(0, 9)
toastCorner.Parent = toast

local toastStroke = Instance.new("UIStroke")
toastStroke.Color = UI.strokeWhite
toastStroke.Thickness = 1.5
toastStroke.Transparency = 0.1
toastStroke.Parent = toast

-- fuzzy badge
local fuzzyBadge = Instance.new("TextLabel")
fuzzyBadge.Name = "FuzzyBadge"
fuzzyBadge.AnchorPoint = Vector2.new(0.5, 1)
fuzzyBadge.Position = UDim2.new(0.5, 0, 1, -290)
fuzzyBadge.Size = UDim2.fromOffset(320, 24)
fuzzyBadge.BackgroundColor3 = UI.frost
fuzzyBadge.BackgroundTransparency = 1
fuzzyBadge.Font = UI.mono
fuzzyBadge.TextSize = 12
fuzzyBadge.TextColor3 = UI.chargeDot
fuzzyBadge.Text = ""
fuzzyBadge.ZIndex = 5
fuzzyBadge.Parent = gui

local fuzzyCorner = Instance.new("UICorner")
fuzzyCorner.CornerRadius = UDim.new(0, 7)
fuzzyCorner.Parent = fuzzyBadge

-- === staat ================================================================
-- typing-detectie (gebruikt door de remote-handler én het toetsenbord)
local lastText = ""
local suppressFlash = false

local state = {
	charges = Config.RealityBar.maxCharges,
	maxCharges = Config.RealityBar.maxCharges,
	wordLevel = 0,
	xp = 0,
	xpToNext = 100,
	cooldown = 0,
	suggestions = {},
	selected = 0,
	resultLock = 0,
}

local function refreshCharges()
	for i, pip in ipairs(pips) do
		local filled = i <= state.charges
		pip.BackgroundColor3 = filled and UI.chargeDot or UI.chargeDotEmpty
		pip.BackgroundTransparency = filled and 0 or 0.6
	end

	if state.cooldown > 0 then
		cooldownLabel.Text = string.format("volgende charge over %.1fs   ·   %d/%d", state.cooldown, state.charges, state.maxCharges)
		cooldownLabel.TextColor3 = UI.chargeDot
	else
		cooldownLabel.Text = string.format("charges klaar   ·   %d/%d", state.charges, state.maxCharges)
		cooldownLabel.TextColor3 = UI.inkSoft
	end
end

local function setToast(text, color, holdSeconds)
	toast.Text = text
	toast.TextColor3 = color or UI.ink
	toast.BackgroundTransparency = 0.15
	toast.TextTransparency = 0
	TweenService:Create(toast, TweenInfo.new(0.25), { TextTransparency = 0, BackgroundTransparency = 0.15 }):Play()
	task.delay(holdSeconds or 3, function()
		TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	end)
end

local function clearHints()
	for _, child in ipairs(hints:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	hints.Size = UDim2.new(1, -40, 0, 0)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
	shadow.Size = UDim2.fromOffset(PANEL_WIDTH + 8, PANEL_HEIGHT)
	toast.Position = UDim2.new(0.5, 0, 1, -252)
	fuzzyBadge.Position = UDim2.new(0.5, 0, 1, -290)
end

local function choose(index)
	local suggestion = state.suggestions[index]
	if not suggestion then
		return
	end
	if suggestion.locked then
		setToast(string.format("«%s» is nog op slot (Word Level %d)", suggestion.slug, suggestion.level), UI.chargeDot)
		return
	end
	input.Text = suggestion.slug
	state.selected = index
	flashKey("⏎")
	if castEvent then
		castEvent:FireServer(suggestion.slug)
	end
end

local function renderHints(matches)
	clearHints()
	state.suggestions = matches or {}
	if #state.suggestions == 0 then
		return
	end

	-- maximaal 4 rijen: dat past bij de toetsen 1-4 en bij de paneelhoogte
	for i = 1, math.min(#state.suggestions, 4) do
		local match = state.suggestions[i]
		local row = Instance.new("TextButton")
		row.Name = "Hint" .. i
		row.Size = UDim2.new(1, 0, 0, 32)
		row.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		row.BackgroundTransparency = 0.35
		row.BorderSizePixel = 0
		row.AutoButtonColor = true
		row.Font = UI.font
		row.TextSize = 14
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = match.locked and UI.chargeDot or UI.ink
		row.Text = string.format("  [%d]  %s   ·   %s%s", i, match.slug, match.persona or "",
			match.locked and string.format("   (slot · Lv.%d)", match.level) or "")
		row.LayoutOrder = i
		row.ZIndex = 4
		row.Parent = hints

		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = row

		row.MouseButton1Click:Connect(function()
			choose(i)
		end)
	end

	local height = math.min(#state.suggestions, 4) * 36
	hints.Size = UDim2.new(1, -40, 0, height)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT + height + 6)
	shadow.Size = UDim2.fromOffset(PANEL_WIDTH + 8, PANEL_HEIGHT + height + 6)
	toast.Position = UDim2.new(0.5, 0, 1, -(PANEL_HEIGHT + height + 28))
	fuzzyBadge.Position = UDim2.new(0.5, 0, 1, -(PANEL_HEIGHT + height + 66))
end

-- === remote handlers ======================================================
if resultEvent then
	resultEvent.OnClientEvent:Connect(function(payload)
		if payload.status == "cast" then
			state.charges = math.max(0, state.charges - 1)
			state.cooldown = Config.RealityBar.chargeRegen
			refreshCharges()
			clearHints()
			suppressFlash = true
			input.Text = ""
			suppressFlash = false
			lastText = ""

			local word = payload.word or {}
			setToast(string.format("«%s»  %s", word.slug or "?", word.persona or ""), UI.ink, 2.5)

			if payload.fuzzy then
				fuzzyBadge.Text = string.format("fuzzy match  %.0f%%  →  %s", (payload.score or 0) * 100, word.slug or "?")
				fuzzyBadge.BackgroundTransparency = 0.15
				fuzzyBadge.TextTransparency = 0
				task.delay(4, function()
					TweenService:Create(fuzzyBadge, TweenInfo.new(0.6), {
						BackgroundTransparency = 1,
						TextTransparency = 1,
					}):Play()
				end)
			end
		elseif payload.status == "suggest" then
			renderHints(payload.matches)
			setToast("Bedoelde je een van deze? (1-4)", UI.chargeDot, 4)
		elseif payload.status == "locked" then
			setToast(payload.message or "Nog op slot.", UI.chargeDot, 3)
		elseif payload.status == "nocharge" then
			setToast("Geen charges — wacht op je cooldown.", UI.chargeDot, 2)
			state.charges = 0
			refreshCharges()
		elseif payload.status == "error" then
			setToast(payload.message or "Er ging iets mis.", UI.chargeDot, 3)
		else
			setToast(payload.message or "Geen match.", UI.inkSoft, 2)
		end
	end)
end

if stateEvent then
	stateEvent.OnClientEvent:Connect(function(data)
		if data.kind == "sync" then
			state.wordLevel = data.wordLevel or 0
			state.charges = data.charges or state.charges
			state.cooldown = data.secondsToCharge or 0
			levelLabel.Text = string.format("WORD LEVEL %d   ·   xp %d/%d", state.wordLevel, data.xp or 0, data.xpToNext or 100)
			refreshCharges()
		elseif data.kind == "levelup" then
			setToast(data.text, UI.ink, 4)
		end
	end)
end

if announceEvent then
	announceEvent.OnClientEvent:Connect(function(data)
		if data.playerName ~= player.Name then
			setToast(string.format("%s gebruikte «%s»", data.playerName, data.slug), UI.chargeDot, 2.5)
		end
	end)
end

-- === toetsenbord-animatie =================================================
input:GetPropertyChangedSignal("Text"):Connect(function()
	if suppressFlash then
		return
	end
	local text = input.Text
	if #text > #lastText then
		local added = text:sub(#lastText + 1, #text)
		for char in string.gmatch(added, "%a") do
			flashKey(string.upper(char))
		end
	elseif #text < #lastText then
		flashKey("⌫")
	end
	lastText = text
end)

input.Focused:Connect(function()
	TweenService:Create(inputStroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
end)

input.FocusLost:Connect(function(enterPressed)
	TweenService:Create(inputStroke, TweenInfo.new(0.2), { Transparency = 0.15 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.2), { Transparency = 0.05 }):Play()
	if enterPressed then
		flashKey("⏎")
		local text = input.Text
		if text ~= "" and castEvent then
			castEvent:FireServer(text)
			state.resultLock = os.clock() + Config.RealityBar.castLockout
		end
	end
end)

-- 1-4 kiest een suggestie (alleen zichtbaar na een dubbelzinnige cast)
local choiceKeys = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
}

UserInputService.InputBegan:Connect(function(inputObject, processed)
	if processed then
		return
	end
	local index = choiceKeys[inputObject.KeyCode]
	if index then
		choose(index)
	end
end)

-- soepele cooldown-teller
RunService.RenderStepped:Connect(function(dt)
	if state.cooldown > 0 then
		state.cooldown = math.max(0, state.cooldown - dt)
		if math.floor(state.cooldown * 10) % 2 == 0 then
			refreshCharges()
		end
	end
end)

refreshCharges()
print("[RealityBar] GUI klaar. Typ zelf een woord — Enter = casten, 1-4 = keuze bij twijfel.")
