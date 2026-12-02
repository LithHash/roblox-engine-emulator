-- physics: frames=179 context=server tags=humanoid,standing,scaling studio-version=0.747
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
for _, fifteen in { false, true } do
	for _, on in { false, true } do
		for _, scale in { 0.75, 1.5 } do
			lane += 1
			local c = V(lane * 34, 32, 0)
			floorAt("Floor", c - V(0, 1, 0), V(32, 2, 45))
			local name = (if fifteen then "r15" else "r6") .. "-" .. tostring(on) .. "-" .. scale
			local h, r, m = makeRig(name, c + V(0, 4, 0), fifteen, {
				HipHeight = if fifteen then 2 else 0, AutomaticScalingEnabled = on })
			PH.trace(r, name)
			PH.traceHumanoid(h, name .. "-h")
			-- Supply facing joint attachments on both ends, as an authored R15 Motor6D rig can.
			for _, j in m:GetDescendants() do
				if j:IsA("Motor6D") then
					for i, part in { j.Part0, j.Part1 } do
						local a = Instance.new("Attachment")
						a.Name = j.Name .. "RigAttachment"
						a.CFrame = if i == 1 then j.C0 else j.C1
						a.Parent = part
					end
				end
			end
			local values = {}
			for _, key in { "BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale" } do
				local n = h:FindFirstChild(key) or Instance.new("NumberValue")
				n.Name, n.Value, n.Parent = key, 1, h
				values[key] = n
			end
			PH.at(52, function() values.BodyHeightScale.Value = scale end)
			for _, f in { 48, 57, 91, 169 } do
				PH.at(f, function()
					local leg = if fifteen then m.LeftUpperLeg else m["Left Leg"]
					PH.note(name .. "-sizes", string.format("%.9g %.9g %.9g", r.Size.Y, leg.Size.Y, h.HipHeight))
				end)
			end
		end
	end
end
PH.watch(game:GetService("RunService").PostSimulation, "dt")
PH.run(179)
