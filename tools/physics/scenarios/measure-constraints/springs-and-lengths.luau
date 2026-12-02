-- physics: frames=196 context=server tags=measurement,spring,rope,rod,torsion studio-version=0.747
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

local x, y = Vector3.xAxis, Vector3.yAxis
local function length(c) return c.CurrentLength end
local function distance(c) return c.CurrentDistance end
local function angle(c) return c.CurrentAngle end

for _, t in {
	{ "elastic", 64, 0, 10000, 1, false, false }, { "damped", 64, 16, 10000, 1, false, false },
	{ "stiff", 128, 16, 10000, 1, false, false }, { "weak", 64, 16, 16, 1, false, false },
	{ "heavy", 64, 16, 10000, 2, false, false }, { "free", 64, 16, 10000, 1, true, false },
	{ "limits", 64, 0, 10000, 1, false, true }, { "min", 0, 0, 10000, 1, false, true },
} do
	rig("spring." .. t[1], "SpringConstraint", {
		gap = x * (if t[1] == "min" then 1 else 6), density = t[5], free = t[6],
	}, { FreeLength = 4, Stiffness = t[2], Damping = t[3], MaxForce = t[4], LimitsEnabled = t[7], MinLength = 3, MaxLength = 5 }, length)
end

for _, t in {
	{ "slack", false, 0, 2, 45, 10000, 1, false }, { "bounce", false, 0.75, 2, 45, 10000, 1, false },
	{ "winch", true, 0, 2, 45, 10000, 1, false }, { "slow", true, 0, 0.5, 45, 10000, 1, false },
	{ "soft", true, 0, 2, 5, 10000, 1, false }, { "weak", true, 0, 2, 45, 16, 1, false },
	{ "heavy", true, 0, 2, 45, 16, 2, false }, { "free", true, 0, 2, 45, 16, 1, true },
	{ "payout", true, 0, 2, 45, 10000, 1, false },
} do
	rig("rope." .. t[1], "RopeConstraint", {
		gap = x * (if t[3] > 0 or not t[2] then 3 else 5), velocity = if t[2] then Vector3.zero else 4 * x, density = t[7], free = t[8],
	}, { Length = if t[2] then 8 else 4, Restitution = t[3], WinchEnabled = t[2], WinchTarget = if t[1] == "payout" then 7 else 3,
		WinchSpeed = t[4], WinchResponsiveness = t[5], WinchForce = t[6] }, distance)
end

for _, t in { { "distance", false, 90, 90, false, 1 }, { "cone0", true, 15, 85, false, 1 }, { "cone1", true, 85, 15, false, 1 }, { "free", false, 90, 90, true, 1 }, { "heavy", false, 90, 90, false, 2 } } do
	rig("rod." .. t[1], "RodConstraint", {
		gap = x * 4, frame1 = CFrame.Angles(0, math.pi, 0), velocity = Vector3.new(2, 4, 0), spin = Vector3.zAxis * 3, free = t[5], density = t[6],
	}, { Length = 4, LimitsEnabled = t[2], LimitAngle0 = t[3], LimitAngle1 = t[4] }, distance)
end

for _, t in {
	{ "elastic", 24, 0, 10000, 1, false, false, 0 }, { "damped", 24, 3, 10000, 1, false, false, 0 },
	{ "stiff", 48, 3, 10000, 1, false, false, 0 }, { "weak", 24, 3, 6, 1, false, false, 0 },
	{ "heavy", 24, 3, 10000, 2, false, false, 0 }, { "free", 24, 3, 10000, 1, true, false, 0 },
	{ "limit", 0, 0, 10000, 1, false, true, 0 }, { "bounce", 0, 0, 10000, 1, false, true, 0.75 },
} do
	rig("torsion." .. t[1], "TorsionSpringConstraint", {
		pose = CFrame.Angles(if t[7] then 0 else math.rad(30), 0, 0), spin = if t[7] then x * 3 else Vector3.zero,
		density = t[5], free = t[6],
	}, { Stiffness = t[2], Damping = t[3], MaxTorque = t[4], LimitsEnabled = t[7], MaxAngle = 25, Restitution = t[8] }, angle)
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
