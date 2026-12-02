-- physics: frames=32 context=server tags=contact,stepping studio-version=0.747
workspace.Gravity = 192
local rs = game:GetService("RunService")
local tick = 0
local signal = PH.watch(rs.PostSimulation, "clock", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
for i, size in { 0.25, 2, 12 } do
	PH.trace(PH.part({ Size = Vector3.one * size, Position = Vector3.new(20 * i, 80, 0) }), "fall" .. i)
end
for i, duration in { 0.045, 0.105 } do
	PH.at(6 + (i - 1) * 12, function()
		local start = os.clock()
		for _ = 1, 2000000 do
			if os.clock() - start >= duration then break end
		end
		PH.note("stall" .. i, os.clock() - start)
	end)
end
PH.run(32)
signal:Disconnect()
