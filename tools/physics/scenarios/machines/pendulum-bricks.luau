-- physics: frames=190 context=server tags=rope,pendulum,wall chaotic studio-version=0.747
-- A heavy suspended bob swings through a freestanding panel of 24 bricks.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local anchor = block("Anchor", V(1, 1, 1), CF(0, 15, 0), true)
local bob = ball("Bob", 4, V(-10, 15, 0))
bob.CustomPhysicalProperties = PhysicalProperties.new(5, 0.5, 0.15)
local rope = joint("RopeConstraint", anchor, bob, anchor.CFrame, bob.CFrame)
rope.Length = 10
local bricks, starts = {}, {}
for y = 1, 6 do
	for z = 1, 4 do
		local p = V(2, y - 0.5, (z - 2.5) * 1.5)
		local brick = block("Brick" .. y .. "_" .. z, V(1, 1, 1.5), CF(p))
		table.insert(bricks, brick)
		table.insert(starts, p)
	end
end
PH.trace(bob, "bob")
PH.trace(bricks[22], "top")
PH.watch(bob.Touched, "impact")

PH.at(190, function()
	local moved = 0
	for i, p in bricks do if (p.Position - starts[i]).Magnitude > 1 then moved += 1 end end
	PH.note("bricks-moved", moved)
end)
PH.run(190)
