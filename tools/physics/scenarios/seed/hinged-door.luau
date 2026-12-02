-- physics: frames=100 context=loopback tags=constraint,hinge studio-version=0.747
--- server
local post = PH.part({ Name = "Post", Anchored = true, CanCollide = false, Position = Vector3.new(0, 8, 0) })
local door = PH.part({ Name = "Door", Size = Vector3.new(6, 8, 0.5), Position = Vector3.new(3, 8, 0) })
local pivot = Instance.new("Attachment")
pivot.Axis = Vector3.yAxis
pivot.Parent = post
local edge = Instance.new("Attachment")
edge.Axis = Vector3.yAxis
edge.Position = Vector3.new(-3, 0, 0)
edge.Parent = door
local hinge = Instance.new("HingeConstraint")
hinge.Attachment0 = pivot
hinge.Attachment1 = edge
hinge.Parent = door
PH.at(5, function() door.AssemblyLinearVelocity = Vector3.new(0, 0, 12) end)
PH.trace(door)
PH.run()

--- client
local door = assert(workspace:WaitForChild("Door", 8), "door did not replicate")
PH.trace(door)
PH.run()
