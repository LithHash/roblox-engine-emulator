-- physics: frames=165 context=server tags=humanoid,jump,ledge,r6 studio-version=0.747
-- An R6 walker jumps onto a raised box and lands on its top.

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

local box = block("Box", V(12, 3, 10), CF(2, 1.5, 0), true)
local model, h, root = rig("Jumper", V(-10, 3.1, 0))
watchRig(model, h)
local jumped, onBox = false, false
for f = 13, 165 do PH.at(f, function()
	if not jumped and root.Position.X > -7 then h.Jump = true jumped = true end
	if root.Position.X > -3.2 and root.Position.X < 7 and root.Position.Y > 5.5 and h.FloorMaterial ~= Enum.Material.Air then onBox = true end
end) end
PH.at(10, function() h:MoveTo(V(3, 3, 0)) end)
PH.watch(box.Touched, "box-touch")

PH.at(165, function()
	PH.note("jumped", if jumped then 1 else 0)
	PH.note("landed-on-box", if onBox then 1 else 0)
end)
PH.run(165)
