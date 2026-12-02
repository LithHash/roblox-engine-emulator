-- Humanoid.Torso, LeftLeg and RightLeg (deprecated): what they read on R6 and R15 rigs and their variants, and what a write does.
-- One part of each name per rig: which of two parts of a name a client reads depends on the order they came (an open item)
P.sync()
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Spot = 0
local function N(X)
	return if X == nil then "nil" else X.Name .. "/" .. X.ClassName .. (if X.Parent then "@" .. X.Parent.Name else "")
end
local function Limbs(H)
	return `torso {N(H.Torso)} left {N(H.LeftLeg)} right {N(H.RightLeg)} root {N(H.RootPart)}`
end
local function R6(Place)
	return function()
		Spot += 40
		local Base = CFrame.new(300 + Spot, 50, 1200)
		local M = Instance.new("Model")
		M.Name = "Rig"
		local function Part(Name, Size, CF)
			local X = Instance.new("Part") X.Name = Name X.Size = Size X.CFrame = Base * CF X.Anchored = true X.Parent = M
			return X
		end
		local R = Part("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0))
		local T = Part("Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0))
		local Hd = Part("Head", Vector3.new(2, 1, 1), CFrame.new(0, 4.5, 0))
		local LL = Part("Left Leg", Vector3.new(1, 2, 1), CFrame.new(-0.5, 1, 0))
		local RL = Part("Right Leg", Vector3.new(1, 2, 1), CFrame.new(0.5, 1, 0))
		Part("Left Arm", Vector3.new(1, 2, 1), CFrame.new(-1.5, 3, 0))
		local function Joint(Name, A, B) local J = Instance.new("Motor6D") J.Name = Name J.Part0 = A J.Part1 = B J.Parent = A end
		Joint("RootJoint", R, T) Joint("Neck", T, Hd) Joint("Left Hip", T, LL) Joint("Right Hip", T, RL)
		M.PrimaryPart = R
		local H = Instance.new("Humanoid")
		H.RigType = Enum.HumanoidRigType.R6
		H.Parent = M
		M.Parent = Place or workspace
		return H
	end
end
local function Described(R6Rig)
	return function()
		Spot += 40
		local M = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), if R6Rig then Enum.HumanoidRigType.R6 else Enum.HumanoidRigType.R15)
		M.Name = "Rig"
		M:PivotTo(CFrame.new(300 + Spot, 60, 1300))
		M.PrimaryPart.Anchored = true
		M.Parent = workspace
		return M:FindFirstChildOfClass("Humanoid")
	end
end
local function Look(Title, Build, Do)
	local H = Build()
	local Ok, Err = true, nil
	if Do then Ok, Err = pcall(Do, H, H.Parent) end
	print("limbs", Title, Limbs(H), if Ok then "" else P.err(Err))
	if H.Parent and H.Parent ~= workspace then H.Parent:Destroy() else H:Destroy() end
end
local function Loose() return Instance.new("Humanoid") end
local function InWs() local H = Instance.new("Humanoid") H.Parent = workspace return H end
Look("loose", Loose)
Look("rootless", InWs)
Look("r6", R6())
Look("r6 out of the workspace", R6(RS))
Look("r6 no root part", R6(), function(H, M) M.HumanoidRootPart:Destroy() end)
Look("r6 torso renamed", R6(), function(H, M) M.Torso.Name = "Body" end)
Look("r6 rig type r15", R6(), function(H) H.RigType = Enum.HumanoidRigType.R15 end)
Look("r6 rig type r15 with r15 legs", R6(), function(H, M) H.RigType = Enum.HumanoidRigType.R15 local L = Instance.new("Part") L.Name = "LeftUpperLeg" L.Anchored = true L.Parent = M end)
Look("r6 legs renamed", R6(), function(H, M) M["Left Leg"].Name = "LeftLeg" M["Right Leg"].Name = "Leg" end)
Look("r6 hips gone", R6(), function(H, M) M.Torso["Left Hip"]:Destroy() M.Torso["Right Hip"].Name = "Hip" end)
Look("r6 leg a folder", R6(), function(H, M) M["Left Leg"].Name = "Old" local F = Instance.new("Folder") F.Name = "Left Leg" F.Parent = M end)
Look("r6 folder then a leg", R6(), function(H, M) M["Left Leg"].Name = "Old" local F = Instance.new("Folder") F.Name = "Left Leg" F.Parent = M local L = Instance.new("Part") L.Name = "Left Leg" L.Anchored = true L.Parent = M end)
Look("r6 leg nested", R6(), function(H, M) local F = Instance.new("Model") F.Parent = M M["Left Leg"].Parent = F end)
Look("r6 leg a wedge", R6(), function(H, M) M["Right Leg"].Name = "Old" local W = Instance.new("WedgePart") W.Name = "Right Leg" W.Anchored = true W.Parent = M end)
Look("r6 root a folder", R6(), function(H, M) M.HumanoidRootPart.Name = "Old" local F = Instance.new("Folder") F.Name = "HumanoidRootPart" F.Parent = M end)
Look("humanoid in a part", function()
	local Holder = Instance.new("Part") Holder.Anchored = true Holder.Position = Vector3.new(0, 300, 0)
	for _, Name in { "Left Leg", "Torso" } do local X = Instance.new("Part") X.Name = Name X.Anchored = true X.Parent = Holder end
	local H = Instance.new("Humanoid") H.Parent = Holder Holder.Parent = workspace
	return H
end)
Look("r15", Described(false))
Look("r15 rig type r6", Described(false), function(H) H.RigType = Enum.HumanoidRigType.R6 end)
Look("r15 with r6 names", Described(false), function(H, M) for _, Name in { "Left Leg", "Torso" } do local X = Instance.new("Part") X.Name = Name X.Anchored = true X.Parent = M end end)
Look("r15 no root part", Described(false), function(H, M) M.UpperTorso.Anchored = true M.HumanoidRootPart:Destroy() end)
Look("described r6", Described(true))

-- writes: cast as any BasePart property, then kept nowhere and no Changed
local function Write(Title, Build, Name, Value)
	local H = Build()
	local Fired = {}
	H.Changed:Connect(function(Key) if Key ~= "Parent" then table.insert(Fired, Key) end end)
	H:GetPropertyChangedSignal(Name):Connect(function() table.insert(Fired, "signal") end)
	local V = if type(Value) == "function" then Value(H, H.Parent) else Value
	local R = P.try(function() (H :: any)[Name] = V end)
	local Now = Limbs(H)
	task.wait()
	print("write", Title, Name, R, Now, "| fired", table.concat(Fired, ","))
	if H.Parent and H.Parent ~= workspace then H.Parent:Destroy() else H:Destroy() end
end
for _, Name in { "Torso", "LeftLeg", "RightLeg" } do
	Write("loose part", Loose, Name, Instance.new("Part"))
	Write("loose nil", Loose, Name, nil)
	Write("loose folder", Loose, Name, Instance.new("Folder"))
	Write("loose text", Loose, Name, "x")
	Write("loose number", Loose, Name, 5)
	Write("r6 own head", R6(), Name, function(H, M) return M.Head end)
	Write("r6 other part", R6(), Name, Instance.new("Part"))
	Write("r6 nil", R6(), Name, nil)
	Write("r15 own foot", Described(false), Name, function(H, M) return M.LeftFoot end)
end
