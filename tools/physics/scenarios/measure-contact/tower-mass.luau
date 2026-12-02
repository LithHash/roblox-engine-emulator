-- physics: frames=300 context=server tags=contact,stack,rest chaotic studio-version=0.747
workspace.Gravity = 196.2
PH.part({ Anchored = true, Size = Vector3.new(240, 4, 60), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = PhysicalProperties.new(1, 0.5, 0, 1, 1) })
local function cube(x, y, density, label)
	local p = PH.part({ Size = Vector3.one * 2, Position = Vector3.new(x, y, 0), CustomPhysicalProperties = PhysicalProperties.new(density, 0.5, 0, 1, 1) })
	PH.trace(p, label)
end
for level = 1, 10 do cube(-80, level * 2 - 1, 1, "level" .. level) end
for i, ratio in { 1, 10, 100, 1000 } do
	for order = 1, 2 do
		local x = -56 + (i * 2 + order - 3) * 20
		local low, high = 0.1, ratio * 0.1
		cube(x, 1, if order == 1 then high else low, string.format("bottom%d_%d", i, order))
		cube(x, 3, if order == 1 then low else high, string.format("top%d_%d", i, order))
	end
end
local seen = 0
local count = PH.watch(game:GetService("RunService").PostSimulation, "awake", function()
	seen += 1
	return string.format("%d %d", seen, workspace:GetNumAwakeParts())
end)
PH.run(300)
count:Disconnect()
