-- physics: frames=160 context=server tags=humanoid,explosion,recovery,r15 chaotic studio-version=0.747
-- A game Explosion pushes a standing R15 rig sideways without breaking its joints.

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

local model, h, root = rig("Walker", V(0, 3.15, 0))
watchRig(model, h)
local hits, furthest = 0, 0
PH.at(40, function()
	local blast = Instance.new("Explosion")
	blast.BlastRadius, blast.BlastPressure, blast.DestroyJointRadiusPercent = 13, 120000, 0
	blast.ExplosionType = Enum.ExplosionType.NoCraters
	blast.Position = root.Position - V(5, 0.5, 0)
	PH.watch(blast.Hit, "blast-hit", function(p)
		if p:IsDescendantOf(model) then hits += 1 end
		return p.Name
	end)
	blast.Parent = workspace
end)
for f = 41, 160 do PH.at(f, function() furthest = math.max(furthest, root.Position.X) end) end

PH.at(160, function()
	PH.note("rig-hits", hits)
	PH.note("displacement", furthest)
	PH.note("health", h.Health)
end)
PH.run(160)
