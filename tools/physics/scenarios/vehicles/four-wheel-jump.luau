-- physics: frames=270 context=server tags=car,hinge,motor,ramp chaotic studio-version=0.747
-- Four motor wheels drive a chassis up a ramp, across a gap and onto the far pad.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function attachment(part, worldFrame)
	local a = Instance.new("Attachment")
	a.CFrame = part.CFrame:ToObjectSpace(worldFrame)
	a.Parent = part
	return a
end

local function joint(kind, first, second, firstFrame, secondFrame)
	local constraint = Instance.new(kind)
	constraint.Attachment0 = attachment(first, firstFrame)
	constraint.Attachment1 = attachment(second, secondFrame or firstFrame)
	constraint.Parent = first
	return constraint
end

local function wheel(name, radius, width, x, y, z)
	return PH.part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = V(width, 2 * radius, 2 * radius),
		CFrame = CF(x, y, z) * CFrame.Angles(0, math.pi / 2, 0),
	})
end

local function chassis(name, x, y, z, axles)
	local body = block(name, V(8, 1, 4), CF(x, y, z))
	for _, axle in axles do
		for _, side in { -1, 1 } do
			local tire = wheel("Wheel", 1.5, 0.8, x + axle, y - 0.5, z + side * 2.6)
			tire.CustomPhysicalProperties = PhysicalProperties.new(1, 1.5, 0.05, 100, 1)
			local motor = joint("HingeConstraint", body, tire, tire.CFrame)
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.AngularVelocity = 16
			motor.MotorMaxTorque = 60000
		end
	end
	return body
end

block("Runway", V(35, 1, 16), CF(-17.5, -0.5, 0), true)
block("Ramp", V(12, 0.6, 14), CF(5.8, 1.24, 0) * CFrame.Angles(0, 0, math.rad(15)), true)
local pad = block("Landing", V(45, 1, 18), CF(37, -0.5, 0), true)
local body = chassis("Chassis", -22, 2.03, 0, { -2.9, 2.9 })
local arrived = false
PH.watch(pad.Touched, "landing", function(p) if p.Name == "Wheel" then arrived = true end return p.Name end)
PH.trace(body, "chassis")

PH.at(270, function()
	PH.note("landed", if arrived then 1 else 0)
	PH.note("distance", body.Position.X + 22)
end)
PH.run(270)
