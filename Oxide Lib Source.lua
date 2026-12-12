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
            ColorSequenceKeypoint.new(1, Color3.fromRGB(BottomRgb or 135, BottomRgb or 135, BottomRgb or 135)),
        }),
        Rotation = 90,
        Parent = Parent,
    })
end

function Library:IsPrimaryInput(Input)
    return Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch
end

function Library:IsSecondaryInput(Input)
    return Input.UserInputType == Enum.UserInputType.MouseButton2
end

function Library:GetPointerPosition(Input)
    if Input and Input.Position and (Input.UserInputType == Enum.UserInputType.Touch or Input.UserInputType.MouseMovement) then
        return Vector2.new(Input.Position.X, Input.Position.Y)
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

        Library:Create('ImageLabel', {
            BorderSizePixel = 0,
            Size = UDim2.new(1, -2, 1, -2),
            Position = UDim2.fromOffset(1, 1),
            ZIndex = 8,
            Image = 'http://www.roblox.com/asset/?id=12977615774',
            Visible = not not Info.Transparency,
            Parent = DisplayFrame,
        })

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

        Library:Create('UIGradient', {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212)),
            }),
            Rotation = 90,
            Parent = HueBoxInner,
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

        local TransparencyBoxInner, TransparencyCursor
        if Info.Transparency then
            local TransparencyBoxOuter = Library:Create('Frame', {
                BorderColor3 = Color3.new(0, 0, 0),
                Position = UDim2.fromOffset(4, 251),
                Size = UDim2.new(1, -8, 0, 15),
                ZIndex = 63,
                Parent = PickerFrameInner,
            })

            TransparencyBoxInner = Library:Create('Frame', {
                BackgroundColor3 = ColorPicker.Value,
                BorderColor3 = Library.OutlineColor,
                BorderMode = Enum.BorderMode.Inset,
                Size = UDim2.new(1, 0, 1, 0),
                ZIndex = 63,
                Parent = TransparencyBoxOuter,
            })
            Library:AddToRegistry(TransparencyBoxInner, { BorderColor3 = 'OutlineColor' })

            Library:Create('ImageLabel', {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 1, 0),
                Image = 'http://www.roblox.com/asset/?id=12978095818',
                ZIndex = 64,
                Parent = TransparencyBoxInner,
            })

            TransparencyCursor = Library:Create('Frame', {
                BackgroundColor3 = Color3.new(1, 1, 1),
                AnchorPoint = Vector2.new(0.5, 0),
                BorderColor3 = Color3.new(0, 0, 0),
                Size = UDim2.new(0, 2, 1, 0),
                ZIndex = 65,
                Parent = TransparencyBoxInner,
            })
        end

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

        local ContextMenu = {
            Options = {},
            Container = Library:Create('Frame', {
                BorderColor3 = Color3.new(),
                ZIndex = 70,
                Visible = false,
                Parent = ScreenGui,
            }),
        }

        ContextMenu.Inner = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 71,
            Parent = ContextMenu.Container,
        })

        Library:Create('UIListLayout', {
            Name = 'Layout',
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = ContextMenu.Inner,
        })

        Library:Create('UIPadding', {
            Name = 'Padding',
            PaddingLeft = UDim.new(0, 6),
            PaddingRight = UDim.new(0, 6),
            Parent = ContextMenu.Inner,
        })

        local function updateMenuPosition()
            ContextMenu.Container.Position = UDim2.fromOffset(
                DisplayFrame.AbsolutePosition.X + DisplayFrame.AbsoluteSize.X + 4,
                DisplayFrame.AbsolutePosition.Y + 1
            )
        end

        local function updateMenuSize()
            local menuWidth = 80
            for _, btn in next, ContextMenu.Inner:GetChildren() do
                if btn:IsA('TextButton') then
                    menuWidth = math.max(menuWidth, btn.TextBounds.X + 12)
                end
            end
            ContextMenu.Container.Size = UDim2.fromOffset(
                menuWidth,
                ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
            )
        end

        DisplayFrame:GetPropertyChangedSignal('AbsolutePosition'):Connect(updateMenuPosition)
        ContextMenu.Inner.Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(updateMenuSize)
        task.spawn(updateMenuPosition)
        task.spawn(updateMenuSize)

        Library:AddToRegistry(ContextMenu.Inner, {
            BackgroundColor3 = 'BackgroundColor',
            BorderColor3 = 'OutlineColor',
        })

        function ContextMenu:Show()
            updateMenuPosition()
            updateMenuSize()
            self.Container.Visible = true
            Library.OpenedFrames[self.Container] = true
        end

        function ContextMenu:Hide()
            self.Container.Visible = false
            Library.OpenedFrames[self.Container] = nil
        end

        function ContextMenu:AddOption(Str, Callback)
            local cb = type(Callback) == 'function' and Callback or function() end
            local Button = Library:Create('TextButton', {
                BackgroundTransparency = 1,
                Font = Library.Font,
                Size = UDim2.new(1, 0, 0, 20),
                TextSize = 13,
                Text = Str,
                TextColor3 = Library.FontColor,
                ZIndex = 72,
                Parent = self.Inner,
                TextXAlignment = Enum.TextXAlignment.Left,
            })
            Library:ApplyTextStroke(Button)
            Library:AddToRegistry(Button, { TextColor3 = 'FontColor' })
            Library:OnHighlight(Button, Button, { TextColor3 = 'AccentColor' }, { TextColor3 = 'FontColor' })
            Button.MouseButton1Click:Connect(function()
                cb()
                ContextMenu:Hide()
            end)
            updateMenuSize()
        end

        local QuickMenuBtn = Library:Create('TextButton', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Position = UDim2.new(1, -42, 0, 4),
            Size = UDim2.fromOffset(38, 16),
            Font = Library.Font,
            Text = 'More',
            TextColor3 = Library.FontColor,
            TextSize = 12,
            ZIndex = 65,
            Parent = PickerFrameInner,
        })
        Library:ApplyTextStroke(QuickMenuBtn)
        Library:AddToRegistry(QuickMenuBtn, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor', TextColor3 = 'FontColor' })
        QuickMenuBtn.MouseButton1Click:Connect(function()
            if ContextMenu.Container.Visible then
                ContextMenu:Hide()
            else
                ContextMenu:Show()
            end
        end)

        ContextMenu:AddOption('Copy color', function()
            Library.ColorClipboard = ColorPicker.Value
            Library:Notify('Copied color!', 2)
        end)

        ContextMenu:AddOption('Paste color', function()
            if not Library.ColorClipboard then
                return Library:Notify('You have not copied a color!', 2)
            end
            ColorPicker:SetValueRGB(Library.ColorClipboard)
        end)

        ContextMenu:AddOption('Copy HEX', function()
            pcall(setclipboard, ColorPicker.Value:ToHex())
            Library:Notify('Copied hex code to clipboard!', 2)
        end)

        ContextMenu:AddOption('Copy RGB', function()
            local c = ColorPicker.Value
            pcall(setclipboard, table.concat({ math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255) }, ', '))
            Library:Notify('Copied RGB values to clipboard!', 2)
        end)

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

            Library:Create(DisplayFrame, {
                BackgroundColor3 = ColorPicker.Value,
                BackgroundTransparency = ColorPicker.Transparency,
                BorderColor3 = Library:GetDarkerColor(ColorPicker.Value),
            })

            if TransparencyBoxInner then
                TransparencyBoxInner.BackgroundColor3 = ColorPicker.Value
                TransparencyCursor.Position = UDim2.new(1 - ColorPicker.Transparency, 0, 0, 0)
            end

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
            ContextMenu:Hide()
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
                ContextMenu:Hide()
                ColorPicker:Show()
                justOpenedPicker = true
                task.delay(0.05, function()
                    justOpenedPicker = false
                end)
            end
        end)

        DisplayFrame.InputBegan:Connect(function(Input)
            if Library:IsSecondaryInput(Input) then
                ContextMenu:Show()
                ColorPicker:Hide()
            end
        end)

        if TransparencyBoxInner then
            TransparencyBoxInner.InputBegan:Connect(function(Input)
                if Library:IsPrimaryInput(Input) then
                    TrackDrag(Input, function(pos)
                        local minX = TransparencyBoxInner.AbsolutePosition.X
                        local maxX = minX + TransparencyBoxInner.AbsoluteSize.X
                        local mouseX = math.clamp(pos.X, minX, maxX)

                        ColorPicker.Transparency = 1 - ((mouseX - minX) / (maxX - minX))
                        ColorPicker:Display()
                    end)
                    Library:AttemptSave()
                end
            end)
        end

        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) and not justOpenedPicker then
                local pt = Library:GetPointerPosition(Input)
                if PickerFrameOuter.Visible and not Library:IsPointInsideFrame(pt, PickerFrameOuter) and not Library:IsPointInsideFrame(pt, DisplayFrame) and not Library:IsPointInsideFrame(pt, ContextMenu.Container) then
                    ColorPicker:Hide()
                end

                if ContextMenu.Container.Visible and not Library:IsPointInsideFrame(pt, ContextMenu.Container) and not Library:IsPointInsideFrame(pt, QuickMenuBtn) then
                    ContextMenu:Hide()
                end
            end

            if Library:IsSecondaryInput(Input) and ContextMenu.Container.Visible then
                local pt = Library:GetPointerPosition(Input)
                if not Library:IsPointInsideFrame(pt, ContextMenu.Container) and not Library:IsPointInsideFrame(pt, DisplayFrame) then
                    ContextMenu:Hide()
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
        Library:AddToRegistry(PickInner, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            TextSize = 13,
            Text = Info.Default,
            TextWrapped = true,
            ZIndex = 10,
            Parent = PickInner,
        })

        local ModeSelectOuter = Library:Create('Frame', {
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1),
            Size = UDim2.new(0, 68, 0, 62),
            Visible = false,
            ZIndex = 65,
            Parent = ScreenGui,
        })

        ToggleLabel:GetPropertyChangedSignal('AbsolutePosition'):Connect(function()
            ModeSelectOuter.Position = UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y + 1)
        end)

        local ModeSelectInner = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 66,
            Parent = ModeSelectOuter,
        })
        Library:AddToRegistry(ModeSelectInner, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

        Library:Create('UIListLayout', {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = ModeSelectInner,
        })

        local ContainerLabel = Library:CreateLabel({
            TextXAlignment = Enum.TextXAlignment.Left,
            Size = UDim2.new(1, 0, 0, 18),
            TextSize = 13,
            Visible = false,
            ZIndex = 110,
            Parent = Library.KeybindContainer,
        }, true)

        local Modes = Info.Modes or { 'Always', 'Toggle', 'Hold' }
        local ModeButtons = {}

        for _, Mode in next, Modes do
            local ModeButton = {}
            local Label = Library:Create('TextButton', {
                BackgroundTransparency = 1,
                Font = Library.Font,
                Size = UDim2.new(1, 0, 0, 18),
                TextSize = 13,
                Text = Mode,
                TextColor3 = Library.FontColor,
                ZIndex = 67,
                Parent = ModeSelectInner,
            })
            Library:ApplyTextStroke(Label)
            Library:AddToRegistry(Label, { TextColor3 = 'FontColor' })

            function ModeButton:Select()
                for _, Button in next, ModeButtons do
                    Button:Deselect()
                end
                KeyPicker.Mode = Mode
                Label.TextColor3 = Library.AccentColor
                Library.RegistryMap[Label].Properties.TextColor3 = 'AccentColor'
                ModeSelectOuter.Visible = false
                Library.OpenedFrames[ModeSelectOuter] = nil
            end

            function ModeButton:Deselect()
                KeyPicker.Mode = nil
                Label.TextColor3 = Library.FontColor
                Library.RegistryMap[Label].Properties.TextColor3 = 'FontColor'
            end

            Label.MouseButton1Click:Connect(function()
                ModeButton:Select()
                KeyPicker:Update()
                Library:AttemptSave()
            end)

            if Mode == KeyPicker.Mode then
                ModeButton:Select()
            end

            ModeButtons[Mode] = ModeButton
        end

        function KeyPicker:Update()
            if Info.NoUI then return end

            local state = KeyPicker:GetState()
            ContainerLabel.Text = string.format('[%s] %s (%s)', KeyPicker.Value, Info.Text, KeyPicker.Mode)
            ContainerLabel.Visible = true
            ContainerLabel.TextColor3 = state and Library.AccentColor or Library.FontColor
            Library.RegistryMap[ContainerLabel].Properties.TextColor3 = state and 'AccentColor' or 'FontColor'

            local ySize = 0
            local xSize = 0
            for _, Label in next, Library.KeybindContainer:GetChildren() do
                if Label:IsA('TextLabel') and Label.Visible then
                    ySize = ySize + 18
                    xSize = math.max(xSize, Label.TextBounds.X)
                end
            end
            Library.KeybindFrame.Size = UDim2.new(0, math.max(xSize + 10, 210), 0, ySize + 23)
        end

        function KeyPicker:GetState()
            if KeyPicker.Mode == 'Always' then
                return true
            elseif KeyPicker.Mode == 'Hold' then
                if KeyPicker.Value == 'None' then return false end
                local key = KeyPicker.Value
                if key == 'MB1' or key == 'MB2' then
                    return (key == 'MB1' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1))
                        or (key == 'MB2' and InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
                end
                return Enum.KeyCode[key] and InputService:IsKeyDown(Enum.KeyCode[key]) or false
            end
            return KeyPicker.Toggled
        end

        function KeyPicker:SetValue(Data)
            local key, mode = Data[1], Data[2]
            DisplayLabel.Text = key
            KeyPicker.Value = key
            ModeButtons[mode]:Select()
            KeyPicker:Update()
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
        local justOpenedMode = false

        PickOuter.MouseButton1Click:Connect(function()
            if picking then return end
            if InputService.TouchEnabled and ParentObj.Type == 'Toggle' and KeyPicker.SyncToggleState then
                KeyPicker.Toggled = not KeyPicker.Toggled
                KeyPicker:DoClick()
                KeyPicker:Update()
                return
            end

            picking = true
            DisplayLabel.Text = ''

            local stopped = false
            local dots = ''
            task.spawn(function()
                while not stopped do
                    dots = (dots == '...') and '.' or (dots .. '.')
                    DisplayLabel.Text = dots
                    task.wait(0.4)
                end
            end)

            task.wait(0.2)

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

                stopped = true
                picking = false
                DisplayLabel.Text = key
                KeyPicker.Value = key
                KeyPicker:Update()

                Library:SafeCallback(KeyPicker.ChangedCallback, Captured.KeyCode or Captured.UserInputType)
                Library:SafeCallback(KeyPicker.Changed, Captured.KeyCode or Captured.UserInputType)
                Library:AttemptSave()
                conn:Disconnect()
            end)
        end)

        PickOuter.InputBegan:Connect(function(Input)
            if Library:IsSecondaryInput(Input) then
                ModeSelectOuter.Visible = true
                Library.OpenedFrames[ModeSelectOuter] = true
                justOpenedMode = true
                task.delay(0.05, function()
                    justOpenedMode = false
                end)
            end
        end)

        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if not picking then
                if KeyPicker.Mode == 'Toggle' then
                    local key = KeyPicker.Value
                    local matched = false
                    if key == 'MB1' and Input.UserInputType == Enum.UserInputType.MouseButton1 then
                        matched = true
                    elseif key == 'MB2' and Input.UserInputType == Enum.UserInputType.MouseButton2 then
                        matched = true
                    elseif Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == key then
                        matched = true
                    end

                    if matched then
                        KeyPicker.Toggled = not KeyPicker.Toggled
                        KeyPicker:DoClick()
                    end
                end
                KeyPicker:Update()
            end

            if Library:IsPrimaryInput(Input) and not justOpenedMode then
                local pt = Library:GetPointerPosition(Input)
                if ModeSelectOuter.Visible and not Library:IsPointInsideFrame(pt, ModeSelectOuter) and not Library:IsPointInsideFrame(pt, PickOuter) then
                    ModeSelectOuter.Visible = false
                    Library.OpenedFrames[ModeSelectOuter] = nil
                end
            end
        end))

        Library:GiveSignal(InputService.InputEnded:Connect(function()
            if not picking then
                KeyPicker:Update()
            end
        end))

        KeyPicker:Update()
        Options[Idx] = KeyPicker
        return self
    end

    BaseAddons.__index = Funcs
    BaseAddons.__namecall = function(_, Key, ...)
        return Funcs[Key](...)
    end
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
            local Y = select(2, Library:GetTextBounds(Text, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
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

        function Label:SetText(NewText)
            TextLabel.Text = NewText
            if DoesWrap then
                local Y = select(2, Library:GetTextBounds(NewText, Library.Font, 14, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
                TextLabel.Size = UDim2.new(1, -4, 0, math.max(18, Y))
            end
            Groupbox:Resize()
        end

        if not DoesWrap then
            setmetatable(Label, BaseAddons)
        end

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        return Label
    end

    function Funcs:AddButton(...)
        local Button = {}
        local function ProcessButtonParams(Obj, ...)
            local Props = select(1, ...)
            if type(Props) == 'table' then
                Obj.Text = Props.Text
                Obj.Func = Props.Func
                Obj.DoubleClick = Props.DoubleClick
                Obj.Tooltip = Props.Tooltip
            else
                Obj.Text = select(1, ...)
                Obj.Func = select(2, ...)
            end
            assert(type(Obj.Func) == 'function', 'AddButton: `Func` callback is missing.')
        end

        ProcessButtonParams(Button, ...)

        local Groupbox = self
        local Container = Groupbox.Container
        local rowHeight = InputService.TouchEnabled and 26 or 20

        local function CreateBaseButton(BtnObj)
            local Outer = Library:Create('TextButton', {
                Text = '',
                AutoButtonColor = false,
                BackgroundColor3 = Color3.new(0, 0, 0),
                BorderColor3 = Color3.new(0, 0, 0),
                Size = UDim2.new(1, -4, 0, rowHeight),
                ZIndex = 7,
            })

            local Inner = Library:Create('Frame', {
                BackgroundColor3 = Library.MainColor,
                BorderColor3 = Library.OutlineColor,
                BorderMode = Enum.BorderMode.Inset,
                Size = UDim2.new(1, 0, 1, 0),
                ZIndex = 7,
                Parent = Outer,
            })

            local Label = Library:CreateLabel({
                Size = UDim2.new(1, 0, 1, 0),
                TextSize = 14,
                Text = BtnObj.Text,
                ZIndex = 8,
                Parent = Inner,
            })

            Library:ApplyButtonGradient(Inner, 255, 130)
            Library:AddToRegistry(Outer, { BorderColor3 = 'Black' })
            Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
            Library:OnHighlight(Outer, Outer, { BorderColor3 = 'AccentColor' }, { BorderColor3 = 'Black' })

            return Outer, Inner, Label
        end

        local function WaitForEvent(event, timeout)
            local bindable = Instance.new('BindableEvent')
            local conn = event:Once(function()
                bindable:Fire(true)
            end)
            task.delay(timeout, function()
                conn:Disconnect()
                bindable:Fire(false)
            end)
            return bindable.Event:Wait()
        end

        local function InitEvents(BtnObj)
            BtnObj.Outer.MouseButton1Click:Connect(function()
                if BtnObj.Locked then return end

                if BtnObj.DoubleClick then
                    Library:RemoveFromRegistry(BtnObj.Label)
                    Library:AddToRegistry(BtnObj.Label, { TextColor3 = 'AccentColor' })
                    BtnObj.Label.TextColor3 = Library.AccentColor
                    BtnObj.Label.Text = 'Are you sure?'
                    BtnObj.Locked = true

                    local clicked = WaitForEvent(BtnObj.Outer.MouseButton1Click, 0.75)

                    Library:RemoveFromRegistry(BtnObj.Label)
                    Library:AddToRegistry(BtnObj.Label, { TextColor3 = 'FontColor' })
                    BtnObj.Label.TextColor3 = Library.FontColor
                    BtnObj.Label.Text = BtnObj.Text
                    task.defer(rawset, BtnObj, 'Locked', false)

                    if clicked then
                        Library:SafeCallback(BtnObj.Func)
                    end
                    return
                end

                Library:SafeCallback(BtnObj.Func)
            end)
        end

        Button.Outer, Button.Inner, Button.Label = CreateBaseButton(Button)
        Button.Outer.Parent = Container
        InitEvents(Button)

        function Button:AddTooltip(tooltip)
            if type(tooltip) == 'string' then
                Library:AddToolTip(tooltip, self.Outer)
            end
            return self
        end

        function Button:AddButton(...)
            local SubButton = {}
            ProcessButtonParams(SubButton, ...)
            self.Outer.Size = UDim2.new(0.5, -2, 0, rowHeight)

            SubButton.Outer, SubButton.Inner, SubButton.Label = CreateBaseButton(SubButton)
            SubButton.Outer.Position = UDim2.new(1, 3, 0, 0)
            SubButton.Outer.Size = UDim2.new(1, 0, 1, 0)
            SubButton.Outer.Parent = self.Outer

            function SubButton:AddTooltip(tooltip)
                if type(tooltip) == 'string' then
                    Library:AddToolTip(tooltip, self.Outer)
                end
                return SubButton
            end

            if type(SubButton.Tooltip) == 'string' then
                SubButton:AddTooltip(SubButton.Tooltip)
            end

            InitEvents(SubButton)
            return SubButton
        end

        if type(Button.Tooltip) == 'string' then
            Button:AddTooltip(Button.Tooltip)
        end

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        return Button
    end

    function Funcs:AddDivider()
        local Groupbox = self
        Groupbox:AddBlank(2)

        local DividerOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, 5),
            ZIndex = 5,
            Parent = Groupbox.Container,
        })

        local DividerInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = DividerOuter,
        })

        Library:AddToRegistry(DividerOuter, { BorderColor3 = 'Black' })
        Library:AddToRegistry(DividerInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        Groupbox:AddBlank(9)
        Groupbox:Resize()
    end

    function Funcs:AddInput(Idx, Info)
        assert(Info.Text, 'AddInput: Missing `Text` string.')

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

        Library:CreateLabel({
            Size = UDim2.new(1, 0, 0, 16),
            TextSize = 14,
            Text = Info.Text,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 5,
            Parent = Container,
        })

        Groupbox:AddBlank(1)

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

        Library:AddToRegistry(TextBoxInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })
        Library:OnHighlight(TextBoxOuter, TextBoxOuter, { BorderColor3 = 'AccentColor' }, { BorderColor3 = 'Black' })

        if type(Info.Tooltip) == 'string' then
            Library:AddToolTip(Info.Tooltip, TextBoxOuter)
        end

        Library:Create('UIGradient', {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212)),
            }),
            Rotation = 90,
            Parent = TextBoxInner,
        })

        local ClipHolder = Library:Create('Frame', {
            BackgroundTransparency = 1,
            ClipsDescendants = true,
            Position = UDim2.new(0, 5, 0, 0),
            Size = UDim2.new(1, -5, 1, 0),
            ZIndex = 7,
            Parent = TextBoxInner,
        })

        local Box = Library:Create('TextBox', {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromScale(5, 1),
            Font = Library.Font,
            PlaceholderColor3 = Color3.fromRGB(190, 190, 190),
            PlaceholderText = Info.Placeholder or '',
            Text = Info.Default or '',
            TextColor3 = Library.FontColor,
            TextSize = 14,
            TextStrokeTransparency = 0,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 7,
            Parent = ClipHolder,
        })
        Library:ApplyTextStroke(Box)

        function Textbox:SetValue(Text)
            if Info.MaxLength and #Text > Info.MaxLength then
                Text = Text:sub(1, Info.MaxLength)
            end
            if Textbox.Numeric and (not tonumber(Text)) and Text:len() > 0 then
                Text = Textbox.Value
            end

            Textbox.Value = Text
            Box.Text = Text
            Library:SafeCallback(Textbox.Callback, Textbox.Value)
            Library:SafeCallback(Textbox.Changed, Textbox.Value)
        end

        if Textbox.Finished then
            Box.FocusLost:Connect(function(enter)
                if enter or InputService.TouchEnabled then
                    Textbox:SetValue(Box.Text)
                    Library:AttemptSave()
                end
            end)
        else
            Box:GetPropertyChangedSignal('Text'):Connect(function()
                Textbox:SetValue(Box.Text)
                Library:AttemptSave()
            end)
        end

        local function UpdateScroll()
            local padding = 2
            local reveal = ClipHolder.AbsoluteSize.X

            if not Box:IsFocused() or Box.TextBounds.X <= reveal - (2 * padding) then
                Box.Position = UDim2.new(0, padding, 0, 0)
                return
            end

            local cursor = Box.CursorPosition
            if cursor ~= -1 then
                local subtext = string.sub(Box.Text, 1, cursor - 1)
                local width = TextService:GetTextSize(subtext, Box.TextSize, Box.Font, Vector2.new(math.huge, math.huge)).X
                local currentCursorPos = Box.Position.X.Offset + width

                if currentCursorPos < padding then
                    Box.Position = UDim2.fromOffset(padding - width, 0)
                elseif currentCursorPos > reveal - padding - 1 then
                    Box.Position = UDim2.fromOffset(reveal - width - padding - 1, 0)
                end
            end
        end

        task.spawn(UpdateScroll)
        Box:GetPropertyChangedSignal('Text'):Connect(UpdateScroll)
        Box:GetPropertyChangedSignal('CursorPosition'):Connect(UpdateScroll)
        Box.FocusLost:Connect(UpdateScroll)
        Box.Focused:Connect(UpdateScroll)

        Library:AddToRegistry(Box, { TextColor3 = 'FontColor' })

        function Textbox:OnChanged(Func)
            Textbox.Changed = Func
            Func(Textbox.Value)
        end

        Groupbox:AddBlank(5)
        Groupbox:Resize()
        Options[Idx] = Textbox
        return Textbox
    end

    function Funcs:AddToggle(Idx, Info)
        assert(Info.Text, 'AddToggle: Missing `Text` string.')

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
        Library:AddToRegistry(ToggleOuter, { BorderColor3 = 'Black' })

        local ToggleInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = ToggleOuter,
        })
        Library:ApplyButtonGradient(ToggleInner, 255, 155)
        Library:AddToRegistry(ToggleInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        local ToggleLabel = Library:CreateLabel({
            Size = UDim2.new(0, 210, 1, 0),
            Position = UDim2.new(1, 6, 0, 0),
            TextSize = 14,
            Text = Info.Text,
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

        Library:OnHighlight(ToggleRegion, ToggleOuter, { BorderColor3 = 'AccentColor' }, { BorderColor3 = 'Black' })

        function Toggle:UpdateColors()
            Toggle:Display()
        end

        if type(Info.Tooltip) == 'string' then
            Library:AddToolTip(Info.Tooltip, ToggleRegion)
        end

        function Toggle:Display()
            ToggleInner.BackgroundColor3 = Toggle.Value and Library.AccentColor or Library.MainColor
            ToggleInner.BorderColor3 = Toggle.Value and Library.AccentColorDark or Library.OutlineColor
            Library.RegistryMap[ToggleInner].Properties.BackgroundColor3 = Toggle.Value and 'AccentColor' or 'MainColor'
            Library.RegistryMap[ToggleInner].Properties.BorderColor3 = Toggle.Value and 'AccentColorDark' or 'OutlineColor'
        end

        function Toggle:OnChanged(Func)
            Toggle.Changed = Func
            Func(Toggle.Value)
        end

        function Toggle:SetValue(Bool)
            Toggle.Value = not not Bool
            Toggle:Display()

            for _, Addon in next, Toggle.Addons do
                if Addon.Type == 'KeyPicker' and Addon.SyncToggleState then
                    Addon.Toggled = Toggle.Value
                    Addon:Update()
                end
            end

            Library:SafeCallback(Toggle.Callback, Toggle.Value)
            Library:SafeCallback(Toggle.Changed, Toggle.Value)
            Library:UpdateDependencyBoxes()
        end

        ToggleRegion.MouseButton1Click:Connect(function()
            Toggle:SetValue(not Toggle.Value)
            Library:AttemptSave()
        end)

        if Toggle.Risky then
            Library:RemoveFromRegistry(ToggleLabel)
            ToggleLabel.TextColor3 = Library.RiskColor
            Library:AddToRegistry(ToggleLabel, { TextColor3 = 'RiskColor' })
        end

        Toggle:Display()
        Groupbox:AddBlank((Info.BlankSize or 5) + (InputService.TouchEnabled and 5 or 2))
        Groupbox:Resize()

        Toggle.TextLabel = ToggleLabel
        Toggle.Container = Container
        setmetatable(Toggle, BaseAddons)
        Toggles[Idx] = Toggle
        Library:UpdateDependencyBoxes()
        return Toggle
    end

    function Funcs:AddSlider(Idx, Info)
        assert(Info.Default, 'AddSlider: Missing default value.')
        assert(Info.Text, 'AddSlider: Missing slider text.')
        assert(Info.Min, 'AddSlider: Missing minimum value.')
        assert(Info.Max, 'AddSlider: Missing maximum value.')
        assert(Info.Rounding, 'AddSlider: Missing rounding value.')

        local Slider = {
            Value = Info.Default,
            Min = Info.Min,
            Max = Info.Max,
            Rounding = Info.Rounding,
            MaxSize = 232,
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
        Library:AddToRegistry(SliderOuter, { BorderColor3 = 'Black' })

        local SliderInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = SliderOuter,
        })
        Library:AddToRegistry(SliderInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        local Fill = Library:Create('Frame', {
            BackgroundColor3 = Library.AccentColor,
            BorderColor3 = Library.AccentColorDark,
            Size = UDim2.new(0, 0, 1, 0),
            ZIndex = 7,
            Parent = SliderInner,
        })
        Library:ApplyButtonGradient(Fill, 255, 145)
        Library:AddToRegistry(Fill, { BackgroundColor3 = 'AccentColor', BorderColor3 = 'AccentColorDark' })

        local HideBorderRight = Library:Create('Frame', {
            BackgroundColor3 = Library.AccentColor,
            BorderSizePixel = 0,
            Position = UDim2.new(1, 0, 0, 0),
            Size = UDim2.new(0, 1, 1, 0),
            ZIndex = 8,
            Parent = Fill,
        })
        Library:AddToRegistry(HideBorderRight, { BackgroundColor3 = 'AccentColor' })

        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            TextSize = 14,
            Text = 'Infinite',
            ZIndex = 9,
            Parent = SliderInner,
        })

        Library:OnHighlight(SliderOuter, SliderOuter, { BorderColor3 = 'AccentColor' }, { BorderColor3 = 'Black' })

        if type(Info.Tooltip) == 'string' then
            Library:AddToolTip(Info.Tooltip, SliderOuter)
        end

        function Slider:UpdateColors()
            Fill.BackgroundColor3 = Library.AccentColor
            Fill.BorderColor3 = Library.AccentColorDark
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
            Fill.Size = UDim2.new(0, x, 1, 0)
            HideBorderRight.Visible = not (x == maxW or x == 0)
        end

        SliderInner:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
            Slider:Display()
        end)

        function Slider:OnChanged(Func)
            Slider.Changed = Func
            Func(Slider.Value)
        end

        local function Round(Value)
            if Slider.Rounding == 0 then
                return math.floor(Value)
            end
            return tonumber(string.format('%.' .. Slider.Rounding .. 'f', Value))
        end

        function Slider:GetValueFromXOffset(X)
            local maxW = math.max(1, SliderInner.AbsoluteSize.X)
            return Round(Library:MapValue(X, 0, maxW, Slider.Min, Slider.Max))
        end

        function Slider:SetValue(Str)
            local num = tonumber(Str)
            if not num then return end

            Slider.Value = math.clamp(num, Slider.Min, Slider.Max)
            Slider:Display()
            Library:SafeCallback(Slider.Callback, Slider.Value)
            Library:SafeCallback(Slider.Changed, Slider.Value)
        end

        SliderInner.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) then
                TrackDrag(Input, function(pos)
                    local maxW = math.max(1, SliderInner.AbsoluteSize.X)
                    local clampedX = math.clamp(pos.X - SliderInner.AbsolutePosition.X, 0, maxW)
                    local newValue = Slider:GetValueFromXOffset(clampedX)
                    local oldValue = Slider.Value
                    Slider.Value = newValue

                    Slider:Display()
                    if newValue ~= oldValue then
                        Library:SafeCallback(Slider.Callback, Slider.Value)
                        Library:SafeCallback(Slider.Changed, Slider.Value)
                    end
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

        assert(Info.Values, 'AddDropdown: Missing dropdown value list.')
        assert(Info.AllowNull or Info.Default, 'AddDropdown: Missing default value. Pass `AllowNull` as true if this was intentional.')

        if not Info.Text then
            Info.Compact = true
        end

        local Dropdown = {
            Values = Info.Values,
            Value = Info.Multi and {},
            Multi = Info.Multi,
            Type = 'Dropdown',
            SpecialType = Info.SpecialType,
            Callback = Info.Callback or function() end,
        }

        local Groupbox = self
        local Container = Groupbox.Container
        local dropHeight = InputService.TouchEnabled and 26 or 20
        local itemHeight = InputService.TouchEnabled and 26 or 20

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

        local DropdownOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            Size = UDim2.new(1, -4, 0, dropHeight),
            ZIndex = 5,
            Parent = Container,
        })
        Library:AddToRegistry(DropdownOuter, { BorderColor3 = 'Black' })

        local DropdownInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 6,
            Parent = DropdownOuter,
        })
        Library:AddToRegistry(DropdownInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        Library:Create('UIGradient', {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212)),
            }),
            Rotation = 90,
            Parent = DropdownInner,
        })

        local DropdownButton = Library:Create('TextButton', {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            Text = '',
            ZIndex = 10,
            Active = true,
            Parent = DropdownInner,
        })

        local DropdownArrow = Library:Create('ImageLabel', {
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -18, 0.5, 0),
            Size = UDim2.new(0, 12, 0, 12),
            Image = 'http://www.roblox.com/asset/?id=6282522798',
            ZIndex = 8,
            Parent = DropdownInner,
        })

        local ItemList = Library:CreateLabel({
            Position = UDim2.new(0, 6, 0, 0),
            Size = UDim2.new(1, -26, 1, 0),
            TextSize = 14,
            Text = '--',
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            ZIndex = 7,
            Parent = DropdownInner,
        })

        Library:OnHighlight(DropdownButton, DropdownOuter, { BorderColor3 = 'AccentColor' }, { BorderColor3 = 'Black' })

        if type(Info.Tooltip) == 'string' then
            Library:AddToolTip(Info.Tooltip, DropdownButton)
        end

        local MAX_DROPDOWN_ITEMS = 8

        local ListOuter = Library:Create('Frame', {
            BackgroundColor3 = Color3.new(0, 0, 0),
            BorderColor3 = Color3.new(0, 0, 0),
            ZIndex = 55,
            Visible = false,
            Parent = ScreenGui,
        })

        local function RecalculateListPosition()
            ListOuter.Position = UDim2.fromOffset(
                DropdownOuter.AbsolutePosition.X,
                DropdownOuter.AbsolutePosition.Y + DropdownOuter.AbsoluteSize.Y + 1
            )
        end

        local function RecalculateListSize(YSize)
            ListOuter.Size = UDim2.fromOffset(DropdownOuter.AbsoluteSize.X, YSize or (MAX_DROPDOWN_ITEMS * itemHeight + 2))
        end

        RecalculateListPosition()
        RecalculateListSize()

        DropdownOuter:GetPropertyChangedSignal('AbsolutePosition'):Connect(RecalculateListPosition)
        DropdownOuter:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
            RecalculateListPosition()
            RecalculateListSize()
        end)

        local ListInner = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 56,
            Parent = ListOuter,
        })
        Library:AddToRegistry(ListInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        local Scrolling = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            CanvasSize = UDim2.new(0, 0, 0, 0),
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 57,
            Parent = ListInner,
            TopImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png',
            BottomImage = 'rbxasset://textures/ui/Scroll/scroll-middle.png',
            ScrollBarThickness = InputService.TouchEnabled and 5 or 3,
            ScrollBarImageColor3 = Library.AccentColor,
        })
        Library:AddToRegistry(Scrolling, { ScrollBarImageColor3 = 'AccentColor' })

        Library:Create('UIListLayout', {
            Padding = UDim.new(0, 0),
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = Scrolling,
        })

        function Dropdown:Display()
            local str = ''
            if Info.Multi then
                for _, Value in next, Dropdown.Values do
                    if Dropdown.Value[Value] then
                        str = str .. Value .. ', '
                    end
                end
                if #str >= 2 then
                    str = str:sub(1, #str - 2)
                end
            else
                str = Dropdown.Value or ''
            end
            ItemList.Text = (str == '' and '--' or str)
        end

        function Dropdown:GetActiveValues()
            if Info.Multi then
                local active = {}
                for Value, _ in next, Dropdown.Value do
                    table.insert(active, Value)
                end
                return active
            end
            return Dropdown.Value and 1 or 0
        end

        function Dropdown:BuildDropdownList()
            local Buttons = {}

            for _, Element in next, Scrolling:GetChildren() do
                if not Element:IsA('UIListLayout') then
                    Element:Destroy()
                end
            end

            local count = 0

            for _, Value in next, Dropdown.Values do
                local Entry = {}
                count = count + 1

                local Button = Library:Create('TextButton', {
                    BackgroundColor3 = Library.MainColor,
                    BorderColor3 = Library.OutlineColor,
                    BorderMode = Enum.BorderMode.Middle,
                    Size = UDim2.new(1, -1, 0, itemHeight),
                    Text = '',
                    ZIndex = 58,
                    Active = true,
                    Parent = Scrolling,
                })
                Library:AddToRegistry(Button, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

                local ButtonLabel = Library:CreateLabel({
                    Size = UDim2.new(1, -6, 1, 0),
                    Position = UDim2.new(0, 6, 0, 0),
                    TextSize = 14,
                    Text = Value,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 59,
                    Parent = Button,
                })

                Library:OnHighlight(Button, Button,
                    { BorderColor3 = 'AccentColor', ZIndex = 58 },
                    { BorderColor3 = 'OutlineColor', ZIndex = 58 }
                )

                local selected = Info.Multi and Dropdown.Value[Value] or (Dropdown.Value == Value)

                function Entry:UpdateButton()
                    selected = Info.Multi and Dropdown.Value[Value] or (Dropdown.Value == Value)
                    ButtonLabel.TextColor3 = selected and Library.AccentColor or Library.FontColor
                    Library.RegistryMap[ButtonLabel].Properties.TextColor3 = selected and 'AccentColor' or 'FontColor'
                end

                Button.MouseButton1Click:Connect(function()
                    local nextSelected = not selected
                    if Dropdown:GetActiveValues() == 1 and (not nextSelected) and (not Info.AllowNull) then
                        return
                    end

                    if Info.Multi then
                        selected = nextSelected
                        Dropdown.Value[Value] = selected and true or nil
                    else
                        selected = nextSelected
                        Dropdown.Value = selected and Value or nil
                        for _, OtherEntry in next, Buttons do
                            OtherEntry:UpdateButton()
                        end
                    end

                    Entry:UpdateButton()
                    Dropdown:Display()
                    if not Info.Multi then
                        Dropdown:CloseDropdown()
                    end
                    Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                    Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
                    Library:AttemptSave()
                end)

                Entry:UpdateButton()
                Dropdown:Display()
                Buttons[Button] = Entry
            end

            Scrolling.CanvasSize = UDim2.fromOffset(0, (count * itemHeight) + 1)
            RecalculateListSize(math.clamp(count * itemHeight, 0, MAX_DROPDOWN_ITEMS * itemHeight) + 1)
        end

        function Dropdown:SetValues(NewValues)
            if NewValues then
                Dropdown.Values = NewValues
            end
            Dropdown:BuildDropdownList()
        end

        local justOpened = false

        function Dropdown:OpenDropdown()
            RecalculateListPosition()
            ListOuter.Visible = true
            Library.OpenedFrames[ListOuter] = true
            DropdownArrow.Rotation = 180
            justOpened = true
            task.delay(0.05, function()
                justOpened = false
            end)
        end

        function Dropdown:CloseDropdown()
            ListOuter.Visible = false
            Library.OpenedFrames[ListOuter] = nil
            DropdownArrow.Rotation = 0
        end

        function Dropdown:OnChanged(Func)
            Dropdown.Changed = Func
            Func(Dropdown.Value)
        end

        function Dropdown:SetValue(Val)
            if Dropdown.Multi then
                local nextTable = {}
                for Value, _ in next, Val do
                    if table.find(Dropdown.Values, Value) then
                        nextTable[Value] = true
                    end
                end
                Dropdown.Value = nextTable
            else
                if not Val then
                    Dropdown.Value = nil
                elseif table.find(Dropdown.Values, Val) then
                    Dropdown.Value = Val
                end
            end

            Dropdown:BuildDropdownList()
            Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
            Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
        end

        DropdownButton.MouseButton1Click:Connect(function()
            if ListOuter.Visible then
                Dropdown:CloseDropdown()
            else
                Dropdown:OpenDropdown()
            end
        end)

        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if Library:IsPrimaryInput(Input) and ListOuter.Visible and not justOpened then
                local mPos = Library:GetPointerPosition(Input)
                if not Library:IsPointInsideFrame(mPos, ListOuter) and not Library:IsPointInsideFrame(mPos, DropdownOuter) then
                    Dropdown:CloseDropdown()
                end
            end
        end))

        Dropdown:BuildDropdownList()
        Dropdown:Display()

        local Defaults = {}
        if type(Info.Default) == 'string' then
            local foundIdx = table.find(Dropdown.Values, Info.Default)
            if foundIdx then table.insert(Defaults, foundIdx) end
        elseif type(Info.Default) == 'table' then
            for _, Value in next, Info.Default do
                local foundIdx = table.find(Dropdown.Values, Value)
                if foundIdx then table.insert(Defaults, foundIdx) end
            end
        elseif type(Info.Default) == 'number' and Dropdown.Values[Info.Default] ~= nil then
            table.insert(Defaults, Info.Default)
        end

        if next(Defaults) then
            for i = 1, #Defaults do
                local val = Dropdown.Values[Defaults[i]]
                if Info.Multi then
                    Dropdown.Value[val] = true
                else
                    Dropdown.Value = val
                    break
                end
            end
            Dropdown:BuildDropdownList()
            Dropdown:Display()
        end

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

        local Frame = Library:Create('Frame', {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            Visible = true,
            Parent = Holder,
        })

        local Layout = Library:Create('UIListLayout', {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = Frame,
        })

        function Depbox:Resize()
            Holder.Size = UDim2.new(1, 0, 0, Layout.AbsoluteContentSize.Y)
            Groupbox:Resize()
        end

        Layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function() Depbox:Resize() end)
        Holder:GetPropertyChangedSignal('Visible'):Connect(function() Depbox:Resize() end)

        function Depbox:Update()
            for _, Dependency in next, Depbox.Dependencies do
                local Elem, RequiredVal = Dependency[1], Dependency[2]
                if Elem.Type == 'Toggle' and Elem.Value ~= RequiredVal then
                    Holder.Visible = false
                    Depbox:Resize()
                    return
                end
            end
            Holder.Visible = true
            Depbox:Resize()
        end

        function Depbox:SetupDependencies(Dependencies)
            for _, Dependency in next, Dependencies do
                assert(type(Dependency) == 'table', 'SetupDependencies: Dependency is not of type `table`.')
                assert(Dependency[1], 'SetupDependencies: Dependency is missing element argument.')
                assert(Dependency[2] ~= nil, 'SetupDependencies: Dependency is missing value argument.')
            end
            Depbox.Dependencies = Dependencies
            Depbox:Update()
        end

        Depbox.Container = Frame
        setmetatable(Depbox, BaseGroupbox)
        table.insert(Library.DependencyBoxes, Depbox)
        return Depbox
    end

    BaseGroupbox.__index = Funcs
    BaseGroupbox.__namecall = function(_, Key, ...)
        return Funcs[Key](...)
    end
end

-- Extra UI elements
do
    Library.NotificationArea = Library:Create('Frame', {
        BackgroundTransparency = 1,
        Position = UDim2.new(0, 0, 0, 46),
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

    local WatermarkInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 201,
        Parent = WatermarkOuter,
    })
    Library:AddToRegistry(WatermarkInner, { BorderColor3 = 'AccentColor' })

    local InnerFrame = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 202,
        Parent = WatermarkInner,
    })

    local Gradient = Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
            ColorSequenceKeypoint.new(1, Library.MainColor),
        }),
        Rotation = -90,
        Parent = InnerFrame,
    })

    Library:AddToRegistry(Gradient, {
        Color = function()
            return ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            })
        end,
    })

    local WatermarkLabel = Library:CreateLabel({
        Position = UDim2.new(0, 5, 0, 0),
        Size = UDim2.new(1, -4, 1, 0),
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 203,
        Parent = InnerFrame,
    })

    Library.Watermark = WatermarkOuter
    Library.WatermarkText = WatermarkLabel
    Library:MakeDraggable(Library.Watermark)

    local KeybindOuter = Library:Create('Frame', {
        AnchorPoint = Vector2.new(0, 0.5),
        BorderColor3 = Color3.new(0, 0, 0),
        Position = UDim2.new(0, 10, 0.5, 0),
        Size = UDim2.new(0, 210, 0, 22),
        Visible = false,
        ZIndex = 100,
        Parent = ScreenGui,
    })

    local KeybindInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 101,
        Parent = KeybindOuter,
    })
    Library:AddToRegistry(KeybindInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' }, true)

    local ColorFrame = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor,
        BorderSizePixel = 0,
        Size = UDim2.new(1, 0, 0, 2),
        ZIndex = 102,
        Parent = KeybindInner,
    })
    Library:AddToRegistry(ColorFrame, { BackgroundColor3 = 'AccentColor' }, true)

    Library:CreateLabel({
        Size = UDim2.new(1, 0, 0, 20),
        Position = UDim2.fromOffset(5, 2),
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = 'Keybinds',
        ZIndex = 104,
        Parent = KeybindInner,
    })

    local KeybindContainer = Library:Create('Frame', {
        BackgroundTransparency = 1,
        Size = UDim2.new(1, 0, 1, -20),
        Position = UDim2.new(0, 0, 0, 20),
        ZIndex = 1,
        Parent = KeybindInner,
    })

    Library:Create('UIListLayout', {
        FillDirection = Enum.FillDirection.Vertical,
        SortOrder = Enum.SortOrder.LayoutOrder,
        Parent = KeybindContainer,
    })

    Library:Create('UIPadding', {
        PaddingLeft = UDim.new(0, 5),
        Parent = KeybindContainer,
    })

    Library.KeybindFrame = KeybindOuter
    Library.KeybindContainer = KeybindContainer
    Library:MakeDraggable(KeybindOuter)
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
        BorderColor3 = Color3.new(0, 0, 0),
        Position = UDim2.new(0, 100, 0, 10),
        Size = UDim2.new(0, 0, 0, YSize),
        ClipsDescendants = true,
        ZIndex = 100,
        Parent = Library.NotificationArea,
    })

    local NotifyInner = Library:Create('Frame', {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        BorderMode = Enum.BorderMode.Inset,
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 101,
        Parent = NotifyOuter,
    })
    Library:AddToRegistry(NotifyInner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' }, true)

    local InnerFrame = Library:Create('Frame', {
        BackgroundColor3 = Color3.new(1, 1, 1),
        BorderSizePixel = 0,
        Position = UDim2.new(0, 1, 0, 1),
        Size = UDim2.new(1, -2, 1, -2),
        ZIndex = 102,
        Parent = NotifyInner,
    })

    local Gradient = Library:Create('UIGradient', {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
            ColorSequenceKeypoint.new(1, Library.MainColor),
        }),
        Rotation = -90,
        Parent = InnerFrame,
    })

    Library:AddToRegistry(Gradient, {
        Color = function()
            return ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            })
        end,
    })

    Library:CreateLabel({
        Position = UDim2.new(0, 4, 0, 0),
        Size = UDim2.new(1, -4, 1, 0),
        Text = Text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextSize = 14,
        ZIndex = 103,
        Parent = InnerFrame,
    })

    local LeftColor = Library:Create('Frame', {
        BackgroundColor3 = Library.AccentColor,
        BorderSizePixel = 0,
        Position = UDim2.new(0, -1, 0, -1),
        Size = UDim2.new(0, 3, 1, 2),
        ZIndex = 104,
        Parent = NotifyOuter,
    })
    Library:AddToRegistry(LeftColor, { BackgroundColor3 = 'AccentColor' }, true)

    pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize + 8 + 4, 0, YSize), 'Out', 'Quad', 0.4, true)

    task.spawn(function()
        task.wait(Time or 5)
        pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), 'Out', 'Quad', 0.4, true)
        task.wait(0.4)
        NotifyOuter:Destroy()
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
    if type(Config.MenuFadeTime) ~= 'number' then Config.MenuFadeTime = 0.2 end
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
        Library:ApplyButtonGradient(MobileToggle, 255, 145)
        Library:AddToRegistry(MobileToggle, {
            BackgroundColor3 = 'MainColor',
            BorderColor3 = 'AccentColor',
            TextColor3 = 'FontColor',
        })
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
    Library:ApplyButtonGradient(Inner, 255, 195)
    Library:AddToRegistry(Inner, { BackgroundColor3 = 'MainColor', BorderColor3 = 'AccentColor' })

    local WindowLabel = Library:CreateLabel({
        Position = UDim2.new(0, 7, 0, 0),
        Size = UDim2.new(0, 0, 0, 25),
        Text = Config.Title or '',
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 1,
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
    Library:AddToRegistry(MainSectionOuter, { BackgroundColor3 = 'BackgroundColor', BorderColor3 = 'OutlineColor' })

    local MainSectionInner = Library:Create('Frame', {
        BackgroundColor3 = Library.BackgroundColor,
        BorderColor3 = Color3.new(0, 0, 0),
        BorderMode = Enum.BorderMode.Inset,
        Position = UDim2.new(0, 0, 0, 0),
        Size = UDim2.new(1, 0, 1, 0),
        ZIndex = 1,
        Parent = MainSectionOuter,
    })
    Library:ApplyButtonGradient(MainSectionInner, 255, 195)
    Library:AddToRegistry(MainSectionInner, { BackgroundColor3 = 'BackgroundColor' })

    local TabArea = Library:Create('ScrollingFrame', {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Position = UDim2.new(0, 8, 0, 8),
        Size = UDim2.new(1, -16, 0, 24),
        CanvasSize = UDim2.new(0, 0, 0, 0),
        ScrollBarThickness = 0,
        ZIndex = 1,
        Parent = MainSectionInner,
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
        Parent = MainSectionInner,
    })
    Library:ApplyButtonGradient(TabContainer, 255, 195)
    Library:AddToRegistry(TabContainer, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

    function Window:SetWindowTitle(Title)
        WindowLabel.Text = Title
    end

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
            PaddingTop = UDim.new(0, 8),
            Parent = frame,
        })

        local layout = Library:Create('UIListLayout', {
            Padding = UDim.new(0, 8),
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            Parent = frame,
        })

        layout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
            frame.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 16)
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

        local panelIdx = #Window.DropdownPanels + 1
        local panelWidth = 225
        local panelMaxHeight = InputService.TouchEnabled and 310 or 520
        local panelCollapsed = false

        local PanelOuter = Library:Create('Frame', {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.Black,
            Position = UDim2.fromOffset(24 + ((panelIdx - 1) * (panelWidth + 12)), 52),
            Size = UDim2.fromOffset(panelWidth, 120),
            ClipsDescendants = true,
            ZIndex = 2,
            Parent = DropdownContainer,
        })
        Library:ApplyButtonGradient(PanelOuter, 255, 175)
        Library:AddToRegistry(PanelOuter, { BackgroundColor3 = 'BackgroundColor' })

        local PanelTopAccent = Library:Create('Frame', {
            BackgroundColor3 = Library.AccentColor,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 2),
            ZIndex = 4,
            Parent = PanelOuter,
        })
        Library:AddToRegistry(PanelTopAccent, { BackgroundColor3 = 'AccentColor' })

        Library:MakeDraggable(PanelOuter, 26)

        local PanelHeader = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderMode = Enum.BorderMode.Inset,
            Position = UDim2.fromOffset(0, 2),
            Size = UDim2.new(1, 0, 0, 24),
            ZIndex = 3,
            Parent = PanelOuter,
        })
        Library:ApplyButtonGradient(PanelHeader, 255, 165)
        Library:AddToRegistry(PanelHeader, { BackgroundColor3 = 'MainColor', BorderColor3 = 'OutlineColor' })

        Library:CreateLabel({
            Position = UDim2.fromOffset(8, 0),
            Size = UDim2.new(1, -30, 1, 0),
            Text = Name,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = PanelHeader,
        })

        local CollapseBtn = Library:Create('TextButton', {
            BackgroundTransparency = 1,
            Position = UDim2.new(1, -24, 0, 0),
            Size = UDim2.fromOffset(24, 24),
            Font = Library.Font,
            Text = '-',
            TextColor3 = Library.FontColor,
            TextSize = 14,
            ZIndex = 5,
            Parent = PanelHeader,
        })
        Library:AddToRegistry(CollapseBtn, { TextColor3 = 'FontColor' })

        local PanelContent = Library:Create('ScrollingFrame', {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(4, 30),
            Size = UDim2.new(1, -8, 1, -34),
            CanvasSize = UDim2.new(0, 0, 0, 0),
            ScrollBarThickness = InputService.TouchEnabled and 4 or 2,
            ScrollBarImageColor3 = Library.AccentColor,
            ZIndex = 3,
            Parent = PanelOuter,
        })
        Library:AddToRegistry(PanelContent, { ScrollBarImageColor3 = 'AccentColor' })

        Library:Create('UIPadding', {
            PaddingTop = UDim.new(0, 8),
            Parent = PanelContent,
        })

        local PanelLayout = Library:Create('UIListLayout', {
            Padding = UDim.new(0, 8),
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            Parent = PanelContent,
        })

        local function UpdatePanelHeight()
            local contentH = PanelLayout.AbsoluteContentSize.Y
            PanelContent.CanvasSize = UDim2.fromOffset(0, contentH + 16)
            if not panelCollapsed then
                PanelOuter.Size = UDim2.fromOffset(panelWidth, math.clamp(contentH + 44, 52, panelMaxHeight))
            end
        end

        PanelLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(UpdatePanelHeight)

        CollapseBtn.MouseButton1Click:Connect(function()
            panelCollapsed = not panelCollapsed
            CollapseBtn.Text = panelCollapsed and '+' or '-'
            local targetH = panelCollapsed and 26 or math.clamp(PanelLayout.AbsoluteContentSize.Y + 44, 52, panelMaxHeight)
            TweenService:Create(PanelOuter, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                Size = UDim2.fromOffset(panelWidth, targetH),
            }):Play()
        end)

        Tab.DropdownPanel = {
            Outer = PanelOuter,
            Content = PanelContent,
            Update = UpdatePanelHeight,
        }
        table.insert(Window.DropdownPanels, Tab.DropdownPanel)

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

        local Blocker = Library:Create('Frame', {
            BackgroundColor3 = Library.MainColor,
            BorderSizePixel = 0,
            Position = UDim2.new(0, 0, 1, 0),
            Size = UDim2.new(1, 0, 0, 1),
            BackgroundTransparency = 1,
            ZIndex = 5,
            Parent = TabButton,
        })
        Library:AddToRegistry(Blocker, { BackgroundColor3 = 'MainColor' })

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
            Blocker.BackgroundTransparency = 0
            TabButton.BackgroundColor3 = Library.MainColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'MainColor'
            TabFrame.Visible = true
        end

        function Tab:HideTab()
            Blocker.BackgroundTransparency = 1
            TabButton.BackgroundColor3 = Library.BackgroundColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = 'BackgroundColor'
            TabFrame.Visible = false
        end

        function Tab:SetLayoutOrder(Position)
            TabButton.LayoutOrder = Position
            TabListLayout:ApplyLayout()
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

            Library:ApplyButtonGradient(BoxInner, 255, 195)

            Groupbox.BoxOuter = BoxOuter
            Groupbox.BoxInner = BoxInner
            Groupbox.OriginalParent = parentSide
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

        function Tab:AddTabbox(Info)
            local Tabbox = { Tabs = {} }

            local BoxOuter = Library:Create('Frame', {
                BackgroundColor3 = Library.BackgroundColor,
                BorderColor3 = Library.OutlineColor,
                BorderMode = Enum.BorderMode.Inset,
                Size = UDim2.new(1, 0, 0, 0),
                ZIndex = 2,
                Parent = Info.Side == 1 and LeftSide or RightSide,
            })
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
                Size = UDim2.new(1, 0, 0, 2),
                ZIndex = 10,
                Parent = BoxInner,
            })
            Library:AddToRegistry(Highlight, { BackgroundColor3 = 'AccentColor' })

            local TabboxButtons = Library:Create('Frame', {
                BackgroundTransparency = 1,
                Position = UDim2.new(0, 0, 0, 1),
                Size = UDim2.new(1, 0, 0, 20),
                ZIndex = 5,
                Parent = BoxInner,
            })

            Library:Create('UIListLayout', {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Left,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Parent = TabboxButtons,
            })

            function Tabbox:AddTab(SubName)
                local SubTab = {}

                local Button = Library:Create('TextButton', {
                    Text = '',
                    AutoButtonColor = false,
                    BackgroundColor3 = Library.MainColor,
                    BorderColor3 = Color3.new(0, 0, 0),
                    Size = UDim2.new(0.5, 0, 1, 0),
                    ZIndex = 7,
                    Parent = TabboxButtons,
                })
                Library:AddToRegistry(Button, { BackgroundColor3 = 'MainColor' })

                Library:CreateLabel({
                    Size = UDim2.new(1, 0, 1, 0),
                    TextSize = 14,
                    Text = SubName,
                    TextXAlignment = Enum.TextXAlignment.Center,
                    ZIndex = 8,
                    Parent = Button,
                })

                local Block = Library:Create('Frame', {
                    BackgroundColor3 = Library.BackgroundColor,
                    BorderSizePixel = 0,
                    Position = UDim2.new(0, 0, 1, 0),
                    Size = UDim2.new(1, 0, 0, 1),
                    Visible = false,
                    ZIndex = 9,
                    Parent = Button,
                })
                Library:AddToRegistry(Block, { BackgroundColor3 = 'BackgroundColor' })

                local Container = Library:Create('Frame', {
                    BackgroundTransparency = 1,
                    Position = UDim2.new(0, 4, 0, 22),
                    Size = UDim2.new(1, -4, 1, -22),
                    ZIndex = 1,
                    Visible = false,
                    Parent = BoxInner,
                })

                Library:Create('UIListLayout', {
                    FillDirection = Enum.FillDirection.Vertical,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Parent = Container,
                })

                function SubTab:Show()
                    for _, OtherSubTab in next, Tabbox.Tabs do
                        OtherSubTab:Hide()
                    end
                    Container.Visible = true
                    Block.Visible = true
                    Button.BackgroundColor3 = Library.BackgroundColor
                    Library.RegistryMap[Button].Properties.BackgroundColor3 = 'BackgroundColor'
                    SubTab:Resize()
                end

                function SubTab:Hide()
                    Container.Visible = false
                    Block.Visible = false
                    Button.BackgroundColor3 = Library.MainColor
                    Library.RegistryMap[Button].Properties.BackgroundColor3 = 'MainColor'
                end

                function SubTab:Resize()
                    local tabCount = 0
                    for _, _ in next, Tabbox.Tabs do
                        tabCount = tabCount + 1
                    end

                    for _, Btn in next, TabboxButtons:GetChildren() do
                        if not Btn:IsA('UIListLayout') then
                            Btn.Size = UDim2.new(1 / tabCount, 0, 1, 0)
                        end
                    end

                    if not Container.Visible then return end

                    local totalSize = 0
                    for _, Element in next, SubTab.Container:GetChildren() do
                        if not Element:IsA('UIListLayout') and Element.Visible then
                            totalSize = totalSize + Element.Size.Y.Offset
                        end
                    end

                    BoxOuter.Size = UDim2.new(1, 0, 0, 26 + totalSize)
                end

                Button.MouseButton1Click:Connect(function()
                    SubTab:Show()
                    SubTab:Resize()
                end)

                SubTab.Container = Container
                Tabbox.Tabs[SubName] = SubTab
                setmetatable(SubTab, BaseGroupbox)

                SubTab:AddBlank(3)
                SubTab:Resize()

                if #TabboxButtons:GetChildren() == 2 then
                    SubTab:Show()
                end

                return SubTab
            end

            Tab.Tabboxes[Info.Name or ''] = Tabbox
            return Tabbox
        end

        function Tab:AddLeftTabbox(Name)
            return Tab:AddTabbox({ Name = Name, Side = 1 })
        end

        function Tab:AddRightTabbox(Name)
            return Tab:AddTabbox({ Name = Name, Side = 2 })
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

    local ModalElement = Library:Create('TextButton', {
        BackgroundTransparency = 1,
        Size = UDim2.new(0, 0, 0, 0),
        Visible = true,
        Text = '',
        Modal = false,
        Parent = ScreenGui,
    })

    local TransparencyCache = {}
    local toggled = false
    local fading = false

    function Window:SetUIMode(Mode)
        if Mode ~= 'Tabbed' and Mode ~= 'Dropdown' then return end
        Window.UIMode = Mode

        if Mode == 'Dropdown' then
            for _, Tab in next, Window.Tabs do
                for _, Groupbox in next, Tab.GroupboxList do
                    if Groupbox.BoxOuter.Parent ~= Tab.DropdownPanel.Content then
                        local clone = Groupbox.BoxOuter:Clone()
                        clone.Parent = Tab.DropdownPanel.Content
                    end
                end
                Tab.DropdownPanel.Update()
            end
        end

        if toggled then
            Outer.Visible = (Mode == 'Tabbed')
            DropdownContainer.Visible = (Mode == 'Dropdown')
        end
    end

    function Library:Toggle()
        if fading then return end

        local fadeTime = Config.MenuFadeTime
        fading = true
        toggled = not toggled
        ModalElement.Modal = toggled and not InputService.TouchEnabled

        local ActiveRoot = (Window.UIMode == 'Dropdown') and DropdownContainer or Outer

        if toggled then
            Outer.Visible = (Window.UIMode == 'Tabbed')
            DropdownContainer.Visible = (Window.UIMode == 'Dropdown')

            if not InputService.TouchEnabled and Drawing and Drawing.new then
                task.spawn(function()
                    local oldMouseIcon = InputService.MouseIconEnabled
                    local okCursor, Cursor = pcall(Drawing.new, 'Triangle')
                    local okOutline, CursorOutline = pcall(Drawing.new, 'Triangle')
                    if not (okCursor and okOutline and Cursor and CursorOutline) then return end

                    Cursor.Thickness = 1
                    Cursor.Filled = true
                    Cursor.Visible = true

                    CursorOutline.Thickness = 1
                    CursorOutline.Filled = false
                    CursorOutline.Color = Color3.new(0, 0, 0)
                    CursorOutline.Visible = true

                    while toggled and ScreenGui.Parent do
                        InputService.MouseIconEnabled = false
                        local mPos = InputService:GetMouseLocation()
                        Cursor.Color = Library.AccentColor
                        Cursor.PointA = Vector2.new(mPos.X, mPos.Y)
                        Cursor.PointB = Vector2.new(mPos.X + 16, mPos.Y + 6)
                        Cursor.PointC = Vector2.new(mPos.X + 6, mPos.Y + 16)
                        CursorOutline.PointA = Cursor.PointA
                        CursorOutline.PointB = Cursor.PointB
                        CursorOutline.PointC = Cursor.PointC
                        RenderStepped:Wait()
                    end

                    InputService.MouseIconEnabled = oldMouseIcon
                    pcall(function() if Cursor.Destroy then Cursor:Destroy() else Cursor:Remove() end end)
                    pcall(function() if CursorOutline.Destroy then CursorOutline:Destroy() else CursorOutline:Remove() end end)
                end)
            end
        end

        local fadeEase = TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

        for _, Desc in next, ActiveRoot:GetDescendants() do
            local props = {}
            if Desc:IsA('ImageLabel') then
                props = { 'ImageTransparency', 'BackgroundTransparency' }
            elseif Desc:IsA('TextLabel') or Desc:IsA('TextBox') or Desc:IsA('TextButton') then
                props = { 'TextTransparency' }
            elseif Desc:IsA('Frame') or Desc:IsA('ScrollingFrame') then
                props = { 'BackgroundTransparency' }
            elseif Desc:IsA('UIStroke') then
                props = { 'Transparency' }
            end

            local cache = TransparencyCache[Desc]
            if not cache then
                cache = {}
                TransparencyCache[Desc] = cache
            end

            for _, Prop in next, props do
                if cache[Prop] == nil then
                    cache[Prop] = Desc[Prop]
                end
                if cache[Prop] ~= 1 then
                    TweenService:Create(Desc, fadeEase, { [Prop] = toggled and cache[Prop] or 1 }):Play()
                end
            end
        end

        task.wait(fadeTime)
        Outer.Visible = toggled and (Window.UIMode == 'Tabbed')
        DropdownContainer.Visible = toggled and (Window.UIMode == 'Dropdown')
        fading = false
    end

    Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
        if type(Library.ToggleKeybind) == 'table' and Library.ToggleKeybind.Type == 'KeyPicker' then
            if Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == Library.ToggleKeybind.Value then
                task.spawn(Library.Toggle)
            end
        elseif Input.KeyCode == Enum.KeyCode.RightControl or (Input.KeyCode == Enum.KeyCode.RightShift and not Processed) then
            task.spawn(Library.Toggle)
        end
    end))

    if Config.AutoShow then
        task.spawn(Library.Toggle)
    end

    Window.Holder = Outer
    return Window
end

local function OnPlayerChange()
    local playerList = GetPlayersString()
    for _, Value in next, Options do
        if Value.Type == 'Dropdown' and Value.SpecialType == 'Player' then
            Value:SetValues(playerList)
        end
    end
end

Library:GiveSignal(Players.PlayerAdded:Connect(OnPlayerChange))
Library:GiveSignal(Players.PlayerRemoving:Connect(OnPlayerChange))

if getgenv then
    getgenv().Library = Library
end

return Library
