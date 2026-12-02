-- physics: frames=195 context=server tags=vehicle,trailer,hinge chaotic studio-version=0.747
-- A powered chassis straightens a trailer that starts angled across the road.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local alongY = CFrame.Angles(0, 0, math.pi / 2)

local truck = chassis("Truck", -13, 2.05, 0, { -2.8, 2.8 })
local hitch = CF(-17.3, 1.2, 0)
local trailer = block("Trailer", V(6, 0.8, 3), hitch * CFrame.Angles(0, math.rad(23), 0) * CF(-3.2, 0, 0))
local coupling = joint("HingeConstraint", truck, trailer, hitch * alongY)
coupling.LimitsEnabled, coupling.LowerAngle, coupling.UpperAngle = true, -70, 70
for _, side in { -1, 1 } do
	local center = trailer.CFrame * CF(-1.3, -0.1, side * 2)
	local tire = PH.part({ Name = "TrailerWheel", Shape = Enum.PartType.Cylinder, Size = V(0.65, 2.2, 2.2),
		CFrame = center * CFrame.Angles(0, math.pi / 2, 0) })
	joint("HingeConstraint", trailer, tire, tire.CFrame)
end
PH.trace(truck, "truck")
PH.trace(trailer, "trailer")
PH.watch(trailer.Touched, "trailer-touch")

PH.at(195, function()
	PH.note("trailer-x", trailer.Position.X)
	PH.note("heading-agreement", trailer.CFrame.RightVector:Dot(truck.CFrame.RightVector))
end)
PH.run(195)
