-- physics: frames=180 context=server tags=gates,gravity,sequence studio-version=0.747
-- Two sliding gates release a token one floor at a time into the collector.

game:GetService("Players").CharacterAutoLoads = false

local V = Vector3.new
local CF = CFrame.new

local function block(name, size, cf, anchored)
	return PH.part({ Name = name, Size = size, CFrame = cf, Anchored = anchored or false })
end

local function ball(name, size, position, anchored)
	return PH.part({
		Name = name, Shape = Enum.PartType.Ball, Size = V(size, size, size),
		Position = position, Anchored = anchored or false,
	})
end

local upper = block("UpperGate", V(6, 0.6, 6), CF(0, 12, 0), true)
local lower = block("LowerGate", V(6, 0.6, 6), CF(0, 6, 0), true)
local collector = block("Collector", V(7, 1, 7), CF(0, -0.5, 0), true)
local token = ball("Token", 1.5, V(0, 13.1, 0))
local stage = 0
PH.watch(token.Touched, "landing", function(p)
	if p == upper and stage == 0 then stage = 1
	elseif p == lower and stage == 1 then stage = 2
	elseif p == collector and stage == 2 then stage = 3 end
	return p.Name
end)
PH.at(30, function() upper.CFrame += V(9, 0, 0) end)
PH.at(85, function() lower.CFrame += V(9, 0, 0) end)
PH.trace(token, "token")

PH.at(180, function()
	PH.note("stages", stage)
	PH.note("rest-y", token.Position.Y)
end)
PH.run(180)
