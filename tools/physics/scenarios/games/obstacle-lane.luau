-- physics: frames=340 context=server tags=humanoid,waypoints,props,rolling chaotic studio-version=0.747
-- Three walkers take a lane around two obstacles while rolling balls knock over props in the side aisle.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function rig(name, position)
	local model = Instance.new("Model")
	model.Name = name
	local function limb(label, size, offset, solid)
		return PH.part({ Name = label, Size = size, Position = position + offset, CanCollide = solid }, model)
	end
	local function motor(label, first, second)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1 = label, first, second
		m.C0 = first.CFrame:ToObjectSpace(second.CFrame)
		m.Parent = first
	end
	local root = limb("HumanoidRootPart", V(2, 2, 1), V(0, 0, 0), false)
	root.RootPriority = 127
	local torso = limb("Torso", V(2, 2, 1), V(0, 0, 0), true)
	motor("RootJoint", root, torso)
	motor("Neck", torso, limb("Head", V(2, 1, 1), V(0, 1.5, 0), true))
	for _, side in { -1, 1 } do
		local prefix = if side < 0 then "Left" else "Right"
		motor(prefix .. " Shoulder", torso, limb(prefix .. " Arm", V(1, 2, 1), V(side * 1.5, 0, 0), false))
		motor(prefix .. " Hip", torso, limb(prefix .. " Leg", V(1, 2, 1), V(side * 0.5, -2, 0), false))
	end
	local h = Instance.new("Humanoid")
	h.RigType = Enum.HumanoidRigType.R6
	h.UseJumpPower, h.JumpPower = true, 50
	h.Parent = model
	model.PrimaryPart = root
	model.Parent = workspace
	return model, h, root
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
end

local function fallen(parts)
	local count = 0
	for _, part in parts do
		if math.abs(part.CFrame.UpVector.Y) < 0.6 then count += 1 end
	end
	return count
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

block("BarrierA", V(2, 4, 5), CF(-5, 2, 1.8), true)
block("BarrierB", V(2, 4, 5), CF(8, 2, -2.4), true)
local completed, props = 0, {}
for i = 1, 3 do
	local model, h = rig("Walker" .. i, V(-18 - 2.5 * i, 3.2, -4.8))
	local waypoints = { V(-2, 0, -4.8), V(2.5, 0, 4.2), V(14, 0, 4.2), V(20, 0, 1) }
	local step = 1
	PH.watch(h.MoveToFinished, "waypoint-" .. i, function(ok)
		if ok then
			if step == #waypoints then completed += 1
			else step += 1 h:MoveTo(waypoints[step]) end
		end
		return tostring(ok)
	end)
	PH.at(15 + i * 7, function() h:MoveTo(waypoints[1]) end)
	if i == 1 then
		PH.traceModel(model, "leader")
		PH.traceHumanoid(h, "humanoid")
		PH.watch(h.StateChanged, "state")
	end
end
for i = 1, 3 do
	props[i] = block("Prop" .. i, V(0.7, 3.5, 1.6), CF(5 + i * 2.5, 1.75, 12))
	local b = ball("Ball" .. i, 2.5, V(-13 - i * 3, 1.3, 12), true)
	PH.at(30 + i * 22, function()
		b.Anchored = false
		b.AssemblyLinearVelocity = V(38, 0, 0)
	end)
	if i == 1 then PH.trace(b, "ball") end
end
PH.trace(props[3], "last-prop")

PH.at(340, function()
	PH.note("walkers-finished", completed)
	PH.note("fallen-props", fallen(props))
end)
PH.run(340)
