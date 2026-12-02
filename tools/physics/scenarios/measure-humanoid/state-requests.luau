-- physics: frames=143 context=server tags=humanoid,states,requests studio-version=0.747
-- Give each ordered pair its own rig. Record both requested and realized source states.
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

local states = Enum.HumanoidStateType:GetEnumItems()
local active = {}
for i, from in states do
	local start = 2 + (i - 1) * 8
	PH.at(start, function()
		for j, to in states do
			local p = V(j * 12, 32, 0)
			local f = floorAt("Floor", p - V(0, 0.5, 0), V(10, 1, 10))
			local h, _, m = makeRig("Pair", p + V(0, 3, 0))
			h.BreakJointsOnDeath = false
			active[j] = { h = h, m = m, f = f, to = to, label = from.Name .. "-" .. to.Name }
		end
	end)
	PH.at(start + 3, function()
		for _, x in active do x.h:ChangeState(from) end
	end)
	PH.at(start + 4, function()
		for _, x in active do
			PH.note(x.label .. "-from", x.h:GetState())
			x.h:ChangeState(x.to)
			PH.note(x.label .. "-call", x.h:GetState())
		end
	end)
	PH.at(start + 5, function()
		for _, x in active do PH.note(x.label .. "-next", x.h:GetState()) end
	end)
	PH.at(start + 6, function()
		for _, x in active do PH.note(x.label .. "-then", x.h:GetState()) end
	end)
	PH.at(start + 7, function()
		for _, x in active do x.m:Destroy() x.f:Destroy() end
		table.clear(active)
	end)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(143)
