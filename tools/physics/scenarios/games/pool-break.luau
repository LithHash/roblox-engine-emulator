-- physics: frames=190 context=server tags=pool,impact,rail chaotic studio-version=0.747
-- The cue ball breaks a rack of fifteen balls on a table enclosed by four cushions.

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

block("Table", V(56, 1, 30), CF(0, -0.5, 0), true)
for _, side in { -1, 1 } do
	block("Cushion", V(1, 3, 32), CF(side * 28, 1, 0), true)
	block("Cushion", V(56, 3, 1), CF(0, 1, side * 15), true)
end

local rack, starts = {}, {}
for row = 0, 4 do
	for col = 0, row do
		local p = V(4 + row * 1.75, 1.01, (col - row / 2) * 2.02)
		local object = ball("Object" .. (#rack + 1), 2, p)
		object.CustomPhysicalProperties = PhysicalProperties.new(1, 0.15, 0.85, 1, 100)
		table.insert(rack, object)
		table.insert(starts, p)
	end
end
local cue = ball("Cue", 2, V(-18, 1.01, 0.14))
cue.CustomPhysicalProperties = rack[1].CustomPhysicalProperties
PH.at(15, function() cue.AssemblyLinearVelocity = V(60, 0, 0) end)
PH.trace(cue, "cue")
PH.trace(rack[1], "apex")
PH.trace(rack[15], "corner")
PH.watch(rack[1].Touched, "apex-touch")

PH.at(190, function()
	local scattered = 0
	for i, object in rack do
		if (object.Position - starts[i]).Magnitude > 2 then scattered += 1 end
	end
	PH.note("scattered", scattered)
end)
PH.run(190)
