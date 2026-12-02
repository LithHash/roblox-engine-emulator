-- physics: frames=245 context=server tags=train,rods,track chaotic studio-version=0.747
-- A powered lead vehicle pulls three sliding carts between track rails.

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

local function wheel(name, radius, width, x, y, z)
	return PH.part({
		Name = name, Shape = Enum.PartType.Cylinder, Size = V(width, 2 * radius, 2 * radius),
		CFrame = CF(x, y, z) * CFrame.Angles(0, math.pi / 2, 0),
	})
end

local function chassis(name, x, y, z, axles)
	local body = block(name, V(8, 1, 4), CF(x, y, z))
	for _, axle in axles do
		for _, side in { -1, 1 } do
			local tire = wheel("Wheel", 1.5, 0.8, x + axle, y - 0.5, z + side * 2.6)
			tire.CustomPhysicalProperties = PhysicalProperties.new(1, 1.5, 0.05, 100, 1)
			local motor = joint("HingeConstraint", body, tire, tire.CFrame)
			motor.ActuatorType = Enum.ActuatorType.Motor
			motor.AngularVelocity = 16
			motor.MotorMaxTorque = 60000
		end
	end
	return body
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local function sensor(name, size, cf)
	local zone = block(name, size, cf, true)
	zone.CanCollide = false
	return zone
end

for _, z in { -5, 5 } do block("Rail", V(100, 2, 0.5), CF(0, 0.7, z), true) end
local lead = chassis("Tractor", -10, 2.05, 0, { -2.8, 2.8 })
local prev, carts = lead, {}
for i = 1, 3 do
	local x = -12 - i * 7
	local cart = block("Cart" .. i, V(5, 1, 3), CF(x, 0.55, 0))
	cart.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.03, 0, 100, 1)
	local a, b = prev.Position - V(if i == 1 then 4 else 2.5, 0, 0), cart.Position + V(2.5, 0, 0)
	local rod = joint("RodConstraint", prev, cart, CF(a), CF(b))
	rod.Length = (a - b).Magnitude
	prev, carts[i] = cart, cart
end
local goal = sensor("Line", V(1, 5, 10), CF(3, 2, 0))
local final = false
PH.watch(goal.Touched, "line", function(p) if p == carts[3] then final = true end return p.Name end)
PH.trace(lead, "engine")
PH.trace(carts[3], "caboose")

PH.at(245, function()
	PH.note("tail-crossed", if final then 1 else 0)
	PH.note("drawbar-span", (lead.Position - carts[3].Position).Magnitude)
end)
PH.run(245)
