Notefinder = { name = "Notefinder" }
local NF = Notefinder

local MAX_LOG = 300            -- all console addons share one small memory pool
local MAX_SAVED_BYTES = 1800   -- a saved string of 2000 bytes or more corrupts a console save
local MAX_KNOWN_MEMBERS = 600
local OWN_EDIT_WINDOW_S = 30
local MAX_POSSIBLE = 20
local JUST_LOGGED_OFF_S = 60   -- a live change may arrive just after its editor logs off

local ownEdits = {}   -- [guildId][lowercase member] = { note, time }: edits this client just sent
local scanned = {}    -- [guildId] = true once the roster was compared this session
local scanQueued = false

function NF.Trim(text)
    return text:match("^%s*(.-)%s*$")
end

function NF.Normalize(text)
    text = tostring(text or ""):gsub("\r\n?", "\n")
    if #text > MAX_SAVED_BYTES then
        local cut = MAX_SAVED_BYTES
        -- Step back over UTF-8 continuation bytes so a character is never split.
        while cut > 0 and text:byte(cut + 1) >= 128 and text:byte(cut + 1) < 192 do
            cut = cut - 1
        end
        text = text:sub(1, cut)
    end
    return text
end

-- Seconds to add to UTC for local time, to the nearest quarter hour. The result is kept
-- between UTC-10 (Hawaii) and UTC+13 (New Zealand summer), as 24 hours apart looks the same.
local function GetLocalOffset()
    local offset = GetSecondsSinceMidnight() - GetTimeStamp() % 86400
    offset = math.floor(offset / 900 + 0.5) * 900
    if offset >= 50400 then
        offset = offset - 86400
    elseif offset < -36000 then
        offset = offset + 86400
    end
    return offset
end

-- Returns "2027-01-31", "18:05:09" in local time. os.date is used when the client has it.
function NF.FormatTime(timestamp)
    if type(os) == "table" and type(os.date) == "function" then
        return os.date("%Y-%m-%d", timestamp), os.date("%H:%M:%S", timestamp)
    end
    local localTime = timestamp + GetLocalOffset()
    local secondOfDay = localTime % 86400
    -- Days since 1970 to a calendar date, counting years from March so leap days come last.
    local z = (localTime - secondOfDay) / 86400 + 719468
    local era = math.floor(z / 146097)
    local dayOfEra = z - era * 146097
    local yearOfEra = math.floor((dayOfEra - math.floor(dayOfEra / 1460)
        + math.floor(dayOfEra / 36524) - math.floor(dayOfEra / 146096)) / 365)
    local dayOfYear = dayOfEra - (365 * yearOfEra + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100))
    local shifted = math.floor((5 * dayOfYear + 2) / 153)
    local day = dayOfYear - math.floor((153 * shifted + 2) / 5) + 1
    local month = shifted < 10 and shifted + 3 or shifted - 9
    local year = yearOfEra + era * 400 + (month <= 2 and 1 or 0)
    return string.format("%04d-%02d-%02d", year, month, day),
        string.format("%02d:%02d:%02d", math.floor(secondOfDay / 3600),
            math.floor(secondOfDay % 3600 / 60), math.floor(secondOfDay % 60))
end

-- ESO has no "officer" flag because ranks are customisable. Notes must be readable, and the
-- rank must either edit notes or read officer chat.
function NF.IsOfficer(guildId)
    return DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_NOTE_READ)
        and (DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_NOTE_EDIT)
            or DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_OFFICER_CHAT_READ))
end

-- The game does not say who edited a note. An editor has to hold the edit permission and have
-- been online at some point since `since`, so list everyone who fits: online now, or logged
-- off after that time. Members set to "appear offline" can be missed, so the rest are counted.
local function GetPossibleEditors(guildId, since)
    local possible, othersCount = {}, 0
    local me, now = GetDisplayName(), GetTimeStamp()
    for i = 1, GetNumGuildMembers(guildId) do
        local name, _, rankIndex, status, secsSinceLogoff = GetGuildMemberInfo(guildId, i)
        if name ~= me and DoesGuildRankHavePermission(guildId, rankIndex, GUILD_PERMISSION_NOTE_EDIT) then
            local isOnline = status ~= PLAYER_STATUS_OFFLINE
            local lastOn = now - math.floor(secsSinceLogoff or 0)
            if isOnline or lastOn >= since then
                possible[#possible + 1] = {
                    name = name,
                    rank = GetFinalGuildRankName(guildId, rankIndex),
                    lastOn = not isOnline and lastOn or nil,
                }
            else
                othersCount = othersCount + 1
            end
        end
    end
    -- Online first, then whoever logged off most recently.
    table.sort(possible, function(a, b)
        local aOn, bOn = a.lastOn or math.huge, b.lastOn or math.huge
        if aOn ~= bOn then return aOn > bOn end
        return a.name < b.name
    end)
    local notListed = 0
    while #possible > MAX_POSSIBLE do
        table.remove(possible)
        notListed = notListed + 1
    end
    return possible, othersCount, notListed
end

-- Short form for alerts.
function NF.EditorText(entry)
    if entry.editor then
        return entry.editor .. (entry.fromTag and " (from note tag)" or "")
    elseif entry.possible and #entry.possible > 0 then
        local names = {}
        for i = 1, math.min(3, #entry.possible) do
            names[i] = entry.possible[i].name
        end
        local more = #entry.possible - #names + (entry.notListed or 0)
        return "not reported, possibly " .. table.concat(names, ", ") .. (more > 0 and " and " .. more .. " more" or "")
    end
    return "unknown"
end

-- When a possible editor was online, as known at the time of the change.
function NF.EditorStatusText(entry, editor)
    if editor.lastOn then
        return "Logged off " .. table.concat({ NF.FormatTime(editor.lastOn) }, " ")
    elseif entry.since then
        return "Online when you returned"
    end
    return "Online when the note changed"
end

function NF.TimeText(entry)
    local time = table.concat({ NF.FormatTime(entry.time) }, " ")
    if entry.since then
        return "between " .. table.concat({ NF.FormatTime(entry.since) }, " ") .. " and " .. time
    end
    return time
end

local function Print(text)
    CHAT_ROUTER:AddSystemMessage("[Notefinder] " .. text)
end

local function Notify(text)
    if NF.sv.alerts then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
        Print(text)
    end
end

local function AddEntry(entry)
    local log = NF.sv.log
    log[#log + 1] = entry
    while #log > MAX_LOG do
        table.remove(log, 1)
    end
    NF.RefreshScreen()
end

local function RemoveFormerMembers(saved, current)
    local count = 0
    for _ in pairs(saved.notes) do count = count + 1 end
    if count <= MAX_KNOWN_MEMBERS then return end
    for name in pairs(saved.notes) do
        if current[name] == nil then saved.notes[name] = nil end
    end
end

-- Compares the roster with the last saved copy. This finds edits made while offline.
-- A member who is not in the saved copy is only remembered, not reported: the roster may
-- have been partly loaded last time.
local function ScanGuild(guildId)
    local guildName = GetGuildName(guildId)
    local count = GetNumGuildMembers(guildId)
    if guildName == "" or count == 0 or not NF.IsOfficer(guildId) then return end

    local current, hasAnyNote = {}, false
    for i = 1, count do
        local name, note = GetGuildMemberInfo(guildId, i)
        if name ~= "" then
            current[name] = NF.Normalize(note)
            hasAnyNote = hasAnyNote or current[name] ~= ""
        end
    end

    local now = GetTimeStamp()
    local saved = NF.sv.guilds[guildId]
    if not saved then
        NF.sv.guilds[guildId] = { notes = current, lastSeen = now }
        scanned[guildId] = true
        return
    end

    -- Every note blank at once means the roster has not finished loading, not a mass wipe.
    if not hasAnyNote then
        local hadNotes = 0
        for _, note in pairs(saved.notes) do
            if note ~= "" then hadNotes = hadNotes + 1 end
        end
        if hadNotes > 1 then return end
    end

    local changes = 0
    local possible, othersCount, notListed -- the same for every change in this scan
    for name, note in pairs(current) do
        local before = saved.notes[name]
        saved.notes[name] = note
        if before and before ~= note then
            changes = changes + 1
            local editor = NF.ReadTag(note, name)
            local entry = {
                guildId = guildId, guildName = guildName, member = name,
                before = before, after = note, time = now, since = saved.lastSeen,
                editor = editor, fromTag = editor and true or nil,
            }
            if not editor then
                if not possible then
                    possible, othersCount, notListed = GetPossibleEditors(guildId, saved.lastSeen)
                end
                entry.possible, entry.othersCount, entry.notListed = possible, othersCount, notListed
            end
            AddEntry(entry)
        end
    end
    RemoveFormerMembers(saved, current)
    saved.lastSeen = now
    scanned[guildId] = true
    if changes > 0 then
        Notify(string.format("%s: %d member note(s) changed while you were away", guildName, changes))
    end
end

local function QueueScan()
    if scanQueued then return end
    scanQueued = true
    -- Well after arrival, when every addon is busy and the roster may still be loading.
    zo_callLater(function()
        scanQueued = false
        for i = 1, GetNumGuilds() do
            ScanGuild(GetGuildId(i))
        end
    end, 8000)
end

local function OnNoteChanged(_, guildId, member, note)
    if not NF.IsOfficer(guildId) then return end
    note = NF.Normalize(note)

    local now = GetTimeStamp()
    local saved = NF.sv.guilds[guildId]
    local before
    if saved then
        before = saved.notes[member]
        if before == note then return end
        saved.notes[member] = note
    end

    local entry = {
        guildId = guildId, guildName = GetGuildName(guildId), member = member,
        before = before, after = note, time = now,
    }
    local key = zo_strlower(member)
    local own = ownEdits[guildId] and ownEdits[guildId][key]
    if own and now - own.time <= OWN_EDIT_WINDOW_S and NF.Trim(own.note) == NF.Trim(note) then
        entry.editor = GetDisplayName()
        ownEdits[guildId][key] = nil
    else
        entry.editor = NF.ReadTag(note, member)
        if entry.editor then
            entry.fromTag = true
        else
            entry.possible, entry.othersCount, entry.notListed =
                GetPossibleEditors(guildId, now - JUST_LOGGED_OFF_S)
        end
    end
    AddEntry(entry)
    Notify(string.format("%s: note of %s changed. Editor: %s", entry.guildName, member, NF.EditorText(entry)))
end

-- Runs just before the game sends a note this player edited. Returns the text to send.
local function PrepareOwnEdit(guildId, memberIndex, note)
    local member, oldNote = GetGuildMemberInfo(guildId, memberIndex)
    local tooLong
    if NF.sv.tagEdits then
        note, tooLong = NF.AddTag(note, oldNote, member)
    end
    ownEdits[guildId] = ownEdits[guildId] or {}
    ownEdits[guildId][zo_strlower(member)] = { note = NF.Normalize(note), time = GetTimeStamp() }
    if tooLong then
        Print("This note is too long to add your tag, so it was saved without one.")
    end
    return note
end

local function WrapSetNote()
    local original = SetGuildMemberNote
    SetGuildMemberNote = function(guildId, memberIndex, note, ...)
        -- A fault in this addon must never stop the player's edit from being saved.
        local ok, prepared = pcall(PrepareOwnEdit, guildId, memberIndex, note)
        return original(guildId, memberIndex, ok and prepared or note, ...)
    end
end

-- Keeps the "changed between" range tight for the next login.
local function UpdateLastSeen()
    for guildId in pairs(scanned) do
        local saved = NF.sv.guilds[guildId]
        if saved and NF.IsOfficer(guildId) then
            saved.lastSeen = GetTimeStamp()
        end
    end
end

function NF.ToggleSetting(key)
    NF.sv[key] = not NF.sv[key]
    NF.RefreshScreen()
end

local function OnSlashCommand(args)
    args = NF.Trim(args or ""):lower()
    if args == "alerts" then
        NF.ToggleSetting("alerts")
        Print("Alerts: " .. (NF.sv.alerts and "on" or "off"))
    elseif args == "tag" then
        NF.ToggleSetting("tagEdits")
        Print("Tag my note edits: " .. (NF.sv.tagEdits and "on" or "off"))
    elseif IsInGamepadPreferredMode() then
        NF.ShowScreen()
    else
        Print("The Notefinder screen needs gamepad mode.")
    end
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= NF.name then return end
    EVENT_MANAGER:UnregisterForEvent(NF.name, EVENT_ADD_ON_LOADED)

    NF.sv = ZO_SavedVars:NewAccountWide("NotefinderSavedVars", 1, GetWorldName(), {
        alerts = true, tagEdits = false, guilds = {}, log = {},
    })

    WrapSetNote()
    SLASH_COMMANDS["/notefinder"] = OnSlashCommand
    NF.InitScreen()

    local function Register(event, callback)
        EVENT_MANAGER:RegisterForEvent(NF.name, event, callback)
    end
    Register(EVENT_GUILD_MEMBER_NOTE_CHANGED, OnNoteChanged)
    Register(EVENT_PLAYER_ACTIVATED, QueueScan)
    Register(EVENT_GUILD_DATA_LOADED, QueueScan)
    Register(EVENT_GUILD_PLAYER_RANK_CHANGED, QueueScan)
    Register(EVENT_GUILD_RANKS_CHANGED, QueueScan)
    Register(EVENT_GUILD_SELF_JOINED_GUILD, QueueScan)
    Register(EVENT_GUILD_MEMBER_ADDED, QueueScan)
    Register(EVENT_GUILD_SELF_LEFT_GUILD, function(_, _, _, guildId)
        NF.sv.guilds[guildId] = nil
        scanned[guildId] = nil
    end)
    Register(EVENT_GUILD_MEMBER_REMOVED, function(_, guildId, member)
        local saved = NF.sv.guilds[guildId]
        if saved then saved.notes[member] = nil end
    end)
    EVENT_MANAGER:RegisterForUpdate(NF.name, 60000, UpdateLastSeen)
end

EVENT_MANAGER:RegisterForEvent(NF.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
