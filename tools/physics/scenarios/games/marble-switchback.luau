-- physics: frames=260 context=server tags=ramps,marble,transfer chaotic studio-version=0.747
-- A marble rolls off an upper shelf, reverses on the middle shelf and reaches the catch tray.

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

local function shelf(name, x, y, angle, length)
	return block(name, V(length, 0.55, 5), CF(x, y, 0) * CFrame.Angles(0, 0, math.rad(angle)), true)
end
shelf("Upper", 0, 12, -14, 17)
local middle = shelf("Middle", 2, 6, 14, 21)
block("Turn", V(0.7, 10, 5), CF(12, 9.5, 0), true)
block("Endstop", V(0.7, 10, 5), CF(-14, 4, 0), true)
local tray = block("Tray", V(29, 1, 7), CF(-1, -0.5, 0), true)
local b = ball("Marble", 1.4, V(-7, 15.15, 0))
local middleHit, trayHit = false, false
PH.watch(b.Touched, "surface", function(hit)
	if hit == middle then middleHit = true end
	if hit == tray then trayHit = true end
	return hit.Name
end)
PH.trace(b, "marble")

PH.at(260, function()
	PH.note("middle", if middleHit then 1 else 0)
	PH.note("tray", if trayHit then 1 else 0)
end)
PH.run(260)
