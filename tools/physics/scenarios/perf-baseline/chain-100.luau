-- physics: frames=180 context=server tags=perf,hinges perf chaotic studio-version=0.747

local scene = Instance.new("Folder")
scene.Parent = workspace

local previous = PH.part({ Anchored = true, CanCollide = false, Size = Vector3.new(1, 1, 1), Position = Vector3.new(0, 160, 0) }, scene)
for i = 1, 100 do
	local link = PH.part({ CanCollide = false, Size = Vector3.new(1, 0.35, 0.35), Position = Vector3.new(i, 160, 0) }, scene)
	local function pin(body, x)
		local point = Instance.new("Attachment")
		point.Position = Vector3.new(x, 0, 0)
		point.Axis = Vector3.zAxis
		point.SecondaryAxis = Vector3.yAxis
		point.Parent = body
		return point
	end
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = pin(previous, 0.5)
	hinge.Attachment1 = pin(link, -0.5)
	hinge.Parent = link
	previous = link
end
PH.trace(previous, "tip")
PH.run(180)
