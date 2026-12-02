-- physics: frames=75 context=server tags=contact,stepping studio-version=0.747
-- Create fresh collidable bodies in PreSimulation after the frame clock has settled.
workspace.Gravity = 192
local m = PhysicalProperties.new(1, 0.5, 0, 1, 1)
PH.part({ Anchored = true, Size = Vector3.new(500, 4, 160), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = m })
local witness = PH.part({ Size = Vector3.one * 8, Position = Vector3.new(0, 300, -60), CanCollide = false })
witness.AssemblyLinearVelocity = Vector3.new(24, 0, 0)
PH.trace(witness, "time")
local ordinal = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "clock", function(dt)
	ordinal += 1
	return string.format("%d %.9g", ordinal, dt)
end)
PH.at(15, function()
	for i, length in { 0.2, 1, 2, 8, 50 } do
		local x = (i - 3) * 70
		for j, speed in { 0, 30, 90 } do
			local p = PH.part({ Size = Vector3.one * length, Position = Vector3.new(x, 90 + length / 2, (j - 2) * 70), CustomPhysicalProperties = m })
			p.AssemblyLinearVelocity = Vector3.new(0, -speed, 0)
			PH.trace(p, string.format("born%d_%d", i, j))
		end
	end
end)
PH.run(75)
clock:Disconnect()
