-- physics: frames=196 context=server tags=measurement,align-position,align-orientation studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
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
-- A freely translating cube measures elapsed physics time independently of the callback clock.
local clockBody = body("timebase", CFrame.new(0, 200, 0), 1, false)
clockBody.AssemblyLinearVelocity = Vector3.xAxis * 12
local function attachment(part, pose)
	local a = Instance.new("Attachment")
	a.CFrame = pose or CFrame.identity
	a.Parent = part
	return a
end
local function debugReads(c, label)
	for _, method in { "GetDebugAppliedForce", "GetDebugAppliedTorque" } do
		for id = 0, 1 do
			local ok, value = pcall(function() return c[method](c, id) end)
			PH.note(label .. "." .. method .. id, if ok then tostring(value) else "denied")
		end
	end
end
local function mover(label, class, options, props)
	local pose = CFrame.new(origin) * (options.pose or CFrame.identity)
	local moving = body(label, pose, options.density or 1, false)
	local first = attachment(moving, options.frame0)
	local second
	if options.target then
		local reference = body(label .. ".ref", CFrame.new(origin) * options.target, 1, not options.free)
		second = attachment(reference, options.frame1)
	end
	local c = Instance.new(class)
	c.Attachment0 = first
	if second then c.Attachment1 = second end
	for key, value in props do c[key] = value end
	c.Parent = moving
	moving.AssemblyLinearVelocity = options.velocity or Vector3.zero
	moving.AssemblyAngularVelocity = options.spin or Vector3.zero
	PH.at(33, function()
		PH.note(label .. ".active", c.Active)
		debugReads(c, label)
	end)
	PH.at(145, function()
		local a = second or first
		a.CFrame = a.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(30))
	end)
	PH.at(163, function()
		c.Enabled = false
		moving.AssemblyLinearVelocity += Vector3.new(0, 2, 0)
		moving.AssemblyAngularVelocity += Vector3.new(0, 1, 0)
	end)
	PH.at(170, function() PH.note(label .. ".disabledActive", c.Active) end)
	PH.at(179, function() c.Enabled = true end)
	return c
end

local target = Vector3.new(3, 0, 0)
local tilted = CFrame.Angles(0, 0, math.pi / 2)
for _, t in {
	{ "gain5", 5, 100000, 100, 1 }, { "gain10", 10, 100000, 100, 1 },
	{ "gain20", 20, 100000, 100, 1 }, { "gain40", 40, 100000, 100, 1 },
	{ "weak", 10, 16, 100, 1 }, { "heavy", 10, 16, 100, 2 }, { "slow", 10, 100000, 0.5, 1 },
	{ "rigid", 10, 0, 0, 1 }, { "offset", 10, 16, 100, 1 }, { "center", 10, 16, 100, 1 },
} do
	local offset = t[1] == "offset" or t[1] == "center"
	mover("pos." .. t[1], "AlignPosition", { density = t[5], frame0 = if offset then CFrame.new(0, 1, 0) else nil }, {
		Mode = Enum.PositionAlignmentMode.OneAttachment, Position = origin + target + (if offset then Vector3.yAxis else Vector3.zero),
		Responsiveness = t[2], MaxForce = t[3], MaxVelocity = t[4], RigidityEnabled = t[1] == "rigid", ApplyAtCenterOfMass = t[1] == "center",
	})
end
for _, t in { { "two", false, false }, { "oneway", true, false }, { "react", true, true } } do
	mover("pos." .. t[1], "AlignPosition", { target = CFrame.new(target), free = t[2] }, {
		Mode = Enum.PositionAlignmentMode.TwoAttachment, MaxForce = 16, MaxVelocity = 100, Responsiveness = 10, ReactionForceEnabled = t[3],
	})
end
for _, basis in { "World", "Attachment0", "Attachment1" } do
	mover("pos.axes" .. basis, "AlignPosition", { target = CFrame.new(3, 3, 0), frame0 = tilted, frame1 = CFrame.Angles(0, 0, math.pi / 4) }, {
		Mode = Enum.PositionAlignmentMode.TwoAttachment, ForceLimitMode = Enum.ForceLimitMode.PerAxis,
		ForceRelativeTo = Enum.ActuatorRelativeTo[basis], MaxAxesForce = Vector3.new(16, 0, 0), MaxVelocity = 100, Responsiveness = 10,
	})
end

local rotation = CFrame.Angles(math.rad(30), 0, 0)
for _, t in {
	{ "gain5", 5, 100000, 100, 1 }, { "gain10", 10, 100000, 100, 1 },
	{ "gain20", 20, 100000, 100, 1 }, { "gain40", 40, 100000, 100, 1 },
	{ "weak", 10, 16, 100, 1 }, { "heavy", 10, 16, 100, 2 }, { "slow", 10, 100000, 0.5, 1 }, { "rigid", 10, 0, 0, 1 },
} do
	mover("ori." .. t[1], "AlignOrientation", { density = t[5] }, {
		Mode = Enum.OrientationAlignmentMode.OneAttachment, CFrame = rotation, MaxTorque = t[3],
		MaxAngularVelocity = t[4], Responsiveness = t[2], RigidityEnabled = t[1] == "rigid",
	})
end
for _, t in { { "two", false, false }, { "oneway", true, false }, { "react", true, true } } do
	mover("ori." .. t[1], "AlignOrientation", { target = rotation, free = t[2] }, {
		Mode = Enum.OrientationAlignmentMode.TwoAttachment, MaxTorque = 16, ReactionTorqueEnabled = t[3], Responsiveness = 10,
	})
end
for _, kind in { "AllAxes", "PrimaryAxisParallel", "PrimaryAxisPerpendicular", "PrimaryAxisLookAt", "legacyPrimary", "Parallel", "Perpendicular" } do
	local goal = CFrame.Angles(math.rad(30), 0, math.rad(20))
	local c = mover("ori." .. kind, "AlignOrientation", {}, {
		Mode = Enum.OrientationAlignmentMode.OneAttachment, CFrame = goal, LookAtPosition = origin + Vector3.new(3, 2, 1), Responsiveness = 10,
	})
	local ok = pcall(function()
		if kind == "legacyPrimary" then c.PrimaryAxisOnly = true else c.AlignType = Enum.AlignType[kind] end
	end)
	PH.note("ori." .. kind .. ".setting", string.format("%s %s %s", tostring(ok), c.AlignType.Name, tostring(c.PrimaryAxisOnly)))
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
