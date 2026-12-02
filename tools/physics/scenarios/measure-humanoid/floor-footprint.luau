-- physics: frames=123 context=server tags=humanoid,floor,edge studio-version=0.747
-- Remove the broad support beneath a resting rig. A lower catch is a different material.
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

local lane = 0
local function trial(label, build, rotate)
	lane += 1
	local center = V((lane % 9) * 22, 32, math.floor(lane / 9) * 22)
	local initial = floorAt("Initial", center - V(0, 0.5, 0), V(18, 1, 18))
	floorAt("Catch", center - V(0, 12.5, 0), V(20, 1, 20), Enum.Material.Brick)
	local h, r, m = makeRig(label, center + V(0, 3, 0))
	if rotate then m:PivotTo(CFrame.new(r.Position) * CFrame.Angles(0, math.rad(rotate), 0)) end
	PH.trace(r, label)
	PH.traceHumanoid(h, label .. "-h")
	PH.at(42, function()
		initial:Destroy()
		build(center)
	end)
end
for _, d in { 0, 0.15, 0.3, 0.37, 0.39, 0.4, 0.41, 0.42, 0.45, 0.55, 0.7, 0.75, 0.78, 0.79, 0.8, 0.81, 0.82, 0.85, 1, 1.15, 1.3, 1.6 } do
	for _, axis in { "x", "z" } do
		trial(axis .. "-" .. d, function(c)
			local offset = if axis == "x" then V(-5 - d, -0.5, 0) else V(0, -0.5, -5 - d)
			floorAt("Lip", c + offset, V(10, 1, 10), Enum.Material.Metal)
		end)
	end
end
for _, d in { 0, 0.25, 0.5, 0.75, 1 } do
	trial("pin-" .. d, function(c)
		floorAt("Peg", c + V(d, -0.05, 0), V(0.1, 0.1, 0.1), Enum.Material.Metal)
	end)
	trial("corner-" .. d, function(c)
		floorAt("Corner", c - V(5 + d, 0.5, 5 + d), V(10, 1, 10), Enum.Material.Metal)
	end)
	trial("rails-" .. d, function(c)
		for _, sign in { -1, 1 } do
			floorAt("Rail", c + V(sign * (d + 0.05), -0.05, 0), V(0.1, 0.1, 7), Enum.Material.Metal)
		end
	end)
end
trial("turned", function(c) floorAt("Lip", c - V(5.55, 0.5, 0), V(10, 1, 10), Enum.Material.Metal) end, 90)
trial("sheet", function(c) floorAt("Sheet", c - V(0, 0.025, 0), V(12, 0.05, 12), Enum.Material.Metal) end)
trial("ball", function(c)
	local ball = floorAt("Ball", c - V(0, 3, 0), V(6, 6, 6), Enum.Material.Metal)
	ball.Shape = Enum.PartType.Ball
end)
for _, radius in { 1.5, 6 } do
	trial("ball-" .. radius, function(c)
		local ball = floorAt("Ball", c - V(0, radius, 0), Vector3.one * (2 * radius), Enum.Material.Metal)
		ball.Shape = Enum.PartType.Ball
	end)
end
trial("slope", function(c)
	local floor = floorAt("Slope", c, V(17, 1, 16), Enum.Material.Metal)
	floor.CFrame = CFrame.new(c) * CFrame.Angles(0, 0, math.rad(25)) * CFrame.new(0, -0.5, 0)
end)
trial("on-rig", function(c)
	floorAt("LowerFloor", c - V(0, 5.5, 0), V(16, 1, 16))
	local h, r = makeRig("Lower", c - V(0, 2, 0))
	PH.trace(r, "supporting-rig")
	PH.note("lower-health", h.Health)
	PH.note("lower-start", r.Position.Y)
end)
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(123)
