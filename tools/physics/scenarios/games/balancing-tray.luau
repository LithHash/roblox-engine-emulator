-- physics: frames=200 context=server tags=prismatic,stack,braking chaotic studio-version=0.747
-- A servo shuttle brakes under a three-block tower. The upper block topples while the bottom rides in a pocket.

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

local guide = block("Guide", V(0.3, 0.3, 0.3), CF(-12, 4, 0), true)
guide.CanCollide = false
local sled = block("Sled", V(8, 0.6, 6), guide.CFrame)
for _, dx in { -1.3, 1.3 } do
	weld(sled, block("Pocket", V(0.4, 1.0, 4), CF(-12 + dx, 4.7, 0)))
end
local servo = joint("PrismaticConstraint", guide, sled, guide.CFrame)
servo.ActuatorType, servo.Speed, servo.ServoMaxForce = Enum.ActuatorType.Servo, 27, 1000000
local tower = {}
for i = 1, 3 do tower[i] = block("Block" .. i, V(1.8, 2.6, 2.2), CF(-12, 4.3 + (i - 0.5) * 2.6, 0)) end
block("Floor", V(95, 1, 30), CF(0, -0.5, 0), true)
PH.at(30, function() servo.TargetPosition = 19 end)
PH.trace(sled, "sled")
PH.trace(tower[1], "base")
PH.trace(tower[3], "top")
PH.watch(tower[3].TouchEnded, "top-release")

PH.at(200, function()
	PH.note("top-drop", 10.8 - tower[3].Position.Y)
	PH.note("base-offset", math.abs(tower[1].Position.X - sled.Position.X))
end)
PH.run(200)
