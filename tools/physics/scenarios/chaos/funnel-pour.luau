-- physics: frames=310 context=server tags=funnel,particles,packing perf chaotic studio-version=0.747
-- Two hundred balls drain through four sloping funnel walls into a collection tray.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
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

for _, s in { -1, 1 } do
	block("Side", V(15, 0.5, 29), CF(s * 8.5, 8, 0) * CFrame.Angles(0, 0, s * math.rad(38)), true)
	block("Side", V(29, 0.5, 15), CF(0, 8, s * 8.5) * CFrame.Angles(-s * math.rad(38), 0, 0), true)
end
local tray = block("Tray", V(25, 1, 25), CF(0, -0.5, 0), true)
for _, s in { -1, 1 } do
	block("Rim", V(25, 3, 0.5), CF(0, 1.5, s * 12.5), true)
	block("Rim", V(0.5, 3, 25), CF(s * 12.5, 1.5, 0), true)
end
local all = {}
for i = 0, 199 do
	local x = (i % 10 - 4.5) * 1.45
	local z = (math.floor(i / 10) % 5 - 2) * 2
	local pos = V(x + PH.rng:NextNumber(-0.15, 0.15), 15 + math.floor(i / 50) * 1.8, z)
	local p = ball("Pellet" .. i, 1.15, pos)
	all[p] = true
	if i == 0 or i == 98 or i == 199 then PH.trace(p, "sample-" .. i) end
end
local received = arrivals(tray, all)

PH.at(310, function()
	local below = 0
	for p in all do if p.Position.Y < 3.5 then below += 1 end end
	PH.note("through-throat", below)
	PH.note("tray-contacts", received())
end)
PH.run(310)
