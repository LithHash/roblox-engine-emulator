-- physics: frames=220 context=server tags=rope,winch,cargo chaotic studio-version=0.747
-- A shortening winch rope raises a basket with a loose block resting on its floor.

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

local function weld(first, second)
	local link = Instance.new("WeldConstraint")
	link.Part0 = first
	link.Part1 = second
	link.Parent = first
end

local overhead = block("Hook", V(1, 1, 1), CF(0, 17, 0), true)
local pan = block("Basket", V(5, 0.6, 5), CF(0, 3, 0))
for _, s in { -1, 1 } do
	weld(pan, block("Rim", V(0.3, 2, 5), CF(s * 2.4, 4.1, 0)))
	weld(pan, block("Rim", V(5, 2, 0.3), CF(0, 4.1, s * 2.4)))
end
local rope = joint("RopeConstraint", overhead, pan, overhead.CFrame, CF(0, 5.5, 0))
rope.Length = 11.5
rope.WinchEnabled, rope.WinchForce, rope.WinchSpeed, rope.WinchTarget = true, 100000, 6, 11.5
local cargo = block("Cargo", V(1.8, 1.8, 1.8), CF(0.1, 4.22, 0))
PH.at(24, function() rope.WinchTarget = 4.5 end)
PH.trace(pan, "basket")
PH.trace(cargo, "cargo")
PH.watch(pan.Touched, "basket-touch")

PH.at(220, function()
	PH.note("lift", cargo.Position.Y - 4.22)
	PH.note("in-basket", if (cargo.Position - pan.Position).Magnitude < 3 then 1 else 0)
end)
PH.run(220)
