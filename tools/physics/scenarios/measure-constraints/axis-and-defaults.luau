-- physics: frames=128 context=server tags=measurement,defaults,joint-frame,winch studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
workspace.Gravity = 0
local origin = CFrame.new(0, 128, 0)
local function body(label, pose, anchored)
	local part = PH.part({
		Name = label,
		Size = Vector3.new(2, 2, 2),
		CFrame = pose,
		Anchored = anchored,
		CanCollide = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0),
	}, group)
	if not anchored then
		part:SetNetworkOwner(nil)
		assert(part:GetNetworkOwner() == nil)
		PH.trace(part, label)
	end
	return part
end
local function attachment(part, pose)
	local a = Instance.new("Attachment")
	a.CFrame = pose or CFrame.identity
	a.Parent = part
	return a
end
local timebase = body("timebase", CFrame.new(0, 200, 0), false)
timebase.AssemblyLinearVelocity = 12 * Vector3.xAxis
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
local canRead, method = pcall(function() return workspace.PhysicsSteppingMethod.Name end)
PH.note("stepping", if canRead then method else "unavailable")
for _, option in { "fresh", "thousand", "large" } do
	local label = "torsion." .. option
	local p = body(label, origin * CFrame.Angles(math.rad(30), 0, 0), false)
	local base = body("base", origin, true)
	local c = Instance.new("TorsionSpringConstraint")
	PH.note(label .. ".fresh", string.format("%.9g %.9g %.9g", c.MaxTorque, c.Stiffness, c.Damping))
	c.Stiffness, c.Damping = 100000, 0
	if option == "thousand" then c.MaxTorque = 1000 end
	if option == "large" then c.MaxTorque = 1000000 end
	c.Attachment0, c.Attachment1, c.Parent = attachment(base), attachment(p), p
end
for _, sign in { -1, 1 } do
	for _, angle in { 0, 30, 180 } do
		local label = string.format("slide.x%d.v%d", angle, sign)
		local p = body(label, origin, false)
		local base = body("base", origin, true)
		local orientation = CFrame.Angles(0, 0, math.rad(25))
		local a = attachment(base, orientation)
		local b = attachment(p, orientation * CFrame.Angles(0, math.rad(angle), 0))
		local c = Instance.new("PrismaticConstraint")
		c.Attachment0, c.Attachment1 = a, b
		c.ActuatorType = Enum.ActuatorType.Motor
		c.MotorMaxForce, c.MotorMaxAcceleration, c.Velocity = 10000, 50, sign * 2
		c.Parent = p
		for _, f in { 2, 8, 24, 64, 120 } do
			PH.at(f, function()
				PH.note(label .. ".axis", string.format("%.9g %.9g %.9g", a.WorldAxis:Dot(b.WorldAxis), a.WorldSecondaryAxis:Dot(b.WorldSecondaryAxis), c.CurrentPosition))
			end)
		end
	end
end
for _, response in { 5, 45 } do
	local label = "winch.r" .. tostring(response)
	local base = body("base", origin, true)
	local p = body(label, origin * CFrame.new(5, 0, 0), false)
	local c = Instance.new("RopeConstraint")
	c.Attachment0, c.Attachment1 = attachment(base), attachment(p)
	c.Length, c.WinchSpeed, c.WinchResponsiveness, c.WinchForce = 5, 2, response, 10000
	c.Parent = p
	PH.at(9, function() c.WinchEnabled = true; c.WinchTarget = 3 end)
	PH.at(85, function() c.WinchTarget = 6; p:ApplyImpulse(Vector3.xAxis * p.AssemblyMass) end)
	local function read()
		PH.note(label .. ".bounds", string.format("%.9g %.9g %.9g", c.Length, c.CurrentDistance, c.WinchTarget))
	end
	read()
	for f = 2, 128 do PH.at(f, read) end
end
PH.run(128)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
