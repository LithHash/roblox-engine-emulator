-- physics: frames=120 context=server tags=humanoid,standing studio-version=0.747
-- Each floor has its upper face at 32. Change the measured dimension only after the rig settles.
local V = Vector3.new

-- Coordinates are relative to the root. All limbs are plain Parts with fixed Motor6D offsets.
local function makeRig(name, position, fifteen, options)
	local m = Instance.new("Model")
	m.Name = name
	local h = Instance.new("Humanoid")
	h.RigType = if fifteen then Enum.HumanoidRigType.R15 else Enum.HumanoidRigType.R6
	for key, value in options or {} do
		h[key] = value
	end
	local function limb(label, size, offset, parent, joint, collides)
		local p = PH.part({ Name = label, Size = size, CFrame = CFrame.new(position + offset),
			CanCollide = collides == true, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth }, m)
		if parent then
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1 = joint, parent, p
			j.C0 = parent.CFrame:ToObjectSpace(p.CFrame)
			j.Parent = parent
		end
		return p
	end
	local r = limb("HumanoidRootPart", V(2, 2, 1), Vector3.zero)
	r.RootPriority = 127
	if fifteen then
		local lower = limb("LowerTorso", V(2, 0.6, 1), V(0, -0.7, 0), r, "Root", true)
		local upper = limb("UpperTorso", V(2, 1.4, 1), V(0, 0.3, 0), lower, "Waist", true)
		limb("Head", V(2, 1, 1), V(0, 1.5, 0), upper, "Neck", true)
		for side, sign in { Left = -1, Right = 1 } do
			local arm = limb(side .. "UpperArm", V(1, 0.9, 1), V(sign*1.5, 0.55, 0), upper, side .. "Shoulder")
			local fore = limb(side .. "LowerArm", V(1, 0.8, 1), V(sign*1.5, -0.3, 0), arm, side .. "Elbow")
			limb(side .. "Hand", V(1, 0.3, 1), V(sign*1.5, -0.85, 0), fore, side .. "Wrist")
			local thigh = limb(side .. "UpperLeg", V(1, 0.85, 1), V(sign*0.5, -1.425, 0), lower, side .. "Hip")
			local shin = limb(side .. "LowerLeg", V(1, 0.85, 1), V(sign*0.5, -2.275, 0), thigh, side .. "Knee")
			limb(side .. "Foot", V(1, 0.3, 1), V(sign*0.5, -2.85, 0), shin, side .. "Ankle")
		end
	else
		local torso = limb("Torso", V(2, 2, 1), Vector3.zero, r, "RootJoint", true)
		limb("Head", V(2, 1, 1), V(0, 1.5, 0), torso, "Neck", true)
		for side, sign in { Left = -1, Right = 1 } do
			limb(side .. " Arm", V(1, 2, 1), V(sign * 1.5, 0, 0), torso, side .. " Shoulder")
			limb(side .. " Leg", V(1, 2, 1), V(sign * 0.5, -2, 0), torso, side .. " Hip")
		end
	end
	m.PrimaryPart = r
	h.Parent = m
	m.Parent = workspace
	if game:GetService("RunService"):IsServer() then
		r:SetNetworkOwner(nil)
	end
	return h, r, m
end

local function floorAt(name, center, size, material)
	return PH.part({ Name = name, Anchored = true, Size = size, Position = center,
		Material = material or Enum.Material.Concrete, TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth })
end

local lane = 0
local function trial(label, fifteen, scaled, hip, alter)
	lane += 1
	local x = (lane % 5) * 16
	local z = math.floor(lane / 5) * 16
	floorAt("Floor", V(x, 31.5, z), V(14, 1, 14))
	local h, r, m = makeRig(label, V(x, 37, z), fifteen, { AutomaticScalingEnabled = scaled })
	PH.trace(r, label)
	PH.traceHumanoid(h, label .. "-h")
	PH.watch(h.StateChanged, label .. "-state")
	PH.at(44, function()
		PH.note(label .. "-initialHip", h.HipHeight)
		if hip then h.HipHeight = hip end
		if alter then alter(m) end
	end)
	PH.at(115, function()
		PH.note(label .. "-hip", h.HipHeight)
		PH.note(label .. "-rootHeight", r.Size.Y)
		PH.note(label .. "-mass", r.AssemblyMass)
		PH.note(label .. "-health", h.Health)
	end)
end
for _, fifteen in { false, true } do
	for _, scaled in { false, true } do
		local prefix = (if fifteen then "r15" else "r6") .. (if scaled then "-scaled" else "-fixed")
		for _, hip in { 0, 1, 2, 4 } do
			trial(prefix .. "-" .. hip, fifteen, scaled, hip)
		end
	end
end
trial("r6-leftlong", false, false, 1, function(m) m["Left Leg"].Size = V(1, 3, 1) end)
trial("r6-rightlong", false, false, 1, function(m) m["Right Leg"].Size = V(1, 3, 1) end)
trial("r6-tallroot", false, false, 1, function(m) m.PrimaryPart.Size = V(2, 4, 1) end)
trial("r15-tallroot", true, false, 2, function(m) m.PrimaryPart.Size = V(2, 4, 1) end)
PH.run(120)
