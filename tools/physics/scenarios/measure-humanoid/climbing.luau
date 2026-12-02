-- physics: frames=232 context=server tags=humanoid,climbing,ladder studio-version=0.747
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
local function trial(label, style, speed, leave)
	lane += 1
	local c = V(lane * 14, 32, 0)
	floorAt("Floor", c - V(0, 0.5, 0), V(12, 1, 45))
	if style == "truss" then
		PH.part({ ClassName = "TrussPart", Name = "Truss", Anchored = true, Size = V(2, 14, 2), Position = c + V(0, 7, -5) })
	elseif style == "wall" then
		floorAt("Wall", c + V(0, 7, -5), V(4, 14, 2))
	else
		for i = 0, math.floor(14 / style) do
			floorAt("Rung", c + V(0, 0.2 + i * style, -5), V(4, 0.35, 0.6))
		end
	end
	local h, root = makeRig(label, c + V(0, 3, 1))
	h.WalkSpeed = speed
	watch(h, root, label)
	PH.watch(h.Climbing, label .. "-speed")
	PH.at(31, function() h:Move(-Vector3.zAxis) end)
	if leave then
		PH.at(83, function()
			if leave == "away" then h:Move(Vector3.zAxis)
			elseif leave == "jump" then h.Jump = true
			else h:Move(Vector3.zero) end
		end)
	end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, speed in { 8, 16, 24 } do trial("truss-" .. speed, "truss", speed) end
for _, spacing in { 0.6, 1, 1.5, 2, 3 } do trial("ladder-" .. spacing, spacing, 16) end
trial("wall", "wall", 16)
for _, how in { "away", "jump", "stop" } do trial(how, "truss", 16, how) end
PH.run(232)
