-- physics: frames=150 context=server tags=golf,bank,ramp chaotic studio-version=0.747
-- A ball banks off a side rail and climbs an uphill green into a scoring zone.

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

local function sensor(name, size, cf)
	local zone = block(name, size, cf, true)
	zone.CanCollide = false
	return zone
end

block("Tee", V(26, 1, 16), CF(-5, -0.5, 0), true)
local cushion = block("Rail", V(26, 4, 0.5), CF(-5, 1, 6), true)
cushion.CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0.9, 1, 100)
block("Green", V(14, 0.7, 16), CF(14.7, 1.05, 0) * CFrame.Angles(0, 0, math.rad(12)), true)
local cup = sensor("Score", V(1, 7, 15), CF(18, 3, 0))
local b = ball("Ball", 1.2, V(-14, 0.61, -1))
b.CustomPhysicalProperties = PhysicalProperties.new(1, 0.12, 0.8, 1, 90)
local banked, scored = false, false
PH.watch(cushion.Touched, "bank", function(hit) if hit == b then banked = true end return hit.Name end)
PH.watch(cup.Touched, "score", function(hit) if hit == b then scored = true end return hit.Name end)
PH.trace(b, "ball")
PH.at(8, function() b.AssemblyLinearVelocity = V(42, 0, 14) end)

PH.at(150, function()
	PH.note("banked", if banked then 1 else 0)
	PH.note("scored", if scored then 1 else 0)
end)
PH.run(150)
