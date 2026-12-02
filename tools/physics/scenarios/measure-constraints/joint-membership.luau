-- physics: frames=96 context=server tags=measurement,attachments,assembly studio-version=0.747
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

local elsewhere = Instance.new("WorldModel", group)
local function listed(inst, method, constraint)
	local ok, list = pcall(function() return inst[method](inst) end)
	return if ok then tostring(table.find(list, constraint) ~= nil) else "unavailable"
end
for _, class in {
	"HingeConstraint", "BallSocketConstraint", "PrismaticConstraint", "CylindricalConstraint", "UniversalConstraint",
	"SpringConstraint", "RopeConstraint", "RodConstraint", "TorsionSpringConstraint", "PlaneConstraint",
	"AlignPosition", "AlignOrientation", "LinearVelocity", "AngularVelocity", "VectorForce", "Torque", "LineForce",
} do
	local first = body(class .. ".light", CFrame.new(origin), 1, false)
	local second = body(class .. ".heavy", CFrame.new(origin), 10, false)
	local a = attachment(first)
	local b = attachment(second)
	local samePart = attachment(first, CFrame.new(0, 0.5, 0))
	local c = Instance.new(class)
	c.Attachment0 = a
	c.Attachment1 = b
	if class == "UniversalConstraint" then b.CFrame = CFrame.Angles(math.pi / 2, 0, 0) end
	if class == "RodConstraint" or class == "RopeConstraint" or class == "SpringConstraint" or class == "LineForce" then
		second.CFrame = CFrame.new(origin + Vector3.xAxis * 4)
		if class == "SpringConstraint" then c.Stiffness = 64; c.FreeLength = 3
		elseif class == "LineForce" then c.Magnitude = 16; c.ReactionForceEnabled = true
		else c.Length = 4 end
	end
	if class == "AngularVelocity" then c.MaxTorque = 16; c.AngularVelocity = Vector3.xAxis * 4 end
	if class == "Torque" then c.Torque = Vector3.xAxis * 16 end
	if class == "VectorForce" then c.Force = Vector3.xAxis * 16 end
	if class == "LinearVelocity" then c.VectorVelocity = Vector3.xAxis * 4; c.MaxForce = 16 end
	c.Parent = first
	second.AssemblyLinearVelocity = Vector3.new(4, -2, 1)
	second.AssemblyAngularVelocity = Vector3.new(3, 1, -2)

	for _, f in { 10, 20, 29, 37, 45, 53, 61, 69, 77, 85, 93 } do
		PH.at(f, function()
			local state = { tostring(c.Enabled), tostring(c.Active), listed(a, "GetConstraints", c),
				listed(b, "GetConstraints", c), listed(first, "GetJoints", c), listed(second, "GetJoints", c),
				tostring(first.AssemblyRootPart == second.AssemblyRootPart) }
			PH.note(class .. ".state", table.concat(state, " "))
		end)
	end
	PH.at(11, function()
		for _, member in { "GetDebugAppliedForce", "GetDebugAppliedTorque" } do
			local ok, value = pcall(function() return c[member](c, 0) end)
			local detail = tostring(value)
			if not ok then detail = string.match(detail, ":%d+: (.*)$") or detail end
			PH.note(class .. "." .. member, detail)
		end
	end)
	PH.at(15, function() first.Anchored = true end)
	PH.at(25, function() c.Enabled = false end)
	PH.at(33, function() c.Attachment1 = nil; c.Enabled = true end)
	PH.at(41, function() c.Attachment1 = samePart end)
	local weld
	PH.at(49, function()
		c.Attachment1 = b
		first.Anchored = false
		first:SetNetworkOwner(nil)
		weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = first, second, first
	end)
	PH.at(57, function() weld:Destroy(); second.Parent = elsewhere end)
	PH.at(65, function() second.Parent = group; second:SetNetworkOwner(nil) end)
	PH.at(73, function() c.Parent = nil end)
	PH.at(81, function() c.Parent = first end)
	PH.at(89, function() b.Position += Vector3.yAxis end)
end
local hub = body("hub", CFrame.new(origin), 1, false)
local hubAttachment = attachment(hub)
local spokes = {}
for i, class in { "HingeConstraint", "RopeConstraint", "WeldConstraint", "RodConstraint" } do
	local spoke = body("spoke" .. i, CFrame.new(origin + Vector3.zAxis * i), 1, false)
	local c = Instance.new(class)
	c.Name = "joint" .. i
	if class == "WeldConstraint" then
		c.Part0, c.Part1 = hub, spoke
	else
		c.Attachment0, c.Attachment1 = hubAttachment, attachment(spoke)
	end
	c.Parent = hub
	spokes[i] = c
end
local function names(instances)
	local list = {}
	for _, inst in instances do table.insert(list, inst.Name) end
	return table.concat(list, ",")
end
for _, f in { 10, 25, 45, 70, 90 } do
	PH.at(f, function()
		PH.note("hub.joints", names(hub:GetJoints()))
		PH.note("hub.attachments", names(hubAttachment:GetConstraints()))
		PH.note("hub.direct", names(hub:GetConnectedParts(false)))
		PH.note("hub.recursive", names(hub:GetConnectedParts(true)))
	end)
end
PH.at(15, function() spokes[1].Enabled = false end)
PH.at(35, function() spokes[2].Attachment0 = nil end)
PH.at(55, function() spokes[2].Attachment0 = hubAttachment end)
PH.at(75, function() spokes[1].Enabled = true end)
PH.run(96)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
