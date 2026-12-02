-- physics: frames=200 context=server tags=humanoid,slope,r6 studio-version=0.747
-- An R6 walker moves up a continuous incline and stands on the summit.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local ramp = block("Slope", V(20, 0.6, 8), CF(0, 3.15, 0) * CFrame.Angles(0, 0, math.rad(20)), true)
local summit = block("Summit", V(10, 1, 8), CF(14.25, 6.35, 0), true)
local model, h, root = rig("Walker", V(-14, 3.15, 0))
watchRig(model, h)
PH.watch(ramp.Touched, "slope-touch")
PH.at(15, function() h:MoveTo(summit.Position + V(0, 0.5, 0)) end)

PH.at(200, function()
	PH.note("root-x", root.Position.X)
	PH.note("rise", root.Position.Y - 3)
end)
PH.run(200)
