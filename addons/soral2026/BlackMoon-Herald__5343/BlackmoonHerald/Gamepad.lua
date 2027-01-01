-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Keyboard mode or gamepad mode: which one the game is in, and what has to be put right when it
-- changes. The game gives most of its pieces another look and place at that moment.
local HUD = BlackmoonHerald
local EM = EVENT_MANAGER

function HUD.IsPad() return IsInGamepadPreferredMode() and true or false end

-- Hints are written for the mouse. With a controller one selects.
function HUD.Words(text)
    if not HUD.IsPad() then return text end
    return (text:gsub("Click ", "Select "):gsub("click ", "select "))
end

-- In gamepad mode the game can still show the keyboard's chat: that is a setting of its own.
function HUD.KeyboardChat()
    if ZO_ChatSystem_ShouldUseKeyboardChatSystem then return ZO_ChatSystem_ShouldUseKeyboardChatSystem() end
    return not HUD.IsPad()
end

-- what(isPad) runs twice after each change: right after the game's own pieces changed, and again
-- when everything has its final size.
local handlers = {}
function HUD.OnSwitch(name, what) handlers[#handlers + 1] = { name, what } end

local function Tell()
    local pad = HUD.IsPad()
    for _, entry in ipairs(handlers) do
        local ok, message = pcall(entry[2], pad)
        if not ok and HUD.sv then
            HUD.sv.padErrors = HUD.sv.padErrors or {}
            HUD.sv.padErrors[entry[1]] = tostring(message):sub(1, 1000)
        end
    end
end
HUD.TellSwitch = Tell

EM:RegisterForEvent("BlackmoonHeraldGamepad", EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
    zo_callLater(Tell, 50)
    zo_callLater(Tell, 450)
end)
