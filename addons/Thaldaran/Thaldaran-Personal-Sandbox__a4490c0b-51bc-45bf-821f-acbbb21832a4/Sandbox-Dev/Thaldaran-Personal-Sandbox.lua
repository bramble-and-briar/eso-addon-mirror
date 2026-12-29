ThaldaranPersonalSandbox = {}
ThaldaranPersonalSandbox.name = "ThaldaranPersonalSandbox"

local function UpdateClock()
    time = os.date("%a - %d %m %Y - %H:%M:%S")
    DatumUhrzeitLabel:SetText(time)
    zo_callLater(function() UpdateClock() end, 1000)
end

local function HideClock()
    DatumUhrzeitLabel:SetHidden(true)
end

local function ShowClock()
    DatumUhrzeitLabel:SetHidden(false)
end

SLASH_COMMANDS["/HideClock"] = HideClock
SLASH_COMMANDS["/ShowClock"] = ShowClock

function ThaldaranPersonalSandbox_OnLoad()
    UpdateClock()
end

if EVENT_MANAGER == nil then
    error("TEST: EVENT_MANAGER ist NIL")
elseif EVENT_ADD_ON_LOADED == nil then
    error("TEST: EVENT_ADD_ON_LOADED ist NIL")
elseif ThaldaranPersonalSandbox_OnLoad == nil then
    error("TEST: ThaldaranPersonalSandbox_OnLoad ist NIL")
else
    --EVENT_MANAGER:RegisterForEvent(ThaldaranPersonalSandbox.name, EVENT_ADD_ON_LOADED, ThaldaranPersonalSandbox.OnAddOnLoaded)
    EVENT_MANAGER:RegisterForEvent(ThaldaranPersonalSandbox.name, EVENT_ADD_ON_LOADED, ThaldaranPersonalSandbox_OnLoad)
end