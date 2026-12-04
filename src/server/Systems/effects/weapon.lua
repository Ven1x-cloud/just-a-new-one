--[[
	weapon.lua  —  Zwaarden, guns, explosieven, magie en energie-wapens

	Geeft de speler een Tool in de Backpack. De Tool heeft een Handle en een
	simpele hitbox; de schade komt uit de slug (blade = melee, gun = hitscan
	stub, explosive = radius-schade). Voor de demo is dit bewust simpel: het
	gaat om het woord-systeem, niet om een volledige ballistiek-engine.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Build = require(ReplicatedStorage.shared.Build)
local Effects = require(script.Parent.Parent.Effects)

local Weapon = {}

local PALETTE = {
	blade = Color3.fromRGB(220, 230, 245),
	gun = Color3.fromRGB(70, 75, 85),
	explosive = Color3.fromRGB(200, 120, 40),
	magic = Color3.fromRGB(170, 100, 255),
	energy = Color3.fromRGB(80, 220, 255),
}

function Weapon.spawn(ctx)
	local player = ctx.player
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then
		return false
	end

	local family = ctx.word.slug:match("^weapon%-(%a+)") or "blade"
	local color = PALETTE[family] or PALETTE.blade
	local damage = (family == "explosive") and 60 or (family == "gun" and 18 or 35)

	local tool = Instance.new("Tool")
	tool.Name = ctx.word.slug
	tool.RequiresHandle = true
	tool.CanBeDropped = true
	tool.ToolTip = ctx.word.persona ~= "" and ctx.word.persona or ctx.word.slug

	local handle = Build.part({
		parent = tool,
		name = "Handle",
		size = Vector3.new(1, 1, 7),
		color = color,
		material = family == "magic" and Enum.Material.Neon or Enum.Material.Metal,
		anchored = false,
		canCollide = false,
	})
	handle:SetAttribute("Damage", damage)
	handle:SetAttribute("Family", family)

	local glow = Instance.new("PointLight")
	glow.Color = color
	glow.Range = 10
	glow.Brightness = 1.2
	glow.Parent = handle

	tool.Activated:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			return
		end
		-- simpele swing: alles binnen 8 studs voor de speler
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				local hrp = other.Character:FindFirstChild("HumanoidRootPart")
				local otherHumanoid = other.Character:FindFirstChildOfClass("Humanoid")
				if hrp and otherHumanoid and otherHumanoid.Health > 0 then
					local delta = hrp.Position - root.Position
					if delta.Magnitude <= 8 and delta.Unit:Dot(root.CFrame.LookVector) > 0.3 then
						if not other.Character:GetAttribute("InSafeZone") then
							otherHumanoid:TakeDamage(damage * (player:GetAttribute("BuffDamage") or 1))
						end
					end
				end
			end
		end
	end)

	tool.Parent = backpack
	Build.label(handle, "«" .. ctx.word.slug .. "»", color)
	return tool
end

Effects.register("weapon", Weapon)
return Weapon
