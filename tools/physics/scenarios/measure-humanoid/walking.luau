-- physics: frames=165 context=server tags=humanoid,walk,turn,contact studio-version=0.747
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
local function trial(label, material, configure)
	lane += 1
	local c = V(0, 32, lane * 40)
	local ground = floorAt("Floor", c - V(0, 0.5, 0), V(110, 1, 38), material)
	local h, root = makeRig(label, c + V(0, 3, 0))
	watch(h, root, label)
	configure(h, root, ground, c)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
local function straight(h)
	PH.at(35, function() h:Move(Vector3.xAxis) end)
	PH.at(93, function() h:Move(Vector3.zero) end)
end
for _, speed in { 4, 8, 16, 32, 64 } do
	trial("speed-" .. speed, Enum.Material.Concrete, function(h) h.WalkSpeed = speed straight(h) end)
end
for _, material in { Enum.Material.Ice, Enum.Material.Grass, Enum.Material.Plastic } do
	trial(material.Name, material, straight)
end
for _, friction in { 0, 0.05, 0.4, 1, 2 } do
	trial("friction-" .. friction, Enum.Material.Concrete, function(h, _, ground)
		ground.CustomPhysicalProperties = PhysicalProperties.new(1, friction, 0, 100, 1)
		straight(h)
	end)
end
for _, on in { true, false } do
	trial("turn-" .. tostring(on), Enum.Material.Concrete, function(h)
		h.AutoRotate = on
		PH.at(35, function() h:Move(-Vector3.zAxis) end)
		PH.at(55, function() h:Move(Vector3.xAxis) end)
		PH.at(100, function() h:Move(-Vector3.xAxis) end)
	end)
end
trial("move-to", Enum.Material.Concrete, function(h, r, _, c)
	PH.watch(h.MoveToFinished, "arrival")
	PH.at(35, function() h:MoveTo(c + V(12, 3, 0)) end)
end)
trial("wall", Enum.Material.Concrete, function(h, r, _, c)
	floorAt("Wall", c + V(5, 4, 0), V(1, 8, 36))
	PH.at(35, function() h:Move(V(1, 0, -0.5)) end)
end)
for _, density in { 0.2, 1, 8 } do
	trial("push-" .. density, Enum.Material.Concrete, function(h, _, ground, c)
		local box = PH.part({ Name = "Box", Size = V(3, 4, 3), Position = c + V(6, 2, 0),
			CustomPhysicalProperties = PhysicalProperties.new(density, 0.3, 0, 1, 1) })
		if game:GetService("RunService"):IsServer() then box:SetNetworkOwner(nil) end
		PH.trace(box, "box-" .. density)
		PH.at(35, function() h:Move(Vector3.xAxis) end)
	end)
end
trial("other", Enum.Material.Concrete, function(h, r, _, c)
	local still, target = makeRig("Target", c + V(7, 3, 0))
	watch(still, target, "target")
	PH.at(35, function() h:Move(Vector3.xAxis) end)
end)
PH.run(165)
