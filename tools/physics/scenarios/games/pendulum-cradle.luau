-- physics: frames=180 context=server tags=rope,pendulum,impact chaotic studio-version=0.747
-- Four paired-rope bobs transfer a released swing to the far bob.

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

local bobs = {}
local travel = 0
for i = 1, 4 do
	local x = (i - 1) * 2.01
	local bridge = block("Support" .. i, V(0.4, 0.4, 5), CF(x, 12, 0), true)
	local theta = if i == 1 then math.rad(42) else 0
	local center = V(x - 8 * math.sin(theta), 12 - 8 * math.cos(theta), 0)
	local bob = ball("Bob" .. i, 2, center)
	bob.CustomPhysicalProperties = PhysicalProperties.new(2, 0.05, 0.98, 1, 100)
	for _, z in { -1.5, 1.5 } do
		local rope = joint("RopeConstraint", bridge, bob, CF(x, 12, z), CF(center))
		rope.Length = math.sqrt(8 * 8 + z * z)
	end
	bobs[i] = bob
end
for f = 1, 180 do
	PH.at(f, function() travel = math.max(travel, bobs[4].Position.X - 6.03) end)
end
PH.watch(bobs[4].Touched, "last-contact")
PH.trace(bobs[1], "first")
PH.trace(bobs[4], "last")

PH.at(180, function()
	PH.note("far-excursion", travel)
end)
PH.run(180)
