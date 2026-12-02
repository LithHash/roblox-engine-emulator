-- physics: frames=100 context=server tags=contact,friction,rest studio-version=0.747
workspace.Gravity = 196.2
for row, mu in { 0.1, 0.3, 0.5, 1 } do
	local material = PhysicalProperties.new(1, mu, 0, 1, 1)
	for col, ratio in { 0.5, 0.8, 0.95, 0.99, 1, 1.01, 1.05, 1.2, 1.4, 1.7, 2, 3 } do
		local slope = math.atan(mu * ratio)
		local cf = CFrame.new((col - 6) * 95, 0, (row - 2) * 16) * CFrame.Angles(0, 0, slope)
		PH.part({ Anchored = true, Size = Vector3.new(90, 2, 12), CFrame = cf * CFrame.new(0, -1, 0), CustomPhysicalProperties = material })
		local box = PH.part({ Size = Vector3.new(6, 1, 5), CFrame = cf * CFrame.new(0, 0.5, 0), CustomPhysicalProperties = material })
		PH.trace(box, string.format("r%d_%d", row, col))
	end
end
PH.run(100)
