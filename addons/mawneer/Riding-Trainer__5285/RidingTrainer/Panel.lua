-- Settings > Addons > Riding Trainer.

local NS = RidingTrainer
NS.Panel = {}
local Panel = NS.Panel
local Logic = NS.Logic

NS.DEFAULTS = {
    order = "carry-speed-stamina",
    bankGold = "all",
    loginAlert = true,
    banner = true,
    bannerHideInCombat = false,
    bannerX = 50, -- percent, from the left
    bannerY = 0,  -- percent, from the top
    characters = {}, -- [server][character id] = { stats, readyAt }
}

-- One place of the skill order; the third skill is the one left. Two settings and not a list of
-- orders: a dropdown shows about 20 characters (a third of the panel, fixed by LibAddonMenu).
local function orderSetting(position, key)
    local names = {}
    for i, skill in ipairs(Logic.SKILLS) do names[i] = NS.Game.SkillName(skill) end
    return { type = "dropdown", name = NS.Say(key), tooltip = NS.Say(key .. "Tip"),
        choices = names, choicesValues = Logic.SKILLS,
        getFunc = function() return Logic.At(NS.settings.order, position) end,
        setFunc = function(v)
            NS.settings.order = Logic.Place(NS.settings.order, position, v)
            NS.Game.Refresh()
        end,
        default = Logic.At(NS.DEFAULTS.order, position) }
end

-- A setting of the banner, applied at once.
local function bannerSetting(key, text, control)
    control.name, control.tooltip = NS.Say(text), NS.Say(text .. "Tip")
    control.getFunc = function() return NS.settings[key] end
    control.setFunc = function(v) NS.settings[key] = v NS.Banner.Refresh() end
    control.default = NS.DEFAULTS[key]
    if key ~= "banner" then control.disabled = function() return not NS.settings.banner end end
    return control
end

function Panel.Controls()
    return {
        orderSetting(1, "setFirst"),
        orderSetting(2, "setSecond"),
        { type = "dropdown", name = NS.Say("setGold"), tooltip = NS.Say("setGoldTip"),
          choices = { NS.Say("setGoldAll"), NS.Say("setGoldOne"), NS.Say("setGoldNone") },
          choicesValues = { "all", "one", "none" },
          getFunc = function() return NS.settings.bankGold end,
          setFunc = function(v) NS.settings.bankGold = v end,
          default = NS.DEFAULTS.bankGold },
        { type = "checkbox", name = NS.Say("setAlert"), tooltip = NS.Say("setAlertTip"),
          getFunc = function() return NS.settings.loginAlert end,
          setFunc = function(v) NS.settings.loginAlert = v end,
          default = NS.DEFAULTS.loginAlert },
        bannerSetting("banner", "setBanner", { type = "checkbox" }),
        bannerSetting("bannerHideInCombat", "setCombat", { type = "checkbox" }),
        bannerSetting("bannerX", "setX", { type = "slider", min = 0, max = 100, step = 1 }),
        bannerSetting("bannerY", "setY", { type = "slider", min = 0, max = 100, step = 1 }),
    }
end

function Panel.Init()
    local panelName = NS.name .. "Panel"
    local panel = LibAddonMenu2:RegisterAddonPanel(panelName, {
        type = "panel", name = NS.title, displayName = NS.title, author = "mawneer",
        registerForRefresh = true, registerForDefaults = true,
    })
    LibAddonMenu2:RegisterOptionControls(panelName, Panel.Controls())
    local function preview(on)
        return function(which) if which == panel then NS.Banner.SetPreview(on) end end
    end
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", preview(true))
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", preview(false))
end
