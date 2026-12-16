-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- Trackers.lua: Minimal-overhead snapshot orchestrator, shared tracker internals,
-- lightweight character/account snapshots, and runtime event registration.
-- Companion modules loaded after this file:
--   - TrackersQuest.lua: journal cache, quest state machine, quest event handlers, VerifyCatalogIds
--   - TrackersCrafting.lua: skill lines/passives, certifications, crafting leveled, trait research,
--     research scroll scanner, Primary Home Grand Master Set Stations
--   - TrackersMailAndZone.lua: mailbox scanner, Shadowy Supplier chatter, Dragonguard Sanctum chest,
--     Companions & Keepsakes
--
-- Approved runtime callbacks ONLY:
--   1. Login (one-shot), Logout/Reload, and UI Open snapshots
--   2. Quest events: EVENT_QUEST_ADDED, EVENT_QUEST_ADVANCED, EVENT_QUEST_CONDITION_COUNTER_CHANGED,
--      EVENT_QUEST_COMPLETE, EVENT_QUEST_REMOVED
--   3. NPC Chatter: EVENT_CHATTER_BEGIN, EVENT_CHATTER_END (NPC attribution + Shadowy Supplier)
--   4. Mailbox: EVENT_MAIL_OPEN_MAILBOX, EVENT_MAIL_CLOSE_MAILBOX, EVENT_MAIL_INBOX_UPDATE,
--      EVENT_MAIL_REMOVED, EVENT_MAIL_TAKE_ALL_ATTACHMENTS_IN_CATEGORY_RESPONSE,
--      EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS, EVENT_MAIL_TAKE_ATTACHED_MONEY_SUCCESS,
--      EVENT_MAIL_READABLE (coalesced debounced scan while mailbox is open)
--   5. Zone-scoped Dragonguard Sanctum Supply Chest listeners (ONLY registered in zoneId 1146)
--   6. Account currency updates: EVENT_CURRENCY_UPDATE (Undaunted Keys & Transmute Crystals only)

local DT = DailyTracker

local Trackers = {}
DT.Trackers = Trackers

local I = {}
Trackers._internal = I

local SECONDS_IN_DAY = 86400
local HIRELING_EXPIRY_DAYS = 7
local PROGRESSION_SNAPSHOT_THROTTLE_SECS = 30
local SUMMERSET_DLC_COLLECTIBLE_ID = 5107

I.SECONDS_IN_DAY = SECONDS_IN_DAY
I.SHADOWY_SUPPLIER_ABILITY_ID = 77396

-- Cross-module transient session state
I.lastInteractName = ""
I.sessionMailScanned = false

local eventsRegistered = false
local lastProgressionSnapshotTime = 0

local SafeLower = DT.SafeLower or function(str)
    if not str or str == "" then return "" end
    if zo_strlower then
        return zo_strlower(str)
    end
    return string.lower(str)
end
I.SafeLower = SafeLower

local function NotifyUI()
    if DT.RefreshUI then
        DT.RefreshUI()
    elseif DT.UI and DT.UI.RefreshIfVisible then
        DT.UI.RefreshIfVisible()
    end
end
I.NotifyUI = NotifyUI

local function CountCertified(certMap)
    local count = 0
    for _, v in pairs(certMap or {}) do
        if v then count = count + 1 end
    end
    return count
end
I.CountCertified = CountCertified

-- Authoritative Dragonguard Operative (achievement 2612, 30 Dragonguard quests) status + criterion progress.
-- Returns (isCompleteOrNil, numCompletedOrNil, numRequiredOrNil).
local function QueryDragonguardOperativeStatus()
    local achIds = DT.QuestCatalog and DT.QuestCatalog.DRAGONGUARD_OPERATIVE_IDS
    if type(GetAchievementInfo) ~= "function" or type(achIds) ~= "table" or #achIds == 0 then
        return nil, nil, nil
    end
    local sawValidAch = false
    local bestProgress, bestRequired = nil, nil
    for _, achId in ipairs(achIds) do
        local achName, _, _, _, completed = GetAchievementInfo(achId)
        if type(achName) == "string" and achName ~= "" then
            sawValidAch = true
            local numCompleted, numRequired = nil, nil
            if type(GetAchievementCriterion) == "function" then
                local _, c, req = GetAchievementCriterion(achId, 1)
                if type(c) == "number" and type(req) == "number" and req > 0 then
                    numCompleted = c
                    numRequired = req
                end
            end
            if completed == true then
                return true, numRequired or numCompleted or 30, numRequired or 30
            end
            if numCompleted ~= nil and (bestProgress == nil or numCompleted > bestProgress) then
                bestProgress = numCompleted
                bestRequired = numRequired
            end
        end
    end
    if not sawValidAch then
        return nil, nil, nil
    end
    return false, bestProgress, bestRequired
end
I.QueryDragonguardOperativeStatus = QueryDragonguardOperativeStatus

local function ApplyDragonguardOperativeStatus(charRec, isComplete, numCompleted, numRequired)
    if not charRec then return end
    charRec.unlocks = charRec.unlocks or {}
    if isComplete == true then
        charRec.unlocks.dragonguardChest = true
    elseif isComplete == false then
        charRec.unlocks.dragonguardChest = false
    else
        return
    end
    if numCompleted ~= nil then charRec.unlocks.dragonguardChestProgress = numCompleted end
    if numRequired ~= nil then charRec.unlocks.dragonguardChestRequired = numRequired end
end
I.ApplyDragonguardOperativeStatus = ApplyDragonguardOperativeStatus

-- Canonical ESO Companions + Account-Wide Keepsake Buffs (passive without summoning)
-- Intro quest IDs verified against LibQuestData v2.79 (all rep=0 one-time per-character unlocks).
Trackers.COMPANION_CATALOG = {
    { key = "bastian",  letter = "B", name = "Bastian Hallix",      collectibleId = 9245,  introQuestId = 6626, keepsake = "bastian's julianos medallion", perk = "Upgraded looted potions" },
    { key = "mirri",    letter = "M", name = "Mirri Elendis",       collectibleId = 9353,  introQuestId = 6648, keepsake = "ancient anticipations idol",   perk = "Bonus treasure chest loot" },
    { key = "ember",    letter = "E", name = "Ember",               collectibleId = 9911,  introQuestId = 6771, keepsake = "luxury thieves tools",         perk = "Hidden pickpocket wallets" },
    { key = "isobel",   letter = "I", name = "Isobel Veloise",      collectibleId = 9912,  introQuestId = 6760, keepsake = "stendarr's sweets vault",      perk = "Bonus World Boss packs" },
    { key = "sharp",    letter = "S", name = "Sharp-as-Night",      collectibleId = 11113, introQuestId = 7017, keepsake = "sharp's handmade fishing lure",perk = "Faster fishing & trophy fish" },
    { key = "azandar",  letter = "A", name = "Azandar al-Cybiades", collectibleId = 11114, introQuestId = 7021, keepsake = "abyssal tea set",              perk = "Research portfolios in containers" },
    { key = "tanlorin", letter = "T", name = "Tanlorin",            collectibleId = 12172, introQuestId = 7186, keepsake = "garland ring humming pick",    perk = "Lockpicking time & force chance" },
    { key = "zerith",   letter = "Z", name = "Zerith-var",          collectibleId = 12173, introQuestId = 7221, keepsake = "ja'kh's bell of bounty",       perk = "Highlights heavy sacks" },
}

--------------------------------------------------------------------------------
-- Lightweight Live Snapshots (Entitlements, Currencies, Riding, LFG, Legerdemain, Login/Hirelings)
--------------------------------------------------------------------------------

local function SnapshotAccountEntitlements(acctRec)
    if not acctRec then return end
    local unlocked = (IsCollectibleUnlocked and IsCollectibleUnlocked(SUMMERSET_DLC_COLLECTIBLE_ID) == true) or false
    local isPlus = (IsESOPlusSubscriber and IsESOPlusSubscriber() == true) or false
    acctRec.hasSummersetAccess = unlocked or isPlus
end

local function ApplyTransmuteCrystals(acctRec, amount, now)
    if not acctRec or CURT_CHAOTIC_CREATIA == nil or CURRENCY_LOCATION_ACCOUNT == nil then return false end
    local cur = (type(amount) == "number") and amount
        or (type(GetCurrencyAmount) == "function" and GetCurrencyAmount(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT))
    if type(cur) ~= "number" then return false end
    local changed = (acctRec.transmuteCrystals ~= cur)
    acctRec.transmuteCrystals = cur
    if type(GetMaxPossibleCurrency) == "function" then
        local maxCap = GetMaxPossibleCurrency(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT)
        if type(maxCap) == "number" and maxCap > 0 then
            acctRec.transmuteCrystalsMax = maxCap
        end
    end
    acctRec.transmuteCrystalsUpdated = now or GetTimeStamp()
    return changed
end

local function ApplyUndauntedKeys(acctRec, amount, now)
    if not acctRec or CURT_UNDAUNTED_KEYS == nil or CURRENCY_LOCATION_ACCOUNT == nil then return false end
    local keys = (type(amount) == "number") and amount
        or (type(GetCurrencyAmount) == "function" and GetCurrencyAmount(CURT_UNDAUNTED_KEYS, CURRENCY_LOCATION_ACCOUNT))
    if type(keys) ~= "number" then return false end
    local changed = (acctRec.undauntedKeys ~= keys)
    acctRec.undauntedKeys = keys
    acctRec.undauntedKeysUpdated = now or GetTimeStamp()
    return changed
end

local function SnapshotTransmuteCrystals(acctRec, now)
    ApplyTransmuteCrystals(acctRec, nil, now)
end

local function SnapshotUndauntedKeys(acctRec, now)
    ApplyUndauntedKeys(acctRec, nil, now)
end

local function SnapshotRiding(charRec, todayKey, now)
    if IsCurrentCampaignVengeanceRuleset and IsCurrentCampaignVengeanceRuleset() then
        return
    end
    local inv, maxInv, stam, maxStam, spd, maxSpd = GetRidingStats()
    local r = charRec.riding
    r.capacity = inv or 0
    r.maxCapacity = (maxInv and maxInv > 0) and maxInv or 60
    r.stamina = stam or 0
    r.maxStamina = (maxStam and maxStam > 0) and maxStam or 60
    r.speed = spd or 0
    r.maxSpeed = (maxSpd and maxSpd > 0) and maxSpd or 60

    r.maxed = (r.capacity >= r.maxCapacity) and (r.stamina >= r.maxStamina) and (r.speed >= r.maxSpeed)

    local remainingMs = GetTimeUntilCanBeTrained and GetTimeUntilCanBeTrained() or 0
    local remainingSecs = remainingMs / 1000
    if remainingSecs > 1 then
        r.trainedDay = todayKey
        r.nextTrainTime = now + remainingSecs
    else
        r.nextTrainTime = 0
        if r.trainedDay and r.trainedDay >= todayKey then
            r.trainedDay = nil
        end
    end
end

local function SnapshotLFG(charRec, todayKey)
    local lfg = charRec.lfg
    lfg.dungeonNextReset = nil
    lfg.bgNextReset = nil

    if (charRec.level or 1) < 10 then return end
    if not GetLFGCooldownTimeRemainingSeconds then return end

    -- Random Dungeon daily transmute bonus cooldown
    if LFG_COOLDOWN_DUNGEON_REWARD_GRANTED then
        local dungeonCooldown = GetLFGCooldownTimeRemainingSeconds(LFG_COOLDOWN_DUNGEON_REWARD_GRANTED) or 0
        if dungeonCooldown > 0 then
            lfg.dungeonDoneDay = todayKey
        elseif lfg.dungeonDoneDay and lfg.dungeonDoneDay >= todayKey then
            lfg.dungeonDoneDay = nil
        end
    end

    -- Random Battleground daily transmute bonus cooldown (bracket-agnostic across Low/Non-CP/CP)
    if LFG_COOLDOWN_BATTLEGROUND_REWARD_GRANTED then
        local bgCooldown = GetLFGCooldownTimeRemainingSeconds(LFG_COOLDOWN_BATTLEGROUND_REWARD_GRANTED) or 0
        if bgCooldown > 0 then
            lfg.bgDoneDay = todayKey
        elseif lfg.bgDoneDay and lfg.bgDoneDay >= todayKey then
            lfg.bgDoneDay = nil
        end
    end
end

local function SnapshotLegerdemain(charRec, todayKey)
    local leg = charRec.legerdemain
    if not GetFenceSellTransactionInfo or not GetFenceLaunderTransactionInfo then return end

    local fMax, fUsed = GetFenceSellTransactionInfo()
    local lMax, lUsed = GetFenceLaunderTransactionInfo()

    leg.dayKey = todayKey
    leg.fenceMax = fMax or 0
    leg.fenceUsed = fUsed or 0
    leg.launderMax = lMax or 0
    leg.launderUsed = lUsed or 0

    if leg.fenceMax > 0 and leg.fenceUsed >= leg.fenceMax and leg.launderMax > 0 and leg.launderUsed >= leg.launderMax then
        leg.doneDay = todayKey
    elseif leg.doneDay and leg.doneDay >= todayKey then
        leg.doneDay = nil
    end
end

local function SnapshotAccountLoginAndHirelings(acctRec, charRec, todayKey, now, reason)
    -- Pure "last logged in on {DATE}" account record (Daily Login Rewards were retired in ESO Update 49)
    acctRec.lastLoginDay = todayKey
    acctRec.lastLoginTime = now

    -- Zero-cost unread mail count (works without opening mailbox)
    local unreadCount = (GetNumUnreadMail and GetNumUnreadMail()) or 0
    acctRec.mailUnreadCount = unreadCount

    -- Per-character hireling mail inference:
    -- Since ESO Update 37, all crafting hireling ranks (including Rank 3) deliver once per daily server reset
    -- upon character login/zone-load. Tracked per character against todayKey so Alt B logging in after Alt A
    -- scanned mailbox still infers Alt B's mail, while UI opens / manual refreshes never falsely infer delivery.
    if reason == "login" then
        local maxHireRank = 0
        for _, rank in pairs(charRec.hirelings or {}) do
            if rank and rank > maxHireRank then
                maxHireRank = rank
            end
        end
        if maxHireRank > 0 then
            local lastHireDay = charRec.hirelingLastDay
            if lastHireDay == nil and type(charRec.hirelingLastCheck) == "number" and charRec.hirelingLastCheck > 0 then
                lastHireDay = DT.ResetTime.GetServerDayKey(DT.server, charRec.hirelingLastCheck)
                charRec.hirelingLastDay = lastHireDay
            end
            -- Trigger once per daily server reset when this character logs in
            if (lastHireDay or 0) < todayKey then
                charRec.hirelingLastDay = todayKey
                charRec.hirelingLastCheck = now
                -- If mailbox hasn't already been scanned in this character session, infer an unread hireling mail
                if not I.sessionMailScanned then
                    local inferredExpiry = now + (HIRELING_EXPIRY_DAYS * SECONDS_IN_DAY)
                    if not acctRec.mailInferredExpiresAt or inferredExpiry < acctRec.mailInferredExpiresAt then
                        acctRec.mailInferredExpiresAt = inferredExpiry
                        acctRec.mailInferredFromChar = charRec.name
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Currency Listener & Public Snapshot / Event Registration Entrypoints
--------------------------------------------------------------------------------

local function OnCurrencyUpdate(eventCode, currencyType, currencyLocation, newAmount, oldAmount, reason)
    if CURRENCY_LOCATION_ACCOUNT ~= nil and currencyLocation ~= CURRENCY_LOCATION_ACCOUNT then return end
    local isKeys = (CURT_UNDAUNTED_KEYS ~= nil and currencyType == CURT_UNDAUNTED_KEYS)
    local isTransmute = (CURT_CHAOTIC_CREATIA ~= nil and currencyType == CURT_CHAOTIC_CREATIA)
    if not isKeys and not isTransmute then return end
    if not DT.DataStore or not DT.DataStore.root then return end

    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
    if not acctRec then return end

    local now = GetTimeStamp()
    local changed = false
    if isKeys then
        changed = ApplyUndauntedKeys(acctRec, newAmount, now)
    else
        changed = ApplyTransmuteCrystals(acctRec, newAmount, now)
    end
    if changed then
        NotifyUI()
    end
end

function Trackers.SnapshotAll(reason)
    if not DT.DataStore or not DT.DataStore.root then return end

    local now = GetTimeStamp()
    local todayKey = DT.ResetTime.GetServerDayKey(DT.server, now)
    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not acctRec or not charRec then return end

    -- Basic character identity
    charRec.name = zo_strformat("<<1>>", GetUnitName("player"))
    charRec.classId = GetUnitClassId("player")
    charRec.className = zo_strformat("<<1>>", GetUnitClass("player"))
    charRec.alliance = GetUnitAlliance("player")
    charRec.level = GetUnitLevel("player")
    charRec.cp = GetPlayerChampionPointsEarned and GetPlayerChampionPointsEarned() or 0
    charRec.lastSeen = now

    -- Heavy static progression snapshot: always runs on login/logout/manual/reset/first-run;
    -- throttled to once per 30s on repeated UI opens to avoid GC and C-API spikes.
    local runFullProgression = (lastProgressionSnapshotTime == 0)
        or (reason ~= "ui_open")
        or ((now - lastProgressionSnapshotTime) >= PROGRESSION_SNAPSHOT_THROTTLE_SECS)
    if runFullProgression then
        lastProgressionSnapshotTime = now
        if I.SnapshotSkillLinesAndPassives then I.SnapshotSkillLinesAndPassives(charRec) end
        if I.SnapshotCertificationsAndUnlocks then I.SnapshotCertificationsAndUnlocks(charRec) end
        if I.SnapshotCraftingLeveled then I.SnapshotCraftingLeveled(charRec) end
        if I.SnapshotTraitResearch then I.SnapshotTraitResearch(charRec, now) end
        if I.SnapshotResearchScroll then I.SnapshotResearchScroll(charRec, now) end
        if I.SnapshotCompanions then I.SnapshotCompanions(acctRec, charRec) end
        if I.SnapshotPrimaryHomeInfo then I.SnapshotPrimaryHomeInfo(acctRec) end
    end

    -- Fast live state snapshot: always runs
    SnapshotAccountEntitlements(acctRec)
    SnapshotTransmuteCrystals(acctRec, now)
    SnapshotUndauntedKeys(acctRec, now)
    SnapshotRiding(charRec, todayKey, now)
    SnapshotLFG(charRec, todayKey)
    SnapshotLegerdemain(charRec, todayKey)
    if I.SnapshotActiveJournal then I.SnapshotActiveJournal(charRec, todayKey, now) end
    SnapshotAccountLoginAndHirelings(acctRec, charRec, todayKey, now, reason)
end

function Trackers.RegisterMinimalEvents()
    if eventsRegistered then return end
    eventsRegistered = true

    if I.RegisterQuestEvents then
        I.RegisterQuestEvents()
    end

    -- Account currency updates (Undaunted Keys & Transmute Crystals; filtered in C++ when supported)
    if EVENT_CURRENCY_UPDATE then
        if REGISTER_FILTER_CURRENCY_TYPE and EVENT_MANAGER.AddFilterForEvent then
            if CURT_UNDAUNTED_KEYS ~= nil then
                local nsKeys = DT.name .. "_CurrencyKeys"
                EVENT_MANAGER:RegisterForEvent(nsKeys, EVENT_CURRENCY_UPDATE, OnCurrencyUpdate)
                EVENT_MANAGER:AddFilterForEvent(nsKeys, EVENT_CURRENCY_UPDATE, REGISTER_FILTER_CURRENCY_TYPE, CURT_UNDAUNTED_KEYS)
            end
            if CURT_CHAOTIC_CREATIA ~= nil then
                local nsTransmute = DT.name .. "_CurrencyTransmute"
                EVENT_MANAGER:RegisterForEvent(nsTransmute, EVENT_CURRENCY_UPDATE, OnCurrencyUpdate)
                EVENT_MANAGER:AddFilterForEvent(nsTransmute, EVENT_CURRENCY_UPDATE, REGISTER_FILTER_CURRENCY_TYPE, CURT_CHAOTIC_CREATIA)
            end
        else
            EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_CURRENCY_UPDATE, OnCurrencyUpdate)
        end
    end

    if I.RegisterMailAndChatterEvents then
        I.RegisterMailAndChatterEvents()
    end

    if I.RegisterPrimaryHomeEvents then
        I.RegisterPrimaryHomeEvents()
    end
end
