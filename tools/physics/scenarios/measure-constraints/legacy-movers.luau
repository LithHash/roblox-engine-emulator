-- physics: frames=196 context=server tags=measurement,legacy,body-mover studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
workspace.Gravity = 0
local origin = Vector3.new(0, 128, 0)
local function body(label, pose, density, anchored, size)
	local part = PH.part({
		Name = label,
		Size = size or Vector3.new(2, 2, 2),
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
local x = Vector3.xAxis
local cap = Vector3.one
local function legacy(label, class, options, props)
	local moving = body(label, CFrame.new(origin) * (options.pose or CFrame.identity), options.density or 1, false, options.size)
	local c = Instance.new(class)
	for key, value in props do c[key] = value end
	c.Parent = moving
	moving.AssemblyLinearVelocity = options.velocity or Vector3.zero
	moving.AssemblyAngularVelocity = options.spin or Vector3.zero
	if class == "BodyVelocity" or class == "BodyPosition" then
		local function sample() PH.note(label .. ".lastForce", c:GetLastForce()) end
		sample()
		for f = 2, 196 do PH.at(f, sample) end
	end
	PH.at(163, function()
		c.Parent = group
		moving.AssemblyLinearVelocity += Vector3.new(0, 2, 0)
		moving.AssemblyAngularVelocity += Vector3.new(0, 1, 0)
	end)
	PH.at(179, function() c.Parent = moving end)
	return c
end

for _, t in {
	{ "damped", 64, 16, 100000, 1 }, { "elastic", 64, 0, 100000, 1 }, { "stiff", 128, 16, 100000, 1 },
	{ "heavy", 64, 16, 100000, 2 }, { "weak", 64, 16, 16, 1 }, { "weakHeavy", 64, 16, 16, 2 },
} do
	local pos = legacy("bodyPos." .. t[1], "BodyPosition", { density = t[5] }, {
		Position = origin + x * 3, P = t[2], D = t[3], MaxForce = cap * t[4],
	})
	local rot = legacy("gyro." .. t[1], "BodyGyro", { density = t[5] }, {
		CFrame = CFrame.Angles(math.rad(30), 0, 0), P = t[2], D = t[3], MaxTorque = cap * t[4],
	})
	PH.at(145, function()
		pos.Position = origin - x
		rot.CFrame = CFrame.Angles(math.rad(-15), 0, 0)
	end)
end
for _, t in { { "gain", 16, 100000, 1 }, { "double", 32, 100000, 1 }, { "heavy", 16, 100000, 2 }, { "weak", 16, 16, 1 }, { "weakHeavy", 16, 16, 2 } } do
	local v = legacy("bodyVel." .. t[1], "BodyVelocity", { density = t[4] }, { Velocity = x * 4, P = t[2], MaxForce = cap * t[3] })
	local w = legacy("bodySpin." .. t[1], "BodyAngularVelocity", { density = t[4] }, { AngularVelocity = x * 4, P = t[2], MaxTorque = cap * t[3] })
	PH.at(145, function()
		v.Velocity = -x * 2
		w.AngularVelocity = -x * 2
	end)
end
for _, class in { "BodyForce", "BodyThrust" } do
	for _, t in { { "world", 1, CFrame.identity }, { "turned", 1, CFrame.Angles(0, 0, math.pi / 2) }, { "heavy", 2, CFrame.identity } } do
		local c = legacy(class .. "." .. t[1], class, { density = t[2], pose = t[3] }, { Force = x * 16 })
		PH.at(145, function() c.Force = -x * 8 end)
	end
end
legacy("BodyThrust.offset", "BodyThrust", {}, { Location = Vector3.yAxis, Force = x * 16 })
local block = { size = Vector3.new(2, 4, 6) }
local limits = Vector3.new(16, 8, 4)
legacy("bodyVel.axes", "BodyVelocity", block, { Velocity = Vector3.one * 4, P = 10000, MaxForce = limits })
legacy("bodyPos.axes", "BodyPosition", block, { Position = origin + Vector3.one * 3, P = 10000, D = 16, MaxForce = limits })
legacy("bodySpin.axes", "BodyAngularVelocity", block, { AngularVelocity = Vector3.one * 4, P = 10000, MaxTorque = limits })
for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
	local label = if axis.X == 1 then "x" elseif axis.Y == 1 then "y" else "z"
	legacy("gyro." .. label .. "Axis", "BodyGyro", block, { CFrame = CFrame.fromAxisAngle(axis, math.pi / 6), P = 10000, D = 16, MaxTorque = limits })
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
