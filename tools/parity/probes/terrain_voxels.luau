-- Terrain's voxel reads and writes on a playing client and server (script identity 2): what a written occupancy reads back
-- as, how a voxel's material and occupancy settle, the arrays' shapes, the channels (Shorelines), FillRegion,
-- ReplaceMaterial, CountCells and Clear. Every region is grid-aligned at resolution 4; terrain_voxel_args.luau has the refusals.
local Terrain = workspace.Terrain
Terrain:Clear()

local function Region(X, Y, Z, SX, SY, SZ)
	return Region3.new(Vector3.new(X, Y, Z) * 4, Vector3.new(X + SX, Y + SY, Z + SZ) * 4)
end

-- A [x][y][z] array of the size, each entry Value(x, y, z) (from 1)
local function Grid(SX, SY, SZ, Value)
	local Out = {}
	for X = 1, SX do
		Out[X] = {}
		for Y = 1, SY do
			Out[X][Y] = {}
			for Z = 1, SZ do
				Out[X][Y][Z] = Value(X, Y, Z)
			end
		end
	end
	return Out
end

local function Row(Materials, Occupancies)
	local Parts = {}
	for X = 1, #Materials do
		local M, O = Materials[X], Occupancies[X]
		table.insert(Parts, (if typeof(M) == "EnumItem" then M.Name else tostring(M)) .. "=" .. P.num(O))
	end
	return table.concat(Parts, " ")
end

-- 1. Occupancy ladder: one row of Grass voxels, read back
local Ladder = table.clone({ 0, 1e-9, 0.001, 0.0019, 0.002, 1 / 255, 0.5 / 255, 1.5 / 255, 2.49 / 255, 2.51 / 255, 0.1, 0.25, 0.5, 0.501, 0.75, 0.998, 0.999, 1, 1.5, -0.5, 0 / 0, math.huge, -math.huge })
local Count = #Ladder
Terrain:WriteVoxels(Region(0, 0, 0, Count, 1, 1), 4, Grid(Count, 1, 1, function()
	return Enum.Material.Grass
end), Grid(Count, 1, 1, function(X)
	return Ladder[X]
end))
local Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, Count, 1, 1), 4)
local ReadMaterials, ReadOccupancies = {}, {}
for X = 1, Count do
	ReadMaterials[X] = Materials[X][1][1]
	ReadOccupancies[X] = Occupancies[X][1][1]
end
print("ladder " .. Row(ReadMaterials, ReadOccupancies))
-- every byte, written as its 255th
local Bytes = {}
Terrain:WriteVoxels(Region(0, 2, 0, 256, 1, 1), 4, Grid(256, 1, 1, function()
	return Enum.Material.Rock
end), Grid(256, 1, 1, function(X)
	return (X - 1) / 255
end))
local _, ByteOccupancies = Terrain:ReadVoxels(Region(0, 2, 0, 256, 1, 1), 4)
local Mismatched = 0
for X = 1, 256 do
	if ByteOccupancies[X][1][1] ~= (X - 1) / 255 then
		Mismatched += 1
		if #Bytes < 6 then
			table.insert(Bytes, tostring(X - 1) .. "=" .. P.num(ByteOccupancies[X][1][1]))
		end
	end
end
print("bytes mismatched " .. Mismatched .. " " .. table.concat(Bytes, " "))
Terrain:Clear()

-- 2. How a voxel's material and occupancy settle
local Cases = {
	{ Enum.Material.Air, 1 },
	{ Enum.Material.Air, 0.5 },
	{ Enum.Material.Grass, 0 },
	{ Enum.Material.Water, 1 },
	{ Enum.Material.Water, 0.5 },
	{ Enum.Material.Water, 0 },
	{ Enum.Material.Sand, 1 },
	{ Enum.Material.Pavement, 0.25 },
	{ Enum.Material.CrackedLava, 0.75 },
}
Terrain:WriteVoxels(Region(0, 0, 0, #Cases, 1, 1), 4, Grid(#Cases, 1, 1, function(X)
	return Cases[X][1]
end), Grid(#Cases, 1, 1, function(X)
	return Cases[X][2]
end))
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, #Cases, 1, 1), 4)
ReadMaterials, ReadOccupancies = {}, {}
for X = 1, #Cases do
	ReadMaterials[X] = Materials[X][1][1]
	ReadOccupancies[X] = Occupancies[X][1][1]
end
print("settle " .. Row(ReadMaterials, ReadOccupancies))
print("count settle " .. P.try(function()
	return Terrain:CountCells()
end))
Terrain:Clear()

-- 3. The arrays' shapes and indexing ([x][y][z]), across a chunk's edge (128 studs) and below the origin
local Shape = Region(-2, -1, 30, 3, 2, 4)
Terrain:WriteVoxels(Shape, 4, Grid(3, 2, 4, function(X, Y, Z)
	return if (X + Y + Z) % 2 == 0 then Enum.Material.Slate else Enum.Material.Mud
end), Grid(3, 2, 4, function(X, Y, Z)
	return (X * 16 + Y * 4 + Z) / 64
end))
Materials, Occupancies = Terrain:ReadVoxels(Shape, 4)
print("shape " .. typeof(Materials) .. " " .. typeof(Occupancies) .. " " .. #Materials .. " " .. #Materials[1] .. " " .. #Materials[1][1]
	.. " size " .. tostring(Materials.Size) .. " " .. tostring(Occupancies.Size) .. " same " .. tostring(rawequal(Materials, Occupancies)))
local Cells = {}
for X = 1, 3 do
	for Y = 1, 2 do
		for Z = 1, 4 do
			table.insert(Cells, Materials[X][Y][Z].Name .. "=" .. P.num(Occupancies[X][Y][Z]))
		end
	end
end
print("shape cells " .. table.concat(Cells, " "))
-- the same voxels read through a larger region, offset by one voxel on each axis
local Wide = Region(-3, -2, 29, 5, 4, 6)
Materials, Occupancies = Terrain:ReadVoxels(Wide, 4)
print("wide " .. Materials[2][2][2].Name .. "=" .. P.num(Occupancies[2][2][2]) .. " " .. Materials[1][1][1].Name .. "=" .. P.num(Occupancies[1][1][1])
	.. " " .. Materials[4][3][5].Name .. "=" .. P.num(Occupancies[4][3][5]))
print("count shape " .. Terrain:CountCells())
-- an empty region (no voxels along one axis)
print("empty " .. P.try(function()
	local M, O = Terrain:ReadVoxels(Region(0, 0, 0, 2, 0, 2), 4)
	return #M, tostring(M.Size), #O
end))
Terrain:Clear()

-- 4. Channels (Shorelines): solid and liquid together, and the legacy view of them
local Solid = { Enum.Material.Grass, Enum.Material.Sand, Enum.Material.Air, Enum.Material.Rock, Enum.Material.Air }
local SolidOccupancy = { 0.5, 1, 0, 0.25, 0 }
local Liquid = { 0.5, 0.5, 0.5, 1, 1 }
Terrain:WriteVoxelChannels(Region(0, 0, 0, 5, 1, 1), 4, {
	SolidMaterial = Grid(5, 1, 1, function(X)
		return Solid[X]
	end),
	SolidOccupancy = Grid(5, 1, 1, function(X)
		return SolidOccupancy[X]
	end),
	LiquidOccupancy = Grid(5, 1, 1, function(X)
		return Liquid[X]
	end),
})
local function Channels(Label)
	local Read = Terrain:ReadVoxelChannels(Region(0, 0, 0, 5, 1, 1), 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
	local Parts = {}
	for X = 1, 5 do
		table.insert(Parts, Read.SolidMaterial[X][1][1].Name .. "/" .. P.num(Read.SolidOccupancy[X][1][1]) .. "/" .. P.num(Read.LiquidOccupancy[X][1][1]))
	end
	print(Label .. " " .. table.concat(Parts, " "))
	return Read
end
local Read = Channels("channels")
local Keys = {}
for Key in Read do
	table.insert(Keys, tostring(Key))
end
table.sort(Keys)
print("channel keys " .. table.concat(Keys, ",") .. " size " .. tostring(Read.Size) .. " each " .. tostring(Read.SolidMaterial.Size))
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, 5, 1, 1), 4)
ReadMaterials, ReadOccupancies = {}, {}
for X = 1, 5 do
	ReadMaterials[X] = Materials[X][1][1]
	ReadOccupancies[X] = Occupancies[X][1][1]
end
print("legacy " .. Row(ReadMaterials, ReadOccupancies))
print("count channels " .. Terrain:CountCells())
-- one channel alone: the others keep what the voxels hold
Terrain:WriteVoxelChannels(Region(0, 0, 0, 5, 1, 1), 4, {
	LiquidOccupancy = Grid(5, 1, 1, function()
		return 0.25
	end),
})
Channels("liquid only")
-- a legacy write over solid and liquid voxels
Terrain:WriteVoxels(Region(0, 0, 0, 5, 1, 1), 4, Grid(5, 1, 1, function()
	return Enum.Material.Grass
end), Grid(5, 1, 1, function()
	return 0.5
end))
Channels("legacy over")
print("read one " .. P.try(function()
	local One = Terrain:ReadVoxelChannels(Region(0, 0, 0, 1, 1, 1), 4, { "LiquidOccupancy" })
	return tostring(One.SolidMaterial), P.num(One.LiquidOccupancy[1][1][1])
end))
Terrain:Clear()

-- 5. FillRegion, ReplaceMaterial, CountCells and Clear
Terrain:FillRegion(Region(0, 0, 0, 4, 2, 3), 4, Enum.Material.Rock)
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, 5, 2, 3), 4)
print("fill " .. Materials[1][1][1].Name .. "=" .. P.num(Occupancies[1][1][1]) .. " " .. Materials[5][1][1].Name .. "=" .. P.num(Occupancies[5][1][1]) .. " count " .. Terrain:CountCells())
Terrain:FillRegion(Region(0, 0, 0, 1, 1, 1), 4, Enum.Material.Water)
Terrain:FillRegion(Region(1, 0, 0, 1, 1, 1), 4, Enum.Material.Air)
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, 2, 1, 1), 4)
print("fill water air " .. Materials[1][1][1].Name .. "=" .. P.num(Occupancies[1][1][1]) .. " " .. Materials[2][1][1].Name .. "=" .. P.num(Occupancies[2][1][1]) .. " count " .. Terrain:CountCells())
Terrain:WriteVoxels(Region(3, 0, 0, 1, 1, 1), 4, { { { Enum.Material.Rock } } }, { { { 0.5 } } })
Terrain:ReplaceMaterial(Region(0, 0, 0, 4, 2, 3), 4, Enum.Material.Rock, Enum.Material.Sand)
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, 4, 1, 1), 4)
print("replace " .. Row({ Materials[1][1][1], Materials[2][1][1], Materials[3][1][1], Materials[4][1][1] }, { Occupancies[1][1][1], Occupancies[2][1][1], Occupancies[3][1][1], Occupancies[4][1][1] }))
Terrain:ReplaceMaterial(Region(0, 0, 0, 4, 2, 3), 4, Enum.Material.Air, Enum.Material.Grass)
Terrain:ReplaceMaterial(Region(0, 0, 0, 4, 2, 3), 4, Enum.Material.Water, Enum.Material.Mud)
Materials, Occupancies = Terrain:ReadVoxels(Region(0, 0, 0, 4, 1, 1), 4)
print("replace air water " .. Row({ Materials[1][1][1], Materials[2][1][1], Materials[3][1][1], Materials[4][1][1] }, { Occupancies[1][1][1], Occupancies[2][1][1], Occupancies[3][1][1], Occupancies[4][1][1] }) .. " count " .. Terrain:CountCells())
Terrain:ReplaceMaterial(Region(0, 0, 0, 4, 2, 3), 4, Enum.Material.Sand, Enum.Material.Air)
print("replace to air count " .. Terrain:CountCells())
-- a large fill counts every voxel (CountCells is "approximate" in Roblox's reference)
Terrain:FillRegion(Region(-40, -8, -40, 80, 16, 80), 4, Enum.Material.Grass)
print("count large " .. Terrain:CountCells())
Terrain:Clear()
print("count cleared " .. Terrain:CountCells() .. " " .. P.try(function()
	local M, O = Terrain:ReadVoxels(Region(0, 0, 0, 1, 1, 1), 4)
	return M[1][1][1].Name, P.num(O[1][1][1])
end))
