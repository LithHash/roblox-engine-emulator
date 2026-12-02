-- physics: frames=240 context=server tags=domino,branch,contact chaotic studio-version=0.747
-- A wide tile splits an incoming row into two rows. Both ends tip.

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

local tiles, ends = {}, {}
for i = 1, 8 do
	tiles[i] = block("Stem" .. i, V(0.5, 4, if i == 8 then 5 else 1.8), CF(-16 + 1.7 * i, 2, 0))
end
for _, side in { -1, 1 } do
	for j = 1, 10 do
		local tile = block("Arm" .. side .. "_" .. j, V(0.5, 4, 1.8), CF(-2.4 + j * 1.65, 2, side * (1.25 + 0.32 * j)) * CFrame.Angles(0, -side * 0.18, 0))
		table.insert(tiles, tile)
		if j == 10 then table.insert(ends, tile) end
	end
end
PH.at(15, function()
	local first = tiles[1]
	first:ApplyImpulseAtPosition(first.CFrame.RightVector * first.AssemblyMass * 9, first.Position + V(0, 1.7, 0))
end)
PH.trace(tiles[1], "starter")
PH.trace(tiles[#tiles], "last")
PH.watch(tiles[#tiles].Touched, "last-touch")
PH.trace(ends[1], "other-end")

PH.at(240, function()
	PH.note("fallen", fallen(tiles))
	PH.note("ends", fallen(ends))
end)
PH.run(240)
