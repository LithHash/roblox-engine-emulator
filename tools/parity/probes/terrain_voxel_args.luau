-- What Terrain's voxel methods refuse, and in which order, on a playing client and server (script identity 2): the
-- resolution, the region's alignment and size, the arrays' shapes and values, the channels, a material that is not a
-- terrain material, and the self check. terrain_voxels.luau has what they do.
local Terrain = workspace.Terrain
Terrain:Clear()

local function Region(X, Y, Z, SX, SY, SZ)
	return Region3.new(Vector3.new(X, Y, Z) * 4, Vector3.new(X + SX, Y + SY, Z + SZ) * 4)
end
local function Grid(SX, SY, SZ, Value)
	local Out = {}
	for X = 1, SX do
		Out[X] = {}
		for Y = 1, SY do
			Out[X][Y] = {}
			for Z = 1, SZ do
				Out[X][Y][Z] = Value
			end
		end
	end
	return Out
end
local One = Region(0, 0, 0, 1, 1, 1)
local Grass = Grid(1, 1, 1, Enum.Material.Grass)
local Full = Grid(1, 1, 1, 1)

-- ReadVoxels: the resolution and the region
for _, Case in
	{
		{ "res 4", One, 4 },
		{ "res 2", One, 2 },
		{ "res 8", One, 8 },
		{ "res 4.5", One, 4.5 },
		{ "res string", One, "4" },
		{ "res nil", One, nil },
		{ "res table", One, {} },
		{ "region nil", nil, 4 },
		{ "region part", Instance.new("Part"), 4 },
		{ "region number", 5, 4 },
		{ "unaligned min", Region3.new(Vector3.new(1, 0, 0), Vector3.new(4, 4, 4)), 4 },
		{ "unaligned max", Region3.new(Vector3.new(0, 0, 0), Vector3.new(4, 4, 6)), 4 },
		{ "unaligned 2", Region3.new(Vector3.new(0, 0, 0), Vector3.new(2, 2, 2)), 4 },
		{ "unaligned bad res", Region3.new(Vector3.new(1, 0, 0), Vector3.new(4, 4, 4)), 2 },
		{ "inverted", Region3.new(Vector3.new(8, 8, 8), Vector3.new(0, 0, 0)), 4 },
		{ "limit", Region(0, 0, 0, 256, 64, 256), 4 },
		{ "over limit", Region(0, 0, 0, 256, 64, 257), 4 },
		{ "over limit bad res", Region(0, 0, 0, 256, 64, 257), 2 },
		{ "far", Region(40000, 0, 0, 1, 1, 1), 4 },
	}
do
	print("read " .. Case[1] .. " " .. P.try(function()
		local M, O = Terrain:ReadVoxels(Case[2], Case[3])
		return tostring(M.Size), tostring(O.Size)
	end))
end
print("read extra " .. P.try(function()
	local M = Terrain:ReadVoxels(One, 4, "extra", 1)
	return tostring(M.Size)
end))
print("read self " .. P.try(function()
	return Terrain.ReadVoxels(One, 4)
end) .. " | other " .. P.try(function()
	return Terrain.ReadVoxels(workspace, One, 4)
end))

-- WriteVoxels: the arrays (their shapes and values) and the order of the checks
for _, Case in
	{
		{ "ok", One, 4, Grass, Full },
		{ "bad res", One, 2, Grass, Full },
		{ "materials nil", One, 4, nil, Full },
		{ "occupancy nil", One, 4, Grass, nil },
		{ "both nil", One, 4, nil, nil },
		{ "materials number", One, 4, 5, Full },
		{ "materials flat", One, 4, { Enum.Material.Grass }, Full },
		{ "materials short x", Region(0, 0, 0, 2, 1, 1), 4, Grass, Grid(2, 1, 1, 1) },
		{ "materials long z", One, 4, Grid(1, 1, 2, Enum.Material.Grass), Full },
		{ "occupancy short y", Region(0, 0, 0, 1, 2, 1), 4, Grid(1, 2, 1, Enum.Material.Grass), Full },
		{ "material plastic", One, 4, Grid(1, 1, 1, Enum.Material.Plastic), Full },
		{ "material name", One, 4, Grid(1, 1, 1, "Grass"), Full },
		{ "material number", One, 4, Grid(1, 1, 1, Enum.Material.Grass.Value), Full },
		{ "material nil hole", Region(0, 0, 0, 1, 1, 2), 4, { { { nil, Enum.Material.Grass } } }, Grid(1, 1, 2, 1) },
		{ "material other enum", One, 4, Grid(1, 1, 1, Enum.KeyCode.A), Full },
		{ "occupancy string", One, 4, Grass, Grid(1, 1, 1, "0.5") },
		{ "occupancy bad string", One, 4, Grass, Grid(1, 1, 1, "half") },
		{ "occupancy bool", One, 4, Grass, Grid(1, 1, 1, true) },
		{ "unaligned", Region3.new(Vector3.new(1, 0, 0), Vector3.new(4, 4, 4)), 4, Grass, Full },
		{ "over limit", Region(0, 0, 0, 256, 64, 257), 4, Grass, Full },
	}
do
	print("write " .. Case[1] .. " " .. P.try(function()
		Terrain:WriteVoxels(Case[2], Case[3], Case[4], Case[5])
		local M, O = Terrain:ReadVoxels(One, 4)
		return M[1][1][1].Name, P.num(O[1][1][1])
	end))
	Terrain:Clear()
end
print("write self " .. P.try(function()
	Terrain.WriteVoxels(One, 4, Grass, Full)
end))

-- ReadVoxelChannels and WriteVoxelChannels
for _, Case in
	{
		{ "ok", { "SolidMaterial" } },
		{ "empty", {} },
		{ "unknown", { "Nope" } },
		{ "index", { "SolidMaterialIndex" } },
		{ "repeat", { "SolidOccupancy", "SolidOccupancy" } },
		{ "number", { 1 } },
		{ "nil", nil },
		{ "string", "SolidMaterial" },
	}
do
	print("channels read " .. Case[1] .. " " .. P.try(function()
		local Read = Terrain:ReadVoxelChannels(One, 4, Case[2])
		local Keys = {}
		for Key in Read do
			table.insert(Keys, tostring(Key))
		end
		table.sort(Keys)
		return table.concat(Keys, ",")
	end))
end
for _, Case in
	{
		{ "ok", { SolidMaterial = Grass, SolidOccupancy = Full } },
		{ "empty", {} },
		{ "water solid", { SolidMaterial = Grid(1, 1, 1, Enum.Material.Water), SolidOccupancy = Full } },
		{ "material and index", { SolidMaterial = Grass, SolidMaterialIndex = Grid(1, 1, 1, 0) } },
		{ "unknown key", { Nope = Full } },
		{ "short", { LiquidOccupancy = {} } },
		{ "nil", nil },
		{ "bad res", { SolidMaterial = Grass }, 2 },
	}
do
	print("channels write " .. Case[1] .. " " .. P.try(function()
		Terrain:WriteVoxelChannels(One, Case[3] or 4, Case[2])
		local Read = Terrain:ReadVoxelChannels(One, 4, { "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" })
		return Read.SolidMaterial[1][1][1].Name, P.num(Read.SolidOccupancy[1][1][1]), P.num(Read.LiquidOccupancy[1][1][1])
	end))
	Terrain:Clear()
end

-- FillRegion and ReplaceMaterial take a reflected signature (argument_checks.luau has the casts); their own rules here
for _, Case in
	{
		{ "fill ok", function() Terrain:FillRegion(One, 4, Enum.Material.Grass) end },
		{ "fill bad res", function() Terrain:FillRegion(One, 2, Enum.Material.Grass) end },
		{ "fill unaligned", function() Terrain:FillRegion(Region3.new(Vector3.new(1, 0, 0), Vector3.new(4, 4, 4)), 4, Enum.Material.Grass) end },
		{ "fill plastic", function() Terrain:FillRegion(One, 4, Enum.Material.Plastic) end },
		{ "fill over limit", function() Terrain:FillRegion(Region(0, 0, 0, 256, 64, 257), 4, Enum.Material.Grass) end },
		{ "replace ok", function() Terrain:ReplaceMaterial(One, 4, Enum.Material.Grass, Enum.Material.Sand) end },
		{ "replace plastic source", function() Terrain:ReplaceMaterial(One, 4, Enum.Material.Plastic, Enum.Material.Sand) end },
		{ "replace plastic target", function() Terrain:ReplaceMaterial(One, 4, Enum.Material.Grass, Enum.Material.Plastic) end },
		{ "replace bad res", function() Terrain:ReplaceMaterial(One, 2, Enum.Material.Grass, Enum.Material.Sand) end },
	}
do
	Terrain:WriteVoxels(One, 4, Grass, Full)
	print(Case[1] .. " " .. P.try(function()
		Case[2]()
		local M, O = Terrain:ReadVoxels(One, 4)
		return M[1][1][1].Name, P.num(O[1][1][1])
	end))
	Terrain:Clear()
end
