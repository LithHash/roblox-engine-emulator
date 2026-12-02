-- physics: frames=240 context=server tags=stack,friction,impulse chaotic studio-version=0.747
-- A lateral blow ejects the centre block from an alternating eight-layer tower.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local blocks = {}
local target
for level = 1, 8 do
	for col = -1, 1 do
		local cross = level % 2 == 0
		local piece = block("Block" .. level .. "_" .. col, if cross then V(1, 1, 3.1) else V(3.1, 1, 1),
			CF(if cross then 1.05 * col else 0, level - 0.5, if cross then 0 else 1.05 * col))
		table.insert(blocks, piece)
		if level == 3 and col == 0 then target = piece end
	end
end
PH.trace(target, "extracted")
PH.trace(blocks[#blocks], "top")
PH.watch(target.TouchEnded, "released")
PH.at(30, function() target:ApplyImpulse(V(1, 0, 0) * target.AssemblyMass * 95) end)

PH.at(240, function()
	local offTower = 0
	for _, piece in blocks do
		if math.abs(piece.Position.X) > 3 or math.abs(piece.Position.Z) > 3 then offTower += 1 end
	end
	PH.note("ejected", if target.Position.X > 4 then 1 else 0)
	PH.note("off-tower", offTower)
	PH.note("top-height", blocks[#blocks].Position.Y)
end)
PH.run(240)
