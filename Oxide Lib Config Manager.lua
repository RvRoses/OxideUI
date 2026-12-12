local HttpService = game:GetService("HttpService")

local ConfigManager = {
    Folder = "OxideConfigs",
}

local function ensureFolder()
    if makefolder and isfolder and not isfolder(ConfigManager.Folder) then
        makefolder(ConfigManager.Folder)
    end
end

local function getPath(name)
    return ConfigManager.Folder .. "/" .. tostring(name) .. ".json"
end

function ConfigManager:Save(name)
    if not writefile then
        return false, "Executor does not support writefile"
    end

    ensureFolder()

    local data = {
        Toggles = {},
        Options = {},
    }

    for idx, toggle in next, Toggles do
        data.Toggles[idx] = toggle.Value
    end

    for idx, opt in next, Options do
        if opt.Type == "Slider" or opt.Type == "Dropdown" or opt.Type == "Input" then
            data.Options[idx] = opt.Value
        elseif opt.Type == "KeyPicker" then
            data.Options[idx] = { opt.Value, opt.Mode }
        elseif opt.Type == "ColorPicker" then
            local c = opt.Value
            data.Options[idx] = {
                Color = { c.R, c.G, c.B },
                Transparency = opt.Transparency or 0,
            }
        end
    end

    writefile(getPath(name), HttpService:JSONEncode(data))
    return true
end

function ConfigManager:Load(name)
    if not readfile or not isfile then
        return false, "Executor does not support file functions"
    end

    local path = getPath(name)
    if not isfile(path) then
        return false, "Config file not found"
    end

    local ok, decoded = pcall(function()
        return HttpService:JSONDecode(readfile(path))
    end)

    if not ok or type(decoded) ~= "table" then
        return false, "Failed to read config"
    end

    if type(decoded.Toggles) == "table" then
        for idx, val in next, decoded.Toggles do
            if Toggles[idx] and Toggles[idx].SetValue then
                Toggles[idx]:SetValue(val)
            end
        end
    end

    if type(decoded.Options) == "table" then
        for idx, val in next, decoded.Options do
            local opt = Options[idx]
            if opt then
                if opt.Type == "Slider" or opt.Type == "Dropdown" or opt.Type == "Input" then
                    if opt.SetValue then
                        opt:SetValue(val)
                    end
                elseif opt.Type == "KeyPicker" and type(val) == "table" and opt.SetValue then
                    opt:SetValue(val)
                elseif opt.Type == "ColorPicker" and type(val) == "table" and type(val.Color) == "table" and opt.SetValueRGB then
                    local col = Color3.new(val.Color[1] or 1, val.Color[2] or 1, val.Color[3] or 1)
                    opt:SetValueRGB(col, val.Transparency or 0)
                end
            end
        end
    end

    return true
end

Library.SaveManager = ConfigManager
