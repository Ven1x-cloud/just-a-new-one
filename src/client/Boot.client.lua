--[[
	Boot.client.lua  —  Zichtbare diagnoise op de client

	Waarom: als er iets misgaat in een LocalScript zie je meestal niets: geen
	GUI, geen melding. Deze module:
	  1. print "[Client] boot" zodra de client start
	  2. luistert naar LogService (fouten van andere scripts)
	  3. controleert na 3 seconden of de GUI's echt bestaan
	  4. zo niet: toont een rode balk met de eerste foutmelding

	Zo weet je meteen of het probleem bij de server, de client of de place zit.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

print("[Client] boot — LocalScripts draaien")

local errors = {}

LogService.MessageOut:Connect(function(message, messageType)
	if messageType == Enum.MessageType.MessageError then
		table.insert(errors, message)
		if #errors > 6 then
			table.remove(errors, 1)
		end
	end
end)

local function makeBanner(text)
	local gui = Instance.new("ScreenGui")
	gui.Name = "BootDiagnostics"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999
	gui.IgnoreGuiInset = true
	gui.Parent = playerGui

	local frame = Instance.new("Frame")
	frame.Name = "Banner"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 8)
	frame.Size = UDim2.fromOffset(640, 92)
	frame.BackgroundColor3 = Color3.fromRGB(120, 24, 24)
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	frame.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -20, 0, 24)
	title.Position = UDim2.fromOffset(10, 6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextColor3 = Color3.fromRGB(255, 235, 235)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "REALITY 10001 — client startte niet goed"
	title.Parent = frame

	local body = Instance.new("TextLabel")
	body.Size = UDim2.new(1, -20, 0, 56)
	body.Position = UDim2.fromOffset(10, 30)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.Code
	body.TextSize = 12
	body.TextColor3 = Color3.fromRGB(255, 210, 210)
	body.TextWrapped = true
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = text
	body.Parent = frame

	return gui
end

task.delay(3, function()
	local bar = playerGui:FindFirstChild("RealityBarGui")
	local hud = playerGui:FindFirstChild("HudGui")

	if bar and hud then
		print("[Client] GUI's gevonden: RealityBarGui + HudGui ✓")
		return
	end

	local details = {
		"RealityBarGui: " .. (bar and "aanwezig" or "ONTBREEKT"),
		"HudGui: " .. (hud and "aanwezig" or "ONTBREEKT"),
	}
	if ReplicatedStorage:FindFirstChild("shared") == nil then
		table.insert(details, "ReplicatedStorage.shared ONTBREEKT (scripts niet geplaatst?)")
	end
	if #errors > 0 then
		table.insert(details, "Eerste fout: " .. errors[1])
	end

	local message = table.concat(details, "\n")
	warn("[Client] " .. message:gsub("\n", " | "))
	makeBanner(message)
end)
