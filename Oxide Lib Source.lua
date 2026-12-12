local cloneref = cloneref or function(obj) return obj end
local InputService = cloneref(game:GetService("UserInputService"))
local TextService = cloneref(game:GetService("TextService"))
local CoreGui = cloneref(game:GetService("CoreGui"))
local Teams = cloneref(game:GetService("Teams"))
local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local TweenService = cloneref(game:GetService("TweenService"))
local RenderStepped = RunService.RenderStepped
local LocalPlayer = Players.LocalPlayer or Players:GetPropertyChangedSignal("LocalPlayer"):Wait()

local ProtectGui = protectgui or (syn and syn.protect_gui) or function() end
local GuiParent = (gethui and gethui()) or CoreGui

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "OxideUI"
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
    local ok, err = pcall(f, ...)
    if not ok then
        Library:Notify(tostring(err), 3)
    end
end

function Library:AttemptSave()
    if Library.SaveManager and Library.SaveManager.Save then
        pcall(function()
            Library.SaveManager:Save()
        end)
    end
end

function Library:Create(classOrInst, props)
    local inst = type(classOrInst) == "string" and Instance.new(classOrInst) or classOrInst
    for k, v in next, props do
        inst[k] = v
    end
    return inst
end

function Library:ApplyButtonGradient(parent, topRgb, bottomRgb)
    return Library:Create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(topRgb or 255, topRgb or 255, topRgb or 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(bottomRgb or 165, bottomRgb or 165, bottomRgb or 165)),
        }),
        Rotation = 90,
        Parent = parent,
    })
end

function Library:ApplySoftUiGradient(parent)
    return Library:Create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 215, 215)),
        }),
        Rotation = 90,
        Parent = parent,
    })
end

function Library:IsPrimaryInput(input)
    if not input then return false end
    return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

function Library:IsSecondaryInput(input)
    if not input then return false end
    return input.UserInputType == Enum.UserInputType.MouseButton2
end

function Library:GetPointerPosition(input)
    if input and input.Position then
        local t = input.UserInputType
        if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseMovement then
            return Vector2.new(input.Position.X, input.Position.Y)
        end
    end
    local loc = InputService:GetMouseLocation()
    return Vector2.new(loc.X, loc.Y)
end

function Library:ApplyTextStroke(inst)
    inst.TextStrokeTransparency = 1
    Library:Create("UIStroke", {
        Color = Color3.new(0, 0, 0),
        Thickness = 1,
        LineJoinMode = Enum.LineJoinMode.Miter,
        Parent = inst,
    })
end

function Library:CreateLabel(props, isHud)
    local lbl = Library:Create("TextLabel", {
        BackgroundTransparency = 1,
        Font = Library.Font,
        TextColor3 = Library.FontColor,
        TextSize = 16,
        TextStrokeTransparency = 0,
    })
    Library:ApplyTextStroke(lbl)
    Library:AddToRegistry(lbl, { TextColor3 = "FontColor" }, isHud)
    return Library:Create(lbl, props)
end

function Library:MakeDraggable(target, cutoff)
    target.Active = true
    target.InputBegan:Connect(function(input)
        if not Library:IsPrimaryInput(input) then return end
        local startPos = Library:GetPointerPosition(input)
        local offset = Vector2.new(startPos.X - target.AbsolutePosition.X, startPos.Y - target.AbsolutePosition.Y)
        if offset.Y > (cutoff or 40) then return end

        local dragging = true
        local moveConn, endConn

        moveConn = InputService.InputChanged:Connect(function(moveInput)
            if dragging and (moveInput.UserInputType == Enum.UserInputType.MouseMovement or moveInput.UserInputType == Enum.UserInputType.Touch) then
                local cur = Library:GetPointerPosition(moveInput)
                target.Position = UDim2.new(
                    0, cur.X - offset.X + (target.Size.X.Offset * target.AnchorPoint.X),
                    0, cur.Y - offset.Y + (target.Size.Y.Offset * target.AnchorPoint.Y)
                )
            end
        end)

        endConn = input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                if moveConn then moveConn:Disconnect() end
                if endConn then endConn:Disconnect() end
            end
        end)
    end)
end

function Library:IsPointInsideFrame(pt, frame)
    local pos, size = frame.AbsolutePosition, frame.AbsoluteSize
    return pt.X >= pos.X and pt.X <= pos.X + size.X and pt.Y >= pos.Y and pt.Y <= pos.Y + size.Y
end

function Library:UpdateDependencyBoxes()
    for _, dep in next, Library.DependencyBoxes do
        dep:Update()
    end
end

function Library:MapValue(val, minA, maxA, minB, maxB)
    local alpha = (val - minA) / (maxA - minA)
    return (1 - alpha) * minB + alpha * maxB
end

function Library:GetTextBounds(text, font, size, res)
    local b = TextService:GetTextSize(text, size, font, res or Vector2.new(1920, 1080))
    return b.X, b.Y
end

function Library:GetDarkerColor(color)
    local h, s, v = Color3.toHSV(color)
    return Color3.fromHSV(h, s, v / 1.5)
end
Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)

function Library:AddToRegistry(inst, props, isHud)
    local entry = { Instance = inst, Properties = props }
    table.insert(Library.Registry, entry)
    Library.RegistryMap[inst] = entry
    if isHud then
        table.insert(Library.HudRegistry, entry)
    end
end

function Library:RemoveFromRegistry(inst)
    local entry = Library.RegistryMap[inst]
    if not entry then return end
    for i = #Library.Registry, 1, -1 do
        if Library.Registry[i] == entry then
            table.remove(Library.Registry, i)
        end
    end
    for i = #Library.HudRegistry, 1, -1 do
        if Library.HudRegistry[i] == entry then
            table.remove(Library.HudRegistry, i)
        end
    end
    Library.RegistryMap[inst] = nil
end

function Library:UpdateColorsUsingRegistry()
    for _, item in next, Library.Registry do
        for prop, colorKey in next, item.Properties do
            if type(colorKey) == "string" then
                item.Instance[prop] = Library[colorKey]
            elseif type(colorKey) == "function" then
                item.Instance[prop] = colorKey()
            end
        end
    end
end

function Library:GiveSignal(sig)
    table.insert(Library.Signals, sig)
end

function Library:OnUnload(cb)
    Library.OnUnloadCallback = cb
end

function Library:Unload()
    for i = #Library.Signals, 1, -1 do
        table.remove(Library.Signals, i):Disconnect()
    end
    if Library.OnUnloadCallback then
        Library.OnUnloadCallback()
    end
    ScreenGui:Destroy()
end

Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(inst)
    if Library.RegistryMap[inst] then
        Library:RemoveFromRegistry(inst)
    end
end))

local function TrackDrag(startInput, onMove)
    local activePos = Library:GetPointerPosition(startInput)
    local dragging = true

    local moveConn = InputService.InputChanged:Connect(function(moveInput)
        if dragging and (moveInput.UserInputType == Enum.UserInputType.MouseMovement or moveInput.UserInputType == Enum.UserInputType.Touch) then
            activePos = Library:GetPointerPosition(moveInput)
        end
    end)

    local endConn = startInput.Changed:Connect(function()
        if startInput.UserInputState == Enum.UserInputState.End then
            dragging = false
        end
    end)

    local globalEndConn = InputService.InputEnded:Connect(function(endInput)
        if endInput == startInput or endInput.UserInputType == Enum.UserInputType.Touch or endInput.UserInputType == Enum.UserInputType.MouseButton1 then
            if startInput.UserInputState == Enum.UserInputState.End or endInput.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end
    end)

    while dragging do
        if startInput.UserInputType == Enum.UserInputType.MouseButton1 and not InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
            dragging = false
            break
        end
        onMove(activePos)
        RenderStepped:Wait()
    end

    if moveConn then moveConn:Disconnect() end
    if endConn then endConn:Disconnect() end
    if globalEndConn then globalEndConn:Disconnect() end
end

Library.NotificationArea = Library:Create("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, 10, 0, 50),
    Size = UDim2.new(0, 300, 0, 200),
    ZIndex = 100,
    Parent = ScreenGui,
})

Library:Create("UIListLayout", {
    Padding = UDim.new(0, 4),
    FillDirection = Enum.FillDirection.Vertical,
    SortOrder = Enum.SortOrder.LayoutOrder,
    Parent = Library.NotificationArea,
})

function Library:Notify(text, time)
    local xSize, ySize = Library:GetTextBounds(text, Library.Font, 14)
    ySize = ySize + 8

    local outer = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.OutlineColor,
        Size = UDim2.new(0, 0, 0, ySize),
        ClipsDescendants = true,
        ZIndex = 120,
        Parent = Library.NotificationArea,
    })
    Library:ApplySoftUiGradient(outer)

    local accentBar = Library:Create("Frame", {
        BackgroundColor3 = Library.AccentColor,
        BorderSizePixel = 0,
        Size = UDim2.new(0, 3, 1, 0),
        ZIndex = 122,
        Parent = outer,
    })
    Library:AddToRegistry(accentBar, { BackgroundColor3 = "AccentColor" }, true)

    Library:CreateLabel({
        Position = UDim2.new(0, 8, 0, 0),
        Size = UDim2.new(1, -12, 1, 0),
        Text = text,
        TextSize = 14,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 121,
        Parent = outer,
    })

    pcall(outer.TweenSize, outer, UDim2.new(0, math.min(xSize + 18, 320), 0, ySize), "Out", "Quad", 0.3, true)

    task.spawn(function()
        task.wait(time or 4)
        if outer and outer.Parent then
            pcall(outer.TweenSize, outer, UDim2.new(0, 0, 0, ySize), "Out", "Quad", 0.3, true)
            task.wait(0.3)
            if outer and outer.Parent then
                outer:Destroy()
            end
        end
    end)
end

function Library:SetWatermarkVisibility(v)
    if Library.Watermark then
        Library.Watermark.Visible = v
    end
end

function Library:SetWatermark(text)
    if not Library.Watermark then
        local wm = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.AccentColor,
            Position = UDim2.fromOffset(110, 14),
            Size = UDim2.fromOffset(180, 24),
            ZIndex = 200,
            Visible = true,
            Parent = ScreenGui,
        })
        Library:ApplySoftUiGradient(wm)
        Library:AddToRegistry(wm, { BackgroundColor3 = "MainColor", BorderColor3 = "AccentColor" })
        Library:MakeDraggable(wm, 24)
        local lbl = Library:CreateLabel({
            Position = UDim2.fromOffset(6, 0),
            Size = UDim2.new(1, -12, 1, 0),
            Text = text,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 201,
            Parent = wm,
        })
        Library.Watermark = wm
        Library.WatermarkText = lbl
    else
        Library.WatermarkText.Text = text
        Library.Watermark.Visible = true
    end
end

local BaseAddons = {}
do
    local Funcs = {}

    function Funcs:AddColorPicker(idx, info)
        assert(info.Default, "AddColorPicker needs a Default color.")
        local cp = {
            Value = info.Default,
            Transparency = info.Transparency or 0,
            Type = "ColorPicker",
            Title = info.Title or "Color",
            Callback = info.Callback or function() end,
        }

        local h, s, v = Color3.toHSV(cp.Value)
        cp.Hue, cp.Sat, cp.Vib = h, s, v

        local btn = Library:Create("TextButton", {
            Text = "",
            AutoButtonColor = false,
            BackgroundColor3 = cp.Value,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.fromOffset(30, 18),
            ZIndex = 10,
            Parent = self.TextLabel,
        })
        Library:ApplyButtonGradient(btn, 255, 175)

        local panel = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Library.AccentColor,
            Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + 22),
            Size = UDim2.fromOffset(210, 165),
            Visible = false,
            ZIndex = 80,
            Parent = ScreenGui,
        })
        Library:ApplySoftUiGradient(panel)

        btn:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
            panel.Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + 22)
        end)

        local svMap = Library:Create("ImageLabel", {
            Position = UDim2.fromOffset(8, 26),
            Size = UDim2.fromOffset(165, 130),
            Image = "rbxassetid://4155801252",
            BackgroundColor3 = Color3.fromHSV(cp.Hue, 1, 1),
            BorderColor3 = Library.OutlineColor,
            ZIndex = 81,
            Parent = panel,
        })

        local hueBar = Library:Create("Frame", {
            Position = UDim2.fromOffset(180, 26),
            Size = UDim2.fromOffset(20, 130),
            BorderColor3 = Library.OutlineColor,
            ZIndex = 81,
            Parent = panel,
        })

        local keys = {}
        for i = 0, 1, 0.2 do
            table.insert(keys, ColorSequenceKeypoint.new(i, Color3.fromHSV(i, 1, 1)))
        end
        Library:Create("UIGradient", { Color = ColorSequence.new(keys), Rotation = 90, Parent = hueBar })

        Library:CreateLabel({
            Position = UDim2.fromOffset(8, 4),
            Size = UDim2.new(1, -16, 0, 18),
            Text = cp.Title,
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 81,
            Parent = panel,
        })

        function cp:Display()
            cp.Value = Color3.fromHSV(cp.Hue, cp.Sat, cp.Vib)
            svMap.BackgroundColor3 = Color3.fromHSV(cp.Hue, 1, 1)
            btn.BackgroundColor3 = cp.Value
            Library:SafeCallback(cp.Callback, cp.Value)
            if cp.Changed then Library:SafeCallback(cp.Changed, cp.Value) end
        end

        function cp:SetValueRGB(col, trans)
            cp.Transparency = trans or 0
            local nh, ns, nv = Color3.toHSV(col)
            cp.Hue, cp.Sat, cp.Vib = nh, ns, nv
            cp:Display()
        end

        function cp:OnChanged(fn)
            cp.Changed = fn
            fn(cp.Value)
        end

        svMap.InputBegan:Connect(function(inp)
            if Library:IsPrimaryInput(inp) then
                TrackDrag(inp, function(pos)
                    local x = math.clamp((pos.X - svMap.AbsolutePosition.X) / math.max(1, svMap.AbsoluteSize.X), 0, 1)
                    local y = math.clamp((pos.Y - svMap.AbsolutePosition.Y) / math.max(1, svMap.AbsoluteSize.Y), 0, 1)
                    cp.Sat = x
                    cp.Vib = 1 - y
                    cp:Display()
                end)
            end
        end)

        hueBar.InputBegan:Connect(function(inp)
            if Library:IsPrimaryInput(inp) then
                TrackDrag(inp, function(pos)
                    local y = math.clamp((pos.Y - hueBar.AbsolutePosition.Y) / math.max(1, hueBar.AbsoluteSize.Y), 0, 1)
                    cp.Hue = y
                    cp:Display()
                end)
            end
        end)

        btn.MouseButton1Click:Connect(function()
            panel.Visible = not panel.Visible
        end)

        Options[idx] = cp
        return self
    end

    function Funcs:AddKeyPicker(idx, info)
        local kp = {
            Value = info.Default or "None",
            Toggled = false,
            Mode = info.Mode or "Toggle",
            Type = "KeyPicker",
            Callback = info.Callback or function() end,
            SyncToggleState = info.SyncToggleState or false,
        }
        local parentObj = self

        local btn = Library:Create("TextButton", {
            Text = kp.Value,
            Font = Library.Font,
            TextSize = 12,
            TextColor3 = Library.FontColor,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.fromOffset(42, 18),
            ZIndex = 10,
            Parent = self.TextLabel,
        })
        Library:ApplyButtonGradient(btn, 255, 165)

        local picking = false
        btn.MouseButton1Click:Connect(function()
            if picking then return end
            picking = true
            btn.Text = "..."
            local conn
            conn = InputService.InputBegan:Connect(function(inp)
                local name
                if inp.UserInputType == Enum.UserInputType.Keyboard then
                    name = inp.KeyCode.Name
                elseif inp.UserInputType == Enum.UserInputType.Touch then
                    name = "Tap"
                elseif inp.UserInputType == Enum.UserInputType.MouseButton1 then
                    name = "MB1"
                end
                if name then
                    kp.Value = name
                    btn.Text = name
                    picking = false
                    conn:Disconnect()
                end
            end)
        end)

        Library:GiveSignal(InputService.InputBegan:Connect(function(inp, processed)
            if processed or picking then return end
            if inp.UserInputType == Enum.UserInputType.Keyboard and inp.KeyCode.Name == kp.Value and kp.Mode == "Toggle" then
                kp.Toggled = not kp.Toggled
                if parentObj.Type == "Toggle" and kp.SyncToggleState then
                    parentObj:SetValue(not parentObj.Value)
                end
                Library:SafeCallback(kp.Callback, kp.Toggled)
            end
        end))

        function kp:SetValue(data)
            if type(data) == "table" then
                kp.Value = data[1] or kp.Value
                kp.Mode = data[2] or kp.Mode
                btn.Text = kp.Value
            end
        end

        Options[idx] = kp
        return self
    end

    BaseAddons.__index = Funcs
end

local BaseGroupbox = {}
do
    local Funcs = {}

    function Funcs:AddBlank(h)
        Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, h),
            Parent = self.Container,
        })
    end

    function Funcs:AddLabel(text, wrap)
        local lbl = Library:CreateLabel({
            Size = UDim2.new(1, -6, 0, 18),
            Text = text,
            TextSize = 14,
            TextWrapped = wrap or false,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = self.Container,
        })
        if not wrap then
            Library:Create("UIListLayout", {
                Padding = UDim.new(0, 4),
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                Parent = lbl,
            })
        else
            local _, h = Library:GetTextBounds(text, Library.Font, 14, Vector2.new(math.max(120, self.Container.AbsoluteSize.X), math.huge))
            lbl.Size = UDim2.new(1, -6, 0, math.max(18, h))
        end
        local obj = { TextLabel = lbl, Container = self.Container }
        setmetatable(obj, BaseAddons)
        self:AddBlank(4)
        self:Resize()
        return obj
    end

    function Funcs:AddButton(textOrProps, fn)
        local text = type(textOrProps) == "table" and textOrProps.Text or textOrProps
        local cb = type(textOrProps) == "table" and textOrProps.Func or fn
        local h = InputService.TouchEnabled and 28 or 22

        local btn = Library:Create("TextButton", {
            Text = text,
            Font = Library.Font,
            TextSize = 14,
            TextColor3 = Library.FontColor,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(1, -6, 0, h),
            ZIndex = 7,
            Parent = self.Container,
        })
        Library:ApplyTextStroke(btn)
        Library:ApplyButtonGradient(btn, 255, 155)
        Library:AddToRegistry(btn, { BackgroundColor3 = "MainColor", BorderColor3 = "OutlineColor", TextColor3 = "FontColor" })

        btn.MouseButton1Click:Connect(function()
            Library:SafeCallback(cb)
        end)

        self:AddBlank(5)
        self:Resize()
        return { Button = btn }
    end

    function Funcs:AddToggle(idx, info)
        local t = {
            Value = info.Default or false,
            Type = "Toggle",
            Callback = info.Callback or function() end,
        }
        local size = InputService.TouchEnabled and 20 or 16

        local row = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -6, 0, math.max(size, 20)),
            ZIndex = 6,
            Parent = self.Container,
        })

        local box = Library:Create("Frame", {
            BackgroundColor3 = t.Value and Library.AccentColor or Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Position = UDim2.fromOffset(0, 1),
            Size = UDim2.fromOffset(size, size),
            ZIndex = 7,
            Parent = row,
        })
        Library:ApplyButtonGradient(box, 255, 160)

        local lbl = Library:CreateLabel({
            Position = UDim2.fromOffset(size + 6, 0),
            Size = UDim2.new(1, -(size + 6), 1, 0),
            Text = info.Text,
            TextSize = 14,
            TextColor3 = info.Risky and Library.RiskColor or Library.FontColor,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 7,
            Parent = row,
        })

        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 4),
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Parent = lbl,
        })

        local clickBtn = Library:Create("TextButton", {
            Text = "",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 1, 0),
            ZIndex = 8,
            Parent = row,
        })

        function t:Display()
            box.BackgroundColor3 = t.Value and Library.AccentColor or Library.MainColor
            Library:SafeCallback(t.Callback, t.Value)
            if t.Changed then Library:SafeCallback(t.Changed, t.Value) end
            Library:UpdateDependencyBoxes()
        end

        function t:SetValue(v)
            t.Value = not not v
            t:Display()
        end

        function t:OnChanged(fn)
            t.Changed = fn
            fn(t.Value)
        end

        clickBtn.MouseButton1Click:Connect(function()
            t:SetValue(not t.Value)
            Library:AttemptSave()
        end)

        self:AddBlank(4)
        self:Resize()

        t.TextLabel = lbl
        setmetatable(t, BaseAddons)
        Toggles[idx] = t
        return t
    end

    function Funcs:AddSlider(idx, info)
        local s = {
            Value = info.Default,
            Min = info.Min,
            Max = info.Max,
            Rounding = info.Rounding or 0,
            Type = "Slider",
            Callback = info.Callback or function() end,
        }
        local barH = InputService.TouchEnabled and 22 or 16

        if not info.Compact then
            Library:CreateLabel({
                Size = UDim2.new(1, -6, 0, 16),
                Text = info.Text,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 6,
                Parent = self.Container,
            })
        end

        local bar = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(1, -6, 0, barH),
            ZIndex = 7,
            Parent = self.Container,
        })
        Library:ApplyButtonGradient(bar, 255, 165)

        local fill = Library:Create("Frame", {
            BackgroundColor3 = Library.AccentColor,
            BorderSizePixel = 0,
            Size = UDim2.new(0, 0, 1, 0),
            ZIndex = 8,
            Parent = bar,
        })
        Library:ApplyButtonGradient(fill, 255, 155)

        local valLbl = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0),
            Text = tostring(s.Value),
            TextSize = 13,
            ZIndex = 9,
            Parent = bar,
        })

        local function roundVal(n)
            if s.Rounding == 0 then return math.floor(n) end
            return tonumber(string.format("%." .. s.Rounding .. "f", n))
        end

        function s:Display()
            local suf = info.Suffix or ""
            valLbl.Text = tostring(s.Value) .. suf
            local w = math.max(1, bar.AbsoluteSize.X)
            local px = math.ceil(Library:MapValue(s.Value, s.Min, s.Max, 0, w))
            fill.Size = UDim2.fromOffset(math.clamp(px, 0, w), bar.AbsoluteSize.Y)
        end

        function s:SetValue(v)
            local n = tonumber(v)
            if not n then return end
            s.Value = roundVal(math.clamp(n, s.Min, s.Max))
            s:Display()
            Library:SafeCallback(s.Callback, s.Value)
            if s.Changed then Library:SafeCallback(s.Changed, s.Value) end
        end

        function s:OnChanged(fn)
            s.Changed = fn
            fn(s.Value)
        end

        bar.InputBegan:Connect(function(inp)
            if Library:IsPrimaryInput(inp) then
                TrackDrag(inp, function(pos)
                    local w = math.max(1, bar.AbsoluteSize.X)
                    local x = math.clamp(pos.X - bar.AbsolutePosition.X, 0, w)
                    s:SetValue(Library:MapValue(x, 0, w, s.Min, s.Max))
                end)
                Library:AttemptSave()
            end
        end)

        bar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() s:Display() end)
        s:Display()
        self:AddBlank(5)
        self:Resize()
        Options[idx] = s
        return s
    end

    function Funcs:AddDropdown(idx, info)
        local values = info.Values or {}
        if info.SpecialType == "Player" then
            values = GetPlayersString()
        elseif info.SpecialType == "Team" then
            values = GetTeamsString()
        end

        local d = {
            Values = values,
            Value = info.Multi and {} or info.Default,
            Multi = info.Multi or false,
            Type = "Dropdown",
            SpecialType = info.SpecialType,
            Callback = info.Callback or function() end,
        }

        if info.Text and not info.Compact then
            Library:CreateLabel({
                Size = UDim2.new(1, -6, 0, 16),
                Text = info.Text,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 6,
                Parent = self.Container,
            })
        end

        local h = InputService.TouchEnabled and 28 or 22
        local btn = Library:Create("TextButton", {
            Text = "",
            AutoButtonColor = false,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(1, -6, 0, h),
            ZIndex = 7,
            Parent = self.Container,
        })
        Library:ApplyButtonGradient(btn, 255, 160)

        local lbl = Library:CreateLabel({
            Position = UDim2.fromOffset(6, 0),
            Size = UDim2.new(1, -12, 1, 0),
            Text = tostring(d.Value or "--"),
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 8,
            Parent = btn,
        })

        local listFrame = Library:Create("ScrollingFrame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.AccentColor,
            Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + h + 2),
            Size = UDim2.fromOffset(math.max(140, btn.AbsoluteSize.X), math.min(#d.Values * h, 160)),
            CanvasSize = UDim2.fromOffset(0, #d.Values * h),
            ScrollBarThickness = 4,
            Visible = false,
            ZIndex = 90,
            Parent = ScreenGui,
        })
        Library:ApplySoftUiGradient(listFrame)

        Library:Create("UIListLayout", { Parent = listFrame })

        function d:Display()
            if d.Multi then
                local picked = {}
                for k, v in next, d.Value do
                    if v then table.insert(picked, k) end
                end
                lbl.Text = #picked > 0 and table.concat(picked, ", ") or "--"
            else
                lbl.Text = tostring(d.Value or "--")
            end
        end

        function d:BuildList()
            for _, child in next, listFrame:GetChildren() do
                if child:IsA("TextButton") then child:Destroy() end
            end
            for _, item in next, d.Values do
                local optBtn = Library:Create("TextButton", {
                    Text = tostring(item),
                    Font = Library.Font,
                    TextSize = 13,
                    TextColor3 = Library.FontColor,
                    BackgroundColor3 = Library.BackgroundColor,
                    BorderColor3 = Library.OutlineColor,
                    Size = UDim2.new(1, 0, 0, h),
                    ZIndex = 91,
                    Parent = listFrame,
                })
                Library:ApplyButtonGradient(optBtn, 255, 175)
                optBtn.MouseButton1Click:Connect(function()
                    if d.Multi then
                        d.Value[item] = not d.Value[item]
                    else
                        d.Value = item
                        listFrame.Visible = false
                    end
                    d:Display()
                    Library:SafeCallback(d.Callback, d.Value)
                    if d.Changed then Library:SafeCallback(d.Changed, d.Value) end
                    Library:AttemptSave()
                end)
            end
            listFrame.CanvasSize = UDim2.fromOffset(0, #d.Values * h)
            listFrame.Size = UDim2.fromOffset(math.max(140, btn.AbsoluteSize.X), math.min(#d.Values * h, 160))
        end

        function d:SetValues(newVals)
            d.Values = newVals or {}
            d:BuildList()
        end

        function d:SetValue(val)
            d.Value = val
            d:Display()
            Library:SafeCallback(d.Callback, d.Value)
            if d.Changed then Library:SafeCallback(d.Changed, d.Value) end
        end

        function d:OnChanged(fn)
            d.Changed = fn
            fn(d.Value)
        end

        btn.MouseButton1Click:Connect(function()
            listFrame.Position = UDim2.fromOffset(btn.AbsolutePosition.X, btn.AbsolutePosition.Y + h + 2)
            listFrame.Size = UDim2.fromOffset(math.max(140, btn.AbsoluteSize.X), math.min(#d.Values * h, 160))
            listFrame.Visible = not listFrame.Visible
        end)

        d:BuildList()
        d:Display()
        self:AddBlank(5)
        self:Resize()
        Options[idx] = d
        return d
    end

    function Funcs:AddInput(idx, info)
        local inpObj = {
            Value = info.Default or "",
            Type = "Input",
            Callback = info.Callback or function() end,
        }

        if info.Text then
            Library:CreateLabel({
                Size = UDim2.new(1, -6, 0, 16),
                Text = info.Text,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 6,
                Parent = self.Container,
            })
        end

        local h = InputService.TouchEnabled and 28 or 22
        local box = Library:Create("TextBox", {
            Text = inpObj.Value,
            PlaceholderText = info.Placeholder or "",
            Font = Library.Font,
            TextSize = 14,
            TextColor3 = Library.FontColor,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.new(1, -6, 0, h),
            ZIndex = 7,
            Parent = self.Container,
        })
        Library:ApplyButtonGradient(box, 255, 175)

        function inpObj:SetValue(v)
            inpObj.Value = tostring(v or "")
            box.Text = inpObj.Value
            Library:SafeCallback(inpObj.Callback, inpObj.Value)
            if inpObj.Changed then Library:SafeCallback(inpObj.Changed, inpObj.Value) end
        end

        function inpObj:OnChanged(fn)
            inpObj.Changed = fn
            fn(inpObj.Value)
        end

        box.FocusLost:Connect(function()
            inpObj:SetValue(box.Text)
            Library:AttemptSave()
        end)

        self:AddBlank(5)
        self:Resize()
        Options[idx] = inpObj
        return inpObj
    end

    function Funcs:AddDependencyBox()
        local dep = { Dependencies = {} }
        local holder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            Visible = false,
            Parent = self.Container,
        })
        local layout = Library:Create("UIListLayout", { Parent = holder })
        function dep:Resize()
            holder.Size = UDim2.new(1, 0, 0, layout.AbsoluteContentSize.Y)
        end
        function dep:Update()
            for _, rule in next, dep.Dependencies do
                if rule[1].Value ~= rule[2] then
                    holder.Visible = false
                    return
                end
            end
            holder.Visible = true
            dep:Resize()
        end
        function dep:SetupDependencies(rules)
            dep.Dependencies = rules
            dep:Update()
        end
        dep.Container = holder
        setmetatable(dep, BaseGroupbox)
        table.insert(Library.DependencyBoxes, dep)
        return dep
    end

    BaseGroupbox.__index = Funcs
end

function Library:CreateWindow(cfg)
    cfg = cfg or {}
    local title = cfg.Title or "Oxide UI"
    local size = cfg.Size or (InputService.TouchEnabled and UDim2.fromOffset(470, 340) or UDim2.fromOffset(550, 520))
    local pos = cfg.Center and UDim2.fromScale(0.5, 0.5) or (cfg.Position or UDim2.fromOffset(160, 60))
    local anchor = cfg.Center and Vector2.new(0.5, 0.5) or Vector2.zero

    local win = { Tabs = {}, UIMode = cfg.UIMode or "Tabbed", DropdownPanels = {} }

    local outer = Library:Create("Frame", {
        AnchorPoint = anchor,
        Position = pos,
        Size = size,
        BackgroundColor3 = Library.MainColor,
        BorderColor3 = Library.AccentColor,
        Visible = false,
        ZIndex = 2,
        Parent = ScreenGui,
    })
    Library:ApplySoftUiGradient(outer)
    Library:MakeDraggable(outer, 28)

    local dropdownRoot = Library:Create("Frame", {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Visible = false,
        ZIndex = 2,
        Parent = ScreenGui,
    })

    if InputService.TouchEnabled then
        local toggleBtn = Library:Create("TextButton", {
            Text = "Menu",
            Font = Library.Font,
            TextSize = 14,
            TextColor3 = Library.FontColor,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.AccentColor,
            Position = UDim2.fromOffset(14, 14),
            Size = UDim2.fromOffset(82, 30),
            ZIndex = 1000,
            Parent = ScreenGui,
        })
        Library:ApplyButtonGradient(toggleBtn, 255, 165)
        Library:MakeDraggable(toggleBtn, 30)
        toggleBtn.MouseButton1Click:Connect(function()
            Library:Toggle()
        end)
    end

    Library:CreateLabel({
        Position = UDim2.fromOffset(8, 2),
        Size = UDim2.new(1, -16, 0, 22),
        Text = title,
        TextSize = 15,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 4,
        Parent = outer,
    })

    local tabBar = Library:Create("ScrollingFrame", {
        BackgroundColor3 = Library.BackgroundColor,
        BorderColor3 = Library.OutlineColor,
        Position = UDim2.fromOffset(8, 28),
        Size = UDim2.new(1, -16, 0, 26),
        CanvasSize = UDim2.fromOffset(0, 0),
        ScrollBarThickness = 0,
        ZIndex = 4,
        Parent = outer,
    })
    Library:ApplySoftUiGradient(tabBar)
    local tabLayout = Library:Create("UIListLayout", {
        Padding = UDim.new(0, cfg.TabPadding or 4),
        FillDirection = Enum.FillDirection.Horizontal,
        Parent = tabBar,
    })
    tabLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        tabBar.CanvasSize = UDim2.fromOffset(tabLayout.AbsoluteContentSize.X, 0)
    end)

    local contentArea = Library:Create("Frame", {
        BackgroundColor3 = Library.BackgroundColor,
        BorderColor3 = Library.OutlineColor,
        Position = UDim2.fromOffset(8, 60),
        Size = UDim2.new(1, -16, 1, -68),
        ZIndex = 3,
        Parent = outer,
    })
    Library:ApplySoftUiGradient(contentArea)

    local function makeSide(xScale, xOff)
        local sf = Library:Create("ScrollingFrame", {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            Position = UDim2.new(xScale, xOff, 0, 0),
            Size = UDim2.new(0.5, -10, 1, 0),
            CanvasSize = UDim2.fromOffset(0, 0),
            ScrollBarThickness = InputService.TouchEnabled and 4 or 2,
            ZIndex = 4,
            Parent = contentArea,
        })
        Library:Create("UIPadding", { PaddingTop = UDim.new(0, 10), Parent = sf })
        local lay = Library:Create("UIListLayout", {
            Padding = UDim.new(0, 10),
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            Parent = sf,
        })
        lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            sf.CanvasSize = UDim2.fromOffset(0, lay.AbsoluteContentSize.Y + 20)
        end)
        return sf
    end

    local visible = false
    function Library:Toggle()
        visible = not visible
        outer.Visible = visible and (win.UIMode == "Tabbed")
        dropdownRoot.Visible = visible and (win.UIMode == "Dropdown")
    end

    function win:SetUIMode(mode)
        if mode ~= "Tabbed" and mode ~= "Dropdown" then return end
        win.UIMode = mode
        if visible then
            outer.Visible = (mode == "Tabbed")
            dropdownRoot.Visible = (mode == "Dropdown")
        end
    end

    function win:AddTab(name)
        local tab = { Groupboxes = {}, GroupboxList = {} }
        local w = math.max(70, select(1, Library:GetTextBounds(name, Library.Font, 14)) + 16)

        local tBtn = Library:Create("TextButton", {
            Text = name,
            Font = Library.Font,
            TextSize = 14,
            TextColor3 = Library.FontColor,
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            Size = UDim2.fromOffset(w, 24),
            ZIndex = 5,
            Parent = tabBar,
        })
        Library:ApplyButtonGradient(tBtn, 255, 165)

        local tPage = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Visible = false,
            Parent = contentArea,
        })

        local leftSide = makeSide(0, 6)
        local rightSide = makeSide(0.5, 4)

        function tab:ShowTab()
            for _, other in next, win.Tabs do
                other.Page.Visible = false
            end
            tPage.Visible = true
        end

        tBtn.MouseButton1Click:Connect(function()
            tab:ShowTab()
        end)

        if #win.Tabs == 0 then
            tPage.Visible = true
        end

        tab.Page = tPage
        table.insert(win.Tabs, tab)
        win.Tabs[name] = tab

        function tab:AddGroupbox(info)
            local parent = (info.Side == 1) and leftSide or rightSide
            local gb = {}

            local box = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor,
                BorderColor3 = Library.OutlineColor,
                Size = UDim2.new(1, -4, 0, 40),
                ZIndex = 5,
                Parent = parent,
            })
            Library:ApplySoftUiGradient(box)

            local titleLbl = Library:CreateLabel({
                Position = UDim2.fromOffset(8, -8),
                Size = UDim2.fromOffset(select(1, Library:GetTextBounds(info.Name, Library.Font, 13)) + 8, 16),
                Text = info.Name,
                TextSize = 13,
                BackgroundColor3 = Library.BackgroundColor,
                BackgroundTransparency = 0,
                ZIndex = 8,
                Parent = box,
            })

            local cont = Library:Create("Frame", {
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(6, 12),
                Size = UDim2.new(1, -12, 1, -14),
                ZIndex = 6,
                Parent = box,
            })

            local lay = Library:Create("UIListLayout", { Parent = cont })

            function gb:Resize()
                box.Size = UDim2.new(1, -4, 0, lay.AbsoluteContentSize.Y + 20)
            end

            gb.Container = cont
            gb.BoxOuter = box
            setmetatable(gb, BaseGroupbox)
            table.insert(tab.GroupboxList, gb)
            return gb
        end

        function tab:AddLeftGroupbox(name) return tab:AddGroupbox({ Side = 1, Name = name }) end
        function tab:AddRightGroupbox(name) return tab:AddGroupbox({ Side = 2, Name = name }) end

        return tab
    end

    Library:GiveSignal(InputService.InputBegan:Connect(function(inp, proc)
        if not proc and (inp.KeyCode == Enum.KeyCode.RightShift or inp.KeyCode == Enum.KeyCode.RightControl) then
            Library:Toggle()
        end
    end))

    if cfg.AutoShow then
        Library:Toggle()
    end

    return win
end

Library:GiveSignal(Players.PlayerAdded:Connect(function()
    local list = GetPlayersString()
    for _, opt in next, Options do
        if opt.Type == "Dropdown" and opt.SpecialType == "Player" then
            opt:SetValues(list)
        end
    end
end))

if getgenv then
    getgenv().Library = Library
end

return Library
