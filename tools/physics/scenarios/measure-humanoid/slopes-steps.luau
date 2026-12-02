-- physics: frames=181 context=server tags=humanoid,slope,stairs,ledge studio-version=0.747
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

local lane = 0
local function trial(label, setup)
	lane += 1
	local c = V(0, 32, lane * 12)
	local h, r = makeRig(label, c + V(-6, 3, 0))
	floorAt("Start", c - V(15, 0.5, 0), V(30, 1, 10))
	-- Catch the entire rig below the ledge, including at the end of the run.
	floorAt("Catch", c + V(12, -14.5, 0), V(90, 1, 11), Enum.Material.Brick)
	watch(h, r, label)
	setup(c, h)
	PH.at(35, function() h:Move(Vector3.xAxis) end)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, angle in { 15, 29, 30, 31, 40, 44, 45, 46, 55, 60, 75 } do
	for _, limit in { 30, 45 } do
		trial("slope-" .. angle .. "-" .. limit, function(c, h)
			h.MaxSlopeAngle = limit
			local ramp = floorAt("Ramp", c, V(54, 1, 10), Enum.Material.Metal)
			ramp.CFrame = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(27, -0.5, 0)
		end)
	end
end
for _, height in { 0.25, 0.5, 0.75, 1, 1.25, 1.4, 1.5, 1.6, 1.75, 2, 2.25, 2.5, 2.75, 3 } do
	trial("step-" .. height, function(c)
		floorAt("Step", c + V(21, height / 2, 0), V(42, height, 10), Enum.Material.Metal)
	end)
end
for _, rise in { 0.5, 1, 1.5, 2 } do
	trial("stairs-" .. rise, function(c)
		for stair = 1, 12 do
			local height = stair * rise
			floorAt("Tread", c + V((stair - 0.5) * 2.5, height / 2, 0), V(2.5, height, 10), Enum.Material.Wood)
		end
	end)
end
trial("ledge", function() end)
PH.run(181)
