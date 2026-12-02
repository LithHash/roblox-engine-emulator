-- physics: frames=180 context=server tags=contact,friction,rolling studio-version=0.747
workspace.Gravity = 196.2
for group, mu in { 0, 0.3, 1 } do
	local material = PhysicalProperties.new(1, mu, 0, 1, 1)
	for col, kind in { "ball", "wheel", "spinBall", "spinDisk", "spinBox", "slideX", "slideZ", "slideDiagonal", "slipBall", "slipWheel" } do
		local x, z = (col - 5) * 110, (group - 2) * 125
		PH.part({ Anchored = true, Size = Vector3.new(106, 4, 120), Position = Vector3.new(x, -2, z), CustomPhysicalProperties = material })
		local shape, size, cf = Enum.PartType.Block, Vector3.new(5, 1, 5), CFrame.new(x, 0.5, z)
		if string.find(string.lower(kind), "ball") then
			shape, size, cf = Enum.PartType.Ball, Vector3.one * 4, CFrame.new(x, 2, z)
		elseif kind == "wheel" or kind == "slipWheel" then
			shape, size, cf = Enum.PartType.Cylinder, Vector3.new(2, 4, 4), CFrame.new(x, 2, z)
		elseif kind == "spinDisk" then
			shape, size, cf = Enum.PartType.Cylinder, Vector3.new(1, 4, 4), CFrame.new(x, 0.5, z) * CFrame.Angles(0, 0, math.pi / 2)
		end
		local p = PH.part({ Shape = shape, Size = size, CFrame = cf, CustomPhysicalProperties = material })
		PH.at(48, function()
			if string.sub(kind, 1, 4) == "spin" then
				p.AssemblyAngularVelocity = Vector3.new(0, 10, 0)
			elseif string.sub(kind, 1, 5) == "slide" then
				local dir = if kind == "slideX" then Vector3.xAxis elseif kind == "slideZ" then Vector3.zAxis else Vector3.new(1, 0, 1).Unit
				p.AssemblyLinearVelocity = dir * 16
			else
				p.AssemblyLinearVelocity = Vector3.new(0, 0, 16)
				if kind == "ball" or kind == "wheel" then p.AssemblyAngularVelocity = Vector3.new(8, 0, 0) end
			end
		end)
		PH.trace(p, kind .. group)
	end
end
PH.run(180)
