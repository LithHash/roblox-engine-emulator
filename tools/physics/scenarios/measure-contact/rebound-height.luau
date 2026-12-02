-- physics: frames=145 context=server tags=contact,restitution studio-version=0.747
workspace.Gravity = 196.2
for i, coefficient in { 0, 0.1, 0.25, 0.5, 0.75, 0.9, 1 } do
	local material = PhysicalProperties.new(1, 0, coefficient, 1, 1)
	local x = (i - 4) * 12
	PH.part({ Anchored = true, Size = Vector3.new(10, 4, 10), Position = Vector3.new(x, -2, 0), CustomPhysicalProperties = material })
	PH.trace(PH.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2, Position = Vector3.new(x, 33, 0), CustomPhysicalProperties = material }), "height" .. i)
end
PH.run(145)
