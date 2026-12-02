-- physics: frames=240 context=server tags=contact,sleep studio-version=0.747
-- Frictionless contact separates the sleep test from material deceleration.
workspace.Gravity = 196.2
local material = PhysicalProperties.new(1, 0, 0, 1, 1)
PH.part({ Anchored = true, Size = Vector3.new(140, 4, 300), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = material })
for i, speed in { 0, 0.01, 0.03, 0.05, 0.08, 0.1, 0.2, 0.3, 0.31, 0.32, 0.329, 0.33, 0.331, 0.34, 0.4, 0.41, 0.42, 0.43, 0.5, 0.75, 1, 2, 4 } do
	for mode, radius in { 1, 1, 0.5, 2 } do
		local x, z = (mode - 2.5) * 28, (i - 12) * 10
		local p = PH.part({ Shape = if mode == 1 then Enum.PartType.Block else Enum.PartType.Ball, Size = Vector3.one * (2 * radius),
			Position = Vector3.new(x, radius, z), CustomPhysicalProperties = material })
		PH.at(80, function()
			if mode == 1 then p.AssemblyLinearVelocity = Vector3.new(speed, 0, 0) else p.AssemblyAngularVelocity = Vector3.new(0, speed, 0) end
		end)
		PH.trace(p, string.format("speed%d_%d", mode, i))
	end
end
local seen = 0
local count = PH.watch(game:GetService("RunService").PostSimulation, "awake", function()
	seen += 1
	return string.format("%d %d", seen, workspace:GetNumAwakeParts())
end)
PH.run(240)
count:Disconnect()
