--[[
	Drive.lua  —  Voertuigen die écht rijden

	Het probleem met de oude voertuigen: een VehicleSeat met `Torque` en
	`MaxSpeed` doet in moderne Roblox niets. Er zat geen aandrijving en geen
	stuursysteem achter, dus de auto (en de buggy) stond stil.

	Belangrijk detail (waarom dit met constraints werkt en met "zet de snelheid"
	niet): zodra iemand in een VehicleSeat zit, krijgt die speler de
	network-ownership van het voertuig. De client simuleert de physics, dus een
	snelheid die de server zet wordt genegeerd. Constraints worden wél door de
	eigenaar gesimuleerd en repliceren, dus daar werken we mee:

	  • VectorForce    → duwt de auto naar de gewenste snelheid (met grip)
	  • AlignOrientation → houdt hem waterpas + draait hem met het stuur

	De server leest elke frame `ThrottleFloat` en `SteerFloat` van de zetel
	(die repliceren van de bestuurder naar de server) en past de constraint-
	instellingen aan. Zo rijdt hij bij iedereen hetzelfde.

	Extra's: omgekiept duwt hij zichzelf terug (AlignOrientation doet dat al),
	uitstappen = afremmen en na een tijdje vanzelf stil, en te diep vallen =
	opruimen.
]]

local RunService = game:GetService("RunService")

local Config = require(game:GetService("ReplicatedStorage").shared.Config)

local Drive = {}

local records = {}
local started = false

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function isFinite(vector)
	return vector.X == vector.X and vector.Y == vector.Y and vector.Z == vector.Z
end

local function createConstraints(chassis)
	local attachment = Instance.new("Attachment")
	attachment.Name = "DriveAttachment"
	attachment.Parent = chassis

	local force = Instance.new("VectorForce")
	force.Name = "DriveForce"
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Force = Vector3.zero
	force.Parent = chassis

	local align = Instance.new("AlignOrientation")
	align.Name = "DriveAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = 80000
	align.MaxAngularVelocity = 30
	align.Responsiveness = 22
	align.RigidityEnabled = false
	align.CFrame = chassis.CFrame - chassis.CFrame.Position
	align.Parent = chassis

	return force, align
end

--- Koppelt besturing aan een model met een `chassis` en een `seat`.
function Drive.attach(model, chassis, seat, options)
	Drive.init() -- de Heartbeat-lus starten (idempotent)
	local force, align = createConstraints(chassis)
	local _, yaw = chassis.CFrame:ToEulerAnglesYXZ()

	local record = {
		model = model,
		chassis = chassis,
		seat = seat,
		options = options or {},
		force = force,
		align = align,
		yaw = yaw,
		idleSince = nil,
	}
	records[#records + 1] = record

	if seat then
		seat.Disabled = false
		seat.MaxSpeed = (options and options.maxSpeed) or Config.Vehicle.maxSpeed
	end

	-- Server blijft de eigenaar proberen; de constraints doen het werk hoe dan ook.
	pcall(function()
		chassis:SetNetworkOwner(nil)
	end)

	return record
end

local function update(record, dt)
	local chassis = record.chassis
	local seat = record.seat
	if not chassis or not chassis.Parent then
		return false
	end
	if not seat or not seat.Parent then
		record.force.Force = Vector3.zero
		return false
	end

	local tuning = Config.Vehicle
	local options = record.options
	local maxSpeed = options.maxSpeed or tuning.maxSpeed
	local reverseSpeed = options.reverseSpeed or tuning.reverseSpeed

	local throttle, steer = 0, 0
	if seat.Occupant then
		throttle = seat.ThrottleFloat or 0
		steer = seat.SteerFloat or 0
		record.idleSince = nil
	else
		record.idleSince = record.idleSince or os.clock()
	end

	local velocity = chassis.AssemblyLinearVelocity
	if not isFinite(velocity) then
		velocity = Vector3.zero
	end
	local horizontal = Vector3.new(velocity.X, 0, velocity.Z)

	local targetSpeed = 0
	if throttle > 0.05 then
		targetSpeed = throttle * maxSpeed
	elseif throttle < -0.05 then
		targetSpeed = throttle * reverseSpeed
	end

	-- 1. sturen: het doel-yaw draait met het stuur mee
	local speedRatio = math.clamp(horizontal.Magnitude / math.max(maxSpeed, 1), 0, 1)
	local turnRate = options.turnRate or tuning.turnRate
	local turn = -steer * turnRate * (0.35 + 0.65 * speedRatio)
	record.yaw = record.yaw + turn * dt

	local forward = CFrame.fromEulerAnglesYXZ(0, record.yaw, 0).LookVector
	forward = Vector3.new(forward.X, 0, forward.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end
	local right = Vector3.new(-forward.Z, 0, forward.X)

	record.align.CFrame = CFrame.fromEulerAnglesYXZ(0, record.yaw, 0)

	-- 2. rijden: kracht naar de gewenste snelheid, met grip tegen glijden
	local forwardSpeed = horizontal:Dot(forward)
	local lateralSpeed = horizontal:Dot(right)

	local accel
	if math.abs(targetSpeed) > 0.5 then
		accel = options.accel or tuning.accel
	else
		accel = options.brake or tuning.brake
	end
	local newForward = lerp(forwardSpeed, targetSpeed, math.clamp(dt * accel, 0, 1))
	local grip = options.grip or tuning.grip
	local newLateral = lerp(lateralSpeed, 0, math.clamp(dt * grip, 0, 1))

	local desired = forward * newForward + right * newLateral
	local mass = math.max(chassis.AssemblyMass, 1)
	local forceVector = (desired - horizontal) * mass * (options.forceGain or 4)

	-- klimhulp: tegen een helling blijft hij anders steken
	if math.abs(targetSpeed) > 0.5 and horizontal.Magnitude < math.abs(targetSpeed) * 0.6 then
		forceVector = forceVector + Vector3.new(0, mass * 18, 0)
	end

	-- nooit belachelijk veel kracht
	local limit = mass * 900
	if forceVector.Magnitude > limit then
		forceVector = forceVector.Unit * limit
	end
	record.force.Force = forceVector

	-- 3. niemand erin? afremmen en na een tijdje stilstaan
	local stopAfter = options.stopAfterSeconds or tuning.stopAfterSeconds
	if record.idleSince and os.clock() - record.idleSince > stopAfter then
		record.force.Force = Vector3.zero
		return false
	end

	-- 4. eindeloos vallen = wegwezen
	if chassis.Position.Y < -400 then
		if record.model and record.model.Parent then
			record.model:Destroy()
		end
		return false
	end

	return true
end

local function step(dt)
	for index = #records, 1, -1 do
		local record = records[index]
		local alive = false
		if record.model and record.model.Parent then
			local ok, result = pcall(update, record, dt)
			if ok then
				alive = result
			else
				warn("[Drive] fout: " .. tostring(result))
			end
		end
		if not alive then
			if record.force then
				record.force.Force = Vector3.zero
			end
			table.remove(records, index)
		end
	end
end

function Drive.init()
	if started then
		return
	end
	started = true
	RunService.Heartbeat:Connect(function(dt)
		if #records == 0 then
			return
		end
		step(math.min(dt, 0.1))
	end)
	print("[Drive] voertuigbesturing actief (VectorForce + AlignOrientation)")
end

function Drive.count()
	return #records
end

return Drive
