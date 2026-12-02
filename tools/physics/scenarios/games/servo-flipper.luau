-- physics: frames=135 context=server tags=pinball,servo,contact chaotic studio-version=0.747
-- A servo flipper sweeps a ball across the table into a bumper.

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

block("Table", V(56, 1, 30), CF(0, -0.5, 0), true)
for _, side in { -1, 1 } do
	block("Cushion", V(1, 3, 32), CF(side * 28, 1, 0), true)
	block("Cushion", V(56, 3, 1), CF(0, 1, side * 15), true)
end

local pivot = block("Bearing", V(0.35, 0.35, 0.35), CF(-5, 0.9, 0), true)
pivot.CanCollide = false
local bat = block("Flipper", V(8, 1, 0.6), CF(-1, 0.9, 0))
local hinge = joint("HingeConstraint", pivot, bat, pivot.CFrame * CFrame.Angles(0, 0, math.pi / 2))
hinge.ActuatorType = Enum.ActuatorType.Servo
hinge.ServoMaxTorque = 500000
hinge.AngularSpeed = 14
local b = ball("Ball", 1.5, V(1.7, 0.76, -1.2))
local bumper = block("Bumper", V(22, 2.5, 0.7), CF(-3, 1.1, -8), true)
local swept, hit = false, false
PH.watch(b.Touched, "ball-contact", function(p)
	if p == bat then swept = true end
	if p == bumper then hit = true end
	return p.Name
end)
PH.at(18, function() hinge.TargetAngle = 65 end)
PH.at(45, function() hinge.TargetAngle = 0 end)
PH.trace(b, "ball")
PH.trace(bat, "flipper")

PH.at(135, function()
	PH.note("flipper-hit", if swept then 1 else 0)
	PH.note("bumper-hit", if hit then 1 else 0)
end)
PH.run(135)
