-- physics: frames=110 context=server tags=contact,friction studio-version=0.747
workspace.Gravity = 196.2
local coefficients = { 0, 0.3, 1 }
local weights = { { 1, 1 }, { 1, 3 }, { 7, 1 }, { 0, 1 }, { 1, 0 }, { 0, 0 } }
for group, pair in weights do
	for row, floorMu in coefficients do
		for col, boxMu in coefficients do
			local x, z = (col - 2) * 110, (group * 4 + row) * 12
			PH.part({ Anchored = true, Size = Vector3.new(104, 4, 10), Position = Vector3.new(x, -2, z),
				CustomPhysicalProperties = PhysicalProperties.new(1, floorMu, 0, pair[1], 1) })
			local box = PH.part({ Size = Vector3.new(6, 1, 5), Position = Vector3.new(x - 20, 0.5, z),
				CustomPhysicalProperties = PhysicalProperties.new(1, boxMu, 0, pair[2], 1) })
			PH.at(50, function() box.AssemblyLinearVelocity = Vector3.new(40, 0, 0) end)
			PH.trace(box, string.format("s%d_%d_%d", group, row, col))
		end
	end
end
PH.run(110)
