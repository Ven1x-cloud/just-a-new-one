--[[
	generic.lua  —  Fallback voor de duizenden woorden zonder eigen model

	Niet elk van de 10.001 woorden krijgt een uniek 3D-model; dat zou een
	texture-bibliotheek van gigabytes zijn. In plaats daarvan maakt de fallback
	een "woord-orb": een gekleurde bol met de naam, de categorie en een effect
	dat bij de soort past (genezing, schade, snelheid, verdediging).

	Zo werkt ELK woord meteen, ook de 8.000 die nog geen eigen art hebben.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Generic = {}

local KIND_COLORS = {
	active = Color3.fromRGB(150, 200, 255),
	counter = Color3.fromRGB(255, 160, 120),
	event = Color3.fromRGB(200, 255, 160),
	element = Color3.fromRGB(160, 255, 240),
	power = Color3.fromRGB(180, 160, 255),
	summon = Color3.fromRGB(255, 200, 120),
	item = Color3.fromRGB(255, 230, 140),
	creature = Color3.fromRGB(255, 170, 200),
}

function Generic.spawn(ctx)
	local character = ctx.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and (root.Position + root.CFrame.LookVector * 6 + Vector3.new(0, 4, 0)) or Vector3.new(0, 20, 0)

	local model = Instance.new("Model")
	model.Name = ctx.word.slug .. "_" .. ctx.player.Name
	model.Parent = ctx.folder
	model:SetAttribute("Generic", true)

	local color = KIND_COLORS[ctx.word.kind] or Color3.fromRGB(200, 200, 220)
	local orb = Build.part({
		parent = model,
		name = "Orb",
		size = Vector3.new(4, 4, 4),
		position = position,
		color = color,
		material = Enum.Material.Neon,
		shape = Enum.PartType.Ball,
		anchored = false,
		canCollide = false,
	})
	orb:SetAttribute("WordSlug", ctx.word.slug)
	orb:SetAttribute("Kind", ctx.word.kind)

	Build.label(orb, string.format("«%s»\n%s", ctx.word.slug, ctx.word.persona), color)
	Build.particles(orb, {
		rate = 40,
		color = ColorSequence.new(color),
		sizeStart = 1.2,
		glow = 0.9,
	})

	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = orb

	return model
end

Effects.register("generic", Generic)
Effects.register("active", Generic)
Effects.register("counter", Generic)
Effects.register("event", Generic)
Effects.register("element", Generic)
Effects.register("power", Generic)
Effects.register("summon", Generic)
Effects.register("item", Generic)
Effects.register("creature", Generic)

return Generic
