-- physics: frames=240 context=server tags=marble,domino,latch,weight chaotic studio-version=0.747
-- A rolling marble topples a row of tiles. The last tile trips a latch that drops a weight onto a pad.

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

local function fallen(parts)
	local count = 0
	for _, part in parts do
		if math.abs(part.CFrame.UpVector.Y) < 0.6 then count += 1 end
	end
	return count
end

local function sensor(name, size, cf)
	local zone = block(name, size, cf, true)
	zone.CanCollide = false
	return zone
end

block("Floor", V(120, 1, 80), CF(0, -0.5, 0), true)

local tiles = {}
for i = 1, 9 do tiles[i] = block("Tile" .. i, V(0.55, 3.6, 1.6), CF(-2 + i * 1.5, 1.8, 0)) end
local trigger = sensor("Latch", V(0.5, 1.8, 2.2), CF(14, 1.4, 0))
local pad = block("Pad", V(4, 0.6, 4), CF(18, 0.3, 3), true)
local weight = block("Weight", V(2, 2, 2), CF(18, 9, 3), true)
local trip, delivered = false, false
PH.watch(trigger.Touched, "latch", function(other)
	if other == tiles[9] then trip = true weight.Anchored = false end
	return other.Name
end)
PH.watch(pad.Touched, "weight-down", function(other) if other == weight then delivered = true end return other.Name end)
local marble = ball("Marble", 2.5, V(-12, 1.26, 0))
PH.at(12, function()
	marble.AssemblyLinearVelocity = V(24, 0, 0)
	marble.AssemblyAngularVelocity = V(0, 0, -24 / 1.25)
end)
PH.trace(marble, "marble")
PH.trace(tiles[9], "last-tile")
PH.trace(weight, "weight")

PH.at(240, function()
	PH.note("tiles", fallen(tiles))
	PH.note("latch", if trip then 1 else 0)
	PH.note("delivered", if delivered then 1 else 0)
end)
PH.run(240)
