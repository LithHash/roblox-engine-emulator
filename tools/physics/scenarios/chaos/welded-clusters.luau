-- physics: frames=215 context=server tags=weld,assemblies,pile perf chaotic studio-version=0.747
-- Sixty three-part welded clusters drop in alternating orientations and settle together.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function weld(first, second)
	local link = Instance.new("WeldConstraint")
	link.Part0 = first
	link.Part1 = second
	link.Parent = first
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local roots, arms = {}, {}
for i = 0, 59 do
	local x, z = (i % 5 - 2) * 3.4, (math.floor(i / 5) % 3 - 1) * 3.4
	local pose = CF(x, 5 + math.floor(i / 15) * 3.5, z) * CFrame.Angles(0.18 * (i % 3), 0.4 * (i % 5), 0.15)
	local center = block("Hub" .. i, V(1.3, 1.3, 1.3), pose)
	local arm = block("LongArm", V(2, 0.6, 0.7), pose * CF(1.4, 0, 0))
	weld(center, arm)
	weld(center, block("CrossArm", V(0.6, 1.1, 2), pose * CF(0, 0.36, 1.2)))
	table.insert(roots, center)
	table.insert(arms, arm)
end
PH.trace(roots[1], "lower")
PH.trace(roots[29], "middle")
PH.trace(roots[60], "upper")
PH.watch(roots[60].Touched, "upper-contact")

PH.at(215, function()
	local low, errorMax = 0, 0
	for i, p in roots do
		if p.Position.Y < 8 then low += 1 end
		errorMax = math.max(errorMax, math.abs((p.Position - arms[i].Position).Magnitude - 1.4))
	end
	PH.note("below-eight", low)
	PH.note("max-weld-error", errorMax)
end)
PH.run(215)
