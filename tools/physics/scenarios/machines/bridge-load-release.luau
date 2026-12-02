-- physics: frames=200 context=server tags=rope,bridge,cargo chaotic studio-version=0.747
-- Releasing both ropes at one end tips a loaded bridge, dropping four crates onto a lower floor.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function attachment(part, worldFrame)
	local a = Instance.new("Attachment")
	a.CFrame = part.CFrame:ToObjectSpace(worldFrame)
	a.Parent = part
	return a
end

local function joint(kind, first, second, firstFrame, secondFrame)
	local constraint = Instance.new(kind)
	constraint.Attachment0 = attachment(first, firstFrame)
	constraint.Attachment1 = attachment(second, secondFrame or firstFrame)
	constraint.Parent = first
	return constraint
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

local anchor = block("Overhead", V(17, 0.6, 4), CF(0, 15, 0), true)
local span = block("Bridge", V(16, 0.6, 6), CF(0, 7, 0))
local cut = {}
for _, x in { -7, 7 } do
	for _, z in { -2, 2 } do
		local rope = joint("RopeConstraint", anchor, span, CF(x, 15, z), CF(x, 7, z))
		rope.Length = 8
		if x > 0 then table.insert(cut, rope) end
	end
end
local floor = block("Floor", V(70, 1, 40), CF(0, -0.5, 0), true)
local all = {}
for i = 1, 4 do
	local p = block("Parcel" .. i, V(1.5, 1.5, 1.5), CF(0.5 + 1.55 * i, 8.07, 0))
	all[p] = true
	if i == 4 then PH.trace(p, "outside-parcel") end
end
PH.at(30, function() for _, rope in cut do rope:Destroy() end end)
local received = arrivals(floor, all)
PH.trace(span, "bridge")

PH.at(200, function()
	PH.note("fallen", received())
end)
PH.run(200)
