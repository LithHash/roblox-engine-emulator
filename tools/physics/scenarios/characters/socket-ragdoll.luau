-- physics: frames=210 context=server tags=humanoid,ball-socket,stairs chaotic studio-version=0.747
-- Replacing the limb motors with sockets keeps a tumbling ragdoll connected over the stairs.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

for i = 1, 8 do
	local height = 9 - i
	block("Step" .. i, V(1.8, height, 9), CF(i * 1.8 - 9, height / 2, 0), true)
end
local model, h, root = rig("Figure", V(-7, 11.2, 0))
h.RequiresNeck, h.BreakJointsOnDeath = false, false
local torso, head = model.Torso, model.Head
PH.trace(torso, "torso")
PH.trace(head, "head")
PH.watch(h.StateChanged, "state")
local sockets = {}
PH.at(22, function()
	h.PlatformStand = true
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Name ~= "RootJoint" then
			local first, second = m.Part0, m.Part1
			local at = CF((first.Position + second.Position) / 2)
			local socket = joint("BallSocketConstraint", first, second, at)
			socket.LimitsEnabled, socket.UpperAngle = true, 65
			table.insert(sockets, socket)
			m:Destroy()
			second.CanCollide = true
		end
	end
	torso:ApplyImpulse(V(21, 0, 0) * torso.AssemblyMass)
end)

PH.at(210, function()
	local gap = 0
	for _, s in sockets do gap = math.max(gap, (s.Attachment0.WorldPosition - s.Attachment1.WorldPosition).Magnitude) end
	PH.note("sockets", #sockets)
	PH.note("largest-joint-gap", gap)
	PH.note("torso-drop", 11.2 - torso.Position.Y)
end)
PH.run(210)
