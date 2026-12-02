-- physics: frames=906 context=server tags=humanoid,walking,cost perf studio-version=0.747
-- The harness records per-frame physics times. Score first + 30 through first + 99 in each cohort.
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

floorAt("Floor", V(130, 31.5, 76), V(430, 1, 175))
local crowds = { 0, 1, 10, 50, 200, 50, 10, 1, 0 }
local models = {}
for k, n in crowds do
	local first = 2 + (k - 1) * 100
	PH.at(first + 30, function() PH.note("walkers", n) end)
	PH.at(first, function()
		for _, model in models do model:Destroy() end
		table.clear(models)
		for j = 1, n do
			local x = math.floor((j - 1) / 20) * 30
			local z = ((j - 1) % 20) * 8
			local h, _, model = makeRig("Walker", V(x, 35, z))
			h:Move(Vector3.xAxis)
			models[j] = model
		end
	end)
	PH.at(first + 98, function()
		local m = models[n]
		if m then
			PH.note("witness-" .. k, m.PrimaryPart.AssemblyLinearVelocity.X)
			PH.note("x-" .. k, m.PrimaryPart.Position.X)
		end
	end)
end
PH.run(906)
