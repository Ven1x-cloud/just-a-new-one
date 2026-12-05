--[[
	LoadingScreen.client.lua  —  Het laadscherm

	Wat je ziet:
	  • donkere ruimte met sterren en een langzame gloed
	  • de thumbnail (zodra je een asset-ID instelt, zie hieronder)
	  • een voortgangsbalk die ECHT de laadstappen van de server volgt:
	      1/7 remotes      2/7 seed        3/7 spawn + safezone
	      4/7 chunks       5/7 eerste chunks bouwen
	      6/7 effecten     7/7 woorden-database
	  • wisselende tips onderin
	  • fadet pas weg als de server klaar is én de GUI's bestaan

	Thumbnail instellen zonder code: zet in Studio een Attribute op
	ReplicatedStorage met de naam  LoadingImageId  en als waarde
	rbxassetid://JOUW_ID. (Een StringValue met die naam werkt ook.)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")

local Config = require(ReplicatedStorage.shared.Config)
local Remotes = require(ReplicatedStorage.shared.Remotes)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local UI = Config.UI
local LOADING = Config.Loading

print("[Loading] client gestart")

local function resolveImageId()
	-- 1. Attribute op ReplicatedStorage
	local attribute = ReplicatedStorage:GetAttribute("LoadingImageId")
	if type(attribute) == "string" and attribute ~= "" then
		return attribute
	end
	-- 2. StringValue met dezelfde naam
	local value = ReplicatedStorage:FindFirstChild("LoadingImageId")
	if value and value:IsA("StringValue") and value.Value ~= "" then
		return value.Value
	end
	-- 3. Config
	if LOADING.imageId and LOADING.imageId ~= "" then
		return LOADING.imageId
	end
	return nil
end

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingGui"
gui.DisplayOrder = 1000
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Parent = playerGui

local background = Instance.new("Frame")
background.Name = "Background"
background.Size = UDim2.fromScale(1, 1)
background.BackgroundColor3 = Color3.fromRGB(6, 8, 16)
background.BorderSizePixel = 0
background.Parent = gui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(10, 14, 28)),
	ColorSequenceKeypoint.new(0.55, Color3.fromRGB(8, 10, 20)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 10, 30)),
})
gradient.Rotation = 65
gradient.Parent = background

-- sterren
for i = 1, 90 do
	local star = Instance.new("Frame")
	local size = math.random(1, 3)
	star.Size = UDim2.fromOffset(size, size)
	star.Position = UDim2.fromScale(math.random(), math.random())
	star.BackgroundColor3 = Color3.fromRGB(210, 225, 255)
	star.BackgroundTransparency = math.random(20, 65) / 100
	star.BorderSizePixel = 0
	star.Parent = background

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = star

	if i % 4 == 0 then
		TweenService:Create(star, TweenInfo.new(1.2 + math.random() * 1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			BackgroundTransparency = 0.9,
		}):Play()
	end
end

-- titel
local title = Instance.new("TextLabel")
title.Name = "Title"
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.new(0.5, 0, 0.12, 0)
title.Size = UDim2.new(0.8, 0, 0, 64)
title.BackgroundTransparency = 1
title.Font = UI.fontBold
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(235, 242, 255)
title.Text = LOADING.title or "REALITY 10001"
title.Parent = gui

local subtitle = Instance.new("TextLabel")
subtitle.AnchorPoint = Vector2.new(0.5, 0)
subtitle.Position = UDim2.new(0.5, 0, 0.12, 66)
subtitle.Size = UDim2.new(0.8, 0, 0, 22)
subtitle.BackgroundTransparency = 1
subtitle.Font = UI.font
subtitle.TextSize = 16
subtitle.TextColor3 = UI.textDim
subtitle.Text = LOADING.subtitle or ""
subtitle.Parent = gui

-- thumbnail
local imageId = resolveImageId()
local imageFrame = Instance.new("Frame")
imageFrame.Name = "Thumbnail"
imageFrame.AnchorPoint = Vector2.new(0.5, 0)
imageFrame.Position = UDim2.new(0.5, 0, 0.26, 0)
imageFrame.Size = UDim2.new(0.62, 0, 0, 0)
imageFrame.BackgroundColor3 = Color3.fromRGB(16, 18, 30)
imageFrame.BorderSizePixel = 0
imageFrame.ClipsDescendants = true
imageFrame.Parent = gui

local imageCorner = Instance.new("UICorner")
imageCorner.CornerRadius = UDim.new(0, 16)
imageCorner.Parent = imageFrame

local imageStroke = Instance.new("UIStroke")
imageStroke.Color = Color3.fromRGB(90, 200, 255)
imageStroke.Thickness = 1.5
imageStroke.Transparency = 0.55
imageStroke.Parent = imageFrame

if imageId then
	local image = Instance.new("ImageLabel")
	image.Name = "Art"
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = imageId
	image.ScaleType = Enum.ScaleType.Crop
	image.Parent = imageFrame

	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local width = viewport.X * 0.62
	imageFrame.Size = UDim2.fromOffset(width, width * 9 / 16)
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ image })
		end)
	end)
else
	-- geen ID: laat een rustige "scan"-animatie zien
	imageFrame.Size = UDim2.new(0.62, 0, 0.30, 0)
	local hint = Instance.new("TextLabel")
	hint.Size = UDim2.fromScale(1, 1)
	hint.BackgroundTransparency = 1
	hint.Font = UI.mono
	hint.TextSize = 14
	hint.TextColor3 = Color3.fromRGB(120, 140, 170)
	hint.Text = "thumbnail nog niet ingesteld\nReplicatedStorage → Attribute LoadingImageId"
	hint.Parent = imageFrame
end

-- voortgangsbalk
local barBack = Instance.new("Frame")
barBack.Name = "BarBack"
barBack.AnchorPoint = Vector2.new(0.5, 0)
barBack.Position = UDim2.new(0.5, 0, 0.72, 0)
barBack.Size = UDim2.new(0.62, 0, 0, 10)
barBack.BackgroundColor3 = Color3.fromRGB(28, 32, 44)
barBack.BorderSizePixel = 0
barBack.Parent = gui

local barCorner = Instance.new("UICorner")
barCorner.CornerRadius = UDim.new(1, 0)
barCorner.Parent = barBack

local barFill = Instance.new("Frame")
barFill.Name = "Fill"
barFill.Size = UDim2.fromScale(0.02, 1)
barFill.BackgroundColor3 = Color3.fromRGB(90, 200, 255)
barFill.BorderSizePixel = 0
barFill.Parent = barBack

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = barFill

local fillGradient = Instance.new("UIGradient")
fillGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(90, 200, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 120, 255)),
})
fillGradient.Parent = barFill

local stepLabel = Instance.new("TextLabel")
stepLabel.Name = "Step"
stepLabel.AnchorPoint = Vector2.new(0.5, 0)
stepLabel.Position = UDim2.new(0.5, 0, 0.72, 18)
stepLabel.Size = UDim2.new(0.8, 0, 0, 22)
stepLabel.BackgroundTransparency = 1
stepLabel.Font = UI.mono
stepLabel.TextSize = 14
stepLabel.TextColor3 = UI.text
stepLabel.Text = "verbinden…"
stepLabel.Parent = gui

local percentLabel = Instance.new("TextLabel")
percentLabel.Name = "Percent"
percentLabel.AnchorPoint = Vector2.new(0.5, 0)
percentLabel.Position = UDim2.new(0.5, 0, 0.72, -24)
percentLabel.Size = UDim2.new(0.2, 0, 0, 20)
percentLabel.BackgroundTransparency = 1
percentLabel.Font = UI.fontBold
percentLabel.TextSize = 15
percentLabel.TextColor3 = UI.accent
percentLabel.Text = "0%"
percentLabel.Parent = gui

local tip = Instance.new("TextLabel")
tip.Name = "Tip"
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Position = UDim2.new(0.5, 0, 1, -28)
tip.Size = UDim2.new(0.8, 0, 0, 40)
tip.BackgroundTransparency = 1
tip.Font = UI.font
tip.TextSize = 15
tip.TextColor3 = Color3.fromRGB(160, 175, 200)
tip.TextWrapped = true
tip.Text = LOADING.tips and LOADING.tips[1] or ""
tip.Parent = gui

-- tips wisselen
local tipIndex = 1
task.spawn(function()
	while gui.Parent do
		task.wait(4.5)
		if LOADING.tips and #LOADING.tips > 0 then
			tipIndex = tipIndex % #LOADING.tips + 1
			tip.TextTransparency = 1
			TweenService:Create(tip, TweenInfo.new(0.6), { TextTransparency = 0 }):Play()
			tip.Text = LOADING.tips[tipIndex]
		end
	end
end)

-- === voortgang ============================================================
local progress = { index = 0, total = 7 }
local serverReady = false
local startedAt = os.clock()
local finished = false

local function setProgress(index, label, total)
	progress.index = index
	progress.total = total or progress.total
	local ratio = math.clamp(index / progress.total, 0, 1)
	TweenService:Create(barFill, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
		Size = UDim2.fromScale(ratio, 1),
	}):Play()
	percentLabel.Text = string.format("%d%%", math.floor(ratio * 100))
	stepLabel.Text = label or ""
end

local progressEvent = Remotes.get("RemoteEvent", "Boot/Progress")
if progressEvent then
	progressEvent.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then
			return
		end
		if payload.index then
			setProgress(payload.index, payload.label or "", payload.total)
		end
		if payload.state == "ready" then
			serverReady = true
		end
	end)
end

-- Fade alleen eigenschappen die dit object écht heeft.
-- (Een Frame heeft geen ImageTransparency; TweenService gooit daar een fout op
--  en dan bleef het laadscherm staan. Dat is nu onmogelijk.)
local function fade(element, duration, props)
	local filtered = {}
	for key, value in pairs(props) do
		local ok = pcall(function()
			return element[key]
		end)
		if ok then
			filtered[key] = value
		end
	end
	if next(filtered) == nil then
		return
	end
	local ok, tween = pcall(function()
		return TweenService:Create(element, TweenInfo.new(duration), filtered)
	end)
	if ok and tween then
		tween:Play()
	end
end

local destroyed = false

local function destroyNow()
	if destroyed then
		return
	end
	destroyed = true
	if gui and gui.Parent then
		gui:Destroy()
	end
	print("[Loading] klaar, scherm weg")
end

local function fadeOutAndDestroy(duration)
	for _, element in ipairs(gui:GetDescendants()) do
		if element:IsA("TextLabel") or element:IsA("TextButton") or element:IsA("TextBox") then
			fade(element, duration, { TextTransparency = 1, BackgroundTransparency = 1 })
		elseif element:IsA("ImageLabel") or element:IsA("ImageButton") then
			fade(element, duration, { ImageTransparency = 1, BackgroundTransparency = 1 })
		elseif element:IsA("Frame") then
			fade(element, duration, { BackgroundTransparency = 1 })
		elseif element:IsA("UIStroke") then
			fade(element, duration, { Transparency = 1 })
		end
	end
	fade(gui, duration, { Enabled = false })

	-- Destroy hoe dan ook, ook als een tween blijft hangen.
	task.spawn(function()
		task.wait(duration + 0.2)
		destroyNow()
	end)
end

local function tryFinish()
	if finished then
		return
	end
	-- wacht op de GUI's van de andere client-scripts
	local elapsed = 0
	while elapsed < 3 do
		local bar = playerGui:FindFirstChild("RealityBarGui")
		local hud = playerGui:FindFirstChild("HudGui")
		if bar and hud then
			break
		end
		task.wait(0.1)
		elapsed = elapsed + 0.1
	end

	-- minimaal even zichtbaar, ook als de server razendsnel is
	local minimum = LOADING.minDuration or 3
	while os.clock() - startedAt < minimum do
		task.wait(0.05)
	end

	finished = true
	setProgress(progress.total, "klaar — veel plezier", progress.total)

	-- Eerst even blijven staan op 100%, dan rustig wegfaden.
	local hold = LOADING.holdDuration or 1
	if hold > 0 then
		task.wait(hold)
	end

	local duration = LOADING.fadeDuration or 2.5
	fadeOutAndDestroy(duration)
end

-- Noodrem: het laadscherm mag nooit blijven staan, wat er ook misgaat.
task.delay((LOADING.minDuration or 3) + 25, function()
	destroyNow()
end)

task.spawn(function()
	-- wacht op de server (max 15s), dan alsnog doorgaan
	local waited = 0
	while not serverReady and waited < 15 do
		task.wait(0.1)
		waited = waited + 0.1
	end
	tryFinish()
end)

setProgress(0, "verbinden met server…", 7)
