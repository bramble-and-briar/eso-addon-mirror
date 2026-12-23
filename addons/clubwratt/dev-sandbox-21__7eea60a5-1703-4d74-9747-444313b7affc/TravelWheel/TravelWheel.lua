-- TravelWheel.lua: Root namespace
TravelWheel = {
    name = "TravelWheel",
    title = "Travel Wheel",
    version = "0.20.0",
    savedVarsName = "TravelWheelSavedVars",
    savedVarsVersion = 1,
    ---@type TravelWheelState
    state = nil,
}

---Tell the player on screen.
---@param message string
function TravelWheel.Alert(message)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, TravelWheel.title .. ": " .. message)
end
