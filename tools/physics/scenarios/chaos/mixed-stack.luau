-- physics: frames=240 context=server tags=tower,shapes,collapse perf chaotic studio-version=0.747
-- A retracting base releases a tower of boxes, balls and cylinders onto a floor.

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

local function puck(name, diameter, height, position)
	return PH.part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = V(height, diameter, diameter),
		CFrame = CF(position) * CFrame.Angles(0, 0, math.pi / 2),
	})
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local gate = block("Shelf", V(9, 0.5, 9), CF(0, 5, 0), true)
local all = {}
for layer = 1, 12 do
	for col = 1, 4 do
		local x, z = (col % 2 - 0.5) * 2.3, (math.floor((col - 1) / 2) - 0.5) * 2.3
		local pos = V(x + (layer % 2) * 0.18, 5.25 + (layer - 0.5) * 1.6, z)
		local kind = (layer + col) % 3
		local p
		if kind == 0 then p = ball("Ball", 1.6, pos)
		elseif kind == 1 then p = puck("Cylinder", 1.9, 1.6, pos)
		else p = block("Box", V(1.9, 1.6, 1.9), CF(pos)) end
		table.insert(all, p)
	end
end
PH.at(15, function() gate.CFrame += V(18, 0, 0) end)
PH.trace(all[1], "base")
PH.trace(all[24], "middle")
PH.trace(all[48], "crown")
PH.watch(all[#all].Touched, "crown-touch")

PH.at(240, function()
	local low, scattered = 0, 0
	for _, p in all do
		if p.Position.Y < 5 then low += 1 end
		if math.abs(p.Position.X) > 3 or math.abs(p.Position.Z) > 3 then scattered += 1 end
	end
	PH.note("below-shelf", low)
	PH.note("outside-footprint", scattered)
end)
PH.run(240)
