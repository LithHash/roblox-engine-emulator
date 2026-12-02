-- physics: frames=24 context=server tags=contact,fast studio-version=0.747
-- Starting phase changes where the next discrete step lands relative to a wall.
workspace.Gravity = 0
local material = PhysicalProperties.new(1, 0, 0, 1, 1)
for row, thickness in { 0.05, 0.2, 1, 4 } do
	for col, speed in { 30, 60, 120, 240, 480, 960, 1920, 3840 } do
		for phase, fraction in { 0.05, 0.4, 0.8 } do
			local z = ((row - 1) * 8 + col) * 12
			local y = (phase - 1) * 14
			for i, shape in { Enum.PartType.Block, Enum.PartType.Ball } do
				local lane = z + (i - 1) * 5
				PH.part({ Anchored = true, Size = Vector3.new(thickness, 8, 4), Position = Vector3.new(0, y, lane), CustomPhysicalProperties = material })
				local x = -thickness / 2 - 0.5 - 2 - fraction * speed / 240
				local p = PH.part({ Shape = shape, Size = Vector3.one, Position = Vector3.new(x, y, lane), CustomPhysicalProperties = material })
				p.AssemblyLinearVelocity = Vector3.new(speed, 0, 0)
				PH.trace(p, string.format("t%d_%d_%d_%d", row, col, phase, i))
			end
		end
	end
end
PH.run(24)
