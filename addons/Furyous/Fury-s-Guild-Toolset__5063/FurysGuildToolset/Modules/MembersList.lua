-- Members tab: its filters, sorting, columns and rows. See Members.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Members = GT:GetModule("members")
local I = Members.inner
local FormatDay = I.FormatDay

-- Rank colors by rank number (1 = Guild Master). Ranks past the list reuse the last color. Status,
-- alliance, rank icon, location, class and level, with the game's own icons.
local STATUS_SHOWN = {
    [PLAYER_STATUS_ONLINE] = { icon = "EsoUI/Art/Contacts/social_status_online.dds", name = GetString(SI_PLAYERSTATUS1), order = 1 },
    [PLAYER_STATUS_AWAY] = { icon = "EsoUI/Art/Contacts/social_status_afk.dds", name = GetString(SI_PLAYERSTATUS2), order = 2 },
    [PLAYER_STATUS_DO_NOT_DISTURB] = { icon = "EsoUI/Art/Contacts/social_status_dnd.dds",
        name = GetString(SI_FURYSGUILDTOOLSET_DO_NOT_DISTURB), order = 3 },
    [PLAYER_STATUS_OFFLINE] = { icon = "EsoUI/Art/Contacts/social_status_offline.dds", name = GetString(SI_PLAYERSTATUS4), order = 4 },
}
local ALLIANCE_SHOWN = {
    [ALLIANCE_ALDMERI_DOMINION] = { icon = "EsoUI/Art/Guild/guildBanner_icon_aldmeri.dds",
        name = zo_strformat("<<1>>", GetString(SI_ALLIANCE1)) },
    [ALLIANCE_DAGGERFALL_COVENANT] = { icon = "EsoUI/Art/Guild/guildBanner_icon_daggerfall.dds",
        name = zo_strformat("<<1>>", GetString(SI_ALLIANCE3)) },
    [ALLIANCE_EBONHEART_PACT] = { icon = "EsoUI/Art/Guild/guildBanner_icon_ebonheart.dds",
        name = zo_strformat("<<1>>", GetString(SI_ALLIANCE2)) },
}
local CLASS_SHOWN = {
    [1] = { icon = "EsoUI/Art/Icons/Class/class_dragonknight.dds", name = GetString(SI_FURYSGUILDTOOLSET_DRAGONKNIGHT) },
    [2] = { icon = "EsoUI/Art/Icons/Class/class_sorcerer.dds", name = GetString(SI_FURYSGUILDTOOLSET_SORCERER) },
    [3] = { icon = "EsoUI/Art/Icons/Class/class_nightblade.dds", name = GetString(SI_FURYSGUILDTOOLSET_NIGHTBLADE) },
    [4] = { icon = "EsoUI/Art/Icons/Class/class_warden.dds", name = GetString(SI_FURYSGUILDTOOLSET_WARDEN) },
    [5] = { icon = "EsoUI/Art/Icons/Class/class_necromancer.dds", name = GetString(SI_FURYSGUILDTOOLSET_NECROMANCER) },
    [6] = { icon = "EsoUI/Art/Icons/Class/class_templar.dds", name = GetString(SI_FURYSGUILDTOOLSET_TEMPLAR) },
    [117] = { icon = "EsoUI/Art/Icons/Class/class_arcanist.dds", name = GetString(SI_FURYSGUILDTOOLSET_ARCANIST) },
}
local CHAMPION_ICON = "EsoUI/Art/Champion/champion_icon.dds"
local MAX_LEVEL = 50
local function Icon(path, size)
    return string.format("|t%d:%d:%s|t", size, size, path)
end

local RANK_COLORS = { "D4AF37", "E06666", "C27BA0", "8E7CC3", "6FA8DC", "76A5AF", "93C47D", "B7B7B7", "999999", "888888" }

-- The Guild drop-down takes several ticks. This is the one guild picked, or nil for All guilds and for
-- several (the list then has its Guild column); GuildShown answers for each guild.
function Members:GetGuildFilter()
    return GT.Report.OneGuild(self.sv.filter.guildId)
end

function Members:GuildShown(guildId)
    return GT.Report.GuildShown(self.sv.filter.guildId, guildId)
end

-- Sorting and rank filter, shared by the Members and Inactive tabs.
-- filter.sort = column key, filter.desc = reversed, filter.groupRank = keep each rank together
-- (highest rank first) and sort inside it, filter.rank = "" for all ranks or one rank name.
function Members:SortList(list, filter, multiGuild)
    local sort, desc = filter.sort, filter.desc
    local now = GetTimeStamp()
    -- Someone with no join or rank change in history has had it longer than anyone we do know about,
    -- so they sort as just past the oldest roster event of their guild.
    local function Since(m, ts)
        if ts then return now - ts end
        local oldest = self.sv.oldest[m.guildId]
        return oldest and (now - oldest + 1) or -1
    end
    local function Value(m)
        if sort == "rank" then return m.rankIndex end
        if sort == "atrank" then
            local rec = self:GetRankInfo(m.guildId, m.name)
            return Since(m, rec and rec.changed)
        end
        if sort == "inguild" then
            local rec = self:GetRankInfo(m.guildId, m.name)
            return Since(m, rec and rec.joined)
        end
        if sort == "promoted" then
            local rec = self:GetRankInfo(m.guildId, m.name)
            return rec and rec.promoted or 0
        end
        if sort == "offline" or sort == "lastonline" then return m.offlineSecs end
        if sort == "limit" then return m.limitDays or 0 end
        if sort == "guild" then return zo_strlower(U.GuildName(m.guildId)) end
        if sort == "note" then return zo_strlower(m.note or "") end
        -- The status column sorts by how long they have been offline. Online, away and do not disturb
        -- come first (in that order), then the shortest time offline.
        if sort == "status" then
            if m.online then local shown = STATUS_SHOWN[m.status]; return shown and shown.order or 0 end
            return 10 + (m.offlineSecs or 0)
        end
        if sort == "alliance" then
            local shown = ALLIANCE_SHOWN[m.alliance]
            return shown and shown.name or "~"
        end
        if sort == "class" then local shown = CLASS_SHOWN[m.classId]; return shown and shown.name or "~" end
        if sort == "level" then return self:LevelValue(m) end
        if sort == "zone" then return (m.zone ~= "") and zo_strlower(m.zone) or "~" end
        return zo_strlower(m.name)
    end
    for _, m in ipairs(list) do m.sortValue = Value(m) end
    table.sort(list, function(a, b)
        if filter.groupRank then
            if multiGuild and a.guildId ~= b.guildId then
                return U.GuildName(a.guildId) < U.GuildName(b.guildId)
            end
            if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
        end
        local va, vb = a.sortValue, b.sortValue
        if va ~= vb then
            if desc then return va > vb end
            return va < vb
        end
        return zo_strlower(a.name) < zo_strlower(b.name)
    end)
end

-- Filter.rank is "" (all), one rank name, or several: { [name] = true }.
function Members:RankMatches(filter, m)
    local rank = filter.rank
    local mine = zo_strlower(m.rankName or "")
    if type(rank) == "table" then
        for name in pairs(rank) do
            if zo_strlower(name) == mine then return true end
        end
        return next(rank) == nil
    end
    return (rank or "") == "" or mine == zo_strlower(rank)
end

-- Rank names across the guilds shown, highest rank first, for the rank filter menu.
function Members:GetRankNames(guildId)
    local names, seen = {}, {}
    local ids = guildId and { guildId } or U.GetGuildIds()
    local maxRanks = 0
    for _, id in ipairs(ids) do maxRanks = math.max(maxRanks, GetNumGuildRanks(id)) end
    for rankIndex = 1, maxRanks do
        for _, id in ipairs(ids) do
            local name = rankIndex <= GetNumGuildRanks(id) and GetFinalGuildRankName(id, rankIndex)
            if name and not seen[zo_strlower(name)] then
                seen[zo_strlower(name)] = true
                names[#names + 1] = name
            end
        end
    end
    return names
end

function Members:RankChoices(guildId)
    local choices = { { id = "", label = GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS) } }
    for _, name in ipairs(self:GetRankNames(guildId)) do choices[#choices + 1] = { id = name, label = name } end
    return choices
end

-- Footer drop-downs for the rank filter and grouping by rank. Group is a drop-down now.
local GROUP_CHOICES = { { id = false, label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) },
    { id = true, label = GetString(SI_FURYSGUILDTOOLSET_RANK) } }
function Members:GetRankFooter(filter, guildId)
    return {
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANK_3), self:RankChoices(guildId), filter.rank or "",
            GetString(SI_FURYSGUILDTOOLSET_SHOW_ONLY_SOME_RANKS_RANKS_ARE),
            function(value) filter.rank = value end, true),
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GROUP_BY), GROUP_CHOICES, filter.groupRank == true,
            GetString(SI_FURYSGUILDTOOLSET_RANK_KEEPS_EACH_RANK_TOGETHER_SORTED),
            function(id) filter.groupRank = id end),
    }
end

function Members:ShowFilter()
    local f = self.sv.filter
    return f.show or (f.hideOffline and "online" or "all")
end

-- Header click: sort by that column, click again to reverse. Durations start longest first.
function Members:OnSortClicked(filter, key)
    if filter.sort == key then
        filter.desc = not filter.desc
    else
        filter.sort = key
        filter.desc = (key == "inguild" or key == "atrank" or key == "offline" or key == "lastonline" or key == "level")
    end
end

-- Rank filter, Show (everyone, online, offline) and the search box.
function Members:MemberMatches(m, search)
    local show = self:ShowFilter()
    if show == "removed" then return false end
    return self:RankMatches(self.sv.filter, m) and (show == "all" or (show == "online") == (m.online == true))
        and (search == "" or zo_strlower(m.name):find(search, 1, true)
        or zo_strlower(m.note or ""):find(search, 1, true) or zo_strlower(m.rankName or ""):find(search, 1, true)
        or zo_strlower(m.zone or ""):find(search, 1, true) or zo_strlower(m.character or ""):find(search, 1, true)
        or zo_strlower(self:ClassName(m)):find(search, 1, true))
end

-- Returns the members the tab shows, sorted, plus how many members the picked guild(s) have in all.
function Members:GetVisibleMembers(searchText)
    local found = GT.Report:Cached("members:visible:" .. (searchText or ""), function()
        local list, total = self:BuildVisibleMembers(searchText)
        return { list = list, total = total }
    end)
    return found.list, found.total
end

function Members:BuildVisibleMembers(searchText)
    local guildId = self:GetGuildFilter()
    local list, total = {}, 0
    local search = zo_strlower(searchText or "")
    for _, id in ipairs(U.GetGuildIds()) do
        for _, m in ipairs(self:GuildShown(id) and self:GetRoster(id) or {}) do
            total = total + 1
            if self:MemberMatches(m, search) then
                local rec = self:GetRankInfo(id, m.name)
                m.changed = rec and rec.changed
                list[#list + 1] = m
            end
        end
    end
    self:SortList(list, self.sv.filter, not guildId)
    return list, total
end

-- Tab title: "Members (40)", or "Members (12/40)" while a filter or search hides some.
function Members:GetMembersTitle(searchText)
    local shown, total = 0, 0
    local search = zo_strlower(searchText or "")
    for _, id in ipairs(U.GetGuildIds()) do
        for _, m in ipairs(self:GuildShown(id) and self:GetRoster(id) or {}) do
            total = total + 1
            if self:MemberMatches(m, search) then shown = shown + 1 end
        end
    end
    if shown == total then return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_3), total) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_4), shown, total)
end

local function OneLine(text)
    return (tostring(text or ""):gsub("[\r\n\t]+", " "))
end

function Members:GetRankColor(rankIndex)
    return RANK_COLORS[math.min(rankIndex, #RANK_COLORS)]
end

-- What the game's own roster shows about the member's character.
function Members:ClassName(m)
    local shown = CLASS_SHOWN[m.classId]
    return shown and shown.name or ""
end

function Members:AllianceName(m)
    local shown = ALLIANCE_SHOWN[m.alliance]
    return shown and shown.name or ""
end

function Members:StatusName(m)
    local shown = STATUS_SHOWN[m.status]
    return shown and shown.name or ""
end

-- Sorts like the game: by level up to 50, then by Champion Points.
function Members:LevelValue(m)
    local level = m.level or 0
    if level >= MAX_LEVEL then return MAX_LEVEL + (m.championPoints or 0) end
    return level
end

-- "CP icon 2,100" at level 50 with Champion Points, the plain level below that.
function Members:LevelCell(m)
    local level, points = m.level or 0, m.championPoints or 0
    if level >= MAX_LEVEL and points > 0 then return Icon(CHAMPION_ICON, 18) .. " " .. points end
    if level > 0 then return tostring(level) end
    return ""
end

function Members:LevelText(m)
    local level, points = m.level or 0, m.championPoints or 0
    if level >= MAX_LEVEL and points > 0 then return string.format(GetString(SI_LIBFURY_W_CP_N), points) end
    if level > 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_LEVEL_N), level) end
    return ""
end

-- Column layout of the Members tab; the Guild column only shows with "All guilds". The game roster's
-- columns were added (status, alliance, rank icon, location, class, level). The three icon columns
-- have a small icon for a heading (head) and sort like the rest.
function Members:GetColumns()
    if self:ShowFilter() == "removed" then return self:RemovedColumns(not self:GetGuildFilter()) end
    local all = not self:GetGuildFilter()
    local timeWidth = all and 70 or 150
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), head = Icon("EsoUI/Art/Contacts/social_status_online.dds:inheritcolor", 16),
            width = 22, sort = "status",
            tip = GetString(SI_FURYSGUILDTOOLSET_ONLINE_AWAY_DO_NOT_DISTURB_OR) },
        { title = GetString(SI_LIBFURY_W_ALLIANCE), head = Icon("EsoUI/Art/Guild/tabIcon_heraldry_up.dds:inheritcolor", 20), width = 22,
            sort = "alliance",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_ALLIANCE_OF_THE_CHARACTER_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "name" },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 125, sort = "rank" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOCATION), width = 125, sort = "zone",
            tip = GetString(SI_FURYSGUILDTOOLSET_WHERE_THE_CHARACTER_THEY_ARE_ON) },
        { title = GetString(SI_LIBFURY_W_CLASS), head = Icon("EsoUI/Art/Icons/Class/class_dragonknight.dds:inheritcolor", 20), width = 22,
            sort = "class",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_CLASS_OF_THE_CHARACTER_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 54, sort = "level",
            tip = GetString(SI_FURYSGUILDTOOLSET_LEVEL_OR_CHAMPION_POINTS_AT_LEVEL) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TIME_IN_GUILD), width = timeWidth, sort = "inguild",
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TIME_AT_RANK), width = timeWidth, sort = "atrank",
            tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_HELD_THEIR) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE), width = 145, sort = "offline", whole = true },
    }
    if all then
        columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 100, sort = "guild" }
    end
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    -- No row buttons (everything is in the right-click menu), so the note gets the rest of the row.
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = math.max(80, 1140 - used), sort = "note" }
    return columns
end

function Members:GetMemberRow(m)
    local rec = self:GetRankInfo(m.guildId, m.name)
    local oldest = self.sv.oldest[m.guildId]
    local all = not self:GetGuildFilter()
    -- With "All guilds" the time columns are narrow: only the length (see GetColumns).
    local function Since(ts)
        if ts then
            if all then return U.FormatDuration(GetTimeStamp() - ts) end
            return U.FormatDuration(GetTimeStamp() - ts) .. "  |c" .. GT.Theme.HEX.SUB .. FormatDay(ts) .. "|r"
        end
        if all then
            return "|c" .. GT.Theme.HEX.SUB
                .. (oldest and (GetString(SI_FURYSGUILDTOOLSET_BEFORE)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) .. "|r"
        end
        return "|c" .. GT.Theme.HEX.SUB
            .. (oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_BEFORE_DAY), FormatDay(oldest))
                or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN))
            .. "|r"
    end
    local online = m.online and (GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW))
        or string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_AGO_DAY), U.FormatDuration(m.offlineSecs), FormatDay(m.lastOnline))
    local status, alliance, class = STATUS_SHOWN[m.status], ALLIANCE_SHOWN[m.alliance], CLASS_SHOWN[m.classId]
    local rankIcon = GetGuildRankSmallIcon(GetGuildRankIconIndex(m.guildId, m.rankIndex))
    local cells = {
        status and Icon(status.icon, 18) or "",
        alliance and Icon(alliance.icon, 20) or "",
        self:ReturningName(m.guildId, m.name),   -- gold with an icon for a returning member
        Icon(rankIcon, 18) .. " |c" .. self:GetRankColor(m.rankIndex) .. m.rankName .. "|r",
        m.zone,
        class and Icon(class.icon, 20) or "",
        self:LevelCell(m),
        Since(rec and rec.joined),
        Since(rec and rec.changed),
        online,
    }
    if all then cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r" end
    cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. OneLine(m.note) .. "|r"
    -- The hover text is worked out when the mouse comes over the row. It was written for every member
    -- on every redraw (2,500 texts with five full guilds).
    local function tooltip()
    local who = {}
    for _, part in ipairs({ m.character, self:LevelText(m), self:ClassName(m), self:AllianceName(m) }) do
        if part ~= "" then who[#who + 1] = part end
    end
    local text = table.concat({
        m.name .. " - " .. U.GuildName(m.guildId),
        string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_TEXT), self:StatusName(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CHARACTER_TEXT), (#who > 0) and table.concat(who, ", ")
            or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LOCATION_TEXT), (m.zone ~= "") and m.zone or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_TEXT), self:DescribeJoined(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HELD_TIME), m.rankName, self:DescribeRankTime(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_PROMOTED_TEXT), self:DescribePromoted(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE_TEXT), m.online and GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW_2)
            or self:DescribeOnline(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_NOTE_TEXT), m.note ~= "" and m.note or GetString(SI_FURYSGUILDTOOLSET_NONE_3)),
    }, "\n")
    local oldRank = self:ReturningLine(m.guildId, m.name)
    if oldRank then text = text .. "\n" .. oldRank end
    return text
    end
    -- Offline members are drawn a bit faded so the ones online now stand out.
    local row = { cells = cells, tooltip = tooltip, faded = not m.online,
        key = m.name .. "|" .. m.guildId, sel = { name = m.name, guildId = m.guildId } }   -- Ctrl-click / Shift-click
    -- Your own row gets the items that work on yourself (Copy, Bank report).
    if m.name == GetDisplayName() then
        local items = GT.Report.ContactItems(m.name, { guildId = m.guildId })
        items[#items + 1] = self:NoteItem(m)   -- your own note too (nil = left out)
        return GT.Report.AddMenu(row, items)
    end
    -- The menu is worked out when you right-click (it always has Whisper and Mail), not for every
    -- member on every redraw.
    return GT.Report.AddLazyMenu(row, function() return self:MemberItems(m, false) end, true)
end

I.OneLine = OneLine
