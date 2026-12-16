-- ============================================================================
-- TITANUS — 15 UI BUILDER (UNIVERSAL / NON-ELDFORGE GAMES)
-- ============================================================================
-- Creates the menu for Rivals, Death Ball, Knife Duels, and unknown games.
-- Eldforge uses its own UI in 10_ui_builder.lua.

do (function()
if not TitanusGame or TitanusGame:IsGame("eldforge") then return end
do
    _G.__ClientPreUIId = type(getthreadidentity) == "function" and getthreadidentity() or -1
    if type(setthreadidentity) == "function" then
        pcall(setthreadidentity, 8)
    end
    _G.__ClientUIErr = nil
    local okUI, errUI = xpcall(function()
    local Library     = ClientCtx.Library
    local SaveManager = ClientCtx.SaveManager
    local ThemeManager= ClientCtx.ThemeManager
    local S           = ClientCtx.S
    local isAliveEpoch= ClientCtx.isAliveEpoch
    local notify      = ClientCtx.notify

    local ui = {}
    local isFreeEdition = (ClientCtx.AllowInstaKill == false) or (ClientCtx.Edition == "Free")
    local editionBadge  = isFreeEdition and ("v" .. S.version .. " Free") or ("v" .. S.version)
    local gameName = TitanusGame and TitanusGame.GameName or "Unknown"

    local brandLogo = type(ClientCtx.resolveBrandLogo) == "function" and ClientCtx.resolveBrandLogo(false) or nil
    local Window = Library:CreateWindow({
        Title                  = "Titanus",
        Icon                   = brandLogo,
        IconSize               = brandLogo and UDim2.fromOffset(24, 24) or nil,
        Version                = isFreeEdition and (gameName .. " Free") or gameName,
        TabLayout              = "Side",
        IconRail               = true,
        ExpandIconRail         = false,
        ModuleAccents          = true,
        ShowProfile            = true,
        Username               = true,
        AdaptiveColumns        = true,
        ScriptStatus           = true,
        ScriptHeartbeatTimeout = 12,
        GlobalSearch           = true,
        Badge                  = editionBadge,
        Footer                 = "",
        FooterLeft             = isFreeEdition and ("Titanus · " .. gameName .. " Free") or ("Titanus · " .. gameName),
        FooterRight            = editionBadge,
        Size                   = UDim2.fromOffset(920, 560),
        SideTabsWidth          = 160,
        Center                 = true,
        AutoShow               = true,
        AlwaysOnTop            = true,
        CornerRadius           = 12,
        ToggleButtonIcon       = "flame",
        Resizable              = true,
        NotifySide             = "Right",
        ToggleKeybind          = Enum.KeyCode.RightShift,
        Animations             = {
            ToggleWindow = true,
            TabSwitch    = true,
            Groupbox     = true,
            Dropdown     = true,
            KeyPicker    = true,
            ScriptPulse  = true,
        },
    })
    ClientCtx.Window = Window
    Window:SetProfile({ Name = LocalPlayer.DisplayName, Game = gameName })
    Window:SetScriptStatus("Idle", gameName)

    -- ==================================================================
    -- UNIVERSAL ESP TAB (all non-Eldforge games)
    -- ==================================================================
    local tabESP = Window:AddTab({ Name = "ESP", Icon = "eye", Description = "Player ESP & visuals" })
    local grpESP = tabESP:AddLeftGroupbox("Player ESP")
    local U = S.universal or {}

    grpESP:AddToggle("espEnabled", {
        Text = "Enable Player ESP",
        Default = U.espEnabled or false,
        Callback = function(v)
            U.espEnabled = v
            if ClientCtx.UniversalESP then
                if v then ClientCtx.UniversalESP.refresh()
                else ClientCtx.UniversalESP.cleanup() end
            end
        end,
    })

    grpESP:AddToggle("espHighlight", {
        Text = "Highlight (Chams)",
        Default = U.espHighlight ~= false,
        Callback = function(v) U.espHighlight = v; if ClientCtx.UniversalESP then ClientCtx.UniversalESP.refresh() end end,
    })

    grpESP:AddToggle("espNames", {
        Text = "Show Names",
        Default = U.espNames ~= false,
        Callback = function(v) U.espNames = v end,
    })

    grpESP:AddToggle("espHealth", {
        Text = "Show Health",
        Default = U.espHealth ~= false,
        Callback = function(v) U.espHealth = v end,
    })

    grpESP:AddToggle("espDistance", {
        Text = "Show Distance",
        Default = U.espDistance ~= false,
        Callback = function(v) U.espDistance = v end,
    })

    grpESP:AddSlider("espMaxDistance", {
        Text = "Max Distance",
        Default = U.espMaxDistance or 2000,
        Min = 100, Max = 5000, Rounding = 0,
        Callback = function(v) U.espMaxDistance = v end,
    })

    local grpESPColors = tabESP:AddRightGroupbox("ESP Colors")
    grpESPColors:AddColorpicker("espHighlightColor", {
        Title = "Highlight Color",
        Default = U.espHighlightColor or Color3.fromRGB(255, 0, 0),
        Callback = function(v) U.espHighlightColor = v; if ClientCtx.UniversalESP then ClientCtx.UniversalESP.refresh() end end,
    })

    grpESPColors:AddSlider("espFillTransparency", {
        Text = "Fill Transparency",
        Default = U.espFillTransparency or 0.75,
        Min = 0, Max = 1, Rounding = 2,
        Callback = function(v) U.espFillTransparency = v; if ClientCtx.UniversalESP then ClientCtx.UniversalESP.refresh() end end,
    })

    -- ==================================================================
    -- MOVEMENT TAB
    -- ==================================================================
    local tabMove = Window:AddTab({ Name = "Movement", Icon = "zap", Description = "Speed, Jump, Fly & Noclip" })
    local grpSpeed = tabMove:AddLeftGroupbox("Speed & Jump")

    grpSpeed:AddToggle("speedEnabled", {
        Text = "Speed Hack",
        Default = U.speedEnabled or false,
        Callback = function(v)
            U.speedEnabled = v
            if ClientCtx.UniversalMovement then
                if v then ClientCtx.UniversalMovement.applySpeed()
                else ClientCtx.UniversalMovement.resetSpeed() end
            end
        end,
    })

    grpSpeed:AddSlider("speedValue", {
        Text = "Walk Speed",
        Default = U.speedValue or 16,
        Min = 16, Max = 200, Rounding = 0,
        Callback = function(v)
            U.speedValue = v
            if U.speedEnabled and ClientCtx.UniversalMovement then
                ClientCtx.UniversalMovement.applySpeed()
            end
        end,
    })

    grpSpeed:AddToggle("jumpEnabled", {
        Text = "Jump Power",
        Default = U.jumpEnabled or false,
        Callback = function(v)
            U.jumpEnabled = v
            if ClientCtx.UniversalMovement then
                if v then ClientCtx.UniversalMovement.applyJump()
                else ClientCtx.UniversalMovement.resetJump() end
            end
        end,
    })

    grpSpeed:AddSlider("jumpValue", {
        Text = "Jump Power",
        Default = U.jumpValue or 50,
        Min = 50, Max = 500, Rounding = 0,
        Callback = function(v)
            U.jumpValue = v
            if U.jumpEnabled and ClientCtx.UniversalMovement then
                ClientCtx.UniversalMovement.applyJump()
            end
        end,
    })

    grpSpeed:AddToggle("infJumpEnabled", {
        Text = "Infinite Jump",
        Default = U.infJumpEnabled or false,
        Callback = function(v) U.infJumpEnabled = v end,
    })

    local grpFly = tabMove:AddRightGroupbox("Fly & Noclip")

    grpFly:AddToggle("flyEnabled", {
        Text = "Fly",
        Default = U.flyEnabled or false,
        Callback = function(v)
            U.flyEnabled = v
            if ClientCtx.UniversalMovement then
                if v then ClientCtx.UniversalMovement.startFly()
                else ClientCtx.UniversalMovement.stopFly() end
            end
        end,
    })

    grpFly:AddSlider("flySpeed", {
        Text = "Fly Speed",
        Default = U.flySpeed or 50,
        Min = 10, Max = 300, Rounding = 0,
        Callback = function(v) U.flySpeed = v end,
    })

    grpFly:AddToggle("noclipEnabled", {
        Text = "Noclip",
        Default = U.noclipEnabled or false,
        Callback = function(v) U.noclipEnabled = v end,
    })

    grpFly:AddToggle("fullbrightEnabled", {
        Text = "Fullbright",
        Default = U.fullbrightEnabled or false,
        Callback = function(v)
            U.fullbrightEnabled = v
            if ClientCtx.UniversalMovement then
                if v then ClientCtx.UniversalMovement.applyFullbright()
                else ClientCtx.UniversalMovement.resetFullbright() end
            end
        end,
    })

    -- ==================================================================
    -- RIVALS TAB
    -- ==================================================================
    if TitanusGame:IsGame("rivals") and S.rivals then
        local R = S.rivals
        local tabAim = Window:AddTab({ Name = "Aimbot", Icon = "crosshair", Description = "Aim assist & hitbox" })
        local grpAim = tabAim:AddLeftGroupbox("Aimbot")

        grpAim:AddToggle("aimbotEnabled", {
            Text = "Enable Aimbot",
            Default = R.aimbotEnabled or false,
            Callback = function(v) R.aimbotEnabled = v end,
        })

        grpAim:AddDropdown("aimbotBone", {
            Text = "Target Bone",
            Default = R.aimbotBone or "Head",
            Values = { "Head", "HumanoidRootPart", "UpperTorso", "LowerTorso" },
            Callback = function(v) R.aimbotBone = v end,
        })

        grpAim:AddSlider("aimbotFOV", {
            Text = "Aim FOV",
            Default = R.aimbotFOV or 120,
            Min = 30, Max = 500, Rounding = 0,
            Callback = function(v) R.aimbotFOV = v end,
        })

        grpAim:AddSlider("aimbotSmoothing", {
            Text = "Smoothing (1=instant)",
            Default = R.aimbotSmoothing or 5,
            Min = 1, Max = 20, Rounding = 1,
            Callback = function(v) R.aimbotSmoothing = v end,
        })

        grpAim:AddToggle("aimbotTeamCheck", {
            Text = "Team Check",
            Default = R.aimbotTeamCheck ~= false,
            Callback = function(v) R.aimbotTeamCheck = v end,
        })

        local grpVisuals = tabAim:AddRightGroupbox("Visuals")

        grpVisuals:AddToggle("fovCircleEnabled", {
            Text = "Show FOV Circle",
            Default = R.fovCircleEnabled or false,
            Callback = function(v) R.fovCircleEnabled = v end,
        })

        grpVisuals:AddSlider("fovCircleRadius", {
            Text = "Circle Radius",
            Default = R.fovCircleRadius or 120,
            Min = 30, Max = 500, Rounding = 0,
            Callback = function(v) R.fovCircleRadius = v end,
        })

        grpVisuals:AddToggle("hitboxEnabled", {
            Text = "Hitbox Expand",
            Default = R.hitboxEnabled or false,
            Callback = function(v) R.hitboxEnabled = v end,
        })

        grpVisuals:AddSlider("hitboxSize", {
            Text = "Hitbox Size",
            Default = R.hitboxSize or 10,
            Min = 3, Max = 30, Rounding = 0,
            Callback = function(v) R.hitboxSize = v end,
        })
    end

    -- ==================================================================
    -- DEATH BALL TAB
    -- ==================================================================
    if TitanusGame:IsGame("deathball") and S.deathball then
        local DB = S.deathball
        local tabDB = Window:AddTab({ Name = "Death Ball", Icon = "target", Description = "Auto Parry, Ball ESP & Dodge" })
        local grpParry = tabDB:AddLeftGroupbox("Auto Parry")

        grpParry:AddToggle("autoParryEnabled", {
            Text = "Enable Auto Parry",
            Default = DB.autoParryEnabled or false,
            Callback = function(v) DB.autoParryEnabled = v end,
        })

        grpParry:AddSlider("autoParryDistance", {
            Text = "Parry Distance",
            Default = DB.autoParryDistance or 15,
            Min = 5, Max = 50, Rounding = 0,
            Callback = function(v) DB.autoParryDistance = v end,
        })

        grpParry:AddSlider("autoParryTiming", {
            Text = "Parry Timing (sec)",
            Default = DB.autoParryTiming or 0.2,
            Min = 0.05, Max = 1, Rounding = 2,
            Callback = function(v) DB.autoParryTiming = v end,
        })

        grpParry:AddToggle("autoDodgeEnabled", {
            Text = "Auto Dodge",
            Default = DB.autoDodgeEnabled or false,
            Callback = function(v) DB.autoDodgeEnabled = v end,
        })

        grpParry:AddSlider("autoDodgeDistance", {
            Text = "Dodge Distance",
            Default = DB.autoDodgeDistance or 20,
            Min = 5, Max = 50, Rounding = 0,
            Callback = function(v) DB.autoDodgeDistance = v end,
        })

        local grpBall = tabDB:AddRightGroupbox("Ball ESP")

        grpBall:AddToggle("ballESPEnabled", {
            Text = "Ball ESP",
            Default = DB.ballESPEnabled or false,
            Callback = function(v) DB.ballESPEnabled = v end,
        })

        grpBall:AddColorpicker("ballESPColor", {
            Title = "Ball Color",
            Default = DB.ballESPColor or Color3.fromRGB(255, 255, 0),
            Callback = function(v) DB.ballESPColor = v end,
        })
    end

    -- ==================================================================
    -- KNIFE DUELS TAB
    -- ==================================================================
    if TitanusGame:IsGame("knife_duels") and S.knife_duels then
        local KD = S.knife_duels
        local tabKD = Window:AddTab({ Name = "Knife Duels", Icon = "sword", Description = "Kill Aura, Throw & Hitbox" })
        local grpAura = tabKD:AddLeftGroupbox("Combat")

        grpAura:AddToggle("killAuraEnabled", {
            Text = "Kill Aura",
            Default = KD.killAuraEnabled or false,
            Callback = function(v) KD.killAuraEnabled = v end,
        })

        grpAura:AddSlider("killAuraRange", {
            Text = "Aura Range",
            Default = KD.killAuraRange or 15,
            Min = 5, Max = 50, Rounding = 0,
            Callback = function(v) KD.killAuraRange = v end,
        })

        grpAura:AddToggle("autoThrowEnabled", {
            Text = "Auto Throw",
            Default = KD.autoThrowEnabled or false,
            Callback = function(v) KD.autoThrowEnabled = v end,
        })

        grpAura:AddSlider("autoThrowRange", {
            Text = "Throw Range",
            Default = KD.autoThrowRange or 50,
            Min = 10, Max = 200, Rounding = 0,
            Callback = function(v) KD.autoThrowRange = v end,
        })

        grpAura:AddToggle("spinEnabled", {
            Text = "Spin",
            Default = KD.spinEnabled or false,
            Callback = function(v) KD.spinEnabled = v end,
        })

        grpAura:AddSlider("spinSpeed", {
            Text = "Spin Speed",
            Default = KD.spinSpeed or 10,
            Min = 1, Max = 50, Rounding = 0,
            Callback = function(v) KD.spinSpeed = v end,
        })

        local grpUtil = tabKD:AddRightGroupbox("Utility")

        grpUtil:AddToggle("hitboxEnabled", {
            Text = "Hitbox Expand",
            Default = KD.hitboxEnabled or false,
            Callback = function(v) KD.hitboxEnabled = v end,
        })

        grpUtil:AddSlider("hitboxSize", {
            Text = "Hitbox Size",
            Default = KD.hitboxSize or 8,
            Min = 3, Max = 25, Rounding = 0,
            Callback = function(v) KD.hitboxSize = v end,
        })

        grpUtil:AddToggle("knifeESPEnabled", {
            Text = "Knife ESP",
            Default = KD.knifeESPEnabled or false,
            Callback = function(v) KD.knifeESPEnabled = v end,
        })

        grpUtil:AddColorpicker("knifeESPColor", {
            Title = "Knife ESP Color",
            Default = KD.knifeESPColor or Color3.fromRGB(255, 165, 0),
            Callback = function(v) KD.knifeESPColor = v end,
        })

        grpUtil:AddToggle("autoCollectEnabled", {
            Text = "Auto Collect Knives",
            Default = KD.autoCollectEnabled or false,
            Callback = function(v) KD.autoCollectEnabled = v end,
        })

        grpUtil:AddSlider("autoCollectRange", {
            Text = "Collect Range",
            Default = KD.autoCollectRange or 100,
            Min = 10, Max = 500, Rounding = 0,
            Callback = function(v) KD.autoCollectRange = v end,
        })
    end

    -- ==================================================================
    -- SETTINGS TAB (always present)
    -- ==================================================================
    local tabSettings = Window:AddTab({ Name = "Settings", Icon = "settings", Description = "Interface, themes & saved profiles" })
    local grpSettings = tabSettings:AddLeftGroupbox("Settings")

    -- Theme Manager
    if ThemeManager and type(ThemeManager.BuiltInThemes) == "table" then
        ThemeManager.BuiltInThemes["Crimson Dark"] = {
            1,1,1,0, 0.055,0.055,0.063,1, 0.067,0.067,0.075,1, 0.075,0.075,0.09,1,
            0.09,0.09,0.11,1, 0.106,0.106,0.125,1, 0.835,0.141,0.141,1, 0.47,0.47,0.52,1,
            0.3,0.3,0.35,1,
        }
        ThemeManager.BuiltInThemes["Violet Haze"] = {
            1,1,1,0, 0.071,0.055,0.09,1, 0.082,0.063,0.102,1, 0.094,0.075,0.118,1,
            0.106,0.09,0.133,1, 0.125,0.106,0.153,1, 0.588,0.306,0.886,1, 0.49,0.45,0.55,1,
            0.33,0.29,0.38,1,
        }
        ThemeManager.BuiltInThemes["Ocean Deep"] = {
            1,1,1,0, 0.039,0.055,0.071,1, 0.047,0.063,0.082,1, 0.055,0.075,0.098,1,
            0.067,0.09,0.114,1, 0.082,0.106,0.133,1, 0.141,0.502,0.835,1, 0.42,0.47,0.52,1,
            0.27,0.31,0.35,1,
        }
        ThemeManager.BuiltInThemes["Emerald Shadow"] = {
            1,1,1,0, 0.039,0.063,0.047,1, 0.047,0.071,0.055,1, 0.055,0.082,0.063,1,
            0.067,0.098,0.078,1, 0.082,0.118,0.094,1, 0.141,0.78,0.345,1, 0.42,0.52,0.45,1,
            0.27,0.35,0.3,1,
        }
        ThemeManager.BuiltInThemes["Amber Forge"] = {
            1,1,1,0, 0.071,0.059,0.039,1, 0.082,0.067,0.047,1, 0.098,0.078,0.055,1,
            0.114,0.094,0.067,1, 0.133,0.11,0.082,1, 0.886,0.588,0.141,1, 0.52,0.49,0.42,1,
            0.35,0.33,0.27,1,
        }
        ThemeManager.BuiltInThemes["Sakura"] = {
            1,1,1,0, 0.075,0.055,0.067,1, 0.086,0.063,0.078,1, 0.098,0.075,0.09,1,
            0.114,0.09,0.106,1, 0.133,0.106,0.122,1, 0.914,0.42,0.608,1, 0.52,0.45,0.49,1,
            0.35,0.29,0.33,1,
        }
    end

    if ThemeManager then
        ThemeManager:SetLibrary(Library)
        ThemeManager:SetFolder("Titanus")
        ThemeManager:ApplyToTab(tabSettings)
    end
    if SaveManager then
        SaveManager:SetLibrary(Library)
        SaveManager:IgnoreThemeSettings()
        SaveManager:SetFolder("Titanus/" .. (TitanusGame.GameShortName or "Unknown"))
        SaveManager:BuildConfigSection(tabSettings)
        SaveManager:LoadAutoloadConfig()
    end

    notify("Titanus", ("%s %s ready. Press RightShift to toggle the menu."):format(gameName, editionBadge), 4)
    end, debug.traceback)
    if not okUI then
        _G.__ClientUIErr = tostring(errUI)
        warn("[Titanus UI Error] " .. tostring(errUI))
    end
end
end)() end
