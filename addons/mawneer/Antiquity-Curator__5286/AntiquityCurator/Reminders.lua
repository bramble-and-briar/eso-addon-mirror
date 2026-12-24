local ACUR = AntiquityCurator

-- Reminds the player of leads about to run out:
--   - one chat line at login when any lead expires very soon or soon;
--   - one chat line the first time each session they arrive in a zone where
--     they hold leads;
--   - a centre-screen warning, at login and on arriving in a zone, when leads
--     there expire very soon.
-- What to say is decided in Classify.lua (bands, counts, which zone speaks,
-- one name or a count); this file reads the game and says it.
local Reminders = {}
ACUR.Reminders = Reminders

local Classify = ACUR.Classify

-- UI-load state, reset by /reloadui. Whatever must survive a reload lives in
-- ACUR.db.reminderSession instead.
local isActive = false        -- between EVENT_PLAYER_ACTIVATED and EVENT_PLAYER_DEACTIVATED
local checkScheduled = false  -- a delayed check is waiting to run
local loginPending = true     -- the login reminder may still have to be shown
local firstCheckAt = nil      -- when the first check of this UI load ran
local lastZoneId = nil        -- zone last looked at, so subzone changes cost nothing

-- What the reminders saw and sent goes to LibDebugLogger when it is installed.
-- Chat lines leave no trace in it otherwise, so a missing one could not be
-- told from one that was never sent.
local logger
local function Log(...)
    if not LibDebugLogger then return end
    logger = logger or LibDebugLogger(ACUR.name)
    logger:Info(...)
end

--------------------------------------------------------------------------------
-- Text
--------------------------------------------------------------------------------

-- "very soon" in red and "soon" in yellow, like the list's Expires column.
local function BandText(band)
    if band == ACUR.BAND_VERY_SOON then
        return ACUR.COLOR.urgent .. GetString(SI_ACUR_BAND_VERY_SOON) .. ACUR.COLOR.r
    end
    return ACUR.COLOR.soon .. GetString(SI_ACUR_BAND_SOON) .. ACUR.COLOR.r
end

-- The band parts of a chat line: "2 leads expiring very soon", "4 soon".
-- `longFormat` is the string for a part that does not follow another.
local function ClauseTexts(counts, longFormat)
    local texts = {}
    for _, clause in ipairs(Classify.ReminderClauses(counts)) do
        local format = clause.short and SI_ACUR_REMIND_SHORT_CLAUSE or longFormat
        texts[#texts + 1] = zo_strformat(format, clause.count, BandText(clause.band))
    end
    return texts
end

-- Adds when the first of the `leadCount` leads in `text` runs out, written like
-- the list's Expires column: "4 soon (earliest in 1d 4h)".
local function WithEarliest(text, leadCount, seconds)
    if not seconds then return text end
    local timeLeft = ZO_FormatTimeLargestTwo(seconds, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL_HIDE_ZEROES)
    return zo_strformat(SI_ACUR_REMIND_EARLIEST, text, leadCount, timeLeft)
end

-- Chat lines speak of both bands, warnings of very-soon leads only.
local function WithEarliestOfBoth(text, counts)
    return WithEarliest(text, counts.verySoon + counts.soon, counts.earliestSeconds)
end

local function Say(text)
    Log("chat: %s", text)
    CHAT_ROUTER:AddSystemMessage(text)
end

-- Built like the game's own "Lead Acquired" announcement
-- (centerscreenannouncehandlers.lua), with the type and sound the game uses
-- for scripted announcements (EVENT_DISPLAY_ANNOUNCEMENT).
local function Warn(text, counts)
    text = WithEarliest(text, counts.verySoon, counts.verySoonSeconds)
    Log("centre screen: %s", text)
    local messageParams = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, SOUNDS.DISPLAY_ANNOUNCEMENT)
    messageParams:SetText(text)
    messageParams:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(messageParams)
end

--------------------------------------------------------------------------------
-- Reminders
--------------------------------------------------------------------------------

local function BuildCounts()
    local db = ACUR.db
    local leads = ACUR.Model.BuildLeads()
    local overall, byZone = Classify.ReminderCounts(leads, GetTimeStamp(), db.urgentDays, db.soonDays)

    local noTimer = 0
    for _, entry in ipairs(leads) do
        if entry.noExpiry then noTimer = noTimer + 1 end
    end
    Log("%d leads: %d very soon (%d days), %d soon (%d days), %d with no timer",
        overall.total, overall.verySoon, db.urgentDays, overall.soon, db.soonDays, noTimer)
    return overall, byZone
end

-- `zoneCounts`: the leads of the zone you log in to, when RemindForZone is
-- about to warn about them. Returns whether the login reminder is done: shown
-- here, or left to that zone's warning.
local function RemindAtLogin(overall, zoneCounts)
    local db = ACUR.db
    local spoke = false
    if db.remindLoginChat and Classify.HasBandedLeads(overall) then
        local clauses = ZO_GenerateCommaSeparatedListWithoutAnd(ClauseTexts(overall, SI_ACUR_REMIND_LOGIN_CLAUSE))
        Say(zo_strformat(SI_ACUR_REMIND_LOGIN, GetString(SI_ACUR_TITLE), WithEarliestOfBoth(clauses, overall)))
        spoke = true
    end

    if db.remindCenterScreen then
        if Classify.ZoneWarningCoversLogin(overall, zoneCounts) then
            return true
        end
        local shape = Classify.WarningShape(overall)
        local veryText = BandText(ACUR.BAND_VERY_SOON)
        if shape == ACUR.WARNING_ONE then
            Warn(zo_strformat(SI_ACUR_WARN_ONE, overall.verySoonName, veryText), overall)
            spoke = true
        elseif shape == ACUR.WARNING_COUNT then
            Warn(zo_strformat(SI_ACUR_WARN_COUNT, overall.verySoon, veryText), overall)
            spoke = true
        end
    end
    return spoke
end

-- Announces the zone the player is in, once per zone per session. `byZone`
-- comes from the caller when it already counted the leads.
local function RemindForZone(byZone)
    local zoneId = ACUR.Model.CurrentZoneId()
    if not zoneId or zoneId == 0 or zoneId == lastZoneId then return end
    lastZoneId = zoneId

    local db = ACUR.db
    local announced = db.reminderSession.zones
    if announced[zoneId] then return end
    if not (db.remindZoneChat or db.remindCenterScreen) then return end

    if not byZone then
        local _
        _, byZone = BuildCounts()
    end
    local counts = byZone[zoneId]
    if not counts then return end

    -- A zone that said nothing stays unannounced, so coming back after
    -- picking up a lead there still gets a line.
    if Classify.ShouldAnnounceZone(counts, db.remindZoneChat, db.remindZoneOnlyExpiring) then
        local parts = { zo_strformat(SI_ACUR_REMIND_ZONE, counts.zoneName, counts.total) }
        for _, text in ipairs(ClauseTexts(counts, SI_ACUR_REMIND_ZONE_CLAUSE)) do
            parts[#parts + 1] = text
        end
        Say(WithEarliestOfBoth(ZO_GenerateCommaSeparatedListWithoutAnd(parts), counts))
        announced[zoneId] = true
    end

    if db.remindCenterScreen then
        local shape = Classify.WarningShape(counts)
        local veryText = BandText(ACUR.BAND_VERY_SOON)
        if shape == ACUR.WARNING_ONE then
            Warn(zo_strformat(SI_ACUR_WARN_ZONE_ONE, counts.zoneName, counts.verySoonName, veryText), counts)
            announced[zoneId] = true
        elseif shape == ACUR.WARNING_COUNT then
            Warn(zo_strformat(SI_ACUR_WARN_ZONE_COUNT, counts.zoneName, counts.verySoon, veryText), counts)
            announced[zoneId] = true
        end
    end
end

-- The login part of a check. Returns the counts per zone it read, if any.
local function CheckLogin()
    local now = GetTimeStamp()
    local session = ACUR.db.reminderSession

    if not firstCheckAt then
        firstCheckAt = now
    elseif now - firstCheckAt > ACUR.REMINDER_LOGIN_RETRY_SECONDS then
        loginPending = false
        return nil
    end

    local overall, byZone = BuildCounts()
    -- Look at the zone again too: an earlier check may have read no leads.
    lastZoneId = nil
    local zoneId = ACUR.Model.CurrentZoneId()
    local zoneCounts = not session.zones[zoneId] and byZone[zoneId] or nil
    if RemindAtLogin(overall, zoneCounts) then
        session.loginShown = true
        loginPending = false
    end
    return byZone
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local function RunCheck()
    checkScheduled = false
    -- Another loading screen started meanwhile: its activation schedules anew.
    if not isActive then return end

    local byZone
    if loginPending then
        byZone = CheckLogin()
    end
    -- After the login line, so the zone you log in to comes second.
    RemindForZone(byZone)
end

local function ScheduleCheck()
    if checkScheduled then return end
    checkScheduled = true
    zo_callLater(RunCheck, ACUR.REMINDER_DELAY_MS)
end

local function OnPlayerActivated()
    isActive = true
    ScheduleCheck()
end

local function OnPlayerDeactivated()
    isActive = false
end

-- Walking into another zone without a loading screen. Subzone changes land
-- here too; RemindForZone ignores them when the zone id stays the same.
local function OnZoneChanged()
    if isActive and not checkScheduled then
        RemindForZone(nil)
    end
end

-- Lead data that arrives after a login check with nothing to say.
local function OnAntiquitiesUpdated()
    if isActive and loginPending and firstCheckAt then
        ScheduleCheck()
    end
end

-- Tells a login from a /reloadui, which continues the session it interrupts.
-- The API documents nothing that says which one a UI load is, so note the
-- reload as it is called.
local function StartOrContinueSession()
    local db = ACUR.db
    if Classify.IsReload(GetTimeStamp(), db.reminderSession.reloadAt, ACUR.RELOAD_MAX_SECONDS) then
        loginPending = not db.reminderSession.loginShown
        Log("UI reload: login reminder %s", loginPending and "still to show" or "already shown")
    else
        db.reminderSession = { loginShown = false, zones = {} }
        Log("login")
    end
    db.reminderSession.reloadAt = 0

    -- Saved variables are written after this, as the UI unloads.
    ZO_PreHook("ReloadUI", function()
        db.reminderSession.reloadAt = GetTimeStamp()
    end)
end

function Reminders.Initialize()
    StartOrContinueSession()

    local name = ACUR.name .. "Reminders"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ZONE_CHANGED, OnZoneChanged)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ANTIQUITIES_UPDATED, OnAntiquitiesUpdated)
end
