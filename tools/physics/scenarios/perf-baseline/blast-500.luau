-- physics: frames=150 context=server tags=perf,explosions perf chaotic studio-version=0.747

local scene = Instance.new("Folder")
scene.Parent = workspace

PH.part({ Anchored = true, Size = Vector3.new(256, 1, 256), Position = Vector3.new(0, -0.5, 0) }, scene)
for i = 0, 499 do
	local row = math.floor(i / 25) % 10
	local wall = math.floor(i / 250)
	local brick = PH.part({
		Size = Vector3.new(2, 1, 1),
		Position = Vector3.new((i % 25 - 12) * 2.01 + row % 2 * 0.3, 0.51 + row * 1.005, -2 + wall * 4),
	}, scene)
	if i == 12 then PH.trace(brick, "brick") end
end
PH.at(30, function()
	local blast = Instance.new("Explosion")
	blast.Position, blast.BlastRadius, blast.BlastPressure = Vector3.new(0, 3, 0), 40, 350000
	blast.DestroyJointRadiusPercent = 0
	blast.Parent = scene
end)
PH.run(150)
