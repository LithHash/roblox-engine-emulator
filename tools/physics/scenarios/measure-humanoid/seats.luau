-- physics: frames=145 context=server tags=humanoid,seated,weld studio-version=0.747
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
local function trial(class, mode)
	lane += 1
	local label = class .. "-" .. mode
	local c = V(lane * 16, 32, 0)
	floorAt("Floor", c - V(0, 0.5, 0), V(14, 1, 18))
	local seat = PH.part({ ClassName = class, Name = "Chair", Size = V(3, 1, 3), Anchored = true,
		Position = c + V(0, 2, 0), Disabled = mode == "disabled" or mode == "disabled-touch" })
	local touch = mode == "touch" or mode == "disabled-touch"
	local spawn = if touch then V(0, 8, 0) else V(0, 3, 6)
	local h, r = makeRig(label, c + spawn)
	watch(h, r, label)
	PH.trace(seat, label .. "-chair")
	PH.watch(h.Seated, label .. "-seated")
	PH.watch(h:GetPropertyChangedSignal("SeatPart"), label .. "-part", function()
		return if h.SeatPart then h.SeatPart.Name else "nil"
	end)
	PH.watch(seat:GetPropertyChangedSignal("Occupant"), label .. "-occupant", function()
		return tostring(seat.Occupant == h)
	end)
	for _, f in { 30, 44, 60, 85, 105, 138 } do
		PH.at(f, function()
			local w = seat:FindFirstChild("SeatWeld")
			PH.note(label .. "-weld", if w then string.format("%s %s %s %.5f %.5f %.5f %.5f %.5f %.5f",
				w.ClassName, w.Part0.Name, w.Part1.Name, w.C0.X, w.C0.Y, w.C0.Z, w.C1.X, w.C1.Y, w.C1.Z) else "nil")
		end)
	end
	if not touch then PH.at(38, function() seat:Sit(h) end) end
	if mode == "tip" then
		PH.at(67, function()
			seat.Anchored = false
			if game:GetService("RunService"):IsServer() then seat:SetNetworkOwner(nil) end
			seat.CFrame *= CFrame.Angles(0, 0, math.rad(72))
		end)
	elseif mode == "disable-after" then PH.at(67, function() seat.Disabled = true end)
	end
	PH.at(89, function() h.Jump = true end)
end
for _, class in { "Seat", "VehicleSeat" } do
	for _, mode in { "sit", "touch", "disabled", "disabled-touch", "disable-after", "tip" } do trial(class, mode) end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(145)
