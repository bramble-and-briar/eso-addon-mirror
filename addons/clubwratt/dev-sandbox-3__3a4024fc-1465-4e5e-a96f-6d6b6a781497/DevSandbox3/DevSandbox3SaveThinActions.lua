-- DevSandbox3SaveThinActions.lua: the thinning test. The game asks for a save each time a menu closes, by its own global
-- function ZO_SavePlayerConsoleProfile (esoui/libraries/utility/zo_platformutils.lua:79). While armed, a function of
-- this add-on stands in its place and lets through one ask an interval. Three answers are looked for on the console:
-- does an ask held back take the long frame away; does one let through still save; or is the game's own call refused
-- when an add-on's function stands above it (`ask N REFUSED`, after which the test ends by itself).
--
-- Armed only by a press on its settings row, in that UI load alone: nothing is saved that could arm it, and nothing is
-- replaced as the files run or at load, so a UI reload always gives the game its own function back.
--
-- The marker says which save the disk holds. Arming sets one in the saved variable; every ask counts itself there:
--   n, setAt, clock      its number; seconds of the day it was set; the game's clock then (lower at load: restarted)
--   through, held        asks let through and held back so far
--   heldAtSave           `held` as it stood in the last let-through ask's closing
-- What a write leaves on disk is the counts as of that write. Read at the next load: held = heldAtSave is the state of
-- the let-through save; held above it was written later, by the game's closing or a loading screen.
local Thin = {}
local Probe = DevSandbox3.SaveProbe
local Measure = DevSandbox3.SaveMeasure

local GAME_FUNCTION = "ZO_SavePlayerConsoleProfile"
Thin.INTERVAL_S = 60
Thin.SAME_CLOSING_MS = 2000     -- the save an ask brings is written within this

local armed = false
local original = nil            -- the game's function, while ours stands in its place
local asks, lastThroughMs = 0, nil
Thin.markerText = nil           -- what the marker found at this load says

function Thin.IsArmed() return armed end
function Thin.Interval() return Probe.saved.interval or Thin.INTERVAL_S end
function Thin.SetInterval(seconds)
    seconds = math.floor(seconds)
    Probe.saved.interval = seconds ~= Thin.INTERVAL_S and seconds or nil
end

---Who asked: the first two places on the stack outside this file.
local function Asker()
    local found = {}
    for place in string.gmatch(debug and debug.traceback and debug.traceback() or "", "([%w_]+%.lua:%d+)") do
        if not string.find(place, "SaveThinActions", 1, true) then
            found[#found + 1] = place
            if #found == 2 then break end
        end
    end
    return #found > 0 and table.concat(found, " < ") or "not on the stack"
end

---Count one ask and say what becomes of it. @return boolean let through
local function Judge()
    local now, marker = GetGameTimeMilliseconds(), Probe.saved.marker
    local since = lastThroughMs and now - lastThroughMs
    local through = not since or since >= Thin.Interval() * 1000
    asks = asks + 1
    if through then
        lastThroughMs = now
        marker.through, marker.heldAtSave = marker.through + 1, marker.held
    else
        marker.held = marker.held + 1
        if since < Thin.SAME_CLOSING_MS then marker.heldAtSave = marker.held end
    end
    Probe.Log("ask %d %s: %s; asked by %s; marker %d: let through %d, held back %d", asks, through and "let through" or "held back",
        since and string.format("%.1f s after the last let through", since / 1000) or "the first since arming", Asker(), marker.n, marker.through, marker.held)
    Measure.Asked(asks, through)
    return through
end

local function Stand()
    if not armed then return original() end     -- (another add-on's hook kept us in the chain after disarming)
    local judged, through = pcall(Judge)
    if not judged then
        Thin.Disarm("a fault of the probe's own: " .. tostring(through))
        return original()
    end
    if not through then return end
    local began = GetGameTimeMilliseconds()
    local ran, err = pcall(original)
    if ran then
        Probe.Log("ask %d: the game's own call came back after %d ms", asks, GetGameTimeMilliseconds() - began)
    else
        Probe.Log("ask %d REFUSED, the game's own call failed under an add-on's function: %s", asks, string.sub(tostring(err), 1, 400))
        Probe.saved.marker = nil    -- (it would say an ask was let through)
        Thin.Disarm("the call was refused")
    end
end

local function Trust(fn) return tostring(IsTrustedFunction and IsTrustedFunction(fn)) end

---@return boolean armed
function Thin.Arm()
    if armed then return true end
    if not original then    -- (kept: ours still stands under another add-on's hook, and only has to act again)
        original = _G[GAME_FUNCTION]
        if type(original) ~= "function" then
            original = nil
            Probe.Log("thinning not armed: the game has no %s", GAME_FUNCTION)
            return false
        end
        _G[GAME_FUNCTION] = Stand
    end
    Measure.Start()
    local saved = Probe.saved
    saved.markers = (saved.markers or 0) + 1
    saved.marker = { n = saved.markers, setAt = GetTimeStamp(), clock = math.floor(GetGameTimeMilliseconds()), through = 0, held = 0, heldAtSave = 0 }
    asks, lastThroughMs, armed = 0, nil, true
    Probe.Log("thinning ARMED: at most one save each %d s; marker %d set; SavePlayerConsoleProfile private %s, protected %s; the game's function trusted %s, ours %s",
        Thin.Interval(), saved.marker.n, tostring(IsPrivateFunction("SavePlayerConsoleProfile")), tostring(IsProtectedFunction("SavePlayerConsoleProfile")), Trust(original), Trust(Stand))
    return true
end

---Give the game its function back. Where another add-on has hooked it since, ours stays under that hook and passes
---every ask on.
function Thin.Disarm(reason)
    if not armed then return end
    armed = false
    local ours = _G[GAME_FUNCTION] == Stand
    if ours then _G[GAME_FUNCTION] = original end
    Probe.Log("thinning off: %s; %s", reason, ours and "the game's own function is back" or "another add-on hooked it since, every ask is passed on")
    if ours then original = nil end
end

---At load: say what marker the disk held, once, and take it out.
function Thin.ReadMarker()
    local marker = Probe.saved.marker
    if not marker then return end
    Probe.saved.marker = nil
    local restarted = GetGameTimeMilliseconds() < marker.clock
    local later, verdict = marker.held - marker.heldAtSave, nil
    if marker.through == 0 then
        verdict = "as set, before any save was let through"
    elseif later == 0 then
        verdict = "written by the save let through"     -- (or nothing was held back after it: the README's steps see to that)
    else
        verdict = string.format("written later than the save let through, %d held back in between", later)
    end
    Thin.markerText = string.format("%s (%d let through, %d held back)", verdict, marker.through, marker.held)
    Probe.Log("marker %d WAS ON DISK, set %s s ago, the game %s since: let through %d, held back %d, %d of them by the last let-through save; %s",
        marker.n, Probe.Count(GetTimeStamp() - marker.setAt), restarted and "started again" or "not started again", marker.through, marker.held, marker.heldAtSave, verdict)
end

DevSandbox3.SaveThin = Thin
