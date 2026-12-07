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

local function ItemPage(spec)
    local options = {
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = Shared.DEFAULTS[spec.autoKey],
            tooltip = spec.enabled,
            getFunc = function() return AC.savedVariables[spec.autoKey] end,
            setFunc = function(val)
                AC.savedVariables[spec.autoKey] = val
                if val then spec.onEnable() end
            end,
        },
    }
    if spec.extra then options[#options + 1] = spec.extra end
    options[#options + 1] = {
        type    = "dropdown",
        name    = "Item",
        tooltip = spec.itemTip .. "\n\nDon't see yours? Press " .. ME:TipName("Scan Bag") .. " first.",
        choices = spec.choices(),
        default = 0,
        getFunc = function() return AC.savedVariables[spec.itemKey] or 0 end,
        setFunc = function(val)
            local id = (val ~= 0) and val or nil
            if AC.savedVariables[spec.itemKey] == id then return end
            AC.savedVariables[spec.itemKey] = id
            Shared.pending[spec.pendKey] = id
            Shared.Notify(spec.chatName .. " set to " .. Shared.GetItemNameByID(id) .. ".")
            spec.check()
        end,
    }
    options[#options + 1] = {
        type       = "button",
        name       = "Scan Bag",
        buttonText = "Scan Bag",
        tooltip    = "Checks your bag for items you can pick.\n\n" .. ME:TipWarn("This reloads your UI."),
        func       = function() AC:ScanBagAndReload() end,
    }
    return {
        type    = "submenu",
        name    = spec.name,
        icon    = Shared.ICON_GENERIC,
        tooltip = function() return spec.about .. "\n\n" .. AC:LayoutTip() end,
        options = options,
    }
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

        ItemPage({
            name      = "Food and Drink",
            about     = "Eats or drinks for you so your food buff never runs out.",
            enabled   = "Eats or drinks your pick when your food buff has your " .. ME:TipName("Minutes Left") .. " or less.",
            autoKey   = "autoFood",
            itemKey   = "foodID",
            pendKey   = "foodID",
            choices   = function() return Shared.BuildChoices(Shared.cachedFoodChoices, Shared.cachedFoodVals) end,
            itemTip   = "The food or drink it uses.",
            chatName  = "Food and Drink",
            check     = function() AC:ForceCheckFood() end,
            onEnable  = function() AC:ForceCheckFood() end,
            extra     = {
                type    = "slider",
                name    = "Minutes Left",
                min     = 1,
                max     = 30,
                step    = 1,
                default = Shared.DEFAULTS.foodMinutes,
                tooltip = "Eats or drinks when your food buff has this many minutes or less left.\n\n" .. AllinOne:DefaultTip(Shared.DEFAULTS.foodMinutes),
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
        }),

        ItemPage({
            name      = "XP Boost",
            about     = "Uses your XP boost for you whenever you don't have one on.",
            enabled   = "Uses your pick whenever you don't have an XP boost on.",
            autoKey   = "autoXP",
            itemKey   = "xpItemID",
            pendKey   = "xpItemID",
            choices   = function() return Shared.BuildChoices(Shared.cachedXPChoices, Shared.cachedXPVals) end,
            itemTip   = "The XP boost it uses.",
            chatName  = "XP Boost",
            check     = function() AC:CheckXP() end,
            onEnable  = function() AC:CheckXP() end,
        }),

        ItemPage({
            name      = "AP Boost",
            about     = "Uses your AP boost for you whenever you don't have one on.",
            enabled   = "Uses your pick whenever you don't have an AP boost on.",
            autoKey   = "autoAP",
            itemKey   = "apItemID",
            pendKey   = "apItemID",
            choices   = function() return Shared.BuildChoices(Shared.cachedAPChoices, Shared.cachedAPVals) end,
            itemTip   = "The AP boost it uses.",
            chatName  = "AP Boost",
            check     = function() AC:CheckAP() end,
            onEnable  = function() AC:CheckAP() end,
        }),

        {
            type    = "submenu",
            name    = "Buff Icons",
            icon    = Shared.ICON_GENERIC,
            tooltip = function() return "Shows your food, XP and AP buffs on screen, with timers.\n\n" .. AC:LayoutTip() end,
            options = {
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.DEFAULTS.hudEnabled,
                    tooltip = "Shows your food, XP and AP buffs on screen, with timers.",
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
                    tooltip = "How your icons line up:\n" .. ME:Bullets({
                        "Vertical: stacked in a column",
                        "Horizontal: side by side in a row",
                    }),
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
