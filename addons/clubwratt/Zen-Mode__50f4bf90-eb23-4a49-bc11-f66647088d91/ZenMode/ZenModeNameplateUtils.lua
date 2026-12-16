-- ZenModeNameplateUtils.lua: Pure rules for the nameplates while the UI is hidden.

local ZenModeNameplateUtils = {}

---What the three settings should be while the UI is hidden: each stays as the player has it unless its row on
---the settings page says to hide it. Group markers go with the health bars, as in the game's own Screenshot Mode.
---@param own ZenModeNameplates The player's own settings
---@param settings ZenModeSavedVars
---@return boolean nameplates
---@return boolean healthBars
---@return boolean groupIndicators
function ZenModeNameplateUtils.WhileHidden(own, settings)
    return own.nameplates and not settings.hideNameplates,
        own.healthBars and not settings.hideHealthBars,
        own.groupIndicators and not settings.hideHealthBars
end

---@param nameplates boolean
---@param healthBars boolean
---@param groupIndicators boolean
---@return string
function ZenModeNameplateUtils.Describe(nameplates, healthBars, groupIndicators)
    return string.format("nameplates %s, health bars %s, group markers %s",
        nameplates and "on" or "off", healthBars and "on" or "off", groupIndicators and "on" or "off")
end

ZenMode.NameplateUtils = ZenModeNameplateUtils
