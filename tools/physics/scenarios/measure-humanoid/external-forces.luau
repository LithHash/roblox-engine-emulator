-- physics: frames=163 context=server tags=humanoid,impulse,knockback,explosion studio-version=0.747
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
local function trial(label, kind, mode, delta)
	lane += 1
	local c = V(0, 32, lane * 34)
	local ledge = mode == "ledge"
	local floor = floorAt("Floor", c - V(if ledge then 29.75 else 0, 0.5, 0), V(60, 1, 31))
	floorAt("Catch", c - V(0, 14.5, 0), V(150, 1, 32), Enum.Material.Brick)
	local h, root = makeRig(label, c + V(0, 3, 0))
	watch(h, root, label)
	if mode == "run" then PH.at(30, function() h:Move(Vector3.xAxis) end) end
	if mode == "platform" then PH.at(32, function() h.PlatformStand = true end) end
	PH.at(49, function()
		PH.note(label .. "-mass", root.AssemblyMass)
		if kind == "impulse" then root:ApplyImpulse(delta * root.AssemblyMass)
		elseif kind == "velocity" then root.AssemblyLinearVelocity = delta
		else
			local boom = Instance.new("Explosion")
			boom.Position = root.Position - V(4, 0, 0)
			boom.BlastRadius = 9
			boom.BlastPressure = delta
			boom.DestroyJointRadiusPercent = 0
			boom.ExplosionType = Enum.ExplosionType.NoCraters
			PH.watch(boom.Hit, label .. "-hit", function(p, distance) return p.Name .. " " .. tostring(distance) end)
			boom.Parent = workspace
		end
		PH.note(label .. "-after", root.AssemblyLinearVelocity)
	end)
	if mode == "platform" then PH.at(94, function() h.PlatformStand = false end) end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
for _, kind in { "impulse", "velocity" } do
	for _, mode in { "idle", "run", "platform", "ledge" } do
		trial(kind .. "-" .. mode, kind, mode, V(46, 15, 0))
	end
	trial(kind .. "-side", kind, "run", V(0, 0, 32))
	trial(kind .. "-up", kind, "idle", V(0, 60, 0))
end
for _, pressure in { 0, 100000, 500000 } do trial("blast-" .. pressure, "blast", "idle", pressure) end
PH.run(163)
