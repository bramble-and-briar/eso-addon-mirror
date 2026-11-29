local ArcanumGuildHall = _G["ArcanumGuildHall"]

local pled = ArcanumGuildHallPledges
local res = ArcanumGuildHallMediaRes

local PLEDGE_ROTATION_START = 1615161600
local DAY_IN_SECONDS = 86400

local function getDailyResetOffset()
    if GetWorldName() == "NA Megaserver" then
        return 10 * 3600
    end

    return 3 * 3600
end

function ArcanumGuildHall:GetPledgeDayIndex()
    return zo_floor((GetTimeStamp() - PLEDGE_ROTATION_START - getDailyResetOffset()) / DAY_IN_SECONDS)
end

function ArcanumGuildHall:GetNextDailyReset()
    local now = GetTimeStamp()
    local todayReset = now - (now % DAY_IN_SECONDS) + getDailyResetOffset()

    if now < todayReset then
        return todayReset
    end

    return todayReset + DAY_IN_SECONDS
end

function ArcanumGuildHall:ShareAllDailies()
    local quest_count = 0

    for i = 1, GetNumJournalQuests() do
        if GetJournalQuestRepeatType(i) == QUEST_REPEAT_DAILY and GetIsQuestSharable(i) then
            ShareQuest(i)
            CHAT_ROUTER:AddSystemMessage(
                    res.IconAA .. res.Ccolor2 .. " " .. '"' .. GetJournalQuestName(i) .. '"' .. "|r"
            )
            quest_count = quest_count + 1
        end
    end

    if quest_count == 0 then
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor3 .. " " .. ArcanumGuildHall.GetDefaultLocaleString("CHAT_NO_DAILIES_TO_SHARE") .. "|r"
        )
    else
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor1 .. " "
                        .. zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CHAT_SHARING_ALL"), quest_count)
                        .. "|r"
        )

        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor1 .. " "
                        .. zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CHAT_SHARED"), quest_count)
                        .. "|r"
        )
    end
end

function ArcanumGuildHall:ShareZoneDailies()
    local pZone = GetPlayerActiveZoneName()
    local quest_count = 0

    for i = 1, GetNumJournalQuests() do
        if GetJournalQuestRepeatType(i) == QUEST_REPEAT_DAILY and GetIsQuestSharable(i) then
            local location = GetJournalQuestLocationInfo(i)

            if location and string.find(location, pZone, 1, true) then
                ShareQuest(i)
                CHAT_ROUTER:AddSystemMessage(
                        res.IconAA .. res.Ccolor2 .. " " .. '"' .. GetJournalQuestName(i) .. '"' .. "|r"
                )
                quest_count = quest_count + 1
            end
        end
    end

    if quest_count == 0 then
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor3 .. " " .. ArcanumGuildHall.GetDefaultLocaleString("CHAT_NO_DAILIES_TO_SHARE") .. "|r"
        )
    else
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor1 .. " "
                        .. zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CHAT_SHARING"), pZone)
                        .. "|r"
        )

        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor1 .. " "
                        .. zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CHAT_SHARED"), quest_count)
                        .. "|r"
        )
    end
end

function ArcanumGuildHall:ListPledges(sendToChat)
    local text = ""

    if not sendToChat then
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. res.Ccolor1 .. " "
                        .. ArcanumGuildHall.GetDefaultLocaleString("PLEDGES_CHAT_DATE")
                        .. (pled.date or "") .. ": "
        )
    end

    local elapsedDays = self:GetPledgeDayIndex()
    local npcCount = #pled.dailies

    for i = 1, npcCount do
        local row = pled.dailies[i]
        local maxIds = row and #row or 0

        if maxIds > 0 then
            local actualId = (elapsedDays % maxIds) + 1
            local pledgeName = row[actualId][1]
            local line = res.Ccolor2 .. pledgeName .. " - " .. pled.npcNames[i]

            if not sendToChat then
                CHAT_ROUTER:AddSystemMessage(line)
            else
                if text ~= "" then
                    text = text .. " - "
                end

                text = text .. pledgeName
            end
        end
    end

    return text
end

function ArcanumGuildHall:SendPledgesToChat()
    local pledgeText = self:ListPledges(true)

    if pledgeText and pledgeText ~= "" then
        StartChatInput(pledgeText)
    end
end

function ArcanumGuildHall:RequestRaidOfTheWeek(callback)
    local attempts = 0

    local function tryCallback()
        local _, trialRaidId = GetRaidOfTheWeekLeaderboardInfo(RAID_CATEGORY_TRIAL)

        if (trialRaidId and trialRaidId > 0) or attempts >= 5 then
            callback()
            return
        end

        attempts = attempts + 1
        QueryRaidLeaderboardData(RAID_CATEGORY_TRIAL, 0)
        QueryRaidLeaderboardData(RAID_CATEGORY_CHALLENGE, 0)
        zo_callLater(tryCallback, 500)
    end

    tryCallback()
end

function ArcanumGuildHall:ListTrialAndChallengeWeeklies(sendToChat)
    local text = ""

    local _, trialRaidId = GetRaidOfTheWeekLeaderboardInfo(RAID_CATEGORY_TRIAL)
    local trialName = trialRaidId and GetRaidLeaderboardName(trialRaidId) or ""

    local _, soloRaidId = GetRaidOfTheWeekLeaderboardInfo(RAID_CATEGORY_CHALLENGE)
    local challengeName = soloRaidId and GetRaidLeaderboardName(soloRaidId) or ""

    if not sendToChat then
        CHAT_ROUTER:AddSystemMessage(
                res.IconAA .. " " .. res.Ccolor1 .. ArcanumGuildHall.GetDefaultLocaleString("WEEKLY_CHALLENGES_TITLE")
        )
    end

    if trialName and trialName ~= "" then
        local line = res.Ccolor8 .. ArcanumGuildHall.GetDefaultLocaleString("WEEKLY_CHALLENGES_TRIAL") .. res.Ccolor2 .. trialName

        if not sendToChat then
            CHAT_ROUTER:AddSystemMessage(line)
        else
            text = line
        end
    end

    if challengeName and challengeName ~= "" then
        local line = res.Ccolor8 .. ArcanumGuildHall.GetDefaultLocaleString("WEEKLY_CHALLENGES_SOLO") .. res.Ccolor2 .. challengeName

        if not sendToChat then
            CHAT_ROUTER:AddSystemMessage(line)
        else
            if text ~= "" then
                text = text .. " - "
            end

            text = text .. line
        end
    end

    if not sendToChat and trialName == "" and challengeName == "" then
        CHAT_ROUTER:AddSystemMessage(res.Ccolor2 .. ArcanumGuildHall.GetDefaultLocaleString("WEEKLY_CHALLENGES_UNAVAILABLE"))
    end

    return text
end
