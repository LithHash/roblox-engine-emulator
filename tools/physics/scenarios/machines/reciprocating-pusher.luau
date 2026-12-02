-- physics: frames=240 context=server tags=prismatic,pusher,contacts chaotic studio-version=0.747
-- A servo pusher transfers three parcels in successive strokes from a table to a lower tray.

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

block("Table", V(11, 1, 7), CF(-2.5, 3, 0), true)
local tray = block("Tray", V(20, 1, 10), CF(12, -0.5, 0), true)
local anchor = block("Rail", V(0.3, 0.3, 0.3), CF(-5, 4.5, 0), true)
anchor.CanCollide = false
local plate = block("Pusher", V(0.55, 1.7, 5), anchor.CFrame)
local servo = joint("PrismaticConstraint", anchor, plate, anchor.CFrame)
servo.ActuatorType, servo.Speed, servo.ServoMaxForce = Enum.ActuatorType.Servo, 28, 500000
local all = {}
for i = 1, 3 do
	local release = 10 + (i - 1) * 70
	local start = CF(-2, 4.35, (i - 2) * 1.5)
	local obj = block("Parcel" .. i, V(1.6, 1.6, 1.6), start + V(0, 12 + i * 2, 0), true)
	all[obj] = true
	if i == 1 then PH.trace(obj, "first-parcel") end
	PH.at(release, function()
		obj.CFrame = start
		obj.Anchored = false
	end)
	PH.at(release + 6, function() servo.TargetPosition = 9 end)
	PH.at(release + 38, function() servo.TargetPosition = 0 end)
end
local received = arrivals(tray, all)
PH.trace(plate, "pusher")

PH.at(240, function()
	PH.note("received", received())
end)
PH.run(240)
