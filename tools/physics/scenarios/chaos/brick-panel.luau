-- physics: frames=250 context=server tags=wall,impact,bricks perf chaotic studio-version=0.747
-- A heavy ball hits a panel of 500 loose bricks. The count measures displacement across the whole wall.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local bricks, starts = {}, {}
for row = 1, 20 do
	for col = 1, 25 do
		local at = V(0, row - 0.5, (col - 13) * 1.25 + (row % 2) * 0.32)
		local b = block("Brick" .. row .. "_" .. col, V(1, 1, 1.25), CF(at))
		table.insert(bricks, b)
		table.insert(starts, at)
	end
end
local ballPart = ball("Ball", 6, V(-16, 3.1, 0), true)
ballPart.CustomPhysicalProperties = PhysicalProperties.new(7, 0.4, 0.12)
PH.at(25, function()
	ballPart.Anchored = false
	ballPart.AssemblyLinearVelocity = V(58, 0, 0)
end)
PH.trace(ballPart, "ball")
PH.trace(bricks[63], "near-impact")
PH.trace(bricks[488], "top-centre")
PH.trace(bricks[500], "top-end")
PH.watch(ballPart.Touched, "ball-touch")

PH.at(250, function()
	local moved, standing = 0, 0
	for i, p in bricks do
		if (p.Position - starts[i]).Magnitude > 1 then moved += 1 end
		if p.Position.Y > 12 then standing += 1 end
	end
	PH.note("moved", moved)
	PH.note("high-bricks", standing)
end)
PH.run(250)
