--[[
	buff.lua  —  De 1.000 buffs met "zieke animaties"

	Een buff is geen model maar een set Attributes op de speler, plus een
	visuele aura. De client leest de Attributes en past de stats toe; de server
	houdt de waarheid bij (anti-cheat).

	Welke buff? Dat staat in de slug:
	  buff-speed-*      -> SpeedMultiplier 1.5
	  buff-strength-*   -> DamageMultiplier 1.5
	  buff-defense-*    -> DamageTaken 0.5
	  buff-healing-*    -> RegenPerSecond 4
	  buff-jump-*       -> JumpMultiplier 2
	  buff-god-*        -> alles tegelijk (1.0x extra)
	  overige "buff-X"  -> het element uit de slug (fire, ice, lightning...)

	De animatie: per element een eigen kleur + deeltjespatroon, zodat 1.000
	buffs niet allemaal hetzelfde paarse wolkje zijn.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Buff = {}

local ELEMENTS = {
	speed = { color = Color3.fromRGB(120, 255, 200), rate = 50, size = 1.1, glow = 1 },
	strength = { color = Color3.fromRGB(255, 90, 80), rate = 45, size = 1.3, glow = 0.9 },
	defense = { color = Color3.fromRGB(120, 170, 255), rate = 30, size = 1.5, glow = 0.6 },
	healing = { color = Color3.fromRGB(120, 255, 140), rate = 55, size = 1.0, glow = 1 },
	jump = { color = Color3.fromRGB(200, 180, 255), rate = 40, size = 0.9, glow = 0.8 },
	fire = { color = Color3.fromRGB(255, 140, 40), rate = 80, size = 1.6, glow = 1 },
	ice = { color = Color3.fromRGB(170, 230, 255), rate = 45, size = 1.2, glow = 0.9 },
	lightning = { color = Color3.fromRGB(255, 250, 160), rate = 90, size = 0.8, glow = 1 },
	shadow = { color = Color3.fromRGB(110, 80, 160), rate = 35, size = 1.8, glow = 0.4 },
	light = { color = Color3.fromRGB(255, 245, 200), rate = 50, size = 1.4, glow = 1 },
	nature = { color = Color3.fromRGB(120, 210, 110), rate = 40, size = 1.2, glow = 0.7 },
	cosmic = { color = Color3.fromRGB(190, 140, 255), rate = 70, size = 2.0, glow = 1 },
	tech = { color = Color3.fromRGB(80, 220, 255), rate = 60, size = 0.9, glow = 0.9 },
	time = { color = Color3.fromRGB(180, 255, 230), rate = 40, size = 1.1, glow = 0.8 },
	size = { color = Color3.fromRGB(255, 200, 120), rate = 30, size = 2.2, glow = 0.7 },
	luck = { color = Color3.fromRGB(255, 220, 90), rate = 65, size = 1.0, glow = 1 },
	sonic = { color = Color3.fromRGB(150, 220, 255), rate = 100, size = 0.7, glow = 0.8 },
	water = { color = Color3.fromRGB(90, 170, 255), rate = 55, size = 1.3, glow = 0.6 },
	air = { color = Color3.fromRGB(220, 240, 255), rate = 45, size = 1.0, glow = 0.5 },
	god = { color = Color3.fromRGB(255, 235, 150), rate = 140, size = 2.4, glow = 1 },
}

function Buff.spawn(ctx)
	local character = ctx.player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	local slug = ctx.word.slug
	local element = slug:match("^buff%-(%a+)") or "cosmic"
	local visual = ELEMENTS[element] or ELEMENTS.cosmic

	-- stats: server is de baas, client leest alleen
	local player = ctx.player
	player:SetAttribute("BuffSpeed", element == "speed" and 1.5 or 1)
	player:SetAttribute("BuffDamage", (element == "strength" or element == "god") and 1.5 or 1)
	player:SetAttribute("BuffDefense", (element == "defense" or element == "god") and 0.5 or 1)
	player:SetAttribute("BuffRegen", (element == "healing" or element == "god") and 4 or 0)
	player:SetAttribute("BuffElement", element)
	player:SetAttribute("BuffSlug", slug)

	-- aura die met de speler meebeweegt
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		local aura = Build.part({
			parent = character,
			name = "BuffAura",
			size = Vector3.new(6, 6, 6),
			cframe = root.CFrame,
			color = visual.color,
			material = Enum.Material.Neon,
			shape = Enum.PartType.Ball,
			transparency = 0.88,
			anchored = false,
			canCollide = false,
		})
		aura.CanQuery = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = aura
		weld.Parent = aura

		Build.particles(aura, {
			rate = visual.rate,
			color = ColorSequence.new(visual.color),
			sizeStart = visual.size,
			glow = visual.glow,
		})

		local light = Instance.new("PointLight")
		light.Color = visual.color
		light.Range = 18
		light.Brightness = 1.4
		light.Parent = aura

		task.delay(ctx.word.duration or 20, function()
			if aura.Parent then
				aura:Destroy()
			end
			player:SetAttribute("BuffSpeed", 1)
			player:SetAttribute("BuffDamage", 1)
			player:SetAttribute("BuffDefense", 1)
			player:SetAttribute("BuffRegen", 0)
			player:SetAttribute("BuffElement", nil)
		end)
	end

	-- regen-loop
	local conn
	conn = RunService.Heartbeat:Connect(function()
		if not character.Parent then
			conn:Disconnect()
			return
		end
		local regen = player:GetAttribute("BuffRegen") or 0
		if regen > 0 and humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + regen * 0.05)
		end
	end)

	return true
end

Effects.register("buff", Buff)
return Buff
