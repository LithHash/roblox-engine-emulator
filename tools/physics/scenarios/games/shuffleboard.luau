-- physics: frames=180 context=server tags=pucks,friction,impact chaotic studio-version=0.747
-- A sliding disc hits a stationary scoring disc and moves it across the scoring line.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function puck(name, diameter, height, position)
	return PH.part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = V(height, diameter, diameter),
		CFrame = CF(position) * CFrame.Angles(0, 0, math.pi / 2),
	})
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local function sensor(name, size, cf)
	local zone = block(name, size, cf, true)
	zone.CanCollide = false
	return zone
end

local striker = puck("Striker", 3, 0.5, V(-11, 0.26, 0.24))
local target = puck("Counter", 3, 0.5, V(2, 0.26, 0))
for _, p in { striker, target } do p.CustomPhysicalProperties = PhysicalProperties.new(1, 0.06, 0.65, 100, 40) end
local line = sensor("Line", V(0.3, 2, 10), CF(8, 1, 0))
local scored = false
PH.watch(line.Touched, "line", function(p) if p == target then scored = true end return p.Name end)
PH.trace(striker, "striker")
PH.trace(target, "counter")
PH.at(20, function() striker:ApplyImpulse(V(36, 0, 0) * striker.AssemblyMass) end)

PH.at(180, function()
	PH.note("scored", if scored then 1 else 0)
	PH.note("counter-x", target.Position.X)
end)
PH.run(180)
