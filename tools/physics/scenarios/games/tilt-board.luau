-- physics: frames=180 context=server tags=balance,hinge,catch chaotic studio-version=0.747
-- A falling weight tips a seesaw and lifts the ball off the other arm.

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

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local pin = block("Pin", V(0.5, 0.5, 0.5), CF(0, 3.2, 0), true)
pin.CanCollide = false
local beam = block("Board", V(14, 0.6, 4), pin.CFrame)
local hinge = joint("HingeConstraint", pin, beam, pin.CFrame * CFrame.Angles(0, -math.pi / 2, 0))
hinge.LimitsEnabled = true
hinge.LowerAngle, hinge.UpperAngle = -32, 32
local b = ball("Ball", 1.6, V(5.5, 4.3, 0))
local weight = block("Weight", V(3, 3, 3), CF(-5.3, 15, 0), true)
weight.CustomPhysicalProperties = PhysicalProperties.new(6, 0.5, 0.15)
PH.at(12, function() weight.Anchored = false end)
local highest = b.Position.Y
for f = 1, 180 do PH.at(f, function() highest = math.max(highest, b.Position.Y) end) end
PH.trace(beam, "board")
PH.trace(b, "ball")
PH.watch(beam.Touched, "board-contact")

PH.at(180, function()
	PH.note("ball-rise", highest - 4.3)
	PH.note("angle", hinge.CurrentAngle)
end)
PH.run(180)
