-- physics: frames=12 context=client tags=flight studio-version=0.747
local cube = PH.part({ Name = "Cube", Size = Vector3.new(2, 2, 2), Position = Vector3.new(0, 40, 0), CanCollide = false })
cube.AssemblyLinearVelocity = Vector3.new(6, 3, 0)
cube.AssemblyAngularVelocity = Vector3.new(0, 6, 0)
PH.trace(cube)
PH.run()
