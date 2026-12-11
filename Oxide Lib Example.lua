local cloneref = cloneref or function(obj) return obj end
local ContextActionService = cloneref(game:GetService("ContextActionService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))
local TeleportService = cloneref(game:GetService("TeleportService"))
local Players = cloneref(game:GetService("Players"))
local Workspace = cloneref(game:GetService("Workspace"))

local function spawn_loop(interval, callback)
    task.spawn(function()
        while true do
            callback()
            task.wait(interval)
        end
    end)
end

-- Replace the URL with your hosted Oxide Lib Source.lua (or loadfile("Oxide Lib Source.lua")())
local library, pointers = loadstring(game:HttpGet("https://raw.githubusercontent.com/your-repo/Oxide/main/Oxide%20Lib%20Source.lua"))()
do
    local window = library:New({name = "Oxide", size = Vector2.new(555, 610), Accent = Color3.fromRGB(192, 118, 227)})

    local legitbot = window:Page({name = "Legit", size = 80})
    do
    end

    local settings_page = window:Page({name = "Configuration", side = "Left", size = 110})
    do
        local config_section = settings_page:Section({name = "Configuration", side = "Left"})
        do
            local config_folder = "Oxide/configs"
            if makefolder and isfolder and not isfolder(config_folder) then
                makefolder(config_folder)
            end

            local current_list = {}
            local function update_config_list()
                if not listfiles then return end
                local list = {}
                for _, file in ipairs(listfiles(config_folder)) do
                    local file_name = file:match("([^/\\]+)%.txt$")
                    if file_name then
                        list[#list + 1] = file_name
                    end
                end

                local is_new = #list ~= #current_list
                if not is_new then
                    for idx, file in ipairs(list) do
                        if file ~= current_list[idx] then
                            is_new = true
                            break
                        end
                    end
                end

                if is_new then
                    current_list = list
                    pointers["settings/configuration/list"]:UpdateList(list, false, true)
                end
            end

            config_section:Listbox({pointer = "settings/configuration/list"})
            config_section:Textbox({
                pointer = "settings/configuration/name",
                placeholder = "Config Name",
                text = "",
                middle = true,
                reset_on_focus = false
            })

            config_section:ButtonHolder({Buttons = {
                {"Create", function()
                    local config_name = pointers["settings/configuration/name"]:get()
                    local path = config_folder .. "/" .. config_name .. ".txt"
                    if config_name == "" or (isfile and isfile(path)) then
                        return
                    end
                    if writefile then
                        writefile(path, "")
                        update_config_list()
                    end
                end},
                {"Delete", function()
                    local selected = pointers["settings/configuration/list"]:get()
                    local selected_config = selected and selected[1] and selected[1][1]
                    if selected_config and delfile then
                        delfile(config_folder .. "/" .. selected_config .. ".txt")
                        update_config_list()
                    end
                end}
            }})

            config_section:ButtonHolder({Buttons = {
                {"Load", function()
                    local selected = pointers["settings/configuration/list"]:get()
                    local selected_config = selected and selected[1] and selected[1][1]
                    if selected_config and readfile then
                        window:LoadConfig(readfile(config_folder .. "/" .. selected_config .. ".txt"))
                    end
                end},
                {"Save", function()
                    local selected = pointers["settings/configuration/list"]:get()
                    local selected_config = selected and selected[1] and selected[1][1]
                    if selected_config and writefile then
                        writefile(config_folder .. "/" .. selected_config .. ".txt", window:GetConfig())
                    end
                end}
            }})

            spawn_loop(3, update_config_list)
        end

        local menu_section = settings_page:Section({name = "Menu"})
        do
            menu_section:Keybind({
                pointer = "settings/menu/bind",
                name = "Bind",
                default = Enum.KeyCode.End,
                callback = function(p_state)
                    window.uibind = p_state
                end
            })

            menu_section:Toggle({
                pointer = "sabcd_aa",
                name = "Cursor",
                default = true,
                callback = function(p_state)
                    UserInputService.MouseIconEnabled = (p_state == true)
                end
            })

            menu_section:Toggle({
                pointer = "settings/menu/watermark",
                name = "Watermark",
                default = false,
                callback = function(p_state)
                    window.watermark:Update("Visible", p_state)
                end
            })

            menu_section:Toggle({
                pointer = "settings/menu/keybind_list",
                name = "Keybind List",
                callback = function(p_state)
                    window.keybindslist:Update("Visible", p_state)
                end
            })

            menu_section:Toggle({
                pointer = "freezemovement",
                name = "Disable Movement if UI Open",
                callback = function(bool)
                    if bool and window.isVisible then
                        ContextActionService:BindAction(
                            "FreezeMovement",
                            function()
                                return Enum.ContextActionResult.Sink
                            end,
                            false,
                            table.unpack(Enum.PlayerActions:GetEnumItems())
                        )
                    else
                        ContextActionService:UnbindAction("FreezeMovement")
                    end
                end
            })

            menu_section:Button({
                name = "Unload",
                confirmation = true,
                callback = function()
                    window:Unload()
                end
            })

            menu_section:Button({
                name = "Force Close",
                confirmation = true,
                callback = function()
                    window:Fade()
                end
            })
        end

        local other_section = settings_page:Section({name = "Other", side = "Right"})
        do
            other_section:Button({
                name = "Copy JobId",
                callback = function()
                    if setclipboard then setclipboard(game.JobId) end
                end
            })

            other_section:Button({
                name = "Copy GameID",
                callback = function()
                    if setclipboard then setclipboard(tostring(game.GameId)) end
                end
            })

            other_section:Button({
                name = "Copy Game Invite",
                callback = function()
                    if setclipboard then
                        setclipboard("Roblox.GameLauncher.joinGameInstance(" .. game.PlaceId .. ',"' .. game.JobId .. '")')
                    end
                end
            })

            other_section:Button({
                name = "Rejoin",
                confirmation = true,
                callback = function()
                    local localPlayer = Players.LocalPlayer
                    if #Players:GetPlayers() <= 1 then
                        localPlayer:Kick("\nRejoining...")
                        task.wait()
                        TeleportService:Teleport(game.PlaceId, localPlayer)
                    else
                        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, localPlayer)
                    end
                end
            })

            other_section:Button({
                name = "Test Notification",
                confirmation = true,
                callback = function()
                    window.notificationlist:AddNotification({text = "Oxide loaded. have fun"})
                end
            })
        end

        local themes_section = settings_page:Section({name = "Themes", side = "Right"})
        do
            local accentEffectConn = nil
            local function stopAccentEffect()
                if accentEffectConn then
                    accentEffectConn:Disconnect()
                    accentEffectConn = nil
                end
            end

            themes_section:Dropdown({
                Name = "Theme",
                Options = {"Default", "Abyss", "Spotify", "np.rip", "AimWare", "Mint", "Ubuntu", "Bitch Bot", "BubbleGum", "Slime"},
                Default = "Default",
                Pointer = "themes/preset",
                callback = function(selected)
                    local presets = {
                        Default = {Accent = {189, 182, 240}, light = {30, 30, 30}, dark = {25, 25, 25}, outline = {0, 0, 0}, inline = {50, 50, 50}},
                        Spotify = {Accent = {103, 212, 91}, light = {30, 30, 30}, dark = {25, 25, 25}, outline = {0, 0, 0}, inline = {46, 46, 46}},
                        AimWare = {Accent = {250, 47, 47}, light = {41, 40, 40}, dark = {38, 38, 38}, outline = {0, 0, 0}, inline = {46, 46, 46}},
                        ["np.rip"] = {Accent = {242, 150, 92}, light = {22, 12, 46}, dark = {17, 8, 31}, outline = {0, 0, 0}, inline = {46, 46, 46}},
                        Abyss = {Accent = {81, 72, 115}, light = {41, 41, 41}, dark = {31, 30, 30}, outline = {0, 0, 0}, inline = {50, 50, 50}},
                        Mint = {Accent = {0, 255, 139}, light = {20, 20, 20}, dark = {20, 20, 20}, outline = {0, 0, 0}, inline = {50, 50, 50}},
                        Ubuntu = {Accent = {226, 88, 30}, light = {62, 62, 62}, dark = {50, 50, 50}, outline = {0, 0, 0}, inline = {50, 50, 50}},
                        ["Bitch Bot"] = {Accent = {126, 72, 163}, light = {62, 62, 62}, dark = {50, 50, 50}, outline = {0, 0, 0}, inline = {50, 50, 50}},
                        BubbleGum = {Accent = {169, 83, 245}, light = {22, 12, 46}, dark = {17, 8, 31}, outline = {0, 0, 0}, inline = {46, 46, 46}},
                        Slime = {Accent = {64, 247, 141}, light = {22, 12, 46}, dark = {17, 8, 31}, outline = {0, 0, 0}, inline = {46, 46, 46}},
                    }
                    local p = presets[selected]
                    if p then
                        library:UpdateColor("Accent", Color3.fromRGB(table.unpack(p.Accent)))
                        library:UpdateColor("lightcontrast", Color3.fromRGB(table.unpack(p.light)))
                        library:UpdateColor("darkcontrast", Color3.fromRGB(table.unpack(p.dark)))
                        library:UpdateColor("outline", Color3.fromRGB(table.unpack(p.outline)))
                        library:UpdateColor("inline", Color3.fromRGB(table.unpack(p.inline)))
                    end
                end
            })

            themes_section:Dropdown({
                Name = "Accent Effects",
                Options = {"None", "Rainbow", "Fade"},
                Default = "None",
                Pointer = "themes/effects",
                callback = function(selected)
                    stopAccentEffect()
                    if selected == "Rainbow" then
                        accentEffectConn = RunService.Heartbeat:Connect(function()
                            library:UpdateColor("Accent", Color3.fromHSV(os.clock() % 5 / 5, 1, 1))
                        end)
                    elseif selected == "Fade" then
                        accentEffectConn = RunService.Heartbeat:Connect(function()
                            local t = Workspace.DistributedGameTime
                            local r = (math.sin(t / 2) / 2) + 0.5
                            local g = (math.sin(t) / 2) + 0.5
                            local b = (math.sin(t * 1.5) / 2) + 0.5
                            library:UpdateColor("Accent", Color3.new(r, g, b))
                        end)
                    end
                end
            })

            themes_section:Slider({
                Name = "Switch Speed",
                Minimum = 0,
                Maximum = 10,
                Default = 1,
                Decimals = 0.1,
                suffix = "",
                Pointer = "themes/switch_speed",
                callback = function() end
            })

            themes_section:Colorpicker({
                pointer = "themes/menu/accent",
                name = "Accent",
                default = Color3.fromRGB(100, 61, 200),
                callback = function(p_state)
                    library:UpdateColor("Accent", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/lightcontrast",
                name = "Light Contrast",
                default = Color3.fromRGB(30, 30, 30),
                callback = function(p_state)
                    library:UpdateColor("lightcontrast", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/darkcontrast",
                name = "Dark Contrast",
                default = Color3.fromRGB(25, 25, 25),
                callback = function(p_state)
                    library:UpdateColor("darkcontrast", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/outline",
                name = "Outline",
                default = Color3.fromRGB(0, 0, 0),
                callback = function(p_state)
                    library:UpdateColor("outline", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/inline",
                name = "Inline",
                default = Color3.fromRGB(50, 50, 50),
                callback = function(p_state)
                    library:UpdateColor("inline", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/textcolor",
                name = "Text Color",
                default = Color3.fromRGB(255, 255, 255),
                callback = function(p_state)
                    library:UpdateColor("textcolor", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/textborder",
                name = "Text Border",
                default = Color3.fromRGB(0, 0, 0),
                callback = function(p_state)
                    library:UpdateColor("textborder", p_state)
                end
            })
            themes_section:Colorpicker({
                pointer = "themes/menu/cursoroutline",
                name = "Cursor Outline",
                default = Color3.fromRGB(10, 10, 10),
                callback = function(p_state)
                    library:UpdateColor("cursoroutline", p_state)
                end
            })
        end
    end

    window.uibind = Enum.KeyCode.End
    window:Initialize()
end
