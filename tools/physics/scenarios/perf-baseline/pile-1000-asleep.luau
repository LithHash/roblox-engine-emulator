-- physics: frames=480 context=server tags=perf,pile perf chaotic studio-version=0.747 perf-from=361

local count = 1000
local side = math.ceil(math.sqrt(count / 2))
local scene = Instance.new("Folder")
scene.Parent = workspace

-- A two-layer drop keeps the large piles on the same floor as the small ones.
local surface = PhysicalProperties.new(0.7, 0.6, 0, 100, 100)
PH.part({
	Anchored = true,
	Size = Vector3.new(128, 1, 128),
	Position = Vector3.new(0, -0.5, 0),
	CustomPhysicalProperties = surface,
}, scene)

for i = 0, count - 1 do
	local layer = math.floor(i / (side * side))
	local x = (i % side - (side - 1) / 2) * 1.9
	local z = (math.floor(i / side) % side - (side - 1) / 2) * 1.9
	local box = PH.part({
		Size = Vector3.new(1.5, 1.5, 1.5),
		Position = Vector3.new(x, 6 + layer * 1.5, z),
		CustomPhysicalProperties = surface,
	}, scene)
	if i == count - 1 then PH.trace(box, "top") end
end

for frame = 361, 480 do
	PH.at(frame, function()
		PH.note("awake", workspace:GetNumAwakeParts())
	end)
end
PH.run(480)
