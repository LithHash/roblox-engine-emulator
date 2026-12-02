-- physics: frames=165 context=server tags=humanoid,standing,dimensions studio-version=0.747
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
local function trial(label, fifteen, hip, left, right, rootY, scaled)
	lane += 1
	local c = V((lane % 5) * 70, 32, math.floor(lane / 5) * 70)
	floorAt("Floor", c - V(0, 1, 0), V(67, 2, 67))
	local h, r, m = makeRig(label, c + V(0, 7, 0), fifteen, { HipHeight = hip, AutomaticScalingEnabled = scaled })
	r.Size = V(2, rootY, 1)
	if not fifteen then
		m["Left Leg"].Size = V(1, left, 1)
		m["Right Leg"].Size = V(1, right, 1)
	end
	PH.trace(r, label)
	PH.traceHumanoid(h, label .. "-h")
	PH.at(158, function()
		PH.note(label .. "-hip", h.HipHeight)
		PH.note(label .. "-drift", (r.Position - c) * V(1, 0, 1))
	end)
end
for _, pair in { {1,1}, {1,2}, {2,1}, {3,1}, {1,3}, {1.5,2.5}, {2.5,1.5}, {3,4}, {4,3} } do
	trial("legs-" .. pair[1] .. "-" .. pair[2], false, 1, pair[1], pair[2], 2, false)
end
for _, height in { 1, 2, 3, 4 } do
	for _, hip in { 0, 1, 2 } do
		trial("r15-" .. height .. "-" .. hip, true, hip, 2, 2, height, false)
	end
end
trial("zero-scaled", true, 0, 2, 2, 2, true)
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(165)
