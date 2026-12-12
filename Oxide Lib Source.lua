-- Oxide UI Library (informant.wtf + Linoria)
local cloneref = cloneref or function(obj) return obj end
local InputService = cloneref(game:GetService('UserInputService'))
local TextService = cloneref(game:GetService('TextService'))
local CoreGui = cloneref(game:GetService('CoreGui'))
local Teams = cloneref(game:GetService('Teams'))
local Players = cloneref(game:GetService('Players'))
local RunService = cloneref(game:GetService('RunService'))
local TweenService = cloneref(game:GetService('TweenService'))
local RenderStepped = RunService.RenderStepped
local LocalPlayer = Players.LocalPlayer or Players:GetPropertyChangedSignal('LocalPlayer'):Wait()

local ProtectGui = protectgui or (syn and syn.protect_gui) or function() end
local GuiParent = (gethui and gethui()) or CoreGui

local ScreenGui = Instance.new('ScreenGui')
ScreenGui.Name = 'OxideUI'
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
ProtectGui(ScreenGui)
ScreenGui.Parent = GuiParent

local Toggles = {}
local Options = {}

if getgenv then
    getgenv().Toggles = Toggles
    getgenv().Options = Options
end

local Library = {
    Registry = {},
    RegistryMap = {},
    HudRegistry = {},

    FontColor = Color3.fromRGB(245, 245, 245),
    MainColor = Color3.fromRGB(24, 24, 24),
    BackgroundColor = Color3.fromRGB(16, 16, 16),
    AccentColor = Color3.fromRGB(220, 45, 45),
    OutlineColor = Color3.fromRGB(48, 48, 48),
    RiskColor = Color3.fromRGB(255, 55, 55),

    Black = Color3.new(0, 0, 0),
    Font = Enum.Font.Code,

    OpenedFrames = {},
    DependencyBoxes = {},
    Signals = {},
    ScreenGui = ScreenGui,
    OnUnloadCallback = nil,
}

local RainbowStep = 0
local Hue = 0

table.insert(Library.Signals, RenderStepped:Connect(function(Delta)
    RainbowStep = RainbowStep + Delta
    if RainbowStep >= (1 / 60) then
        RainbowStep = 0
        Hue = Hue + (1 / 400)
        if Hue > 1 then
            Hue = 0
        end
        Library.CurrentRainbowHue = Hue
        Library.CurrentRainbowColor = Color3.fromHSV(Hue, 0.8, 1)
    end
end))

local function GetSortedNames(list)
    local names = {}
    for i = 1, #list do
        names[i] = list[i].Name
    end
    table.sort(names, function(a, b) return a < b end)
    return names
end

local function GetPlayersString()
    return GetSortedNames(Players:GetPlayers())
end

local function GetTeamsString()
    return GetSortedNames(Teams:GetTeams())
end

function Library:SafeCallback(f, ...)
    if not f then return end
    if not Library.NotifyOnError then
        return f(...)
    end

    local success, event = pcall(f, ...)
    if not success then
        local _, i = event:find(': %d+: ')
        if not i then
            return Library:Notify(event)
        end
        return Library:Notify(event:sub(i + 1), 3)
    end
end

function Library:AttemptSave()
    if Library.SaveManager and Library.SaveManager.Save then
        pcall(function()
            Library.SaveManager:Save()
        end)
    end
end

function Library:Create(Class, Properties)
    local inst = type(Class) == 'string' and Instance.new(Class) or Class
    for Property, Value in next, Properties do
        inst[Property] = Value
    end
    return inst
end

function Library:ApplyButtonGradient(Parent, TopRgb, BottomRgb)
    return Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(TopRgb or 255, TopRgb or 255, TopRgb or 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(BottomRgb or 165, BottomRgb or 165, BottomRgb or 165)),
        }),
        Rotation = 90,
        Parent = Parent,
    })
end

function Library:ApplySoftUiGradient(Parent)
    return Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 220, 220)),
        }),
        Rotation = 90,
        Parent = Parent,
    })
end

function Library:IsPrimaryInput(Input)
    if not Input then return false end
    return Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch
end

function Library:IsSecondaryInput(Input)
    if not Input then return false end
    return Input.UserInputType == Enum.UserInputType.MouseButton2
end

function Library:GetPointerPosition(Input)
    if Input and Input.Position then
        local t = Input.UserInputType
        if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseMovement then
            return Vector2.new(Input.Position.X, Input.Position.Y)
        end
    end
    local loc = InputService:GetMouseLocation()
    return Vector2.new(loc.X, loc.Y)
end

function Library:ApplyTextStroke(Inst)
    Inst.TextStrokeTransparency = 1
    Library:Create('UIStroke', {
        Color = Color3.new(0, 0, 0),
        Thickness = 1,
        LineJoinMode = Enum.LineJoinMode.Miter,
        Parent = Inst,
    })
end

function Library:CreateLabel(Properties, IsHud)
    local label = Library:Create('TextLabel', {
        BackgroundTransparency = 1,
        Font = Library.Font,
        TextColor3 = Library.FontColor,
        TextSize = 16,
        TextStrokeTransparency = 0,
    })
    Library:ApplyTextStroke(label)
    Library:AddToRegistry(label, { TextColor3 = 'FontColor' }, IsHud)
    return Library:Create(label, Properties)
end

function Library:MakeDraggable(Target, Cutoff)
    Target.Active = true
    Target.InputBegan:Connect(function(Input)
        if not Library:IsPrimaryInput(Input) then return end

        local startPos = Library:GetPointerPosition(Input)
        local objPos = Vector2.new(
            startPos.X - Target.AbsolutePosition.X,
            startPos.Y - Target.AbsolutePosition.Y
        )

        if objPos.Y > (Cutoff or 40) then return end

        local dragging = true
        local moveConn, endConn

        moveConn = InputService.InputChanged:Connect(function(MoveInput)
            if dragging and (MoveInput.UserInputType == Enum.UserInputType.MouseMovement or MoveInput.UserInputType == Enum.UserInputType.Touch) then
                local cur = Library:GetPointerPosition(MoveInput)
                Target.Position = UDim2.new(
                    0, cur.X - objPos.X + (Target.Size.X.Offset * Target.AnchorPoint.X),
                    0, cur.Y - objPos.Y + (Target.Size.Y.Offset * Target.AnchorPoint.Y)
                )
            end
        end)

        endConn = Input.Changed:Connect(function()
            if Input.UserInputState == Enum.UserInputState.End then
                dragging = false
                if moveConn then moveConn:Disconnect() end
                if endConn then endConn:Disconnect() end
            end
        end)
    end)
end

function Library:AddToolTip(InfoStr, HoverInstance)
    local X, Y = Library:GetTextBounds(InfoStr, Library.Font, 14)
    local Tooltip = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        Size = UDim2.fromOffset(X + 5, Y + 4),
        ZIndex = 100,
        Visible = false,
        Parent = Library.ScreenGui,
    })

    local Label = Library:CreateLabel({
        Position = UDim2.fromOffset(3, 1),
        Size = UDim2.fromOffset(X, Y),
        TextSize = 14,
        Text = InfoStr,
        TextColor3 = Library.FontColor,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = Tooltip.ZIndex + 1,
        Parent = Tooltip,
    })

    Library:AddToRegistry(Tooltip, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
    Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })

    local isHovering = false

    HoverInstance.MouseEnter:Connect(function()
        if Library:MouseIsOverOpenedFrame() or InputService.TouchEnabled then return end
        isHovering = true
        local mPos = Library:GetPointerPosition()
        Tooltip.Position = UDim2.fromOffset(mPos.X + 15, mPos.Y + 12)
        Tooltip.Visible = true

        while isHovering do
            RunService.Heartbeat:Wait()
            local cur = Library:GetPointerPosition()
            Tooltip.Position = UDim2.fromOffset(cur.X + 15, cur.Y + 12)
        end
    end)

    HoverInstance.MouseLeave:Connect(function()
        isHovering = false
        Tooltip.Visible = false
    end)
end

local function ApplyHighlightProps(Instance, Props)
    local reg = Library.RegistryMap[Instance]
    for Property, ColorIdx in next, Props do
        Instance[Property] = Library[ColorIdx] or ColorIdx
        if reg and reg.Properties[Property] then
            reg.Properties[Property] = ColorIdx
        end
    end
end

function Library:OnHighlight(HighlightInstance, Instance, Properties, PropertiesDefault)
    HighlightInstance.MouseEnter:Connect(function()
        ApplyHighlightProps(Instance, Properties)
    end)
    HighlightInstance.MouseLeave:Connect(function()
        ApplyHighlightProps(Instance, PropertiesDefault)
    end)
end

function Library:IsPointInsideFrame(Point, Frame)
    local absPos, absSize = Frame.AbsolutePosition, Frame.AbsoluteSize
    return Point.X >= absPos.X and Point.X <= absPos.X + absSize.X
        and Point.Y >= absPos.Y and Point.Y <= absPos.Y + absSize.Y
end

function Library:MouseIsOverOpenedFrame()
    local mPos = Library:GetPointerPosition()
    for Frame, _ in next, Library.OpenedFrames do
        if Frame.Visible and Library:IsPointInsideFrame(mPos, Frame) then
            return true
        end
    end
    return false
end

function Library:IsMouseOverFrame(Frame)
    return Frame.Visible and Library:IsPointInsideFrame(Library:GetPointerPosition(), Frame)
end

function Library:UpdateDependencyBoxes()
    for _, Depbox in next, Library.DependencyBoxes do
        Depbox:Update()
    end
end

function Library:MapValue(Value, MinA, MaxA, MinB, MaxB)
    local alpha = (Value - MinA) / (MaxA - MinA)
    return (1 - alpha) * MinB + alpha * MaxB
end

function Library:GetTextBounds(Text, Font, Size, Resolution)
    local Bounds = TextService:GetTextSize(Text, Size, Font, Resolution or Vector2.new(1920, 1080))
    return Bounds.X, Bounds.Y
end

function Library:GetDarkerColor(Color)
    local H, S, V = Color3.toHSV(Color)
    return Color3.fromHSV(H, S, V / 1.5)
end
Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)

function Library:AddToRegistry(Instance, Properties, IsHud)
    local data = {
        Instance = Instance,
        Properties = Properties,
        Idx = #Library.Registry + 1,
    }
    table.insert(Library.Registry, data)
    Library.RegistryMap[Instance] = data

    if IsHud then
        table.insert(Library.HudRegistry, data)
    end
end

function Library:RemoveFromRegistry(Instance)
    local data = Library.RegistryMap[Instance]
    if not data then return end

    for idx = #Library.Registry, 1, -1 do
        if Library.Registry[idx] == data then
            table.remove(Library.Registry, idx)
        end
    end

    for idx = #Library.HudRegistry, 1, -1 do
        if Library.HudRegistry[idx] == data then
            table.remove(Library.HudRegistry, idx)
        end
    end

    Library.RegistryMap[Instance] = nil
end

function Library:UpdateColorsUsingRegistry()
    for _, Object in next, Library.Registry do
        for Property, ColorIdx in next, Object.Properties do
            if type(ColorIdx) == 'string' then
                Object.Instance[Property] = Library[ColorIdx]
            elseif type(ColorIdx) == 'function' then
                Object.Instance[Property] = ColorIdx()
            end
        end
    end
end

function Library:GiveSignal(Signal)
    table.insert(Library.Signals, Signal)
end

function Library:OnUnload(Callback)
    Library.OnUnloadCallback = Callback
end

function Library:Unload()
    for idx = #Library.Signals, 1, -1 do
        table.remove(Library.Signals, idx):Disconnect()
    end
    if Library.OnUnloadCallback then
        Library.OnUnloadCallback()
    end
    ScreenGui:Destroy()
end

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(Instance)
    if Library.RegistryMap[Instance] then
        Library:RemoveFromRegistry(Instance)
    end
end))

local function TrackDrag(StartInput, OnMove)
    local activePos = Library:GetPointerPosition(StartInput)
    local dragging = true

    local moveConn = InputService.InputChanged:Connect(function(MoveInput)
        if dragging and (MoveInput.UserInputType == Enum.UserInputType.MouseMovement or MoveInput.UserInputType == Enum.UserInputType.Touch) then
            activePos = Library:GetPointerPosition(MoveInput)
        end
    end)

    local endConn = StartInput.Changed:Connect(function()
        if StartInput.UserInputState == Enum.UserInputState.End then
            dragging = false
        end
    end)

    local globalEndConn = InputService.InputEnded:Connect(function(EndInput)
        if EndInput == StartInput or EndInput.UserInputType == Enum.UserInputType.Touch or EndInput.UserInputType == Enum.UserInputType.MouseButton1 then
            if StartInput.UserInputState == Enum.UserInputState.End or EndInput.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end
    end)

    while dragging do
        if StartInput.UserInputType == Enum.UserInputType.MouseButton1 and not InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            dragging = false
            break
        end
        OnMove(activePos)
        RenderStepped:Wait()
    end

    if moveConn then moveConn:Disconnect() end
    if endConn then endConn:Disconnect() end
    if globalEndConn then globalEndConn:Disconnect() end
end

local BaseAddons = {}

do
    local Funcs = {}

    function Funcs:AddColorPicker(Idx, Info)
        local ToggleLabel = self.TextLabel
        assert(Info.Default, 'AddColorPicker: Missing default value.')

        local ColorPicker = {
            Value = Info.Default,
            Transparency = Info.Transparency or 0,
            Type = 'ColorPicker',
            Title = type(Info.Title) == 'string' and Info.Title or 'Color picker',
            Callback = Info.Callback or function() end,
        }

        function ColorPicker:SetHSVFromRGB(Color)
            local H, S, V = Color3.toHSV(Color)
            ColorPicker.Hue = H
            ColorPicker.Sat = S
            ColorPicker.Vib = V
        end

        ColorPicker:SetHSVFromRGB(ColorPicker.Value)

        local DisplayFrame = Library:Create('TextButton', {
            Text = '',
            AutoButtonColor = false,
            BackgroundColor3 = ColorPicker.Value,
            BorderColor3 = Library:GetDarkerColor(ColorPicker.Value),
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(0, 32, 0, 18),
            ZIndex = 9,
            Parent = ToggleLabel,
        })
        Library:ApplyButtonGradient(DisplayFrame, 255, 175)

        local PickerFrameOuter = Library:Create('Frame', {
            Name = 'Color',
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 22),
            Size = UDim2.fromOffset(230, Info.Transparency and 295 or 277),
            Visible = false,
            ZIndex = 60,
            Parent = ScreenGui,
        })
        Library:ApplySoftUiGradient(PickerFrameOuter)

        DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
            PickerFrameOuter.Position = UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 22)
        end)

        local PickerFrameInner = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 61,
            Parent = PickerFrameOuter,
        })

        local Highlight = Library:Create('Frame', {
            BackgroundColor3 = Library.AccentColor,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 62,
            Parent = PickerFrameInner,
        })

        local SatVibMapOuter = Library:Create('Frame', {
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.new(0, 4, 0, 25),
            Size = UDim2.new(0, 200, 0, 200),
            ZIndex = 62,
            Parent = PickerFrameInner,
        })

        local SatVibMapInner = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 63,
            Parent = SatVibMapOuter,
        })

        local SatVibMap = Library:Create('ImageLabel', {
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 63,
            Image = 'rbxassetid://4155801252',
            Parent = SatVibMapInner,
        })

        local CursorOuter = Library:Create('ImageLabel', {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Size = UDim2.new(0, 8, 0, 8),
            BackgroundTransparency = 1,
            Image = 'http://www.roblox.com/asset/?id=9619665977',
            ImageColor3 = Color3.new(0, 0, 0),
            ZIndex = 64,
            Parent = SatVibMap,
        })

        Library:Create('ImageLabel', {
            Size = UDim2.new(0, 6, 0, 6),
            Position = UDim2.new(0, 1, 0, 1),
            BackgroundTransparency = 1,
            Image = 'http://www.roblox.com/asset/?id=9619665977',
            ZIndex = 65,
            Parent = CursorOuter,
        })

        local HueSelectorOuter = Library:Create('Frame', {
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.new(0, 208, 0, 25),
            Size = UDim2.new(0, 16, 0, 200),
            ZIndex = 62,
            Parent = PickerFrameInner,
        })

        local HueSelectorInner = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(1, 1, 1),
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 63,
            Parent = HueSelectorOuter,
        })

        local HueCursor = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(1, 1, 1),
            AnchorPoint = Vector2.new(0, 0.5),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 64,
            Parent = HueSelectorInner,
        })

        local HueBoxOuter = Library:Create('Frame', {
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.fromOffset(4, 228),
            Size = UDim2.new(0.5, -6, 0, 20),
            ZIndex = 63,
            Parent = PickerFrameInner,
        })

        local HueBoxInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 63,
            Parent = HueBoxOuter,
        })

        local HueBox = Library:Create('TextBox', {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 5, 0, 0),
            Size = UDim2.new(1, -5, 1, 0),
            Font = Library.Font,
            PlaceholderColor3 = Color3.fromRGB(190, 190, 190),
            PlaceholderText = 'Hex color',
            Text = '#FFFFFF',
            TextColor3 = Library.FontColor,
            TextSize = 14,
            TextStrokeTransparency = 0,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 65,
            Parent = HueBoxInner,
        })
        Library:ApplyTextStroke(HueBox)

        local RgbBoxBase = Library:Create(HueBoxOuter:Clone(), {
            Position = UDim2.new(0.5, 2, 0, 228),
            Size = UDim2.new(0.5, -6, 0, 20),
            Parent = PickerFrameInner,
        })

        local RgbBox = Library:Create(RgbBoxBase.Frame:FindFirstChild('TextBox'), {
            Text = '255, 255, 255',
            PlaceholderText = 'RGB color',
            TextColor3 = Library.FontColor,
        })

        Library:CreateLabel({
            Size = UDim2.new(1, -44, 0, 16),
            Position = UDim2.fromOffset(5, 4),
            TextXAlignment = Enum.TextXAlignment.Left,
            TextSize = 14,
            Text = ColorPicker.Title,
            TextWrapped = false,
            ZIndex = 62,
            Parent = PickerFrameInner,
        })

        Library:AddToRegistry(PickerFrameInner, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })
        Library:AddToRegistry(Highlight, { BackgroundColor3 = 'AccentColor' })
        Library:AddToRegistry(SatVibMapInner, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })
        Library:AddToRegistry(HueBoxInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
        Library:AddToRegistry(RgbBoxBase.Frame, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
        Library:AddToRegistry(RgbBox, { TextColor3 = 'FontColor' })
        Library:AddToRegistry(HueBox, { TextColor3 = 'FontColor' })

        local SequenceTable = {}
        for hueVal = 0, 1, 0.1 do
            table.insert(SequenceTable, ColorSequenceKeypoint.new(hueVal, Color3.fromHSV(hueVal, 1, 1)))
        end

        Library:Create('UIGradient', {
            Color = ColorSequence.new(SequenceTable),
            Rotation = 90,
            Parent = HueSelectorInner,
        })

        HueBox.FocusLost:Connect(function(enter)
            if enter then
                local ok, result = pcall(Color3.fromHex, HueBox.Text)
                if ok and typeof(result) == 'Color3' then
                    ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(result)
                end
            end
            ColorPicker:Display()
        end)

        RgbBox.FocusLost:Connect(function(enter)
            if enter then
                local r, g, b = RgbBox.Text:match('(%d+),%s*(%d+),%s*(%d+)')
                if r and g and b then
                    ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(Color3.fromRGB(r, g, b))
                end
            end
            ColorPicker:Display()
        end)

        function ColorPicker:Display()
            ColorPicker.Value = Color3.fromHSV(ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib)
            SatVibMap.BackgroundColor3 = Color3.fromHSV(ColorPicker.Hue, 1, 1)

            DisplayFrame.BackgroundColor3 = ColorPicker.Value
            DisplayFrame.BorderColor3 = Library:GetDarkerColor(ColorPicker.Value)

            CursorOuter.Position = UDim2.new(ColorPicker.Sat, 0, 1 - ColorPicker.Vib, 0)
            HueCursor.Position = UDim2.new(0, 0, ColorPicker.Hue, 0)

            local c = ColorPicker.Value
            HueBox.Text = '#' .. c:ToHex()
            RgbBox.Text = table.concat({ math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255) }, ', ')

            Library:SafeCallback(ColorPicker.Callback, ColorPicker.Value)
            Library:SafeCallback(ColorPicker.Changed, ColorPicker.Value)
        end

        function ColorPicker:OnChanged(Func)
            ColorPicker.Changed = Func
            Func(ColorPicker.Value)
        end

        function ColorPicker:Show()
            for Frame, _ in next, Library.OpenedFrames do
                if Frame.Name == 'Color' then
                    Frame.Visible = false
                    Library.OpenedFrames[Frame] = nil
                end
            end
            PickerFrameOuter.Visible = true
            Library.OpenedFrames[PickerFrameOuter] = true
        end

        function ColorPicker:Hide()
            PickerFrameOuter.Visible = false
            Library.OpenedFrames[PickerFrameOuter] = nil
        end

        function ColorPicker:SetValue(HSV, Transparency)
            ColorPicker.Transparency = Transparency or 0
            ColorPicker:SetHSVFromRGB(Color3.fromHSV(HSV[1], HSV[2], HSV[3]))
            ColorPicker:Display()
        end

        function ColorPicker:SetValueRGB(Color, Transparency)
            ColorPicker.Transparency = Transparency or 0
            ColorPicker:SetHSVFromRGB(Color)
            ColorPicker:Display()
        end

        SatVibMap.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) then
                TrackDrag(Input, function(pos)
                    local minX = SatVibMap.AbsolutePosition.X
                    local maxX = minX + SatVibMap.AbsoluteSize.X
                    local mouseX = math.clamp(pos.X, minX, maxX)

                    local minY = SatVibMap.AbsolutePosition.Y
                    local maxY = minY + SatVibMap.AbsoluteSize.Y
                    local mouseY = math.clamp(pos.Y, minY, maxY)

                    ColorPicker.Sat = (mouseX - minX) / (maxX - minX)
                    ColorPicker.Vib = 1 - ((mouseY - minY) / (maxY - minY))
                    ColorPicker:Display()
                end)
                Library:AttemptSave()
            end
        end)

        HueSelectorInner.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) then
                TrackDrag(Input, function(pos)
                    local minY = HueSelectorInner.AbsolutePosition.Y
                    local maxY = minY + HueSelectorInner.AbsoluteSize.Y
                    local mouseY = math.clamp(pos.Y, minY, maxY)

                    ColorPicker.Hue = (mouseY - minY) / (maxY - minY)
                    ColorPicker:Display()
                end)
                Library:AttemptSave()
            end
        end)

        local justOpenedPicker = false
        DisplayFrame.MouseButton1Click:Connect(function()
            if PickerFrameOuter.Visible then
                ColorPicker:Hide()
            else
                ColorPicker:Show()
                justOpenedPicker = true
                task.delay(0.05, function()
                    justOpenedPicker = false
                end)
            end
        end)

        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) and not justOpenedPicker then
                local pt = Library:GetPointerPosition(Input)
                if PickerFrameOuter.Visible and not Library:IsPointInsideFrame(pt, PickerFrameOuter) and not Library:IsPointInsideFrame(pt, DisplayFrame) then
                    ColorPicker:Hide()
                end
            end
        end))

        ColorPicker:Display()
        ColorPicker.DisplayFrame = DisplayFrame
        Options[Idx] = ColorPicker
        return self
    end

    function Funcs:AddKeyPicker(Idx, Info)
        local ParentObj = self
        local ToggleLabel = self.TextLabel
        assert(Info.Default, 'AddKeyPicker: Missing default value.')

        local KeyPicker = {
            Value = Info.Default,
            Toggled = false,
            Mode = Info.Mode or 'Toggle',
            Type = 'KeyPicker',
            Callback = Info.Callback or function() end,
            ChangedCallback = Info.ChangedCallback or function() end,
            SyncToggleState = Info.SyncToggleState or false,
        }

        if KeyPicker.SyncToggleState then
            Info.Modes = { 'Toggle' }
            Info.Mode = 'Toggle'
        end

        local PickOuter = Library:Create('TextButton', {
            Text = '',
            AutoButtonColor = false,
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(0, 34, 0, 18),
            ZIndex = 9,
            Parent = ToggleLabel,
        })

        local PickInner = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 9,
            Parent = PickOuter,
        })
        Library:ApplyButtonGradient(PickInner, 255, 165)
        Library:AddToRegistry(PickInner, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            TextSize = 13,
            Text = Info.Default,
            TextWrapped = true,
            ZIndex = 10,
            Parent = PickInner,
        })

        function KeyPicker:SetValue(Data)
            if type(Data) == 'table' then
                DisplayLabel.Text = Data[1] or KeyPicker.Value
                KeyPicker.Value = Data[1] or KeyPicker.Value
                if Data[2] then
                    KeyPicker.Mode = Data[2]
                end
            end
        end

        function KeyPicker:OnClick(Callback)
            KeyPicker.Clicked = Callback
        end

        function KeyPicker:OnChanged(Callback)
            KeyPicker.Changed = Callback
            Callback(KeyPicker.Value)
        end

        if ParentObj.Addons then
            table.insert(ParentObj.Addons, KeyPicker)
        end

        function KeyPicker:DoClick()
            if ParentObj.Type == 'Toggle' and KeyPicker.SyncToggleState then
                ParentObj:SetValue(not ParentObj.Value)
            end
            Library:SafeCallback(KeyPicker.Callback, KeyPicker.Toggled)
            Library:SafeCallback(KeyPicker.Clicked, KeyPicker.Toggled)
        end

        local picking = false

        PickOuter.MouseButton1Click:Connect(function()
            if picking then return end
            picking = true
            DisplayLabel.Text = '...'

            local conn
            conn = InputService.InputBegan:Connect(function(Captured)
                local key
                if Captured.UserInputType == Enum.UserInputType.Keyboard then
                    key = Captured.KeyCode.Name
                elseif Captured.UserInputType == Enum.UserInputType.MouseButton1 then
                    key = 'MB1'
                elseif Captured.UserInputType == Enum.UserInputType.MouseButton2 then
                    key = 'MB2'
                elseif Captured.UserInputType == Enum.UserInputType.Touch then
                    key = 'Tap'
                else
                    return
                end

                picking = false
                DisplayLabel.Text = key
                KeyPicker.Value = key
                Library:SafeCallback(KeyPicker.ChangedCallback, Captured.KeyCode or Captured.UserInputType)
                Library:SafeCallback(KeyPicker.Changed, Captured.KeyCode or Captured.UserInputType)
                Library:AttemptSave()
                conn:Disconnect()
            end)
        end)

        Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
            if Processed or picking then return end
            if Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == KeyPicker.Value and KeyPicker.Mode == 'Toggle' then
                KeyPicker.Toggled = not KeyPicker.Toggled
                KeyPicker:DoClick()
            end
        end))

        Options[Idx] = KeyPicker
        return self
    end

    BaseAddons.__index = Funcs
end

local BaseGroupbox = {}

do
    local Funcs = {}

    function Funcs:AddBlank(Size)
        Library:Create('Frame', {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, Size),
            ZIndex = 1,
            Parent = self.Container,
        })
    end

    function Funcs:AddLabel(Text, DoesWrap)
        local Label = {}
        local Groupbox = self
        local Container = Groupbox.Container

        local TextLabel = Library:CreateLabel({
            Size = UDim2.new(1, -4, 0, 18),
            TextSize = 14,
            Text = Text,
            TextWrapped = DoesWrap or false,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
            Parent = Container,
        })

        if DoesWrap then
            local Y = select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(math.max(120, Container.AbsoluteSize.X), math.huge)))
            TextLabel.Size = UDim2.new(1, -4, 0, math.max(18, Y))
        else
            Library:Create('UIListLayout', {
                Padding = UDim.new(0, 6),
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = TextLabel,
            })
        end

        Label.TextLabel = TextLabel
        Label.Container = Container

        if not DoesWrap then
            setmetatable(Label, BaseAddons)
        end

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        return Label
    end

    function Funcs:AddButton(...)
        local Button = {}
        local Props = select(1, ...)
        if type(Props) == 'table' then
            Button.Text = Props.Text
            Button.Func = Props.Func
        else
            Button.Text = select(1, ...)
            Button.Func = select(2, ...)
        end

        local Groupbox = self
        local Container = Groupbox.Container
        local rowHeight = InputService.TouchEnabled and 26 or 20

        local Outer = Library:Create('TextButton', {
            Text = '',
            AutoButtonColor = false,
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, rowHeight),
            ZIndex = 7,
            Parent = Container,
        })

        local Inner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 7,
            Parent = Outer,
        })

        Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            TextSize = 14,
            Text = Button.Text,
            ZIndex = 8,
            Parent = Inner,
        })

        Library:ApplyButtonGradient(Inner, 255, 155)
        Library:AddToRegistry(Outer, { BorderColor3 = 'Black' })
        Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        Outer.MouseButton1Click:Connect(function()
            Library:SafeCallback(Button.Func)
        end)

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        return Button
    end

    function Funcs:AddInput(Idx, Info)
        local Textbox = {
            Value = Info.Default or '',
            Numeric = Info.Numeric or false,
            Finished = Info.Finished or false,
            Type = 'Input',
            Callback = Info.Callback or function() end,
        }

        local Groupbox = self
        local Container = Groupbox.Container
        local boxHeight = InputService.TouchEnabled and 26 or 20

        if Info.Text then
            Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 16),
                TextSize = 14,
                Text = Info.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5,
                Parent = Container,
            })
            Groupbox:AddBlank(1)
        end

        local TextBoxOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, boxHeight),
            ZIndex = 5,
            Parent = Container,
        })

        local TextBoxInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = TextBoxOuter,
        })
        Library:ApplyButtonGradient(TextBoxInner, 255, 175)
        Library:AddToRegistry(TextBoxInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        local Box = Library:Create('TextBox', {
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 5, 0, 0),
            Size = UDim2.new(1, -10, 1, 0),
            Font = Library.Font,
            PlaceholderColor3 = Color3.fromRGB(190, 190, 190),
            PlaceholderText = Info.Placeholder or '',
            Text = Info.Default or '',
            TextColor3 = Library.FontColor,
            TextSize = 14,
            TextStrokeTransparency = 0,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 7,
            Parent = TextBoxInner,
        })
        Library:ApplyTextStroke(Box)

        function Textbox:SetValue(Text)
            Textbox.Value = tostring(Text or '')
            Box.Text = Textbox.Value
            Library:SafeCallback(Textbox.Callback, Textbox.Value)
            if Textbox.Changed then Library:SafeCallback(Textbox.Changed, Textbox.Value) end
        end

        function Textbox:OnChanged(Func)
            Textbox.Changed = Func
            Func(Textbox.Value)
        end

        Box.FocusLost:Connect(function()
            Textbox:SetValue(Box.Text)
            Library:AttemptSave()
        end)

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        Options[Idx] = Textbox
        return Textbox
    end

    function Funcs:AddToggle(Idx, Info)
        local Toggle = {
            Value = Info.Default or false,
            Type = 'Toggle',
            Callback = Info.Callback or function() end,
            Addons = {},
            Risky = Info.Risky,
        }

        local Groupbox = self
        local Container = Groupbox.Container
        local boxSize = InputService.TouchEnabled and 18 or 14

        local ToggleOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(0, boxSize, 0, boxSize),
            ZIndex = 5,
            Parent = Container,
        })

        local ToggleInner = Library:Create('Frame', {
            BackgroundColor3 = Toggle.Value and Library.AccentColor or Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = ToggleOuter,
        })
        Library:ApplyButtonGradient(ToggleInner, 255, 160)

        local ToggleLabel = Library:CreateLabel({
            Size = UDim2.new(0, 210, 1, 0),
            Position = UDim2.new(1, 6, 0, 0),
            TextSize = 14,
            Text = Info.Text,
            TextColor3 = Toggle.Risky and Library.RiskColor or Library.FontColor,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = ToggleInner,
        })

        Library:Create('UIListLayout', {
            Padding = UDim.new(0, 5),
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = ToggleLabel,
        })

        local ToggleRegion = Library:Create('TextButton', {
            Text = '',
            AutoButtonColor = false,
            BackgroundTransparency = 1,
            Size = UDim2.new(0, 150, 1, 0),
            ZIndex = 8,
            Parent = ToggleOuter,
        })

        function Toggle:Display()
            ToggleInner.BackgroundColor3 = Toggle.Value and Library.AccentColor or Library.MainColor
            Library:SafeCallback(Toggle.Callback, Toggle.Value)
            if Toggle.Changed then Library:SafeCallback(Toggle.Changed, Toggle.Value) end
            Library:UpdateDependencyBoxes()
        end

        function Toggle:OnChanged(Func)
            Toggle.Changed = Func
            Func(Toggle.Value)
        end

        function Toggle:SetValue(Bool)
            Toggle.Value = not not Bool
            Toggle:Display()
        end

        ToggleRegion.MouseButton1Click:Connect(function()
            Toggle:SetValue(not Toggle.Value)
            Library:AttemptSave()
        end)

        Groupbox:AddBlank((Info.BlankSize or 5) + (InputService.TouchEnabled and 5 or 2))
        Groupbox:Resize()

        Toggle.TextLabel = ToggleLabel
        Toggle.Container = Container
        setmetatable(Toggle, BaseAddons)
        Toggles[Idx] = Toggle
        return Toggle
    end

    function Funcs:AddSlider(Idx, Info)
        local Slider = {
            Value = Info.Default,
            Min = Info.Min,
            Max = Info.Max,
            Rounding = Info.Rounding or 0,
            Type = 'Slider',
            Callback = Info.Callback or function() end,
        }

        local Groupbox = self
        local Container = Groupbox.Container
        local sliderHeight = InputService.TouchEnabled and 20 or 14

        if not Info.Compact then
            Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 12),
                TextSize = 14,
                Text = Info.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Bottom,
                ZIndex = 5,
                Parent = Container,
            })
            Groupbox:AddBlank(3)
        end

        local SliderOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, sliderHeight),
            ZIndex = 5,
            Parent = Container,
        })

        local SliderInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = SliderOuter,
        })
        Library:ApplyButtonGradient(SliderInner, 255, 165)

        local Fill = Library:Create('Frame', {
            BackgroundColor3 = Library.AccentColor,
            BorderColor3 = Library.AccentColorDark,
            Size = UDim2.new(0, 0, 1, 0),
            ZIndex = 7,
            Parent = SliderInner,
        })
        Library:ApplyButtonGradient(Fill, 255, 155)

        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            TextSize = 14,
            Text = tostring(Slider.Value),
            ZIndex = 9,
            Parent = SliderInner,
        })

        local function Round(Value)
            if Slider.Rounding == 0 then
                return math.floor(Value)
            end
            return tonumber(string.format('%.' .. Slider.Rounding .. 'f', Value))
        end

        function Slider:Display()
            local suffix = Info.Suffix or ''
            if Info.Compact then
                DisplayLabel.Text = Info.Text .. ': ' .. Slider.Value .. suffix
            elseif Info.HideMax then
                DisplayLabel.Text = tostring(Slider.Value .. suffix)
            else
                DisplayLabel.Text = string.format('%s/%s', Slider.Value .. suffix, Slider.Max .. suffix)
            end

            local maxW = math.max(1, SliderInner.AbsoluteSize.X)
            local x = math.ceil(Library:MapValue(Slider.Value, Slider.Min, Slider.Max, 0, maxW))
            Fill.Size = UDim2.new(0, math.clamp(x, 0, maxW), 1, 0)
        end

        SliderInner:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
            Slider:Display()
        end)

        function Slider:OnChanged(Func)
            Slider.Changed = Func
            Func(Slider.Value)
        end

        function Slider:SetValue(Str)
            local num = tonumber(Str)
            if not num then return end
            Slider.Value = Round(math.clamp(num, Slider.Min, Slider.Max))
            Slider:Display()
            Library:SafeCallback(Slider.Callback, Slider.Value)
            if Slider.Changed then Library:SafeCallback(Slider.Changed, Slider.Value) end
        end

        SliderInner.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) then
                TrackDrag(Input, function(pos)
                    local maxW = math.max(1, SliderInner.AbsoluteSize.X)
                    local clampedX = math.clamp(pos.X - SliderInner.AbsolutePosition.X, 0, maxW)
                    Slider:SetValue(Library:MapValue(clampedX, 0, maxW, Slider.Min, Slider.Max))
                end)
                Library:AttemptSave()
            end
        end)

        Slider:Display()
        Groupbox:AddBlank(Info.BlankSize or 6)
        Groupbox:Resize()
        Options[Idx] = Slider
        return Slider
    end

    function Funcs:AddDropdown(Idx, Info)
        if Info.SpecialType == 'Player' then
            Info.Values = GetPlayersString()
            Info.AllowNull = true
        elseif Info.SpecialType == 'Team' then
            Info.Values = GetTeamsString()
            Info.AllowNull = true
        end

        local Dropdown = {
            Values = Info.Values or {},
            Value = Info.Multi and {} or Info.Default,
            Multi = Info.Multi,
            Type = 'Dropdown',
            SpecialType = Info.SpecialType,
            Callback = Info.Callback or function() end,
        }

        local Groupbox = self
        local Container = Groupbox.Container
        local dropHeight = InputService.TouchEnabled and 26 or 20
        local itemHeight = InputService.TouchEnabled and 26 or 20

        if Info.Text and not Info.Compact then
            Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 12),
                TextSize = 14,
                Text = Info.Text,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextYAlignment = Enum.TextYAlignment.Bottom,
                ZIndex = 5,
                Parent = Container,
            })
            Groupbox:AddBlank(3)
        end

        local DropdownOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, dropHeight),
            ZIndex = 5,
            Parent = Container,
        })

        local DropdownInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = DropdownOuter,
        })
        Library:ApplyButtonGradient(DropdownInner, 255, 160)

        local DropdownButton = Library:Create('TextButton', {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            Text = '',
            ZIndex = 10,
            Active = true,
            Parent = DropdownInner,
        })

        local ItemList = Library:CreateLabel({
            Position = UDim2.new(0, 6, 0, 0),
            Size = UDim2.new(1, -20, 1, 0),
            TextSize = 14,
            Text = '--',
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 7,
            Parent = DropdownInner,
        })

        local ListOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            ZIndex = 55,
            Visible = false,
            Parent = ScreenGui,
        })

        local Scrolling = Library:Create('ScrollingFrame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(1, 0, 1, 0),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            ScrollBarThickness = 4,
            ZIndex = 57,
            Parent = ListOuter,
        })
        Library:ApplySoftUiGradient(Scrolling)

        Library:Create('UIListLayout', {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = Scrolling,
        })

        function Dropdown:Display()
            if Info.Multi then
                local picked = {}
                for _, v in next, Dropdown.Values do
                    if Dropdown.Value[v] then
                        table.insert(picked, v)
                    end
                end
                ItemList.Text = #picked > 0 and table.concat(picked, ', ') or '--'
            else
                ItemList.Text = tostring(Dropdown.Value or '--')
            end
        end

        function Dropdown:BuildDropdownList()
            for _, child in next, Scrolling:GetChildren() do
                if child:IsA('TextButton') then
                    child:Destroy()
                end
            end

            local count = 0
            for _, Value in next, Dropdown.Values do
                count = count + 1
                local optBtn = Library:Create('TextButton', {
                    BackgroundColor3 = Library.MainColor,
                    BorderColor3 = Library.OutlineColor,
                    Size = UDim2.new(1, 0, 0, itemHeight),
                    Text = tostring(Value),
                    Font = Library.Font,
                    TextSize = 13,
                    TextColor3 = Library.FontColor,
                    ZIndex = 58,
                    Parent = Scrolling,
                })
                Library:ApplyTextStroke(optBtn)
                Library:ApplyButtonGradient(optBtn, 255, 175)

                optBtn.MouseButton1Click:Connect(function()
                    if Info.Multi then
                        Dropdown.Value[Value] = not Dropdown.Value[Value]
                    else
                        Dropdown.Value = Value
                        ListOuter.Visible = false
                    end
                    Dropdown:Display()
                    Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                    if Dropdown.Changed then Library:SafeCallback(Dropdown.Changed, Dropdown.Value) end
                    Library:AttemptSave()
                end)
            end

            Scrolling.CanvasSize = UDim2.fromOffset(0, count * itemHeight)
            ListOuter.Size = UDim2.fromOffset(math.max(120, DropdownOuter.AbsoluteSize.X), math.min(count * itemHeight, 8 * itemHeight))
        end

        function Dropdown:SetValues(NewValues)
            Dropdown.Values = NewValues or {}
            Dropdown:BuildDropdownList()
        end

        function Dropdown:SetValue(Val)
            Dropdown.Value = Val
            Dropdown:Display()
            Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
            if Dropdown.Changed then Library:SafeCallback(Dropdown.Changed, Dropdown.Value) end
        end

        function Dropdown:OnChanged(Func)
            Dropdown.Changed = Func
            Func(Dropdown.Value)
        end

        DropdownButton.MouseButton1Click:Connect(function()
            ListOuter.Position = UDim2.fromOffset(DropdownOuter.AbsolutePosition.X, DropdownOuter.AbsolutePosition.Y + DropdownOuter.AbsoluteSize.Y + 2)
            ListOuter.Size = UDim2.fromOffset(math.max(120, DropdownOuter.AbsoluteSize.X), math.min(#Dropdown.Values * itemHeight, 8 * itemHeight))
            ListOuter.Visible = not ListOuter.Visible
        end)

        Dropdown:BuildDropdownList()
        Dropdown:Display()
        Groupbox:AddBlank(Info.BlankSize or 5)
        Groupbox:Resize()
        Options[Idx] = Dropdown
        return Dropdown
    end

    function Funcs:AddDependencyBox()
        local Depbox = { Dependencies = {} }
        local Groupbox = self

        local Holder = Library:Create('Frame', {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            Visible = false,
            Parent = Groupbox.Container,
        })

        local Layout = Library:Create('UIListLayout', {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = Holder,
        })

        function Depbox:Resize()
            Holder.Size = UDim2.new(1, 0, 0, Layout.AbsoluteContentSize.Y)
            Groupbox:Resize()
        end

        function Depbox:Update()
            for _, Dependency in next, Depbox.Dependencies do
                if Dependency[1].Value ~= Dependency[2] then
                    Holder.Visible = false
                    Depbox:Resize()
                    return
                end
            end
            Holder.Visible = true
            Depbox:Resize()
        end

        function Depbox:SetupDependencies(Dependencies)
            Depbox.Dependencies = Dependencies
            Depbox:Update()
        end

        Depbox.Container = Holder
        setmetatable(Depbox, BaseGroupbox)
        table.insert(Library.DependencyBoxes, Depbox)
        return Depbox
    end

    BaseGroupbox.__index = Funcs
end

do
    Library.NotificationArea = Library:Create('Frame', {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 10, 0, 46),
        Size = UDim2.new(0, 300, 0, 200),
        ZIndex = 100,
        Parent = ScreenGui,
    })

    Library:Create('UIListLayout', {
        Padding = UDim.new(0, 4),
        FillDirection = Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = Library.NotificationArea,
    })

    local WatermarkOuter = Library:Create('Frame', {
        BorderColor3 = Color3.new(0, 0, 0),
        Position = UDim2.new(0, 100, 0, 8),
        Size = UDim2.new(0, 213, 0, 22),
        ZIndex = 200,
        Visible = false,
        Parent = ScreenGui,
    })
    Library:ApplySoftUiGradient(WatermarkOuter)

    local WatermarkInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 201,
        Parent = WatermarkOuter,
    })
    Library:AddToRegistry(WatermarkInner, { BorderColor3 = 'AccentColor' })

    local WatermarkLabel = Library:CreateLabel({
        Position = UDim2.new(0, 5, 0, 0),
        Size = UDim2.new(1, -10, 1, 0),
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 203,
        Parent = WatermarkInner,
    })

    Library.Watermark = WatermarkOuter
    Library.WatermarkText = WatermarkLabel
    Library:MakeDraggable(Library.Watermark)
end

function Library:SetWatermarkVisibility(Bool)
    Library.Watermark.Visible = Bool
end

function Library:SetWatermark(Text)
    local X, Y = Library:GetTextBounds(Text, Library.Font, 14)
    Library.Watermark.Size = UDim2.new(0, X + 15, 0, (Y * 1.5) + 3)
    Library:SetWatermarkVisibility(true)
    Library.WatermarkText.Text = Text
end

function Library:Notify(Text, Time)
    local XSize, YSize = Library:GetTextBounds(Text, Library.Font, 14)
    YSize = YSize + 7

    local NotifyOuter = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        Position = UDim2.new(0, 100, 0, 10),
        Size = UDim2.new(0, 0, 0, YSize),
        ClipsDescendants = true,
        ZIndex = 100,
        Parent = Library.NotificationArea,
    })
    Library:ApplySoftUiGradient(NotifyOuter)

    Library:CreateLabel({
        Position = UDim2.new(0, 6, 0, 0),
        Size = UDim2.new(1, -10, 1, 0),
        Text = Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 14,
        ZIndex = 103,
        Parent = NotifyOuter,
    })

    local LeftColor = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, 0),
        ZIndex = 104,
        Parent = NotifyOuter,
    })
    Library:AddToRegistry(LeftColor, { BackgroundColor3 = 'AccentColor' }, true)

    pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, math.min(XSize + 16, 320), 0, YSize), 'Out', 'Quad', 0.35, true)

    task.spawn(function()
        task.wait(Time or 4)
        if NotifyOuter and NotifyOuter.Parent then
            pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), 'Out', 'Quad', 0.35, true)
            task.wait(0.35)
            if NotifyOuter and NotifyOuter.Parent then
                NotifyOuter:Destroy()
            end
        end
    end)
end

function Library:CreateWindow(...)
    local Arguments = { ... }
    local Config = { AnchorPoint = Vector2.zero }

    if type(...) == 'table' then
        Config = ...
    else
        Config.Title = Arguments[1]
        Config.AutoShow = Arguments[2] or false
    end

    if type(Config.Title) ~= 'string' then Config.Title = 'No title' end
    if type(Config.TabPadding) ~= 'number' then Config.TabPadding = 0 end
    if typeof(Config.Position) ~= 'UDim2' then Config.Position = UDim2.fromOffset(175, 50) end
    if typeof(Config.Size) ~= 'UDim2' then
        Config.Size = InputService.TouchEnabled and UDim2.fromOffset(470, 340) or UDim2.fromOffset(550, 600)
    end

    if Config.Center then
        Config.AnchorPoint = Vector2.new(0.5, 0.5)
        Config.Position = UDim2.fromScale(0.5, 0.5)
    end

    local Window = {
        Tabs = {},
        UIMode = Config.UIMode or 'Tabbed',
        DropdownPanels = {},
    }

    local Outer = Library:Create('Frame', {
        AnchorPoint = Config.AnchorPoint,
        BackgroundColor3 = Color3.new(0, 0, 0),
        BorderSizePixel = 0,
        Position = Config.Position,
        Size = Config.Size,
        Visible = false,
        ZIndex = 1,
        Parent = ScreenGui,
    })

    local DropdownContainer = Library:Create('Frame', {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        ZIndex = 1,
        Parent = ScreenGui,
    })

    if InputService.TouchEnabled then
        local MobileToggle = Library:Create('TextButton', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.AccentColor,
            BorderMode = Enum.BorderMode.Inset,
            Position = UDim2.fromOffset(14, 14),
            Size = UDim2.fromOffset(82, 30),
            Font = Library.Font,
            Text = 'Menu',
            TextColor3 = Library.FontColor,
            TextSize = 14,
            ZIndex = 1000,
            Parent = ScreenGui,
        })
        Library:ApplyButtonGradient(MobileToggle, 255, 155)
        Library:MakeDraggable(MobileToggle, 30)
        MobileToggle.MouseButton1Click:Connect(function()
            Library:Toggle()
        end)
    end

    Library:MakeDraggable(Outer, 26)

    local Inner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 1,
        Parent = Outer,
    })
    Library:ApplySoftUiGradient(Inner)
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })

    Library:CreateLabel({
        Position = UDim2.new(0, 7, 0, 0),
        Size = UDim2.new(0, 200, 0, 25),
        Text = Config.Title or '',
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 2,
        Parent = Inner,
    })

    local MainSectionOuter = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor,
        BorderColor3 = Library.OutlineColor,
        Position = UDim2.new(0, 8, 0, 25),
        Size = UDim2.new(1, -16, 1, -33),
        ZIndex = 1,
        Parent = Inner,
    })
    Library:ApplySoftUiGradient(MainSectionOuter)
    Library:AddToRegistry(MainSectionOuter, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

    local TabArea = Library:Create('ScrollingFrame', {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -16, 0, 24),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 0,
        ZIndex = 2,
        Parent = MainSectionOuter,
    })

    local TabListLayout = Library:Create('UIListLayout', {
        Padding = UDim.new(0, Config.TabPadding),
        FillDirection = Enum.FillDirection.Horizontal,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = TabArea,
    })

    TabListLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
        TabArea.CanvasSize = UDim2.fromOffset(TabListLayout.AbsoluteContentSize.X, 0)
    end)

    local TabContainer = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        Position = UDim2.new(0, 8, 0, 33),
        Size = UDim2.new(1, -16, 1, -41),
        ZIndex = 2,
        Parent = MainSectionOuter,
    })
    Library:ApplySoftUiGradient(TabContainer)
    Library:AddToRegistry(TabContainer, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

    local function CreateSideFrame(Parent, Pos, Size)
        local frame = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = Pos,
            Size = Size,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            BottomImage = '',
            TopImage = '',
            ScrollBarThickness = InputService.TouchEnabled and 4 or 0,
            ScrollBarImageColor3 = Library.AccentColor,
            ZIndex = 2,
            Parent = Parent,
        })
        Library:AddToRegistry(frame, { ScrollBarImageColor3 = 'AccentColor' })

        Library:Create('UIPadding', {
            PaddingTop = UDim.new(0, 10),
            Parent = frame,
        })

        local layout = Library:Create('UIListLayout', {
            Padding = UDim.new(0, 10),
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            Parent = frame,
        })

        layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
            frame.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 20)
        end)

        return frame
    end

    function Window:AddTab(Name)
        local Tab = {
            Name = Name,
            Groupboxes = {},
            GroupboxList = {},
            Tabboxes = {},
        }

        local tabButtonWidth = Library:GetTextBounds(Name, Library.Font, 16)

        local TabButton = Library:Create('TextButton', {
            Text = '',
            AutoButtonColor = false,
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(0, tabButtonWidth + 14, 1, 0),
            ZIndex = 3,
            Parent = TabArea,
        })
        Library:ApplyButtonGradient(TabButton, 255, 165)
        Library:AddToRegistry(TabButton, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

        Library:CreateLabel({
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(1, 0, 1, -1),
            Text = Name,
            ZIndex = 4,
            Parent = TabButton,
        })

        local TabFrame = Library:Create('Frame', {
            Name = 'TabFrame',
            BackgroundTransparency = 1,
            Position = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            Visible = false,
            ZIndex = 2,
            Parent = TabContainer,
        })

        local LeftSide = CreateSideFrame(TabFrame, UDim2.new(0, 7, 0, 2), UDim2.new(0.5, -10, 1, -4))
        local RightSide = CreateSideFrame(TabFrame, UDim2.new(0.5, 5, 0, 2), UDim2.new(0.5, -10, 1, -4))

        function Tab:ShowTab()
            for _, OtherTab in next, Window.Tabs do
                OtherTab:HideTab()
            end
            TabButton.BackgroundColor3 = Library.MainColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'MainColor'
            TabFrame.Visible = true
        end

        function Tab:HideTab()
            TabButton.BackgroundColor3 = Library.BackgroundColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'BackgroundColor'
            TabFrame.Visible = false
        end

        function Tab:AddGroupbox(Info)
            local Groupbox = {}
            local parentSide = Info.Side == 1 and LeftSide or RightSide

            local BoxOuter = Library:Create('Frame', {
                BackgroundColor3 = Library.BackgroundColor,
                BorderColor3 = Library.OutlineColor,
                BorderMode = Enum.BorderMode.Inset,
                Size = UDim2.new(1, 0, 0, 100),
                ZIndex = 2,
                Parent = parentSide,
            })
            Library:ApplySoftUiGradient(BoxOuter)
            Library:AddToRegistry(BoxOuter, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

            local BoxInner = Library:Create('Frame', {
                BackgroundColor3 = Library.BackgroundColor,
                BorderColor3 = Color3.new(0, 0, 0),
                Size = UDim2.new(1, -2, 1, -2),
                Position = UDim2.new(0, 1, 0, 1),
                ZIndex = 4,
                Parent = BoxOuter,
            })
            Library:AddToRegistry(BoxInner, { BackgroundColor3 = 'BackgroundColor' })

            local Highlight = Library:Create('Frame', {
                BackgroundColor3 = Library.AccentColor,
                BorderSizePixel = 0,
                Size = UDim2.new(1, 0, 0, 1),
                ZIndex = 5,
                Parent = BoxInner,
            })
            Library:AddToRegistry(Highlight, { BackgroundColor3 = 'AccentColor' })

            local labelWidth = Library:GetTextBounds(Info.Name, Library.Font, 13)
            local LabelBackdrop = Library:Create('Frame', {
                BackgroundColor3 = Library.BackgroundColor,
                BorderSizePixel = 0,
                Position = UDim2.new(0, 8, 0, -7),
                Size = UDim2.new(0, labelWidth + 8, 0, 14),
                ZIndex = 6,
                Parent = BoxInner,
            })
            Library:AddToRegistry(LabelBackdrop, { BackgroundColor3 = 'BackgroundColor' })

            Library:CreateLabel({
                Size = UDim2.new(1, 0, 1, 0),
                Position = UDim2.new(0, 0, 0, 0),
                TextSize = 13,
                Text = Info.Name,
                TextXAlignment = Enum.TextXAlignment.Center,
                ZIndex = 7,
                Parent = LabelBackdrop,
            })

            local Container = Library:Create('Frame', {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 4, 0, 14),
                Size = UDim2.new(1, -4, 1, -14),
                ZIndex = 1,
                Parent = BoxInner,
            })

            Library:Create('UIListLayout', {
                FillDirection = Enum.FillDirection.Vertical,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = Container,
            })

            function Groupbox:Resize()
                local totalSize = 0
                for _, Element in next, Groupbox.Container:GetChildren() do
                    if not Element:IsA('UIListLayout') and Element.Visible then
                        totalSize = totalSize + Element.Size.Y.Offset
                    end
                end
                BoxOuter.Size = UDim2.new(1, 0, 0, 24 + totalSize)
            end

            Groupbox.BoxOuter = BoxOuter
            Groupbox.BoxInner = BoxInner
            Groupbox.Container = Container
            setmetatable(Groupbox, BaseGroupbox)

            Groupbox:AddBlank(3)
            Groupbox:Resize()

            Tab.Groupboxes[Info.Name] = Groupbox
            table.insert(Tab.GroupboxList, Groupbox)

            return Groupbox
        end

        function Tab:AddLeftGroupbox(Name)
            return Tab:AddGroupbox({ Side = 1, Name = Name })
        end

        function Tab:AddRightGroupbox(Name)
            return Tab:AddGroupbox({ Side = 2, Name = Name })
        end

        TabButton.MouseButton1Click:Connect(function()
            Tab:ShowTab()
        end)

        if #TabContainer:GetChildren() == 1 then
            Tab:ShowTab()
        end

        Window.Tabs[Name] = Tab
        return Tab
    end

    local toggled = false

    function Library:Toggle()
        toggled = not toggled
        Outer.Visible = toggled and (Window.UIMode == 'Tabbed')
        DropdownContainer.Visible = toggled and (Window.UIMode == 'Dropdown')
    end

    function Window:SetUIMode(Mode)
        if Mode ~= 'Tabbed' and Mode ~= 'Dropdown' then return end
        Window.UIMode = Mode
        if toggled then
            Outer.Visible = (Mode == 'Tabbed')
            DropdownContainer.Visible = (Mode == 'Dropdown')
        end
    end

    Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
        if not Processed and (Input.KeyCode == Enum.KeyCode.RightControl or Input.KeyCode == Enum.KeyCode.RightShift) then
            Library:Toggle()
        end
    end))

    if Config.AutoShow then
        task.spawn(Library.Toggle)
    end

    Window.Holder = Outer
    return Window
end

Library:GiveSignal(Players.PlayerAdded:Connect(function()
    local playerList = GetPlayersString()
    for _, Value in next, Options do
        if Value.Type == 'Dropdown' and Value.SpecialType == 'Player' then
            Value:SetValues(playerList)
        end
    end
end))

if getgenv then
    getgenv().Library = Library
end

return Library
