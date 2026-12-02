-- physics: frames=155 context=server tags=explosion,impulse,arena chaotic studio-version=0.747
-- A game Explosion scatters eight counters. A later impulse sends one counter over the scoring ring.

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

local discs, hit = {}, {}
for i = 1, 8 do
	local phi = 2 * math.pi * i / 8
	discs[i] = puck("Counter" .. i, 2.3, 0.65, V(5 * math.cos(phi), 0.38, 5 * math.sin(phi)))
end
PH.at(20, function()
	local blast = Instance.new("Explosion")
	blast.ExplosionType = Enum.ExplosionType.NoCraters
	blast.BlastRadius, blast.BlastPressure, blast.DestroyJointRadiusPercent = 10, 80000, 0
	blast.Position = V(0, 0.4, 0)
	PH.watch(blast.Hit, "hit", function(p) if table.find(discs, p) then hit[p] = true end return p.Name end)
	blast.Parent = workspace
end)
PH.at(70, function()
	local p = discs[1]
	p:ApplyImpulse(V(28, 8, 22) * p.AssemblyMass)
end)
PH.trace(discs[1], "bonus")
PH.trace(discs[5], "opposite")

PH.at(155, function()
	local outside, contacts = 0, 0
	for _, p in discs do if V(p.Position.X, 0, p.Position.Z).Magnitude > 10 then outside += 1 end end
	for _ in hit do contacts += 1 end
	PH.note("blast-hits", contacts)
	PH.note("outside", outside)
end)
PH.run(155)
