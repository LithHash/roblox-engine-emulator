-- physics: frames=235 context=server tags=suspension,spring,bumps chaotic studio-version=0.747
-- Four guided spring-mounted wheels carry a buggy over four crosswise bumps.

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

local alongY = CFrame.Angles(0, 0, math.pi / 2)

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local body = block("Chassis", V(8, 1, 4), CF(-18, 3.2, 0))
local corner
for _, x in { -2.75, 2.75 } do
	for _, z in { -2.6, 2.6 } do
		local at = CF(-18 + x, 1.4, z)
		local carrier = block("Carrier", V(0.35, 0.35, 0.35), at)
		carrier.CanCollide = false
		local guide = joint("PrismaticConstraint", body, carrier, at * alongY)
		guide.LimitsEnabled, guide.LowerLimit, guide.UpperLimit = true, -0.65, 0.85
		local spring = joint("SpringConstraint", body, carrier, at + V(0, 1.6, 0), at)
		spring.FreeLength, spring.Stiffness, spring.Damping = 1.9, 8000, 260
		local tire = wheel("Wheel", 1.4, 0.8, at.X, at.Y, at.Z)
		tire.CustomPhysicalProperties = PhysicalProperties.new(1, 1.4, 0.05, 100, 1)
		local drive = joint("HingeConstraint", carrier, tire, tire.CFrame)
		drive.ActuatorType, drive.AngularVelocity, drive.MotorMaxTorque = Enum.ActuatorType.Motor, 13, 40000
		corner = carrier
	end
end
local last
for i = 1, 4 do
	last = block("Bump" .. i, V(1.7, 0.3 + i * 0.07, 9), CF(-5 + 4 * i, 0.11, 0), true)
end
local hit = false
PH.watch(last.Touched, "last-bump", function(p) if p.Name == "Wheel" then hit = true end return p.Name end)
PH.trace(body, "body")
PH.trace(corner, "carrier")

PH.at(235, function()
	PH.note("cleared-bumps", if hit and body.Position.X > 12 then 1 else 0)
	PH.note("distance", body.Position.X + 18)
end)
PH.run(235)
