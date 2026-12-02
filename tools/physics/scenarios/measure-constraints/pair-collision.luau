-- physics: frames=140 context=server tags=measurement,no-collision studio-version=0.747
local oldGravity = workspace.Gravity
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
workspace.Gravity = 24
local group = Instance.new("Folder", workspace)
local clockBody = PH.part({ CFrame = CFrame.new(0, 200, 0), Size = Vector3.one * 2, CanCollide = false }, group)
clockBody:SetNetworkOwner(nil)
clockBody.AssemblyLinearVelocity = Vector3.xAxis * 12
PH.trace(clockBody, "timebase")
for i, mode in { "control", "enabled", "disabled", "toggle" } do
	local center = Vector3.new(i * 12, 125, 0)
	local floor = PH.part({ CFrame = CFrame.new(center), Size = Vector3.new(10, 1, 10), Anchored = true }, group)
	local block = PH.part({
		CFrame = CFrame.new(center + Vector3.yAxis * 4), Size = Vector3.one * 2,
		CustomPhysicalProperties = PhysicalProperties.new(1, 0.5, 0),
	}, group)
	block:SetNetworkOwner(nil)
	assert(block:GetNetworkOwner() == nil)
	PH.trace(block, mode)
	if mode ~= "control" then
		local c = Instance.new("NoCollisionConstraint")
		c.Part0 = floor
		c.Part1 = block
		c.Enabled = mode == "enabled"
		c.Parent = block
		PH.at(40, function()
			local ok, active = pcall(function() return c.Active end)
			PH.note(mode .. ".active", if ok then tostring(active) else "unavailable")
		end)
		if mode == "toggle" then
			PH.at(56, function() c.Enabled = true end)
			PH.at(86, function()
				c.Enabled = false
				block.CFrame = CFrame.new(center + Vector3.yAxis * 4)
				block.AssemblyLinearVelocity = Vector3.zero
				block.AssemblyAngularVelocity = Vector3.zero
			end)
		end
	end
end
PH.run(140)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
