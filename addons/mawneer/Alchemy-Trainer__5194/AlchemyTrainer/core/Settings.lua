-- Settings shared by both addons, stored account-wide, plus the XP sample store.

local NS = TrainerCore_Target
NS.SettingsCore = NS.SettingsCore or {}
local S = NS.SettingsCore
local Core = NS.Core

S.DEFAULTS = {
    spendPoints = true,      -- start spends skill points at breakpoints; false: it stops for you to
    autoStart = false,       -- start levelling as soon as the station opens
    ownedValue = 1,          -- 0..1: owned items valued at this share of market price
    batchSize = 50,          -- most iterations per craft call
    minFreeSlots = 3,        -- stop when the backpack has fewer free slots
    maxUnitPrice = 500,      -- never plan with an ingredient more expensive than this per unit
    priceOrder = "ttc",      -- price source tried first: "ttc" (TTC, ATT, MM) or "mm" (MM, ATT, TTC)
    priceOverrides = {},
    xp = {},                 -- XpModel store
}

S.SPECS = {
    spendPoints = { type = "boolean", help = "start spends skill points at breakpoints (false: it stops so you spend them)" },
    autoStart = { type = "boolean", help = "start levelling when the station opens" },
    ownedValue = { type = "number", min = 0, max = 1, help = "value of items you own as a share of market price (0 = free, use them first)" },
    batchSize = { type = "number", min = 1, max = 1000, help = "most crafts per batch" },
    minFreeSlots = { type = "number", min = 1, max = 50, help = "stop crafting below this many free bag slots" },
    maxUnitPrice = { type = "number", min = 0, max = 1000000, help = "never use an ingredient more expensive than this per unit (gold)" },
    priceOrder = { type = "choice", choices = { "ttc", "mm" }, help = "prices tried first from: ttc (then ATT, then MM) or mm (then ATT, then TTC)" },
}

-- addonDefaults / addonSpecs extend the shared ones.
function S.Init(savedVariablesName, addonDefaults, addonSpecs)
    local defaults = {}
    for k, v in pairs(S.DEFAULTS) do defaults[k] = v end
    for k, v in pairs(addonDefaults or {}) do defaults[k] = v end
    NS.settings = ZO_SavedVars:NewAccountWide(savedVariablesName, 1, nil, defaults)
    -- Older saves: spendPoints was "auto" | "confirm" | "never"; debug existed.
    if type(NS.settings.spendPoints) == "string" then NS.settings.spendPoints = (NS.settings.spendPoints == "auto") end
    NS.settings.debug = nil
    -- Older saves: the cap was 2,000g by default, which blocked no reagent; lowered once to 500g.
    if not NS.settings.capLowered then
        if NS.settings.maxUnitPrice == 2000 then NS.settings.maxUnitPrice = 500 end
        NS.settings.capLowered = true
    end
    Core.ApplyDefaults(NS.settings, defaults)

    NS.settingSpecs = {}
    for k, v in pairs(S.SPECS) do NS.settingSpecs[k] = v end
    for k, v in pairs(addonSpecs or {}) do NS.settingSpecs[k] = v end

    NS.xpModel = NS.XpModel.New(NS.settings.xp, NS.XP_DEFAULTS, NS.Bonus.Multiplier)
    if NS.Panel then NS.Panel.Init() end -- the settings panel, when LibAddonMenu is installed
end
