-- physics: frames=140 context=server tags=measurement,servo,angle-limit,slide-limit studio-version=0.747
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
-- A freely translating cube measures elapsed physics time independently of the callback clock.
local clockBody = body("timebase", CFrame.new(0, 200, 0), 1, false)
clockBody.AssemblyLinearVelocity = Vector3.xAxis * 12
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
local function attachment(part, pose)
	local a = Instance.new("Attachment")
	a.CFrame = pose or CFrame.identity
	a.Parent = part
	return a
end

local function positionStep(label, distance, response, force)
	local p = body(label, CFrame.new(origin), 1, false)
	local c = Instance.new("AlignPosition")
	c.Mode = Enum.PositionAlignmentMode.OneAttachment
	c.Attachment0 = attachment(p)
	c.Position = origin + Vector3.xAxis * distance
	c.MaxVelocity = 100
	c.MaxForce = force
	c.Responsiveness = response
	c.Parent = p
	PH.at(49, function() c.Position = origin - Vector3.xAxis * distance end)
	PH.at(105, function() c.Position = p.Position end)
	PH.at(121, function() c.MaxForce = 0; c.Position = origin + Vector3.yAxis end)
end
for _, errorSize in { 0.1, 1, 10 } do
	for _, response in { 5, 20 } do
		for _, force in { 16, 100000 } do
			positionStep(string.format("step.%g.r%d.f%d", errorSize, response, force), errorSize, response, force)
		end
	end
end

for _, sign in { -1, 1 } do
	for _, speed in { 2, 8 } do
		for _, angular in { false, true } do
			local label = string.format("stop.%s.%d.%d", if angular then "angular" else "linear", sign, speed)
			local p = body(label, CFrame.new(origin), 1, false)
			local base = body(label .. ".base", CFrame.new(origin), 1, true)
			local orientation = CFrame.Angles(0, 0, math.rad(30))
			local c = Instance.new(if angular then "HingeConstraint" else "PrismaticConstraint")
			c.Attachment0 = attachment(base, orientation)
			c.Attachment1 = attachment(p, orientation)
			c.LimitsEnabled = true
			c.Restitution = 0.5
			if angular then
				c.LowerAngle, c.UpperAngle = -30, 30
				p.AssemblyAngularVelocity = orientation.XVector * sign * speed
			else
				c.LowerLimit, c.UpperLimit = -1, 1
				p.AssemblyLinearVelocity = orientation.XVector * sign * speed
			end
			c.Parent = p
		end
	end
end
PH.run(140)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
