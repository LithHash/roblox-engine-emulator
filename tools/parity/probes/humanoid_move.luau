-- Humanoid:Move: its arguments, the MoveDirection it leaves (where, the unit, the camera's turn), when that shows and what else sets
-- it. The walk itself is physics: a free rig here only shows MoveDirection, the timings use anchored rigs
P.sync()
local Run = game:GetService("RunService")
local Frame = 0
Run.PreSimulation:Connect(function()
	Frame += 1
end)
local function V3(V)
	return P.f32s(V.X, V.Y, V.Z)
end
local function Wait(Frames)
	for _ = 1, Frames do
		task.wait()
	end
end
local Spot = 0
local function Rig(Anchored)
	Spot += 40
	local M = Instance.new("Model")
	local H = Instance.new("Humanoid")
	H.Parent = M
	local R = Instance.new("Part")
	R.Name, R.Anchored, R.CanCollide, R.Size, R.Position, R.Parent = "HumanoidRootPart", Anchored, false, Vector3.new(2, 2, 1), Vector3.new(1000 + Spot, 50, 1500), M
	if not Anchored then
		local F = Instance.new("Part")
		F.Name, F.Anchored, F.Size, F.Position, F.Parent = "Floor", true, Vector3.new(20, 2, 20), Vector3.new(1000 + Spot, 47, 1500), M
		R.Position = Vector3.new(1000 + Spot, 49, 1500)
	end
	M.Parent = workspace
	return H
end
local Camera = workspace.CurrentCamera
local Unit = Vector3.new(1, 0, 0)

-- arguments: what each call raises, and the MoveDirection a Humanoid in the Workspace has after it
local Args = {
	{ "none", 0 }, { "nil", 1, nil }, { "str", 1, "a" }, { "num", 1, 5 }, { "table", 1, {} }, { "instance", 1, workspace }, { "cframe", 1, CFrame.new(1, 2, 3) },
	{ "vector2", 1, Vector2.one }, { "bool", 1, true }, { "text3", 1, "0,0,-2" }, { "text3 semi", 1, "3;0;4" }, { "text words", 1, "a,b,c" }, { "text2", 1, "1,2" },
	{ "text4", 1, "1,0,0,9" }, { "text spaced", 1, " 3 , 0 , 4 " }, { "vector3int16", 1, Vector3int16.new(1, 0, 0) }, { "unit", 1, Unit }, { "unit nil", 2, Unit, nil },
	{ "unit true", 2, Unit, true }, { "unit false", 2, Unit, false }, { "unit 5", 2, Unit, 5 }, { "unit 0", 2, Unit, 0 }, { "unit x", 2, Unit, "x" },
	{ "unit true text", 2, Unit, "true" }, { "unit TRUE text", 2, Unit, "TRUE" }, { "unit false text", 2, Unit, "false" }, { "unit 1 text", 2, Unit, "1" },
	{ "unit table", 2, Unit, {} }, { "unit vector", 2, Unit, Unit }, { "bad both", 2, "a", {} }, { "nil true", 2, nil, true }, { "unit true extra", 3, Unit, true, "extra" },
	{ "cyclic", 2, Unit, (function() local T = {} T.T = T return T end)() },
}
Camera.CameraType = Enum.CameraType.Scriptable
for _, A in Args do
	local X = Instance.new("Humanoid") :: any
	X.Parent = workspace
	Camera.CFrame = CFrame.Angles(0, math.rad(90), 0)
	local R = P.try(function() return select("#", X:Move(table.unpack(A, 3, 2 + A[2] :: any))) end)
	print("argument", A[1], R, V3(X.MoveDirection))
	X:Destroy()
end
print("self", P.try(function() (Instance.new("Humanoid") :: any).Move(workspace, Unit) end), P.try(function() (Instance.new("Humanoid") :: any):move(Unit) end))
print("write", P.try(function() (Instance.new("Humanoid") :: any).MoveDirection = Unit end))

-- where: a Humanoid outside the DataModel keeps what it has
local RS = game:GetService("ReplicatedStorage")
local function Where(Title, Make)
	local H = Instance.new("Humanoid")
	local Top = Make(H)
	H:Move(Vector3.new(0, 0, -2))
	print("where", Title, V3(H.MoveDirection))
	if Top then Top:Destroy() else H:Destroy() end
end
Where("loose", function() end)
Where("model in nil", function(H) local M = Instance.new("Model") H.Parent = M return M end)
Where("workspace", function(H) H.Parent = workspace end)
Where("model in storage", function(H) local M = Instance.new("Model") H.Parent = M M.Parent = RS return M end)
Where("storage itself", function(H) H.Parent = RS end)
Where("world model in storage", function(H) local W = Instance.new("WorldModel") local M = Instance.new("Model") H.Parent = M M.Parent = W W.Parent = RS return W end)
Where("camera", function(H) local M = Instance.new("Model") H.Parent = M M.Parent = workspace.CurrentCamera return M end)
Where("part in workspace", function(H) local M = Instance.new("Part") M.Anchored = true H.Parent = M M.Parent = workspace return M end)
do
	local H = Instance.new("Humanoid")
	H:Move(Unit)
	H.Parent = workspace
	local In = V3(H.MoveDirection)
	H:Move(Vector3.zAxis)
	H.Parent = nil
	H:Move(Unit)
	print("moved in and out", In, V3(H.MoveDirection))
	H:Destroy()
end

-- the unit: each component held to 1e6, none for a NaN or an infinite one or a squared length of 1e-5 or less
local Values = {
	Vector3.new(1, 0, 0), Vector3.new(2, 0, 0), Vector3.new(0.5, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), Vector3.new(3, 0, 4), Vector3.new(3, 5, 4),
	Vector3.new(0.6, 0.7, 0.8), Vector3.new(0.1, 0.2, 0.3), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -0.999), Vector3.new(0, 0, 0), Vector3.new(-0, 0, 0),
	Vector3.new(0.001, 0, 0), Vector3.new(0.003162, 0, 0), Vector3.new(0.0031623, 0, 0), Vector3.new(0, 0.0031623, 0), Vector3.new(1e-20, 0, 0),
	Vector3.new(0 / 0, 0, 0), Vector3.new(math.huge, 0, 0), Vector3.new(-math.huge, 0, 1), Vector3.new(1e6, 0, 1), Vector3.new(2e6, 0, 1),
	Vector3.new(2e6, 2e6 / 3, 0), Vector3.new(4e6, 4e6 / 3, 0), Vector3.new(1e30, 0.001, 0), Vector3.new(3e38, 1e-20, 0), Vector3.new(15.6015015, 26.5823364, -24.206543),
}
for _, Holder in { { "rootless", function() local H = Instance.new("Humanoid") H.Parent = workspace return H end }, { "anchored", function() return Rig(true) end }, { "free", function() return Rig(false) end } } do
	local H = Holder[2]()
	task.wait()
	for _, Value in Values do
		H:Move(Value)
		print("unit", Holder[1], V3(Value), "->", V3(H.MoveDirection))
	end
	if H.Parent ~= workspace then H.Parent:Destroy() else H:Destroy() end
end
-- (the client's last bit differs in these: a residual, docs/engine.md)
do
	local H = Instance.new("Humanoid")
	H.Parent = workspace
	for _, Value in { Vector3.new(1, 1, 0), Vector3.new(1000, 0, 1) } do
		H:Move(Value)
		print("unit last bit", V3(Value), "->", V3(H.MoveDirection))
	end
	H:Destroy()
end

-- relative to the camera: the look flattened is forward, x goes right, y is dropped
local Cameras = {
	{ "turned", CFrame.new(0, 10, 0) * CFrame.Angles(0, math.rad(90), 0) },
	{ "tilted", CFrame.new(0, 10, 0) * CFrame.Angles(0, math.rad(30), 0) * CFrame.Angles(math.rad(-40), 0, 0) },
	{ "down", CFrame.new(0, 10, 0) * CFrame.Angles(math.rad(-90), 0, 0) },
	{ "up", CFrame.new(0, 10, 0) * CFrame.Angles(math.rad(90), 0, 0) },
	{ "rolled", CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.rad(90)) },
	{ "upside", CFrame.new(0, 10, 0) * CFrame.Angles(0, 0, math.rad(180)) },
	{ "nearly down", CFrame.Angles(math.rad(-89.999), 0, 0) },
	{ "straight down", CFrame.fromMatrix(Vector3.new(0, 10, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1)) },
	{ "lookat down", CFrame.lookAt(Vector3.new(0, 10, 0), Vector3.zero) },
}
local Relative = { Vector3.new(0, 0, -1), Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, -0.5), Vector3.new(0, 0, 0) }
do
	local H = Rig(true)
	task.wait()
	for _, C in Cameras do
		local Line = {}
		for _, Value in Relative do
			Camera.CFrame = C[2]
			H:Move(Value, true)
			table.insert(Line, V3(H.MoveDirection))
		end
		print("relative", C[1], table.concat(Line, " | "))
	end
	local Own = Instance.new("Camera")
	Own.CFrame = CFrame.Angles(0, math.rad(90), 0)
	Own.Parent = workspace
	Camera.CFrame = CFrame.new()
	H:Move(Vector3.new(0, 0, -1), true)
	print("another camera", V3(H.MoveDirection))
	Own:Destroy()
	H.Parent:Destroy()
end

-- when it shows, how long it lasts, what sets it to none
local function Step(Title, Do, Frames)
	local H = Rig(true)
	Wait(3)
	local Log = {}
	local From = Frame
	H.Changed:Connect(function(Key)
		if Key ~= "Parent" then
			local Value = (H :: any)[Key]
			table.insert(Log, `f{Frame - From} {Key}={if typeof(Value) == "Vector3" then V3(Value) else tostring(Value)}`)
		end
	end)
	H.MoveToFinished:Connect(function(Reached)
		table.insert(Log, `f{Frame - From} MoveToFinished {Reached}`)
	end)
	local Now = Do(H, H.RootPart)
	Wait(Frames or 3)
	print("step", Title, "|", Now or "", "|", table.concat(Log, ", "), "|", V3(H.MoveDirection))
	H.Parent:Destroy()
end
Step("move", function(H) H:Move(Unit) return V3(H.MoveDirection) end)
Step("held", function(H) H:Move(Unit) Wait(20) return V3(H.MoveDirection) end)
Step("twice in a frame", function(H) H:Move(Unit) H:Move(Vector3.zAxis) end)
Step("the same twice", function(H) H:Move(Unit) task.wait() H:Move(Unit * 2) end)
Step("and back", function(H) H:Move(Unit) H:Move(Vector3.zero) end)
Step("nan", function(H) H:Move(Unit) task.wait() H:Move(Vector3.new(0 / 0, 0, 0)) end)
Step("dead", function(H) H.Health = 0 Wait(2) H:Move(Unit) end)
Step("then killed", function(H) H:Move(Unit) H.Health = 0 end)
Step("evaluate off", function(H) H.EvaluateStateMachine = false H:Move(Unit) end)
Step("seated", function(H) H.Sit = true Wait(2) H:Move(Unit) end)
Step("walkspeed 0", function(H) H.WalkSpeed = 0 H:Move(Unit) end)
Step("cloned", function(H) H:Move(Unit) local C = H:Clone() local Out = V3(C.MoveDirection) C:Destroy() return Out end)
Step("out and in", function(H) H:Move(Unit) local M = H.Parent M.Parent = nil Wait(2) local Out = V3(H.MoveDirection) M.Parent = workspace return Out end)
Step("moveto", function(H) H:Move(Unit) H:MoveTo(Vector3.new(0, 0, 0)) end)
Step("moveto here", function(H, R) H:Move(Unit) H:MoveTo(R.Position) end)
Step("moveto a part", function(H) H:Move(Unit) H:MoveTo(Vector3.zero, workspace.Terrain) end)
Step("moveto refused", function(H) H:Move(Unit) pcall(function() (H :: any):MoveTo("a") end) end)
Step("moveto outside", function(H) H:Move(Unit) local M = H.Parent M.Parent = nil H:MoveTo(Vector3.zero) M.Parent = workspace end)
Step("moveto then move", function(H, R) H:MoveTo(R.Position + Vector3.new(30, 0, 0)) task.wait() H:Move(Unit) end)
Step("move zero while walking", function(H, R) H:MoveTo(R.Position + Vector3.new(30, 0, 0)) task.wait() H:Move(Vector3.zero) end)
Step("walktopoint", function(H) H:Move(Unit) H.WalkToPoint = Vector3.new(5, 0, 0) end)
Step("walktopoint the same", function(H) H:Move(Unit) H.WalkToPoint = H.WalkToPoint end)
Step("walktopoint refused", function(H) H:Move(Unit) pcall(function() (H :: any).WalkToPoint = 5 end) end)
Step("walktopart", function(H, R) H:Move(Unit) H.WalkToPart = R end)
Step("jump sit health", function(H) H:Move(Unit) H.Jump = true H.Sit = true H.Health = 50 end)
Step("relative camera turned after", function(H)
	Camera.CFrame = CFrame.Angles(0, math.rad(90), 0)
	H:Move(Vector3.new(0, 0, -1), true)
	Camera.CFrame = CFrame.Angles(0, math.rad(180), 0)
end)
print("walktopoint refused message", P.try(function() (Instance.new("Humanoid") :: any).WalkToPoint = 5 end))
