-- physics: frames=90 context=server tags=contact,sleep,assembly studio-version=0.747
workspace.Gravity = 0
PH.note("empty", workspace:GetNumAwakeParts())
local function cube(x, anchored, collide)
	return PH.part({ Anchored = anchored, CanCollide = collide, Size = Vector3.one * 2, Position = Vector3.new(x, 10, 0) })
end
local floor = cube(-20, true, true)
local root, leaf, free
PH.at(3, function()
	root, leaf = cube(0, false, true), cube(4, false, true)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = root, leaf, root
	root.AssemblyLinearVelocity = Vector3.new(0, 3, 0)
	PH.trace(root, "root")
	PH.trace(leaf, "leaf")
end)
PH.at(15, function()
	free = cube(30, false, false)
	free.AssemblyLinearVelocity = Vector3.new(0, 3, 0)
	PH.trace(free, "free")
end)
PH.at(30, function() root.Anchored = true end)
PH.at(45, function() free.Anchored = true end)
PH.at(60, function() floor.AssemblyLinearVelocity = Vector3.new(1, 0, 0) end)
local seen = 0
local count = PH.watch(game:GetService("RunService").PostSimulation, "awake", function()
	seen += 1
	return string.format("%d %d", seen, workspace:GetNumAwakeParts())
end)
PH.run(90)
count:Disconnect()
