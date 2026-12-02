-- physics: frames=171 context=server tags=humanoid,platform,conveyor studio-version=0.747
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
local function trial(label, kind, speed, jump)
	lane += 1
	local c = V(0, 32, lane * 14)
	floorAt("Catch", c - V(0, 9.5, 0), V(180, 1, 13), Enum.Material.Brick)
	local platform = floorAt("Platform", c - V(0, 0.5, 0), V(45, 1, 10), Enum.Material.Metal)
	local h, r = makeRig(label, c + V(0, 3, 0))
	watch(h, r, label)
	PH.trace(platform, label .. "-base")
	if kind == "pose" then
		local original = platform.CFrame
		for i = 40, 125 do
			PH.at(i, function() platform.CFrame = original + V((i - 39) * speed / 60, 0, 0) end)
		end
	elseif kind == "belt" then
		PH.at(40, function() platform.AssemblyLinearVelocity = V(speed, 0, 0) end)
		PH.at(126, function() platform.AssemblyLinearVelocity = Vector3.zero end)
	elseif kind == "constraint" then
		local a = Instance.new("Attachment")
		a.Parent = platform
		local motor = Instance.new("LinearVelocity")
		motor.Attachment0 = a
		motor.RelativeTo = Enum.ActuatorRelativeTo.World
		motor.VectorVelocity = Vector3.zero
		motor.ForceLimitsEnabled = false
		motor.Parent = platform
		-- An off-centre rider must not roll the carrier. Keep its orientation fixed in world space.
		local orient = Instance.new("AlignOrientation")
		orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
		orient.Attachment0 = a
		orient.RigidityEnabled = true
		orient.CFrame = CFrame.identity
		orient.Parent = platform
		PH.at(36, function()
			platform.Anchored = false
			if game:GetService("RunService"):IsServer() then platform:SetNetworkOwner(nil) end
		end)
		PH.at(40, function() motor.VectorVelocity = V(speed, 0, 0) end)
		PH.at(126, function() motor.VectorVelocity = Vector3.zero end)
	end
	if jump then PH.at(85, function() h.Jump = true end) end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, kind in { "pose", "belt", "constraint" } do
	for _, speed in { 4, 12, 24 } do trial(kind .. "-" .. speed, kind, speed, false) end
	trial(kind .. "-jump", kind, 12, true)
end
PH.run(171)
