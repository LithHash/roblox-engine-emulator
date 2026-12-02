-- physics: frames=240 context=server tags=contact,drop,rest studio-version=0.747
-- Each body's lowest point starts 12 studs above the same plane. Cylinders lie on their side.
local surface = PhysicalProperties.new(1, 0.5, 0.45, 1, 1)
workspace.Gravity = 196.2
PH.part({ Anchored = true, Size = Vector3.new(320, 4, 320), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = surface })
for row, shape in { "Block", "Ball", "Cylinder", "Wedge" } do
	for col, side in { 0.2, 1, 4, 50 } do
		local props = {
			Size = Vector3.one * side, Position = Vector3.new((col - 2.5) * 65, 12 + side / 2, (row - 2.5) * 65),
			CustomPhysicalProperties = surface,
		}
		if shape == "Wedge" then props.ClassName = "WedgePart" else props.Shape = Enum.PartType[shape] end
		PH.trace(PH.part(props), shape .. col)
	end
end
PH.run(240)
