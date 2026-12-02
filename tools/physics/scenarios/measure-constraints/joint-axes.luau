-- physics: frames=196 context=server tags=measurement,ball-socket,universal,plane studio-version=0.747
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
local function rig(label, class, options, props, read)
	local moving = body(label, CFrame.new(origin + (options.gap or Vector3.zero)) * (options.pose or CFrame.identity), options.density or 1, false)
	local reference = body(label .. ".ref", CFrame.new(origin), 1, not options.free)
	local first = attachment(reference, options.frame0)
	local second = attachment(moving, options.frame1)
	local c = Instance.new(class)
	c.Attachment0 = first
	c.Attachment1 = second
	for key, value in props do c[key] = value end
	c.Parent = moving
	moving.AssemblyLinearVelocity = options.velocity or Vector3.zero
	moving.AssemblyAngularVelocity = options.spin or Vector3.zero
	if read then
		local function sample() PH.note(label .. ".read", read(c)) end
		sample()
		for f = 2, 196 do PH.at(f, sample) end
	end
	PH.at(33, function()
		PH.note(label .. ".active", c.Active)
		debugReads(c, label)
	end)
	PH.at(145, function()
		first.CFrame = first.CFrame * CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(15), 0, 0)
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

local x, y, z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local bend = CFrame.Angles(0, 0, math.rad(30))
local quarter = CFrame.Angles(math.pi / 2, 0, 0)
for _, t in {
	{ "swing", z, false, false, 0, 0, 1, false },
	{ "cone", z, true, false, 0, 0, 1, false },
	{ "coneBounce", z, true, false, 0.75, 0, 1, false },
	{ "twist", x, false, true, 0, 0, 1, false },
	{ "twistBounce", x, false, true, 0.75, 0, 1, false },
	{ "friction", x, false, false, 0, 8, 1, false },
	{ "heavy", x, false, false, 0, 8, 2, false },
	{ "free", x, false, false, 0, 8, 1, true },
} do
	rig("ball." .. t[1], "BallSocketConstraint", { spin = t[2] * 4, density = t[7], free = t[8] }, {
		LimitsEnabled = t[3], UpperAngle = 30, TwistLimitsEnabled = t[4], TwistLowerAngle = -15, TwistUpperAngle = 25,
		Restitution = t[5], MaxFrictionTorque = t[6],
	})
end

for _, t in {
	{ "blocked", x, false, 0, false, 1 }, { "swing", y, false, 0, false, 1 },
	{ "limit", y, true, 0, false, 1 }, { "bounce", y, true, 0.75, false, 1 },
	{ "free", x, false, 0, true, 1 }, { "heavy", x, false, 0, false, 2 },
} do
	rig("universal." .. t[1], "UniversalConstraint", { frame1 = quarter, spin = t[2] * 4, velocity = z, free = t[5], density = t[6] }, {
		LimitsEnabled = t[3], MaxAngle = 30, Restitution = t[4],
	})
end

for _, t in {
	{ "normal", CFrame.identity, false, 1 }, { "tilted", bend, false, 1 }, { "free", CFrame.identity, true, 1 }, { "heavy", CFrame.identity, false, 2 },
} do
	rig("plane." .. t[1], "PlaneConstraint", { frame0 = t[2], velocity = Vector3.new(3, 2, 1), spin = Vector3.new(1, 1, 1), free = t[3], density = t[4] }, {})
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
