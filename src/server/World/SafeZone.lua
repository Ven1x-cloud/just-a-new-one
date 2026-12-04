--[[
	SafeZone.lua  —  De 50-stud Spawn SafeZone

	Regels uit het design:
	  • precies 50 studs rond spawn
	  • onverwoestbaar (anchored + Locked + geen Health-verbinding)
	  • 0 schade: iedere speler in de zone wordt elke frame terug op volle
	    health gezet en kan geen schade krijgen van andere spelers
	  • visueel: een transparante ring + paarse gloed, geen collision

	Belangrijk: de zone blokkeert ook explosies/apocalypsen. Daarom checkt
	EffectRegistry vóór elke schade of het doelwit in een safezone zit.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SafeZone = {}
SafeZone.__index = SafeZone

local DEFAULT_RADIUS = 50

function SafeZone.new(origin, parent)
	local self = setmetatable({}, SafeZone)
	self.origin = origin or Vector3.new(0, 6, 0)
	self.radius = DEFAULT_RADIUS
	self.connections = {}
	self.model = Instance.new("Model")
	self.model.Name = "SpawnSafeZone"
	self.model.Parent = parent or workspace

	self:buildVisual()
	self:startGuard()
	return self
end

function SafeZone:buildVisual()
	local ring = Instance.new("Part")
	ring.Name = "SafeZoneRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(120, 80, 255)
	ring.Transparency = 0.65
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Locked = true
	ring.Size = Vector3.new(2, self.radius * 2, self.radius * 2)
	ring.CFrame = CFrame.new(self.origin) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = self.model

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(140, 90, 255)
	glow.Range = self.radius
	glow.Brightness = 1.5
	glow.Shadows = false
	glow.Parent = ring

	local floor = Instance.new("Part")
	floor.Name = "SafeZoneFloor"
	floor.Shape = Enum.PartType.Cylinder
	floor.Material = Enum.Material.ForceField
	floor.Color = Color3.fromRGB(90, 160, 255)
	floor.Transparency = 0.85
	floor.Anchored = true
	floor.CanCollide = false
	floor.CanQuery = false
	floor.Locked = true
	floor.Size = Vector3.new(1, self.radius * 2, self.radius * 2)
	floor.CFrame = CFrame.new(self.origin - Vector3.new(0, self.origin.Y - 0.2, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	floor.Parent = self.model
end

--- Is deze positie binnen de 50 studs (alleen XZ, zodat hoogte niet uitmaakt)?
function SafeZone:isInside(position)
	if typeof(position) ~= "Vector3" then
		return false
	end
	local dx = position.X - self.origin.X
	local dz = position.Z - self.origin.Z
	return (dx * dx + dz * dz) <= (self.radius * self.radius)
end

--- 0-schade garantie: elke frame health terugzetten binnen de zone.
function SafeZone:startGuard()
	local conn = RunService.Heartbeat:Connect(function()
		for _, player in ipairs(Players:GetPlayers()) do
			local character = player.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if hrp and humanoid and self:isInside(hrp.Position) then
				if humanoid.Health < humanoid.MaxHealth then
					humanoid.Health = humanoid.MaxHealth
				end
				-- veiligheidsattribuut voor andere systemen (Combat, EffectRegistry)
				character:SetAttribute("InSafeZone", true)
			elseif character then
				character:SetAttribute("InSafeZone", false)
			end
		end
	end)
	self.connections[#self.connections + 1] = conn
end

function SafeZone:destroy()
	for _, conn in ipairs(self.connections) do
		conn:Disconnect()
	end
	self.connections = {}
	self.model:Destroy()
end

return SafeZone
