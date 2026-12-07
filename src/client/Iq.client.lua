--[[
	Iq.client.lua  —  De blauwe "iq"/"hack"/"cheat" HUD

	Wat je ziet, schaalt met Word Level (attribuut IqLevel):
	  Lv.0  : tags op gespawnde objecten + eigen typed-tekst boven hoofden
	          + 7.5-stud movement trail achter spelers
	  Lv.3  : idem + zichtbare GUI-interacties (wie opent wat)
	  Lv.6  : + kracht-vectoren van tornado's/blackholes + resterende duur
	  Lv.8  : + X-Ray door muren (Highlight op spelers/voertuigen)
	  Lv.10+: + vliegsnelheid-boost en speed-slider boven 6x

	De client leest alleen Attributes; de server beslist wat waar is.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.shared.Config)
local UI = Config.UI

print("[Iq] client gestart")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local gui = Instance.new("ScreenGui")
gui.Name = "IqGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -16, 0, 130) -- onder de SHOP/NPC-knoppen
panel.Size = UDim2.fromOffset(300, 190)
panel.BackgroundColor3 = Color3.fromRGB(6, 18, 30)
panel.BackgroundTransparency = 0.15
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(80, 200, 255)
stroke.Thickness = 1.2
stroke.Transparency = 0.3
stroke.Parent = panel

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Position = UDim2.fromOffset(12, 8)
title.Size = UDim2.fromOffset(276, 22)
title.BackgroundTransparency = 1
title.Font = Enum.Font.Code
title.TextSize = 15
title.TextColor3 = Color3.fromRGB(120, 220, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "IQ · TACTICAL OVERLAY"
title.Parent = panel

local body = Instance.new("TextLabel")
body.Name = "Body"
body.Position = UDim2.fromOffset(12, 32)
body.Size = UDim2.fromOffset(276, 148)
body.BackgroundTransparency = 1
body.Font = Enum.Font.Code
body.TextSize = 12
body.TextColor3 = Color3.fromRGB(180, 230, 255)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.TextWrapped = true
body.Text = ""
body.Parent = panel

-- flight-snelheid slider (alleen boven 6x)
local slider = Instance.new("Frame")
slider.Name = "SpeedSlider"
slider.AnchorPoint = Vector2.new(1, 0)
slider.Position = UDim2.new(1, -16, 0, 216)
slider.Size = UDim2.fromOffset(300, 46)
slider.BackgroundColor3 = Color3.fromRGB(6, 18, 30)
slider.BackgroundTransparency = 0.15
slider.BorderSizePixel = 0
slider.Visible = false
slider.Parent = gui

local sliderCorner = Instance.new("UICorner")
sliderCorner.CornerRadius = UDim.new(0, 10)
sliderCorner.Parent = slider

local sliderLabel = Instance.new("TextLabel")
sliderLabel.Size = UDim2.new(1, -16, 0, 18)
sliderLabel.Position = UDim2.fromOffset(8, 4)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Font = Enum.Font.Code
sliderLabel.TextSize = 11
sliderLabel.TextColor3 = Color3.fromRGB(150, 220, 255)
sliderLabel.TextXAlignment = Enum.TextXAlignment.Left
sliderLabel.Text = "FLIGHT SPEED 6.0x"
sliderLabel.Parent = slider

local bar = Instance.new("Frame")
bar.Position = UDim2.fromOffset(8, 26)
bar.Size = UDim2.new(1, -16, 0, 8)
bar.BackgroundColor3 = Color3.fromRGB(30, 60, 85)
bar.BorderSizePixel = 0
bar.Parent = slider

local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0.5, 1)
fill.BackgroundColor3 = Color3.fromRGB(80, 220, 255)
fill.BorderSizePixel = 0
fill.Parent = bar

local function highlight(instance, color)
	if not instance then
		return
	end
	local existing = instance:FindFirstChild("IqHighlight")
	if not existing then
		local hl = Instance.new("Highlight")
		hl.Name = "IqHighlight"
		hl.FillColor = color
		hl.FillTransparency = 0.75
		hl.OutlineColor = Color3.fromRGB(120, 220, 255)
		hl.OutlineTransparency = 0.2
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Adornee = instance
		hl.Parent = instance
	end
end

local function tagEffect(model)
	if not model:IsA("Model") then
		return
	end
	local slug = model:GetAttribute("WordSlug")
	if not slug or model:FindFirstChild("IqTag") then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "IqTag"
	billboard.Size = UDim2.fromOffset(200, 34)
	billboard.StudsOffset = Vector3.new(0, 6, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = model:FindFirstChildWhichIsA("BasePart") or model

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Code
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(140, 230, 255)
	label.Text = string.format("[%s] %s", slug, model:GetAttribute("Owner") or "")
	label.Parent = billboard
end

-- 7.5-stud movement trail
local function ensureTrail(character)
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or hrp:FindFirstChild("IqTrailAttachment") then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "IqTrailAttachment"
	a0.Position = Vector3.new(0, 2.5, 0)
	a0.Parent = hrp

	local a1 = Instance.new("Attachment")
	a1.Name = "IqTrailAttachment2"
	a1.Position = Vector3.new(0, 3.2, 0)
	a1.Parent = hrp

	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.MinLength = 0.2
	trail.Color = ColorSequence.new(Color3.fromRGB(90, 200, 255))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = hrp
end

RunService.Heartbeat:Connect(function()
	local active = player:GetAttribute("IqActive")
	local level = player:GetAttribute("IqLevel") or 0
	panel.Visible = active == true
	if not active then
		return
	end

	local effectCount = 0
	for _, model in ipairs(Workspace:GetChildren()) do
		if model.Name == "Effects" then
			for _, child in ipairs(model:GetChildren()) do
				effectCount = effectCount + 1
				tagEffect(child)
				if level >= 8 then
					highlight(child, Color3.fromRGB(60, 180, 255))
				end
			end
		end
	end

	if level >= 8 then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				highlight(other.Character, Color3.fromRGB(255, 80, 80))
			end
		end
	end

	local character = player.Character
	ensureTrail(character)

	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local sector = "?"
	if hrp then
		local sx = math.floor(hrp.Position.X / 1000000)
		local sz = math.floor(hrp.Position.Z / 1000000)
		sector = string.format("%d,%d", sx, sz)
	end

	body.Text = string.format(
		"LEVEL      %d\nSECTOR     %s\nEFFECTS    %d\nX-RAY      %s\nGRIP       %s\n\n[F1] toggle  [F2] xray",
		level,
		sector,
		effectCount,
		level >= 8 and "ON" or "OFF",
		tostring(player:GetAttribute("GripStrength") or 0)
	)

	local flightMultiplier = player:GetAttribute("IqFlightMultiplier") or 1
	slider.Visible = flightMultiplier > 6
	if slider.Visible then
		sliderLabel.Text = string.format("FLIGHT SPEED %.1fx", flightMultiplier)
		fill.Size = UDim2.fromScale(math.clamp((flightMultiplier - 6) / 6, 0, 1), 1)
	end
end)
