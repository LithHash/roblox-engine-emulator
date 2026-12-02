-- physics: frames=108 context=server tags=contact,stepping studio-version=0.747
-- Identically shaped collidable bodies share one clock. The floor's top is y=0.
workspace.Gravity = 196.2
local floorMaterial = PhysicalProperties.new(1, 0.5, 0, 1, 1)
PH.part({ Anchored = true, Size = Vector3.new(420, 4, 140), Position = Vector3.new(0, -2, 0), CustomPhysicalProperties = floorMaterial })
local rs = game:GetService("RunService")
local ordinal = 0
local clock = PH.watch(rs.PostSimulation, "clock", function(dt)
	ordinal += 1
	return string.format("%d %.9g", ordinal, dt)
end)
local ok, method = pcall(function() return workspace.PhysicsSteppingMethod.Name end)
PH.note("stepping", if ok then method else "unavailable")
for i, size in { 0.2, 1, 2, 8, 50 } do
	local x = (i - 3) * 65
	local p = PH.part({ Size = Vector3.one * size, Position = Vector3.new(x, 48 + size / 2, 0), CustomPhysicalProperties = floorMaterial })
	PH.trace(p, "fall" .. i)
end
for i, size in { 0.2, 1, 2, 8 } do
	local p = PH.part({ Size = Vector3.one * size, Position = Vector3.new(-96 + 48 * i, size / 2, 48), CustomPhysicalProperties = floorMaterial })
	PH.trace(p, "slide" .. i)
	PH.at(26, function() p.AssemblyLinearVelocity = Vector3.new(16, 0, 0) end)
end
PH.run(108)
clock:Disconnect()
