-- physics: frames=240 context=server tags=hinge,chain,island perf chaotic studio-version=0.747
-- A chain of 100 hinged links falls from horizontal around its fixed support.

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

local aroundZ = CFrame.Angles(0, -math.pi / 2, 0)

local pin = block("Support", V(0.3, 0.3, 0.3), CF(-50, 105, 0), true)
pin.CanCollide = false
local links, hinges = {}, {}
local prev = pin
for i = 1, 100 do
	local x = -50 + i - 0.5
	local link = block("Link" .. i, V(0.96, 0.32, 0.45), CF(x, 105, 0))
	local hinge = joint("HingeConstraint", prev, link, CF(x - 0.5, 105, 0) * aroundZ)
	links[i], hinges[i], prev = link, hinge, link
end
PH.trace(links[1], "root-link")
PH.trace(links[50], "middle")
PH.trace(links[100], "tip")
PH.watch(links[100].Touched, "tip-touch")

PH.at(240, function()
	local gap = 0
	for _, h in hinges do gap = math.max(gap, (h.Attachment0.WorldPosition - h.Attachment1.WorldPosition).Magnitude) end
	PH.note("tip-drop", 105 - links[100].Position.Y)
	PH.note("max-hinge-gap", gap)
end)
PH.run(240)
