-- physics: frames=55 context=server tags=contact,penetration studio-version=0.747
workspace.Gravity = 0
local material = PhysicalProperties.new(1, 0, 0, 1, 1)
for row, shape in { Enum.PartType.Ball, Enum.PartType.Block } do
	for col, depth in { 0.001, 0.005, 0.01, 0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 4, 8, 20 } do
		local x, z = (col - 7) * 18, (row - 1) * 20
		PH.part({ Anchored = true, Size = Vector3.new(16, 48, 16), Position = Vector3.new(x, -24, z), CustomPhysicalProperties = material })
		PH.trace(PH.part({ Shape = shape, Size = Vector3.one * 4, Position = Vector3.new(x, 2 - depth, z), CustomPhysicalProperties = material }), string.format("d%d_%d", row, col))
	end
end
for i, offset in { 0, 0.1, -0.1, 1, -1 } do
	local x = (i - 3) * 18
	PH.part({ Anchored = true, Size = Vector3.new(8, 24, 24), Position = Vector3.new(x, 0, 65), CustomPhysicalProperties = material })
	PH.trace(PH.part({ Size = Vector3.one * 2, Position = Vector3.new(x + offset, 0, 65), CustomPhysicalProperties = material }), "inside" .. i)
end
PH.run(55)
