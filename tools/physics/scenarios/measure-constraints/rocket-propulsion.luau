-- physics: frames=196 context=server tags=measurement,legacy,rocket studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
workspace.Gravity = 0
local origin = Vector3.new(0, 128, 0)
local function body(label, pose, density, anchored, recordPose)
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
		if recordPose ~= false then PH.trace(part, label) end
		PH.note(label .. ".mass", part.AssemblyMass)
	end
	return part
end
-- A freely translating cube measures elapsed physics time independently of the callback clock.
local clockBody = body("timebase", CFrame.new(0, 200, 0), 1, false)
clockBody.AssemblyLinearVelocity = Vector3.xAxis * 12

-- A zero CartoonFactor can yield a non-finite rotation before the part leaves Workspace.
-- PH part rows are finite. Text observations retain the complete matrix and both velocities.
local function observeState(part, label)
	local function sample()
		if not part:IsDescendantOf(game) then
			PH.note(label, "gone")
			return
		end
		local values = { part.CFrame:GetComponents() }
		for _, v in { part.AssemblyLinearVelocity, part.AssemblyAngularVelocity } do
			table.insert(values, v.X)
			table.insert(values, v.Y)
			table.insert(values, v.Z)
		end
		for i, value in values do
			values[i] = if value ~= value then "nan" else string.format("%.9g", value)
		end
		PH.note(label, table.concat(values, " "))
	end
	sample()
	for f = 2, 196 do PH.at(f, sample) end
end
for _, t in {
	{ "coast", 16, 30, 5, 0.001, 1, 0.7 }, { "heavy", 16, 30, 5, 0.001, 2, 0.7 },
	{ "fast", 4000, 30, 5, 0.001, 1, 0.7 }, { "speed", 4000, 4, 5, 0.001, 1, 0.7 },
	{ "gain", 4000, 30, 10, 0.001, 1, 0.7 }, { "damping", 4000, 30, 5, 2, 1, 0.7 },
	{ "lateral", 4000, 30, 5, 0.001, 1, 0 }, { "cartoon", 4000, 30, 5, 0.001, 1, 1 },
	{ "fixedTarget", 16, 30, 5, 0.001, 1, 0.7 }, { "freeTarget", 16, 30, 5, 0.001, 1, 0.7 },
	{ "worldTarget", 4000, 30, 5, 0.001, 1, 0.7 }, { "wideRadius", 4000, 30, 5, 0.001, 1, 0.7 },
	{ "turnGain", 4000, 30, 5, 0.001, 1, 0 }, { "turnDamp", 4000, 30, 5, 0.001, 1, 0 },
	{ "turnCap", 4000, 30, 5, 0.001, 1, 0 },
} do
	local label = "rocket." .. t[1]
	local part = body(label, CFrame.new(origin), t[6], false, t[7] ~= 0)
	if t[7] == 0 then observeState(part, label .. ".pose") end
	local sideways = t[1] == "lateral" or t[1] == "cartoon" or string.sub(t[1], 1, 4) == "turn"
	local delta = if sideways then Vector3.new(10, 0, -10) else Vector3.new(0, 0, -10)
	local target = body(label .. ".ref", CFrame.new(origin + delta), 1, t[1] ~= "freeTarget")
	local c = Instance.new("RocketPropulsion")
	if t[1] == "worldTarget" then c.TargetOffset = origin + delta else c.Target = target end
	c.TargetRadius = if t[1] == "wideRadius" then 12 else 1
	c.MaxThrust = t[2]
	c.MaxSpeed = t[3]
	c.ThrustP = t[4]
	c.ThrustD = t[5]
	c.CartoonFactor = t[7]
	c.TurnP = if t[1] == "turnGain" then 128 else 64
	c.TurnD = if t[1] == "turnDamp" then 32 else 16
	c.MaxTorque = Vector3.one * (if t[1] == "turnCap" then 4 else 16)
	c.Parent = part
	PH.watch(c.ReachedTarget, label .. ".reached")
	PH.at(5, function() c:Fire() end)
	PH.at(145, function() c.TargetOffset = Vector3.new(2, 0, -3) end)
	PH.at(163, function() c:Abort() end)
	PH.at(179, function() c:Fire() end)
end

PH.at(101, function() workspace.Gravity = 24 end)
PH.at(131, function() workspace.Gravity = 0 end)
PH.run(196)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
