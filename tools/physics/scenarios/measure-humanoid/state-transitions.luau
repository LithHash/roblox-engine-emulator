-- physics: frames=296 context=server tags=humanoid,states,water studio-version=0.747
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

local S = Enum.HumanoidStateType
local lane = 0
local function trial(label, act)
	lane += 1
	local c = V(lane * 20, 32, 0)
	local ground = floorAt("Floor", c - V(0, 0.5, 0), V(18, 1, 18))
	floorAt("Catch", c - V(0, 12.5, 0), V(18, 1, 18), Enum.Material.Brick)
	local h, r = makeRig(label, c + V(0, 3, 0))
	watch(h, r, label)
	act(h, r, ground, c)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, s in S:GetEnumItems() do
	trial("ask-" .. s.Name, function(h)
		PH.at(39, function()
			h:ChangeState(s)
			PH.note("now-" .. s.Name, h:GetState())
		end)
	end)
end
for _, s in { S.Freefall, S.Landed, S.Running, S.Jumping, S.FallingDown, S.GettingUp, S.Dead } do
	trial("disable-" .. s.Name, function(h, r, ground)
		PH.watch(h.StateEnabledChanged, "enabled-" .. s.Name)
		PH.at(36, function() h:SetStateEnabled(s, false) end)
		PH.at(40, function()
			if s == S.Dead then h.Health = 0
			elseif s == S.Freefall or s == S.Landed or s == S.Running then ground:Destroy()
			elseif s == S.GettingUp then h:ChangeState(S.FallingDown)
			elseif s == S.FallingDown then r.CFrame *= CFrame.Angles(0, 0, math.rad(90))
			else h.Jump = true end
		end)
		PH.at(219, function() h:ChangeState(s) end)
		PH.at(240, function() h:SetStateEnabled(s, true) end)
	end)
end
trial("evaluate", function(h, r, ground)
	PH.at(36, function() h.EvaluateStateMachine = false end)
	PH.at(40, function() h:ChangeState(S.Physics) PH.note("off-now", h:GetState()) end)
	PH.at(48, function() h:Move(Vector3.xAxis) h.Jump = true end)
	PH.at(72, function() ground:Destroy() end)
	PH.at(113, function() h.EvaluateStateMachine = true end)
end)
trial("sit", function(h)
	PH.at(39, function() h.Sit = true end)
	PH.at(99, function() h.Sit = false end)
end)
trial("stand", function(h)
	PH.at(39, function() h.PlatformStand = true end)
	PH.at(99, function() h.PlatformStand = false end)
end)
trial("water", function(h, r, ground, c)
	local water = CFrame.new(c + V(0, 2, 0))
	local size = V(16, 16, 16)
	PH.at(39, function() workspace.Terrain:FillBlock(water, size, Enum.Material.Water) end)
	PH.at(64, function() h:Move(V(0, 1, 0)) end)
	PH.at(110, function() h:Move(V(0, 0, -1)) end)
	PH.at(150, function() workspace.Terrain:FillBlock(water, size, Enum.Material.Air) end)
end)
PH.run(296)
