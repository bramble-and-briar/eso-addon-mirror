-- ZenMode.lua: Root namespace
ZenMode = {
    name = "ZenMode",
    title = "Zen Mode",
    version = "0.4.3",
    savedVarsName = "ZenModeSavedVars",
    savedVarsVersion = 1,
    ---@type ZenModeState
    state = nil,
}

---Tell the player on screen.
---@param message string
function ZenMode.Alert(message)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, ZenMode.title .. ": " .. message)
end
