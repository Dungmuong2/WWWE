Config = {
    SourceURL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/main/Library.lua",
    FallbackCommit = "94394938c3130a10dd5932dcf0e261224efc6cd6",
    OnPatchFail = "fallback",
    Verbose = true,
}

WarnRaw = warn or print
Loadstring = loadstring or load

function Log(...)
    if Config.Verbose then
        print("[ObsidianPatch]", ...)
    end
end

function Warn(...)
    WarnRaw("[ObsidianPatch]", ...)
end

function SplitLines(Text)
    local Lines = {}
    local Count = 0
    for Line in (Text .. "\n"):gmatch("([^\n]*)\n") do
        if Line:sub(-1) == "\r" then
            Line = Line:sub(1, -2)
        end
        Count = Count + 1
        Lines[Count] = Line
    end
    return Lines
end

NormCache = {}
function NormLine(Line)
    local Cached = NormCache[Line]
    if Cached ~= nil then
        return Cached
    end
    local Norm = (Line:gsub("%s+", " ")):match("^%s*(.-)%s*$") or ""
    NormCache[Line] = Norm
    return Norm
end

function BuildIndex(Lines)
    local Norms, Map = {}, {}
    local Count = 0
    for i = 1, #Lines do
        local Norm = NormLine(Lines[i])
        if Norm ~= "" then
            Count = Count + 1
            Norms[Count] = Norm
            Map[Count] = i
        end
    end
    return Norms, Map
end

function ToNormSeq(Text)
    local Seq = {}
    local Count = 0
    for Line in (Text .. "\n"):gmatch("([^\n]*)\n") do
        local Norm = NormLine(Line)
        if Norm ~= "" then
            Count = Count + 1
            Seq[Count] = Norm
        end
    end
    return Seq
end

function TrimEdgeNewlines(Text)
    if Text:sub(1, 1) == "\n" then
        Text = Text:sub(2)
    end
    if Text:sub(-1) == "\n" then
        Text = Text:sub(1, -2)
    end
    return Text
end

function FindSequence(Norms, Seq, From)
    local Count = #Seq
    if Count == 0 then
        return nil
    end
    local First = Seq[1]
    local Limit = #Norms - Count + 1
    local i = From or 1
    while i <= Limit do
        if Norms[i] == First then
            local Matched = true
            for j = 2, Count do
                if Norms[i + j - 1] ~= Seq[j] then
                    Matched = false
                    break
                end
            end
            if Matched then
                return i
            end
        end
        i = i + 1
    end
    return nil
end

function Splice(Lines, From, To, Insert)
    local Out = {}
    local n = 0
    for i = 1, From - 1 do
        n = n + 1
        Out[n] = Lines[i]
    end
    for i = 1, #Insert do
        n = n + 1
        Out[n] = Insert[i]
    end
    for i = To + 1, #Lines do
        n = n + 1
        Out[n] = Lines[i]
    end
    return Out
end

function ApplyPatches(Lines, PatchList)
    local Applied, Already = 0, 0
    local Failed = {}
    local Norms, Map = BuildIndex(Lines)

    for _, Patch in PatchList do
        local Anchor = ToNormSeq(Patch.Find)

        if Patch.Mode == "insert_after" then
            local InsertNorm = ToNormSeq(Patch.Insert)
            local AlreadySeq = {}
            for i = 1, #Anchor do
                AlreadySeq[i] = Anchor[i]
            end
            for i = 1, #InsertNorm do
                AlreadySeq[#Anchor + i] = InsertNorm[i]
            end

            if FindSequence(Norms, AlreadySeq) then
                Already = Already + 1
            else
                local Positions = {}
                local Pos = FindSequence(Norms, Anchor)
                while Pos do
                    Positions[#Positions + 1] = Pos
                    Pos = FindSequence(Norms, Anchor, Pos + #Anchor)
                end

                if #Positions == 0 then
                    Failed[#Failed + 1] = Patch.Name .. " (anchor not found)"
                else
                    local InsertLines = SplitLines(TrimEdgeNewlines(Patch.Insert))
                    for k = #Positions, 1, -1 do
                        local LineIdx = Map[Positions[k] + #Anchor - 1]
                        local Indent = Lines[LineIdx]:match("^%s*")
                        local WithIndent = {}
                        for j = 1, #InsertLines do
                            WithIndent[j] = Indent .. InsertLines[j]
                        end
                        Lines = Splice(Lines, LineIdx + 1, LineIdx, WithIndent)
                    end
                    Applied = Applied + 1
                    Norms, Map = BuildIndex(Lines)
                end
            end
        else
            local ReplSeq = ToNormSeq(Patch.Replace)
            if FindSequence(Norms, ReplSeq) then
                Already = Already + 1
            else
                local Pos = FindSequence(Norms, Anchor)
                if not Pos then
                    Failed[#Failed + 1] = Patch.Name .. " (anchor not found)"
                elseif FindSequence(Norms, Anchor, Pos + #Anchor) then
                    Failed[#Failed + 1] = Patch.Name .. " (anchor ambiguous)"
                else
                    local From = Map[Pos]
                    local To = Map[Pos + #Anchor - 1]
                    Lines = Splice(Lines, From, To, SplitLines(TrimEdgeNewlines(Patch.Replace)))
                    Applied = Applied + 1
                    Norms, Map = BuildIndex(Lines)
                end
            end
        end
    end

    return Lines, Applied, Already, Failed
end

Patches = {
    {
        Name = "Animations: Layout / TabHover flags",
        Mode = "insert_after",
        Find = [==[
ColorPicker = false,
]==],
        Insert = [==[
Layout = true,
TabHover = true,
]==],
    },
    {
        Name = "Window defaults: Layout Zones options",
        Find = [==[
        DisableCompactingSnap = false,
        SidebarCompacted = false,
        MinContainerWidth = 256,
        --// Snapping \\--
        MinSidebarWidth = 128,
        SidebarCompactWidth = 48,
]==],
        Replace = [==[
        DisableCompactingSnap = false,
        SidebarCompacted = false,
        MinContainerWidth = 256,

        --// Layout Zones (Header / Tabs / SubTabs can be dragged around the window) \\--
        HeaderZone = "Top",
        TabsZone = "Left",
        SubTabsZone = "Top",
        EnableLayoutDrag = true,
        LayoutDragThreshold = 6,
        LayoutAnimationTime = 0.35,
        LayoutOutGap = 6,
        LayoutHeaderWidth = 220,

        --// Tab hover animation \\--
        TabHoverOffset = 4,
        TabHoverScale = 1.06,
        TabHoverTime = 0.2,

        --// Snapping \\--
        MinSidebarWidth = 128,
        SidebarCompactWidth = 48,
]==],
    },
    {
        Name = "TabButtonsStyle: IconSize",
        Find = [==[
            Indicator = false,
            IndicatorWidth = 2,
            IndicatorHeight = 20,
        },
    },
    Groupbox = {
]==],
        Replace = [==[
            Indicator = false,
            IndicatorWidth = 2,
            IndicatorHeight = 20,
            IconSize = 0,
        },
    },
    Groupbox = {
]==],
    },
    {
        Name = "Font change -> RefreshLayout",
        Find = [==[
            Label.Parent:Resize()
        end
    end
    if Library.Window and Library.Window.RefreshTitleSize then
        Library.Window:RefreshTitleSize()
    end
end
]==],
        Replace = [==[
            Label.Parent:Resize()
        end
    end

    if Library.Window and Library.Window.RefreshLayout then
        Library.Window:RefreshLayout()
    elseif Library.Window and Library.Window.RefreshTitleSize then
        Library.Window:RefreshTitleSize()
    end
end
]==],
    },
    {
        Name = "CreateWindow: layout upvalues",
        Find = [==[
    local IsCompact = WindowInfo.SidebarCompacted
    local LastExpandedWidth = InitialLeftWidth
    local RefreshWindowTitleSize
    do
        local KeybindFrame, KeybindContainer, _, KeybindDivider, KeybindLabelPadding = Library:AddDraggableMenu("Keybinds")
        KeybindFrame.AnchorPoint = Vector2.new(0, 0.5)
]==],
        Replace = [==[
    local IsCompact = WindowInfo.SidebarCompacted
    local LastExpandedWidth = InitialLeftWidth
    local RefreshWindowTitleSize
    local ApplyTitleSize
    local TopLine
    local TopMoveIcon
    local SidebarWidth = InitialLeftWidth
    local SidebarGrabber
    local TitleNaturalWidth = 0

    do
        local KeybindFrame, KeybindContainer, _, KeybindDivider, KeybindLabelPadding = Library:AddDraggableMenu("Keybinds")
        KeybindFrame.AnchorPoint = Vector2.new(0, 0.5)
]==],
    },
    {
        Name = "CreateWindow: TopLine capture",
        Find = [==[
            })
        )
        Library:AddOutline(MainFrame)
        Library:MakeLine(MainFrame, {
            Position = UDim2.fromOffset(0, 48),
            Size = UDim2.new(1, 0, 0, 1),
        })
]==],
        Replace = [==[
            })
        )
        Library:AddOutline(MainFrame)
        TopLine = Library:MakeLine(MainFrame, {
            Position = UDim2.fromOffset(0, 48),
            Size = UDim2.new(1, 0, 0, 1),
        })
]==],
    },
    {
        Name = "CreateWindow: TitleHolder -> TextButton",
        Find = [==[
        })
        Library:MakeDraggable(MainFrame, TopBar, false, true, WindowSnapConfig)
        --// Title \\--
        TitleHolder = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(0, InitialLeftWidth, 1, 0),
            Parent = TopBar,
        })
        New("UIListLayout", {
]==],
        Replace = [==[
        })
        Library:MakeDraggable(MainFrame, TopBar, false, true, WindowSnapConfig)

        --// Title \\--
        TitleHolder = New("TextButton", {
            Active = WindowInfo.EnableLayoutDrag,
            AutoButtonColor = false,
            BackgroundTransparency = 1,
            Size = UDim2.new(0, InitialLeftWidth, 1, 0),
            Text = "",
            Parent = TopBar,
        })
        New("UIListLayout", {
]==],
    },
    {
        Name = "CreateWindow: title natural width",
        Find = [==[
            Parent = TitleHolder,
        })
        RefreshWindowTitleSize = function()
            local IconWidth = 0
            if WindowIcon and WindowIcon.Visible then
                IconWidth = WindowIcon.Size.X.Offset + 6
            end
            local MaxWidth = math.max(0, (TitleHolder.AbsoluteSize.X / Library.DPIScale) - IconWidth - 12)
            local NaturalWidth = Library:GetTextBounds(WindowTitle.Text, Library.Scheme.Font, WindowTitle.TextSize)
            WindowTitle.Size = UDim2.new(0, math.min(NaturalWidth, MaxWidth), 1, 0)
        end
        RefreshWindowTitleSize()
        --// Top Right Bar \\--
]==],
        Replace = [==[
            Parent = TitleHolder,
        })

        RefreshWindowTitleSize = function()
            TitleNaturalWidth = Library:GetTextBounds(WindowTitle.Text, Library.Scheme.Font, WindowTitle.TextSize)

            if ApplyTitleSize then
                ApplyTitleSize()
            else
                WindowTitle.Size = UDim2.new(0, TitleNaturalWidth, 1, 0)
            end
        end
        RefreshWindowTitleSize()

        --// Top Right Bar \\--
]==],
    },
    {
        Name = "CreateWindow: TopMoveIcon capture",
        Find = [==[
            })
        end
        if MoveIcon then
            Library:CreateIcon(MoveIcon, {
                AnchorPoint = Vector2.new(1, 0.5),
                ImageColor3 = "OutlineColor",
                Position = UDim2.new(1, -10, 0.5, 0),
]==],
        Replace = [==[
            })
        end

        if MoveIcon then
            TopMoveIcon = Library:CreateIcon(MoveIcon, {
                AnchorPoint = Vector2.new(1, 0.5),
                ImageColor3 = "OutlineColor",
                Position = UDim2.new(1, -10, 0.5, 0),
]==],
    },
    {
        Name = "Corner change -> RefreshLayoutStyle",
        Find = [==[
        if ResizeButton then
            ResizeButton.Position = UDim2.new(1, -Radius / 4, 0, 0)
        end
        if BottomBackgroundCorner then
            BottomBackground.Size = UDim2.new(1, 0, 0, math.max(20, Radius * 2))
            BottomBackgroundCorner.BottomLeftRadius = RadiusUDim
]==],
        Replace = [==[
        if ResizeButton then
            ResizeButton.Position = UDim2.new(1, -Radius / 4, 0, 0)
        end
        if Window.RefreshLayoutStyle then
            Window:RefreshLayoutStyle()
        end
        if BottomBackgroundCorner then
            BottomBackground.Size = UDim2.new(1, 0, 0, math.max(20, Radius * 2))
            BottomBackgroundCorner.BottomLeftRadius = RadiusUDim
]==],
    },
    {
        Name = "Layout engine (zones / drag / hover / panels)",
        Find = [==[
            Library.TabSwipeFrom = TabSwipeFrom
        end
    end
    local function ApplyCompact()
        IsCompact = Window:GetSidebarWidth() == WindowInfo.SidebarCompactWidth
        if WindowInfo.DisableCompactingSnap then
            IsCompact = Window:GetSidebarWidth() <= WindowInfo.CompactWidthActivation
        end
        WindowTitle.Visible = not IsCompact
        if not WindowInfo.Icon then
            WindowIcon.Visible = IsCompact
        end
        for _, Button in Library.TabButtons do
            if not Button.Icon then
                continue
            end
            Button.Label.Visible = not IsCompact
            Button.Padding.PaddingBottom = UDim.new(0, IsCompact and 6 or 11)
            Button.Padding.PaddingLeft = UDim.new(0, IsCompact and 6 or 12)
            Button.Padding.PaddingRight = UDim.new(0, IsCompact and 6 or 12)
            Button.Padding.PaddingTop = UDim.new(0, IsCompact and 6 or 11)
            Button.Icon.SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY
        end
    end
    function Window:IsSidebarCompacted()
        return IsCompact
    end
    function Window:SetCompact(State)
        Window:SetSidebarWidth(State and WindowInfo.SidebarCompactWidth or LastExpandedWidth)
    end
    function Window:GetSidebarWidth()
        return Tabs.Size.X.Offset
    end
    function Window:SetSidebarWidth(Width)
        Width = math.clamp(Width, 48, MainFrame.Size.X.Offset - WindowInfo.MinContainerWidth - 1)
        DividerLine.Position = UDim2.fromOffset(Width, 0)
        TitleHolder.Size = UDim2.new(0, Width, 1, 0)
        RightWrapper.Size = UDim2.new(1, -Width - 57 - 1, 1, -16)
        Tabs.Size = UDim2.new(0, Width, 1, -70)
        Container.Size = UDim2.new(1, -Width - 1, 1, -70)
        if WindowInfo.EnableCompacting then
            ApplyCompact()
        end
    
        RefreshWindowTitleSize()
        if not IsCompact then
            LastExpandedWidth = Width
        end
    end
    function Window:ShowTabInfo(Name, Description)
        CurrentTabLabel.Text = Name
        CurrentTabDescription.Text = Description or ""
        CurrentTabDescription.Visible = typeof(Description) == "string" and Description ~= ""
        if IsDefaultSearchbarSize then
            SearchBox.Size = UDim2.fromScale(0.5, 1)
        end
        CurrentTabInfo.Visible = true
    end
    function Window:HideTabInfo()
        CurrentTabInfo.Visible = false
        if IsDefaultSearchbarSize then
            SearchBox.Size = UDim2.fromScale(1, 1)
        end
    end
    local function CreateTab(ParentTab, ...)
        local Name = nil
]==],
        Replace = [==[
            Library.TabSwipeFrom = TabSwipeFrom
        end
    end

    --// Layout Zones: Header / Tabs / SubTabs can be moved around the window \\--
    local TOPBAR_HEIGHT = 49
    local BOTTOMBAR_HEIGHT = 21
    local TAB_BUTTON_HEIGHT = 40
    local SUBTAB_BUTTON_HEIGHT = 28
    local STACK_BUTTON_HEIGHT = 54 -- horizontal bars with labels: icon on top, label underneath
    local STACK_MIN_WIDTH = 56
    local STACK_LABEL_SIZE = 12

    local ZoneLists = {
        Header = { "Top", "TopOut", "LeftOut", "RightOut", "BottomOut" },
        Tabs = { "Left", "Right", "Top", "Bottom", "LeftOut", "RightOut", "TopOut", "BottomOut" },
        SubTabs = { "Top", "Bottom", "Left", "Right", "TopOut", "BottomOut", "LeftOut", "RightOut" },
    }
    local ZoneDefaults = { Header = "Top", Tabs = "Left", SubTabs = "Top" }
    local BlockOrder = { "Header", "Tabs", "SubTabs" }

    local function MatchZone(Block, Zone)
        if typeof(Zone) ~= "string" then
            return nil
        end

        local Lower = string.lower(Zone)
        for _, Allowed in ZoneLists[Block] do
            if string.lower(Allowed) == Lower then
                return Allowed
            end
        end

        return nil
    end

    local Zones = {
        Header = MatchZone("Header", WindowInfo.HeaderZone) or ZoneDefaults.Header,
        Tabs = MatchZone("Tabs", WindowInfo.TabsZone) or ZoneDefaults.Tabs,
        SubTabs = MatchZone("SubTabs", WindowInfo.SubTabsZone) or ZoneDefaults.SubTabs,
    }

    local function ZoneSide(Zone)
        return (string.gsub(Zone, "Out$", ""))
    end
    local function ZoneIsOut(Zone)
        return string.sub(Zone, -3) == "Out"
    end
    local function SideIsVertical(Side)
        return Side == "Left" or Side == "Right"
    end
    local function Rect(X, Y, W, H)
        return { X = X, Y = Y, W = W, H = H }
    end

    local LayoutState = {
        AnimEnd = 0,
        Rects = {},
        TitleAvail = nil,
        HeaderVertical = false,
        PendingHorizontal = nil,
    }
    local TabsHorizontal = false
    local ToggleVisible = false
    local InfoDescriptionWanted = false
    local TabsList = Tabs:FindFirstChildOfClass("UIListLayout")
    local HeaderList = TitleHolder:FindFirstChildOfClass("UIListLayout")
    local RightList = RightWrapper:FindFirstChildOfClass("UIListLayout")
    local InfoFlex = CurrentTabInfo:FindFirstChildOfClass("UIFlexItem")
    local SearchFlex = SearchBox:FindFirstChildOfClass("UIFlexItem")

    local TabLabelX = TabButtonsStyle.IconSize > 0 and (TabButtonsStyle.IconSize + 12) or 30
    local CompactButtonWidth = math.max(TAB_BUTTON_HEIGHT, TabButtonsStyle.IconSize > 0 and (TabButtonsStyle.IconSize + 16) or 0)

    --// Tween helper (one tween per property so different properties of one object never cancel each other) \\--
    local TweenSlots = setmetatable({}, { __mode = "k" })
    local BackInfo = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

    local function AnimationsOn()
        return Library.Animations ~= nil and Library.Animations.Layout == true
    end

    local function Put(Object, Properties, Time, Info, Force)
        local Slot = TweenSlots[Object]
        if not Slot then
            Slot = {}
            TweenSlots[Object] = Slot
        end

        for Property, Value in Properties do
            local Old = Slot[Property]
            if Old then
                StopTween(Old, true)
                Slot[Property] = nil
            end

            if Time > 0 and (Force or AnimationsOn()) then
                local Tween = TweenService:Create(
                    Object,
                    Info or TweenInfo.new(Time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
                    { [Property] = Value }
                )
                Slot[Property] = Tween
                Tween.Completed:Once(function()
                    if Slot[Property] == Tween then
                        Slot[Property] = nil
                    end
                end)
                Tween:Play()
            else
                Object[Property] = Value
            end
        end
    end

    --// Sidebar tab buttons \\--
    local function HorizontalButtonHeight()
        return IsCompact and TAB_BUTTON_HEIGHT or STACK_BUTTON_HEIGHT
    end

    local function HBarHeight()
        return math.max(HorizontalButtonHeight() + TabButtonsStyle.Padding * 2, 44)
    end

    local function EntryShowsLabel(Entry)
        return (not IsCompact) or Entry.Icon == nil
    end

    local function EntryWidth(Entry)
        if not IsCompact then
            -- icon over label
            return math.max(STACK_MIN_WIDTH, (Entry.TextWidthSmall or (Entry.TextWidth or 0) * 0.75) + 24)
        end

        if EntryShowsLabel(Entry) then
            return math.max(CompactButtonWidth, 24 + (Entry.Icon and TabLabelX or 0) + (Entry.TextWidth or 0) + 2)
        end

        return CompactButtonWidth
    end

    local function EntryIsListed(Entry)
        return Entry.Button ~= nil and Entry.Button.Parent == Tabs and Entry.Button.Visible
    end

    local function StyleTabEntry(Entry)
        local Button = Entry.Button
        if not (Button and Button.Parent) then
            return
        end

        local Icon, Label, Padding = Entry.Icon, Entry.Label, Entry.Padding
        local ShowLabel = EntryShowsLabel(Entry)
        local Stacked = TabsHorizontal and not IsCompact
        local IconSize = TabButtonsStyle.IconSize > 0 and TabButtonsStyle.IconSize or 22

        if Stacked then
            Padding.PaddingTop = UDim.new(0, 6)
            Padding.PaddingBottom = UDim.new(0, 6)
            Padding.PaddingLeft = UDim.new(0, 8)
            Padding.PaddingRight = UDim.new(0, 8)

            Label.Visible = true
            Label.TextSize = STACK_LABEL_SIZE
            Label.TextXAlignment = Enum.TextXAlignment.Center
            if Icon then
                Label.Position = UDim2.fromOffset(0, IconSize + 3)
                Label.Size = UDim2.new(1, 0, 0, 14)

                Icon.SizeConstraint = Enum.SizeConstraint.RelativeXY
                Icon.Size = UDim2.fromOffset(IconSize, IconSize)
                Icon.AnchorPoint = Vector2.new(0.5, 0)
                Icon.Position = UDim2.fromScale(0.5, 0)
            else
                Label.Position = UDim2.fromOffset(0, 0)
                Label.Size = UDim2.fromScale(1, 1)
            end
        else
            Padding.PaddingTop = UDim.new(0, ShowLabel and 11 or 6)
            Padding.PaddingBottom = UDim.new(0, ShowLabel and 11 or 6)
            Padding.PaddingLeft = UDim.new(0, ShowLabel and 12 or 6)
            Padding.PaddingRight = UDim.new(0, ShowLabel and 12 or 6)

            Label.Visible = ShowLabel
            Label.TextSize = 16
            Label.TextXAlignment = Enum.TextXAlignment.Left
            Label.Position = UDim2.fromOffset(Icon and TabLabelX or 0, 0)
            Label.Size = UDim2.new(1, -(Icon and TabLabelX or 0), 1, 0)

            if Icon then
                if TabButtonsStyle.IconSize > 0 then
                    Icon.SizeConstraint = Enum.SizeConstraint.RelativeXY
                    Icon.Size = UDim2.fromOffset(IconSize, IconSize)
                    if ShowLabel then
                        Icon.AnchorPoint = Vector2.new(0, 0.5)
                        Icon.Position = UDim2.fromScale(0, 0.5)
                    else
                        Icon.AnchorPoint = Vector2.new(0.5, 0.5)
                        Icon.Position = UDim2.fromScale(0.5, 0.5)
                    end
                else
                    Icon.AnchorPoint = Vector2.zero
                    Icon.Position = UDim2.fromScale(0, 0)
                    Icon.Size = UDim2.fromScale(1, 1)
                    Icon.SizeConstraint = ShowLabel and Enum.SizeConstraint.RelativeYY or Enum.SizeConstraint.RelativeXY
                end
            end
        end

        if TabsHorizontal then
            Button.Size = UDim2.fromOffset(EntryWidth(Entry), HorizontalButtonHeight())
        else
            Button.Size = UDim2.new(1, 0, 0, TAB_BUTTON_HEIGHT)
        end

        local Indicator = Entry.Indicator
        if Indicator then
            if TabsHorizontal then
                Indicator.AnchorPoint = Vector2.new(0.5, 0)
                Indicator.Position = UDim2.new(0.5, 0, 1, TabButtonsStyle.Padding >= TabButtonsStyle.IndicatorWidth + 2 and 2 or -TabButtonsStyle.IndicatorWidth)
                Indicator.Size = UDim2.fromOffset(TabButtonsStyle.IndicatorHeight, TabButtonsStyle.IndicatorWidth)
            else
                Indicator.AnchorPoint = Vector2.new(1, 0.5)
                Indicator.Position = UDim2.new(0, -2, 0.5, 0)
                Indicator.Size = UDim2.fromOffset(TabButtonsStyle.IndicatorWidth, TabButtonsStyle.IndicatorHeight)
            end
        end
    end

    local function MaxExpandedEntryWidth()
        local Max = 0
        for _, Entry in Library.TabButtons do
            if EntryIsListed(Entry) then
                Max = math.max(Max, 24 + (Entry.Icon and TabLabelX or 0) + (Entry.TextWidth or 0) + 2)
            end
        end

        return Max
    end

    local function OutVerticalWidth()
        if IsCompact then
            return WindowInfo.SidebarCompactWidth
        end

        return math.clamp(MaxExpandedEntryWidth() + TabButtonsStyle.Padding * 2, WindowInfo.MinSidebarWidth, 280)
    end

    local function TabsContentLength(Horizontal)
        local Count, Total = 0, 0
        for _, Entry in Library.TabButtons do
            if EntryIsListed(Entry) then
                Count += 1
                Total += Horizontal and EntryWidth(Entry) or TAB_BUTTON_HEIGHT
            end
        end

        if ToggleVisible then
            Count += 1
            Total += Horizontal and 28 or 24
        end

        return Total + math.max(Count - 1, 0) * TabButtonsStyle.Gap + TabButtonsStyle.Padding * 2 + 4 -- a little slack so rounding can never create a 1px scroll range
    end

    --// Compact toggle (shown when the tabs bar has no resizable divider) \\--
    local CompactToggle = New("TextButton", {
        BackgroundColor3 = "MainColor",
        BackgroundTransparency = 1,
        LayoutOrder = 1000000,
        Size = UDim2.new(1, 0, 0, 24),
        Text = "",
        Visible = false,
        Parent = Tabs,
    })
    New("UICorner", {
        CornerRadius = UDim.new(0, TabButtonsStyle.CornerRadius),
        Parent = CompactToggle,
    })
    local CompactToggleIcon = Library:CreateIcon(ArrowIcon, {
        AnchorPoint = Vector2.new(0.5, 0.5),
        ImageColor3 = "FontColor",
        ImageTransparency = 0.5,
        Position = UDim2.fromScale(0.5, 0.5),
        Rotation = 90,
        Size = UDim2.fromOffset(14, 14),
        Parent = CompactToggle,
    })
    CompactToggle.MouseEnter:Connect(function()
        TweenIcon(CompactToggleIcon, { ImageTransparency = 0 })
    end)
    CompactToggle.MouseLeave:Connect(function()
        TweenIcon(CompactToggleIcon, { ImageTransparency = 0.5 })
    end)
    CompactToggle.MouseButton1Click:Connect(function()
        Window:SetCompact(not IsCompact, true)
    end)

    local function StyleCompactToggle()
        CompactToggle.Visible = ToggleVisible
        CompactToggle.Size = TabsHorizontal and UDim2.fromOffset(28, HorizontalButtonHeight()) or UDim2.new(1, 0, 0, 24)
        CompactToggleIcon.Rotation = IsCompact and 90 or -90
    end

    local function SetTabsOrientation(Horizontal)
        TabsHorizontal = Horizontal
        LayoutState.PendingHorizontal = nil

        TabsList.FillDirection = Horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
        TabsList.HorizontalAlignment = Horizontal and Enum.HorizontalAlignment.Center or Enum.HorizontalAlignment.Left
        Tabs.AutomaticCanvasSize = Horizontal and Enum.AutomaticSize.X or Enum.AutomaticSize.Y
        Tabs.ScrollingDirection = Horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
        Tabs.CanvasPosition = Vector2.zero

        for _, Entry in Library.TabButtons do
            StyleTabEntry(Entry)
        end
        StyleCompactToggle()
    end

    local function ApplyCompact()
        IsCompact = SidebarWidth == WindowInfo.SidebarCompactWidth
        if WindowInfo.DisableCompactingSnap then
            IsCompact = SidebarWidth <= WindowInfo.CompactWidthActivation
        end

        WindowTitle.Visible = not IsCompact
        if not WindowInfo.Icon then
            WindowIcon.Visible = IsCompact
        end

        for _, Entry in Library.TabButtons do
            StyleTabEntry(Entry)
        end
        StyleCompactToggle()
    end

    function Window:IsSidebarCompacted()
        return IsCompact
    end

    --// Blocks \\--
    local Blocks = {}
    local function CreateBlock(Name, InsideTransparency)
        local Holder = New("Frame", {
            BackgroundColor3 = "BackgroundColor",
            BackgroundTransparency = InsideTransparency,
            Name = "Block" .. Name,
            Size = UDim2.fromOffset(10, 10),
            Visible = false,
            ZIndex = 5,
            Parent = MainFrame,
        })
        local Corner = New("UICorner", {
            CornerRadius = UDim.new(0, 0),
            Parent = Holder,
        })
        local Outline = New("UIStroke", {
            Color = "OutlineColor",
            Thickness = 1,
            Transparency = 1,
            ZIndex = 2,
            Parent = Holder,
        })
        local Shadow = New("UIStroke", {
            Color = "DarkColor",
            Thickness = 1.5,
            Transparency = 1,
            ZIndex = 1,
            Parent = Holder,
        })

        local Fade = New("CanvasGroup", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(1, 1),
            Parent = Holder,
        })
        local FadeCorner = New("UICorner", {
            CornerRadius = UDim.new(0, 0),
            Parent = Fade,
        })
        local FadeScale = New("UIScale", {
            Parent = Fade,
        })

        local Block = {
            Name = Name,
            Holder = Holder,
            Corner = Corner,
            Outline = Outline,
            Shadow = Shadow,
            Fade = Fade,
            FadeCorner = FadeCorner,
            FadeScale = FadeScale,
            InsideTransparency = InsideTransparency,
            Present = nil,
            PresenceToken = 0,
        }
        Blocks[Name] = Block
        return Block
    end

    CreateBlock("Header", 1)
    CreateBlock("Tabs", 0)
    CreateBlock("SubTabs", 1)

    Tabs.Parent = Blocks.Tabs.Fade
    Tabs.Position = UDim2.fromScale(0, 0)
    Tabs.Size = UDim2.fromScale(1, 1)
    Tabs.BackgroundTransparency = 1

    local Hint = New("Frame", {
        BackgroundColor3 = "AccentColor",
        BackgroundTransparency = 1,
        Interactable = false,
        Size = UDim2.fromOffset(10, 10),
        Visible = false,
        ZIndex = 40,
        Parent = MainFrame,
    })
    table.insert(
        Library.Corners,
        New("UICorner", {
            CornerRadius = UDim.new(0, Library.CornerRadius),
            Parent = Hint,
        })
    )
    local HintStroke = New("UIStroke", {
        Color = "AccentColor",
        Thickness = 1.5,
        Transparency = 1,
        Parent = Hint,
    })

    local function SetCorners(Corner, TL, TR, BL, BR, Time)
        Put(Corner, {
            TopLeftRadius = UDim.new(0, TL),
            TopRightRadius = UDim.new(0, TR),
            BottomLeftRadius = UDim.new(0, BL),
            BottomRightRadius = UDim.new(0, BR),
        }, Time)
    end

    -- Mode: "inside" (docked in the window), "group" (a section of a merged outside panel), "float" (being dragged)
    local function StyleBlock(Name, Mode, Time, RoundTL, RoundTR)
        local Block = Blocks[Name]
        local Radius = Library.CornerRadius
        local TL, TR, BL, BR = 0, 0, 0, 0
        local Background, Stroke = 1, 1

        if Mode == "inside" then
            Background = Block.InsideTransparency
            TL = RoundTL and Radius or 0
            TR = RoundTR and Radius or 0
        elseif Mode == "float" then
            Background, Stroke = 0, 0
            TL, TR, BL, BR = Radius, Radius, Radius, Radius
        end

        Put(Block.Holder, { BackgroundTransparency = Background }, Time)
        Put(Block.Outline, { Transparency = Stroke }, Time)
        Put(Block.Shadow, { Transparency = Stroke }, Time)
        SetCorners(Block.Corner, TL, TR, BL, BR, Time)
        SetCorners(Block.FadeCorner, TL, TR, BL, BR, Time)
    end

    --// Merged outside panels: blocks sharing one outside edge are drawn as ONE panel with divider lines \--
    local PanelFrames = {}
    local function CreatePanel(Side)
        local Holder = New("Frame", {
            BackgroundColor3 = "BackgroundColor",
            BackgroundTransparency = 1,
            Name = "Panel" .. Side,
            Size = UDim2.fromOffset(10, 10),
            Visible = false,
            ZIndex = 4,
            Parent = MainFrame,
        })
        local Corner = New("UICorner", {
            TopLeftRadius = UDim.new(0, 0),
            TopRightRadius = UDim.new(0, 0),
            BottomLeftRadius = UDim.new(0, 0),
            BottomRightRadius = UDim.new(0, 0),
            Parent = Holder,
        })
        local Outline = New("UIStroke", {
            Color = "OutlineColor",
            Thickness = 1,
            Transparency = 1,
            ZIndex = 2,
            Parent = Holder,
        })
        local Shadow = New("UIStroke", {
            Color = "DarkColor",
            Thickness = 1.5,
            Transparency = 1,
            ZIndex = 1,
            Parent = Holder,
        })

        local Dividers = {}
        for Index = 1, 2 do
            Dividers[Index] = New("Frame", {
                BackgroundColor3 = "OutlineColor",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 1),
                Visible = false,
                ZIndex = 2,
                Parent = Holder,
            })
        end

        PanelFrames[Side] = {
            Side = Side,
            Holder = Holder,
            Corner = Corner,
            Outline = Outline,
            Shadow = Shadow,
            Dividers = Dividers,
            Present = false,
            Token = 0,
        }
    end
    for _, Side in { "Top", "Bottom", "Left", "Right" } do
        CreatePanel(Side)
    end

    local function PanelAlpha(Panel, Alpha, Time)
        Put(Panel.Holder, { BackgroundTransparency = Alpha }, Time)
        Put(Panel.Outline, { Transparency = Alpha }, Time)
        Put(Panel.Shadow, { Transparency = Alpha }, Time)
        for _, Divider in Panel.Dividers do
            Put(Divider, { BackgroundTransparency = Alpha }, Time)
        end
    end

    local function SetPanelPresence(Panel, Show, Time)
        if Panel.Present == Show then
            return
        end

        Panel.Present = Show
        Panel.Token += 1
        local Token = Panel.Token
        local Animated = Time > 0 and AnimationsOn()

        if Show then
            Panel.Holder.Visible = true
            if Animated then
                PanelAlpha(Panel, 1, 0)
                PanelAlpha(Panel, 0, 0.25)
            else
                PanelAlpha(Panel, 0, 0)
            end
        elseif Animated then
            PanelAlpha(Panel, 1, 0.15)
            task.delay(0.17, function()
                if Panel.Token == Token and not Library.Unloaded then
                    Panel.Holder.Visible = false
                end
            end)
        else
            PanelAlpha(Panel, 1, 0)
            Panel.Holder.Visible = false
        end
    end

    local function SetPresence(Name, Show, Time)
        local Block = Blocks[Name]
        if Block.Present == Show then
            return
        end

        Block.Present = Show
        Block.PresenceToken += 1
        local Token = Block.PresenceToken
        local Animated = Time > 0 and AnimationsOn()

        if Show then
            Block.Holder.Visible = true
            if Animated then
                Block.Fade.GroupTransparency = 1
                Block.FadeScale.Scale = 0.85
                Put(Block.Fade, { GroupTransparency = 0 }, 0.22)
                Put(Block.FadeScale, { Scale = 1 }, 0.4, BackInfo)
            else
                Put(Block.Fade, { GroupTransparency = 0 }, 0)
                Put(Block.FadeScale, { Scale = 1 }, 0)
            end
        elseif Animated then
            Put(Block.Fade, { GroupTransparency = 1 }, 0.14)
            task.delay(0.16, function()
                if Block.PresenceToken == Token and not Library.Unloaded then
                    Block.Holder.Visible = false
                end
            end)
        else
            Block.Holder.Visible = false
        end
    end

    --// Header: the whole top bar (logo, title, page header, search) moves as one block \\--
    local ApplyTitleWidth = function()
        local Width = math.min(TitleNaturalWidth, LayoutState.TitleAvail or TitleNaturalWidth)
        WindowTitle.Size = UDim2.new(0, Width, 1, 0)
    end

    local function ApplySearchSize(Vertical)
        if Vertical then
            SearchBox.Size = UDim2.new(1, 0, 0, 32)
        elseif IsDefaultSearchbarSize then
            SearchBox.Size = CurrentTabInfo.Visible and UDim2.fromScale(0.5, 1) or UDim2.fromScale(1, 1)
        else
            SearchBox.Size = WindowInfo.SearchbarSize
        end
    end

    -- compact vertical header: the search box is replaced by a button that expands the panel and focuses the search
    local HeaderSearchButton = New("TextButton", {
        AnchorPoint = Vector2.new(0.5, 0),
        BackgroundColor3 = "MainColor",
        Position = UDim2.new(0.5, 0, 0, 54),
        Size = UDim2.fromOffset(34, 32),
        Text = "",
        Visible = false,
        Parent = TopBar,
    })
    table.insert(
        Library.Corners,
        New("UICorner", {
            CornerRadius = UDim.new(0, Library.CornerRadius / 2),
            Parent = HeaderSearchButton,
        })
    )
    New("UIStroke", {
        Color = "OutlineColor",
        Parent = HeaderSearchButton,
    })
    local HeaderSearchIcon = Library:CreateIcon(Library:GetIcon("search"), {
        AnchorPoint = Vector2.new(0.5, 0.5),
        ImageColor3 = "FontColor",
        ImageTransparency = 0.5,
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(16, 16),
        Parent = HeaderSearchButton,
    })
    HeaderSearchButton.MouseEnter:Connect(function()
        TweenIcon(HeaderSearchIcon, { ImageTransparency = 0 })
    end)
    HeaderSearchButton.MouseLeave:Connect(function()
        TweenIcon(HeaderSearchIcon, { ImageTransparency = 0.5 })
    end)
    HeaderSearchButton.MouseButton1Click:Connect(function()
        Window:SetCompact(false, true)
        task.delay(WindowInfo.LayoutAnimationTime + 0.05, function()
            if not Library.Unloaded then
                SearchBox:CaptureFocus()
            end
        end)
    end)

    local function ApplyHeaderLayout(Out, Vertical, TitleW, Time, Chip)
        LayoutState.HeaderVertical = Vertical
        local InfoVisible = CurrentTabInfo.Visible

        -- while the header is being dragged only the logo and title follow the cursor (a full window-wide bar would cover everything)
        if TopMoveIcon then
            TopMoveIcon.Visible = not Vertical and not Chip
        end

        CurrentTabDescription.Visible = InfoDescriptionWanted and not Vertical
        ApplySearchSize(Vertical)

        if Vertical then
            if RightList then
                RightList.FillDirection = Enum.FillDirection.Vertical
                RightList.Padding = UDim.new(0, 6)
                RightList.VerticalAlignment = Enum.VerticalAlignment.Top
            end
            if InfoFlex then
                InfoFlex.FlexMode = Enum.UIFlexMode.None
            end
            if SearchFlex then
                SearchFlex.FlexMode = Enum.UIFlexMode.None
            end

            CurrentTabInfo.Size = UDim2.new(1, 0, 0, 30)
            RightWrapper.AnchorPoint = Vector2.zero
            RightWrapper.Position = UDim2.fromOffset(8, 52)
            RightWrapper.Size = UDim2.new(1, -16, 0, (InfoVisible and 36 or 0) + 32)
            RightWrapper.Visible = not IsCompact and not Chip
            HeaderSearchButton.Visible = IsCompact and not Chip

            TitleHolder.Position = UDim2.fromOffset(0, 0)
            Put(TitleHolder, { Size = UDim2.new(1, 0, 0, 48) }, Time)
        else
            if RightList then
                RightList.FillDirection = Enum.FillDirection.Horizontal
                RightList.Padding = UDim.new(0, 8)
                RightList.VerticalAlignment = Enum.VerticalAlignment.Center
            end
            if InfoFlex then
                InfoFlex.FlexMode = Enum.UIFlexMode.Grow
            end
            if SearchFlex then
                SearchFlex.FlexMode = Enum.UIFlexMode.Shrink
            end

            CurrentTabInfo.Size = UDim2.fromScale(0.5, 1)
            RightWrapper.AnchorPoint = Vector2.new(1, 0.5)
            RightWrapper.Position = UDim2.new(1, -49, 0.5, 0)
            RightWrapper.Visible = not Chip
            HeaderSearchButton.Visible = false

            Put(RightWrapper, {
                Size = UDim2.new(1, -(TitleW + 57 + 1) - (Out and 6 or 0), 1, -16),
            }, Time)
            TitleHolder.Position = UDim2.fromOffset(0, 0)
            Put(TitleHolder, { Size = UDim2.new(0, TitleW, 1, 0) }, Time)
        end
    end

    -- the container corners touch the window corners when the top bar has moved away
    local ContainerCorner = New("UICorner", {
        TopLeftRadius = UDim.new(0, 0),
        TopRightRadius = UDim.new(0, 0),
        BottomLeftRadius = UDim.new(0, 0),
        BottomRightRadius = UDim.new(0, 0),
        Parent = Container,
    })

    --// Sub tabs \\--
    local function SubEntryWidth(SubTab)
        return 16 + (SubTab.HasIcon and 22 or 0) + (SubTab.TextWidth or 0) + 2
    end

    local function SubBarWidth(Tab)
        local Max = 0
        for _, SubTab in Tab.SubTabs do
            if SubTab.Button and SubTab.Button.Visible then
                Max = math.max(Max, SubEntryWidth(SubTab))
            end
        end

        return math.clamp(Max + 8, 96, 220)
    end

    local function SubOutSize(Tab, Vertical)
        local Count, Total = 0, 0
        for _, SubTab in Tab.SubTabs do
            if SubTab.Button and SubTab.Button.Visible then
                Count += 1
                Total += Vertical and SUBTAB_BUTTON_HEIGHT or SubEntryWidth(SubTab)
            end
        end

        local Gaps = math.max(Count - 1, 0)
        if Vertical then
            return Vector2.new(SubBarWidth(Tab) + 6, Total + Gaps * 4 + 12)
        end

        return Vector2.new(math.max(Total + Gaps * 8 + 12, 90), 36)
    end

    -- Flat: no per-button border, the active button gets a soft highlight (vertical lists and outside panels).
    -- Pill: the library's original bordered buttons (horizontal bars inside the window).
    local function StyleSubButton(SubTab, Vertical, Flat)
        local Button = SubTab.Button
        if not Button then
            return
        end

        SubTab.Flat = Flat
        local ActiveSub = SubTab.ParentTab ~= nil and SubTab.ParentTab.ActiveSubTab == SubTab
        Button.BackgroundTransparency = (Flat and not ActiveSub) and 1 or 0
        if SubTab.Stroke then
            SubTab.Stroke.Transparency = (Flat and not ActiveSub) and 1 or 0
        end

        if Vertical then
            Button.AutomaticSize = Enum.AutomaticSize.None
            Button.Size = UDim2.new(1, 0, 0, SUBTAB_BUTTON_HEIGHT)
        else
            Button.AutomaticSize = Enum.AutomaticSize.X
            Button.Size = UDim2.fromScale(0, 1)
        end

        if SubTab.ButtonLayout then
            SubTab.ButtonLayout.HorizontalAlignment = Vertical and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Center
        end
    end

    local AttachBlockDrag

    local function LayoutSubTabBar(Tab)
        local Bar, Line, Holder = Tab.SubTabBar, Tab.SubTabLine, Tab.SubTabHolder
        if not (Bar and Line and Holder and Tab.SubTabList) then
            return
        end

        if not Tab.LayoutDragBound then
            Tab.LayoutDragBound = true
            AttachBlockDrag("SubTabs", Bar)
        end

        local Zone = Zones.SubTabs
        local Side, Out = ZoneSide(Zone), ZoneIsOut(Zone)
        local Vertical = SideIsVertical(Side)
        local Active = Library.ActiveTab == Tab

        Tab.SubTabList.FillDirection = Vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
        Tab.SubTabList.Padding = UDim.new(0, Vertical and 4 or 8)
        Bar.AutomaticCanvasSize = Vertical and Enum.AutomaticSize.Y or Enum.AutomaticSize.X
        Bar.ScrollingDirection = Vertical and Enum.ScrollingDirection.Y or Enum.ScrollingDirection.X
        local Flat = Out or Vertical
        for _, SubTab in Tab.SubTabs do
            StyleSubButton(SubTab, Vertical, Flat)
        end

        if Out then
            Line.Visible = false
            Holder.Position = UDim2.fromOffset(0, 0)
            Holder.Size = UDim2.fromScale(1, 1)

            if Active then
                Bar.Parent = Blocks.SubTabs.Fade
                Bar.Position = UDim2.fromOffset(0, 0)
                Bar.Size = UDim2.fromScale(1, 1)
            else
                Bar.Parent = Tab.Container
            end

            return
        end

        Bar.Parent = Tab.Container
        Line.Visible = true

        if Side == "Bottom" then
            Bar.Position = UDim2.new(0, 2, 1, -36)
            Bar.Size = UDim2.new(1, -4, 0, 30)
            Line.Position = UDim2.new(0, -6, 1, -41)
            Line.Size = UDim2.new(1, 12, 0, 1)
            Holder.Position = UDim2.fromOffset(0, 0)
            Holder.Size = UDim2.new(1, 0, 1, -41)
        elseif Side == "Left" then
            local Width = SubBarWidth(Tab)
            Bar.Position = UDim2.fromOffset(2, 2)
            Bar.Size = UDim2.new(0, Width, 1, -4)
            Line.Position = UDim2.fromOffset(Width + 6, 0)
            Line.Size = UDim2.new(0, 1, 1, 0)
            Holder.Position = UDim2.fromOffset(Width + 9, 0)
            Holder.Size = UDim2.new(1, -(Width + 9), 1, 0)
        elseif Side == "Right" then
            local Width = SubBarWidth(Tab)
            Bar.Position = UDim2.new(1, -(Width + 2), 0, 2)
            Bar.Size = UDim2.new(0, Width, 1, -4)
            Line.Position = UDim2.new(1, -(Width + 8), 0, 0)
            Line.Size = UDim2.new(0, 1, 1, 0)
            Holder.Position = UDim2.fromOffset(0, 0)
            Holder.Size = UDim2.new(1, -(Width + 9), 1, 0)
        else
            Bar.Position = UDim2.fromOffset(2, 5)
            Bar.Size = UDim2.new(1, -4, 0, 30)
            Line.Position = UDim2.fromOffset(-6, 40)
            Line.Size = UDim2.new(1, 12, 0, 1)
            Holder.Position = UDim2.fromOffset(0, 41)
            Holder.Size = UDim2.new(1, 0, 1, -41)
        end
    end

    --// Orientation swap of the tabs list (fade out -> rebuild -> pop in) \\--
    local OrientToken = 0
    local function SwapTabsOrientation(Horizontal, Time)
        OrientToken += 1
        local Token = OrientToken

        if Time <= 0 or not AnimationsOn() then
            SetTabsOrientation(Horizontal)
            Put(Blocks.Tabs.Fade, { GroupTransparency = 0 }, 0)
            Put(Blocks.Tabs.FadeScale, { Scale = 1 }, 0)
            return
        end

        LayoutState.PendingHorizontal = Horizontal
        Put(Blocks.Tabs.Fade, { GroupTransparency = 1 }, 0.12)
        task.delay(0.13, function()
            if Token ~= OrientToken or Library.Unloaded then
                return
            end

            SetTabsOrientation(Horizontal)
            Blocks.Tabs.FadeScale.Scale = 0.92
            Put(Blocks.Tabs.FadeScale, { Scale = 1 }, 0.4, BackInfo)
            Put(Blocks.Tabs.Fade, { GroupTransparency = 0 }, 0.22)
        end)
    end

    --// Layout \\--
    function Window:ApplyLayout(Time, Skip)
        if Library.Unloaded then
            return
        end

        Time = Time or 0
        if Time > 0 then
            LayoutState.AnimEnd = os.clock() + Time
        end

        local MW, MH = MainFrame.Size.X.Offset, MainFrame.Size.Y.Offset
        local EffWidth = math.clamp(SidebarWidth, 48, math.max(48, MW - WindowInfo.MinContainerWidth - 1))
        local CompactW = WindowInfo.SidebarCompactWidth

        local TabsZone, HeaderZone, SubZone = Zones.Tabs, Zones.Header, Zones.SubTabs
        local TabsSide, TabsOut = ZoneSide(TabsZone), ZoneIsOut(TabsZone)
        local TabsHoriz = TabsSide == "Top" or TabsSide == "Bottom"
        local HeaderSide, HeaderOut = ZoneSide(HeaderZone), ZoneIsOut(HeaderZone)
        local HeaderVert = HeaderOut and SideIsVertical(HeaderSide)
        local SubSide, SubOut = ZoneSide(SubZone), ZoneIsOut(SubZone)
        local ActiveTab = Library.ActiveTab
        local SubActive = ActiveTab ~= nil and ActiveTab.HasSubTabs == true
        local BarH = HBarHeight()
        local TopH = HeaderOut and 0 or TOPBAR_HEIGHT -- the top bar is part of the header block: it leaves the window with it

        -- outside bars grow until the whole content fits, limited by the screen (not by the window) so they scroll only when they truly cannot
        local Camera = workspace.CurrentCamera
        local ViewSize = Camera and Camera.ViewportSize or Vector2.new(1920, 1080)
        local DPI = Library.DPIScale
        local ScreenW, ScreenH = ViewSize.X / DPI - 16, ViewSize.Y / DPI - 16

        ToggleVisible = WindowInfo.EnableCompacting and (TabsOut or TabsHoriz)

        if TabsHoriz ~= TabsHorizontal and LayoutState.PendingHorizontal ~= TabsHoriz then
            SwapTabsOrientation(TabsHoriz, Time)
        elseif Time <= 0 and LayoutState.PendingHorizontal ~= nil and LayoutState.PendingHorizontal == TabsHoriz then
            SwapTabsOrientation(TabsHoriz, 0)
        end
        StyleCompactToggle()

        --// Header metrics \\--
        local IconW = WindowInfo.IconSize.X.Offset
        local IconPart = (WindowIcon and WindowIcon.Visible) and (IconW + 6) or 0
        local TitlePart = WindowTitle.Visible and TitleNaturalWidth or 0
        local HeaderFitW = IsCompact and CompactW or math.max(CompactW, IconPart + TitlePart + 24)

        local HeaderTitleW
        if not HeaderOut and TabsZone == "Left" then
            HeaderTitleW = EffWidth
        else
            HeaderTitleW = HeaderFitW
        end

        local InfoVisible = CurrentTabInfo.Visible
        local HeaderVW = IsCompact and CompactW or math.max(WindowInfo.LayoutHeaderWidth, IconPart + TitlePart + 24)
        local HeaderVH = 48 + (IsCompact and (6 + 32 + 10) or (4 + (InfoVisible and 36 or 0) + 32 + 10))

        --// Inside rects and the space they take from the content area \\--
        local R = {}
        local InL, InR, InT, InB = 0, 0, TopH, BOTTOMBAR_HEIGHT
        R.Header = Rect(0, 0, HeaderTitleW, 48)

        if not TabsOut then
            if TabsSide == "Left" then
                R.Tabs = Rect(0, TopH, EffWidth, MH - TopH - BOTTOMBAR_HEIGHT)
                InL = EffWidth + 1
            elseif TabsSide == "Right" then
                R.Tabs = Rect(MW - EffWidth, TopH, EffWidth, MH - TopH - BOTTOMBAR_HEIGHT)
                InR = EffWidth + 1
            elseif TabsSide == "Top" then
                R.Tabs = Rect(0, TopH, MW, BarH)
                InT = TopH + BarH + 1
            else
                R.Tabs = Rect(0, MH - BOTTOMBAR_HEIGHT - BarH, MW, BarH)
                InB = BOTTOMBAR_HEIGHT + BarH + 1
            end
        end

        --// Outside groups: blocks on the same edge are merged into one panel \\--
        local Present = {
            Header = HeaderOut,
            Tabs = TabsOut,
            SubTabs = SubOut and SubActive,
        }
        local Groups = { Top = {}, Bottom = {}, Left = {}, Right = {} }
        for _, Name in BlockOrder do
            if Present[Name] then
                table.insert(Groups[ZoneSide(Zones[Name])], Name)
            end
        end

        local function SectionSize(Name, Horizontal)
            if Name == "Header" then
                if Horizontal then
                    return MW, 48
                end
                return HeaderVW, HeaderVH
            elseif Name == "Tabs" then
                if Horizontal then
                    return math.clamp(TabsContentLength(true), 90, math.max(ScreenW, 90)), BarH
                end
                return OutVerticalWidth(), math.clamp(TabsContentLength(false), 90, math.max(ScreenH, 90))
            end

            local Size = SubOutSize(ActiveTab, not Horizontal)
            return Size.X, Size.Y
        end

        local Gap = WindowInfo.LayoutOutGap
        local PanelRects = {}
        for Side, Names in Groups do
            if #Names == 0 then
                continue
            end

            local Horizontal = not SideIsVertical(Side)
            local Width, Total = 0, #Names - 1
            local Sections = {}
            for _, Name in Names do
                local W, H = SectionSize(Name, Horizontal)
                Width = math.max(Width, W)
                Total += H
                table.insert(Sections, { Name = Name, H = H })
            end

            if Horizontal and table.find(Names, "Header") then
                Width = math.min(math.max(MW, Width), math.max(ScreenW, MW))
            end

            if not Horizontal and Total > ScreenH then
                for _, Section in Sections do
                    if Section.Name == "Tabs" then
                        local Extra = Total - ScreenH
                        local NewH = math.max(90, Section.H - Extra)
                        Total -= Section.H - NewH
                        Section.H = NewH
                    end
                end
            end

            local PX, PY
            if Side == "Top" then
                PX, PY = (MW - Width) / 2, -Gap - Total
            elseif Side == "Bottom" then
                PX, PY = (MW - Width) / 2, MH + Gap
            elseif Side == "Left" then
                PX, PY = -Gap - Width, (MH - Total) / 2
            else
                PX, PY = MW + Gap, (MH - Total) / 2
            end

            -- keep the panel on screen along the edge it is docked to (only when the window position is known)
            if MainFrame.Visible then
                local WinPos = MainFrame.AbsolutePosition
                if Horizontal then
                    local AbsX = WinPos.X + PX * DPI
                    local MaxX = ViewSize.X - Width * DPI - 8
                    PX = (math.clamp(AbsX, 8, math.max(8, MaxX)) - WinPos.X) / DPI
                else
                    local AbsY = WinPos.Y + PY * DPI
                    local MaxY = ViewSize.Y - Total * DPI - 8
                    PY = (math.clamp(AbsY, 8, math.max(8, MaxY)) - WinPos.Y) / DPI
                end
            end

            local Y = PY
            local Dividers = {}
            for Index, Section in Sections do
                R[Section.Name] = Rect(PX, Y, Width, Section.H)
                Y += Section.H
                if Index < #Sections then
                    table.insert(Dividers, Y - PY)
                    Y += 1
                end
            end

            PanelRects[Side] = { Rect = Rect(PX, PY, Width, Total), Dividers = Dividers }
        end

        -- inside sub tab bars live in the tab container; give them a rect so they can be grabbed and previewed
        if SubActive and not SubOut then
            local CX, CY = InL + 6, InT
            local CW, CH = math.max(MW - InL - InR - 12, 0), math.max(MH - InT - InB, 0)
            if SubSide == "Bottom" then
                R.SubTabs = Rect(CX + 2, CY + CH - 36, math.max(CW - 4, 0), 30)
            elseif SubSide == "Left" then
                R.SubTabs = Rect(CX + 2, CY + 2, SubBarWidth(ActiveTab), math.max(CH - 4, 0))
            elseif SubSide == "Right" then
                local Width = SubBarWidth(ActiveTab)
                R.SubTabs = Rect(CX + CW - (Width + 2), CY + 2, Width, math.max(CH - 4, 0))
            else
                R.SubTabs = Rect(CX + 2, CY + 5, math.max(CW - 4, 0), 30)
            end
        end
        LayoutState.Rects = R

        --// Content area (its corners follow the window corners when nothing covers them) \\--
        Put(Container, {
            Position = UDim2.new(1, -InR, 0, InT),
            Size = UDim2.new(1, -(InL + InR), 1, -(InT + InB)),
        }, Time)
        local TopTouch = TopH == 0
        local Radius = Library.CornerRadius
        SetCorners(
            ContainerCorner,
            (TopTouch and InT == 0 and InL == 0) and Radius or 0,
            (TopTouch and InT == 0 and InR == 0) and Radius or 0,
            0,
            0,
            Time
        )

        --// Top bar = header block \\--
        local HeaderTarget = HeaderOut and Blocks.Header.Fade or MainFrame
        if TopBar.Parent ~= HeaderTarget then
            TopBar.Parent = HeaderTarget
        end
        TopBar.Position = UDim2.fromOffset(0, 0)
        if HeaderOut then
            TopBar.Size = UDim2.fromScale(1, 1)
        else
            TopBar.Size = UDim2.new(1, 0, 0, 48)
        end
        if TopLine then
            TopLine.Visible = not HeaderOut
        end

        LayoutState.TitleAvail = math.max(0, (HeaderVert and HeaderVW or HeaderTitleW) - IconPart - 12)
        HeaderList.FillDirection = Enum.FillDirection.Horizontal
        ApplyHeaderLayout(HeaderOut, HeaderVert, HeaderTitleW, Time, Skip == "Header")
        ApplyTitleWidth()

        --// Divider between the tabs and the content \\--
        if not TabsOut and not TabsHoriz then
            local StartY = (TabsSide == "Left" and not HeaderOut) and 0 or TopH
            local X = TabsSide == "Left" and EffWidth or (MW - EffWidth - 1)
            DividerLine.Visible = true
            Put(DividerLine, {
                Position = UDim2.fromOffset(X, StartY),
                Size = UDim2.new(0, 1, 1, -(BOTTOMBAR_HEIGHT + StartY)),
            }, Time)
            if SidebarGrabber then
                SidebarGrabber.Visible = true
            end
        elseif not TabsOut then
            local Y = TabsSide == "Top" and (TopH + BarH) or (MH - BOTTOMBAR_HEIGHT - BarH - 1)
            DividerLine.Visible = true
            Put(DividerLine, {
                Position = UDim2.fromOffset(0, Y),
                Size = UDim2.new(1, 0, 0, 1),
            }, Time)
            if SidebarGrabber then
                SidebarGrabber.Visible = false
            end
        else
            DividerLine.Visible = false
        end

        --// Merged outside panels \\--
        for Side, Panel in PanelFrames do
            local Info = PanelRects[Side]
            if Info then
                local WasPresent = Panel.Present
                SetPanelPresence(Panel, true, Time)

                local PT = WasPresent and Time or 0
                local Placed = Info.Rect
                Put(Panel.Holder, {
                    Position = UDim2.fromOffset(Placed.X, Placed.Y),
                    Size = UDim2.fromOffset(Placed.W, Placed.H),
                }, PT)
                SetCorners(Panel.Corner, Radius, Radius, Radius, Radius, PT)

                for Index, Divider in Panel.Dividers do
                    local DividerY = Info.Dividers[Index]
                    if DividerY then
                        Divider.Visible = true
                        Put(Divider, { Position = UDim2.fromOffset(0, DividerY) }, PT)
                    else
                        Divider.Visible = false
                    end
                end
            else
                SetPanelPresence(Panel, false, Time)
            end
        end

        --// Blocks \\--
        for _, Name in BlockOrder do
            local Block = Blocks[Name]
            local IsPresent = Name == "Tabs" or Present[Name]
            local WasPresent = Block.Present
            local Placed = R[Name]

            SetPresence(Name, IsPresent, Time)

            if IsPresent and Placed then
                local Mode
                if Name == "Tabs" and not TabsOut then
                    Mode = "inside"
                elseif Skip == Name then
                    Mode = "float"
                else
                    Mode = "group"
                end

                local RoundTL = TopTouch and (TabsSide == "Left" or TabsSide == "Top")
                local RoundTR = TopTouch and (TabsSide == "Right" or TabsSide == "Top")
                StyleBlock(Name, Mode, Time, RoundTL, RoundTR)

                local PT = WasPresent and Time or 0
                if Skip == Name then
                    if Name == "Header" then
                        -- chip: just the logo and title
                        Put(Block.Holder, { Size = UDim2.fromOffset(HeaderFitW + 16, 48) }, Time)
                    else
                        Put(Block.Holder, { Size = UDim2.fromOffset(Placed.W, Placed.H) }, Time)
                    end
                else
                    Put(Block.Holder, {
                        Position = UDim2.fromOffset(Placed.X, Placed.Y),
                        Size = UDim2.fromOffset(Placed.W, Placed.H),
                    }, PT)
                end
            end
        end

        for _, Tab in Library.Tabs do
            if typeof(Tab) == "table" and Tab.HasSubTabs then
                LayoutSubTabBar(Tab)
            end
        end
    end

    -- relayout without cutting a running animation short: the remaining time is reused so nothing snaps
    function Window:ApplyLayoutSoft()
        Window:ApplyLayout(math.max(LayoutState.AnimEnd - os.clock(), 0))
    end

    local LayoutQueued = false
    local function QueueLayout()
        if LayoutQueued then
            return
        end

        LayoutQueued = true
        task.defer(function()
            LayoutQueued = false
            if not Library.Unloaded then
                Window:ApplyLayoutSoft()
            end
        end)
    end

    ApplyTitleSize = function()
        Window:ApplyLayoutSoft()
    end

    -- Hover: the button content slides a little (right in a vertical bar, up in a horizontal one) and grows slightly
    local HoverMoveInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local HoverGrowInfo = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    local HoverLeaveInfo = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

    local function BindTabHover(Entry)
        local Holder = Entry.Holder
        if not Holder then
            return
        end

        Holder.AnchorPoint = Vector2.new(0.5, 0.5)
        Holder.Position = UDim2.fromScale(0.5, 0.5)
        Entry.HoverScale = New("UIScale", {
            Parent = Holder,
        })

        local function SetHover(Hovering)
            if Window.Dragging then
                Hovering = false
            end

            local Enabled = Library.Animations ~= nil and Library.Animations.TabHover == true
            local Shift = Hovering and WindowInfo.TabHoverOffset or 0
            local OffsetX = TabsHorizontal and 0 or Shift
            local OffsetY = TabsHorizontal and (Hovering and -2 or 0) or 0

            Put(Holder, { Position = UDim2.new(0.5, OffsetX, 0.5, OffsetY) }, Enabled and WindowInfo.TabHoverTime or 0, Hovering and HoverMoveInfo or HoverLeaveInfo, Enabled)
            Put(Entry.HoverScale, { Scale = Hovering and WindowInfo.TabHoverScale or 1 }, Enabled and WindowInfo.TabHoverTime or 0, Hovering and HoverGrowInfo or HoverLeaveInfo, Enabled)
        end

        Entry.Button.MouseEnter:Connect(function()
            SetHover(true)
        end)
        Entry.Button.MouseLeave:Connect(function()
            SetHover(false)
        end)
    end

    local function RegisterSidebarTab(Entry)
        Entry.TextWidth = Library:GetTextBounds(Entry.Label.Text, Library.Scheme.Font, 16)
        Entry.TextWidthSmall = Library:GetTextBounds(Entry.Label.Text, Library.Scheme.Font, STACK_LABEL_SIZE)
        Entry.Label.TextTruncate = Enum.TextTruncate.AtEnd

        AttachBlockDrag("Tabs", Entry.Button)
        BindTabHover(Entry)
        table.insert(Library.TabButtons, Entry)

        StyleTabEntry(Entry)
        QueueLayout()
    end

    function Window:RefreshLayout()
        task.spawn(function()
            for _, Entry in Library.TabButtons do
                Entry.TextWidth = Library:GetTextBounds(Entry.Label.Text, Library.Scheme.Font, 16)
                Entry.TextWidthSmall = Library:GetTextBounds(Entry.Label.Text, Library.Scheme.Font, STACK_LABEL_SIZE)
            end

            for _, Tab in Library.Tabs do
                if typeof(Tab) == "table" and Tab.HasSubTabs then
                    for _, SubTab in Tab.SubTabs do
                        if SubTab.Button then
                            SubTab.TextWidth = Library:GetTextBounds(SubTab.Name, Library.Scheme.Font, 14)
                        end
                    end
                end
            end

            TitleNaturalWidth = Library:GetTextBounds(WindowTitle.Text, Library.Scheme.Font, WindowTitle.TextSize)
            Window:ApplyLayout(0)
        end)
    end

    function Window:RefreshLayoutStyle()
        Window:ApplyLayout(0)
    end

    --// Sidebar width / compact \\--
    function Window:SetCompact(State, Animate)
        Window:SetSidebarWidth(State and WindowInfo.SidebarCompactWidth or LastExpandedWidth, Animate)
    end

    function Window:GetSidebarWidth()
        return SidebarWidth
    end

    function Window:SetSidebarWidth(Width, Animate)
        local MinWidth = WindowInfo.SidebarCompactWidth
        Width = math.clamp(Width, MinWidth, math.max(MinWidth, MainFrame.Size.X.Offset - WindowInfo.MinContainerWidth - 1))
        SidebarWidth = Width

        local WasCompact = IsCompact
        if WindowInfo.EnableCompacting then
            ApplyCompact()
        end

        if not IsCompact then
            LastExpandedWidth = Width
        end

        local Animated = Animate == true and AnimationsOn()
        if Animated and WasCompact ~= IsCompact then
            -- the labels appear/disappear while the bar resizes: dip the bar so the swap never looks like a pop
            Blocks.Tabs.Fade.GroupTransparency = 0.55
            Put(Blocks.Tabs.Fade, { GroupTransparency = 0 }, 0.3)
        end

        Window:ApplyLayout(Animated and WindowInfo.LayoutAnimationTime or 0)
    end

    --// Zone API \\--
    function Window:GetZone(Block)
        return Zones[Block]
    end

    function Window:GetZoneList(Block)
        return ZoneLists[Block] and table.clone(ZoneLists[Block]) or nil
    end

    function Window:GetLayout()
        return table.clone(Zones)
    end

    function Window:SetZone(Block, Zone, Animate)
        if not ZoneLists[Block] then
            return false
        end

        local Matched = MatchZone(Block, Zone)
        if not Matched then
            return false
        end

        if Zones[Block] == Matched then
            return true
        end

        Zones[Block] = Matched
        Window:ApplyLayout(Animate == false and 0 or WindowInfo.LayoutAnimationTime)
        Library:SafeCallback(WindowInfo.LayoutChanged, Block, Matched)

        return true
    end

    function Window:SetLayout(Layout, Animate)
        if typeof(Layout) ~= "table" then
            return
        end

        local Changed = false
        for Block, Zone in Layout do
            local Matched = ZoneLists[Block] and MatchZone(Block, Zone)
            if Matched and Zones[Block] ~= Matched then
                Zones[Block] = Matched
                Changed = true
            end
        end

        if Changed then
            Window:ApplyLayout(Animate == false and 0 or WindowInfo.LayoutAnimationTime)
        end
    end

    --// Dragging \\--
    local Drag = nil
    Window.Dragging = nil
    Window.JustDragged = false

    local HintToken = 0
    local function HintShow(Placed)
        HintToken += 1

        if not Hint.Visible then
            Hint.Position = UDim2.fromOffset(Placed.X, Placed.Y)
            Hint.Size = UDim2.fromOffset(Placed.W, Placed.H)
            Hint.BackgroundTransparency = 1
            HintStroke.Transparency = 1
            Hint.Visible = true
        else
            Put(Hint, {
                Position = UDim2.fromOffset(Placed.X, Placed.Y),
                Size = UDim2.fromOffset(Placed.W, Placed.H),
            }, 0.2)
        end

        Put(Hint, { BackgroundTransparency = 0.86 }, 0.2)
        Put(HintStroke, { Transparency = 0.35 }, 0.2)
    end

    local function HintHide()
        HintToken += 1
        local Token = HintToken

        Put(Hint, { BackgroundTransparency = 1 }, 0.15)
        Put(HintStroke, { Transparency = 1 }, 0.15)
        task.delay(0.17, function()
            if HintToken == Token and not Library.Unloaded then
                Hint.Visible = false
            end
        end)
    end

    local function MouseLocal()
        return (Vector2.new(Mouse.X, Mouse.Y) - MainFrame.AbsolutePosition) / Library.DPIScale
    end

    local function NearestZone(Block, Point)
        local MW, MH = MainFrame.Size.X.Offset, MainFrame.Size.Y.Offset
        local Distances = {
            Left = Point.X,
            Right = MW - Point.X,
            Top = Point.Y,
            Bottom = MH - Point.Y,
        }

        local Best
        for Side, Value in Distances do
            if not Best or Value < Distances[Best] then
                Best = Side
            end
        end

        if Distances[Best] < 0 then
            return Best .. "Out"
        end

        if Block == "Header" then
            return "Top"
        end

        if Distances[Best] > 95 then
            return nil
        end

        return Best
    end

    local function BeginBlockDrag(Name)
        if Drag or not WindowInfo.EnableLayoutDrag or Library.ActiveDialog or not Library.Toggled then
            return
        end

        Drag = {
            Name = Name,
            Start = Vector2.new(Mouse.X, Mouse.Y),
            Active = false,
            Candidate = Zones[Name],
            Grab = Vector2.zero,
            Size = Vector2.zero,
        }
    end

    AttachBlockDrag = function(Name, Gui)
        Gui.InputBegan:Connect(function(Input: InputObject)
            if IsClickInput(Input) then
                BeginBlockDrag(Name)
            end
        end)
    end

    local function ActivateDrag()
        local Info = Drag
        local Placed = LayoutState.Rects[Info.Name]
        if not Placed then
            Drag = nil
            return
        end

        Info.Active = true
        Window.Dragging = Info.Name
        CloseMenus()

        local StartLocal = (Info.Start - MainFrame.AbsolutePosition) / Library.DPIScale
        Info.Size = Vector2.new(Placed.W, Placed.H)
        Info.Grab = Vector2.new(
            math.clamp(StartLocal.X - Placed.X, 0, Placed.W),
            math.clamp(StartLocal.Y - Placed.Y, 0, Placed.H)
        )

        local Block = Blocks[Info.Name]
        if Block.Holder.Visible then
            Block.Holder.ZIndex = 30
            StyleBlock(Info.Name, false, 0.15)
        end

        HintShow(Placed)
    end

    local function EndBlockDrag()
        if not Drag then
            return
        end

        local Info = Drag
        Drag = nil

        if not Info.Active then
            return
        end

        Window.Dragging = nil
        Window.JustDragged = true
        task.delay(0.1, function()
            Window.JustDragged = false
        end)

        Blocks[Info.Name].Holder.ZIndex = 5
        HintHide()
        Window:ApplyLayout(WindowInfo.LayoutAnimationTime)
        Library:SafeCallback(WindowInfo.LayoutChanged, Info.Name, Zones[Info.Name])
    end

    Library:GiveSignal(UserInputService.InputChanged:Connect(function(Input: InputObject)
        if not Drag or not IsMovementInput(Input) then
            return
        end

        if not Library.Toggled then
            EndBlockDrag()
            return
        end

        -- the release can be missed (focus lost / released outside the window): never leave a drag hanging
        if not Library.IsMobile and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            EndBlockDrag()
            return
        end

        if not Drag.Active then
            if (Vector2.new(Mouse.X, Mouse.Y) - Drag.Start).Magnitude < WindowInfo.LayoutDragThreshold then
                return
            end

            ActivateDrag()
            if not Drag then
                return
            end
        end

        local Info = Drag
        local Point = MouseLocal()
        local Zone = NearestZone(Info.Name, Point) or Info.Candidate

        if Zone ~= Info.Candidate then
            Info.Candidate = Zone
            Zones[Info.Name] = Zone
            Window:ApplyLayout(0.25, Info.Name)

            local Placed = LayoutState.Rects[Info.Name]
            if Placed then
                HintShow(Placed)
                Info.Grab = Vector2.new(
                    math.clamp(Info.Grab.X / math.max(Info.Size.X, 1) * Placed.W, math.min(6, Placed.W / 2), math.max(Placed.W - 6, 0)),
                    math.clamp(Info.Grab.Y / math.max(Info.Size.Y, 1) * Placed.H, math.min(6, Placed.H / 2), math.max(Placed.H - 6, 0))
                )
                Info.Size = Vector2.new(Placed.W, Placed.H)
            end
        end

        local Block = Blocks[Info.Name]
        if Block.Holder.Visible then
            Block.Holder.Position = UDim2.fromOffset(Point.X - Info.Grab.X, Point.Y - Info.Grab.Y)
        end
    end))

    Library:GiveSignal(UserInputService.InputEnded:Connect(function(Input: InputObject)
        if IsMouseInput(Input) then
            EndBlockDrag()
        end
    end))

    AttachBlockDrag("Header", TitleHolder)
    AttachBlockDrag("Tabs", Blocks.Tabs.Holder)
    AttachBlockDrag("SubTabs", Blocks.SubTabs.Holder)

    Library:GiveSignal(MainFrame:GetPropertyChangedSignal("Size"):Connect(function()
        Window:ApplyLayout(0)
    end))

    function Window:ShowTabInfo(Name, Description)
        CurrentTabLabel.Text = Name
        CurrentTabDescription.Text = Description or ""
        InfoDescriptionWanted = typeof(Description) == "string" and Description ~= ""
        CurrentTabDescription.Visible = InfoDescriptionWanted and not LayoutState.HeaderVertical

        CurrentTabInfo.Visible = true
        ApplySearchSize(LayoutState.HeaderVertical)
        QueueLayout()
    end

    function Window:HideTabInfo()
        CurrentTabInfo.Visible = false
        ApplySearchSize(LayoutState.HeaderVertical)
        QueueLayout()
    end

    local function CreateTab(ParentTab, ...)
        local Name = nil
]==],
    },
    {
        Name = "SubTab: layout upvalues",
        Find = [==[
        local TabRight
        local SubTabBar
        local SubTabHolder
        Icon = Library:GetCustomIcon(Icon)
        if ParentTab then
            TabButton = New("TextButton", {
]==],
        Replace = [==[
        local TabRight

        local SubTabBar
        local SubTabHolder
        local SubTabLine
        local SubTabList
        local SubButtonLayout
        local SubTextWidth = 0

        Icon = Library:GetCustomIcon(Icon)
        if ParentTab then
            TabButton = New("TextButton", {
]==],
    },
    {
        Name = "SubTab: SubButtonLayout capture",
        Find = [==[
                PaddingRight = UDim.new(0, 8),
                Parent = TabButton,
            })
            New("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                Padding = UDim.new(0, 6),
]==],
        Replace = [==[
                PaddingRight = UDim.new(0, 8),
                Parent = TabButton,
            })
            SubButtonLayout = New("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                Padding = UDim.new(0, 6),
]==],
    },
    {
        Name = "SubTab: text width + drag attach",
        Find = [==[
                TextTransparency = 0.5,
                Parent = TabButton,
            })
        else
            TabButton = New("TextButton", {
                BackgroundColor3 = "MainColor",
]==],
        Replace = [==[
                TextTransparency = 0.5,
                Parent = TabButton,
            })
            SubTextWidth = Library:GetTextBounds(Name, Library.Scheme.Font, 14)
            AttachBlockDrag("SubTabs", TabButton)
        else
            TabButton = New("TextButton", {
                BackgroundColor3 = "MainColor",
]==],
    },
    {
        Name = "SubTab: RegisterSidebarTab",
        Find = [==[
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })
            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })
            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end
            table.insert(Library.TabButtons, {
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })
        end
]==],
        Replace = [==[
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })
            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })

            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end

            RegisterSidebarTab({
                Button = TabButton,
                Holder = ButtonHolder,
                Indicator = TabIndicator,
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })
        end
]==],
    },
    {
        Name = "CreateTab: SubTabList capture",
        Find = [==[
                Size = UDim2.new(1, -4, 0, 30),
                Parent = TabContainer,
            })
            New("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                Padding = UDim.new(0, 8),
                SortOrder = Enum.SortOrder.LayoutOrder,
]==],
        Replace = [==[
                Size = UDim2.new(1, -4, 0, 30),
                Parent = TabContainer,
            })
            SubTabList = New("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                Padding = UDim.new(0, 8),
                SortOrder = Enum.SortOrder.LayoutOrder,
]==],
    },
    {
        Name = "CreateTab: SubTabLine capture",
        Find = [==[
                PaddingTop = UDim.new(0, 3),
                Parent = SubTabBar,
            })
            Library:MakeLine(TabContainer, {
                Position = UDim2.fromOffset(-6, 40),
                Size = UDim2.new(1, 12, 0, 1),
            })
]==],
        Replace = [==[
                PaddingTop = UDim.new(0, 3),
                Parent = SubTabBar,
            })

            SubTabLine = Library:MakeLine(TabContainer, {
                Position = UDim2.fromOffset(-6, 40),
                Size = UDim2.new(1, 12, 0, 1),
            })
]==],
    },
    {
        Name = "CreateTab: subtab entry fields",
        Find = [==[
            HasSubTabs = HasSubTabs,
            SubTabBar = SubTabBar,
            SubTabHolder = SubTabHolder,
            SubTabs = {},
            SubTabCount = 0,
            ActiveSubTab = nil,
]==],
        Replace = [==[
            HasSubTabs = HasSubTabs,
            SubTabBar = SubTabBar,
            SubTabHolder = SubTabHolder,
            SubTabLine = SubTabLine,
            SubTabList = SubTabList,
            ButtonLayout = SubButtonLayout,
            Stroke = TabStroke,
            TextWidth = SubTextWidth,
            HasIcon = TabIcon ~= nil,

            SubTabs = {},
            SubTabCount = 0,
            ActiveSubTab = nil,
]==],
    },
    {
        Name = "SubTab rich title (upstreamed)",
        Find = [==[
        function Tab:UpdateTabInfo()
            local SubTab = Tab.ActiveSubTab
            if SubTab then
                local Title = string.format('%s / **%s** ', Name, SubTab.Name)
                Window:ShowTabInfo(Title, SubTab.Description or Description)
            elseif Description then
                Window:ShowTabInfo(Name, Description)
]==],
        Replace = [==[
        function Tab:UpdateTabInfo()
            local SubTab = Tab.ActiveSubTab
            if SubTab then
                local Title = string.format('<font transparency="0.5">%s /</font> <b>%s</b>', Name, SubTab.Name)
                Window:ShowTabInfo(Title, SubTab.Description or Description)
            elseif Description then
                Window:ShowTabInfo(Name, Description)
]==],
    },
    {
        Name = "SubTab flat style tweens",
        Find = [==[
                    TabStroke.Color = Library.Registry[TabStroke].Color()
                end)
                StrokeTween:Play()
            else
                TweenService:Create(TabButton, Library.TweenInfo, {
                    BackgroundTransparency = Active and 0 or 1,
]==],
        Replace = [==[
                    TabStroke.Color = Library.Registry[TabStroke].Color()
                end)

                StrokeTween:Play()

                if Tab.Flat then
                    TweenService:Create(TabButton, Library.TweenInfo, {
                        BackgroundTransparency = Active and 0 or 1,
                    }):Play()
                    TweenService:Create(TabStroke, Library.TweenInfo, {
                        Transparency = Active and 0 or 1,
                    }):Play()
                end
            else
                TweenService:Create(TabButton, Library.TweenInfo, {
                    BackgroundTransparency = Active and 0 or 1,
]==],
    },
    {
        Name = "Tab.Show: ApplyLayoutSoft",
        Find = [==[
            SetButtonActive(true)
            Tab:UpdateTabInfo()
            Library.ActiveTab = Tab
            FlushTabLayout(Tab)
            Library:PlayTabAnimation(Tab, true)
            Tab:RefreshSides()
]==],
        Replace = [==[
            SetButtonActive(true)
            Tab:UpdateTabInfo()

            Library.ActiveTab = Tab
            if HasSubTabs then
                Window:ApplyLayoutSoft()
            end
            FlushTabLayout(Tab)

            Library:PlayTabAnimation(Tab, true)
            Tab:RefreshSides()
]==],
    },
    {
        Name = "Tab.Hide / SetVisible: layout refresh",
        Find = [==[
            Window:HideTabInfo()
            Library.PreviousTab = Tab
            Library.ActiveTab = nil
        end
        function Tab:SetVisible(Visible: boolean)
            TabButton.Visible = Visible
            if Visible or not IsActive() then
                return
            end
]==],
        Replace = [==[
            Window:HideTabInfo()

            Library.PreviousTab = Tab
            Library.ActiveTab = nil
            if HasSubTabs then
                Window:ApplyLayoutSoft()
            end
        end

        function Tab:SetVisible(Visible: boolean)
            TabButton.Visible = Visible
            QueueLayout()

            if Visible or not IsActive() then
                return
            end
]==],
    },
    {
        Name = "CreateTab click: JustDragged guard",
        Find = [==[
            Tab:Hover(false)
        end)
        TabButton.MouseButton1Click:Connect(function()
            Tab:Show()
        end)
        Library.Tabs[TabKey] = Tab
        return Tab
    end
    function Window:AddTab(...)
]==],
        Replace = [==[
            Tab:Hover(false)
        end)
        TabButton.MouseButton1Click:Connect(function()
            if Window.JustDragged then
                return
            end

            Tab:Show()
        end)

        Library.Tabs[TabKey] = Tab
        QueueLayout()

        return Tab
    end

    function Window:AddTab(...)
]==],
    },
    {
        Name = "AddTab: RegisterSidebarTab (scrolling)",
        Find = [==[
            if TabButtonsStyle.Indicator then
                TabIndicator = New("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, -2, 0.5, 0),
                    Size = UDim2.fromOffset(TabButtonsStyle.IndicatorWidth, TabButtonsStyle.IndicatorHeight),
                    Parent = TabButton,
                })
                New("UICorner", {
                    CornerRadius = UDim.new(1, 0),
                    Parent = TabIndicator,
                })
            end
            local ButtonHolder = New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })
            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })
            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end
            table.insert(Library.TabButtons, {
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })
            --// Tab Container \\--
            TabContainer = New("ScrollingFrame", {
]==],
        Replace = [==[
            if TabButtonsStyle.Indicator then
                TabIndicator = New("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, -2, 0.5, 0),
                    Size = UDim2.fromOffset(TabButtonsStyle.IndicatorWidth, TabButtonsStyle.IndicatorHeight),
                    Parent = TabButton,
                })

                New("UICorner", {
                    CornerRadius = UDim.new(1, 0),
                    Parent = TabIndicator,
                })
            end

            local ButtonHolder = New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })

            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })

            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end

            RegisterSidebarTab({
                Button = TabButton,
                Holder = ButtonHolder,
                Indicator = TabIndicator,
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })

            --// Tab Container \\--
            TabContainer = New("ScrollingFrame", {
]==],
    },
    {
        Name = "AddTab click: JustDragged guard (scrolling)",
        Find = [==[
        TabButton.MouseLeave:Connect(function()
            Tab:Hover(false)
        end)
        TabButton.MouseButton1Click:Connect(Tab.Show)
        Tab.Container = TabContainer
        setmetatable(Tab, BaseGroupbox)
        Library.Tabs[Name] = Tab
]==],
        Replace = [==[
        TabButton.MouseLeave:Connect(function()
            Tab:Hover(false)
        end)
        TabButton.MouseButton1Click:Connect(function()
            if Window.JustDragged then
                return
            end

            Tab:Show()
        end)

        Tab.Container = TabContainer
        setmetatable(Tab, BaseGroupbox)

        Library.Tabs[Name] = Tab
]==],
    },
    {
        Name = "AddTab: RegisterSidebarTab (plain)",
        Find = [==[
            if TabButtonsStyle.Indicator then
                TabIndicator = New("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, -2, 0.5, 0),
                    Size = UDim2.fromOffset(TabButtonsStyle.IndicatorWidth, TabButtonsStyle.IndicatorHeight),
                    Parent = TabButton,
                })
                New("UICorner", {
                    CornerRadius = UDim.new(1, 0),
                    Parent = TabIndicator,
                })
            end
            local ButtonHolder = New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })
            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })
            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end
            table.insert(Library.TabButtons, {
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })
            --// Tab Container \\--
            TabContainer = New("Frame", {
]==],
        Replace = [==[
            if TabButtonsStyle.Indicator then
                TabIndicator = New("Frame", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, -2, 0.5, 0),
                    Size = UDim2.fromOffset(TabButtonsStyle.IndicatorWidth, TabButtonsStyle.IndicatorHeight),
                    Parent = TabButton,
                })

                New("UICorner", {
                    CornerRadius = UDim.new(1, 0),
                    Parent = TabIndicator,
                })
            end

            local ButtonHolder = New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Parent = TabButton,
            })
            local ButtonPadding = New("UIPadding", {
                PaddingBottom = UDim.new(0, IsCompact and 6 or 11),
                PaddingLeft = UDim.new(0, IsCompact and 6 or 12),
                PaddingRight = UDim.new(0, IsCompact and 6 or 12),
                PaddingTop = UDim.new(0, IsCompact and 6 or 11),
                Parent = ButtonHolder,
            })

            TabLabel = New("TextLabel", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(30, 0),
                Size = UDim2.new(1, -30, 1, 0),
                Text = Name,
                TextSize = 16,
                TextTransparency = 0.5,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = not IsCompact,
                Parent = ButtonHolder,
            })

            if Icon then
                TabIcon = Library:CreateIcon(Icon, {
                    ImageColor3 = Icon.Custom and "WhiteColor" or "AccentColor",
                    ImageTransparency = 0.5,
                    Size = UDim2.fromScale(1, 1),
                    SizeConstraint = IsCompact and Enum.SizeConstraint.RelativeXY or Enum.SizeConstraint.RelativeYY,
                    Parent = ButtonHolder,
                })
            end

            RegisterSidebarTab({
                Button = TabButton,
                Holder = ButtonHolder,
                Indicator = TabIndicator,
                Label = TabLabel,
                Padding = ButtonPadding,
                Icon = TabIcon,
            })

            --// Tab Container \\--
            TabContainer = New("Frame", {
]==],
    },
    {
        Name = "AddTab click: JustDragged guard (plain)",
        Find = [==[
        table.insert(Tab.Connections, TabButton.MouseLeave:Connect(function()
            Tab:Hover(false)
        end))
        table.insert(Tab.Connections, TabButton.MouseButton1Click:Connect(Tab.Show))
        Library.Tabs[Name] = Tab
        return TabContainer, Tab
    end
]==],
        Replace = [==[
        table.insert(Tab.Connections, TabButton.MouseLeave:Connect(function()
            Tab:Hover(false)
        end))
        table.insert(Tab.Connections, TabButton.MouseButton1Click:Connect(function()
            if Window.JustDragged then
                return
            end

            Tab:Show()
        end))

        Library.Tabs[Name] = Tab

        return TabContainer, Tab
    end
]==],
    },
    {
        Name = "Resize: SidebarGrabber upvalue",
        Find = [==[
        local StartPos, StartWidth
        local Dragging = false
        local Changed
        local SidebarGrabber = New("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0.5, 0),
]==],
        Replace = [==[
        local StartPos, StartWidth
        local Dragging = false
        local Changed

        SidebarGrabber = New("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0.5, 0),
]==],
    },
    {
        Name = "Resize: delta flip for right zone",
        Find = [==[
            end
            if Dragging and IsHoverInput(Input) then
                local Delta = Input.Position - StartPos
                local Width = StartWidth + Delta.X
                if WindowInfo.DisableCompactingSnap then
                    Window:SetSidebarWidth(Width)
                    return
]==],
        Replace = [==[
            end

            if Dragging and IsHoverInput(Input) then
                local Delta = Input.Position - StartPos
                local Width = StartWidth + (Zones.Tabs == "Right" and -Delta.X or Delta.X)

                if WindowInfo.DisableCompactingSnap then
                    Window:SetSidebarWidth(Width)
                    return
]==],
    },
    {
        Name = "CreateWindow: initial ApplyLayout",
        Find = [==[
    end))
    Window.MainFrame = MainFrame
    Library.Window = Window
    return Window
end
function Library:CreateLoading(LoadingInfo)
]==],
        Replace = [==[
    end))

    Window.MainFrame = MainFrame
    Library.Window = Window

    Window:ApplyLayout(0)

    return Window
end

function Library:CreateLoading(LoadingInfo)
]==],
    },
}

function Fetch(URL)
    local Success, Body = pcall(game.HttpGet, game, URL)
    if Success and type(Body) == "string" and #Body > 1000 then
        return Body
    end
    return nil, tostring(Body)
end

function TrySource(URL, Label)
    local Body, Err = Fetch(URL)
    if not Body then
        Warn("다운로드 실패 (" .. Label .. "): " .. tostring(Err))
        return nil
    end
    local Lines, Applied, Already, Failed = ApplyPatches(SplitLines(Body), Patches)
    return {
        Label = Label,
        URL = URL,
        Vanilla = Body,
        Patched = table.concat(Lines, "\n"),
        Applied = Applied,
        Already = Already,
        Failed = Failed,
    }
end

Result = TrySource(Config.SourceURL, "main")

if Result and #Result.Failed > 0 and Config.OnPatchFail == "fallback" and Config.FallbackCommit ~= "" then
    Warn("공식 소스가 변경되어 패치 " .. #Result.Failed .. "개 실패 -> 검증된 스냅샷으로 재시도합니다")
    for _, Name in Result.Failed do
        Warn("  실패: " .. Name)
    end
    PinnedURL = "https://raw.githubusercontent.com/deividcomsono/Obsidian/" .. Config.FallbackCommit .. "/Library.lua"
    Pinned = TrySource(PinnedURL, "pinned")
    if Pinned and #Pinned.Failed == 0 then
        Result = Pinned
    end
end

if not Result then
    error("[ObsidianPatch] 라이브러리 다운로드에 실패했습니다 (HttpGet 지원/네트워크 확인)")
elseif #Result.Failed > 0 then
    if Config.OnPatchFail == "error" then
        error("[ObsidianPatch] 패치 실패: " .. table.concat(Result.Failed, ", "))
    end
    Warn("패치 적용 실패 -> 최신 공식 바닐라로 실행합니다 (레이아웃 기능 비활성화)")
    for _, Name in Result.Failed do
        Warn("  실패: " .. Name)
    end
    FinalSource, Mode = Result.Vanilla, "vanilla"
else
    FinalSource, Mode = Result.Patched, "patched"
    Log(string.format("패치 적용 완료 [%s]: 적용 %d개 / 공식에 이미 반영 %d개", Result.Label, Result.Applied, Result.Already))
end

Chunk, CompileErr = Loadstring(FinalSource, "@Obsidian.Library")
if not Chunk then
    error("[ObsidianPatch] 컴파일 오류: " .. tostring(CompileErr))
end

OK, Lib = pcall(Chunk)
if not OK then
    error("[ObsidianPatch] 실행 오류: " .. tostring(Lib))
end

Status = {
    Source = Result.Label,
    Mode = Mode,
    URL = Result.URL,
    Applied = Result.Applied,
    Already = Result.Already,
    Failed = Result.Failed,
}
if getgenv then
    getgenv().ObsidianLayoutPatch = Status
end

return Lib
