-- physics: frames=205 context=server tags=humanoid,waypoints,r15 studio-version=0.747
-- A code-built R15 walker takes a right-angle route and stops at the second waypoint.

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
	local lower = limb("LowerTorso", V(2, 0.8, 1), V(0, -0.5, 0), true)
	local upper = limb("UpperTorso", V(2, 1.15, 1), V(0, 0.45, 0), true)
	motor("Root", root, lower)
	motor("Waist", lower, upper)
	motor("Neck", upper, limb("Head", V(1.6, 1, 1), V(0, 1.55, 0), true))
	for _, side in { -1, 1 } do
		local s = if side < 0 then "Left" else "Right"
		local arm = limb(s .. "UpperArm", V(0.8, 0.9, 0.8), V(side * 1.4, 0.5, 0), false)
		local fore = limb(s .. "LowerArm", V(0.7, 0.7, 0.7), V(side * 1.4, -0.3, 0), false)
		local hand = limb(s .. "Hand", V(0.7, 0.4, 0.7), V(side * 1.4, -0.85, 0), false)
		local thigh = limb(s .. "UpperLeg", V(0.9, 0.9, 0.9), V(side * 0.5, -1.35, 0), false)
		local shin = limb(s .. "LowerLeg", V(0.8, 0.8, 0.8), V(side * 0.5, -2.2, 0), false)
		local foot = limb(s .. "Foot", V(0.8, 0.4, 1), V(side * 0.5, -2.8, -0.1), false)
		motor(s .. "Shoulder", upper, arm)
		motor(s .. "Elbow", arm, fore)
		motor(s .. "Wrist", fore, hand)
		motor(s .. "Hip", lower, thigh)
		motor(s .. "Knee", thigh, shin)
		motor(s .. "Ankle", shin, foot)
	end
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R15
	h.AutomaticScalingEnabled, h.HipHeight = false, 2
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

local model, h, root = rig("Walker", V(-12, 3.2, -4))
watchRig(model, h)
local stage = 0
PH.watch(h.MoveToFinished, "waypoint", function(reached)
	if reached then
		stage += 1
		if stage == 1 then h:MoveTo(V(6, 0, 9)) end
	end
	return tostring(reached)
end)
PH.at(15, function() h:MoveTo(V(6, 0, -4)) end)

PH.at(205, function()
	PH.note("waypoints", stage)
	PH.note("goal-distance", (V(root.Position.X, 0, root.Position.Z) - V(6, 0, 9)).Magnitude)
end)
PH.run(205)
