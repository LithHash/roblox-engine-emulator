-- physics: frames=155 context=server tags=contact,stepping studio-version=0.747
-- Upward launch crosses adaptive speed bands twice, with the opposite speed history at the same speed.
workspace.Gravity = 192
PH.part({ Anchored = true, Size = Vector3.new(420, 4, 140), Position = Vector3.new(0, -2, 0) })
for i, side in { 0.2, 0.5, 1, 2, 4, 8 } do
	local p = PH.part({ Size = Vector3.one * side, Position = Vector3.new((i - 3) * 55, 75 + side / 2, 0) })
	p.AssemblyLinearVelocity = Vector3.new(0, 180, 0)
	PH.trace(p, "up" .. i)
end
PH.run(155)
