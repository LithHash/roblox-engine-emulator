-- physics: frames=420 context=server tags=domino,curve,contact chaotic studio-version=0.747
-- A tile tips its neighbour along a tightening spiral that passes its starting point.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function fallen(parts)
	local count = 0
	for _, part in parts do
		if math.abs(part.CFrame.UpVector.Y) < 0.6 then count += 1 end
	end
	return count
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local tiles = {}
local angle = 0
for i = 1, 43 do
	local radius = 12 - (i - 1) * 0.1
	local x, z = radius * math.sin(angle), radius * math.cos(angle)
	tiles[i] = block("Tile" .. i, V(0.5, 4, 2), CF(x, 2, z) * CFrame.Angles(0, angle, 0))
	angle += 1.65 / radius
end
PH.at(15, function()
	local first = tiles[1]
	first:ApplyImpulseAtPosition(first.CFrame.RightVector * first.AssemblyMass * 9, first.Position + V(0, 1.7, 0))
end)
PH.trace(tiles[1], "starter")
PH.trace(tiles[#tiles], "last")
PH.watch(tiles[#tiles].Touched, "last-touch")

PH.at(420, function()
	PH.note("fallen", fallen(tiles))
end)
PH.run(420)
