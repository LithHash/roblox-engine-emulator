-- physics: frames=190 context=server tags=cart,drums,bearings chaotic studio-version=0.747
-- A two-drum cart rolls down a ramp on passive axle bearings and onto a level floor.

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


local slope = block("Slope", V(25, 0.7, 12), CF(-8, 5, 0) * CFrame.Angles(0, 0, math.rad(-15)), true)
local start = slope.CFrame * CF(-7, 1.9, 0)
local cart = block("Bed", V(5, 0.65, 3), start)
for _, x in { -1.8, 1.8 } do
	local center = start * CF(x, -0.4, 0)
	local drum = PH.part({ Name = "Drum", Shape = Enum.PartType.Cylinder, Size = V(4.5, 2, 2),
		CFrame = center * CFrame.Angles(0, math.pi / 2, 0) })
	joint("HingeConstraint", cart, drum, drum.CFrame)
end
local floor = block("Floor", V(58, 1, 15), CF(24, -0.5, 0), true)
local arrived = false
PH.watch(floor.Touched, "rollout", function(p) if p.Name == "Drum" then arrived = true end return p.Name end)
PH.trace(cart, "bed")

PH.at(190, function()
	PH.note("on-floor", if arrived then 1 else 0)
	PH.note("bed-x", cart.Position.X)
end)
PH.run(190)
