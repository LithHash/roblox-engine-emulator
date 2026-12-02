-- physics: frames=36 context=server tags=contact,restitution studio-version=0.747
workspace.Gravity = 0
local material = PhysicalProperties.new(1, 0, 1, 1, 1)
PH.part({ Anchored = true, Size = Vector3.new(250, 4, 24), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = material })
for i, speed in { 0.02, 0.05, 0.1, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 5, 6, 8, 10, 12, 16, 24, 32, 64 } do
	for side, gap in { 0, speed / 120 } do
		local ball = PH.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, Position = Vector3.new((i - 10) * 8, 1 + gap, (side - 1) * 6),
			CustomPhysicalProperties = material })
		ball.AssemblyLinearVelocity = Vector3.new(0, -speed, 0)
		PH.trace(ball, string.format("v%d_%d", i, side))
	end
end
PH.run(36)
