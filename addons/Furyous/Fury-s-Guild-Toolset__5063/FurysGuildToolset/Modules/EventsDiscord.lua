-- Events, Discord text: Discord takes headers, bold, emoji shortcodes, timestamps and up to 2000
-- characters. The text stays plain ASCII so the game's text box keeps it. Also the ESO Logs description.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local ROLE_OF_KIND, TRIAL_ALIASES, Norm = Events.ROLE_OF_KIND, Events.TRIAL_ALIASES, Events.Norm
local Printable = Events.Printable

local DISCORD_MAX = 2000
local DISCORD_EMOJI = { tank = ":shield:", heal = ":green_heart:", dps = ":crossed_swords:", any = ":busts_in_silhouette:",
    standby = ":hourglass:" }
local DISCORD_ROLE = { tank = { "Tank", "Tanks" }, heal = { "Healer", "Healers" }, dps = { "DPS", "DPS" } }

-- Names and titles can hold * _ ~ ` | > that Discord would read as formatting.
local function DiscordEscape(text)
    return (tostring(text or ""):gsub("([%*_~`|>\\])", "\\%1"))
end

-- "<t:1795470000:F> (<t:1795470000:R>)": Discord shows the date and "in 2 hours" in each
-- reader's own time zone. The post's own text when the time can't be read.
local function DiscordWhen(state, style)
    if state.startTs then
        return string.format("<t:%d:%s> (<t:%d:R>)", state.startTs, style or "F", state.startTs)
    end
    return state.ev.time and DiscordEscape(state.ev.time) or nil
end

-- One line per role with a limit: ":shield: **Tanks:** 1 open (1/2 signed up)" or
-- ":green_heart: **Healers:** full :white_check_mark:". Nothing when no section has a limit.
local function DiscordOpenLines(state, open, now)
    local maxOf = {}
    for _, section in ipairs(state.ev.sections) do
        if section.max and (ROLE_OF_KIND[section.kind] or section.kind == "any") then
            maxOf[section.kind] = (maxOf[section.kind] or 0) + section.max
        end
    end
    local lines = {}
    for _, kind in ipairs({ "tank", "heal", "dps", "any" }) do
        local n = open[kind]
        if n and maxOf[kind] then
            local label = kind == "any" and (GetString(SI_FURYSGUILDTOOLSET_SPOTS)) or DISCORD_ROLE[kind][2]
            -- Taken = the limit minus the open slots, so walk-ins in your group count too.
            local count = string.format("(%d/%d %s)", math.max(0, maxOf[kind] - n), maxOf[kind], now
                and (GetString(SI_FURYSGUILDTOOLSET_HERE_2)) or GetString(SI_FURYSGUILDTOOLSET_TAKEN_2))
            if n > 0 and kind ~= "any" then
                -- "@Tank" pings the server's Tank role when the message is sent. Outside the ** so
                -- Discord reads it as a mention. Only open roles ping.
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_2), DISCORD_EMOJI[kind], DISCORD_ROLE[kind][1], n,
                    count)
            elseif n > 0 then
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OPEN_3), DISCORD_EMOJI[kind], label, n, count)
            else
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_FULL_WHITE_CHECK_MARK), DISCORD_EMOJI[kind], label, count)
            end
        end
    end
    return lines
end

-- A sign-up's Discord name as a mention, "@Furyous", so Discord pings them when the message is sent.
-- Names on Sesh sheets have no @, so one is added. Not escaped: Discord usernames use "_" and "." and
-- an escaped name would not ping.
local function DiscordMention(person)
    local name = Trimmed(person.base or ""):gsub("^@+", "")
    if name == "" then return "" end
    return "@" .. name
end

-- A sheet role as a Discord role mention, "@MT". Standby / Tentative / Absent and Attending aren't
-- roles: nil.
local NOT_DISCORD_ROLES = { attending = true, attendees = true, ["sign-up"] = true, ["sign-ups"] = true, signups = true }
local function DiscordRoleTag(section)
    if section.kind == "standby" or section.kind == "out" then return nil end
    local name = Trimmed(section.name or ""):gsub("^@+", "")
    if name == "" or NOT_DISCORD_ROLES[zo_strlower(name)] then return nil end
    return "@" .. name
end

-- ":shield: **Tank (1/2):** @Furyous, @Marth Wolf", one line per section that isn't "out" (or
-- an empty standby).
-- withNames false gives counts only (for a long roster that would pass Discord's limit).
local function DiscordRoster(state, withNames)
    local lines = {}
    for _, section in ipairs(state.ev.sections) do
        if section.kind ~= "out" and not (section.kind == "standby" and #section.people == 0) then
            local count = section.max and string.format("%d/%d", #section.people, section.max) or tostring(#section.people)
            local tag = DiscordRoleTag(section)
            local line = tag and string.format("%s %s **(%s)**", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", tag, count)
                or string.format("%s **%s (%s)**", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", DiscordEscape(section.name),
                    count)
            local names = {}
            for _, person in ipairs(withNames and section.people or {}) do names[#names + 1] = DiscordMention(person) end
            if #names > 0 then line = line .. ": " .. table.concat(names, ", ") end
            lines[#lines + 1] = line
        end
    end
    return lines
end

-- A message for the missing sign-ups and no one else. Signed up, not in your group, not Standby /
-- Absent (state.missing). Names as @mentions so Discord pings them.
function Events:MissingText(state)
    local names, seen = {}, {}
    for _, info in ipairs(state.missing) do
        local name = DiscordMention(info.person)
        if name ~= "" and not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    local lines = { table.concat(names, " ") }
    local when = DiscordWhen(state, "t")
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_SIGNED_UP_FOR_WE_RE), DiscordEscape(state.ev.title), when
        and (" " .. when) or "")
    return table.concat(lines, "\n")
end

-- Once the group forms, a short role pings its waitlist, and Standby (any role) is pinged when any
-- role is short. Only people not in your group yet.
local function DiscordBackupLines(state, open, withNames)
    local waitOf, flex = {}, {}
    for _, info in ipairs(state.entries) do
        local section = info.section
        if not info.inGroup then
            if section.wait and open[section.wait] and open[section.wait] > 0 then
                waitOf[section.wait] = waitOf[section.wait] or {}
                table.insert(waitOf[section.wait], info.person)
            elseif section.flex then
                flex[#flex + 1] = info.person
            end
        end
    end
    local function Names(people)
        if not withNames then
            return string.format(GetString(#people == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY),
                #people)
        end
        local names = {}
        for _, person in ipairs(people) do names[#names + 1] = DiscordMention(person) end
        return table.concat(names, ", ")
    end
    local lines = {}
    for _, kind in ipairs({ "tank", "heal", "dps", "any" }) do
        if waitOf[kind] then
            local label = kind == "any" and (GetString(SI_FURYSGUILDTOOLSET_WAITLIST_2))
                or string.format(GetString(SI_FURYSGUILDTOOLSET_ROLE_WAITLIST), DISCORD_ROLE[kind][1])
            lines[#lines + 1] = string.format("> :hourglass: **%s:** %s", label, Names(waitOf[kind]))
        end
    end
    local short = false
    for _, n in pairs(open) do if n > 0 then short = true end end
    if short and #flex > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HOURGLASS_STANDBY_ANY_ROLE), Names(flex))
    end
    if #lines > 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NEXT_IN_LINE_LOG) end
    return lines
end

local function SignedUp(ev)
    local signed = 0
    for _, section in ipairs(ev.sections) do
        if section.kind ~= "standby" and section.kind ~= "out" then signed = signed + #section.people end
    end
    return signed
end

function Events:DiscordText(state, mode, withNames)
    if mode == "missing" then return self:MissingText(state) end
    local ev = state.ev
    local title = DiscordEscape(ev.title)
    local when = DiscordWhen(state, mode == "now" and "t" or "F")
    local lines = {}
    if mode == "signup" then
        local open = state.openSignup
        lines[#lines + 1] = "## :crossed_swords: " .. title
        if when then lines[#lines + 1] = ":calendar: " .. when end
        if (ev.minCP or 0) > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STAR_CP), ev.minCP)
        end
        lines[#lines + 1] = ""
        if next(open) == nil then
            -- No section has a limit (Attendees only): there's always room (it used to say every slot
            -- was taken).
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SPARKLES_ROOM_FOR_MORE_SIGNED_UP), SignedUp(ev))
        elseif self:NeedText(state, open) == "" then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERY_SLOT_IS)
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SIGN_UP_AS_STANDBY_IF_YOU)
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_MEGA_STILL_OPEN)
            for _, line in ipairs(DiscordOpenLines(state, open, false)) do lines[#lines + 1] = line end
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CLIPBOARD_SIGNED_UP)
        for _, line in ipairs(DiscordRoster(state, withNames)) do lines[#lines + 1] = line end
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_POINT_RIGHT_SIGN_UP_ON_THE)
    else
        local open = state.openNow
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ROTATING_LIGHT_IS_FORMING_UP_NOW), title)
        if when then lines[#lines + 1] = ":alarm_clock: " .. when end
        if (ev.minCP or 0) > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_STAR_CP), ev.minCP)
        end
        lines[#lines + 1] = ""
        if #state.missing > 0 then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_MAG_STILL_MISSING)
            -- One line per section: "> :shield: **Tank:** sshogrin".
            local order, namesOf = {}, {}
            for _, info in ipairs(state.missing) do
                local section = info.section
                order[#order + 1] = not namesOf[section] and section or nil
                namesOf[section] = namesOf[section] or {}
                local names = namesOf[section]
                names[#names + 1] = DiscordMention(info.person)
            end
            for _, section in ipairs(order) do
                local names = namesOf[section]
                local tag = DiscordRoleTag(section)
                lines[#lines + 1] = string.format("> %s %s %s", DISCORD_EMOJI[section.kind] or ":small_blue_diamond:", tag and (tag .. ":")
                    or ("**" .. DiscordEscape(section.name) .. ":**"),
                    withNames and table.concat(names, ", ")
                        or string.format(GetString(#names == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY),
                            #names))
            end
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_ARE_YOU_COMING_LOG_IN_AND)
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_EVERYONE_WHO_SIGNED)
        end
        lines[#lines + 1] = ""
        if next(open) == nil then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SOS_ROOM_FOR_MORE)
        elseif self:NeedText(state, open) ~= "" then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SOS_NEED_NOW)
            for _, line in ipairs(DiscordOpenLines(state, open, true)) do lines[#lines + 1] = line end
            for _, line in ipairs(DiscordBackupLines(state, open, withNames)) do lines[#lines + 1] = line end
        else
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_WHITE_CHECK_MARK_THE_GROUP_IS)
        end
        if next(open) == nil or self:NeedText(state, open) ~= "" then
            lines[#lines + 1] = ""
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_POINT_RIGHT_WHISPER_IN_GAME_FOR),
                DiscordEscape(GetDisplayName()))
        end
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_UPDATED_T_R), GetTimeStamp())
    return table.concat(lines, "\n")
end

function Events:CopyForDiscord(mode)
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    mode = mode or state.mode
    if mode == "missing" and #state.missing == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_EVERYONE_WHO_SIGNED_UP_IS_IN))
        return
    end
    local text = self:DiscordText(state, mode, true)
    -- A long roster: counts instead of names, so the message fits one Discord post.
    if #text > DISCORD_MAX then text = self:DiscordText(state, mode, false) end
    local Report = GT.Report
    Report.exportParts = { text }
    Report.exportTitle = GetString(SI_LIBFURY_W_COPY_FOR_DISCORD)
    Report.exportTitles = nil
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_DISCORD_MESSAGE_IS_IN_THE))
end

-- Copy for ESO Logs. One line for the Archon app's "description for the report" box, in the form he
-- types by hand: "vLC Friday Fun Run with nUber".

-- "vLC" for the trial you are in now, else for the trial the sheet names; nil when neither.
function Events:TrialShortName(ev)
    local zoneKey = Norm(zo_strformat("<<C:1>>", GetZoneNameById(GetZoneId(GetUnitZoneIndex("player")))))
    for short, key in pairs(TRIAL_ALIASES) do
        if key == zoneKey then
            local veteran = GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN
            return (veteran and "v" or "n") .. zo_strupper(short)
        end
    end
    local veteran, aliases = Events.WantsVeteran(ev)
    if aliases[1] then
        for short, key in pairs(TRIAL_ALIASES) do
            if key == aliases[1] then return (veteran and "v" or "n") .. zo_strupper(short) end
        end
    end
    return nil
end

function Events:EsoLogsText(state)
    local ev = state.ev
    -- The sesh title, without emoji (4-byte UTF-8) or extra spaces.
    local title = zo_strtrim((Printable(ev.title):gsub("%s+", " ")))
    if title == "" or title == "Sign-up sheet" then title = "Trial" end
    -- The trial in front, unless the title already starts with one ("vLC ...").
    local first = zo_strlower(title:match("^(%a+)") or "")
    local named = (first:sub(1, 1) == "v" or first:sub(1, 1) == "n") and TRIAL_ALIASES[first:sub(2)]
    local short = not named and self:TrialShortName(ev)
    if short then title = short .. " " .. title end
    -- Guild: the first guild ticked for Advertise in the Events settings, unless the title names it.
    for i = 1, GetNumGuilds() do
        local guildId = GetGuildId(i)
        if self.sv.adGuilds[guildId] then
            local guildName = U.GuildName(guildId)
            if not zo_strlower(title):find(zo_strlower(guildName), 1, true) then
                title = title .. " with " .. guildName
            end
            break
        end
    end
    return title
end

function Events:CopyForEsoLogs()
    local state = self:State()
    if not state then U.Print(GetString(SI_FURYSGUILDTOOLSET_PASTE_A_SIGN_UP_SHEET_FIRST)); return end
    local Report = GT.Report
    Report.exportParts = { self:EsoLogsText(state) }
    Report.exportTitle = GetString(SI_FURYSGUILDTOOLSET_COPY_FOR_ESO_LOGS)
    Report.exportTitles = nil
    Report.exportHint = GetString(SI_FURYSGUILDTOOLSET_SELECT_ALL_CTRL_C_PASTE_INTO_2)
    Report.exportIndex = 1
    U.ShowOnTop(FurysGuildToolset_Export)
    Report:ShowExportPart(0)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_ESO_LOGS_DESCRIPTION_IS_IN))
end
