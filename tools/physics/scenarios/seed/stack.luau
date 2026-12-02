-- physics: frames=150 context=server tags=contact,stack chaotic studio-version=0.747
PH.part({ Name = "Floor", Anchored = true, Size = Vector3.new(40, 2, 40), Position = Vector3.new(0, -1, 0) })
for i = 1, 3 do
	PH.trace(PH.part({ Name = "Box" .. i, Size = Vector3.new(2, 2, 2),
		Position = Vector3.new((i - 1) * 0.2, 2 + (i - 1) * 2.2, 0) }))
end
PH.run()
