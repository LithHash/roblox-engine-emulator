-- physics: frames=196 context=server tags=measurement,vector-force,torque,line-force studio-version=0.747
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

local quarter = CFrame.Angles(0, 0, math.pi / 2)
for _, basis in { "World", "Attachment0", "Attachment1" } do
	for _, class in { "VectorForce", "Torque" } do
		local props = { RelativeTo = Enum.ActuatorRelativeTo[basis] }
		props[if class == "Torque" then "Torque" else "Force"] = Vector3.xAxis * 16
		mover(class .. "." .. basis, class, { frame0 = quarter, target = CFrame.Angles(0, 0, -math.pi / 4) }, props)
	end
end
for _, t in { { "offset", false, 1 }, { "center", true, 1 }, { "heavy", true, 2 } } do
	mover("VectorForce." .. t[1], "VectorForce", { frame0 = CFrame.new(0, 1, 0), density = t[3] }, {
		Force = Vector3.xAxis * 16, RelativeTo = Enum.ActuatorRelativeTo.World, ApplyAtCenterOfMass = t[2],
	})
end
mover("Torque.heavy", "Torque", { density = 2 }, { Torque = Vector3.xAxis * 16, RelativeTo = Enum.ActuatorRelativeTo.World })
for _, t in {
	{ "constant", 4, 16, false, 8, false, false, 1 }, { "inverse", 4, 128, true, 100, false, false, 1 },
	{ "far", 8, 128, true, 100, false, false, 1 }, { "capped", 4, 128, true, 4, false, false, 1 },
	{ "push", 4, -16, false, 8, false, false, 1 }, { "zero", 0, 16, true, 4, false, false, 1 },
	{ "oneway", 4, 16, false, 8, true, false, 1 }, { "react", 4, 16, false, 8, true, true, 1 },
	{ "heavy", 4, 16, false, 8, false, false, 2 }, { "offset", 4, 16, false, 8, false, false, 1 },
} do
	local offset = t[1] == "offset"
	mover("line." .. t[1], "LineForce", { target = CFrame.new(t[2], if offset then 1 else 0, 0), free = t[6], density = t[8], frame0 = if offset then CFrame.new(0, 1, 0) else nil }, {
		Magnitude = t[3], InverseSquareLaw = t[4], MaxForce = t[5], ReactionForceEnabled = t[7], ApplyAtCenterOfMass = not offset,
	})
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
