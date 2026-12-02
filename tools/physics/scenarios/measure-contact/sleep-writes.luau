-- physics: frames=1030 context=server tags=contact,sleep,wake studio-version=0.747
-- One resting body isolates the count change after each write. Only the last two trials add a neighbour.
workspace.Gravity = 196.2
local material = PhysicalProperties.new(1, 0.5, 0, 1, 1)
PH.note("empty", workspace:GetNumAwakeParts())
PH.part({ Anchored = true, Size = Vector3.new(100, 4, 100), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = material })
local box = PH.part({ Size = Vector3.one * 2, Position = Vector3.new(0, 1, 0), CustomPhysicalProperties = material })
PH.trace(box, "box")
local peer
local actions = {
	{ "color", function() box.Color = Color3.fromRGB(180, 90, 45) end },
	{ "velocityZero", function() box.AssemblyLinearVelocity = Vector3.zero end },
	{ "velocitySmall", function() box.AssemblyLinearVelocity = Vector3.new(0.1, 0, 0) end },
	{ "angular", function() box.AssemblyAngularVelocity = Vector3.new(0, 0.1, 0) end },
	{ "samePose", function() box.CFrame = box.CFrame end },
	{ "translate", function() box.CFrame += Vector3.new(0.2, 0, 0) end },
	{ "density", function() box.CustomPhysicalProperties = PhysicalProperties.new(2, 0.5, 0, 1, 1) end },
	{ "friction", function() box.CustomPhysicalProperties = PhysicalProperties.new(2, 0.8, 0, 1, 1) end },
	{ "size", function() box.Size += Vector3.new(0.1, 0, 0) end },
	{ "gravity", function() workspace.Gravity = 98.1 end },
	{ "touch", function()
		peer = PH.part({ Size = Vector3.one * 2, Position = box.Position + Vector3.new(0, 3, 0), CustomPhysicalProperties = material })
		PH.trace(peer, "peer")
	end },
	{ "neighbour", function() peer.AssemblyLinearVelocity = Vector3.new(3, 0, 0) end },
}
for i, action in actions do
	PH.at(i * 80, function()
		PH.note(action[1] .. "Before", workspace:GetNumAwakeParts())
		action[2]()
		PH.note(action[1] .. "After", workspace:GetNumAwakeParts())
	end)
end
local seen = 0
local count = PH.watch(game:GetService("RunService").PostSimulation, "awake", function()
	seen += 1
	return string.format("%d %d", seen, workspace:GetNumAwakeParts())
end)
PH.run(1030)
count:Disconnect()
