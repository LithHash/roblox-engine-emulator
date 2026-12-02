-- physics: frames=185 context=server tags=humanoid,jump,land,air studio-version=0.747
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
local function trial(label, powerMode, amount, options)
	lane += 1
	options = options or {}
	local c = V(0, 32, lane * 16)
	local ground = floorAt("Floor", c - V(0, 0.5, 0), V(130, 1, 14))
	if options.slope then
		ground.CFrame = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(25)) * CFrame.new(0, -0.5, 0)
	end
	local h, root = makeRig(label, c + V(0, 3, 0))
	h.UseJumpPower = powerMode
	if powerMode then h.JumpPower = amount else h.JumpHeight = amount end
	watch(h, root, label)
	PH.watch(h.Jumping, label .. "-jump")
	PH.watch(h.FreeFalling, label .. "-fall")
	if options.moving then PH.at(28, function() h:Move(Vector3.xAxis) end) end
	PH.at(48, function() h.Jump = true end)
	if options.repeatInput then
		for i = 50, 167 do PH.at(i, function() h.Jump = true end) end
	end
	if options.airStop then PH.at(55, function() h:Move(Vector3.zero) end) end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, power in { 0, 15, 25, 35, 50, 70, 90 } do trial("power-" .. power, true, power) end
for _, height in { 0, 1, 3, 5, 7.2, 12, 20 } do trial("height-" .. height, false, height) end
trial("moving", true, 50, { moving = true })
trial("air-stop", true, 50, { moving = true, airStop = true })
trial("slope", true, 50, { slope = true })
trial("repeat", true, 50, { repeatInput = true })
PH.run(185)
