-- physics: frames=180 context=server tags=domino,chain,contact chaotic studio-version=0.747
-- One push travels through 18 upright tiles to the last tile.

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
for i = 1, 18 do
	tiles[i] = block("Tile" .. i, V(0.55, 4, 2), CF(-17 + i * 1.8, 2, 0))
end
PH.at(15, function()
	local first = tiles[1]
	first:ApplyImpulseAtPosition(first.CFrame.RightVector * first.AssemblyMass * 9, first.Position + V(0, 1.7, 0))
end)
PH.trace(tiles[1], "starter")
PH.trace(tiles[#tiles], "last")
PH.watch(tiles[#tiles].Touched, "last-touch")

PH.at(180, function()
	PH.note("fallen", fallen(tiles))
end)
PH.run(180)
