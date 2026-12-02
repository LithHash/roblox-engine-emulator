-- physics: frames=240 context=server tags=conveyor,friction,catch chaotic studio-version=0.747
-- An anchored belt carries six crates over its lip and into a lower bin.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function arrivals(sensor, cargo)
	local seen = {}
	PH.watch(sensor.Touched, "arrival", function(other)
		if cargo[other] then seen[other] = true end
		return other.Name
	end)
	return function()
		local count = 0
		for _ in seen do count += 1 end
		return count
	end
end

local belt = block("Belt", V(24, 1, 7), CF(-5, 4, 0), true)
belt.AssemblyLinearVelocity = V(16, 0, 0)
local bin = block("Bin", V(16, 1, 10), CF(14, -0.5, 0), true)
block("Backstop", V(0.7, 5, 10), CF(21.5, 2.5, 0), true)
for _, s in { -1, 1 } do block("Side", V(16, 4, 0.6), CF(14, 2, s * 5), true) end
local crates, source = {}, {}
for i = 1, 6 do
	local c = block("Crate" .. i, V(1.6, 1.6, 1.6), CF(-15 + 2.8 * (i - 1), 5.34, (i % 2 - 0.5) * 2))
	crates[i], source[c] = c, true
end
local received = arrivals(bin, source)
PH.trace(crates[1], "tail")
PH.trace(crates[6], "lead")

PH.at(240, function()
	PH.note("delivered", received())
end)
PH.run(240)
