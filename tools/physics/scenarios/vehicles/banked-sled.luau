-- physics: frames=180 context=server tags=sled,bank,friction chaotic studio-version=0.747
-- A sled slides downhill across a banked surface and enters the lower catch table.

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

local angle = CFrame.Angles(math.rad(5), 0, math.rad(-16))
local slope = block("Bank", V(25, 0.7, 18), CF(-2, 5, 0) * angle, true)
local approach = slope.CFrame * CF(-10, 0.75, 0)
local sled = block("Sled", V(4, 0.55, 2.5), approach)
sled.CustomPhysicalProperties = PhysicalProperties.new(1, 0.06, 0.02, 100, 1)
local ballast = block("Ballast", V(1.1, 0.8, 1.5), approach * CF(-0.2, 0.6, 0))
weld(sled, ballast)
local catch = block("Catch", V(36, 1, 34), CF(26, -0.5, 0), true)
local arrived = false
PH.watch(catch.Touched, "runout", function(p) if p == sled then arrived = true end return p.Name end)
PH.trace(sled, "sled")

PH.at(180, function()
	PH.note("runout", if arrived then 1 else 0)
	PH.note("side-drift", sled.Position.Z)
end)
PH.run(180)
