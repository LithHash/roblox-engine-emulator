-- physics: frames=60 context=server tags=contact,penetration,stepping studio-version=0.747
workspace.Gravity = 0
local m = PhysicalProperties.new(1, 0, 0, 1, 1)
PH.part({ Anchored = true, Size = Vector3.new(2048, 1024, 2048), Position = Vector3.new(0, -512, 0), CustomPhysicalProperties = m })
local witness = PH.part({ CanCollide = false, Size = Vector3.one, Position = Vector3.new(0, 30, 0) })
witness.AssemblyLinearVelocity = Vector3.new(24, 0, 0)
PH.trace(witness, "time")
local ordinal = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "clock", function(dt)
	ordinal += 1
	return string.format("%d %.9g", ordinal, dt)
end)
PH.at(15, function()
	for i, depth in { 0.02, 0.05, 0.1, 0.25, 0.5, 1, 2, 4, 8, 20, 64, 256, 480 } do
		local p = PH.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 4, Position = Vector3.new((i - 7) * 12, 2 - depth, 0), CustomPhysicalProperties = m })
		PH.trace(p, "depth" .. i)
	end
end)
PH.run(60)
clock:Disconnect()
