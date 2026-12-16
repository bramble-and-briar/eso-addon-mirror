-- Entry point: settings, slash command, events.

local NS = AlchemyTrainer
TrainerCore_Target = nil -- the core has bound its copy; nothing else may use the pointer

local ADDON_DEFAULTS = {
    usePotions = true,
    usePoisons = true,
    discovery = {},      -- measured XP per trait learned, without bonuses: { xp, n }
}
local ADDON_SPECS = {
    usePotions = { type = "boolean", help = "plan with potion solvents (waters)" },
    usePoisons = { type = "boolean", help = "plan with poison solvents (oils)" },
}

NS.extraCommands = {}

-- This addon's own group in the settings panel (core/Panel.lua places it before "Advanced").
NS.panelExtras = {
    { type = "header", name = "Solvents" },
    { type = "checkbox", name = "Use potion solvents (waters)",
      getFunc = function() return NS.settings.usePotions end, setFunc = function(v) NS.settings.usePotions = v end,
      default = ADDON_DEFAULTS.usePotions },
    { type = "checkbox", name = "Use poison solvents (oils)",
      getFunc = function() return NS.settings.usePoisons end, setFunc = function(v) NS.settings.usePoisons = v end,
      default = ADDON_DEFAULTS.usePoisons },
}

local function onLoaded(_, name)
    if name ~= NS.name then return end
    EVENT_MANAGER:UnregisterForEvent(NS.name, EVENT_ADD_ON_LOADED)
    NS.SettingsCore.Init(NS.savedVariables, ADDON_DEFAULTS, ADDON_SPECS)
    -- Older saves: a discovery planner (setting "discover") and XP per trait stored as a share of
    -- the solvent's XP ("ratio"), which turned out wrong: the bonus is flat per trait.
    NS.settings.discover = nil
    if NS.settings.discovery.ratio then NS.settings.discovery = {} end
    NS.Commands.Init()
    NS.Runner.Init()
    NS.Game.Init()
end

EVENT_MANAGER:RegisterForEvent(NS.name, EVENT_ADD_ON_LOADED, onLoaded)
