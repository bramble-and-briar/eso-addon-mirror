-- Fury's Quality of Life - Chat log, the events: loot, runs, deaths, finds, levels, places, groups, mail, guilds and
-- quests. Each kind has its own switch and listens to nothing while it is off.

local QOL = FurysQualityOfLife
local N = QOL.ChatNotes

local NAME = QOL.name .. "NoteEvents"

local GROUP_READY_MS = 2000    -- until the game knows everyone in a group you just joined

local S
local place                     -- the zone noted last
local mails = {}                -- mails noted since login

-- Money moved between your own pockets is no gain and no loss.
local MOVED = {
    [CURRENCY_CHANGE_REASON_PLAYER_INIT] = true,
    [CURRENCY_CHANGE_REASON_BANK_DEPOSIT] = true,
    [CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL] = true,
}

local function Clean(name)
    return zo_strformat(SI_UNIT_NAME, name)
end

-- Loot and gold
local function OnLoot(_, _, item, quantity, _, _, isSelf)
    if not isSelf then return end
    local data = N.LinkData(item)
    if data == "" then   -- quest items come as a plain name
        N.Add("L", quantity, 0, "", zo_strformat(SI_TOOLTIP_ITEM_NAME, item))
    else
        N.Add("L", quantity, GetItemLinkDisplayQuality(item), data, N.ItemName(item))
    end
end

local function OnCurrency(_, currencyType, location, newAmount, oldAmount, reason)
    if MOVED[reason] or newAmount == oldAmount then return end
    if location ~= CURRENCY_LOCATION_CHARACTER and location ~= CURRENCY_LOCATION_ACCOUNT then return end
    if not ShouldShowCurrencyInLootHistory(currencyType) then return end
    N.Add("C", newAmount - oldAmount, reason, GetCurrencyName(currencyType, false, false))
end

-- Dungeon and trial runs
local function OnTrialStart(_, trialName) N.Add("R", "start", "", "", trialName) end
local function OnTrialDone(_, trialName, score, totalTime) N.Add("R", "done", score, totalTime, trialName) end
local function OnTrialFailed(_, trialName, score) N.Add("R", "failed", score, "", trialName) end
local function OnActivityDone() N.Add("R", "done", "", "", GetUnitZone("player")) end

local inside                    -- the name of the dungeon or trial you are in

local function NoteRun()
    local zone = GetUnitZone("player")
    local now = QOL.InInstance() and zone or nil
    if now == inside then return end
    if inside then N.Add("R", "out", "", "", inside) end
    inside = now
    if now then N.Add("R", "in", GetCurrentZoneDungeonDifficulty(), "", now) end
end

-- Deaths: what did it, out of the game's own death recap.
local function KillingBlow()
    for i = 1, GetNumKillingAttacks() do
        local attack, damage, _, wasKillingBlow = GetKillingAttackInfo(i)
        if wasKillingBlow then
            local rawName, _, _, _, isPlayer, _, _, _, displayName = GetKillingAttackerInfo(i)
            local who = isPlayer and displayName ~= "" and displayName or Clean(rawName)
            return damage, who, zo_strformat(SI_ABILITY_NAME, attack)
        end
    end
    return "", "", ""
end

local function OnDeath()
    N.Add("K", KillingBlow())
end

-- Finds
local function OnAchievement(_, name, points) N.Add("A", "achievement", points, Clean(name)) end
local function OnCollectible(_, id) N.Add("A", "collectible", "", Clean(GetCollectibleName(id))) end
local function OnLead(_, id) N.Add("A", "lead", "", Clean(GetAntiquityName(id))) end
local function OnMotif(_, styleId, chapter)
    local page = GetString("SI_ITEMSTYLECHAPTER", chapter)
    N.Add("A", "motif", page, Clean(GetItemStyleName(styleId)))
end

-- Levels, champion points and research
local function OnLevel(_, _, level) N.Add("V", "level", level, "") end
local function OnChampion() N.Add("V", "champion", GetPlayerChampionPointsEarned(), "") end
local function OnResearch(_, craft, line, traitIndex)
    local trait = GetSmithingResearchLineTraitInfo(craft, line, traitIndex)
    N.Add("V", "research", GetString("SI_ITEMTRAITTYPE", trait), Clean((GetSmithingResearchLineInfo(craft, line))))
end

-- Places
local function NotePlace()
    local zone = GetUnitZone("player")
    if zone == place then return end
    place = zone
    N.Add("P", Clean(zone))
end

-- Who you grouped with
-- Members who were there before you: once, after you joined or logged in.
local function NoteGroup()
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") then
            N.Add("W", "with", GetUnitDisplayName(tag), Clean(GetUnitName(tag)))
        end
    end
end

local function OnJoined(_, character, account, isMe)
    if not isMe then
        N.Add("W", "joined", account, Clean(character))
        return
    end
    N.Add("W", "in", "", "")
    zo_callLater(function() NoteGroup() end, GROUP_READY_MS)
end

local function OnLeft(_, character, _, isMe, _, account)
    if isMe then N.Add("W", "out", "", "") else N.Add("W", "left", account, Clean(character)) end
end

-- Mail you open, and mail you send
local function OnMail(_, mailId)
    local key = Id64ToString(mailId)
    if mails[key] then return end
    mails[key] = true
    local sender, character, subject, _, _, _, _, _, attachments, money, cod, _, age = GetMailItemInfo(mailId)
    local from = sender ~= "" and sender or character
    N.Add("I", "got", GetTimeStamp() - age, from, money, cod or 0, subject)
    for i = 1, attachments do
        local link = GetAttachedItemLink(mailId, i, LINK_STYLE_DEFAULT)
        local _, stack = GetAttachedItemInfo(mailId, i)
        if link ~= "" then
            N.Add("J", stack, GetItemLinkDisplayQuality(link), N.LinkData(link), N.ItemName(link))
        end
    end
end

local function OnMailSent(_, to) N.Add("I", "sent", GetTimeStamp(), to, 0, 0, "") end

-- Guild events
local function OnMemberAdded(_, guildId, account) N.Add("U", "joined", account, "", GetGuildName(guildId)) end
local function OnMemberRemoved(_, guildId, account) N.Add("U", "left", account, "", GetGuildName(guildId)) end
local function OnRank(_, guildId, account, rankIndex)
    N.Add("U", "rank", account, GetFinalGuildRankName(guildId, rankIndex), GetGuildName(guildId))
end

-- Quests
local function OnQuestAdded(_, _, name) N.Add("Q", "started", Clean(name)) end
local function OnQuestDone(_, name) N.Add("Q", "done", Clean(name)) end

-- Saved switch -> the events it listens to.
local KINDS = {
    noteLoot = { [EVENT_LOOT_RECEIVED] = OnLoot, [EVENT_CURRENCY_UPDATE] = OnCurrency },
    noteRuns = { [EVENT_RAID_TRIAL_STARTED] = OnTrialStart, [EVENT_RAID_TRIAL_COMPLETE] = OnTrialDone,
        [EVENT_RAID_TRIAL_FAILED] = OnTrialFailed, [EVENT_ACTIVITY_FINDER_ACTIVITY_COMPLETE] = OnActivityDone,
        [EVENT_PLAYER_ACTIVATED] = NoteRun },
    noteDeaths = { [EVENT_PLAYER_DEAD] = OnDeath },
    noteFinds = { [EVENT_ACHIEVEMENT_AWARDED] = OnAchievement, [EVENT_COLLECTIBLE_NOTIFICATION_NEW] = OnCollectible,
        [EVENT_ANTIQUITY_LEAD_ACQUIRED] = OnLead, [EVENT_STYLE_LEARNED] = OnMotif },
    noteLevels = { [EVENT_LEVEL_UPDATE] = OnLevel, [EVENT_CHAMPION_POINT_GAINED] = OnChampion,
        [EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED] = OnResearch },
    notePlaces = { [EVENT_PLAYER_ACTIVATED] = NotePlace },
    noteGroup = { [EVENT_GROUP_MEMBER_JOINED] = OnJoined, [EVENT_GROUP_MEMBER_LEFT] = OnLeft },
    noteMail = { [EVENT_MAIL_READABLE] = OnMail, [EVENT_MAIL_SEND_SUCCESS] = OnMailSent },
    noteGuild = { [EVENT_GUILD_MEMBER_ADDED] = OnMemberAdded, [EVENT_GUILD_MEMBER_REMOVED] = OnMemberRemoved,
        [EVENT_GUILD_MEMBER_RANK_CHANGED] = OnRank },
    noteQuests = { [EVENT_QUEST_ADDED] = OnQuestAdded, [EVENT_QUEST_COMPLETE] = OnQuestDone },
}

-- What is already so when a kind starts: you are in this place, with these people.
local AT_START = { noteRuns = NoteRun, notePlaces = NotePlace, noteGroup = NoteGroup }
local running = {}

local function StartKind(field)
    for event, fn in pairs(KINDS[field]) do EVENT_MANAGER:RegisterForEvent(NAME .. field, event, fn) end
    if field == "noteLevels" then
        EVENT_MANAGER:AddFilterForEvent(NAME .. field, EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    end
    if AT_START[field] then AT_START[field]() end
end

local function StopKind(field)
    for event in pairs(KINDS[field]) do EVENT_MANAGER:UnregisterForEvent(NAME .. field, event) end
end

function QOL.ListenNoteEvents(on)
    S = QOL.SV()
    for field in pairs(KINDS) do
        local wanted = on and S[field] == true
        if wanted ~= (running[field] == true) then
            running[field] = wanted
            if wanted then StartKind(field) else StopKind(field) end
        end
    end
end
