-- physics: frames=112 context=server tags=measurement,alignment,gain studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
workspace.Gravity = 0
local origin = Vector3.new(0, 128, 0)
local function body(label)
	local p = PH.part({
		Name = label,
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(origin),
		CanCollide = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0),
	}, group)
	p:SetNetworkOwner(nil)
	assert(p:GetNetworkOwner() == nil)
	PH.trace(p, label)
	return p
end
local timebase = body("timebase")
timebase.AssemblyLinearVelocity = Vector3.xAxis * 12
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
for _, response in { 7, 15, 30, 45, 70, 100, 150, 200 } do
	for _, rotate in { false, true } do
		local label = (if rotate then "ori.r" else "pos.r") .. tostring(response)
		local p = body(label)
		local a = Instance.new("Attachment", p)
		local c = Instance.new(if rotate then "AlignOrientation" else "AlignPosition")
		c.Attachment0 = a
		c.Responsiveness = response
		if rotate then
			c.Mode = Enum.OrientationAlignmentMode.OneAttachment
			c.MaxTorque, c.MaxAngularVelocity = 100000000, 10000
			c.CFrame = CFrame.identity
		else
			c.Mode = Enum.PositionAlignmentMode.OneAttachment
			c.MaxForce, c.MaxVelocity = 100000000, 10000
			c.Position = origin
		end
		c.Parent = p
		for i, f in { 9, 41, 73 } do
			local sign = if i == 2 then -1 else 1
			PH.at(f, function()
				if rotate then
					c.CFrame = CFrame.Angles(sign * math.rad(30), 0, 0)
				else
					c.Position = origin + Vector3.xAxis * (3 * sign)
				end
			end)
		end
	end
end
PH.run(112)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
