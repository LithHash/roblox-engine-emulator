-- physics: frames=180 context=server tags=measurement,rope,winch,sleep studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
workspace.Gravity = 0
local origin = Vector3.new(0, 128, 0)
local function body(label, pos, anchored)
	local p = PH.part({
		Name = label,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(pos),
		Anchored = anchored,
		CanCollide = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0),
	}, group)
	if not anchored then
		p:SetNetworkOwner(nil)
		assert(p:GetNetworkOwner() == nil)
		PH.trace(p, label)
	end
	return p
end
local timebase = body("timebase", Vector3.new(0, 200, 0), false)
timebase.AssemblyLinearVelocity = 12 * Vector3.xAxis
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
for _, t in {
	{ "earlyQuiet", false, 9, 0 }, { "earlyRadial", false, 9, 1 },
	{ "earlyTangent", false, 9, 2 }, { "lateQuiet", false, 65, 0 }, { "lateRadial", false, 65, 1 },
	{ "fromStart", false, 0, 0 }, { "freeQuiet", true, 9, 0 }, { "freeRadial", true, 9, 1 },
} do
	local label = "winch." .. t[1]
	local base = body(label .. ".ref", origin, not t[2])
	local p = body(label, origin + Vector3.xAxis * 5, false)
	local c = Instance.new("RopeConstraint")
	c.Attachment0 = Instance.new("Attachment", base)
	c.Attachment1 = Instance.new("Attachment", p)
	c.Length = 8
	c.WinchTarget, c.WinchSpeed, c.WinchResponsiveness, c.WinchForce = 8, 2, 45, 10000
	local function command()
		c.WinchEnabled = true
		c.WinchTarget = 3
		if t[4] > 0 then
			local axis = if t[4] == 1 then Vector3.xAxis else Vector3.zAxis
			p:ApplyImpulse(axis * (p.AssemblyMass * 0.25))
		end
	end
	if t[3] == 0 then command() end
	c.Parent = p
	if t[3] > 0 then PH.at(t[3], command) end
	local function read()
		PH.note(label .. ".bounds", string.format("%.9g %.9g %.9g %s", c.Length, c.CurrentDistance, c.WinchTarget, tostring(c.Active)))
	end
	read()
	for f = 2, 180 do PH.at(f, read) end
end
PH.run(180)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
