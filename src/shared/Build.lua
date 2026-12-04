--[[
	Build.lua  —  Kleine helper om Roblox-objecten te maken zonder 40 regels per blok

	Waarom dit bestaat: in dit project wordt bijna alles in code gebouwd (geen
	.rbxm bestanden). Eén helper houdt de effecten kort en consistent.

	Voorbeeld:
		Build.part({
			parent = model,
			size = Vector3.new(4, 4, 4),
			position = Vector3.new(0, 10, 0),
			color = Color3.fromRGB(255, 80, 80),
			material = Enum.Material.Neon,
		})
]]

local Build = {}

local DEFAULTS = {
	anchored = true,
	canCollide = false,
	material = Enum.Material.SmoothPlastic,
	color = Color3.fromRGB(240, 240, 240),
	transparency = 0,
	shape = Enum.PartType.Block,
}

function Build.part(props)
	local part = Instance.new(props.class or "Part")
	part.Name = props.name or "Part"
	part.Anchored = props.anchored ~= nil and props.anchored or DEFAULTS.anchored
	part.CanCollide = props.canCollide ~= nil and props.canCollide or DEFAULTS.canCollide
	part.CanTouch = props.canTouch ~= nil and props.canTouch or false
	part.CanQuery = props.canQuery ~= nil and props.canQuery or false
	part.Material = props.material or DEFAULTS.material
	part.Color = props.color or DEFAULTS.color
	part.Transparency = props.transparency or DEFAULTS.transparency
	part.Shape = props.shape or DEFAULTS.shape
	if props.size then
		part.Size = props.size
	end
	if props.cframe then
		part.CFrame = props.cframe
	elseif props.position then
		part.Position = props.position
	end
	if props.massless ~= nil then
		part.Massless = props.massless
	end
	if props.parent then
		part.Parent = props.parent
	end
	return part
end

--- Zwevend textlabel boven een object (naamkaartje).
function Build.label(adornee, text, color)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Label"
	billboard.Size = UDim2.fromOffset(220, 44)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = adornee
	billboard.Parent = adornee

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color or Color3.fromRGB(240, 245, 255)
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = billboard
	return billboard
end

--- Deeltjes-emitter voor "zieke animaties" bij buffs en rampen.
function Build.particles(part, preset)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Lifetime = NumberRange.new(0.6, 1.4)
	emitter.Rate = preset.rate or 40
	emitter.Speed = NumberRange.new(preset.speedMin or 2, preset.speedMax or 8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = preset.color or ColorSequence.new(Color3.fromRGB(120, 200, 255))
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, preset.sizeStart or 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.LightEmission = preset.glow or 0.6
	emitter.Parent = part
	return emitter
end

--- Korte screen-flash data voor de client (via EffectRegistry announcement).
function Build.typing(text)
	return { text = text }
end

return Build
