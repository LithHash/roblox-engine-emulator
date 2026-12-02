-- physics: frames=150 context=server tags=hinge,counterweight,cargo chaotic studio-version=0.747
-- A counterweighted arm lifts its tray and releases a loose token above the pivot.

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

local function weld(first, second)
	local link = Instance.new("WeldConstraint")
	link.Part0 = first
	link.Part1 = second
	link.Parent = first
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local pin = block("Pin", V(0.3, 0.3, 0.3), CF(0, 5, 0), true)
pin.CanCollide = false
local arm = block("Arm", V(11, 0.5, 2), CF(2, 5, 0), true)
local weight = block("Weight", V(3, 3, 3), CF(-2.2, 5.5, 0))
weight.CustomPhysicalProperties = PhysicalProperties.new(10, 0.4, 0.1)
weld(arm, weight)
local hinge = joint("HingeConstraint", pin, arm, pin.CFrame * CFrame.Angles(0, -math.pi / 2, 0))
hinge.LimitsEnabled, hinge.LowerAngle, hinge.UpperAngle = true, -5, 48
local token = ball("Token", 1.4, V(6.6, 5.95, 0))
PH.at(15, function() arm.Anchored = false end)
local top = token.Position.Y
for f = 1, 150 do PH.at(f, function() top = math.max(top, token.Position.Y) end) end
PH.trace(arm, "arm")
PH.trace(token, "token")
PH.watch(token.TouchEnded, "release")

PH.at(150, function()
	PH.note("token-rise", top - 5.95)
	PH.note("weight-drop", 5.5 - weight.Position.Y)
end)
PH.run(150)
