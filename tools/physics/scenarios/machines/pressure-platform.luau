-- physics: frames=200 context=server tags=spring,prismatic,weight studio-version=0.747
-- Three crates load a guided spring scale. Removing the load lets the platform rebound.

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

local alongY = CFrame.Angles(0, 0, math.pi / 2)

local base = block("Base", V(6, 1, 6), CF(0, 0, 0), true)
local deck = block("Scale", V(5, 0.6, 5), CF(0, 5, 0))
local guide = joint("PrismaticConstraint", base, deck, deck.CFrame * alongY)
guide.LimitsEnabled, guide.LowerLimit, guide.UpperLimit = true, -3, 3
local spring = joint("SpringConstraint", base, deck, base.CFrame, deck.CFrame)
spring.FreeLength, spring.Stiffness, spring.Damping = 6, 3200, 180
local crates = {}
for i = 1, 3 do
	crates[i] = block("Load" .. i, V(2.8, 1.4, 2.8), CF(0, 7 + (i - 1) * 1.5, 0))
	crates[i].CustomPhysicalProperties = PhysicalProperties.new(1.5, 0.5, 0)
end
local loadedY = deck.Position.Y
PH.at(105, function()
	loadedY = deck.Position.Y
	for _, c in crates do c:Destroy() end
end)
PH.trace(deck, "platform")
PH.watch(deck.Touched, "load")

PH.at(200, function()
	PH.note("loaded-y", loadedY)
	PH.note("rebound", deck.Position.Y - loadedY)
end)
PH.run(200)
