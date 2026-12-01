-- Touched and TouchEnded of a part physics moves (world/touch.rs): a CanCollide-false cube falling through an anchored slab,
-- which part's events fire first and on which frame (Heartbeats counted from the frame the case's parts were parented), and what
-- keeps a pair from touching or ends it: CanTouch off on either part, a welded pair, two anchored parts, a handler on one side
-- only, a handler connected while the parts already overlap, a part falling past a wall 0.001 and 0.05 studs away, a part taken
-- out of the Workspace or given CanTouch false while it touches, and a fast part through a thin slab. Also whether connecting
-- Touched makes a TouchInterest. Each case stands 40 studs from the last, 500 studs up, so no case reaches another.
P.sync()
local Frames, Counter = P.frames()
local Cases = {}
local Spot = 0
local function Case(Label)
	Spot += 1
	local Model = Instance.new("Model")
	Model.Name = Label
	local Entry = { label = Label, model = Model, at = CFrame.new(1000 + 40 * Spot, 500, 0), events = {}, start = 0 }
	table.insert(Cases, Entry)
	return Entry
end
local function Part(Entry, Name, Anchored, Offset, Size)
	local Made = Instance.new("Part")
	Made.Name = Name
	Made.Anchored = Anchored
	Made.CanCollide = Anchored
	Made.Size = Size or Vector3.new(1, 1, 1)
	Made.CFrame = Entry.at * Offset
	Made.Parent = Entry.model
	return Made
end
local function Listen(Entry, Made)
	Made.Touched:Connect(function(Other)
		table.insert(Entry.events, `{Frames() - Entry.start} {Made.Name} touched {Other.Name}`)
	end)
	Made.TouchEnded:Connect(function(Other)
		table.insert(Entry.events, `{Frames() - Entry.start} {Made.Name} ended {Other.Name}`)
	end)
end
local function Slab(Entry, Height)
	return Part(Entry, "Slab", true, CFrame.new(0, 0, 0), Vector3.new(10, Height or 4, 10))
end
local function Falling(Entry, Above)
	return Part(Entry, "Falling", false, CFrame.new(0, Above or 6, 0))
end

-- 1. a cube falls through a slab, both listening
local Pass = Case("pass")
Listen(Pass, Slab(Pass))
Listen(Pass, Falling(Pass))

-- 2. CanTouch off on the falling cube, then on the slab
local OffFalling = Case("cantouch_falling")
Listen(OffFalling, Slab(OffFalling))
local Cube = Falling(OffFalling)
Cube.CanTouch = false
Listen(OffFalling, Cube)
local OffSlab = Case("cantouch_slab")
local Held = Slab(OffSlab)
Held.CanTouch = false
Listen(OffSlab, Held)
Listen(OffSlab, Falling(OffSlab))

-- 3. two falling cubes welded together, overlapping, listening
local Welded = Case("weld")
local WeldA = Part(Welded, "WeldA", false, CFrame.new(0, 6, 0), Vector3.new(2, 2, 2))
local WeldB = Part(Welded, "WeldB", false, CFrame.new(0.5, 6, 0), Vector3.new(2, 2, 2))
local Weld = Instance.new("WeldConstraint")
Weld.Part0, Weld.Part1 = WeldA, WeldB
Weld.Parent = WeldA
Listen(Welded, WeldA)
Listen(Welded, WeldB)

-- 4. two anchored parts overlapping, listening
local Anchored = Case("anchored")
Listen(Anchored, Part(Anchored, "AnchoredA", true, CFrame.new(0, 0, 0), Vector3.new(2, 2, 2)))
Listen(Anchored, Part(Anchored, "AnchoredB", true, CFrame.new(0.5, 0, 0), Vector3.new(2, 2, 2)))

-- 5. only the slab listens
local SlabOnly = Case("slab_only")
Listen(SlabOnly, Slab(SlabOnly))
Falling(SlabOnly)

-- 6. a handler connected while the cube is inside a tall slab (it enters on the case's first frames, stays for about 30)
local Late = Case("late")
local LateSlab = Slab(Late, 40)
local LateCube = Part(Late, "Falling", false, CFrame.new(0, 19, 0))

-- 7. a cube falling past the side of a tall wall, its face 0.001 and 0.05 studs from the wall's
local function Beside(Gap)
	local Entry = Case(`gap {Gap}`)
	Listen(Entry, Part(Entry, "Wall", true, CFrame.new(0, 0, 0), Vector3.new(2, 40, 2)))
	Listen(Entry, Part(Entry, "Falling", false, CFrame.new(1.5 + Gap, 6, 0)))
end
Beside(0.001)
Beside(0.05)

-- 8. a cube taken out of the Workspace, and one given CanTouch false, inside a tall slab after they touched it
local Removed = Case("removed")
Listen(Removed, Slab(Removed, 40))
local RemovedCube = Part(Removed, "Falling", false, CFrame.new(0, 19, 0))
Listen(Removed, RemovedCube)
local Untouched = Case("cantouch_off")
Listen(Untouched, Slab(Untouched, 40))
local UntouchedCube = Part(Untouched, "Falling", false, CFrame.new(0, 19, 0))
Listen(Untouched, UntouchedCube)

-- 9. a cube thrown down at 400 studs/s through a slab 0.2 studs thin
local Thin = Case("thin")
Listen(Thin, Slab(Thin, 0.2))
local Thrown = Falling(Thin, 30)
Thrown.AssemblyLinearVelocity = Vector3.new(0, -400, 0)
Listen(Thin, Thrown)

local Listened = Instance.new("Part")
Listened.Touched:Connect(function() end)
local Interest = Listened:FindFirstChildWhichIsA("TouchTransmitter")
print("touch interest", if Interest then `{Interest.ClassName} {Interest.Name}` else "none", #Listened:GetChildren())
Listened:Destroy()

for _, Entry in Cases do
	Entry.start = Frames()
	Entry.model.Parent = workspace
end
task.wait(0.1)
Listen(Late, LateSlab)
Listen(Late, LateCube)
RemovedCube.Parent = nil
UntouchedCube.CanTouch = false
task.wait(0.06)
RemovedCube.Parent = Removed.model
task.wait(1.4)
Counter:Disconnect()
for _, Entry in Cases do
	print(Entry.label, #Entry.events)
	for _, Line in Entry.events do
		print(Entry.label, Line)
	end
	Entry.model:Destroy()
end
