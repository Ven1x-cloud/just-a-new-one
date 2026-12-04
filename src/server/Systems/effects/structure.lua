--[[
	structure.lua  —  Huizen, kastelen, torens, shops en bases

	Bouwt een klein bouwwerk van parts op de positie van de speler. De vorm
	hangt af van de slug (kasteel = muren + torens, toren = hoog, shop = kraam).
	Alles is anchored maar CanCollide, dus je kunt erin schuilen — en het is
	kapot te schieten, want dit is een FFA.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Structure = {}

local function groundUnder(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { Effects.folder }
	local result = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
	if result then
		return result.Position
	end
	return position
end

function Structure.spawn(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local origin = root and root.Position or Vector3.new(0, 10, 0)
	local ground = groundUnder(origin)

	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("Structure", true)

	local isTower = ctx.word.slug:find("tower") ~= nil
	local isCastle = ctx.word.slug:find("castle") ~= nil
	local isShop = ctx.word.slug:find("shop") ~= nil

	local width = isCastle and 46 or 28
	local height = isTower and 90 or (isCastle and 30 or 18)
	local depth = isCastle and 46 or 28

	local floorPart = Build.part({
		parent = model,
		name = "Fundering",
		size = Vector3.new(width, 2, depth),
		position = ground + Vector3.new(0, 1, 0),
		color = Color3.fromRGB(120, 120, 130),
		material = Enum.Material.Concrete,
		canCollide = true,
		canTouch = true,
	})

	for i = 1, 4 do
		local side = (i <= 2) and 1 or -1
		local axis = (i % 2 == 0) and Vector3.new(width, height, 2) or Vector3.new(2, height, depth)
		Build.part({
			parent = model,
			name = "Muur" .. i,
			size = axis,
			position = ground + Vector3.new(
				(i % 2 == 0) and side * width / 2 or 0,
				height / 2 + 2,
				(i % 2 == 0) and 0 or side * depth / 2
			),
			color = isCastle and Color3.fromRGB(160, 155, 145) or Color3.fromRGB(200, 200, 210),
			material = isCastle and Enum.Material.Cobblestone or Enum.Material.Concrete,
			canCollide = true,
			canTouch = true,
		})
	end

	local roof = Build.part({
		parent = model,
		name = "Dak",
		size = Vector3.new(width + 6, 1.5, depth + 6),
		position = ground + Vector3.new(0, height + 2, 0),
		color = isShop and Color3.fromRGB(240, 190, 60) or Color3.fromRGB(90, 90, 110),
		material = Enum.Material.SmoothPlastic,
		canCollide = true,
	})

	local sign = Build.label(
		roof,
		(ctx.word.persona ~= "" and ctx.word.persona or ("«" .. ctx.word.slug .. "»")),
		Color3.fromRGB(245, 245, 255)
	)
	sign.StudsOffset = Vector3.new(0, 2, 0)

	if isShop then
		local signPart = Build.part({
			parent = model,
			name = "ShopBord",
			size = Vector3.new(16, 6, 1),
			position = ground + Vector3.new(0, height - 2, -depth / 2 - 1),
			color = Color3.fromRGB(255, 200, 60),
			material = Enum.Material.Neon,
		})
		Build.label(signPart, "SHOP", Color3.fromRGB(40, 40, 40))
	end

	floorPart:SetAttribute("Owner", ctx.player.Name)
	return model
end

Effects.register("structure", Structure)
return Structure
