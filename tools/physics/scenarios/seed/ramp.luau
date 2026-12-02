-- physics: frames=100 context=server tags=contact,friction studio-version=0.747
local slope = CFrame.new(0, 12, 0) * CFrame.Angles(0, 0, math.rad(25))
PH.part({ Name = "Ramp", Anchored = true, Size = Vector3.new(48, 1, 10), CFrame = slope })
PH.part({ Name = "Floor", Anchored = true, Size = Vector3.new(100, 2, 40), Position = Vector3.new(0, -1, 0) })
local box = PH.part({ Name = "Box", Size = Vector3.new(2, 2, 2), CFrame = slope * CFrame.new(15, 1.52, 0),
	CustomPhysicalProperties = PhysicalProperties.new(1, 0.1, 0, 100, 1) })
PH.trace(box)
PH.run()
