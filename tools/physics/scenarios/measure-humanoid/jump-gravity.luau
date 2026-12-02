-- physics: frames=318 context=server tags=humanoid,jump,gravity studio-version=0.747
local V = Vector3.new

local function makeRig(name, position)
	local m = Instance.new("Model")
	m.Name = name
	local function limb(label, size, offset, parent, joint)
		local part = PH.part({ Name = label, Size = size, Position = position + offset,
			CanCollide = label == "Torso" or label == "Head",
			TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, m)
		if parent then
			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1 = joint, parent, part
			motor.C0 = parent.CFrame:ToObjectSpace(part.CFrame)
			motor.Parent = parent
		end
		return part
	end
	local root = limb("HumanoidRootPart", V(2, 2, 1), Vector3.zero)
	root.RootPriority = 127
	local torso = limb("Torso", V(2, 2, 1), Vector3.zero, root, "RootJoint")
	limb("Head", V(2, 1, 1), V(0, 1.5, 0), torso, "Neck")
	for _, sign in { -1, 1 } do
		local side = if sign < 0 then "Left" else "Right"
		limb(side .. " Arm", V(1, 2, 1), V(sign * 1.5, 0, 0), torso, side .. " Shoulder")
		limb(side .. " Leg", V(1, 2, 1), V(sign * 0.5, -2, 0), torso, side .. " Hip")
	end
	m.PrimaryPart = root
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R6
	h.Parent = m
	m.Parent = workspace
	if game:GetService("RunService"):IsServer() then root:SetNetworkOwner(nil) end
	return h, root, m
end

local function floorAt(name, center, size, material)
	return PH.part({ Name = name, Anchored = true, Size = size, Position = center,
		Material = material or Enum.Material.Concrete, TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth })
end

local function watch(h, r, name)
	PH.trace(r, name)
	PH.traceHumanoid(h, name .. "-h")
	PH.watch(h.StateChanged, name .. "-state")
end

local original = workspace.Gravity
local gravities = { 98.1, 196.2, 392.4 }
for k, g in gravities do
	local begin = 2 + (k - 1) * 105
	local rigs = {}
	PH.at(begin, function()
		workspace.Gravity = g
		PH.note("gravity-" .. k, workspace.Gravity)
		for j, mode in { "power", "height" } do
			local c = V(k * 22, 32, j * 20)
			floorAt("Floor", c - V(0, 0.5, 0), V(20, 1, 18))
			local h, r = makeRig(mode, c + V(0, 3, 0))
			h.UseJumpPower = mode == "power"
			h.JumpPower = 50
			h.JumpHeight = 7.2
			watch(h, r, mode .. "-" .. k)
			rigs[j] = h
		end
	end)
	PH.at(begin + 23, function()
		for _, h in rigs do h.Jump = true end
	end)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(318)
workspace.Gravity = original
