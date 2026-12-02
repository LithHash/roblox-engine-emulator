-- A persistent play session reuses its DataModels. Record the original service children before
-- each take so scenes built with plain Instance.new receive the same cleanup as PH.part.
local function sceneCleanup()
	local roots = { workspace, game:GetService("ReplicatedStorage"), game:GetService("Lighting"),
		game:GetService("Teams"), game:GetService("SoundService") }
	if game:GetService("RunService"):IsServer() then
		table.insert(roots, game:GetService("ServerStorage"))
	end
	local keep = {}
	for _, root in roots do
		for _, child in root:GetChildren() do keep[child] = true end
	end
	local gravity, fallen = workspace.Gravity, workspace.FallenPartsDestroyHeight
	local attributes = workspace:GetAttributes()
	return function()
		for _, root in roots do
			for _, child in root:GetChildren() do
				if not keep[child] then child:Destroy() end
			end
		end
		workspace.Gravity = gravity
		if workspace.FallenPartsDestroyHeight ~= fallen then workspace.FallenPartsDestroyHeight = fallen end
		for key in workspace:GetAttributes() do
			if attributes[key] == nil then workspace:SetAttribute(key, nil) end
		end
		for key, value in attributes do workspace:SetAttribute(key, value) end
	end
end
