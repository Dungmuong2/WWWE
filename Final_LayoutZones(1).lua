print("Start Final")


if type(setfpscap) == "function" then
	pcall(setfpscap, 99999)
end

if type(setsimulationradius) == "function" then
	pcall(setsimulationradius, math.huge)
end

if type(setfflag) == "function" then
	pcall(setfflag, "S2PhysicsSenderRate", "240")
	pcall(setfflag, "DataSenderRate", "240")
end


-- Library: modified Obsidian with Exora-style Layout Zones
-- (Header / TabBar / PageBar can be docked anywhere or floated outside).
-- Place Obsidian_Library_LayoutZones.lua beside this script so readfile finds it;
-- otherwise host it yourself (e.g. your own GitHub raw URL) and swap the URL below.
local LayoutZonesLoaded = false
if readfile then
	local Ok, Source = pcall(function()
		return readfile("Obsidian_Library_LayoutZones.lua")
	end)
	if Ok and Source and #Source > 0 then
		Library = loadstring(Source)()
		LayoutZonesLoaded = true
	end
end
if not LayoutZonesLoaded then
	Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/deividcomsono/Obsidian/main/Library.lua"))()
end
SaveManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/deividcomsono/Obsidian/main/addons/SaveManager.lua"))()
ThemeManager = loadstring(game:HttpGet("https://raw.githubusercontent.com/deividcomsono/Obsidian/main/addons/ThemeManager.lua"))()


Library.Scheme.BackgroundColor = Color3.fromRGB(14, 14, 17)
Library.Scheme.MainColor = Color3.fromRGB(21, 21, 26)
Library.Scheme.AccentColor = Color3.fromRGB(255, 255, 255)
Library.Scheme.OutlineColor = Color3.fromRGB(34, 34, 42)
Library.Scheme.FontColor = Color3.fromRGB(235, 235, 242)
Library.ForceCheckbox = true
Library.ToggleKeybind = Enum.KeyCode.RightControl


Players = game:GetService("Players")
ReplicatedStorage = game:GetService("ReplicatedStorage")
RunService = game:GetService("RunService")
TextService = game:GetService("TextService")
UserInputService = game:GetService("UserInputService")
GameStats = game:GetService("Stats")
TweenService = game:GetService("TweenService")
GuiService = game:GetService("GuiService")
LocalPlayer = Players.LocalPlayer
Camera = workspace.CurrentCamera
Mouse = LocalPlayer:GetMouse()


IconSize = UDim2.fromOffset(23, 23)
SidebarCompactWidth = 55
TabPadding = 5


TabTransitions = setmetatable({}, {
	__mode = "k"
})
LastSwipeStart = nil

function GetSwipeStart(Tab, PreviousTab, SwipeFrom, Offset)
	local Starts = {
		left = Vector2.new(-Offset, 0),
		right = Vector2.new(Offset, 0),
		top = Vector2.new(0, -Offset),
		bottom = Vector2.new(0, Offset),
	}
	if SwipeFrom == "auto" then
		if PreviousTab and PreviousTab.Button and Tab.Button then
			local CurrentOrder = Tab.Button.LayoutOrder
			local PreviousOrder = PreviousTab.Button.LayoutOrder
			if Tab.IsSubTab then
				return CurrentOrder > PreviousOrder and Starts.right or Starts.left
			end
			return CurrentOrder > PreviousOrder and Starts.top or Starts.bottom
		end
		return Starts.bottom
	end
	return Starts[SwipeFrom] or Starts.bottom
end

Library.PlayTabAnimation = function(self, Tab, Showing, OnComplete, PreviousTab)
	if type(Tab) ~= "table" or not Tab.Container then
		if OnComplete then
			OnComplete()
		end
		return
	end
	local TabContainer = Tab.Container
	local Entry = TabTransitions[TabContainer]
	if not (Library.Animations and Library.Animations.TabSwitch) then
		if Entry then
			for _, Tween in Entry.Tweens do
				Tween:Cancel()
			end
			TabContainer.Parent = Entry.Origin
			Entry.Group:Destroy()
			TabTransitions[TabContainer] = nil
		end
		TabContainer.Visible = Showing
		TabContainer.Position = UDim2.fromScale(0, 0)
		if OnComplete then
			OnComplete()
		end
		return
	end
	if not Showing and not Entry and not TabContainer.Visible then
		if OnComplete then
			OnComplete()
		end
		return
	end
	local Offset = Library.TabSwipeOffset or 26
	local SwipeFrom = string.lower(Library.TabSwipeFrom or "bottom")
	if Showing then
		LastSwipeStart = GetSwipeStart(Tab, PreviousTab or Library.PreviousTab, SwipeFrom, Offset)
	end
	local Group, Origin
	if Entry then
		for _, Tween in Entry.Tweens do
			Tween:Cancel()
		end
		Group, Origin = Entry.Group, Entry.Origin
	else
		Origin = TabContainer.Parent
		Group = Instance.new("CanvasGroup")
		Group.BackgroundTransparency = 1
		Group.BorderSizePixel = 0
		Group.Size = UDim2.fromScale(1, 1)
		Group.ZIndex = TabContainer.ZIndex
		Group.GroupTransparency = Showing and 1 or 0
		Group.Parent = Origin
		TabContainer.Parent = Group
		if Showing then
			TabContainer.Position = UDim2.fromOffset(LastSwipeStart.X, LastSwipeStart.Y)
		else
			TabContainer.Position = UDim2.fromScale(0, 0)
		end
	end
	Group.ZIndex = TabContainer.ZIndex + (Showing and 1 or 0)
	if Showing then
		TabContainer.Visible = true
	end
	local NewEntry = {
		Group = Group,
		Origin = Origin,
		Tweens = {},
	}
	TabTransitions[TabContainer] = NewEntry
	function Run()
		if TabTransitions[TabContainer] ~= NewEntry then
			return
		end
		local Start = LastSwipeStart or GetSwipeStart(Tab, nil, SwipeFrom, Offset)
		local Info = Library.TabTransitionInfo or TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local FadeTween = TweenService:Create(Group, Info, {
			GroupTransparency = Showing and 0 or 1,
		})
		local MoveTween = TweenService:Create(TabContainer, Info, {
			Position = Showing and UDim2.fromScale(0, 0) or UDim2.fromOffset(-Start.X, -Start.Y),
		})
		NewEntry.Tweens = {
			FadeTween,
			MoveTween
		}
		FadeTween.Completed:Connect(function(State)
			if State == Enum.PlaybackState.Cancelled or TabTransitions[TabContainer] ~= NewEntry then
				return
			end
			TabTransitions[TabContainer] = nil
			TabContainer.Parent = Origin
			TabContainer.Position = UDim2.fromScale(0, 0)
			TabContainer.Visible = Showing
			Group:Destroy()
			if OnComplete then
				OnComplete()
			end
		end)
		FadeTween:Play()
		MoveTween:Play()
	end
	if not Showing and SwipeFrom == "auto" then
		task.defer(Run)
	else
		Run()
	end
end


Window = Library:CreateWindow({
	Title = "Final",
	Footer = "Final",
	Font = Enum.Font.GothamMedium,
	Icon = "flame",
	IconSize = IconSize,
	NotifySide = "Right",
	CornerRadius = 12.5,
	Resizable = true,
	ShowCustomCursor = true,
	GlobalSearch = true,
	Size = UDim2.fromOffset(720, 720),
	EnableSidebarResize = true,
	DisableCompactingSnap = true,
	CompactWidthActivation = SidebarCompactWidth,
	MinSidebarWidth = SidebarCompactWidth,
	SidebarCompactWidth = SidebarCompactWidth,
	Animations = {
		ToggleWindow = true,
		TabSwitch = true,
		Groupbox = true,
		Dropdown = true,
		KeyPicker = true
	},
	TabButtonsStyle = {
		Padding = TabPadding,
		CornerRadius = 10,
		Indicator = true,
		IndicatorWidth = 5,
		IndicatorHeight = 15,
	},
	TabTransitionTime = 0.25,
	TabSwipeOffset = 20,
	TabSwipeFrom = "auto",
	-- Exora-style layout zones: drag the title / a tab / a sub-tab to move its bar
	EnableLayoutZones = true,
	OnLayout = nil
})


OriginalSetSidebarWidth = Window.SetSidebarWidth

Window.SetSidebarWidth = function(self, Width)
	return OriginalSetSidebarWidth(self, math.max(Width, SidebarCompactWidth))
end

Window:SetCompact(true)


Tabs = {
	Final = Window:AddTab("Home", "house", "Main Dashboard"),
	User = Window:AddTab("User", "user", "Player Settings"),
	Grab = Window:AddTab("Grab & Line", "line-squiggle", "Grab Settings"),
	Combat = Window:AddTab("Combat", "swords", "Combat Settings"),
	Visual = Window:AddTab("Visual", "eye", "Visual Settings"),
	Toy = Window:AddTab("Toys", "shapes", "Toy Settings"),
	Fun = Window:AddTab("Fun", "balloon", "Fun Features"),
	Server = Window:AddTab("Server", "server", "Server Settings"),
	Map = Window:AddTab("Map", "map", "Map Settings"),
	Keybinds = Window:AddTab("Keybinds", "keyboard", "Keybind Settings"),
	Settings = Window:AddTab("Settings", "settings", "Menu Settings"),
	Credit = Window:AddTab("Credit","circle-letter-c","project References")
}


TabIconX = (SidebarCompactWidth - TabPadding * 2 - IconSize.X.Offset) / 2

for _, Entry in Library.TabButtons do
	local Icon = Entry.Icon
	local Label = Entry.Label
	local Padding = Entry.Padding
	if Icon and Label and Padding then
		function ApplyTabIcon()
			-- In horizontal tab bar zones (docked to top / bottom) the library
			-- lays the buttons out itself: icon + label side by side, so text
			-- stays natural after compact mode is turned off
			if Window.GetTabBarOrientation and Window:GetTabBarOrientation() ~= "Vertical" then
				return
			end

			local PadLeft = Padding.PaddingLeft.Offset
			local IconX = TabIconX - PadLeft
			local LabelX = IconX + IconSize.X.Offset + 6
			Icon.Size = IconSize
			Icon.AnchorPoint = Vector2.new(0, 0.5)
			Icon.Position = UDim2.new(0, IconX, 0.5, 0)
			Label.Position = UDim2.fromOffset(LabelX, 0)
			Label.Size = UDim2.new(1, -LabelX, 1, 0)
		end
		ApplyTabIcon()
		Padding:GetPropertyChangedSignal("PaddingLeft"):Connect(ApplyTabIcon)
	end
end


TabHighlightCornerRadius = 10
TabIndicatorWidth = 5
TabIndicatorHeight = 15

TabsFrame = Tabs.Final.Button.Parent

TabHighlightWrapper = Instance.new("Frame")
TabHighlightWrapper.BackgroundTransparency = 1
TabHighlightWrapper.BorderSizePixel = 0
TabHighlightWrapper.Size = UDim2.fromOffset(0, 0)
TabHighlightWrapper.LayoutOrder = -1000
TabHighlightWrapper.ZIndex = 0
TabHighlightWrapper.Parent = TabsFrame

TabHighlight = Instance.new("Frame")
TabHighlight.BorderSizePixel = 0
TabHighlight.BackgroundColor3 = Library.Scheme.MainColor
TabHighlight.Visible = false
TabHighlight.Parent = TabHighlightWrapper
Library:AddToRegistry(TabHighlight, {
	BackgroundColor3 = "MainColor"
})

TabHighlightCorner = Instance.new("UICorner")
TabHighlightCorner.CornerRadius = UDim.new(0, TabHighlightCornerRadius)
TabHighlightCorner.Parent = TabHighlight

TabIndicator = Instance.new("Frame")
TabIndicator.BorderSizePixel = 0
TabIndicator.AnchorPoint = Vector2.new(1, 0.5)
TabIndicator.Size = UDim2.fromOffset(TabIndicatorWidth, TabIndicatorHeight)
TabIndicator.BackgroundColor3 = Library.Scheme.AccentColor
TabIndicator.Visible = false
TabIndicator.Parent = TabHighlightWrapper
Library:AddToRegistry(TabIndicator, {
	BackgroundColor3 = "AccentColor"
})

TabIndicatorCorner = Instance.new("UICorner")
TabIndicatorCorner.CornerRadius = UDim.new(1, 0)
TabIndicatorCorner.Parent = TabIndicator

function LockTransparency(Object)
	Object.BackgroundTransparency = 1
	Object:GetPropertyChangedSignal("BackgroundTransparency"):Connect(function()
		if Object.BackgroundTransparency ~= 1 then
			Object.BackgroundTransparency = 1
		end
	end)
end

for _, Tab in Tabs do
	local Button = Tab.Button
	LockTransparency(Button)
	for _, Child in Button:GetChildren() do
		if Child:IsA("Frame") and Child.AnchorPoint == Vector2.new(1, 0.5) then
			LockTransparency(Child)
		end
	end
end

TabHighlightY = nil
TabHighlightFrom = 0
TabHighlightTo = 0
TabHighlightStart = 0

Library:GiveSignal(RunService.RenderStepped:Connect(function(DeltaTime)
	local Button = Library.ActiveTab and Library.ActiveTab.Button
	if not Button or not Button.Parent or not Button.Visible or not Window.MainFrame.Visible then
		TabHighlight.Visible = false
		TabIndicator.Visible = false
		return
	end
	local Scale = Library.DPIScale
	local Position = (Button.AbsolutePosition - TabHighlightWrapper.AbsolutePosition) / Scale
	local Size = Button.AbsoluteSize / Scale
	
	local Info = Library.TabTransitionInfo
	if not TabHighlightY then
		TabHighlightY = Position.Y
		TabHighlightFrom = Position.Y
		TabHighlightTo = Position.Y
	end
	if math.abs(Position.Y - TabHighlightTo) > 0.5 then
		TabHighlightFrom = TabHighlightY
		TabHighlightTo = Position.Y
		TabHighlightStart = os.clock()
	end
	local Alpha = Info.Time > 0 and math.clamp((os.clock() - TabHighlightStart) / Info.Time, 0, 1) or 1
	local Eased = TweenService:GetValue(Alpha, Info.EasingStyle, Info.EasingDirection)
	TabHighlightY = TabHighlightFrom + (TabHighlightTo - TabHighlightFrom) * Eased
	if Alpha >= 1 then
		TabHighlightY = Position.Y
		TabHighlightTo = Position.Y
	end
	TabHighlight.Position = UDim2.fromOffset(Position.X, TabHighlightY)
	TabHighlight.Size = UDim2.fromOffset(Size.X, Size.Y)
	TabIndicator.Position = UDim2.fromOffset(Position.X - 2, TabHighlightY + Size.Y / 2)
	TabHighlight.Visible = true
	TabIndicator.Visible = true
end))


scriptState = scriptState or {}
scriptFunctions = scriptFunctions or {}

scriptState.homeGreen = "rgb(100,210,120)"
scriptState.homeGrey = "rgb(196, 196, 196)"
scriptState.homeWhite = "rgb(240,240,246)"
scriptState.homeRed = "rgb(220,60,60)"
scriptState.homeYellow = "rgb(240,200,80)"
scriptState.sessionStart = tick()

function scriptFunctions.bannerBrand()
	return '<font weight="bold" color="' .. scriptState.homeWhite .. '">Final</font>'
end

function scriptFunctions.bannerSlogan()
	return '<font color="' .. scriptState.homeGrey .. '">Simple and Best</font>'
end

function scriptFunctions.bannerGreeting()
	local hour = tonumber(os.date("%H"))
	local greeting = hour < 5 and "Good Night" or hour < 12 and "Good Morning" or hour < 18 and "Good Afternoon" or "Good Evening"
	return '<font color="' .. scriptState.homeGrey .. '">' .. greeting .. ',</font> <font color="' .. scriptState.homeWhite .. '">' .. LocalPlayer.DisplayName .. "</font>"
end

function scriptFunctions.bannerGrey(text)
	return '<font color="' .. scriptState.homeGrey .. '">' .. text .. "</font>"
end

function scriptFunctions.bannerDate()
	return "  ·  " .. os.date("%a, %d %b")
end

function scriptFunctions.bannerLabel(parent, text, size, order)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.RichText = true
	label.Text = text
	label.TextSize = size
	label.TextColor3 = Library.Scheme.FontColor
	label.FontFace = Library.Scheme.Font
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.LayoutOrder = order
	label.Parent = parent
	Library:AddToRegistry(label, {
		FontFace = "Font",
		TextColor3 = "FontColor"
	})
	return label
end

Tabs.Final:UpdateWarningBox({
	IsNormal = true,
	LockSize = false,
	Visible = true,
	Title = "",
	Text = "",
})

bannerHolder = Tabs.Final.Container:FindFirstChildOfClass("Frame")
bannerBox = bannerHolder and bannerHolder:FindFirstChildOfClass("Frame")
bannerScroll = bannerBox and bannerBox:FindFirstChildOfClass("ScrollingFrame")

if bannerBox then
	local BANNER_HEIGHT = 58
	local SIDE_PADDING = 14
	local LEFT_RESERVE = 150
	local TEXT_INDENT = 10
	local ICON_SIZE = 28

	local brandFont = Font.new(Library.Scheme.Font.Family, Enum.FontWeight.Bold)
	local brandWidth = Library:GetTextBounds("Final", brandFont, 18) + 4
	local brandFull = brandWidth + TEXT_INDENT

	if bannerScroll then
		bannerScroll.Visible = false
	end

	local content = Instance.new("Frame")
	content.Name = "BannerContent"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.Size = UDim2.fromScale(1, 1)
	content.Parent = bannerBox

	local left = Instance.new("Frame")
	left.Name = "BannerLeft"
	left.BackgroundTransparency = 1
	left.BorderSizePixel = 0
	left.AnchorPoint = Vector2.new(0.5, 0.5)
	left.Position = UDim2.fromScale(0.5, 0.5)
	left.AutomaticSize = Enum.AutomaticSize.XY
	left.Size = UDim2.fromOffset(0, 0)
	left.Parent = content

	local leftLayout = Instance.new("UIListLayout")
	leftLayout.FillDirection = Enum.FillDirection.Horizontal
	leftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	leftLayout.Padding = UDim.new(0, 0)
	leftLayout.Parent = left

	local iconHolder = Instance.new("Frame")
	iconHolder.Name = "BannerIconHolder"
	iconHolder.BackgroundTransparency = 1
	iconHolder.BorderSizePixel = 0
	iconHolder.LayoutOrder = 1
	iconHolder.Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE)
	iconHolder.Parent = left

	local icon
	local iconScale
	local flame = Library:GetCustomIcon("flame")
	if flame then
		icon = Library:CreateIcon(flame, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			ImageColor3 = Color3.fromRGB(255, 255, 255),
			Parent = iconHolder,
		})
		iconScale = Instance.new("UIScale")
		iconScale.Parent = icon
	end

	local brand = Instance.new("Frame")
	brand.Name = "BannerBrand"
	brand.BackgroundTransparency = 1
	brand.BorderSizePixel = 0
	brand.LayoutOrder = 2
	brand.Size = UDim2.fromOffset(0, 36)
	brand.Parent = left

	local finalClip = Instance.new("Frame")
	finalClip.Name = "BannerFinalClip"
	finalClip.BackgroundTransparency = 1
	finalClip.BorderSizePixel = 0
	finalClip.ClipsDescendants = true
	finalClip.Position = UDim2.fromOffset(0, 7)
	finalClip.Size = UDim2.new(1, 0, 0, 21)
	finalClip.Parent = brand

	local brandLabel = scriptFunctions.bannerLabel(finalClip, scriptFunctions.bannerBrand(), 18, 1)
	brandLabel.Size = UDim2.fromOffset(brandWidth, 21)

	local sloganLabel = scriptFunctions.bannerLabel(brand, scriptFunctions.bannerSlogan(), 12, 2)
	sloganLabel.Size = UDim2.fromOffset(150, 15)

	local right = Instance.new("Frame")
	right.Name = "BannerRight"
	right.BackgroundTransparency = 1
	right.BorderSizePixel = 0
	right.AnchorPoint = Vector2.new(1, 0.5)
	right.Position = UDim2.new(1, -SIDE_PADDING, 0.5, 0)
	right.Size = UDim2.new(1, -(SIDE_PADDING * 2 + LEFT_RESERVE), 0, 33)
	right.Parent = content

	local rightLayout = Instance.new("UIListLayout")
	rightLayout.FillDirection = Enum.FillDirection.Vertical
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = right

	local greetingLabel = scriptFunctions.bannerLabel(right, scriptFunctions.bannerGreeting(), 14, 1)
	greetingLabel.Size = UDim2.new(1, 0, 0, 18)
	greetingLabel.TextXAlignment = Enum.TextXAlignment.Right
	greetingLabel.TextTruncate = Enum.TextTruncate.AtEnd

	
	local clockRow = Instance.new("Frame")
	clockRow.Name = "BannerClockRow"
	clockRow.BackgroundTransparency = 1
	clockRow.BorderSizePixel = 0
	clockRow.ClipsDescendants = true
	clockRow.LayoutOrder = 2
	clockRow.Size = UDim2.new(1, 0, 0, 15)
	clockRow.Parent = right

	local clockLayout = Instance.new("UIListLayout")
	clockLayout.FillDirection = Enum.FillDirection.Horizontal
	clockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	clockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	clockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	clockLayout.Parent = clockRow

	local clockSlots = {}
	local clockLabels = {}
	local timeText = os.date("%H:%M:%S")

	for index = 1, #timeText do
		local char = timeText:sub(index, index)

		local slot = Instance.new("Frame")
		slot.Name = "BannerClockSlot"
		slot.BackgroundTransparency = 1
		slot.BorderSizePixel = 0
		slot.LayoutOrder = index
		slot.Size = UDim2.fromOffset(0, 15)
		slot.Parent = clockRow

		
		
		local clip = Instance.new("Frame")
		clip.Name = "BannerClockClip"
		clip.BackgroundTransparency = 1
		clip.BorderSizePixel = 0
		clip.ClipsDescendants = true
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromScale(0.5, 0.5)
		clip.Size = UDim2.new(1, 12, 1, 0)
		clip.Parent = slot

		local label = scriptFunctions.bannerLabel(clip, scriptFunctions.bannerGrey(char), 12, 1)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center

		clockSlots[index] = {
			Slot = slot,
			Clip = clip,
			Label = label,
			Char = char
		}
		table.insert(clockLabels, label)
	end

	
	
	

	local boundsParams = Instance.new("GetTextBoundsParams")
	boundsParams.RichText = false
	boundsParams.Size = 12
	boundsParams.Width = 1000

	function measureChar(char)
		boundsParams.Text = char
		boundsParams.Font = clockSlots[1].Label.FontFace
		ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, boundsParams)
		return ok and bounds.X or 0
	end

	function updateClockWidths()
		local digitWidth = 0
		for digit = 0, 9 do
			digitWidth = math.max(digitWidth, measureChar(tostring(digit)))
		end
		local colonWidth = measureChar(":")
		if digitWidth <= 0 or colonWidth <= 0 then
			return
		end

		digitWidth = math.ceil(digitWidth)
		colonWidth = math.ceil(colonWidth)
		for _, data in clockSlots do
			local width = data.Char == ":" and colonWidth or digitWidth
			if data.Slot.Size.X.Offset ~= width then
				data.Slot.Size = UDim2.fromOffset(width, 15)
			end
		end
	end

	task.spawn(function()
		while not Library.Unloaded do
			updateClockWidths()
			task.wait(0.25)
		end
	end)

	local dateText = scriptFunctions.bannerDate()
	local dateLabel = scriptFunctions.bannerLabel(clockRow, scriptFunctions.bannerGrey(dateText), 12, 100)
	dateLabel.AutomaticSize = Enum.AutomaticSize.X
	dateLabel.Size = UDim2.new(0, 0, 1, 0)
	table.insert(clockLabels, dateLabel)

	
	local rightHome = UDim2.new(1, -SIDE_PADDING, 0.5, 0)
	local rightStart = UDim2.new(1, -SIDE_PADDING + 20, 0.5, 0)
	local sloganHome = UDim2.fromOffset(TEXT_INDENT, 21)
	local sloganStart = UDim2.fromOffset(TEXT_INDENT, 26)
	local labelHome = UDim2.fromOffset(TEXT_INDENT, 0)
	
	
	local labelStart = UDim2.fromOffset(TEXT_INDENT - 8, 0)

	local bannerToken = 0
	local activeTweens = {}
	local clockLive = false

	function bannerTween(object, info, properties)
		local tween = TweenService:Create(object, info, properties)
		table.insert(activeTweens, tween)
		tween:Play()
		return tween
	end

	
	
	function setIconTransparency(transparency)
		if not icon then
			return
		end

		if icon:IsA("TextLabel") or icon:IsA("TextButton") then
			icon.TextTransparency = transparency
		else
			icon.ImageTransparency = transparency
		end
	end

	function tweenIconTransparency(info, transparency)
		if not icon then
			return
		end

		local property = (icon:IsA("TextLabel") or icon:IsA("TextButton")) and "TextTransparency" or "ImageTransparency"
		bannerTween(icon, info, {
			[property] = transparency
		})
	end

	
	function rollSlot(data, char)
		local ghost = data.Label:Clone()
		ghost.Name = "BannerClockGhost"
		ghost.Parent = data.Clip

		data.Char = char
		data.Label.Text = scriptFunctions.bannerGrey(char)
		data.Label.Position = UDim2.new(0.5, 0, 0.5, 9)
		data.Label.TextTransparency = 1

		local info = TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		TweenService:Create(ghost, info, {
			Position = UDim2.new(0.5, 0, 0.5, -9),
			TextTransparency = 1
		}):Play()
		TweenService:Create(data.Label, info, {
			Position = UDim2.fromScale(0.5, 0.5),
			TextTransparency = 0
		}):Play()

		task.delay(0.35, function()
			ghost:Destroy()
		end)
	end

	function setClockInstant()
		local current = os.date("%H:%M:%S")
		for index, data in clockSlots do
			local char = current:sub(index, index)
			data.Char = char
			data.Label.Text = scriptFunctions.bannerGrey(char)
		end

		dateText = scriptFunctions.bannerDate()
		dateLabel.Text = scriptFunctions.bannerGrey(dateText)
	end

	function resetBanner()
		clockLive = false

		for _, tween in activeTweens do
			tween:Cancel()
		end
		table.clear(activeTweens)

		for _, data in clockSlots do
			for _, child in data.Clip:GetChildren() do
				if child.Name == "BannerClockGhost" then
					child:Destroy()
				end
			end
		end

		setIconTransparency(1)
		if iconScale then
			iconScale.Scale = 0.86
		end
		left.AnchorPoint = Vector2.new(0.5, 0.5)
		left.Position = UDim2.fromScale(0.5, 0.5)
		brand.Size = UDim2.fromOffset(0, 36)
		finalClip.Position = UDim2.fromOffset(0, 7)
		brandLabel.Position = labelStart
		brandLabel.TextTransparency = 1
		sloganLabel.Position = sloganStart
		sloganLabel.TextTransparency = 1
		right.Position = rightStart
		greetingLabel.TextTransparency = 1
		for _, label in clockLabels do
			label.Position = label == dateLabel and UDim2.fromOffset(0, 0) or UDim2.fromScale(0.5, 0.5)
			label.TextTransparency = 1
		end
	end

	function playBanner()
		bannerToken += 1
		local token = bannerToken
		resetBanner()

		greetingLabel.Text = scriptFunctions.bannerGreeting()
		setClockInstant()

		task.spawn(function()
			function alive()
				return token == bannerToken and not Library.Unloaded
			end

			if iconScale then
				bannerTween(iconScale, TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Scale = 1
				})
			end
			tweenIconTransparency(TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), 0)
			task.wait(0.38)
			if not alive() then
				return
			end

			local revealInfo = TweenInfo.new(0.40, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			bannerTween(brand, revealInfo, {
				Size = UDim2.fromOffset(brandFull, 36)
			})
			bannerTween(brandLabel, revealInfo, {
				Position = labelHome,
				TextTransparency = 0
			})
			task.wait(0.76)
			if not alive() then
				return
			end

			local dockInfo = TweenInfo.new(0.72, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut)
			bannerTween(left, dockInfo, {
				Position = UDim2.new(0, SIDE_PADDING + left.AbsoluteSize.X / Library.DPIScale / 2, 0.5, 0)
			})
			bannerTween(finalClip, TweenInfo.new(0.46, Enum.EasingStyle.Quint, Enum.EasingDirection.Out, 0, false, 0.16), {
				Position = UDim2.fromOffset(0, 0)
			})
			task.wait(0.72)
			if not alive() then
				return
			end

			local fadeInfo = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			bannerTween(sloganLabel, fadeInfo, {
				Position = sloganHome,
				TextTransparency = 0
			})
			bannerTween(right, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
				Position = rightHome
			})
			bannerTween(greetingLabel, fadeInfo, {
				TextTransparency = 0
			})
			task.wait(0.1)
			if not alive() then
				return
			end
			for _, label in clockLabels do
				bannerTween(label, fadeInfo, {
					TextTransparency = 0
				})
			end
			task.wait(0.4)
			if not alive() then
				return
			end

			clockLive = true
		end)
	end

	
	task.spawn(function()
		while not Library.Unloaded do
			task.wait(0.2)
			if clockLive and Library.Toggled and Tabs.Final.Container.Visible then
				local current = os.date("%H:%M:%S")
				for index, data in clockSlots do
					local char = current:sub(index, index)
					if char ~= data.Char then
						rollSlot(data, char)
					end
				end

				local newDate = scriptFunctions.bannerDate()
				if newDate ~= dateText then
					dateText = newDate
					dateLabel.Text = scriptFunctions.bannerGrey(dateText)
				end

				local newGreeting = scriptFunctions.bannerGreeting()
				if newGreeting ~= greetingLabel.Text then
					greetingLabel.Text = newGreeting
				end
			end
		end
	end)

	resetBanner()

	baseResize = Tabs.Final.Resize
	Tabs.Final.Resize = function(self, resizeWarningBox)
		baseResize(self, resizeWarningBox)
		if resizeWarningBox then
			bannerBox.Size = UDim2.new(1, -5, 0, BANNER_HEIGHT)
			self:RefreshSides()
		end
	end
	Tabs.Final:Resize(true)
	Library:GiveSignal(Tabs.Final.Container:GetPropertyChangedSignal("Visible"):Connect(function()
		if Tabs.Final.Container.Visible then
			playBanner()
			task.defer(function()
				if not Library.Unloaded then
					Tabs.Final:Resize(true)
				end
			end)
		end
	end))

	if Tabs.Final.Container.Visible then
		playBanner()
	end
end


-- Home 정렬 도우미: 라벨 폭을 재서 값이 시작하는 위치를 한 줄로 맞춘다
function scriptFunctions.textWidth(text, size)
	return TextService:GetTextSize(text, size, Enum.Font.GothamMedium, Vector2.new(1000, 100)).X
end

function scriptFunctions.columnWidth(names, size)
	local width = 0
	for _, name in ipairs(names) do
		width = math.max(width, scriptFunctions.textWidth(name, size))
	end
	return width
end

-- 큰 공백으로 대부분을 채우고, 남는 폭은 작은 글자 크기의 공백 하나로 채워 오차를 줄인다
function scriptFunctions.spacer(pixels, size)
	local space = scriptFunctions.textWidth(" ", size)
	if space <= 0 or pixels <= 0 then
		return ""
	end
	local count = math.floor(pixels / space)
	local rest = pixels - count * space
	local text = string.rep(" ", count)
	local fine = math.floor(size * rest / space + 0.5)
	if fine >= 1 then
		text = text .. '<font size="' .. fine .. '"> </font>'
	end
	return text
end

function scriptFunctions.infoRow(label, value, color, column, shift)
	local gap = column - scriptFunctions.textWidth(label, 13) + 10 + (shift or 0)
	return '<font color="' .. scriptState.homeGrey .. '">' .. label .. scriptFunctions.spacer(gap, 13) .. '</font>'
		.. '<font color="' .. color .. '">' .. tostring(value) .. '</font>'
end


-- 왼쪽: Overview
Home = Tabs.Final:AddGroupbox({
	Side = 1,
	Name = "Overview",
	Description = "Account",
	IconName = "chart-gantt"
})

executorName = "Unknown"
if type(identifyexecutor) == "function" then
	ok, name = pcall(identifyexecutor)
	if ok and name then
		executorName = tostring(name)
	end
end

aura = math.random(-999, 999)
auraColor = aura >= 0 and scriptState.homeGreen or scriptState.homeRed
auraText = (aura >= 0 and "+" or "") .. tostring(aura)

Home:AddImage("OverviewProfile", {
	Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=420&h=420",
	Height = 190,
	ScaleType = Enum.ScaleType.Fit,
})

Home:AddLabel({
	Text = '<font size="15" weight="Medium" color="' .. scriptState.homeWhite .. '">'
		.. LocalPlayer.DisplayName .. "</font>\n"
		.. '<font size="13" color="' .. scriptState.homeGrey .. '">@'
		.. LocalPlayer.Name .. "</font>",
	DoesWrap = true,
	Size = 13
})

Home:AddDivider()

OverviewNames = {
	"User ID",
	"Account Age",
	"Executor",
	"Aura"
}
OverviewColumn = scriptFunctions.columnWidth(OverviewNames, 13)
OverviewRows = {
	{ "User ID", LocalPlayer.UserId, scriptState.homeWhite },
	{ "Account Age", LocalPlayer.AccountAge .. " days", scriptState.homeWhite },
	{ "Executor", executorName, scriptState.homeWhite },
	{ "Aura", auraText, auraColor },
}

OverviewLabels = {}

for _, Row in ipairs(OverviewRows) do
	OverviewLabels[Row[1]] = Home:AddLabel({
		Text = scriptFunctions.infoRow(Row[1], Row[2], Row[3], OverviewColumn),
		DoesWrap = true,
		Size = 13
	})
end


-- 오른쪽: Live Status, Quick Actions, Latest News
do
	local HttpService = game:GetService("HttpService")
	local TeleportService = game:GetService("TeleportService")
	local UPDATE_RATE = 0.5

	local function notify(text)
		Library:Notify({
			Title = "Final",
			Description = text,
			Time = 3
		})
	end

	local function rate(value, good, fair, lowerIsBetter)
		if lowerIsBetter then
			return value <= good and scriptState.homeGreen or value <= fair and scriptState.homeYellow or scriptState.homeRed
		end
		return value >= good and scriptState.homeGreen or value >= fair and scriptState.homeYellow or scriptState.homeRed
	end

	local function getPing()
		local ok, value = pcall(function()
			return GameStats.Network.ServerStatsItem["Data Ping"]:GetValue()
		end)
		return ok and math.floor(value) or 0
	end

	local function serverHop()
		notify("Searching server...")
		task.spawn(function()
			local ok, data = pcall(function()
				local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"
				return HttpService:JSONDecode(game:HttpGet(url))
			end)
			if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
				notify("Failed to get server list")
				return
			end

			local candidates = {}
			for _, server in data.data do
				if server.id ~= game.JobId and server.playing and server.maxPlayers and server.playing < server.maxPlayers - 1 then
					table.insert(candidates, server.id)
				end
			end
			if #candidates == 0 then
				notify("No available server found")
				return
			end

			notify("Teleporting...")
			local teleported = pcall(function()
				TeleportService:TeleportToPlaceInstance(game.PlaceId, candidates[math.random(1, #candidates)], LocalPlayer)
			end)
			if not teleported then
				notify("Server hop failed")
			end
		end)
	end

	-- Live Status
	local Status = Tabs.Final:AddGroupbox({
		Side = 2,
		Name = "Live Status",
		Description = "Real-time",
		IconName = "activity"
	})

	local StatusNames = { "FPS", "Ping", "Players", "Session" }
	local StatusColumn = scriptFunctions.columnWidth(StatusNames, 13)
	local StatusRows = {}

	for _, name in ipairs(StatusNames) do
		StatusRows[name] = {
			Label = Status:AddLabel({
				Text = "",
				DoesWrap = true,
				Size = 13
			}),
			Last = ""
		}
	end

	-- Quick Actions
	local Actions = Tabs.Final:AddGroupbox({
		Side = 2,
		Name = "Quick Actions",
		Description = "Shortcuts",
		IconName = "zap"
	})

	local Hop = Actions:AddButton({
		Text = "Server Hop",
		Icon = "shuffle",
		DoubleClick = true,
		Tooltip = "Double click to hop",
		Func = serverHop
	})
	Hop:AddButton({
		Text = "Job ID",
		Icon = "copy",
		Tooltip = "Copy current Job ID",
		Func = function()
			if type(setclipboard) == "function" then
				setclipboard(tostring(game.JobId))
				notify("Job ID copied")
			else
				notify("Clipboard is not supported")
			end
		end
	})

	local Rejoin = Actions:AddButton({
		Text = "Rejoin",
		Icon = "rotate-cw",
		DoubleClick = true,
		Tooltip = "Double click to rejoin",
		Func = function()
			notify("Rejoining...")
			local ok = pcall(function()
				if #Players:GetPlayers() <= 1 then
					TeleportService:Teleport(game.PlaceId, LocalPlayer)
				else
					TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
				end
			end)
			if not ok then
				notify("Rejoin failed")
			end
		end
	})
	Rejoin:AddButton({
		Text = "Settings",
		Icon = "settings",
		Tooltip = "Open menu settings",
		Func = function()
			Tabs.Settings:Show()
		end
	})

	-- Latest News
	local News = Tabs.Final:AddGroupbox({
		Side = 2,
		Name = "Latest News",
		Description = "Updates",
		IconName = "megaphone"
	})

	News:AddLabel({
		Text = '<font size="17" color="' .. scriptState.homeWhite .. '"><b>Final</b></font>',
		DoesWrap = true,
		Size = 17
	})
	News:AddLabel({
		Text = '<font size="13" color="' .. scriptState.homeGrey .. '">Final Finally Released!</font>',
		DoesWrap = true,
		Size = 13
	})
	News:AddLabel({
		Text = '<font size="13" color="' .. scriptState.homeGrey .. '">Thanks for waiting. Are you ready to enjoy?</font>',
		DoesWrap = true,
		Size = 13
	})

	-- 숫자와 색을 부드럽게 바꾸는 부분
	-- FPS/Ping: 목표값을 향해 숫자가 미끄러지듯 변하고, 색도 상태에 따라 연속적으로 섞인다
	-- Players/Session: 바뀌는 자리의 글자만 잠깐 흐려졌다가 새 글자로 나타난다
	LiveColors = {
		green = Color3.fromRGB(100, 210, 120),
		yellow = Color3.fromRGB(240, 200, 80),
		red = Color3.fromRGB(220, 60, 60),
		white = Color3.fromRGB(240, 240, 246),
		grey = Color3.fromRGB(196, 196, 196)
	}

	function LiveColorText(color)
		return string.format("rgb(%d,%d,%d)",
			math.floor(color.R * 255 + 0.5),
			math.floor(color.G * 255 + 0.5),
			math.floor(color.B * 255 + 0.5))
	end

	function LiveEase(speed, dt)
		return 1 - math.exp(-speed * dt)
	end

	-- good / fair / bad 값이 각각 품질 1.0 / 0.5 / 0.0 에 해당 (값의 순서로 방향이 정해진다)
	function LiveQuality(value, good, fair, bad)
		local first = (value - good) / (fair - good)
		if first <= 0 then
			return 1
		end
		if first <= 1 then
			return 1 - 0.5 * first
		end
		local second = (value - fair) / (bad - fair)
		if second >= 1 then
			return 0
		end
		return 0.5 - 0.5 * second
	end

	function LiveQualityColor(quality)
		if quality >= 0.5 then
			return LiveColors.yellow:Lerp(LiveColors.green, (quality - 0.5) * 2)
		end
		return LiveColors.red:Lerp(LiveColors.yellow, quality * 2)
	end

	-- 글자 하나씩 흐려졌다가(out) 바뀌고 다시 나타나는(in) 방식
	function LiveDissolve(row, targetText, dt)
		if #row.Chars == 0 then
			for index = 1, #targetText do
				row.Chars[index] = { Char = targetText:sub(index, index), Target = targetText:sub(index, index), Phase = "idle", Time = 0, Alpha = 0 }
			end
			return
		end
		for index = 1, math.max(#row.Chars, #targetText) do
			local char = row.Chars[index]
			if not char then
				char = { Char = " ", Target = " ", Phase = "idle", Time = 0, Alpha = 0 }
				row.Chars[index] = char
			end
			char.Target = targetText:sub(index, index)
			if char.Target == "" then
				char.Target = " "
			end
			if char.Phase == "idle" and char.Char ~= char.Target then
				char.Phase = "out"
				char.Time = 0
			end
			if char.Phase == "out" then
				char.Time += dt / 0.11
				char.Alpha = math.min(char.Time, 1)
				if char.Time >= 1 then
					char.Char = char.Target
					char.Phase = "in"
					char.Time = 0
				end
			elseif char.Phase == "in" then
				char.Time += dt / 0.11
				char.Alpha = 1 - math.min(char.Time, 1)
				if char.Time >= 1 then
					char.Alpha = 0
					char.Phase = "idle"
				end
			end
		end
	end

	function LiveDissolveMarkup(row)
		local parts = {}
		for index, char in ipairs(row.Chars) do
			if char.Alpha > 0.01 then
				parts[index] = '<font transparency="' .. string.format("%.2f", char.Alpha) .. '">' .. char.Char .. "</font>"
			else
				parts[index] = char.Char
			end
		end
		return table.concat(parts)
	end

	function LiveNumber(row, suffix, good, fair, bad, dt)
		if row.Target == nil then
			return "--", LiveColors.grey
		end
		if row.Display == nil then
			row.Display = row.Target
		end
		local difference = row.Target - row.Display
		if math.abs(difference) < 0.05 then
			row.Display = row.Target
		else
			row.Display += difference * LiveEase(7, dt)
		end
		local targetColor = LiveQualityColor(LiveQuality(row.Target, good, fair, bad))
		row.Color = row.Color and row.Color:Lerp(targetColor, LiveEase(5, dt)) or targetColor
		return tostring(math.floor(row.Display + 0.5)) .. suffix, row.Color
	end

	function LiveWrite(row, markup, color)
		local text = row.Prefix .. '<font color="' .. LiveColorText(color) .. '">' .. markup .. "</font>"
		if text ~= row.Last then
			row.Last = text
			local textLabel = row.Label.TextLabel
			if textLabel then
				textLabel.Text = text
			else
				row.Label:SetText(text)
			end
		end
	end

	-- 라벨 부분(이름 + 간격)은 한 번만 계산해 둔다
	for name, row in pairs(StatusRows) do
		row.Chars = {}
		row.Prefix = '<font color="' .. scriptState.homeGrey .. '">' .. name
			.. scriptFunctions.spacer(StatusColumn - scriptFunctions.textWidth(name, 13) + 10, 13) .. "</font>"
	end

	function LiveStep(dt)
		local fpsText, fpsColor = LiveNumber(StatusRows.FPS, "", 60, 30, 10, dt)
		LiveWrite(StatusRows.FPS, fpsText, fpsColor)

		local pingText, pingColor = LiveNumber(StatusRows.Ping, " ms", 80, 150, 300, dt)
		LiveWrite(StatusRows.Ping, pingText, pingColor)

		LiveDissolve(StatusRows.Players, #Players:GetPlayers() .. " / " .. Players.MaxPlayers, dt)
		LiveWrite(StatusRows.Players, LiveDissolveMarkup(StatusRows.Players), LiveColors.white)

		local elapsed = math.floor(tick() - scriptState.sessionStart)
		LiveDissolve(StatusRows.Session, string.format("%02d:%02d:%02d", elapsed // 3600, elapsed % 3600 // 60, elapsed % 60), dt)
		LiveWrite(StatusRows.Session, LiveDissolveMarkup(StatusRows.Session), LiveColors.white)
	end

	LiveStep(0)

	local frames = 0
	Library:GiveSignal(RunService.RenderStepped:Connect(function()
		frames += 1
	end))

	-- 측정: FPS는 흔들림을 줄이려고 이동 평균으로 목표값을 잡는다
	task.spawn(function()
		local last = os.clock()
		while not Library.Unloaded do
			task.wait(UPDATE_RATE)
			local now = os.clock()
			local fps = frames / math.max(now - last, 0.001)
			frames = 0
			last = now

			local fpsRow = StatusRows.FPS
			fpsRow.Target = fpsRow.Target and (fpsRow.Target * 0.6 + fps * 0.4) or fps
			StatusRows.Ping.Target = getPing()
		end
	end)

	-- 표시: 초당 30번 부드럽게 갱신
	task.spawn(function()
		local last = os.clock()
		while not Library.Unloaded do
			task.wait(1 / 30)
			local now = os.clock()
			local dt = math.min(now - last, 0.1)
			last = now
			if Library.Toggled and Tabs.Final.Container.Visible then
				LiveStep(dt)
			end
		end
	end)
end


-- Home 효과
-- 라이브러리의 함수나 레이아웃은 건드리지 않는다. 텍스트/아이콘 투명도만 잠시 조절하고, 파티클은 창 위의 투명 레이어에서만 그린다.
FxToken = 0
FxCardNames = { "Overview", "Live Status", "Quick Actions", "Latest News" }
FxRevealInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
FxWhite = Color3.fromRGB(240, 240, 246)
FxCards = {}
FxTweens = {}
FxParticles = {}
FxOverlay = nil
FxStepConnection = nil

function FxAddEntry(card, object)
	if not object then
		return
	end
	-- 아이콘은 ImageLabel일 수도 TextLabel일 수도 있어서 클래스로 속성을 고른다
	local property
	if object:IsA("TextLabel") or object:IsA("TextButton") then
		property = "TextTransparency"
	elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
		property = "ImageTransparency"
	else
		return
	end
	table.insert(card, {
		Object = object,
		Property = property,
		Value = object[property]
	})
end

function FxCollect()
	for _, cardName in ipairs(FxCardNames) do
		local card = {}
		for _, groupbox in pairs(Tabs.Final.Groupboxes) do
			if groupbox.Name == cardName then
				for _, element in ipairs(groupbox.Elements) do
					if element.Type == "Label" then
						FxAddEntry(card, element.TextLabel)
					elseif element.Type == "Button" then
						FxAddEntry(card, element.Label)
						FxAddEntry(card, element.IconImage)
						if element.SubButton then
							FxAddEntry(card, element.SubButton.Label)
							FxAddEntry(card, element.SubButton.IconImage)
						end
					elseif element.Type == "Image" then
						FxAddEntry(card, element.Holder:FindFirstChildWhichIsA("ImageLabel", true))
					end
				end
			end
		end
		table.insert(FxCards, card)
	end
end

-- Aura 텍스트 (signTransparency: 부호의 투명도, shift: 가로로 미세하게 밀어 흔들림을 표현)
function FxAuraValue(number, signTransparency, numberColor, shift)
	local sign = aura >= 0 and "+" or "-"
	local signText = '<font color="' .. auraColor .. '" transparency="' .. string.format("%.2f", signTransparency) .. '">' .. sign .. "</font>"
	return scriptFunctions.infoRow("Aura", signText .. tostring(number), numberColor, OverviewColumn, shift)
end

function FxColorText(color)
	return string.format("rgb(%d,%d,%d)",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5))
end

-- 파티클: 속도, 중력, 저항, 수명을 가진 작은 조각들을 프레임마다 직접 움직인다
function FxGetOverlay()
	if FxOverlay and FxOverlay.Parent then
		return FxOverlay
	end
	FxOverlay = Instance.new("Frame")
	FxOverlay.Name = "FxOverlay"
	FxOverlay.BackgroundTransparency = 1
	FxOverlay.BorderSizePixel = 0
	FxOverlay.Size = UDim2.fromScale(1, 1)
	FxOverlay.ZIndex = 50
	FxOverlay.ClipsDescendants = true
	FxOverlay.Interactable = false
	FxOverlay.Parent = Window.MainFrame
	return FxOverlay
end

function FxStep(dt)
	for index = #FxParticles, 1, -1 do
		local particle = FxParticles[index]
		particle.Age += dt
		if particle.Age >= particle.Life then
			particle.Object:Destroy()
			table.remove(FxParticles, index)
		else
			particle.Velocity = particle.Velocity * math.max(1 - particle.Drag * dt, 0) + particle.Acceleration * dt
			particle.Position = particle.Position + particle.Velocity * dt
			local wobble = particle.Wobble * math.sin(particle.Age * particle.WobbleSpeed + particle.Phase)
			local progress = particle.Age / particle.Life
			local fade = math.clamp((progress - 0.5) / 0.5, 0, 1)
			particle.Object.Position = UDim2.fromOffset(particle.Position.X + wobble, particle.Position.Y)
			particle.Object.Rotation += particle.Spin * dt
			particle.Object.BackgroundTransparency = particle.Base + (1 - particle.Base) * fade
		end
	end
end

function FxAddParticle(shape, color, size, position, velocity, acceleration, drag, life, base, spin, wobble)
	local object = Instance.new("Frame")
	object.BackgroundColor3 = color
	object.BackgroundTransparency = base
	object.BorderSizePixel = 0
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Size = UDim2.fromOffset(size.X, size.Y)
	object.Position = UDim2.fromOffset(position.X, position.Y)
	object.Rotation = math.random(0, 360)
	object.ZIndex = 51
	object.Parent = FxGetOverlay()
	if shape == "round" then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = object
	end
	table.insert(FxParticles, {
		Object = object,
		Position = position,
		Velocity = velocity,
		Acceleration = acceleration,
		Drag = drag,
		Life = life,
		Age = 0,
		Base = base,
		Spin = spin,
		Wobble = wobble,
		WobbleSpeed = 3 + math.random() * 3,
		Phase = math.random() * 6.28
	})
	if not FxStepConnection then
		FxStepConnection = RunService.RenderStepped:Connect(FxStep)
		Library:GiveSignal(FxStepConnection)
	end
end

-- Aura 파티클: 값이 클수록 조각이 많아진다. 양수는 천천히 떠오르고, 음수는 중력으로 떨어진다
function FxAuraEmit()
	local label = OverviewLabels and OverviewLabels.Aura
	local textLabel = label and label.TextLabel
	if not textLabel then
		return
	end

	local overlay = FxGetOverlay()
	local scale = Library.DPIScale
	local rowPos = (textLabel.AbsolutePosition - overlay.AbsolutePosition) / scale
	local rowSize = textLabel.AbsoluteSize / scale
	local valueWidth = scriptFunctions.textWidth(auraText, 13)
	local valueLeft = rowPos.X + OverviewColumn + 10
	local centerY = rowPos.Y + rowSize.Y / 2
	local count = 5 + math.floor(math.clamp(math.abs(aura) / 999, 0, 1) * 9 + 0.5)

	if aura >= 0 then
		local palette = { Color3.fromRGB(100, 210, 120), Color3.fromRGB(145, 230, 160) }
		for _ = 1, count do
			task.delay(math.random() * 0.3, function()
				local size = 2 + math.random() * 1.8
				FxAddParticle(
					"round",
					palette[math.random(#palette)],
					Vector2.new(size, size),
					Vector2.new(valueLeft + math.random() * valueWidth, centerY + 2),
					Vector2.new((math.random() - 0.5) * 10, -(14 + math.random() * 26)),
					Vector2.new(0, -6),
					0.9,
					0.9 + math.random() * 0.7,
					0.2 + math.random() * 0.25,
					0,
					2 + math.random() * 2.5
				)
			end)
		end
	else
		local palette = { Color3.fromRGB(190, 50, 50), Color3.fromRGB(130, 35, 35), Color3.fromRGB(220, 80, 80) }
		for _ = 1, count do
			task.delay(math.random() * 0.2, function()
				FxAddParticle(
					"square",
					palette[math.random(#palette)],
					Vector2.new(2 + math.random() * 3, 2 + math.random() * 2),
					Vector2.new(valueLeft + math.random() * valueWidth, centerY + 3),
					Vector2.new((math.random() - 0.5) * 30, -8 + math.random() * 10),
					Vector2.new(0, 300),
					0.4,
					0.55 + math.random() * 0.5,
					0.1,
					(math.random() - 0.5) * 600,
					0
				)
			end)
		end
	end
end

-- Aura 연출: 룰렛처럼 숫자가 돌다가 느려지며 멈춤 -> 숫자 확정 -> 부호(+/-) 등장 -> 색 전환과 효과
function FxAuraMoment(token)
	local label = OverviewLabels and OverviewLabels.Aura
	if not label then
		return
	end

	local function alive()
		return token == FxToken and not Library.Unloaded and Tabs.Final.Container.Visible
	end

	local finalNumber = math.abs(aura)
	local white = scriptState.homeWhite
	local positive = aura >= 0
	local target = positive and Color3.fromRGB(100, 210, 120) or Color3.fromRGB(220, 60, 60)

	-- 1. 룰렛: 처음엔 빠르게, 갈수록 간격이 늘어나며 마지막에 실제 값에 멈춘다
	local steps = 16
	local interval = 0.03
	local previous = -1
	for step = 1, steps do
		if not alive() then
			return
		end
		local number = finalNumber
		if step < steps then
			repeat
				number = math.random(0, 999)
			until number ~= previous and number ~= finalNumber
			previous = number
		end
		label:SetText(FxAuraValue(number, 1, white))
		task.wait(interval)
		interval *= 1.12
	end

	-- 2. 숫자가 확정된 채로 잠깐 머문 뒤 부호가 서서히 나타난다
	task.wait(0.3)
	local signStart = os.clock()
	while alive() do
		local alpha = math.clamp((os.clock() - signStart) / 0.2, 0, 1)
		label:SetText(FxAuraValue(finalNumber, 1 - alpha, white))
		if alpha >= 1 then
			break
		end
		task.wait()
	end
	if not alive() then
		return
	end
	task.wait(0.15)
	if not alive() then
		return
	end

	-- 3. 효과: 숫자가 결과 색으로 바뀌고 파티클이 나온다. 음수는 짧게 흔들린다
	local ok, err = pcall(FxAuraEmit)
	if not ok then
		warn("Aura effect failed: " .. tostring(err))
	end

	local duration = positive and 0.4 or 0.5
	local startTime = os.clock()
	while alive() do
		local elapsed = os.clock() - startTime
		local alpha = math.clamp(elapsed / 0.4, 0, 1)
		local eased = 1 - (1 - alpha) ^ 2
		local shift = positive and 0 or 4 * math.exp(-8 * elapsed) * math.sin(elapsed * 55)
		label:SetText(FxAuraValue(finalNumber, 0, FxColorText(FxWhite:Lerp(target, eased)), shift))
		if elapsed >= duration then
			break
		end
		task.wait()
	end

	if token == FxToken and not Library.Unloaded then
		label:SetText(FxAuraValue(finalNumber, 0, auraColor))
	end
end

function FxPlayReveal()
	FxToken += 1
	local token = FxToken

	for _, tween in FxTweens do
		tween:Cancel()
	end
	table.clear(FxTweens)

	for _, card in ipairs(FxCards) do
		for _, entry in ipairs(card) do
			entry.Object[entry.Property] = 1
		end
	end
	if OverviewLabels and OverviewLabels.Aura then
		OverviewLabels.Aura:SetText(FxAuraValue(0, 1, scriptState.homeWhite))
	end

	-- 카드마다 조금씩 늦게, 줄마다 아주 약간의 어긋남을 둬서 기계적인 박자를 피한다
	for cardIndex, card in ipairs(FxCards) do
		for entryIndex, entry in ipairs(card) do
			task.delay(0.1 + (cardIndex - 1) * 0.07 + (entryIndex - 1) * 0.025 + math.random() * 0.03, function()
				if token ~= FxToken or Library.Unloaded then
					return
				end
				local tween = TweenService:Create(entry.Object, FxRevealInfo, {
					[entry.Property] = entry.Value
				})
				table.insert(FxTweens, tween)
				tween:Play()
			end)
		end
	end

	task.delay(0.7, function()
		if token == FxToken then
			FxAuraMoment(token)
		end
	end)

	-- 안전장치: 중간에 끊겨도 값이 숨은 채로 남지 않도록 최종 상태로 복구
	task.delay(1.6, function()
		if token ~= FxToken or Library.Unloaded then
			return
		end
		for _, card in ipairs(FxCards) do
			for _, entry in ipairs(card) do
				entry.Object[entry.Property] = entry.Value
			end
		end
	end)
	task.delay(5, function()
		if token ~= FxToken or Library.Unloaded then
			return
		end
		if OverviewLabels and OverviewLabels.Aura then
			OverviewLabels.Aura:SetText(FxAuraValue(math.abs(aura), 0, auraColor))
		end
	end)
end

FxOk, FxError = pcall(function()
	FxCollect()

	Library:GiveSignal(Tabs.Final.Container:GetPropertyChangedSignal("Visible"):Connect(function()
		if Tabs.Final.Container.Visible then
			FxPlayReveal()
		end
	end))

	if Tabs.Final.Container.Visible then
		FxPlayReveal()
	end
end)
if not FxOk then
	warn("Home effects disabled: " .. tostring(FxError))
end


Supoorter = Tabs.Credit:AddGroupbox({
	Side = 1,
	Name = "Credit",
	Description = "Thx For Using Final!",
	IconName = "circle-letter-c"
})

Supoorter:AddLabel({
	Text = '<font size="14" color="' .. scriptState.homeWhite .. '"><b>Final Support This Bird !</b></font>',
	DoesWrap = true,
	Size = 14
})

Supoorter:AddImage("FinalBird", {
    Image = getcustomasset((function()
        writefile("FinalBird.png", game:HttpGet("https://raw.githubusercontent.com/Dungmuong2/Finle/main/Images/thefuckingbirdthatiloveit.png"))
        return "FinalBird.png"
    end)()),
    Height = 180,
    ScaleType = Enum.ScaleType.Fit,
})


MenuGroup = Tabs.Settings:AddGroupbox({
        Side = 1,
        Name = "Menu",
        IconName = "wrench",
        Description = "Menu settings"
})
MenuGroup:AddToggle("KeybindMenuOpen", {
        Default = Library.KeybindFrame.Visible,
        Text = "Open Keybind Menu",
        Callback = function(v)
                Library.KeybindFrame.Visible = v
        end
})
MenuGroup:AddToggle("ShowCustomCursor", {
        Text = "Custom Cursor",
        Default = false,
        Callback = function(v)
                Library.ShowCustomCursor = v
        end
})
MenuGroup:AddDropdown("NotificationSide", {
        Values = {
                "Left",
                "Right"
        },
        Default = "Right",
        Text = "Notification Side",
        Callback = function(v)
                Library:SetNotifySide(v)
        end
})
MenuGroup:AddDropdown("DPIDropdown", {
        Values = {
                "50%",
                "75%",
                "100%",
                "125%",
                "150%",
                "175%",
                "200%"
        },
        Default = "100%",
        Text = "DPI Scale",
        Callback = function(v)
                pcall(function()
                        DPINum = tonumber((v:gsub("%%", "")))
                        Library:SetDPIScale(DPINum)
                end)
        end
})
MenuGroup:AddSlider("UICornerSlider", {
        Text = "Corner Radius",
        Default = 12,
        Min = 0,
        Max = 20,
        Rounding = 0,
        Callback = function(v)
                Window:SetCornerRadius(v)
        end
})
MenuGroup:AddDivider()
MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", {
        Default = "T",
        NoUI = true,
        Text = "Menu keybind"
})
MenuGroup:AddDivider()
MenuGroup:AddButton({
        Text = "Unload",
        DoubleClick = true,
        Func = function()
                FooterLoopRunning = false;
                Library:Notify({
                        Title = "Final",
                        Description = "How did You See This Notify",
                        SoundId = 131546120041065,
                        BigIcon = "rbxassetid://129855843582244",
                        Time = 5
                })
                Library:Unload()
        end
})

LayoutGroup = Tabs.Settings:AddGroupbox({
	Side = 2,
	Name = "Layout",
	Description = "Move the bars like Exora"
})

LayoutGroup:AddLabel({
	Text = "You can also drag the title, a tab or a sub-tab to move its bar.",
	DoesWrap = true
})

LayoutGroup:AddDropdown("HeaderZone", {
	Values = {"Top", "TopOut", "Left", "Right", "RightOut"},
	Default = Window:GetZone("Header"),
	Text = "Header (Title)",
	Callback = function(v)
		Window:SetZone("Header", v)
	end
})

LayoutGroup:AddDropdown("TabBarZone", {
	Values = {"Left", "LeftOut", "Right", "RightOut", "Top", "TopOut", "Bottom"},
	Default = Window:GetZone("TabBar"),
	Text = "Tab Bar (Sidebar)",
	Callback = function(v)
		Window:SetZone("TabBar", v)
	end
})

LayoutGroup:AddDropdown("PageBarZone", {
	Values = {"Top", "Bottom", "Left", "Right"},
	Default = Window:GetZone("PageBar"),
	Text = "Page Bar (Sub Tabs)",
	Callback = function(v)
		Window:SetZone("PageBar", v)
	end
})

LayoutGroup:AddButton({
	Text = "Reset Layout",
	Func = function()
		Window:ResetLayoutZones()
		if Library.Options.HeaderZone then
			Library.Options.HeaderZone:SetValue(Window:GetZone("Header"))
		end
		if Library.Options.TabBarZone then
			Library.Options.TabBarZone:SetValue(Window:GetZone("TabBar"))
		end
		if Library.Options.PageBarZone then
			Library.Options.PageBarZone:SetValue(Window:GetZone("PageBar"))
		end
	end
})

Library.ToggleKeybind = Library.Options.MenuKeybind

SaveManager:SetLibrary(Library)
SaveManager:SetIgnoreIndexes({
	"MenuKeybind"
})
SaveManager:SetFolder("Final")
SaveManager:SetSubFolder("Settings")
SaveManager:BuildConfigSection(Tabs.Settings)
SaveManager:LoadAutoloadConfig()


ThemeManager:SetLibrary(Library)
ThemeManager:SetFolder("Final")
ThemeManager:SetDefaultTheme({
	FontColor = "eeeef5",
	MainColor = "15151a",
	AccentColor = "ffffff",
	BackgroundColor = "0e0e11",
	OutlineColor = "22222a",
	FontFace = Enum.Font.GothamMedium
})
ThemeManager:ApplyToTab(Tabs.Settings)

Library.Options.FontFace:SetValues(
	(function()
	local Values = table.clone(Library.Options.FontFace.Values)
	table.insert(Values, "GothamMedium")
	return Values
end)()
)
Library.Options.FontFace:SetValue("GothamMedium")

Library:Notify({
	Title = "Final",
	Description = "Final Loaded Successfully",
	SoundId = 133118130342644,
	BigIcon = "flame",
	Time = 5
})
