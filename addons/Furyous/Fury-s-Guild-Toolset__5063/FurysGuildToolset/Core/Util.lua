local GT = FurysGuildToolset
local U = {}
GT.Util = U

-- 2026.12.19.11: a word put inside a sentence in lower case. German writes nouns with a
-- capital letter, so it stays as it is there.
function U.Lower(text)
    if LibFury.LANG == "de" then return text end
    return zo_strlower(text)
end

-- Shows a pop-up window (export/copy, confirm, text box, alert) in front of the Toolset
-- window (1.14.1). 1.34.85: LibFury keeps one order for every Fury window, so the pop-up is in
-- front of them all.
function U.ShowOnTop(control)
    if control:IsHidden() then SCENE_MANAGER:ShowTopLevel(control) end
    GT.Theme.OnTop(control)
end

function U.Print(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    GT.Theme.Chat(text)   -- 1.31.3: the shared chat line (LibFury)
end

-- 2026.12.11: a line that follows the Chat messages levels (LibFury). feature: "bank", "auto",
-- "raffle"...; kind: "imp" (important) or "minor". U.Print lines (answers to what you did) always show.
function U.Tell(feature, kind, fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    GT.Theme.Chat(text, feature, kind)
end

-- Which feature an alert belongs to, by the report tab it points at.
local ALERT_FEATURE = { bank = "bank", auto = "auto", raffle = "raffle", watchlist = "watch" }

-- inbox (1.34.37, optional): { tab =, level = } also leaves the line in Fury's Command Center's
-- inbox, when that is installed and its inbox is on (see U.Inbox).
-- 2026.12.11: an important line for the Chat messages levels ("alert": it is on screen already).
-- 2026.12.23.03 (Albert: a switch for everything that can pop up on screen): `kind` names the
-- notice in Guild Toolset settings > On-screen notes ("bank", "space", "auto", "watch", "raffle",
-- "bids", "returned", "crier"); left out, it is the inbox tab's feature. A notice with no kind
-- answers something you just did and always shows. Unticked = chat only.
function U.OnScreen(kind)
    local off = GT.sv and GT.sv.notesOff
    return not (kind and off and off[kind])
end

function U.Alert(text, inbox, kind)
    kind = kind or (inbox and ALERT_FEATURE[inbox.tab])
    GT.Theme.Chat(text, inbox and ALERT_FEATURE[inbox.tab], "alert")
    if U.OnScreen(kind) then PlaySound(SOUNDS.GENERAL_ALERT_ERROR); GT.Theme.Note(text, "warn") end
    if inbox then U.Inbox(text, inbox.level, inbox.tab) end
end

-- 1.34.37: a line for Fury's Command Center's inbox (an optional addon; its inbox starts turned
-- off), for things that happened while you may not have been looking. A click on the line opens
-- this addon's window on `tab`. The "/gt ..." hints at the end of chat lines are left out.
function U.Inbox(text, level, tab)
    local CC = FurysCommandCenter
    if not (CC and CC.Post) then return end
    text = tostring(text):gsub(" Open /f?gt %a+ and click", " Click"):gsub(" /f?gt %a+ to review%.", ""):gsub("%s*/f?gt %a+%.?$", "")
    CC:Post({ addon = GT.Theme.MENU_NAME, text = text, level = level,
              open = function() GT.Report:Show(tab) end })
end

-- "a, b\nc" -> { a = true, b = true, c = true }, lowercased and trimmed.
-- 1.27.0: the last few texts read are kept, so the "ignore these names and ranks" lists aren't
-- taken apart again for every bank event. Callers only read the result.
local parsedLists, parsedCount = {}, 0
function U.ParseList(str)
    str = str or ""
    local set = parsedLists[str]
    if set then return set end
    set = {}
    for raw in string.gmatch(str, "[^,\n;]+") do
        local entry = zo_strtrim(raw)
        if entry ~= "" then set[zo_strlower(entry)] = true end
    end
    if parsedCount >= 50 then parsedLists, parsedCount = {}, 0 end
    parsedLists[str] = set
    parsedCount = parsedCount + 1
    return set
end

-- Display names always start with "@". Accept entries typed with or without it.
function U.NormalizeName(name)
    name = zo_strtrim(name or "")
    if name ~= "" and name:sub(1, 1) ~= "@" then name = "@" .. name end
    return name
end

function U.FormatDuration(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds < 3600 then
        return string.format("%dm", math.floor(seconds / 60))
    elseif seconds < 86400 * 2 then
        return string.format("%.1fh", seconds / 3600)
    end
    return string.format("%.1fd", seconds / 86400)
end

function U.FormatAgo(timestamp)
    return string.format(GetString(SI_FURYSGUILDTOOLSET_TIME_AGO), U.FormatDuration(GetTimeStamp() - (timestamp or 0)))
end

-- The fixed form (2026-12-23 20:05): for list columns (they sort by this text), exports, guild
-- notes and saved lines.
function U.FormatDate(timestamp)
    return os.date("%Y-%m-%d %H:%M", timestamp)
end

-- 2026.12.23.09: a date and time inside a sentence or hover text is written in the same fixed
-- form as the lists (2026-12-23 20:05). Albert, Q284: that is the form he uses.
function U.ShownDate(timestamp)
    return U.FormatDate(timestamp)
end

function U.FormatGold(amount)
    if LibFury:HidesGold() then return LibFury.MASK_TEXT end   -- 1.34.78: Stealth mode (LibFury)
    return LibFury.Num(amount or 0) .. "g"
end

function U.GuildName(guildId)
    local name = GetGuildName(guildId)
    if not name or name == "" then return "guild " .. tostring(guildId) end
    return name
end

function U.GetGuildIds()
    local ids = {}
    for i = 1, GetNumGuilds() do
        ids[#ids + 1] = GetGuildId(i)
    end
    return ids
end

function U.IsPlayerInGuild(guildId)
    for i = 1, GetNumGuilds() do
        if GetGuildId(i) == guildId then return true end
    end
    return false
end

-- Returns rankIndex, rankName for a current member, or nil if they are no longer in the guild.
-- Rank index 1 is the Guild Master; larger numbers are lower ranks.
function U.GetMemberRank(guildId, displayName)
    local memberIndex = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not memberIndex then return nil end
    local _, _, rankIndex = GetGuildMemberInfo(guildId, memberIndex)
    return rankIndex, GetFinalGuildRankName(guildId, rankIndex)
end

function U.IsMember(guildId, displayName)
    return GetGuildMemberIndexFromDisplayName(guildId, displayName) ~= nil
end

function U.HasPermission(guildId, permission)
    return DoesPlayerHaveGuildPermission(guildId, permission)
end

-- Shared exclusion check used by any module that has "ignore these people" settings.
-- settings.excludeNames: "@a, @b"   settings.excludeRanks: "Officer, Banker"
-- settings.ignoreRanks: { [rankId] = true } ticked on the rank checklist (2026.12.20.05). Before
-- that: settings.excludeTopRanks (rank indexes 1..N) + settings.excludeRanks (rank names).
function U.IsExcluded(guildId, displayName, settings)
    if displayName == GetDisplayName() then return true end
    local names = U.ParseList(settings.excludeNames)
    if names[zo_strlower(displayName)] or names[zo_strlower((displayName:gsub("^@", "")))] then
        return true
    end
    local rankIndex, rankName = U.GetMemberRank(guildId, displayName)
    if rankIndex then
        if settings.ignoreRanks then
            if settings.ignoreRanks[GetGuildRankId(guildId, rankIndex)] then return true end
        else
            if (settings.excludeTopRanks or 0) >= rankIndex then return true end
            local ranks = U.ParseList(settings.excludeRanks)
            if rankName and ranks[zo_strlower(rankName)] then return true end
        end
    end
    return false
end

-- The key that says two item links are "the same item" for put back matching (1.34.73).
-- Stackable items (motifs, recipes, materials, potions...) carry level and other numbers in the
-- link that differ between stacks of the same thing; the game merges them anyway, so a deposit
-- of the merged stack has a different link than the withdrawals. For those, the item id is the
-- item. Gear doesn't stack, so it keeps the whole link (quality, level and trait matter there).
local itemKeys = {}
function U.ItemKey(link)
    if not link or link == "" then return link end
    local key = itemKeys[link]
    if not key then
        if IsItemLinkStackable(link) then
            key = "id:" .. GetItemLinkItemId(link)
        else
            key = link
        end
        itemKeys[link] = key
    end
    return key
end

function U.Count(tbl)
    local n = 0
    for _ in pairs(tbl or {}) do n = n + 1 end
    return n
end
