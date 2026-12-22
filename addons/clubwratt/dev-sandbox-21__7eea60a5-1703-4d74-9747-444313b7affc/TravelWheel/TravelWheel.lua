-- TravelWheel.lua: Root namespace
TravelWheel = {
    name = "TravelWheel",
    title = "Travel Wheel",
    version = "0.19.0",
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

-- ---------------------------------------------------------------- test build only
-- The queue accept's log for the test listing. Taken out, with every call of
-- Log and Screen and TravelWheelReadyCheckLog.lua, before a public release.

---Buffer a line in LibConsoleLogger when it is installed, never chat, with
---the game's clock in front; a logger that fails changes nothing else.
---@param message string
function TravelWheel.Log(message)
    pcall(function()
        local lib = rawget(_G, "LibConsoleLogger")
        if lib then
            lib:For(TravelWheel.name):Buffer(string.format("t=%.1f %s", GetFrameTimeMilliseconds() / 1000, message))
        end
    end)
end

---The screen as the queue accept meets it, as words for the log: the scene,
---whether a menu is up, the guild trader's lock for a search, how many times
---the button strip is set aside, and the game's ready-check dialog.
---@return string
function TravelWheel.Screen()
    local ok, text = pcall(function()
        local scene = SCENE_MANAGER:GetCurrentScene()
        local trader = rawget(_G, "TRADING_HOUSE_GAMEPAD")
        local strip = rawget(_G, "KEYBIND_STRIP")
        return string.format(" | scene=%s menu=%s trader locked=%s strip set aside=%s game dialog up=%s any dialog=%s",
            scene and scene:GetName() or "none",
            tostring(SCENE_MANAGER:IsInUIMode()),
            trader and tostring(trader.lockedForInput == true) or "n/a",
            strip and strip.keybindStateStack and tostring(#strip.keybindStateStack) or "n/a",
            tostring(ZO_Dialogs_IsShowing("PTP_TIMED_RESPONSE_PROMPT")),
            tostring(ZO_Dialogs_IsShowingDialog()))
    end)
    return ok and text or (" | screen not read: " .. tostring(text))
end
