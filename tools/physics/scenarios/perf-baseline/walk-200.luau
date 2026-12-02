-- physics: frames=180 context=server tags=perf,humanoids perf chaotic studio-version=0.747

local scene = Instance.new("Folder")
scene.Parent = workspace

PH.part({ Anchored = true, Size = Vector3.new(384, 1, 384), Position = Vector3.new(0, -0.5, 0) }, scene)
for i = 0, 199 do
	local rig = Instance.new("Model")
	local origin = Vector3.new((i % 16 - 8) * 6, 3.05, (math.floor(i / 16) - 6) * 6)
	local function limb(name, size, offset, collides)
		return PH.part({ Name = name, Size = size, Position = origin + offset, CanCollide = collides }, rig)
	end
	local function joint(name, a, b, pivot)
		local motor = Instance.new("Motor6D")
		motor.Name, motor.Part0, motor.Part1 = name, a, b
		motor.C0 = CFrame.new(origin + pivot - a.Position)
		motor.C1 = CFrame.new(origin + pivot - b.Position)
		motor.Parent = a
	end
	local root = limb("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, false)
	local torso = limb("Torso", Vector3.new(2, 2, 1), Vector3.zero, true)
	joint("RootJoint", root, torso, Vector3.zero)
	local head = limb("Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), true)
	joint("Neck", torso, head, Vector3.yAxis)
	for _, side in {-1, 1} do
		local prefix = if side < 0 then "Left" else "Right"
		local arm = limb(prefix .. " Arm", Vector3.new(1, 2, 1), Vector3.new(side * 1.5, 0, 0), false)
		local leg = limb(prefix .. " Leg", Vector3.new(1, 2, 1), Vector3.new(side * 0.5, -2, 0), false)
		joint(prefix .. " Shoulder", torso, arm, Vector3.new(side, 0.5, 0))
		joint(prefix .. " Hip", torso, leg, Vector3.new(side * 0.5, -1, 0))
	end
	local walker = Instance.new("Humanoid")
	walker.RigType = Enum.HumanoidRigType.R6
	walker.Parent, rig.PrimaryPart = rig, root
	rig.Parent = scene
	walker:Move(Vector3.xAxis, false)
	if i == 0 then
		PH.trace(root, "first")
		PH.traceHumanoid(walker, "state")
	end
end
PH.run(180)
