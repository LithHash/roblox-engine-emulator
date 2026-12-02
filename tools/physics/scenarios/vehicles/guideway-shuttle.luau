-- physics: frames=220 context=server tags=shuttle,prismatic,cargo chaotic studio-version=0.747
-- A servo shuttle carries a load to its end stop and returns with it aboard.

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

local rail = block("Guide", V(0.3, 0.3, 0.3), CF(-9, 2, 0), true)
rail.CanCollide = false
local car = block("Carriage", V(6, 0.7, 5), rail.CFrame)
local drive = joint("PrismaticConstraint", rail, car, rail.CFrame)
drive.ActuatorType, drive.Speed, drive.ServoMaxForce = Enum.ActuatorType.Servo, 17, 1000000
local parcel = block("Cargo", V(1.6, 1.6, 1.6), CF(-9, 3.16, 0))
for _, s in { -1, 1 } do
	local wall = block("End", V(0.4, 2, 5), CF(-9 + s * 2.8, 3.1, 0))
	local w = Instance.new("WeldConstraint", wall)
	w.Part0, w.Part1 = car, wall
end
local outward
PH.at(10, function() drive.TargetPosition = 15 end)
PH.at(110, function() outward = car.Position.X drive.TargetPosition = 0 end)
PH.trace(car, "shuttle")
PH.trace(parcel, "parcel")
PH.watch(car.Touched, "deck-contact")

PH.at(220, function()
	PH.note("outward-x", outward)
	PH.note("return-x", car.Position.X)
	PH.note("aboard", if (car.Position - parcel.Position).Magnitude < 4 then 1 else 0)
end)
PH.run(220)
