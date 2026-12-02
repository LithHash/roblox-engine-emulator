-- physics: frames=144 context=server tags=humanoid,death,joints,ragdoll studio-version=0.747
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
local function trial(label, effect, broken, requires)
	lane += 1
	local c = V(0, 32, lane * 18)
	floorAt("Floor", c - V(0, 0.5, 0), V(100, 1, 16))
	local h, r, m = makeRig(label, c + V(0, 3, 0))
	h.BreakJointsOnDeath = broken
	h.RequiresNeck = requires
	watch(h, r, label)
	PH.trace(m.Head, label .. "-head")
	PH.trace(m["Left Leg"], label .. "-leg")
	PH.watch(h.Died, label .. "-died")
	PH.at(30, function() h:Move(Vector3.xAxis) end)
	PH.at(49, function()
		if effect == "neck" then m.Torso.Neck:Destroy()
		elseif effect == "ragdoll" then h:ChangeState(Enum.HumanoidStateType.Ragdoll)
		else h.Health = 0 end
	end)
	for _, i in { 47, 50, 51, 52, 58, 91, 140 } do
		PH.at(i, function()
			local n = 0
			for _, child in m:GetDescendants() do
				if child:IsA("Motor6D") and child.Part0 and child.Part1 then n += 1 end
			end
			PH.note(label .. "-joints", n)
			PH.note(label .. "-health", h.Health)
			PH.note(label .. "-connected", #r:GetConnectedParts(true))
		end)
	end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, broken in { false, true } do
	for _, requires in { false, true } do
		trial("neck-" .. tostring(broken) .. "-" .. tostring(requires), "neck", broken, requires)
	end
	trial("health-" .. tostring(broken), "health", broken, true)
end
trial("ragdoll", "ragdoll", true, true)
PH.run(144)
