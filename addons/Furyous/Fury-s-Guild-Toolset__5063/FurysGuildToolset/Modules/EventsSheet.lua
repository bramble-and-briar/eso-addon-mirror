-- Events, who is who: matches the names on the sheet to accounts, and works out who is in the group,
-- online or missing right now.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Invite = LibFury.Invite
local ROLE_OF_KIND, TRIAL_ALIASES, Norm = Events.ROLE_OF_KIND, Events.TRIAL_ALIASES, Events.Norm

local ROLE_NAME = { [LFG_ROLE_TANK] = GetString(SI_LFGROLE2), [LFG_ROLE_HEAL] = GetString(SI_LFGROLE4), [LFG_ROLE_DPS] = "DPS" }
local NEED_WORDS = { tank = { GetString(SI_FURYSGUILDTOOLSET_TANK_2), GetString(SI_FURYSGUILDTOOLSET_TANKS) },
    heal = { GetString(SI_FURYSGUILDTOOLSET_HEALER_2), GetString(SI_FURYSGUILDTOOLSET_HEALERS) }, dps = { "DPS", "DPS" } }

-- Everyone in your guilds and on your friends list, by Norm(account): { name, status, secs }.
-- Online beats offline when someone is in several guilds.
function Events:BuildIndex()
    local index = {}
    local size = 0
    local function Add(name, status, secs, note)
        local key = Norm(name)
        local known = index[key]
        if not known then
            size = size + 1
            index[key] = { name = name, status = status, secs = secs or 0, notes = note and { note } or {}, ranks = {} }
        else
            if known.status == PLAYER_STATUS_OFFLINE and status ~= PLAYER_STATUS_OFFLINE then
                known.status = status
                known.secs = 0
            elseif status == PLAYER_STATUS_OFFLINE and known.status == PLAYER_STATUS_OFFLINE then
                known.secs = math.min(known.secs, secs or known.secs)
            end
            if note then known.notes[#known.notes + 1] = note end
        end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local name, note, rankIndex, status, secs = GetGuildMemberInfo(guildId, i)
            Add(name, status, secs, note ~= "" and note or nil)
            -- Their rank in each of your guilds, for the Rank column
            local ranks = index[Norm(name)].ranks
            ranks[#ranks + 1] = { guildId = guildId, rank = GetFinalGuildRankName(guildId, rankIndex) }
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status, secs = GetFriendInfo(i)
        Add(name, status, secs)
    end
    self.indexSize = size
    return index
end

-- Who is in your group, by Norm(account): { name, role, cp, online }. You count even when solo.
function Events:BuildGroup()
    local group, count = {}, 0
    local size = GetGroupSize()
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then
            local name = GetUnitDisplayName(tag)
            group[Norm(name)] = { name = name, role = GetGroupMemberSelectedRole(tag), cp = GetUnitChampionPoints(tag),
                online = IsUnitOnline(tag) }
            count = count + 1
        end
    end
    local me = GetDisplayName()
    if not group[Norm(me)] then
        group[Norm(me)] = { name = me, role = GetSelectedLFGRole(), cp = GetUnitChampionPoints("player"), online = true }
        count = count + 1
    end
    return group, count
end

-- The @account for a sign-up: the one you picked, the one written as "Name (@Account)", a match by
-- name, a close match when only one account fits, or the @name as written. Returns account, how
-- ("picked", "post", "name", "guess") or nil.
local GUESS_MIN = 5
function Events:AccountFor(person, index, group)
    local picked = self.sv.map[person.key]
    if picked and picked ~= "" then return picked, "picked" end
    if person.account then return person.account, "post" end
    local keys = { person.key }
    for _, alt in ipairs(person.alts or {}) do keys[#keys + 1] = alt end
    if person.nick then keys[#keys + 1] = Norm(person.nick) end
    -- Someone already in the group wins over a guild member with a matching name.
    for _, key in ipairs(keys) do
        if key ~= "" and group[key] then return group[key].name, "name" end
    end
    for _, key in ipairs(keys) do
        if key ~= "" and index[key] then return index[key].name, "name" end
    end
    local guess = self:Guess(keys, index, group)
    if guess then return guess, "guess" end
    if person.base:sub(1, 1) == "@" and not person.base:find(" ", 1, true) then return person.base, "post" end
    return nil
end

-- The one member whose account name holds this key, or false when none or several do.
local function GuessOne(key, index, group)
    local hit, many = nil, false
    local function Try(accountKey, name)
        if accountKey:find(key, 1, true) then
            if hit and hit ~= name then many = true end
            hit = name
        end
    end
    for accountKey, member in pairs(group) do Try(accountKey, member.name) end
    if not hit then
        for accountKey, entry in pairs(index) do
            Try(accountKey, entry.name)
            if many then break end
        end
    end
    return hit and not many and hit or false
end

-- The one account whose name holds one of the keys ("bearoftamriel" ->
-- @TheBearOfTamriel). nil when none or several fit. Remembered for a minute per key.
function Events:Guess(keys, index, group)
    local cache = self.guessCache
    if not cache or GetTimeStamp() - cache.at >= 60 or cache.size ~= self.indexSize then
        cache = { size = self.indexSize, at = GetTimeStamp(), found = {} }
        self.guessCache = cache
    end
    for _, key in ipairs(keys) do
        local found = #key >= GUESS_MIN and cache.found[key]
        if found == nil then
            found = GuessOne(key, index, group)
            cache.found[key] = found
        end
        if found then return found end
    end
    return nil
end

-- Up to four accounts that look like this Discord name, for the right-click menu.
local function NotesHold(notes, key)
    for _, note in ipairs(notes) do
        if Norm(note):find(key, 1, true) then return true end
    end
    return false
end

function Events:Suggestions(person, index)
    local found, seen = {}, {}
    local keys = { person.key }
    if person.nick then keys[#keys + 1] = Norm(person.nick) end
    local function Try(name)
        if #found < 4 and not seen[name] then
            seen[name] = true
            found[#found + 1] = name
        end
    end
    for _, key in ipairs(keys) do
        local pool = #key >= 4 and index or {}
        for accountKey, entry in pairs(pool) do
            if accountKey:find(key, 1, true) or (#accountKey >= 4 and key:find(accountKey, 1, true)) then
                Try(entry.name)
            end
        end
        for _, entry in pairs(pool) do
            if NotesHold(entry.notes, key) then Try(entry.name) end
        end
    end
    table.sort(found)
    return found
end

-- note: added to the chat line, like " (checked: in nUber, online)".
function Events:SetAccount(person, account, note)
    self.cache = nil
    account = U.NormalizeName(account)
    -- "" too: NormalizeName leaves an empty name empty (Forget used to save "").
    if account == "" or account == "@" then
        self.sv.map[person.key] = nil
        U.Print(GetString(SI_FURYSGUILDTOOLSET_FORGOT_THE_ACCOUNT_FOR), person.base)
    else
        self.sv.map[person.key] = account
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NOW_MATCHED_TO), person.base, account, note or "")
    end
    GT.Report:RefreshIfShown()
end

-- The state of the event right now

local function StatusText(info, entry)
    if info.inGroup then
        local text = GetString(SI_FURYSGUILDTOOLSET_IN_GROUP)
        if entry.role and info.groupRole ~= LFG_ROLE_INVALID and info.groupRole ~= entry.role then
            text = string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GROUP_AS), ROLE_NAME[info.groupRole] or "?")
        end
        if not info.online then text = text .. GetString(SI_FURYSGUILDTOOLSET_DISCONNECTED) end
        return text
    end
    if not info.account then return GetString(SI_FURYSGUILDTOOLSET_NO_ACCOUNT_MATCHED_RIGHT_CLICK_TO) end
    if not info.status then return GetString(SI_FURYSGUILDTOOLSET_NOT_IN_YOUR_GUILDS_OR_FRIENDS) end
    if info.status == PLAYER_STATUS_OFFLINE then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_OFFLINE_FOR), U.FormatDuration(info.secs))
    end
    if info.status == PLAYER_STATUS_AWAY then
        return GetString(SI_FURYSGUILDTOOLSET_ONLINE_AWAY_NOT_IN_GROUP)
    end
    if info.status == PLAYER_STATUS_DO_NOT_DISTURB then
        return GetString(SI_FURYSGUILDTOOLSET_ONLINE_BUSY_NOT_IN_GROUP)
    end
    return GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOT_IN_GROUP)
end

-- Everything the tab and the buttons need: one entry per sign-up, the walk-ins, counts and
-- open slots. Built fresh each time (group and online status change all the time).
function Events:State()
    local ev = self.sv.event
    if not ev then return nil end
    -- The tab title, summary and rows all ask in the same refresh: build it once per frame.
    local frame = GetFrameTimeMilliseconds()
    if self.cache and self.cacheFrame == frame and self.cache.ev == ev then return self.cache end
    local state = self:BuildState(ev)
    self.cache, self.cacheFrame = state, frame
    return state
end

function Events:BuildState(ev)
    -- Read the CP again every time, so a post pasted with an older version gets it too.
    ev.minCP = ev.cpTag or Events.FindCP(table.concat(ev.desc, "\n"))
    local index = self:BuildIndex()
    local group, groupCount = self:BuildGroup()
    local state = { ev = ev, entries = {}, walkIns = {}, missing = {}, open = {}, here = {}, groupCount = groupCount, index = index }
    local matched = {}
    local roleCount = {}
    for _, member in pairs(group) do roleCount[member.role] = (roleCount[member.role] or 0) + 1 end

    for _, section in ipairs(ev.sections) do
        state.here[section] = 0
        for _, person in ipairs(section.people) do
            local account, how = self:AccountFor(person, index, group)
            local key = account and Norm(account) or nil
            local member = key and group[key] or nil
            local known = key and index[key] or nil
            local info = {
                person = person, section = section, account = account, how = how,
                inGroup = member ~= nil, groupRole = member and member.role or nil, cp = member and member.cp or nil,
                online = member and member.online or nil,
                status = known and known.status or nil, secs = known and known.secs or 0,
            }
            info.statusText = StatusText(info, { role = ROLE_OF_KIND[section.wait or section.kind] })
            if key then matched[key] = true end
            if member then state.here[section] = state.here[section] + 1 end
            state.entries[#state.entries + 1] = info
            if not member and section.kind ~= "standby" and section.kind ~= "out" then
                state.missing[#state.missing + 1] = info
            end
        end
    end

    for key, member in pairs(group) do
        if not matched[key] then
            state.walkIns[#state.walkIns + 1] = { account = member.name, inGroup = true, groupRole = member.role, cp = member.cp,
                online = member.online }
        end
    end
    table.sort(state.walkIns, function(a, b) return a.account < b.account end)

    -- Two counts of open slots: openSignup: the sign-up slots nobody has taken.
    local walkInRole = {}
    for _, info in ipairs(state.walkIns) do walkInRole[info.groupRole] = (walkInRole[info.groupRole] or 0) + 1 end
    local maxOf, signedOf = {}, {}
    local anyMax, anySigned = 0, 0
    for _, section in ipairs(ev.sections) do
        if section.max then
            if ROLE_OF_KIND[section.kind] then
                maxOf[section.kind] = (maxOf[section.kind] or 0) + section.max
                signedOf[section.kind] = (signedOf[section.kind] or 0) + #section.people
            elseif section.kind == "any" then
                anyMax = anyMax + section.max
                anySigned = anySigned + #section.people
            end
        end
    end
    state.openSignup, state.openNow = {}, {}
    for kind, max in pairs(maxOf) do
        local role = ROLE_OF_KIND[kind]
        state.openSignup[kind] = math.max(0, max - signedOf[kind] - (walkInRole[role] or 0))
        state.openNow[kind] = math.max(0, max - (roleCount[role] or 0))
    end
    if anyMax > 0 then
        state.openSignup.any = math.max(0, anyMax - anySigned - #state.walkIns)
        state.openNow.any = math.max(0, anyMax - groupCount)
    end
    -- Which one fits now: replacements from the time the group forms (start time minus the
    -- "forms up" minutes in the settings), sign-ups before that or when the time can't be read.
    state.startTs = Events.StartTime(ev.time)
    state.formUpTs = state.startTs and (state.startTs - (self.sv.formUpMinutes or 15) * 60)
    state.mode = (state.formUpTs and GetTimeStamp() >= state.formUpTs) and "now" or "signup"
    state.open = state.mode == "now" and state.openNow or state.openSignup
    state.roleCount = roleCount
    return state
end

-- "1 tank, 2 healers, 7 DPS", or "" when no section has a limit. open: state.openSignup or
-- state.openNow (default: the one that fits now).
function Events:NeedText(state, open)
    open = open or state.open
    local parts = {}
    for _, kind in ipairs({ "tank", "heal", "dps" }) do
        local n = open[kind]
        if n and n > 0 then
            parts[#parts + 1] = string.format("%d %s", n, NEED_WORDS[kind][n == 1 and 1 or 2])
        end
    end
    if open.any and open.any > 0 then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_MORE), open.any)
    end
    return table.concat(parts, ", ")
end

-- "3d 4h 30m from now", "starting now" or "started 10m ago": the same for everyone, whatever their
-- time zone. Counted when the text is made.
local function Relative(ts)
    local diff = ts - GetTimeStamp()
    local secs = math.abs(diff)
    if secs < 60 then return GetString(SI_FURYSGUILDTOOLSET_STARTING_NOW) end
    local days, hours, minutes = math.floor(secs / 86400), math.floor(secs % 86400 / 3600), math.floor(secs % 3600 / 60)
    local parts = {}
    if days > 0 then parts[#parts + 1] = days .. "d" end
    if hours > 0 then parts[#parts + 1] = hours .. "h" end
    if minutes > 0 then parts[#parts + 1] = minutes .. "m" end
    local text = table.concat(parts, " ")
    return string.format(GetString(diff > 0 and SI_FURYSGUILDTOOLSET_TIME_FROM_NOW or SI_FURYSGUILDTOOLSET_STARTED_TIME_AGO), text)
end

-- The trial the post names (full name like "Rockgrove", or a short name like vRG), as "vRG" (or "nRG"
-- for Normal, read the same way as the Group Finder listing).
local function TrialTag(ev)
    local titleFlat = Norm(zo_strlower(ev.title or ""))
    local flat = Norm(zo_strlower((ev.title or "") .. "\n" .. table.concat(ev.desc or {}, "\n")))
    local veteran, aliases = Events.WantsVeteran(ev)
    local code, at
    for short, full in pairs(TRIAL_ALIASES) do
        local pos = flat:find(full, 1, true)
        if pos and (not at or pos < at) then code, at = short, pos end
        for _, seen in ipairs(aliases) do
            if seen == full and not code then code = short end
        end
    end
    if not code or titleFlat:find(TRIAL_ALIASES[code], 1, true) then return nil end
    local tag = (veteran and "v" or "n") .. zo_strupper(code)
    for word in zo_strlower(ev.title or ""):gmatch("%a+") do
        if word == zo_strlower(tag) then return nil end
    end
    return tag
end
Events.TrialTag = TrialTag

function Events:Values(state, name, open)
    local ev = state.ev
    local need = self:NeedText(state, open)
    local tag = TrialTag(ev)
    local title = Events.ShownName(ev.title)
    return {
        event = tag and string.format("%s (%s)", title, tag) or title, time = state.startTs and Relative(state.startTs)
            or Events.ChatTime(ev) or "now", date = Events.ChatTime(ev) or "", me = GetDisplayName(), name = name or "",
        need = need ~= "" and need or GetString(SI_FURYSGUILDTOOLSET_MORE_PEOPLE),
        cp = (ev.minCP or 0) > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_CP_2), ev.minCP) or "",
        code = Invite:Code(),
    }
end

-- For the other events files.
Events.ROLE_NAME, Events.NEED_WORDS = ROLE_NAME, NEED_WORDS
