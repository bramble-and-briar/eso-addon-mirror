-- ZenMode.lua: Root namespace
ZenMode = {
    name = "ZenMode",
    title = "Zen Mode",
    version = "0.4.0",
    savedVarsName = "ZenModeSavedVars",
    savedVarsVersion = 1,
    ---@type ZenModeState
    state = nil,
}

---Buffer a line in LibConsoleLogger when it is installed and enabled; no-op
---otherwise. Every caller is a change of state (the UI hid, the UI came
---back, a setting changed), never a frame, so the lines stay in a shipping build.
---@param message string
function ZenMode.Log(message)
    local lib = _G["LibConsoleLogger"]
    if lib then
        lib:For(ZenMode.name):Buffer(message)
    end
end

---Tell the player on screen, and keep the same line in the log.
---@param message string
function ZenMode.Alert(message)
    ZenMode.Log("alert: " .. message)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, ZenMode.title .. ": " .. message)
end
