-- physics: frames=210 context=server tags=hinge,servo,bridge chaotic studio-version=0.747
-- A servo lowers a raised bridge before a rolling ball crosses the gap to a landing.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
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

block("Approach", V(16, 1, 7), CF(-12, 4.5, 0), true)
local landing = block("Landing", V(24, 1, 7), CF(18, 4.5, 0), true)
local pin = block("Pin", V(0.3, 0.3, 0.3), CF(-4, 4.7, 0), true)
pin.CanCollide = false
local up = CFrame.Angles(0, 0, math.rad(48))
local bridge = block("Bridge", V(10, 0.6, 7), pin.CFrame * up * CF(5, 0, 0))
local axis = pin.CFrame * CFrame.Angles(0, -math.pi / 2, 0)
local hinge = joint("HingeConstraint", pin, bridge, axis, pin.CFrame * up * CFrame.Angles(0, -math.pi / 2, 0))
hinge.ActuatorType = Enum.ActuatorType.Servo
hinge.TargetAngle, hinge.AngularSpeed, hinge.ServoMaxTorque = 48, 4, 10000000
local b = ball("Ball", 1.6, V(-12, 5.82, 0), true)
PH.at(15, function() hinge.TargetAngle = 0 end)
PH.at(85, function()
	b.Anchored = false
	b.AssemblyLinearVelocity = V(23, 0, 0)
	b.AssemblyAngularVelocity = V(0, 0, -23 / 0.8)
end)
local onBridge, crossed = false, false
PH.watch(b.Touched, "surface", function(p)
	if p == bridge then onBridge = true end
	if p == landing then crossed = true end
	return p.Name
end)
PH.trace(bridge, "bridge")
PH.trace(b, "ball")

PH.at(210, function()
	PH.note("bridge-contact", if onBridge then 1 else 0)
	PH.note("crossed", if crossed then 1 else 0)
end)
PH.run(210)
