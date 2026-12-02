-- physics: frames=300 context=server tags=humanoid,obby,servo,rotor chaotic studio-version=0.747
-- A walker crosses a translating deck and a rotating platform to reach the finish pad.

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

local alongY = CFrame.Angles(0, 0, math.pi / 2)

block("Start", V(12, 0.8, 9), CF(-12, 4.6, 0), true)
local finish = block("Finish", V(12, 0.8, 9), CF(17, 4.6, 0), true)
local guide = block("Guide", V(0.2, 0.2, 0.2), CF(-2.2, 4.6, 0), true)
guide.CanCollide = false
local ferry = block("Deck", V(8.5, 0.8, 8), guide.CFrame)
local slide = joint("PrismaticConstraint", guide, ferry, guide.CFrame * CFrame.Angles(0, -math.pi / 2, 0))
slide.ActuatorType, slide.Speed, slide.ServoMaxForce = Enum.ActuatorType.Servo, 4, 1000000
local axle = block("Axle", V(0.2, 0.2, 0.2), CF(6.6, 4.6, 0), true)
axle.CanCollide = false
local disk = PH.part({ Name = "Disk", Shape = Enum.PartType.Cylinder, Size = V(0.8, 10.1, 10.1), CFrame = axle.CFrame * alongY })
local turn = joint("HingeConstraint", axle, disk, axle.CFrame * alongY)
turn.ActuatorType, turn.AngularVelocity, turn.MotorMaxTorque = Enum.ActuatorType.Motor, 0.9, 1000000
local model, h, root = rig("Runner", V(-15, 8.15, 0))
watchRig(model, h)
PH.trace(ferry, "moving-deck")
PH.trace(disk, "rotating-deck")
local goals = { V(-2.2, 5, 0), V(6.6, 5, 0), finish.Position + V(0, 0.4, 0) }
local stage = 0
PH.watch(h.MoveToFinished, "checkpoint", function(ok)
	if ok then stage += 1 if goals[stage + 1] then h:MoveTo(goals[stage + 1]) end end
	return tostring(ok)
end)
PH.at(15, function() slide.TargetPosition = 2 h:MoveTo(goals[1]) end)
PH.at(75, function() slide.TargetPosition = -2 end)

PH.at(300, function()
	PH.note("checkpoints", stage)
	PH.note("finish-height", root.Position.Y)
end)
PH.run(300)
