-- physics: frames=120 context=server tags=contact,perf studio-version=0.747
local floor = PH.part({ Name = "Floor", Anchored = true, Size = Vector3.new(80, 2, 80), Position = Vector3.new(0, -1, 0) })
local ball = PH.part({ Name = "Ball", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), Position = Vector3.new(0, 16, 0) })
PH.trace(ball)
PH.watch(ball.Touched, "touch", function(part) return part.Name end)
PH.watch(ball.TouchEnded, "leave", function(part) return part.Name end)
PH.run()
