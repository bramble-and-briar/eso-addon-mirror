local ME = AllinOne
local AutoConsume = ME.AutoConsume
local AC = AutoConsume
local Shared = AutoConsume.share

--------------------------------------------------
-- SETTINGS
--------------------------------------------------

function AC:ScanBagAndReload()
    Shared.ScanBag()
    Shared.pending.foodID   = AC.savedVariables.foodID
    Shared.pending.xpItemID = AC.savedVariables.xpItemID
    Shared.pending.apItemID = AC.savedVariables.apItemID
    AC.savedVariables.bagScanned = true
    zo_callLater(function()
        ReloadUI()
    end, 500)
end

function AC:SubmenuOption()
    local options = {

        {
            type    = "toggle",
            name    = "Character Settings",
            tooltip = ME.CHARACTER_SETTINGS_TIP,
            getFunc = function() return AC:UsesCharacterSettings() end,
            setFunc = function(val) AC:SetUseCharacterSettings(val) end,
        },

        {
            type    = "submenu",
            name    = "Food/Drink",
            icon    = Shared.ICON_GENERIC,
            tooltip = function() return AC:LayoutTip() end,
            options = {
                {
                    type    = "toggle",
                    name    = "Auto Consume",
                    default = Shared.DEFAULTS.autoFood,
                    getFunc = function() return AC.savedVariables.autoFood end,
                    setFunc = function(val)
                        AC.savedVariables.autoFood = val
                        if val then AC:ForceCheckFood() end
                    end,
                },
                {
                    type    = "slider",
                    name    = "Minutes Left",
                    min     = 1,
                    max     = 30,
                    step    = 1,
                    default = Shared.DEFAULTS.foodMinutes,
                    tooltip = AllinOne:DefaultTip(Shared.DEFAULTS.foodMinutes),
                    getFunc = function() return AC.savedVariables.foodMinutes end,
                    setFunc = function(val)
                        AC.savedVariables.foodMinutes = val
                        EVENT_MANAGER:UnregisterForUpdate("AllinOne_AutoConsumeFoodMinsChanged")
                        EVENT_MANAGER:RegisterForUpdate("AllinOne_AutoConsumeFoodMinsChanged", 1000, function()
                            EVENT_MANAGER:UnregisterForUpdate("AllinOne_AutoConsumeFoodMinsChanged")
                            AC:CheckFood()
                        end)
                    end,
                },
                {
                    type    = "dropdown",
                    name    = "Food/Drink",
                    tooltip = "Don't see your item?\n\nPress " .. ME:TipName("Scan Bag") .. " first.",
                    choices = Shared.BuildChoices(Shared.cachedFoodChoices, Shared.cachedFoodVals),
                    default = 0,
                    getFunc = function() return Shared.pending.foodID or 0 end,
                    setFunc = function(val)
                        Shared.pending.foodID = (val == 0) and nil or val
                    end,
                },
                {
                    type       = "button",
                    name       = "|c00FF00Confirm|r",
                    buttonText = "Confirm",
                    func       = function()
                        AC.savedVariables.foodID = Shared.pending.foodID
                        Shared.Notify("Food/Drink set to " .. Shared.GetItemNameByID(Shared.pending.foodID) .. ".")
                        AC:ForceCheckFood()
                    end,
                },
                {
                    type       = "button",
                    name       = "|cFF8800Scan Bag|r",
                    buttonText = "Scan Bag",
                    tooltip    = "Checks your bag for items you can pick.\n\n" .. ME:TipWarn("This reloads your UI."),
                    func    = function() AC:ScanBagAndReload() end,
                },
            },
        },

        {
            type    = "submenu",
            name    = "|cE6C800XP Bonus|r",
            icon    = Shared.ICON_GENERIC,
            tooltip = function() return AC:LayoutTip() end,
            options = {
                {
                    type    = "toggle",
                    name    = "Auto Use",
                    default = Shared.DEFAULTS.autoXP,
                    getFunc = function() return AC.savedVariables.autoXP end,
                    setFunc = function(val)
                        AC.savedVariables.autoXP = val
                        if val then AC:CheckXP() end
                    end,
                },
                {
                    type    = "dropdown",
                    name    = "XP Item",
                    tooltip = "Don't see your item?\n\nPress " .. ME:TipName("Scan Bag") .. " first.",
                    choices = Shared.BuildChoices(Shared.cachedXPChoices, Shared.cachedXPVals),
                    default = 0,
                    getFunc = function() return Shared.pending.xpItemID or 0 end,
                    setFunc = function(val)
                        Shared.pending.xpItemID = (val == 0) and nil or val
                    end,
                },
                {
                    type       = "button",
                    name       = "|c00FF00Confirm|r",
                    buttonText = "Confirm",
                    func       = function()
                        AC.savedVariables.xpItemID = Shared.pending.xpItemID
                        Shared.Notify("XP Item set to " .. Shared.GetItemNameByID(Shared.pending.xpItemID) .. ".")
                        AC:CheckXP()
                    end,
                },
                {
                    type       = "button",
                    name       = "|cFF8800Scan Bag|r",
                    buttonText = "Scan Bag",
                    tooltip    = "Checks your bag for items you can pick.\n\n" .. ME:TipWarn("This reloads your UI."),
                    func    = function() AC:ScanBagAndReload() end,
                },
            },
        },

        {
            type    = "submenu",
            name    = "|c00FF00AP Bonus|r",
            icon    = Shared.ICON_GENERIC,
            tooltip = function() return AC:LayoutTip() end,
            options = {
                {
                    type    = "toggle",
                    name    = "Auto Use",
                    default = Shared.DEFAULTS.autoAP,
                    getFunc = function() return AC.savedVariables.autoAP end,
                    setFunc = function(val)
                        AC.savedVariables.autoAP = val
                        if val then AC:CheckAP() end
                    end,
                },
                {
                    type    = "dropdown",
                    name    = "AP Item",
                    tooltip = "Don't see your item?\n\nPress " .. ME:TipName("Scan Bag") .. " first.",
                    choices = Shared.BuildChoices(Shared.cachedAPChoices, Shared.cachedAPVals),
                    default = 0,
                    getFunc = function() return Shared.pending.apItemID or 0 end,
                    setFunc = function(val)
                        Shared.pending.apItemID = (val == 0) and nil or val
                    end,
                },
                {
                    type       = "button",
                    name       = "|c00FF00Confirm|r",
                    buttonText = "Confirm",
                    func       = function()
                        AC.savedVariables.apItemID = Shared.pending.apItemID
                        Shared.Notify("AP Item set to " .. Shared.GetItemNameByID(Shared.pending.apItemID) .. ".")
                        AC:CheckAP()
                    end,
                },
                {
                    type       = "button",
                    name       = "|cFF8800Scan Bag|r",
                    buttonText = "Scan Bag",
                    tooltip    = "Checks your bag for items you can pick.\n\n" .. ME:TipWarn("This reloads your UI."),
                    func    = function() AC:ScanBagAndReload() end,
                },
            },
        },

        {
            type    = "submenu",
            name    = "Buff Icons",
            icon    = Shared.ICON_GENERIC,
            tooltip = function() return AC:LayoutTip() end,
            options = {
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.DEFAULTS.hudEnabled,
                    getFunc = function() return AC.savedVariables.hudEnabled end,
                    setFunc = function(val)
                        AC.savedVariables.hudEnabled = val
                        if not val then AC:EndPreview() end
                        if Shared.AC_HUD.updateScenes then
                            Shared.AC_HUD.updateScenes()
                        elseif Shared.AC_HUD.panel then
                            Shared.AC_HUD.panel:SetHidden(not val)
                        end
                        AC:HUDRefresh()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Preview",
                    tooltip  = AllinOne:PreviewTip("your buff icons"),
                    disabled = function() return not AC.savedVariables.hudEnabled end,
                    getFunc  = function() return AC.previewing == true end,
                    setFunc  = function(val)
                        if val then AC:StartPreview() else AC:EndPreview() end
                    end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = AllinOne:MoveTip(),
                    disabled   = function() return not AC.savedVariables.hudEnabled end,
                    func       = function() AC:StartMove() end,
                },
                {
                    type    = "dropdown",
                    name    = "Layout",
                    choices = { "Vertical", "Horizontal" },
                    default = "Vertical",
                    getFunc = function() return AC.savedVariables.hudHorizontal and "Horizontal" or "Vertical" end,
                    setFunc = function(val)
                        AC.savedVariables.hudHorizontal = (val == "Horizontal")
                        AC:HUDRefresh()
                    end,
                },
            },
        },

    }

    return {
        type    = "submenu",
        name    = "AutoConsume",
        tooltip = function()
            return "Uses these for you:\n" .. ME:Bullets({ "Food and drinks", "XP boosts", "AP boosts" })
                .. "\n\n" .. Shared.OLD_ADDON_TIP .. "\n\n" .. AC:LayoutTip()
        end,
        options = options,
    }
end

ME:RegisterFeature(AC)
