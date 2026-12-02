-- physics: frames=36 context=server tags=contact,restitution studio-version=0.747
workspace.Gravity = 0
for row, e in { 0.01, 0.1, 0.5, 1 } do
	local m = PhysicalProperties.new(1, 0, e, 1, 1)
	local z = row * 10
	PH.part({ Anchored = true, Size = Vector3.new(240, 2, 8), Position = Vector3.new(0, -1, z), CustomPhysicalProperties = m })
	for col, speed in { 0.75, 0.79, 0.8, 0.81, 0.85, 0.89, 0.9, 0.95, 0.98, 0.99, 0.999, 1, 1.001, 1.01, 1.05, 1.1, 2, 4, 8, 12, 32, 96, 128 } do
		local p = PH.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, Position = Vector3.new((col - 12) * 8, 1, z), CustomPhysicalProperties = m })
		p.AssemblyLinearVelocity = Vector3.new(0, -speed, 0)
		PH.trace(p, string.format("cut%d_%d", row, col))
	end
end
PH.run(36)
