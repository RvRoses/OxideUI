local Players = game:GetService("Players")

local function FetchAndRun(url, name)
    local code = game:HttpGet(url)
    local fn, err = loadstring(code)
    assert(fn, name .. " load failed: " .. tostring(err))
    return fn()
end

local libUrl = "https://raw.githubusercontent.com/RvRoses/OxideUI/main/Oxide%20Lib%20Source.lua"
local configUrl = "https://raw.githubusercontent.com/RvRoses/OxideUI/main/Oxide%20Lib%20Config%20Manager.lua"

local returnedLib = FetchAndRun(libUrl, "Oxide Lib")
local Library = (getgenv and getgenv().Library) or returnedLib
assert(Library and Library.CreateWindow, "Library failed to load.")

Library.NotifyOnError = true

Library:OnUnload(function()
    print("Oxide UI unloaded cleanly.")
end)

local folderName = "OxideConfigs"

local returnedConfig = FetchAndRun(configUrl, "Config Manager")
local ConfigManager = (type(returnedConfig) == "table" and returnedConfig)
    or Library.ConfigManager
    or Library.SaveManager
    or (getgenv and (getgenv().ConfigManager or getgenv().SaveManager))

if type(ConfigManager) == "table" then
    if type(ConfigManager.SetLibrary) == "function" then
        pcall(ConfigManager.SetLibrary, ConfigManager, Library)
    end
    if type(ConfigManager.SetFolder) == "function" then
        pcall(ConfigManager.SetFolder, ConfigManager, folderName)
    end
    if type(ConfigManager.IgnoreIndexes) == "table" then
        table.insert(ConfigManager.IgnoreIndexes, "ConfigNameInput")
        table.insert(ConfigManager.IgnoreIndexes, "SavedConfigList")
    end
    Library.ConfigManager = ConfigManager
    Library.SaveManager = ConfigManager
end

local function GetSavedConfigs()
    local list = {}
    if listfiles and isfolder and isfolder(folderName) then
        for _, fullPath in next, listfiles(folderName) do
            local fileName = fullPath:match("([^/\\]+)$") or fullPath
            if fileName:sub(-5) == ".json" then
                table.insert(list, fileName:sub(1, -6))
            end
        end
        table.sort(list)
    end
    if #list == 0 then
        table.insert(list, "default")
    end
    return list
end

local function ApplyThemeColors()
    Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)
    Library:UpdateColorsUsingRegistry()
end

local Window = Library:CreateWindow({
    Title = "Oxide Updated Example",
    Center = true,
    AutoShow = true,
    TabPadding = 4,
    MenuFadeTime = 0.2,
    UIMode = "Tabbed",
})

Library:SetWatermark("Oxide UI | Ready")

local MainTab = Window:AddTab("Main")
local SettingsTab = Window:AddTab("Settings")

local LeftBox = MainTab:AddLeftGroupbox("Features")
local RightBox = MainTab:AddRightGroupbox("Controls")
local ConfigBox = SettingsTab:AddLeftGroupbox("Configs")
local MenuBox = SettingsTab:AddRightGroupbox("Menu")

local SpeedToggle = LeftBox:AddToggle("SpeedToggle", {
    Text = "Custom WalkSpeed",
    Default = false,
    Callback = function(state)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.WalkSpeed = state and (Options.SpeedSlider and Options.SpeedSlider.Value or 24) or 16
        end
    end,
})

SpeedToggle:AddKeyPicker("SpeedBind", {
    Default = "F",
    SyncToggleState = true,
    Mode = "Toggle",
    Callback = function(toggled)
        print("SpeedBind state:", toggled)
    end,
})

SpeedToggle:AddColorPicker("SpeedColor", {
    Default = Color3.fromRGB(220, 45, 45),
    Title = "Accent Color",
    Callback = function(color)
        Library.AccentColor = color
        ApplyThemeColors()
    end,
})

LeftBox:AddInput("NameBox", {
    Text = "Quick Note",
    Default = "default",
    Placeholder = "Type something...",
    Callback = function(txt)
        print("Note:", txt)
    end,
})

LeftBox:AddButton("Notify Test", function()
    Library:Notify("Button clicked!", 2)
end)

RightBox:AddSlider("SpeedSlider", {
    Text = "WalkSpeed",
    Default = 24,
    Min = 16,
    Max = 100,
    Rounding = 0,
    Suffix = " ws",
    Callback = function(val)
        local char = Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and Toggles.SpeedToggle and Toggles.SpeedToggle.Value then
            hum.WalkSpeed = val
        end
    end,
})

RightBox:AddDropdown("ModePicker", {
    Text = "Playstyle",
    Default = "Normal",
    Values = { "Normal", "Fast", "Stealth" },
    Callback = function(val)
        Library:Notify("Mode: " .. tostring(val), 2)
    end,
})

RightBox:AddDropdown("PlayerPicker", {
    SpecialType = "Player",
    Text = "Player List",
    Callback = function(plrName)
        Library:Notify("Selected: " .. tostring(plrName), 2)
    end,
})

local initialConfigs = GetSavedConfigs()

ConfigBox:AddDropdown("SavedConfigList", {
    Text = "Saved Configs",
    Default = initialConfigs[1],
    Values = initialConfigs,
    Callback = function(selected)
        if selected and selected ~= "" and Options.ConfigNameInput and Options.ConfigNameInput.SetValue then
            Options.ConfigNameInput:SetValue(selected)
        end
    end,
})

ConfigBox:AddInput("ConfigNameInput", {
    Text = "Config Name",
    Default = initialConfigs[1] or "default",
    Placeholder = "Enter config name",
})

local function RefreshConfigDropdown()
    local updated = GetSavedConfigs()
    if Options.SavedConfigList and Options.SavedConfigList.SetValues then
        Options.SavedConfigList:SetValues(updated)
    end
end

ConfigBox:AddButton("Refresh List", function()
    RefreshConfigDropdown()
    Library:Notify("Refreshed config list.", 2)
end)

ConfigBox:AddButton("Save Config", function()
    local name = (Options.ConfigNameInput and Options.ConfigNameInput.Value) or "default"
    if type(ConfigManager) == "table" and type(ConfigManager.Save) == "function" then
        local ok, err = pcall(ConfigManager.Save, ConfigManager, name)
        if ok then
            RefreshConfigDropdown()
            if Options.SavedConfigList and Options.SavedConfigList.SetValue then
                Options.SavedConfigList:SetValue(name)
            end
            Library:Notify("Saved config: " .. name, 2)
        else
            Library:Notify("Save failed: " .. tostring(err), 3)
        end
    else
        Library:Notify("ConfigManager Save method not found.", 3)
    end
end)

ConfigBox:AddButton("Load Config", function()
    local picked = Options.SavedConfigList and Options.SavedConfigList.Value
    local typed = Options.ConfigNameInput and Options.ConfigNameInput.Value
    local name = (typed and typed ~= "" and typed) or picked or "default"
    if type(ConfigManager) == "table" and type(ConfigManager.Load) == "function" then
        local ok, err = pcall(ConfigManager.Load, ConfigManager, name)
        if ok then
            Library:Notify("Loaded config: " .. name, 2)
        else
            Library:Notify("Load failed: " .. tostring(err), 3)
        end
    else
        Library:Notify("ConfigManager Load method not found.", 3)
    end
end)

MenuBox:AddDropdown("UIModeSelect", {
    Text = "Menu Mode",
    Default = "Tabbed",
    Values = { "Tabbed", "Dropdown" },
    Callback = function(mode)
        if Window.SetUIMode then
            Window:SetUIMode(mode)
        end
    end,
})

MenuBox:AddToggle("WatermarkToggle", {
    Text = "Show Watermark",
    Default = true,
    Callback = function(vis)
        Library:SetWatermarkVisibility(vis)
    end,
})

MenuBox:AddButton("Unload UI", function()
    if Library.Unload then
        Library:Unload()
    end
end)
