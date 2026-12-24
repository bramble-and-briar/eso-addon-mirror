-- Start-up, the frame that joins sensing to drawing, and the /heartbeat command.
HeartbeatCompass = HeartbeatCompass or {}
local HC = HeartbeatCompass
local Beat, Sense, Draw = HC.Beat, HC.Sense, HC.Draw

local DEFAULTS = { on = true, range = 120, buzz = false, settle = true, bpm = true, view = 108 }
local DEMO_WALK, DEMO_END = 20, 28   -- seconds

local target, reason      -- the unit tag the heart beats for, or why there is none
local metres, bearing     -- as shown: they follow the readings smoothly
local strength, phase = 0, 0
local side, settled, met = 0, false, false   -- seconds of company, whether the heart has calmed down, whether you have met
local calm = 0            -- 0 to 1, follows settled gently
local demo                -- seconds into the made-up walk, or nil
local shown, last = false, 0
local faults = 0

local function Say(text)
    if CHAT_ROUTER then CHAT_ROUTER:AddSystemMessage("[Heartbeat] " .. text) end
end

---Run fn; a fault in it is kept and goes no further into the game's own code. Too many, and the add-on stops.
local function Guard(fn)
    return function(...)
        if faults >= 5 then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            faults = faults + 1
            HC.lastError = tostring(err)
            if faults == 5 then
                pcall(Draw.SetShown, false)
                Say("Stopped after an error. Type /heartbeat to see it.")
            end
        end
    end
end

local function Show(show)
    if show == shown then return end
    shown = show
    if show then
        last = GetFrameTimeMilliseconds()
        metres, bearing, strength, phase = nil, nil, 0, 0
    end
    Draw.SetShown(show)
end

---Four times a second: is there anyone to beat for? The boss bar takes the compass's place, so then there is not.
local function Look()
    if demo then return Show(true) end
    if not HC.sv.on then return Show(false) end
    local tag, distance = Sense.Pick(HC.sv.only)
    if tag ~= target then
        target = tag
        metres, bearing = nil, nil
    end
    reason = not tag and distance or nil
    -- once beating, let them stray a little past the edge before stopping
    local edge = HC.sv.range * (shown and 1.08 or 1)
    Show(tag ~= nil and distance <= edge and not COMPASS_FRAME:GetBossBarActive())
end

local function Buzz(thump)
    if not HC.sv.buzz or settled or IsUnitInCombat("player") then return end
    local power = (thump == 1 and 0.45 or 0.25) * (0.4 + 0.6 * strength)
    SetGamepadVibration(thump == 1 and 90 or 60, power, power * 0.5, 0, 0, HC.name)
end

---The walk of /heartbeat demo: from the edge of the range to right beside you, off to one side at first.
local function DemoReading()
    local left = 1 - Beat.Clamp(demo / DEMO_WALK, 0, 1)
    return 3 + (HC.sv.range - 3) * left, left * 2.2 * math.cos(demo * 0.7)
end

local function Frame()
    local now = GetFrameTimeMilliseconds()
    local seconds = Beat.Clamp((now - last) / 1000, 0, 0.1)
    last = now

    local realMetres, realBearing
    if demo then
        demo = demo + seconds
        if demo > DEMO_END then
            demo, settled = nil, false
            Say("That was the demo.")
            return Look()
        end
        realMetres, realBearing = DemoReading()
    else
        local distance, dx, dz = Sense.Locate(target)
        if not distance then return Look() end
        realMetres, realBearing = distance, Beat.Bearing(dx, dz, GetPlayerCameraHeading())
    end

    -- already together when it starts (a loading screen, a boss, a new group): there was no chase, so begin calm
    if not metres then
        local together = realMetres <= Beat.NEAR or settled and realMetres < Beat.APART
        HC.rate = nil
        side, met = 0, together
        settled = together and HC.sv.settle
        calm = settled and 1 or 0
    end

    -- their position arrives in steps, so ease the distance; turning the camera must answer at once
    metres = metres and metres + (realMetres - metres) * math.min(1, seconds * 5) or realMetres
    bearing = realBearing

    if metres <= Beat.TOGETHER and not met then
        met = true
        Draw.Rise()
    end
    -- once calm it stays so while you travel together, however you drift, until you are truly apart
    if metres <= Beat.NEAR then
        side = side + seconds
        if side >= Beat.SETTLE_AFTER then settled = true end
    else
        side = 0
        if metres >= math.min(Beat.APART, HC.sv.range * 0.8) then settled, met = false, false end
    end
    if not HC.sv.settle then settled = false end

    calm = Beat.Clamp(calm + (settled and seconds or -seconds) / 2, 0, 1)

    local closeness = Beat.Closeness(metres, HC.sv.range)
    local wanted = settled and 0.3 or 0.35 + 0.65 * closeness
    strength = strength + (wanted - strength) * math.min(1, seconds * 2)

    local rate = Beat.Rate(closeness, settled)
    HC.rate = HC.rate and HC.rate + (rate - HC.rate) * math.min(1, seconds * 1.5) or rate
    local thump
    phase, thump = Beat.Step(phase, seconds, HC.rate)
    if thump then Buzz(thump) end
    Draw.Frame(seconds, Beat.Swell(phase), strength, calm, bearing, metres, math.rad(HC.sv.view), HC.rate)
end

local HELP = {
    "/heartbeat  who it beats for, and how far away they are",
    "/heartbeat demo  see a made-up walk towards someone",
    "/heartbeat on, off",
    "/heartbeat range 120  start beating at this many metres (30 to 400)",
    "/heartbeat only  beat only for whoever is nearest now.  /heartbeat anyone  undo that",
    "/heartbeat calm on, off  rest while you are together",
    "/heartbeat bpm on, off  the number beside the compass",
    "/heartbeat buzz on, off  feel it in the controller",
    "/heartbeat view 108  raise it if the heart sits further out than the game's own group arrow, lower it if nearer the middle",
}

local Commands = {}

Commands[""] = function()
    local sv = HC.sv
    if not sv.on then Say("Off. Type /heartbeat on.") end
    local tag, distance = Sense.Pick(sv.only)
    if tag then
        Say(string.format("%s is %d m away. The heart starts at %d m.", GetUnitName(tag), math.floor(distance + 0.5), sv.range))
        if shown and HC.rate then Say(string.format("%d beats a minute.", math.floor(HC.rate + 0.5))) end
    else
        Say(distance)
    end
    if sv.only then Say("Only for " .. sv.only .. ".") end
    if HC.lastError then Say("Last error: " .. string.sub(HC.lastError, 1, 200)) end
    Say("Type /heartbeat help for the rest.")
end
Commands.help = function() for _, line in ipairs(HELP) do Say(line) end end
Commands.on = function() HC.sv.on = true Look() Say("On.") end
Commands.off = function() HC.sv.on = false demo = nil Look() Say("Off.") end
Commands.demo = function()
    Show(false)
    demo = 0
    Look()
    Say("Close the chat and watch the compass.")
end
local function Number(field, low, high, unit)
    return function(rest)
        local n = tonumber(rest)
        if not n or n ~= n or n < low or n > high then return Say(string.format("Use a number from %d to %d.", low, high)) end
        HC.sv[field] = math.floor(n)
        Say(string.format("Set to %d %s.", HC.sv[field], unit))
    end
end
Commands.range = Number("range", 30, 400, "metres")
Commands.view = Number("view", 60, 360, "degrees")
Commands.only = function()
    local tag = Sense.Pick()
    if not tag then return Say("Nobody from your group is near.") end
    HC.sv.only = GetUnitDisplayName(tag)
    Look()
    Say("Only for " .. GetUnitName(tag) .. " from now on.")
end
Commands.anyone = function() HC.sv.only = nil Look() Say("For whoever in the group is nearest.") end
local function Switch(field, label)
    return function(rest)
        if rest ~= "on" and rest ~= "off" then return Say("Use on or off.") end
        HC.sv[field] = rest == "on"
        Say(label .. " is " .. rest .. ".")
    end
end
Commands.calm = Switch("settle", "Calming down")
Commands.bpm = Switch("bpm", "The number")
Commands.buzz = Switch("buzz", "The controller heartbeat")

local function Command(text)
    local word, rest = string.match(string.lower(text or ""), "^%s*(%S*)%s*(.-)%s*$")
    local run = Commands[word] or Commands.help
    run(rest)
end

EVENT_MANAGER:RegisterForEvent(HC.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= HC.name then return end
    EVENT_MANAGER:UnregisterForEvent(HC.name, EVENT_ADD_ON_LOADED)
    HC.sv = ZO_SavedVars:NewAccountWide("HeartbeatCompassSavedVars", 1, GetWorldName(), DEFAULTS)
    -- not through Guard: the command has to answer after the add-on has stopped itself
    SLASH_COMMANDS["/heartbeat"] = function(text)
        local ok, err = pcall(Command, text)
        if not ok then Say("Error: " .. string.sub(tostring(err), 1, 200)) end
    end
    Guard(function()
        Draw.Create(Guard(Frame))
        EVENT_MANAGER:RegisterForUpdate(HC.name, 250, Guard(Look))
    end)()
end)
