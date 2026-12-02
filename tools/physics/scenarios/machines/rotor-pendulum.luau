-- physics: frames=240 context=server tags=motor,rope,pendulum chaotic studio-version=0.747
-- A motor turns a crank with a freely swinging bob attached to its outer tip.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function attachment(part, worldFrame)
	local a = Instance.new("Attachment")
	a.CFrame = part.CFrame:ToObjectSpace(worldFrame)
	a.Parent = part
	return a
end

local function joint(kind, first, second, firstFrame, secondFrame)
	local constraint = Instance.new(kind)
	constraint.Attachment0 = attachment(first, firstFrame)
	constraint.Attachment1 = attachment(second, secondFrame or firstFrame)
	constraint.Parent = first
	return constraint
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
end

local pin = block("Pin", V(0.4, 0.4, 0.4), CF(0, 13, 0), true)
pin.CanCollide = false
local crank = block("Crank", V(8, 0.5, 0.7), pin.CFrame)
local drive = joint("HingeConstraint", pin, crank, pin.CFrame * CFrame.Angles(0, -math.pi / 2, 0))
drive.ActuatorType, drive.AngularVelocity, drive.MotorMaxTorque = Enum.ActuatorType.Motor, 3, 100000
local bob = ball("Bob", 1.5, V(3.7, 8, 0))
local rope = joint("RopeConstraint", crank, bob, CF(3.7, 13, 0), bob.CFrame)
rope.Length = 5
local left, right = bob.Position.X, bob.Position.X
for f = 1, 240 do PH.at(f, function()
	left = math.min(left, bob.Position.X)
	right = math.max(right, bob.Position.X)
end) end
PH.trace(crank, "crank")
PH.trace(bob, "bob")
PH.watch(bob.Touched, "bob-contact")

PH.at(240, function()
	PH.note("swing-width", right - left)
	PH.note("tip-distance", (rope.Attachment0.WorldPosition - bob.Position).Magnitude)
end)
PH.run(240)
