local MCH = MonsterCofferHelper

local Settings = {}
MCH.Settings = Settings

Settings.PANEL_ID = "MonsterCofferHelper_Options"

function Settings.Initialize()
    local LAM = LibAddonMenu2
    if not LAM then return end

    Settings.panel = LAM:RegisterAddonPanel(Settings.PANEL_ID, {
        type        = "panel",
        name        = GetString(SI_MCH_TITLE),
        displayName = GetString(SI_MCH_TITLE),
        author      = "mawneer",
        version     = MCH.version,
        slashCommand = "/cofferconfig",
        registerForRefresh  = true,
        registerForDefaults = true,
    })

    LAM:RegisterOptionControls(Settings.PANEL_ID, Settings.Options())
end

-- Every option, in LibAddonMenu's format. GamepadSettings.lua reads the same
-- list, without the ones marked keyboardOnly, a field of ours LAM ignores.
function Settings.Options()
    local db, defaults = MCH.db, MCH.defaults

    return {
        { type = "header", name = GetString(SI_MCH_SET_DISPLAY) },
        {
            type = "checkbox",
            name = GetString(SI_MCH_SET_PANEL),
            tooltip = GetString(SI_MCH_SET_PANEL_TT),
            getFunc = function() return db.showPanel end,
            setFunc = function(value) db.showPanel = value end,
            default = defaults.showPanel,
        },
        {
            type = "checkbox",
            name = GetString(SI_MCH_SET_CHAT),
            tooltip = GetString(SI_MCH_SET_CHAT_TT),
            getFunc = function() return db.chatMessage end,
            setFunc = function(value) db.chatMessage = value end,
            default = defaults.chatMessage,
        },
        {
            type = "checkbox",
            name = GetString(SI_MCH_SET_TOOLTIPS),
            tooltip = GetString(SI_MCH_SET_TOOLTIPS_TT),
            getFunc = function() return db.tooltips end,
            setFunc = function(value) db.tooltips = value end,
            default = defaults.tooltips,
        },
        {
            type = "checkbox",
            name = GetString(SI_MCH_SET_CONFIRM),
            tooltip = GetString(SI_MCH_SET_CONFIRM_TT),
            getFunc = function() return db.confirmPurchases end,
            setFunc = function(value) db.confirmPurchases = value end,
            default = defaults.confirmPurchases,
        },
        {
            type = "checkbox",
            keyboardOnly = true,
            name = GetString(SI_MCH_SET_LOCK),
            getFunc = function() return db.lockPanel end,
            setFunc = function(value)
                db.lockPanel = value
                MCH.UI.SetLocked(value)
            end,
            default = defaults.lockPanel,
        },
        {
            type = "button",
            keyboardOnly = true,
            name = GetString(SI_MCH_SET_RESET_POS),
            func = function() MCH.UI.ResetPosition() end,
        },
        {
            type = "slider",
            name = GetString(SI_MCH_SET_MAXSETS),
            tooltip = GetString(SI_MCH_SET_MAXSETS_TT),
            min = 1, max = 15, step = 1,
            getFunc = function() return db.maxSetsListed end,
            setFunc = function(value)
                db.maxSetsListed = value
                MCH.UI.Refresh()
            end,
            default = defaults.maxSetsListed,
        },
    }
end

function Settings.Open()
    if IsInGamepadPreferredMode() then
        MCH.GamepadSettings.Show()
        return
    end

    if LibAddonMenu2 and Settings.panel then
        LibAddonMenu2:OpenToPanel(Settings.panel)
    end
end
