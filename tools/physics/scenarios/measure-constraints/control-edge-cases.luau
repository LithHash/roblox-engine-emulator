-- physics: frames=156 context=server tags=measurement,winch,twist,legacy,step studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
workspace.Gravity = 0
local origin = Vector3.new(0, 128, 0)
local function body(label, pose, density, anchored)
	local part = PH.part({
		Name = label,
		Size = Vector3.new(2, 2, 2),
		CFrame = pose,
		Anchored = anchored,
		CanCollide = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(density, 0, 0),
	}, group)
	if not anchored then
		part:SetNetworkOwner(nil)
		assert(part:GetNetworkOwner() == nil)
		PH.trace(part, label)
		PH.note(label .. ".mass", part.AssemblyMass)
	end
	return part
end
local function attachment(part, pose)
	local a = Instance.new("Attachment")
	a.CFrame = pose or CFrame.identity
	a.Parent = part
	return a
end

local clockBody = body("timebase", CFrame.new(0, 200, 0), 1, false)
clockBody.AssemblyLinearVelocity = Vector3.xAxis * 12
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)

for _, t in {
	{ "twistOnly", false, 1, 0 }, { "bothPositive", true, 1, 0 }, { "bothNegative", true, -1, 0 },
	{ "bothBounce", true, 1, 0.75 },
} do
	local p = body("ball." .. t[1], CFrame.new(origin), 1, false)
	local base = body("base", CFrame.new(origin), 1, true)
	local c = Instance.new("BallSocketConstraint")
	c.Attachment0, c.Attachment1 = attachment(base), attachment(p)
	c.LimitsEnabled, c.TwistLimitsEnabled = t[2], true
	c.UpperAngle, c.TwistLowerAngle, c.TwistUpperAngle = 80, -15, 25
	c.Restitution = t[4]
	c.Parent = p
	PH.at(5, function() p.AssemblyAngularVelocity = Vector3.xAxis * (4 * t[3]) end)
end

for _, t in {
	{ "anchor0", false, false, 1, 2, 45, 10000 }, { "anchor1", true, false, 1, 2, 45, 10000 },
	{ "bothFree", false, true, 1, 2, 45, 10000 }, { "quiet", false, false, 1, 2, 45, 10000 },
	{ "weak", false, false, 1, 2, 45, 16 }, { "heavy", false, false, 2, 2, 45, 16 },
	{ "slow", false, false, 1, 0.5, 45, 10000 }, { "soft", false, false, 1, 2, 5, 10000 },
	{ "payout", false, false, 1, 2, 45, 10000 },
} do
	local label = "winch." .. t[1]
	local near = body(label .. ".base", CFrame.new(origin), 1, not t[3])
	local far = body(label, CFrame.new(origin + 5 * Vector3.xAxis), t[4], false)
	local a, b = attachment(near), attachment(far)
	local c = Instance.new("RopeConstraint")
	c.Attachment0, c.Attachment1 = if t[2] then b else a, if t[2] then a else b
	c.Length = 5
	c.WinchTarget, c.WinchSpeed, c.WinchResponsiveness, c.WinchForce = 5, t[5], t[6], t[7]
	c.Parent = far
	PH.at(9, function()
		c.WinchEnabled = true
		c.WinchTarget = if t[1] == "payout" then 7 else 3
		if t[1] ~= "quiet" then far.AssemblyLinearVelocity = Vector3.xAxis * 0.25 end
	end)
	PH.at(101, function()
		c.WinchTarget = 6
		far:ApplyImpulse(Vector3.xAxis * (far.AssemblyMass * 2))
	end)
	PH.at(12, function()
		PH.note(label .. ".command", string.format("%s %.9g %.9g %.9g %.9g %.9g", tostring(c.WinchEnabled), c.Length, c.WinchTarget, c.WinchSpeed, c.WinchForce, c.WinchResponsiveness))
	end)
	local function read() PH.note(label .. ".read", c.CurrentDistance) end
	read()
	for f = 2, 156 do PH.at(f, read) end
end

for _, class in { "BodyVelocity", "BodyAngularVelocity" } do
	for _, gain in { 0, 0.01, 0.25, 1, 16 } do
		local label = class .. ".P" .. tostring(gain)
		local part = body(label, CFrame.new(origin), 1, false)
		local c = Instance.new(class)
		c.P = gain
		local velocityKey = if class == "BodyVelocity" then "Velocity" else "AngularVelocity"
		local capKey = if class == "BodyVelocity" then "MaxForce" else "MaxTorque"
		c[velocityKey], c[capKey] = Vector3.zero, 100000 * Vector3.one
		c.Parent = part
		PH.at(5, function() c[velocityKey] = Vector3.xAxis * 4 end)
		PH.at(55, function() c[velocityKey] = -Vector3.xAxis * 4 end)
		PH.at(105, function() c[capKey] = Vector3.one * 16; c[velocityKey] = Vector3.xAxis * 4 end)
	end
end
for _, late in { false, true } do
	local label = if late then "look.goalLast" else "look.typeLast"
	local part = body(label, CFrame.new(origin), 1, false)
	local c = Instance.new("AlignOrientation")
	c.Mode = Enum.OrientationAlignmentMode.OneAttachment
	c.Attachment0 = attachment(part)
	local goal = origin + Vector3.new(3, 2, 1)
	if late then c.AlignType = Enum.AlignType.PrimaryAxisLookAt end
	c.LookAtPosition = goal
	if not late then c.AlignType = Enum.AlignType.PrimaryAxisLookAt end
	c.Parent = part
	for _, f in { 2, 80, 140 } do
		PH.at(f, function()
			local direction = (goal - c.Attachment0.WorldPosition).Unit
			PH.note(label .. ".dot", c.Attachment0.WorldAxis:Dot(direction))
			PH.note(label .. ".goal", c.LookAtPosition)
		end)
	end
end
PH.run(156)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
