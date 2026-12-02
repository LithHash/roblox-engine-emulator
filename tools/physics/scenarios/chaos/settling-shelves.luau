-- physics: frames=230 context=server tags=collapse,cascade,stack perf chaotic studio-version=0.747
-- Three staggered shelves withdraw in succession and drop 96 blocks into one stack.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local boxes = {}
for level = 1, 3 do
	local y = level * 4
	local shelf = block("Shelf" .. level, V(17, 0.5, 11), CF(0, y, 0), true)

	for i = 0, 31 do
		local x, z = (i % 8 - 3.5) * 1.9 + level * 0.15, (math.floor(i / 8) - 1.5) * 2
		table.insert(boxes, block("Load" .. level .. "_" .. i, V(1.65, 1.65, 1.65), CF(x, y + 1.12, z)))
	end
	PH.at(22 + level * 24, function() shelf.CFrame += V(26, 0, 0) end)
end
PH.trace(boxes[1], "bottom")
PH.trace(boxes[48], "middle")
PH.trace(boxes[96], "top")
PH.watch(boxes[96].Touched, "top-contact")

PH.at(230, function()
	local compact, quiet = 0, 0
	for _, p in boxes do
		if p.Position.Y < 7 then compact += 1 end
		if p.AssemblyLinearVelocity.Magnitude < 0.5 then quiet += 1 end
	end
	PH.note("below-seven", compact)
	PH.note("slow", quiet)
end)
PH.run(230)
