-- parity: context=edit capture=studio
-- Where Studio's edit session styles GUI, as a plugin's code sees it (captured by a local plugin in a Studio edit session,
-- script identity 5, by hand: README.md). Each case is a ScreenGui whose frame Root links a sheet (a token from a derived sheet,
-- a tag selector, a pseudo-instance, a rule gated by a StyleQuery with no conditions) styling Root's child A. The cases: the
-- ScreenGui in StarterGui, in CoreGui (the sheet in the gui, or in ReplicatedStorage), the link two frames down in CoreGui (where
-- a story host mounts a story), in ReplicatedStorage and out of the DataModel; then the CoreGui case moved out of the
-- DataModel, into ReplicatedStorage and back.
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
P.sync()

-- (a sentinel in StarterGui, which a client styles: once its rule's new value reads back the pass ran)
local SentinelGui = Instance.new("ScreenGui")
SentinelGui.Name = "StyleEditPlacesSentinel"
local SentinelSheet = Instance.new("StyleSheet")
SentinelSheet.Parent = SentinelGui
local SentinelLink = Instance.new("StyleLink")
SentinelLink.StyleSheet = SentinelSheet
SentinelLink.Parent = SentinelGui
local SentinelRule = Instance.new("StyleRule")
SentinelRule.Selector = "#Sentinel"
SentinelRule.Parent = SentinelSheet
local Sentinel = Instance.new("Frame")
Sentinel.Name = "Sentinel"
Sentinel.Parent = SentinelGui
SentinelGui.Parent = StarterGui
local Tick = 0
local function Settle()
	Tick += 1
	SentinelRule:SetProperty("LayoutOrder", Tick)
	local Steps = 0
	repeat
		RunService.RenderStepped:Wait()
		Steps += 1
	until Sentinel:GetStyled("LayoutOrder") == Tick or Steps > 60
	RunService.RenderStepped:Wait()
	RunService.Heartbeat:Wait()
end

local function Sheet()
	local Base = Instance.new("StyleSheet")
	Base.Name = "Base"
	Base:SetAttribute("Fill", Color3.fromRGB(10, 20, 30))
	local S = Instance.new("StyleSheet")
	S.Name = "Theme"
	local Derive = Instance.new("StyleDerive")
	Derive.StyleSheet = Base
	Derive.Parent = S
	Base.Parent = S
	local Box = Instance.new("StyleRule")
	Box.Selector = ".Box"
	Box:SetProperties({ BackgroundColor3 = "$Fill", Size = UDim2.fromOffset(40, 30) })
	Box.Parent = S
	local Corner = Instance.new("StyleRule")
	Corner.Selector = ".Box::UICorner"
	Corner:SetProperty("CornerRadius", UDim.new(0, 6))
	Corner.Parent = S
	local Gated = Instance.new("StyleRule")
	Gated.Selector = "#Root@Open >> .Box"
	Gated:SetProperty("Rotation", 7)
	Gated.Parent = S
	return S
end

local Cases = {}
local function Case(Label, Container, SheetHome, Depth)
	local Gui = Instance.new("ScreenGui")
	Gui.Name = "StyleEditPlaces"
	local Parent: Instance = Gui
	for Level = 1, Depth do
		local Holder = Instance.new("Frame")
		Holder.Name = "Holder" .. Level
		Holder.Parent = Parent
		Parent = Holder
	end
	local Root = Instance.new("Frame")
	Root.Name = "Root"
	Root.Size = UDim2.fromOffset(300, 100)
	Root.Parent = Parent
	local S = Sheet()
	S.Parent = SheetHome or Root
	local Link = Instance.new("StyleLink")
	Link.StyleSheet = S
	Link.Parent = Root
	local Q = Instance.new("StyleQuery")
	Q.Name = "Open"
	Q.Parent = Root
	local A = Instance.new("Frame")
	A.Name = "A"
	A:AddTag("Box")
	A.Parent = Root
	local Entry = { Label = Label, Gui = Gui, A = A, Q = Q, Signals = 0 }
	A.StyledPropertiesChanged:Connect(function()
		Entry.Signals += 1
	end)
	Gui.Parent = Container
	table.insert(Cases, Entry)
	return Entry
end

local function Show(Entry, Label)
	local A = Entry.A
	local Color = A:GetStyled("BackgroundColor3")
	local Size = A:GetStyled("Size")
	print(Label or Entry.Label,
		string.format("color %d,%d,%d", math.round(Color.R * 255), math.round(Color.G * 255), math.round(Color.B * 255)),
		string.format("size %g,%g,%g,%g", Size.X.Scale, Size.X.Offset, Size.Y.Scale, Size.Y.Offset),
		"corner " .. tostring(P.try(function()
			local Radius = A:GetStyled("CornerRadius", "::UICorner")
			return if Radius then string.format("%g,%g", Radius.Scale, Radius.Offset) else "nil"
		end)),
		"rotation " .. P.num(A:GetStyled("Rotation")),
		"query " .. tostring(Entry.Q.IsActive),
		"signals " .. Entry.Signals)
end

Case("StarterGui", StarterGui, nil, 0)
Case("CoreGui", CoreGui, nil, 0)
local Shared = Instance.new("Folder")
Shared.Name = "StyleEditPlacesSheets"
Shared.Parent = ReplicatedStorage
Case("CoreGui, sheet in ReplicatedStorage", CoreGui, Shared, 0)
local Nested = Case("CoreGui, link two frames down", CoreGui, nil, 2)
Case("ReplicatedStorage", ReplicatedStorage, nil, 0)
Case("out of the DataModel", nil, nil, 0)
Settle()
Settle()
for _, Entry in Cases do
	Show(Entry)
end
Nested.Gui.Parent = nil
Settle()
Show(Nested, "moved out of the DataModel")
Nested.Gui.Parent = ReplicatedStorage
Settle()
Show(Nested, "moved into ReplicatedStorage")
Nested.Gui.Parent = CoreGui
Settle()
Show(Nested, "moved back into CoreGui")
for _, Entry in Cases do
	Entry.Gui:Destroy()
end
Shared:Destroy()
SentinelGui:Destroy()
