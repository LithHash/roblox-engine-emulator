-- physics: frames=240 context=server tags=contact,kinematic,conveyor studio-version=0.747
workspace.Gravity = 196.2
local material = PhysicalProperties.new(1, 0.5, 0, 1, 1)
for i, kind in { "still", "belt", "translate", "lift", "drop", "wall" } do
	local z = (i - 3) * 14
	local base = PH.part({ Anchored = true, Size = Vector3.new(130, 4, 12), Position = Vector3.new(0, -2, z), CustomPhysicalProperties = material })
	local box = PH.part({ Size = Vector3.new(4, 2, 4), Position = Vector3.new(0, 1, z), CustomPhysicalProperties = material })
	local moving = base
	if kind == "wall" then
		moving = PH.part({ Anchored = true, Size = Vector3.new(2, 8, 10), Position = Vector3.new(-5, 3, z), CustomPhysicalProperties = material })
	end
	PH.trace(moving, "support" .. i)
	PH.trace(box, "box" .. i)
	local start = moving.CFrame
	for frame = 81, 170 do
		PH.at(frame, function()
			local distance = (frame - 80) * 0.2
			if kind == "belt" then
				if frame == 81 then moving.AssemblyLinearVelocity = Vector3.new(12, 0, 0) end
			elseif kind == "translate" or kind == "wall" then
				moving.CFrame = start + Vector3.new(distance, 0, 0)
			elseif kind == "lift" or kind == "drop" then
				moving.CFrame = start + Vector3.new(0, if kind == "lift" then distance else -distance, 0)
			end
		end)
	end
	PH.at(171, function() if kind == "belt" then moving.AssemblyLinearVelocity = Vector3.zero end end)
end
PH.run(240)
