-- physics: frames=180 context=server tags=raft,ice,friction,cargo chaotic studio-version=0.747
-- A welded raft with one loose parcel coasts over ice and through a timing gate.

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

local function sensor(name, size, cf)
	local zone = block(name, size, cf, true)
	zone.CanCollide = false
	return zone
end

local ice = block("Ice", V(100, 1, 16), CF(0, -0.5, 0), true)
ice.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.01, 0, 100, 1)
local raft = block("Deck", V(9, 0.6, 5), CF(-18, 0.8, 0))
for _, z in { -1.65, 1.65 } do
	local runner = block("Runner", V(8, 0.5, 0.55), CF(-18, 0.25, z))
	runner.CustomPhysicalProperties = ice.CustomPhysicalProperties
	weld(raft, runner)
end
local parcel = block("Parcel", V(1.8, 1.8, 1.8), CF(-18, 2.03, 0))
local line = sensor("Gate", V(0.4, 6, 11), CF(4, 2, 0))
local crossed = false
PH.watch(line.Touched, "gate", function(p) if p == raft then crossed = true end return p.Name end)
PH.at(15, function()
	raft.AssemblyLinearVelocity = V(16, 0, 0)
	parcel.AssemblyLinearVelocity = V(16, 0, 0)
end)
PH.trace(raft, "deck")
PH.trace(parcel, "parcel")

PH.at(180, function()
	PH.note("crossed", if crossed then 1 else 0)
	PH.note("cargo-aboard", if (raft.Position - parcel.Position).Magnitude < 4 then 1 else 0)
end)
PH.run(180)
