-- physics: frames=200 context=server tags=bowling,rolling,impact chaotic studio-version=0.747
-- A rolling ball strikes a triangular rack of ten free pins.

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

local function fallen(parts)
	local count = 0
	for _, part in parts do
		if math.abs(part.CFrame.UpVector.Y) < 0.6 then count += 1 end
	end
	return count
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local pins = {}
for row = 0, 3 do
	for col = 0, row do
		local index = #pins + 1
		pins[index] = block("Pin" .. index, V(0.9, 3.4, 0.9), CF(5 + row * 1.55, 1.7, (col - row / 2) * 1.65))
	end
end
local shot = ball("Ball", 3.4, V(-20, 1.72, 0.22))
shot.CustomPhysicalProperties = PhysicalProperties.new(2.5, 0.5, 0.25)
PH.at(15, function()
	shot.AssemblyLinearVelocity = V(46, 0, 0)
	shot.AssemblyAngularVelocity = V(0, 0, -46 / 1.7)
end)
PH.trace(shot, "ball")
PH.trace(pins[1], "head-pin")
PH.trace(pins[10], "corner-pin")
PH.watch(pins[1].Touched, "head-contact")

PH.at(200, function()
	PH.note("pins-down", fallen(pins))
end)
PH.run(200)
