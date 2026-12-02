-- physics: frames=20 context=server tags=contact,restitution studio-version=0.747
-- Zero gravity keeps incoming and outgoing normal speeds constant between contacts.
workspace.Gravity = 0
local coefficients = { 0, 0.25, 0.5, 0.75, 1 }
local weights = { { 1, 1 }, { 1, 3 }, { 7, 1 }, { 0, 1 }, { 1, 0 }, { 0, 0 } }
for group, pair in weights do
	for row, floorE in coefficients do
		for col, ballE in coefficients do
			local x, z = (col - 3) * 8, (group * 6 + row) * 8
			PH.part({ Anchored = true, Size = Vector3.new(6, 4, 6), Position = Vector3.new(x, -2, z),
				CustomPhysicalProperties = PhysicalProperties.new(1, 0, floorE, 1, pair[1]) })
			local ball = PH.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, Position = Vector3.new(x, 2.5, z),
				CustomPhysicalProperties = PhysicalProperties.new(1, 0, ballE, 1, pair[2]) })
			ball.AssemblyLinearVelocity = Vector3.new(0, -32, 0)
			PH.trace(ball, string.format("e%d_%d_%d", group, row, col))
		end
	end
end
PH.run(20)
