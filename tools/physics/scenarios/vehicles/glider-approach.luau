-- physics: frames=180 context=server tags=glider,vector-force,landing chaotic studio-version=0.747
-- A glider with part fluid forces disabled descends under a constant lift force and lands on the runway.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function weld(first, second)
	local link = Instance.new("WeldConstraint")
	link.Part0 = first
	link.Part1 = second
	link.Parent = first
end

local runway = block("Runway", V(140, 1, 30), CF(25, -0.5, 0), true)
local fuselage = block("Fuselage", V(5, 1, 1), CF(-20, 17, 0))
local wing = block("Wing", V(2, 0.3, 9), CF(-20, 17.45, 0))
wing.EnableFluidForces, fuselage.EnableFluidForces = false, false
weld(fuselage, wing)
local attach = Instance.new("Attachment", fuselage)
local lift = Instance.new("VectorForce")
lift.Attachment0 = attach
lift.ApplyAtCenterOfMass = true
lift.RelativeTo = Enum.ActuatorRelativeTo.World
lift.Force = V(0, fuselage.AssemblyMass * workspace.Gravity * 0.9, 0)
lift.Parent = fuselage
fuselage.AssemblyLinearVelocity = V(31, 0, 0)
local landedAt = -100
PH.watch(runway.Touched, "touchdown", function(p)
	if p == fuselage and landedAt == -100 then landedAt = fuselage.Position.X end
	return p.Name
end)
PH.trace(fuselage, "glider")

PH.at(180, function()
	PH.note("touchdown-x", landedAt)
	PH.note("final-height", fuselage.Position.Y)
end)
PH.run(180)
