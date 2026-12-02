-- physics: frames=143 context=server tags=humanoid,floor,sensor studio-version=0.747
-- Test a narrow square pad at each horizontal offset. Sample before motion can hide a sensor miss.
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

local pads = {}
for k, fifteen in { false, true } do
	local first = (k - 1) * 70 + 1
	PH.at(first, function()
		for xi = 0, 10 do
			for zi = 0, 6 do
				local c = V(xi * 13, 32, zi * 13)
				local f = floorAt("Floor", c - V(0, 0.5, 0), V(10, 1, 10))
				local catch = floorAt("Catch", c - V(0, 8.5, 0), V(10, 1, 10), Enum.Material.Brick)
				local name = (if fifteen then "r15" else "r6") .. "-" .. xi .. "-" .. zi
				local h, r, m = makeRig(name, c + V(0, 3, 0), fifteen, {
					HipHeight = if fifteen then 2 else 0, AutomaticScalingEnabled = false })
				table.insert(pads, { name = name, c = c, f = f, catch = catch, h = h, r = r, m = m,
					offset = V(xi * 0.1, 0, zi * 0.1) })
			end
		end
	end)
	PH.at(first + 28, function()
		for _, t in pads do
			t.f:Destroy()
			t.peg = floorAt("Pad", t.c + t.offset - V(0, 0.1, 0), V(0.08, 0.2, 0.08), Enum.Material.Metal)
		end
	end)
	for _, delay in { 27, 29, 30, 32, 36, 44, 60 } do
		PH.at(first + delay, function()
			for _, t in pads do
				local p = t.r.Position - t.c
				PH.note(t.name, string.format("%d %s %s %.6g %.6g %.6g", delay, t.h.FloorMaterial.Name,
					t.h:GetState().Name, p.X, p.Y, p.Z))
			end
		end)
	end
	PH.at(first + 68, function()
		for _, t in pads do t.m:Destroy() t.peg:Destroy() t.catch:Destroy() end
		table.clear(pads)
	end)
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(143)
