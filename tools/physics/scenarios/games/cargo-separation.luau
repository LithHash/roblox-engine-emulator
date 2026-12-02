-- physics: frames=88 context=server tags=weld,free-flight,impulse,catch studio-version=0.747
-- An airborne carrier releases a parcel. The parcel collides with the tray while its carrier continues through it.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end


local tray = block("Tray", V(25, 0.6, 12), CF(0, 2, 0), true)
block("Backstop", V(0.5, 3.5, 12), CF(12, 3.75, 0), true)
local carrier = block("Carrier", V(3, 1, 2), CF(-12, 18, 0))
local parcel = block("Parcel", V(1.2, 1.2, 1.2), CF(-10.2, 18, 0))
carrier.CanCollide, parcel.CanCollide = false, false
local latch = Instance.new("WeldConstraint")
latch.Part0, latch.Part1, latch.Parent = carrier, parcel, carrier
local received = false
PH.watch(tray.Touched, "tray", function(p) if p == parcel then received = true end return p.Name end)
PH.at(2, function()
	carrier.AssemblyLinearVelocity = V(16, 5, 0)
	carrier.AssemblyAngularVelocity = V(0, 0, 1.4)
end)
PH.at(11, function()
	latch:Destroy()
	parcel.CanCollide = true
	parcel:ApplyImpulse(V(2, 3, 0) * parcel.AssemblyMass)
end)
PH.trace(carrier, "carrier")
PH.trace(parcel, "parcel")

PH.at(88, function()
	PH.note("parcel-received", if received then 1 else 0)
	PH.note("carrier-below-tray", if carrier.Position.Y < 1 then 1 else 0)
	PH.note("parcel-height", parcel.Position.Y)
end)
PH.run(88)
