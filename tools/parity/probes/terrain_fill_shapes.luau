-- The voxels Terrain's shape fills write, on a playing client and server (script identity 2): FillBlock, FillBall,
-- FillCylinder and FillWedge, axis-aligned, off the grid and turned. ree does not emulate these fills yet (each reports
-- `missing`); this probe measures what a client writes, read back through ReadVoxels, for the next step.
local Terrain = workspace.Terrain
Terrain:Clear()

-- Every voxel that holds something in the box of voxels [Low, High), as "x,y,z Material occupancy"
local function Dump(Label, Low, High)
	local Region = Region3.new(Low * 4, High * 4)
	local Materials, Occupancies = Terrain:ReadVoxels(Region, 4)
	local Size = Materials.Size
	local Parts = {}
	for X = 1, Size.X do
		for Y = 1, Size.Y do
			for Z = 1, Size.Z do
				local Material = Materials[X][Y][Z]
				if Material ~= Enum.Material.Air then
					table.insert(Parts, string.format("%d,%d,%d %s %s", Low.X + X - 1, Low.Y + Y - 1, Low.Z + Z - 1, Material.Name, P.num(Occupancies[X][Y][Z])))
				end
			end
		end
	end
	print(Label .. " count " .. Terrain:CountCells() .. " | " .. table.concat(Parts, " | "))
	Terrain:Clear()
end

local Low, High = Vector3.new(-4, -4, -4), Vector3.new(5, 5, 5)
for _, Case in
	{
		{ "block cell", function() Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(4, 4, 4), Enum.Material.Grass) end },
		{ "block centred", function() Terrain:FillBlock(CFrame.new(0, 0, 0), Vector3.new(4, 4, 4), Enum.Material.Grass) end },
		{ "block 6", function() Terrain:FillBlock(CFrame.new(1, 1, 1), Vector3.new(6, 6, 6), Enum.Material.Rock) end },
		{ "block thin", function() Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(12, 1, 12), Enum.Material.Sand) end },
		{ "block tiny", function() Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(0.5, 0.5, 0.5), Enum.Material.Sand) end },
		{ "block turned", function() Terrain:FillBlock(CFrame.new(2, 2, 2) * CFrame.Angles(0, math.rad(45), 0), Vector3.new(8, 4, 8), Enum.Material.Slate) end },
		{ "block water", function() Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(8, 8, 8), Enum.Material.Water) end },
		{ "block air", function()
			Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(8, 8, 8), Enum.Material.Grass)
			Terrain:FillBlock(CFrame.new(2, 2, 2), Vector3.new(4, 4, 4), Enum.Material.Air)
		end },
		{ "ball 2", function() Terrain:FillBall(Vector3.new(2, 2, 2), 2, Enum.Material.Grass) end },
		{ "ball 5", function() Terrain:FillBall(Vector3.new(0, 0, 0), 5, Enum.Material.Grass) end },
		{ "ball 7.3", function() Terrain:FillBall(Vector3.new(1.5, -0.5, 3), 7.3, Enum.Material.Mud) end },
		{ "cylinder", function() Terrain:FillCylinder(CFrame.new(2, 2, 2), 8, 5, Enum.Material.Basalt) end },
		{ "cylinder on side", function() Terrain:FillCylinder(CFrame.new(2, 2, 2) * CFrame.Angles(0, 0, math.rad(90)), 8, 3, Enum.Material.Basalt) end },
		{ "wedge", function() Terrain:FillWedge(CFrame.new(2, 2, 2), Vector3.new(8, 8, 8), Enum.Material.Ice) end },
		{ "wedge turned", function() Terrain:FillWedge(CFrame.new(2, 2, 2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(8, 8, 12), Enum.Material.Ice) end },
		{ "region", function() Terrain:FillRegion(Region3.new(Vector3.new(0, 0, 0), Vector3.new(8, 4, 4)), 4, Enum.Material.Snow) end },
	}
do
	local Ok, Error = pcall(Case[2])
	if Ok then
		Dump(Case[1], Low, High)
	else
		print(Case[1] .. " error " .. P.err(Error))
	end
end
