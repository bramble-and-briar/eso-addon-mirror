--[[
  Start-up, commands and the two loops: every frame while there is something to draw,
  ten times a second for the rest.
]]
local TB = TauntBars
local NS = "TauntBars"
local running = false

-- an error stops the addon with one message instead of one error window per frame
local function Guard(fn)
    return function(...)
        if TB.broken then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            TB.broken = true
            TB.sv.lastError = tostring(err)
            TB.Display.HideAll()
            TB.Print("stopped because of an error: %s  (/reloadui starts it again)", tostring(err))
        end
    end
end

TB.Guard = Guard

local function NothingToDo()
    return TB.Taunts.count == 0 and not TB.Markers.Busy() and not TB.Test.rec and not TB.Display.unlocked
end

local Frame = Guard(function()
    if not TB.sv.enabled or NothingToDo() then
        running = false
        EVENT_MANAGER:UnregisterForUpdate(NS .. "_Frame")
        TB.Display.HideAll()
        return
    end
    local now = TB.Now()
    TB.Markers.Casts(now)
    if now - TB.Markers.lastCheck > 0.03 then TB.Markers.Check(now) end
    TB.Ring.Flush(now)
    if (TB.sv.crosshairBar or (TB.Display.cross and TB.Display.cross.on)) and not TauntBars_World:IsHidden() then
        TB.Display.Frame(now)
    end
end)

function TB.Wake()
    if running or not TB.ready or not TB.sv.enabled then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NS .. "_Frame", 0, Frame)
end

local Tick = Guard(function()
    local now = TB.Now()
    if not TB.sv.enabled then TB.Ring.Update(now) return end -- (takes the rings away)
    if TB.Share.PROTOCOL_ID then TB.Share.Tick(now) end
    TB.Pins.Tick(now)
    TB.Ring.Update(now)
    if not running then return end
    TB.Taunts.Tick(now)
    TB.Test.Tick(now)
    TB.Markers.Tick(now)
    TB.Display.List(now)
end)

function TB.SetEnabled(on)
    TB.sv.enabled = on
    if not on then
        TB.Taunts.Clear()
        TB.Markers.Clear()
        TB.Test.rec = nil
        TB.Display.HideAll()
    else
        TB.Pins.EnsureSetting()
    end
    TB.Ring.ApplySymbol()
end

local function Command(text)
    local word = (text or ""):lower():match("^%s*(%S*)")
    if word == "test" then TB.Test.Start()
    elseif word == "status" then TB.Test.Status()
    elseif word == "on" or word == "off" then
        TB.SetEnabled(word == "on")
        TB.Print(word == "on" and "on" or "off")
    elseif word == "" and TB.OpenSettings then TB.OpenSettings()
    else
        TB.Print("/tauntbars: settings. Also: test, status, on, off")
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= TB.name then return end
    EVENT_MANAGER:UnregisterForEvent(NS, EVENT_ADD_ON_LOADED)
    TB.sv = ZO_SavedVars:NewAccountWide("TauntBars_SV", 1, nil, TB.defaults)
    if TB.sv.build ~= TB.version then
        TB.sv.build, TB.sv.facts, TB.sv.log = TB.version, {}, {}
    end

    TB.Display.Init()
    TB.Ring.Init()
    TB.Share.Init()
    TB.Taunts.Init()
    if TB.Settings then TB.Settings.Init() end
    SLASH_COMMANDS["/tauntbars"] = Command

    EVENT_MANAGER:RegisterForEvent(NS, EVENT_ACTION_SLOT_ABILITY_USED, Guard(function(_, slot) TB.Markers.OnSkill(slot) end))
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_PLAYER_ACTIVATED, function()
        TB.ready = true
        TB.Ring.Resume()
        TB.Taunts.Clear()
        TB.Markers.Clear()
        TB.Taunts.GroupChanged()
        if TB.sv.enabled then TB.Ring.Preload() end
        TB.Share.GroupChanged()
        TB.Pins.EnsureSetting()
        TB.Ring.ApplySymbol()
    end)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_PLAYER_DEACTIVATED, function()
        TB.Ring.Pause()
        TB.Taunts.Clear()
        TB.Pins.Forget()
    end)
    EVENT_MANAGER:RegisterForUpdate(NS .. "_Tick", 100, Tick)
end
EVENT_MANAGER:RegisterForEvent(NS, EVENT_ADD_ON_LOADED, OnLoaded)
