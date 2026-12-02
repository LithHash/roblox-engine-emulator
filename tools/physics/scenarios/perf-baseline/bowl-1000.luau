-- physics: frames=180 context=server tags=perf,balls perf chaotic studio-version=0.747

local scene = Instance.new("Folder")
scene.Parent = workspace

PH.part({ Anchored = true, Size = Vector3.new(52, 1, 52), Position = Vector3.new(0, -0.5, 0) }, scene)
for sector = 0, 15 do
	local theta = sector * math.pi / 8
	local outward = Vector3.new(math.cos(theta), 0, math.sin(theta))
	local centre = outward * 17 + Vector3.new(0, 5, 0)
	PH.part({
		Anchored = true, Size = Vector3.new(8.3, 12, 1),
		CFrame = CFrame.lookAt(centre, centre - outward) * CFrame.Angles(math.rad(30), 0, 0),
	}, scene)
end
for i = 0, 999 do
	local x = (i % 10 - 4.5) * 2.15
	local z = (math.floor(i / 10) % 10 - 4.5) * 2.15
	local ball = PH.part({
		Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2),
		Position = Vector3.new(x, 9 + math.floor(i / 100) * 2.15, z),
	}, scene)
	ball.AssemblyLinearVelocity = Vector3.new(z * 1.5, -2, -x * 1.5)
	if i == 0 then PH.trace(ball, "ball") end
end
PH.run(180)
