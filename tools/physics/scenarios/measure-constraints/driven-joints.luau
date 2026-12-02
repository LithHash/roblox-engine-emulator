-- physics: frames=196 context=server tags=measurement,hinge,slider,cylinder studio-version=0.747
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

local motor = Enum.ActuatorType.Motor
local servo = Enum.ActuatorType.Servo
local x = Vector3.xAxis
local spin = { spin = x * 4 + Vector3.yAxis }
local function angle(c) return c.CurrentAngle end
local function position(c) return c.CurrentPosition end
local function both(c) return string.format("%.9g %.9g", c.CurrentPosition, c.CurrentAngle) end

local function hinge(label, options, props)
	rig("hinge." .. label, "HingeConstraint", options, props, angle)
end
hinge("passive", spin, {})
hinge("limit", spin, { LimitsEnabled = true, LowerAngle = -20, UpperAngle = 30 })
hinge("bounce", spin, { LimitsEnabled = true, LowerAngle = -20, UpperAngle = 30, Restitution = 0.75 })
for _, t in {
	{ "motor", 1, false, 16, 500 },
	{ "heavy", 2, false, 16, 500 },
	{ "free", 1, true, 16, 500 },
	{ "accel", 1, false, 10000, 1.5 },
	{ "fast", 1, false, 10000, 500 },
} do
	hinge(t[1], { density = t[2], free = t[3] }, {
		ActuatorType = motor, AngularVelocity = 4, MotorMaxTorque = t[4], MotorMaxAcceleration = t[5],
	})
end
for _, t in { { "servo", 45, 5, 10000 }, { "soft", 5, 5, 10000 }, { "slow", 45, 0.5, 10000 }, { "weak", 45, 5, 16 } } do
	hinge(t[1], {}, { ActuatorType = servo, TargetAngle = 30, AngularSpeed = t[3], ServoMaxTorque = t[4], AngularResponsiveness = t[2] })
end

for _, class in { "PrismaticConstraint", "CylindricalConstraint" } do
	local prefix = if class == "PrismaticConstraint" then "slide." else "cyl."
	local read = if class == "PrismaticConstraint" then position else both
	local function slide(label, options, props) rig(prefix .. label, class, options, props, read) end
	local launch = { velocity = Vector3.new(4, 2, 0), spin = Vector3.new(2, 1, 0) }
	slide("passive", launch, {})
	slide("limit", launch, { LimitsEnabled = true, LowerLimit = -0.5, UpperLimit = 1 })
	slide("bounce", launch, { LimitsEnabled = true, LowerLimit = -0.5, UpperLimit = 1, Restitution = 0.75 })
	for _, t in { { "motor", 1, false, 16, 500 }, { "heavy", 2, false, 16, 500 }, { "free", 1, true, 16, 500 }, { "accel", 1, false, 10000, 1.5 }, { "size", 1, false, 16, 500 } } do
		slide(t[1], { density = t[2], free = t[3] }, { ActuatorType = motor, Velocity = 4, MotorMaxForce = t[4], MotorMaxAcceleration = t[5], Size = if t[1] == "size" then 3 else 0.15 })
	end
	for _, t in { { "servo", 45, 5, 10000 }, { "soft", 5, 5, 10000 }, { "slow", 45, 0.5, 10000 }, { "weak", 45, 5, 16 } } do
		slide(t[1], {}, { ActuatorType = servo, TargetPosition = 3, Speed = t[3], ServoMaxForce = t[4], LinearResponsiveness = t[2] })
	end
end

for _, t in { { "angular", 16, 500, 0 }, { "angularAccel", 10000, 1.5, 0 }, { "inclined", 16, 500, 30 } } do
	rig("cyl." .. t[1], "CylindricalConstraint", {}, {
		ActuatorType = motor, Velocity = 2, MotorMaxForce = 16,
		AngularActuatorType = motor, AngularVelocity = 4, MotorMaxTorque = t[2], MotorMaxAngularAcceleration = t[3], InclinationAngle = t[4],
	}, both)
end
for _, t in { { "angularServo", 45, 5, 10000 }, { "angularSoft", 5, 5, 10000 }, { "angularSlow", 45, 0.5, 10000 }, { "angularWeak", 45, 5, 16 } } do
	rig("cyl." .. t[1], "CylindricalConstraint", {}, {
		AngularActuatorType = servo, TargetAngle = 30, AngularSpeed = t[3], ServoMaxTorque = t[4], AngularResponsiveness = t[2],
	}, both)
end
for _, bounce in { 0, 0.75 } do
	rig("cyl.angle" .. tostring(bounce), "CylindricalConstraint", spin, {
		AngularLimitsEnabled = true, LowerAngle = -20, UpperAngle = 30, AngularRestitution = bounce,
	}, both)
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
