-- physics: frames=156 context=server tags=measurement,animation,assembly studio-version=0.747
local group = Instance.new("Folder", workspace)
local oldGravity = workspace.Gravity
workspace.Gravity = 0
local origin = CFrame.new(0, 128, 0)
local function body(label, pose, anchored, density)
	local p = PH.part({
		Name = label,
		Size = Vector3.new(2, 2, 2),
		CFrame = pose,
		Anchored = anchored,
		CanCollide = false,
		CanTouch = false,
		CustomPhysicalProperties = PhysicalProperties.new(density, 0, 0),
	}, group)
	if not anchored then
		p:SetNetworkOwner(nil)
		assert(p:GetNetworkOwner() == nil)
		PH.trace(p, label)
	end
	return p
end
local timebase = body("timebase", CFrame.new(0, 200, 0), false, 1)
timebase.AssemblyLinearVelocity = Vector3.xAxis * 12
local tick = 0
local clock = PH.watch(game:GetService("RunService").PostSimulation, "dt", function(dt)
	tick += 1
	return string.format("%d %.9g", tick, dt)
end)
local canSlide, slider = pcall(Instance.new, "SlidingBallConstraint")
PH.note("sliding.creatable", canSlide)
if canSlide then slider:Destroy() end
local canAnimate, fresh = pcall(Instance.new, "AnimationConstraint")
PH.note("animation.creatable", canAnimate)
if canAnimate then
	PH.note("animation.defaults", string.format("%s %.9g %.9g %.9g %.9g %.9g %.9g",
		tostring(fresh.IsKinematic), fresh.LinearStrength, fresh.AngularStrength, fresh.LinearDamping, fresh.AngularDamping,
		fresh.MaxForce, fresh.MaxTorque))
	fresh:Destroy()
	for _, t in {
		{ "soft", 0.02, 1, 100000, 1, false, false }, { "double", 0.04, 1, 100000, 1, false, false },
		{ "elastic", 0.02, 0, 100000, 1, false, false }, { "weak", 0.5, 1, 16, 1, false, false },
		{ "heavy", 0.5, 1, 16, 2, false, false }, { "free", 0.5, 1, 16, 1, true, false },
		{ "kinematic", 0.02, 1, 0, 1, false, true },
	} do
		local label = "animation." .. t[1]
		local base = body(label .. ".ref", origin, not t[6], 1)
		local part = body(label, origin * CFrame.new(2, 0, 0) * CFrame.Angles(math.rad(30), 0, 0), false, t[5])
		local c = Instance.new("AnimationConstraint")
		c.Attachment0 = Instance.new("Attachment", base)
		c.Attachment1 = Instance.new("Attachment", part)
		c.IsKinematic = t[7]
		c.LinearStrength, c.AngularStrength = t[2], t[2]
		c.LinearDamping, c.AngularDamping = t[3], t[3]
		c.MaxForce, c.MaxTorque = t[4], t[4]
		c.Parent = part
		PH.at(65, function() c.Transform = CFrame.new(1, 0, 0) * CFrame.Angles(math.rad(-15), 0, 0) end)
		PH.at(119, function() c.Enabled = false end)
		PH.at(137, function() c.Enabled = true end)
		for _, f in { 2, 40, 90, 124, 145 } do
			PH.at(f, function()
				PH.note(label .. ".state", tostring(c.Active) .. " " .. tostring(base.AssemblyRootPart == part.AssemblyRootPart))
			end)
		end
	end
end
PH.at(100, function() workspace.Gravity = 24 end)
PH.run(156)
clock:Disconnect()
group:Destroy()
workspace.Gravity = oldGravity
