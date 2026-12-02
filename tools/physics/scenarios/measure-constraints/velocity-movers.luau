-- physics: frames=196 context=server tags=measurement,linear-velocity,angular-velocity studio-version=0.747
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

local world = Enum.ActuatorRelativeTo.World
local quarter = CFrame.Angles(0, 0, math.pi / 2)
local function linear(label, mode, options, props)
	props.VelocityConstraintMode = Enum.VelocityConstraintMode[mode]
	return mover("linear." .. label, "LinearVelocity", options, props)
end
for _, t in {
	{ "vector", 1, 16, true }, { "heavy", 2, 16, true }, { "nolimit", 1, 0, false }, { "zero", 1, 0, true },
} do
	linear(t[1], "Vector", { density = t[2] }, { RelativeTo = world, VectorVelocity = Vector3.new(3, 4, 0), MaxForce = t[3], ForceLimitsEnabled = t[4] })
end
for _, basis in { "World", "Attachment0", "Attachment1" } do
	local opt = { frame0 = quarter, target = CFrame.Angles(0, 0, -math.pi / 4) }
	linear("line" .. basis, "Line", opt, { RelativeTo = Enum.ActuatorRelativeTo[basis], LineVelocity = 4, LineDirection = Vector3.xAxis, MaxForce = 16 })
	linear("plane" .. basis, "Plane", opt, {
		RelativeTo = Enum.ActuatorRelativeTo[basis], PrimaryTangentAxis = Vector3.xAxis, SecondaryTangentAxis = Vector3.yAxis,
		PlaneVelocity = Vector2.new(3, 4), ForceLimitMode = Enum.ForceLimitMode.PerAxis, MaxPlanarAxesForce = Vector2.new(16, 8),
	})
	linear("axes" .. basis, "Vector", opt, {
		RelativeTo = Enum.ActuatorRelativeTo[basis], VectorVelocity = Vector3.new(3, 4, 0),
		ForceLimitMode = Enum.ForceLimitMode.PerAxis, MaxAxesForce = Vector3.new(16, 8, 0),
	})
end
linear("lineFree", "Line", { velocity = Vector3.zAxis * 2 }, { RelativeTo = world, LineVelocity = 4, MaxForce = 16 })
linear("lineAxes", "Line", {}, {
	RelativeTo = world, LineDirection = Vector3.xAxis, LineVelocity = 4, ForceLimitMode = Enum.ForceLimitMode.PerAxis,
	MaxForce = 16, MaxAxesForce = Vector3.zero,
})
linear("planeFree", "Plane", { velocity = Vector3.zAxis * 2 }, { RelativeTo = world, PlaneVelocity = Vector2.new(3, 4), MaxForce = 16 })
for _, reaction in { false, true } do
	linear("reaction" .. tostring(reaction), "Vector", { target = CFrame.identity, free = true }, {
		RelativeTo = Enum.ActuatorRelativeTo.Attachment1, VectorVelocity = Vector3.xAxis * 4, MaxForce = 16, ReactionForceEnabled = reaction,
	})
end
for _, t in {
	{ "world", world, 1, false, false, 16 }, { "heavy", world, 2, false, false, 16 }, { "fast", world, 1, false, false, 10000 },
	{ "self", Enum.ActuatorRelativeTo.Attachment0, 1, false, false, 16 },
	{ "relative", Enum.ActuatorRelativeTo.Attachment1, 1, false, false, 16 },
	{ "oneway", Enum.ActuatorRelativeTo.Attachment1, 1, true, false, 16 }, { "react", Enum.ActuatorRelativeTo.Attachment1, 1, true, true, 16 },
} do
	mover("angular." .. t[1], "AngularVelocity", { frame0 = quarter, target = CFrame.Angles(0, 0, -math.pi / 4), free = t[4], density = t[3] }, {
		RelativeTo = t[2], AngularVelocity = Vector3.xAxis * 4, MaxTorque = t[6], ReactionTorqueEnabled = t[5],
	})
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
