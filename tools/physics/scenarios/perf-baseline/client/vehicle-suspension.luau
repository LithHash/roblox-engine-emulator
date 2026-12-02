-- physics: frames=180 context=client tags=perf,vehicle perf chaotic studio-version=0.747

local scene = Instance.new("Folder")
scene.Parent = workspace

PH.part({ Anchored = true, Size = Vector3.new(384, 1, 384), Position = Vector3.new(0, -0.5, 0) }, scene)
local chassis = PH.part({ Size = Vector3.new(5, 1, 8), Position = Vector3.new(0, 3, 0) }, scene)
local function mount(body, position, axis, secondary)
	local point = Instance.new("Attachment")
	point.Position, point.Axis, point.SecondaryAxis = position, axis, secondary
	point.Parent = body
	return point
end
for _, x in {-3.1, 3.1} do
	for _, z in {-2.7, 2.7} do
		local position = Vector3.new(x, 1.35, z)
		local carrier = PH.part({ CanCollide = false, Size = Vector3.new(0.5, 0.5, 0.5), Position = position }, scene)
		local wheel = PH.part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 2.6, 2.6), Position = position }, scene)
		local top = mount(chassis, Vector3.new(x, 0, z), Vector3.yAxis, Vector3.zAxis)
		local bottom = mount(carrier, Vector3.zero, Vector3.yAxis, Vector3.zAxis)
		local slide = Instance.new("PrismaticConstraint")
		slide.Attachment0 = mount(chassis, Vector3.new(x, -1.65, z), Vector3.yAxis, Vector3.zAxis)
		slide.Attachment1 = bottom
		slide.LimitsEnabled, slide.LowerLimit, slide.UpperLimit = true, -0.7, 0.7
		slide.Parent = carrier
		local spring = Instance.new("SpringConstraint")
		spring.Attachment0, spring.Attachment1 = top, bottom
		spring.FreeLength, spring.Stiffness, spring.Damping = 2, 5500, 220
		spring.Parent = carrier
		local axle = Instance.new("HingeConstraint")
		axle.Attachment0 = mount(carrier, Vector3.zero, Vector3.xAxis, Vector3.yAxis)
		axle.Attachment1 = mount(wheel, Vector3.zero, Vector3.xAxis, Vector3.yAxis)
		axle.ActuatorType = Enum.ActuatorType.Motor
		axle.AngularVelocity, axle.MotorMaxTorque = 12, 20000
		axle.Parent = wheel
	end
end
PH.trace(chassis, "chassis")
PH.run(180)
