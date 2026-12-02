-- physics: frames=180 context=server tags=humanoid,death,joints,stairs chaotic studio-version=0.747
-- Killing a rig with BreakJointsOnDeath frees its limbs to tumble down steps.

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

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

for i = 1, 7 do
	local height = 8 - i
	block("Step" .. i, V(2, height, 8), CF(i * 2 - 8, height / 2, 0), true)
end
local model, h, root = rig("Figure", V(-6, 11, 0))
h.BreakJointsOnDeath = true
local torso, head = model.Torso, model.Head
PH.trace(torso, "torso")
PH.trace(head, "head")
PH.watch(h.Died, "death")
PH.watch(h.StateChanged, "state")
PH.at(22, function()
	h.Health = 0
end)
PH.at(25, function()
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide = p ~= root
			p:ApplyImpulse(V(9, 0, 0) * p.AssemblyMass)
		end
	end
end)

PH.at(180, function()
	local joints = 0
	for _, p in model:GetDescendants() do if p:IsA("Motor6D") then joints += 1 end end
	PH.note("remaining-motors", joints)
	PH.note("head-drop", 12.5 - head.Position.Y)
	PH.note("head-separation", (head.Position - torso.Position).Magnitude)
end)
PH.run(180)
