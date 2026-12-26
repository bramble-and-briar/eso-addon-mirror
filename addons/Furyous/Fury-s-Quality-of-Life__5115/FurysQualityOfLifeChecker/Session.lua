-- Fury's Addon Checker: Freezes and Session record, moved here from Fury's Crash Recorder with the same rules.
-- Freezes: each stop of a second or more, and each silence of two seconds or more in a busy fight. Session record:
-- one line a minute and the last things that happened, with a save request a minute. The game decides when it
-- really writes, so after a crash the record ends at its last write. Nothing here runs while both switches are off,
-- and sessions keep no account or character names.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeCheckerSession"
local FREEZE = "FurysQualityOfLifeCheckerFreeze"
local KEEP_SESSIONS = 6      -- sessions kept
local KEEP_CRASHES = 5       -- sessions that look like a crash, kept on top of those
local KEEP_SAMPLES = 90      -- one-minute lines kept per session
local KEEP_TRAIL = 60        -- "what happened last" entries kept per session
local KEEP_FREEZES = 40
local MINUTE_MS = 60 * 1000  -- one line and one save request a minute
local FREEZE_MS = 1000       -- a stop this long is noted
local QUIET_MS = 2000        -- so is a silence this long in a busy fight
local CAUGHT_MS = 250        -- fight events are counted this long after a stop
local BUSY_EVENTS = 20       -- fight events a second that make a silence worth noting
local JOIN_S = 3             -- the same thing again within this long is counted on one trail line
local ACTIVE_MS = 10 * 1000  -- how often it looks whether you moved or turned the camera
local AFK_S = 18 * 60        -- still this long at the last save: the end reads as an AFK timeout
local KICK_S = 5             -- a loading screen this soon after a long still time: the timeout itself
local SAVE_GAP_S = 5         -- the least time between two save requests after a freeze or an error
local ERROR_TEXT = 80        -- letters of an error kept on its trail line

local cur                    -- the session being recorded, nil while Session record is off
local minute = { bag = 0, loot = 0 }
local lastSave = 0
local endNote                -- how the session before ended, shown once you are in the world
local refreshSoon

-- Things that happen to a character nobody plays do not count as you being at the keyboard: items can change in the
-- backpack with nobody there, and the game closes what was open before an idle kick.
local PASSIVE = { fightStart = true, fightEnd = true, died = true, error = true, world = true, loading = true,
                  bag = true, loot = true, freeze = true }

local function Saved(key)
    local sv = C.SV()
    if not sv[key] then sv[key] = {} end
    return sv[key]
end

-- The open Freezes and crashes view shows what is new half a second later.
local function RefreshSoon()
    if refreshSoon then return end
    refreshSoon = true
    zo_callLater(function()
        refreshSoon = false
        pcall(C.RefreshView, "session")   -- check-ok no-pcall
    end, 500)
end

local function Save()
    lastSave = GetTimeStamp()
    if cur then
        cur.saveAsked = lastSave
        cur.saveAsks = (cur.saveAsks or 0) + 1
    end
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(C.name)
end

-- After a freeze or an error: an error that repeats every frame must not ask for a save every frame.
local function SaveSoon()
    if GetTimeStamp() - lastSave >= SAVE_GAP_S then Save() end
end

-- Were you at the keyboard: the last moment you moved, turned the camera, clicked, or opened or used something.
-- When that comes after a long still time, the still time is kept: if the session then ends at a loading screen
-- within a few seconds, the idle timeout closed what was open, and the end reads as that timeout.
local lastX, lastY, lastZ, lastHeading

local function MarkActive(now)
    local still = now - (cur.lastActive or cur.start)
    if still >= AFK_S then
        cur.longStill, cur.longStillAt = still, now
    end
    cur.lastActive = now
end

local function Active()
    if cur then MarkActive(GetTimeStamp()) end
end

local function LookForMovement()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local heading = GetPlayerCameraHeading()
    if x ~= lastX or y ~= lastY or z ~= lastZ or heading ~= lastHeading then
        if lastX then Active() end
        lastX, lastY, lastZ, lastHeading = x, y, z, heading
    end
end

-- The trail: the last things that happened. The same thing again within a few seconds is counted on one line.
local function Trail(what, detail)
    if not cur then return end
    local now = GetTimeStamp()
    if not PASSIVE[what] then MarkActive(now) end
    local trail = cur.trail
    local last = trail[#trail]
    if last and last.what == what and last.detail == detail and now - last.t <= JOIN_S then
        last.n = (last.n or 1) + 1
        last.t = now
        return
    end
    trail[#trail + 1] = { t = now, what = what, detail = detail }
    while #trail > KEEP_TRAIL do table.remove(trail, 1) end
end

-- The one-minute line, then a save request.
local function Minute()
    local samples = cur.samples
    local now = GetTimeStamp()
    samples[#samples + 1] = {
        t = now,
        up = math.floor(GetGameTimeSeconds()),
        zone = GetUnitZone("player"),
        combat = IsUnitInCombat("player"),
        fps = math.floor(GetFramerate()),
        ping = GetLatency(),
        luaMB = math.floor(collectgarbage("count") / 102.4) / 10,
        poolMB = math.floor(GetTotalUserAddOnMemoryPoolUsageMB() * 10) / 10,
        bag = minute.bag, loot = minute.loot,
        still = now - (cur.lastActive or cur.start),
    }
    while #samples > KEEP_SAMPLES do table.remove(samples, 1) end
    minute.bag, minute.loot = 0, 0
    Save()
    RefreshSoon()
end

-- Freezes. No frame for a second: the game itself stopped ("game"). Frames went on but a busy fight sent nothing for
-- two: the connection or the server went quiet ("connection").
local lastFrame, lastMB          -- nil until the first frame after a loading screen
local fightEvents, seenEvents = 0, 0
local lastNews, busy             -- nil outside a fight
local countStart, countFrom
local caughtUp                   -- the freeze whose held-back events are being counted

local function OnFightEvent()
    fightEvents = fightEvents + 1
end

local function StartCount(now)
    lastNews, countStart, countFrom = now, now, fightEvents
end

local function WatchFight(inCombat)
    EVENT_MANAGER:UnregisterForEvent(FREEZE .. "Fight", EVENT_COMBAT_EVENT)
    lastNews, busy = nil, false
    if not inCombat then return end
    -- Every hit and heal in the fight counts as news from the server; failed actions (out of range, no resources)
    -- are left out.
    EVENT_MANAGER:RegisterForEvent(FREEZE .. "Fight", EVENT_COMBAT_EVENT, OnFightEvent)
    EVENT_MANAGER:AddFilterForEvent(FREEZE .. "Fight", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
    StartCount(GetGameTimeMilliseconds())
end

local function FinishFreeze()
    caughtUp.entry.caught = fightEvents - caughtUp.from
    caughtUp = nil
    SaveSoon()
end

local function NoteFreeze(kind, ms, now, mb)
    if caughtUp then FinishFreeze() end
    local freezes = Saved("freezes")
    local entry = {
        t = GetTimeStamp(), ms = ms, kind = kind,
        zone = GetUnitZone("player"), combat = IsUnitInCombat("player"),
        ping = GetLatency(), luaMB = math.floor(mb), luaMBBefore = math.floor(lastMB),
    }
    freezes[#freezes + 1] = entry
    while #freezes > KEEP_FREEZES do table.remove(freezes, 1) end
    if cur then cur.freezes = (cur.freezes or 0) + 1 end
    Trail("freeze", kind)
    caughtUp = { entry = entry, from = seenEvents, till = now + CAUGHT_MS }
    RefreshSoon()
end

local function OnNews(now, mb)
    local quiet = now - lastNews
    if busy and quiet >= QUIET_MS then
        NoteFreeze("connection", quiet, now, mb)
        StartCount(now)
        return
    end
    lastNews = now
    if now - countStart < 1000 then return end
    busy = fightEvents - countFrom >= BUSY_EVENTS
    StartCount(now)
end

local function OnFrame()
    local now, mb = GetGameTimeMilliseconds(), collectgarbage("count") / 1024
    if lastFrame and now - lastFrame >= FREEZE_MS then
        NoteFreeze("game", now - lastFrame, now, mb)
        if lastNews then StartCount(now) end
    elseif lastNews and fightEvents ~= seenEvents then
        OnNews(now, mb)
    end
    if caughtUp and now >= caughtUp.till then FinishFreeze() end
    lastFrame, lastMB, seenEvents = now, mb, fightEvents
end

-- The frame watch runs only while you are in the world: a loading screen is no freeze.
local function WatchFrames()
    lastFrame = nil
    WatchFight(IsUnitInCombat("player"))
    EVENT_MANAGER:RegisterForUpdate(FREEZE, 0, OnFrame)
end

local function StopFrames()
    EVENT_MANAGER:UnregisterForUpdate(FREEZE)
    WatchFight(false)
end

local function OnCombatState(_, inCombat)
    WatchFight(inCombat)
end

-- atLoad: started while the UI loads, so the watch begins once you are in the world.
local function StartFreezes(atLoad)
    local EM = EVENT_MANAGER
    EM:RegisterForEvent(FREEZE, EVENT_PLAYER_ACTIVATED, WatchFrames)
    EM:RegisterForEvent(FREEZE, EVENT_PLAYER_DEACTIVATED, StopFrames)
    EM:RegisterForEvent(FREEZE, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    if not atLoad then WatchFrames() end
end

local function StopFreezes()
    local EM = EVENT_MANAGER
    EM:UnregisterForEvent(FREEZE, EVENT_PLAYER_ACTIVATED)
    EM:UnregisterForEvent(FREEZE, EVENT_PLAYER_DEACTIVATED)
    EM:UnregisterForEvent(FREEZE, EVENT_PLAYER_COMBAT_STATE)
    StopFrames()
    if caughtUp then FinishFreeze() end
end

-- How a session ended when it wrote no end. Its record ends at its last save request, minute line or trail line.
local function RecordEnd(s)
    local lastLine = s.samples and s.samples[#s.samples]
    local lastTrail = s.trail and s.trail[#s.trail]
    return math.max(s.saveAsked or 0, lastLine and lastLine.t or 0, lastTrail and lastTrail.t or 0, s.start or 0)
end

-- "afk" when you had been still long enough at its last save, "closed" when the game closed it in an orderly way (a
-- loading screen newer than the last save request: the game wrote the file itself, which a crash to desktop does not
-- do), else "crash". Also the seconds you had been still.
local function Guess(s)
    if not s.lastActive then return "unknown", 0 end
    local still = (s.saveAsked or s.lastActive) - s.lastActive
    if still < 0 then still = 0 end
    -- Ended at a loading screen right after a long still time: the timeout closed things.
    if s.loading and s.longStillAt and s.loading >= s.longStillAt and s.loading - s.longStillAt <= KICK_S
        and s.longStill > still then
        still = s.longStill
    end
    if still >= AFK_S then return "afk", still end
    if s.loading and s.loading > (s.saveAsked or 0) then return "closed", still end
    return "crash", still
end

-- The session before this one: when it wrote no end, its guess is kept, and at a load a pop-up says it.
local function Settle(atLoad)
    local sessions = Saved("sessions")
    local before = sessions[#sessions]
    if not before or before.ended or before.endGuess then return end
    local guess, still = Guess(before)
    before.endGuess, before.stillAtEnd = guess, still
    if not atLoad then return end
    if guess == "afk" then
        endNote = { text = string.format(S.END_AFK_NOTE, math.floor(still / 60)) }
    elseif guess == "closed" then
        endNote = { text = S.END_CLOSED_NOTE }
    else
        endNote = { text = string.format(S.END_CRASH_NOTE, C.Theme.Time(RecordEnd(before))), level = "warn" }
    end
end

-- A session that looks like a crash is not pushed out by six ordinary ones: the newest KEEP_CRASHES of those stay
-- on top of the newest KEEP_SESSIONS others.
local function DropOldSessions(sessions)
    local crashes, others = 0, 0
    for i = #sessions, 1, -1 do
        if sessions[i].endGuess == "crash" then
            crashes = crashes + 1
            if crashes > KEEP_CRASHES then table.remove(sessions, i) end
        else
            others = others + 1
            if others > KEEP_SESSIONS then table.remove(sessions, i) end
        end
    end
end

-- A logout, quit or reload is a clean end; anything else that ends a session is not. The hooks go in the first time
-- Session record is turned on and do nothing while it is off. Logout and Quit run after the game's own function, so
-- an error here can never keep you from logging out; ReloadUI stays in front.
local function End(how)
    if not cur then return end
    cur.ended = how
    Trail(how)
    Save()
end

local hooked
local function Hook()
    if hooked then return end
    hooked = true
    SecurePostHook("Logout", function() End("logout") end)
    SecurePostHook("Quit", function() End("quit") end)
    -- A cancelled logout or quit is no clean end.
    SecurePostHook("CancelLogout", function()
        if cur and (cur.ended == "logout" or cur.ended == "quit") then
            cur.ended = nil
            Trail("logoutCancelled")
            Save()
        end
    end)
    ZO_PreHook("ReloadUI", function()
        if cur then
            cur.ended = "reload"
            Trail("reload")
        end
    end)
end

-- Events that go on the trail as they come: the event, the trail id, and which of its arguments is the detail.
local SIMPLE = {
    [EVENT_OPEN_BANK] = { "bank", 1 },
    [EVENT_CLOSE_BANK] = { "bankClosed" },
    [EVENT_OPEN_GUILD_BANK] = { "guildBank" },
    [EVENT_CLOSE_GUILD_BANK] = { "guildBankClosed" },
    [EVENT_GUILD_BANK_ITEMS_READY] = { "guildBankReady" },
    [EVENT_GUILD_BANK_ITEM_ADDED] = { "guildBankAdded" },
    [EVENT_GUILD_BANK_ITEM_REMOVED] = { "guildBankRemoved" },
    [EVENT_OPEN_STORE] = { "store" },
    [EVENT_CRAFTING_STATION_INTERACT] = { "craft", 1 },
    [EVENT_END_CRAFTING_STATION_INTERACT] = { "craftClosed" },
    [EVENT_CRAFT_COMPLETED] = { "crafted", 1 },
    [EVENT_QUEST_COMPLETE] = { "quest", 1 },
    [EVENT_INVENTORY_ITEM_DESTROYED] = { "destroyed" },
    [EVENT_PLAYER_DEAD] = { "died" },
}

local function OnSimple(event, ...)
    local entry = SIMPLE[event]
    Trail(entry[1], entry[2] and (select(entry[2], ...)) or nil)
end

local function OnActivated()
    cur.ended, cur.loading = nil, nil
    Trail("world", GetUnitZone("player"))
    Save()
    if endNote then
        C.Theme.Note(endNote.text, endNote.level, 12000)
        endNote = nil
    end
end

local function OnDeactivated()
    lastX = nil   -- a new place: the first look after the load is not a move
    cur.loading = GetTimeStamp()
    Trail("loading", GetUnitZone("player"))
end

local function OnSessionCombat(_, inCombat)
    Trail(inCombat and "fightStart" or "fightEnd")
end

local function OnLoot(_, _, _, _, _, _, mine)
    if not mine then return end
    minute.loot = minute.loot + 1
    Trail("loot")
end

local function OnBagChange()
    minute.bag = minute.bag + 1
    Trail("bag")
end

local function OnError(_, text)
    cur.errors = (cur.errors or 0) + 1
    Trail("error", C.Short(tostring(text), ERROR_TEXT))
    SaveSoon()
end

local function OnScene(scene, _, newState)
    if newState == SCENE_SHOWN and cur then Trail("window", scene:GetName()) end
end

local LISTEN = {
    [EVENT_PLAYER_ACTIVATED] = OnActivated,
    [EVENT_PLAYER_DEACTIVATED] = OnDeactivated,
    [EVENT_PLAYER_COMBAT_STATE] = OnSessionCombat,
    [EVENT_LOOT_RECEIVED] = OnLoot,
    [EVENT_INVENTORY_SINGLE_SLOT_UPDATE] = OnBagChange,
    [EVENT_LUA_ERROR] = OnError,
    [EVENT_GLOBAL_MOUSE_DOWN] = Active,
    [EVENT_NEW_MOVEMENT_IN_UI_MODE] = Active,
}

local function Listen()
    local EM = EVENT_MANAGER
    for event, handler in pairs(LISTEN) do EM:RegisterForEvent(NAME, event, handler) end
    for event in pairs(SIMPLE) do EM:RegisterForEvent(NAME, event, OnSimple) end
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnScene)
    EM:RegisterForUpdate(NAME .. "Active", ACTIVE_MS, LookForMovement)
    EM:RegisterForUpdate(NAME .. "Minute", MINUTE_MS, Minute)
end

local function StopListening()
    local EM = EVENT_MANAGER
    for event in pairs(LISTEN) do EM:UnregisterForEvent(NAME, event) end
    for event in pairs(SIMPLE) do EM:UnregisterForEvent(NAME, event) end
    SCENE_MANAGER:UnregisterCallback("SceneStateChanged", OnScene)
    EM:UnregisterForUpdate(NAME .. "Active")
    EM:UnregisterForUpdate(NAME .. "Minute")
end

-- atLoad: a new session for this load; else Session record was just turned on in the world.
local function StartSession(atLoad)
    Settle(atLoad)
    local now = GetTimeStamp()
    cur = { start = now, version = C.version, lastActive = now, up = math.floor(GetGameTimeSeconds()),
            samples = {}, trail = {}, errors = 0, freezes = 0 }
    local sessions = Saved("sessions")
    sessions[#sessions + 1] = cur
    DropOldSessions(sessions)
    minute.bag, minute.loot = 0, 0
    lastX = nil
    Hook()
    Listen()
    if not atLoad then Save() end
end

local function StopSession()
    if not cur then return end
    if not cur.ended then
        Trail("off")
        cur.ended = "off"
    end
    StopListening()
    cur = nil
end

C.measures.freezes = { start = StartFreezes, stop = StopFreezes }
C.measures.session = { start = StartSession, stop = StopSession }

-- For the view. The freezes kept, oldest first: { t, ms, kind = "game" or "connection", zone, combat, ping, luaMB,
-- luaMBBefore, caught = fight events in the quarter second after it }.
function C.Freezes() return C.SV().freezes or {} end

-- The sessions kept, oldest first: { start, version, samples, trail, errors, freezes, ended or endGuess, ... }.
function C.Sessions() return C.SV().sessions or {} end

C.RecordEnd = RecordEnd

-- running (the session you are in), logout, quit, reload, off (Session record turned off), crash, afk, closed or
-- unknown; and for afk the seconds you had been still.
function C.HowEnded(s)
    if s == cur then return "running", 0 end
    if s.ended then return s.ended, 0 end
    if s.endGuess then return s.endGuess, s.stillAtEnd or 0 end
    return Guess(s)
end

function C.ClearFreezes()
    C.SV().freezes = nil
end

-- Keeps the session you are in.
function C.ClearSessions()
    C.SV().sessions = cur and { cur } or nil
end
