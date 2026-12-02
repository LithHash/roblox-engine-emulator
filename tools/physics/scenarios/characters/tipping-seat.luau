-- physics: frames=155 context=server tags=humanoid,seat,hinge,r6 chaotic studio-version=0.747
-- A seated rider stays with the seat as a hinge tips it forward.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function rig(name, position)
	local model = Instance.new("Model")
	model.Name = name
	local function limb(label, size, offset, solid)
		return PH.part({ Name = label, Size = size, Position = position + offset, CanCollide = solid }, model)
	end
	local function motor(label, first, second)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1 = label, first, second
		m.C0 = first.CFrame:ToObjectSpace(second.CFrame)
		m.Parent = first
	end
	local root = limb("HumanoidRootPart", V(2, 2, 1), V(0, 0, 0), false)
	root.RootPriority = 127
	local torso = limb("Torso", V(2, 2, 1), V(0, 0, 0), true)
	motor("RootJoint", root, torso)
	motor("Neck", torso, limb("Head", V(2, 1, 1), V(0, 1.5, 0), true))
	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"
		motor(prefix .. " Shoulder", torso, limb(prefix .. " Arm", V(1, 2, 1), V(side * 1.5, 0, 0), false))
		motor(prefix .. " Hip", torso, limb(prefix .. " Leg", V(1, 2, 1), V(side * 0.5, -2, 0), false))
	end
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R6
	h.UseJumpPower, h.JumpPower = true, 50
	h.Parent = model
	model.PrimaryPart = root
	model.Parent = workspace
	return model, h, root
end

local function watchRig(model, h)
	PH.traceModel(model, "root")
	PH.traceHumanoid(h, "humanoid")
	PH.watch(h.StateChanged, "state")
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

local pin = block("Bearing", V(0.3, 0.3, 0.3), CF(0, 8, 0), true)
pin.CanCollide = false
local seat = PH.part({ ClassName = "Seat", Name = "Chair", Size = V(3, 1, 3), CFrame = pin.CFrame })
local hinge = joint("HingeConstraint", pin, seat, pin.CFrame)
hinge.ActuatorType, hinge.AngularSpeed, hinge.ServoMaxTorque = Enum.ActuatorType.Servo, 3, 2000000
local model, h, root = rig("Rider", V(0, 11.6, 0))
watchRig(model, h)
PH.watch(h.Seated, "seat-state")
PH.trace(seat, "seat")
PH.at(15, function() seat:Sit(h) end)
PH.at(50, function() hinge.TargetAngle = 65 end)

PH.at(155, function()
	PH.note("occupant", if seat.Occupant == h then 1 else 0)
	PH.note("tilt", 1 - math.abs(seat.CFrame.UpVector.Y))
	PH.note("root-distance", (root.Position - seat.Position).Magnitude)
end)
PH.run(155)
