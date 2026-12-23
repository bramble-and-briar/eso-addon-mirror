local ME = AllinOne
local AutoConsume = ME.AutoConsume
local AC = AutoConsume
local Shared = AutoConsume.share

--------------------------------------------------
-- Settings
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
            tooltip = function() return spec.enabled() .. "\n\n" .. ME:DefaultTip("No") end,
            getFunc = function() return AC.savedVariables[spec.autoKey] end,
            setFunc = function(val)
                AC.savedVariables[spec.autoKey] = val
                AC:UpdateListening()
                if val then spec.onEnable() end
            end,
        },
    }
    if spec.extra then options[#options + 1] = spec.extra end
    options[#options + 1] = {
        type    = "dropdown",
        name    = "Item",
        tooltip = spec.itemTip .. "\n\nDon't see yours? Use " .. ME:TipName("Scan Bag") .. " first.\n\n" .. ME:DefaultTip("None"),
        choices = spec.choices(),
        default = 0,
        getFunc = function() return AC.savedVariables[spec.itemKey] or 0 end,
        setFunc = function(val)
            local id = (val ~= 0) and val or nil
            if AC.savedVariables[spec.itemKey] == id then return end
            AC.savedVariables[spec.itemKey] = id
            Shared.pending[spec.pendKey] = id
            Shared.Notify("Now using " .. Shared.GetItemChatTextByID(id) .. " for " .. spec.chatName .. ".")
            spec.check()
        end,
    }
    options[#options + 1] = {
        type       = "button",
        name       = "Scan Bag",
        buttonText = "Scan Bag",
        tooltip    = "Checks your bag for items you can pick in " .. ME:TipName("Item") .. ".\n\n" .. ME:TipWarn("This reloads your UI, a short loading screen."),
        func       = function() AC:ScanBagAndReload() end,
    }
    return {
        type    = "submenu",
        name    = spec.name,
        icon    = Shared.ICON_GENERIC,
        tooltip = function() return spec.about() .. "\n\n" .. AC:LayoutTip() end,
        options = options,
    }
end

function AC:SubmenuOption()
    local options = {

        {
            type    = "toggle",
            name    = "Character Settings",
            tooltip = ME.CHARACTER_SETTINGS_TIP .. "\n\n" .. ME:DefaultTip("Off"),
            getFunc = function() return AC:UsesCharacterSettings() end,
            setFunc = function(val) AC:SetUseCharacterSettings(val) end,
        },

        ItemPage({
            name      = "Food and Drink",
            about     = function() return "Eats or drinks for you so your " .. ME:GameIcon("food") .. "food buff never runs out." end,
            enabled   = function() return "Eats or drinks your pick when your food buff has your " .. ME:TipName("Minutes Left") .. " or less." end,
            autoKey   = "autoFood",
            itemKey   = "foodID",
            pendKey   = "foodID",
            choices   = function() Shared.EnsureBag() return Shared.BuildChoices(Shared.cachedFoodChoices, Shared.cachedFoodVals) end,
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
            about     = function() return "Uses your " .. ME:GameIcon("xp") .. "XP boost for you whenever you don't have one on." end,
            enabled   = function() return "Uses your pick whenever you don't have an XP boost on." end,
            autoKey   = "autoXP",
            itemKey   = "xpItemID",
            pendKey   = "xpItemID",
            choices   = function() Shared.EnsureBag() return Shared.BuildChoices(Shared.cachedXPChoices, Shared.cachedXPVals) end,
            itemTip   = "The XP boost it uses.",
            chatName  = "XP Boost",
            check     = function() AC:CheckXP() end,
            onEnable  = function() AC:CheckXP() end,
        }),

        ItemPage({
            name      = "AP Boost",
            about     = function() return "Uses your " .. ME:GameIcon("ap") .. "AP boost for you whenever you don't have one on." end,
            enabled   = function() return "Uses your pick whenever you don't have an AP boost on." end,
            autoKey   = "autoAP",
            itemKey   = "apItemID",
            pendKey   = "apItemID",
            choices   = function() Shared.EnsureBag() return Shared.BuildChoices(Shared.cachedAPChoices, Shared.cachedAPVals) end,
            itemTip   = "The AP boost it uses.",
            chatName  = "AP Boost",
            check     = function() AC:CheckAP() end,
            onEnable  = function() AC:CheckAP() end,
        }),

    }

    return {
        type    = "submenu",
        name    = "AutoConsume",
        tooltip = function()
            return "Uses these for you so they never run out:\n" .. ME:Bullets({ ME:GameIcon("food") .. "Food and drinks", ME:GameIcon("xp") .. "XP boosts", ME:GameIcon("ap") .. "AP boosts" })
                .. "\n\n" .. Shared.OLD_ADDON_TIP .. "\n\n" .. AC:LayoutTip()
        end,
        options = options,
    }
end

ME:RegisterFeature(AC)
