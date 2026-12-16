-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- TrackersMailAndZone.lua: Companions & Keepsakes snapshot, Shadowy Supplier chatter listener,
-- debounced mailbox scanner, and zone-scoped Dragonguard Sanctum Supply Chest listener.

local DT = DailyTracker
local Trackers = DT.Trackers
local I = Trackers._internal

local SafeLower = I.SafeLower
local NotifyUI = I.NotifyUI
local SECONDS_IN_DAY = I.SECONDS_IN_DAY

local MAIL_SCAN_DEBOUNCE_MS = 80
local MAIL_EMPTY_FALLBACK_MS = 400
local MAIL_SCAN_UPDATE_NAME = (DT.name or "DailyTracker") .. "_MailScan"
local DRAGONGUARD_SANCTUM_ZONE_ID = 1146

-- Transient interaction/listener state
local inRemainsSilentChatter = false
local remainsSilentSawGiftMenu = false
local mailboxOpen = false
local mailScanPending = false
local pendingRemovedMailIds = {}
local closeMailboxHooked = false
local dragonguardLootRegistered = false
local lastSanctumChestTargetMs = 0
local keepsakeCollectibleCache = nil -- [compKey] = collectibleId (populated lazily once per session)

-- Localized NPC names for Remains-Silent (Shadowy Supplier) across official ESO client locales
local REMAINS_SILENT_NAMES = {
    "remains-silent",       -- EN
    "bleibt-stumm",         -- DE
    "garde-le-silence",     -- FR
    "хранит-молчание",      -- RU
    "остается-немой",       -- RU variant
    "остаётся-немой",       -- RU variant
    "guarda-silencio",      -- ES
    "permanece-silenciosa", -- ES variant
    "沈黙を保つ",            -- JP
    "静寂を保つ",            -- JP variant
    "沈黙者",                -- JP variant
    "保持沉默",              -- ZH
    "默然",                  -- ZH variant
}

-- Localized interactable names for Dragonguard Supply Chest (only active inside zoneId 1146)
local SUPPLY_CHEST_PATTERNS = {
    "supply chest",             -- EN
    "dragonguard supply",       -- EN
    "vorratstruhe",             -- DE
    "vorratsbehälter",          -- DE variant
    "coffre de ravitaillement", -- FR
    "cache de fournitures",     -- FR variant
    "сундук с припасами",       -- RU
    "припасы драконьей стражи", -- RU variant
    "cofre de suministros",     -- ES
    "補給箱",                    -- JP / ZH-TW
    "補給品",                    -- JP variant
    "补给箱",                    -- ZH-CN
}

--------------------------------------------------------------------------------
-- Companions & Account-Wide Keepsake Buffs
--------------------------------------------------------------------------------

-- Collectible category types that can NEVER hold Companion Keepsakes (skips ~99% of ESO's 4,500+ collectibles)
local NON_KEEPSAKE_CATEGORY_TYPES = {}
do
    local excludedTypes = {
        COLLECTIBLE_CATEGORY_TYPE_MOUNT, COLLECTIBLE_CATEGORY_TYPE_VANITY_PET,
        COLLECTIBLE_CATEGORY_TYPE_COSTUME, COLLECTIBLE_CATEGORY_TYPE_HAT,
        COLLECTIBLE_CATEGORY_TYPE_HAIR, COLLECTIBLE_CATEGORY_TYPE_FACIAL_HAIR_HORNS,
        COLLECTIBLE_CATEGORY_TYPE_FACIAL_ACCESSORY, COLLECTIBLE_CATEGORY_TYPE_PIERCING_JEWELRY,
        COLLECTIBLE_CATEGORY_TYPE_HEAD_MARKING, COLLECTIBLE_CATEGORY_TYPE_BODY_MARKING,
        COLLECTIBLE_CATEGORY_TYPE_SKIN, COLLECTIBLE_CATEGORY_TYPE_POLYMORPH,
        COLLECTIBLE_CATEGORY_TYPE_PERSONALITY, COLLECTIBLE_CATEGORY_TYPE_EMOTE,
        COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE, COLLECTIBLE_CATEGORY_TYPE_ABILITY_SKIN,
        COLLECTIBLE_CATEGORY_TYPE_PLAYER_FX_OVERRIDE, COLLECTIBLE_CATEGORY_TYPE_HOUSE,
        COLLECTIBLE_CATEGORY_TYPE_FURNITURE, COLLECTIBLE_CATEGORY_TYPE_HOUSE_BANK,
        COLLECTIBLE_CATEGORY_TYPE_MEMENTO, COLLECTIBLE_CATEGORY_TYPE_ASSISTANT,
        COLLECTIBLE_CATEGORY_TYPE_COMPANION, COLLECTIBLE_CATEGORY_TYPE_DLC,
        COLLECTIBLE_CATEGORY_TYPE_CHAPTER, COLLECTIBLE_CATEGORY_TYPE_COMBINATION_FRAGMENT,
        COLLECTIBLE_CATEGORY_TYPE_TRIBUTE_PATRON,
    }
    for _, catType in pairs(excludedTypes) do
        NON_KEEPSAKE_CATEGORY_TYPES[catType] = true
    end
end

local function EscapeLuaPattern(s)
    return (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
end

-- Word-bounded match for pure-ASCII tokens (prevents "ember" matching "remember");
-- plain substring match for multi-byte UTF-8 locales (RU/JP/ZH) where Lua %a is ASCII-only.
local function TextContainsCompanionToken(haystack, token)
    if not haystack or haystack == "" or not token or token == "" then
        return false
    end
    if token:find("[\128-\255]") then
        return haystack:find(token, 1, true) ~= nil
    end
    local pat = "[^%a]" .. EscapeLuaPattern(token) .. "[^%a]"
    return (" " .. haystack .. " "):find(pat) ~= nil
end

local function EnsureKeepsakeCache()
    if keepsakeCollectibleCache ~= nil then return keepsakeCollectibleCache end
    keepsakeCollectibleCache = {}

    if not GetNumCollectibleCategories or not GetCollectibleCategoryInfo or not GetCollectibleId or not GetCollectibleInfo then
        return keepsakeCollectibleCache
    end

    local totalCompanions = #Trackers.COMPANION_CATALOG
    local resolvedCount = 0
    local wantedByName = {}
    for _, comp in ipairs(Trackers.COMPANION_CATALOG) do
        wantedByName[comp.keepsake] = comp.key
    end

    local upgradeCandidates = {}
    local usedCids = {}

    local function ScanCollectibleIds(topIdx, subIdx, count)
        if not count or count <= 0 or resolvedCount >= totalCompanions then return end

        -- Fast O(1) category filter per subcategory: skip cosmetic/housing/outfit/mount/pet/companion/DLC subcategories
        if subIdx ~= nil then
            local firstCid = GetCollectibleId(topIdx, subIdx, 1)
            if firstCid and firstCid > 0 then
                local firstCatType = (GetCollectibleCategoryType and GetCollectibleCategoryType(firstCid))
                    or select(8, GetCollectibleInfo(firstCid))
                if firstCatType ~= nil and NON_KEEPSAKE_CATEGORY_TYPES[firstCatType] then
                    return
                end
            end
        end

        for cIdx = 1, count do
            local cid = GetCollectibleId(topIdx, subIdx, cIdx)
            if cid and cid > 0 then
                local cName, cDesc, _, _, _, _, _, cType, cHint = GetCollectibleInfo(cid)
                if cType == nil or not NON_KEEPSAKE_CATEGORY_TYPES[cType] then
                    local lowerName = SafeLower(zo_strformat and zo_strformat("<<1>>", cName or "") or (cName or ""))
                    local matchKey = wantedByName[lowerName]
                    if matchKey and not keepsakeCollectibleCache[matchKey] then
                        keepsakeCollectibleCache[matchKey] = cid
                        usedCids[cid] = true
                        resolvedCount = resolvedCount + 1
                        if resolvedCount >= totalCompanions then
                            return
                        end
                    else
                        table.insert(upgradeCandidates, {
                            cid = cid,
                            name = lowerName,
                            desc = SafeLower(zo_strformat and zo_strformat("<<1>>", cDesc or "") or (cDesc or "")),
                            hint = SafeLower(zo_strformat and zo_strformat("<<1>>", cHint or "") or (cHint or "")),
                        })
                    end
                end
            end
        end
    end

    local numTop = GetNumCollectibleCategories() or 0
    for topIdx = 1, numTop do
        if resolvedCount >= totalCompanions then break end
        local _, numSub, numTopCollectibles = GetCollectibleCategoryInfo(topIdx)
        ScanCollectibleIds(topIdx, nil, numTopCollectibles)
        if resolvedCount < totalCompanions and GetCollectibleSubCategoryInfo then
            for subIdx = 1, (numSub or 0) do
                if resolvedCount >= totalCompanions then break end
                local _, numSubCollectibles = GetCollectibleSubCategoryInfo(topIdx, subIdx)
                ScanCollectibleIds(topIdx, subIdx, numSubCollectibles)
            end
        end
    end

    -- Non-English locale fallback: match each unresolved companion's localized name from
    -- GetCollectibleInfo(comp.collectibleId) against the ~20-40 Upgrade collectibles scanned above.
    if resolvedCount < totalCompanions and #upgradeCandidates > 0 then
        for _, comp in ipairs(Trackers.COMPANION_CATALOG) do
            if not keepsakeCollectibleCache[comp.key] then
                local locRaw = GetCollectibleInfo(comp.collectibleId)
                local locFull = SafeLower(zo_strformat and zo_strformat("<<1>>", locRaw or "") or (locRaw or ""))
                local tokens = {}
                if locFull ~= "" then
                    table.insert(tokens, locFull)
                    local firstSpace = locFull:match("^([^%s]+)")
                    if firstSpace and firstSpace ~= locFull and #firstSpace >= 4 then
                        table.insert(tokens, firstSpace)
                    end
                    local firstHyphen = locFull:match("^([^%s%-]+)")
                    if firstHyphen and firstHyphen ~= locFull and firstHyphen ~= firstSpace and #firstHyphen >= 4 then
                        table.insert(tokens, firstHyphen)
                    end
                end

                if #tokens > 0 then
                    local matchedCid = nil
                    for tIdx = 1, #tokens do
                        local tok = tokens[tIdx]
                        for cIdx = 1, #upgradeCandidates do
                            local cand = upgradeCandidates[cIdx]
                            if not usedCids[cand.cid] and cand.cid ~= comp.collectibleId then
                                if TextContainsCompanionToken(cand.name, tok)
                                    or TextContainsCompanionToken(cand.desc, tok)
                                    or TextContainsCompanionToken(cand.hint, tok)
                                then
                                    matchedCid = cand.cid
                                    break
                                end
                            end
                        end
                        if matchedCid then break end
                    end
                    if matchedCid then
                        keepsakeCollectibleCache[comp.key] = matchedCid
                        usedCids[matchedCid] = true
                        resolvedCount = resolvedCount + 1
                    end
                end
            end
        end
    end

    return keepsakeCollectibleCache
end

local function SnapshotCompanions(acctRec, charRec)
    if not GetCollectibleInfo then return end

    charRec.companions = charRec.companions or {}
    acctRec.companionBuffs = acctRec.companionBuffs or {}

    for _, comp in ipairs(Trackers.COMPANION_CATALOG) do
        local cid = comp.collectibleId
        local _, _, _, _, unlocked = GetCollectibleInfo(cid)
        local introDone = (not comp.introQuestId)
            or (type(HasCompletedQuest) ~= "function")
            or (HasCompletedQuest(comp.introQuestId) == true)
        local blockedByIntro = IsCollectibleBlocked and GetCollectibleBlockReason
            and IsCollectibleBlocked(cid)
            and (GetCollectibleBlockReason(cid) == COLLECTIBLE_USAGE_BLOCK_REASON_COMPANION_INTRO_QUEST)
        charRec.companions[comp.key] = (unlocked == true) and introDone and (not blockedByIntro)
    end

    -- Account-wide Keepsake passive buffs (permanent without summoning)
    local ksCache = EnsureKeepsakeCache()
    for _, comp in ipairs(Trackers.COMPANION_CATALOG) do
        local kCid = ksCache[comp.key]
        if kCid and kCid > 0 then
            local unlocked = (IsCollectibleUnlocked and IsCollectibleUnlocked(kCid))
                or (select(5, GetCollectibleInfo(kCid)) == true)
            acctRec.companionBuffs[comp.key] = (unlocked == true)
        end
    end
end
I.SnapshotCompanions = SnapshotCompanions

--------------------------------------------------------------------------------
-- NPC Chatter & Shadowy Supplier (Remains-Silent)
--------------------------------------------------------------------------------

local function IsRemainsSilentName(rawName)
    if not rawName or rawName == "" then return false end
    local lower = SafeLower(zo_strformat("<<1>>", rawName))
    for _, pat in ipairs(REMAINS_SILENT_NAMES) do
        if lower:find(pat, 1, true) then
            return true
        end
    end
    return false
end

local function MarkShadowySupplierDone()
    if not DT.DataStore or not DT.DataStore.root then return end
    local todayKey = DT.ResetTime.GetTodayKey(DT.server)
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not charRec then return end
    charRec.unlocks.shadowySupplier = true
    charRec.tasks.shadowy_supplier = charRec.tasks.shadowy_supplier or {}
    charRec.tasks.shadowy_supplier.doneDay = todayKey
    charRec.tasks.shadowy_supplier.startedDay = nil
    charRec.tasks.shadowy_supplier.hasActiveQuest = nil
    charRec.tasks.shadowy_supplier.readyQuests = nil
    charRec.tasks.shadowy_supplier.readyToTurnIn = nil
    NotifyUI()
end

local function OnRemainsSilentConversationUpdated(eventCode, conversationBodyText, conversationOptionCount)
    if not inRemainsSilentChatter then return end
    local count = conversationOptionCount or 0
    -- optionCount excludes "Goodbye" (added by ESOUI Lua after looping 1..optionCount).
    -- Initial "<Remain silent.>" has optionCount == 1; selecting it shows >= 2 gift choices;
    -- choosing a gift drops optionCount to 0 (closing line + Goodbye).
    if count >= 2 then
        remainsSilentSawGiftMenu = true
    elseif remainsSilentSawGiftMenu and count == 0 then
        MarkShadowySupplierDone()
    end
end

local function OnRemainsSilentLootReceived(eventCode, receivedBy, itemName, quantity, soundCategory, lootType, isSelf)
    if inRemainsSilentChatter and isSelf then
        MarkShadowySupplierDone()
    end
end

local function CleanupRemainsSilentChatter()
    if inRemainsSilentChatter then
        EVENT_MANAGER:UnregisterForEvent(DT.name .. "_RemainsSilent", EVENT_CONVERSATION_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(DT.name .. "_RemainsSilent", EVENT_LOOT_RECEIVED)
        inRemainsSilentChatter = false
        remainsSilentSawGiftMenu = false
    end
end

local function OnChatterBegin(eventCode, optionCount)
    CleanupRemainsSilentChatter()

    local interactName = zo_strformat("<<1>>", GetUnitName("interact") or "")
    I.lastInteractName = interactName

    if IsRemainsSilentName(interactName) then
        local startOptions = optionCount or 0
        if startOptions == 0 then
            -- Already claimed today (0 chatter options -> only Goodbye shown)
            if DT.DataStore and DT.DataStore.root then
                local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
                if charRec and charRec.unlocks.shadowySupplier then
                    MarkShadowySupplierDone()
                end
            end
        else
            -- Temporarily listen ONLY while talking to Remains-Silent
            inRemainsSilentChatter = true
            remainsSilentSawGiftMenu = (startOptions >= 2)
            EVENT_MANAGER:RegisterForEvent(DT.name .. "_RemainsSilent", EVENT_CONVERSATION_UPDATED, OnRemainsSilentConversationUpdated)
            EVENT_MANAGER:RegisterForEvent(DT.name .. "_RemainsSilent", EVENT_LOOT_RECEIVED, OnRemainsSilentLootReceived)
        end
    end
end

local function OnChatterEnd()
    I.lastInteractName = ""
    CleanupRemainsSilentChatter()
end

--------------------------------------------------------------------------------
-- Debounced Mailbox Scanner
--------------------------------------------------------------------------------

local function IsMailIdPendingRemoval(mailId, removedList)
    if not removedList or #removedList == 0 or not AreId64sEqual then
        return false
    end
    for i = 1, #removedList do
        if AreId64sEqual(mailId, removedList[i]) then
            return true
        end
    end
    return false
end

local function ScanMailbox()
    if not DT.DataStore or not DT.DataStore.root then return end

    local now = GetTimeStamp()
    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
    if not acctRec then return end
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)

    local removedIds = pendingRemovedMailIds
    pendingRemovedMailIds = {}
    mailScanPending = false

    local count = 0
    local unreadCount = 0
    local earliestExpiresAt = nil
    local earliestSubject = nil
    local earliestIsSubDay = false

    local mailId = (GetNextMailId and GetMailItemInfo) and GetNextMailId() or nil
    while mailId do
        local skip = IsMailIdPendingRemoval(mailId, removedIds)
        if not skip then
            local _, _, subject, _, unread, _, _, _, numAttachments, attachedMoney, codAmount, expiresInDays, _, category = GetMailItemInfo(mailId)
            local isReadEmptyInfoOnly = (MAIL_CATEGORY_INFO_ONLY_SYSTEM_MAIL ~= nil)
                and (category == MAIL_CATEGORY_INFO_ONLY_SYSTEM_MAIL)
                and (not unread)
                and ((numAttachments or 0) == 0)
                and ((attachedMoney or 0) == 0)
                and ((codAmount or 0) == 0)

            if not isReadEmptyInfoOnly then
                count = count + 1
                if unread then
                    unreadCount = unreadCount + 1
                end
                if expiresInDays ~= nil then
                    local isSubDay = (expiresInDays <= 0)
                    -- expiresInDays is a floored integer (0 == "<1 day" remaining, up to 24h left)
                    -- Use SECONDS_IN_DAY - 1 so daysLeft is strictly < 1 immediately at scan time
                    local expiresAt = isSubDay and (now + SECONDS_IN_DAY - 1) or (now + (expiresInDays * SECONDS_IN_DAY))
                    local isEarlier = (not earliestExpiresAt) or (expiresAt < earliestExpiresAt)
                    if isEarlier then
                        earliestExpiresAt = expiresAt
                        earliestSubject = subject or ""
                        earliestIsSubDay = isSubDay
                    end
                end
            end
        end
        mailId = GetNextMailId(mailId)
    end

    acctRec.mailCount = count
    acctRec.mailLastScanTime = now
    acctRec.mailEarliestExpiresAt = earliestExpiresAt
    acctRec.mailEarliestSubject = earliestSubject
    acctRec.mailSubDayAtScan = (earliestExpiresAt and earliestIsSubDay) and true or nil
    local apiUnread = (GetNumUnreadMail and GetNumUnreadMail()) or unreadCount
    acctRec.mailUnreadCount = (#removedIds > 0) and unreadCount or apiUnread

    -- Real mailbox contents are now authoritative; clear inferred hireling alert
    I.sessionMailScanned = true
    acctRec.mailInferredExpiresAt = nil
    acctRec.mailInferredFromChar = nil
    if charRec then
        charRec.hirelingLastDay = DT.ResetTime.GetServerDayKey(DT.server, now)
        charRec.hirelingLastCheck = now
    end

    NotifyUI()
end

local function CancelScheduledMailScan()
    EVENT_MANAGER:UnregisterForUpdate(MAIL_SCAN_UPDATE_NAME)
    mailScanPending = false
end

local function DoMailScan()
    CancelScheduledMailScan()
    if not mailboxOpen then
        pendingRemovedMailIds = {}
        return
    end
    ScanMailbox()
end

local function ScheduleMailScan(delayMs)
    if not mailboxOpen then return end
    mailScanPending = true
    EVENT_MANAGER:UnregisterForUpdate(MAIL_SCAN_UPDATE_NAME)
    EVENT_MANAGER:RegisterForUpdate(MAIL_SCAN_UPDATE_NAME, delayMs or MAIL_SCAN_DEBOUNCE_MS, DoMailScan)
end

local function FlushPendingMailScanBeforeClose()
    if not mailboxOpen then return end
    if mailScanPending or #pendingRemovedMailIds > 0 then
        CancelScheduledMailScan()
        ScanMailbox()
    end
end

local function OnMailOpenMailbox()
    mailboxOpen = true
    mailScanPending = false
    pendingRemovedMailIds = {}
    -- Scan immediately if inbox headers are already populated; otherwise schedule a 400ms fallback
    -- while mailboxOpen is true so an already-empty cached inbox still clears stale mailCount /
    -- mailInferredExpiresAt even if EVENT_MAIL_INBOX_UPDATE never fires (and any inbox update cancels it).
    if GetNextMailId and GetNextMailId() ~= nil then
        ScanMailbox()
    else
        ScheduleMailScan(MAIL_EMPTY_FALLBACK_MS)
    end
end

local function OnMailCloseMailbox()
    -- Flush pending removals/changes if closed without the global CloseMailbox pre-hook
    -- (e.g. combat, ESC, or server-forced close).
    if mailboxOpen and (#pendingRemovedMailIds > 0 or (mailScanPending and GetNextMailId and GetNextMailId() ~= nil)) then
        CancelScheduledMailScan()
        ScanMailbox()
    end
    mailboxOpen = false
    CancelScheduledMailScan()
    pendingRemovedMailIds = {}
end

local function OnMailEvent()
    if mailboxOpen then
        ScheduleMailScan()
    end
end

local function OnMailRemoved(eventCode, mailId)
    if not mailboxOpen then return end
    if mailId ~= nil then
        table.insert(pendingRemovedMailIds, mailId)
    end
    ScheduleMailScan()
end

function I.RegisterMailAndChatterEvents()
    -- NPC Chatter (quest giver attribution + Shadowy Supplier)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_CHATTER_BEGIN, OnChatterBegin)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_CHATTER_END, OnChatterEnd)

    -- Mailbox lifecycle (fires ONLY while player interacts with their mailbox)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_OPEN_MAILBOX, OnMailOpenMailbox)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_CLOSE_MAILBOX, OnMailCloseMailbox)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_INBOX_UPDATE, OnMailEvent)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_REMOVED, OnMailRemoved)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_TAKE_ALL_ATTACHMENTS_IN_CATEGORY_RESPONSE, OnMailEvent)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS, OnMailEvent)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_TAKE_ATTACHED_MONEY_SUCCESS, OnMailEvent)
    EVENT_MANAGER:RegisterForEvent(DT.name, EVENT_MAIL_READABLE, OnMailEvent)
    if not closeMailboxHooked and type(ZO_PreHook) == "function" then
        closeMailboxHooked = true
        ZO_PreHook("CloseMailbox", FlushPendingMailScanBeforeClose)
    end
end

--------------------------------------------------------------------------------
-- Zone-Scoped Dragonguard Sanctum Supply Chest Listener (zoneId 1146 ONLY)
--------------------------------------------------------------------------------

local function IsSupplyChestName(rawName)
    if not rawName or rawName == "" then return false end
    local lower = SafeLower(zo_strformat("<<1>>", rawName))
    for _, pat in ipairs(SUPPLY_CHEST_PATTERNS) do
        if lower:find(pat, 1, true) then
            return true
        end
    end
    return false
end

local function MarkDragonguardChestLooted()
    if not DT.DataStore or not DT.DataStore.root then return end
    local todayKey = DT.ResetTime.GetTodayKey(DT.server)
    local acctRec = DT.DataStore.GetAccountRecord(DT.server, DT.account, true)
    local charRec = DT.DataStore.GetCharacterRecord(DT.server, DT.account, DT.charId, true)
    if not acctRec or not charRec then return end
    local isComplete, numCompleted, numRequired = I.QueryDragonguardOperativeStatus()
    if isComplete == false then
        -- Ignore false-positive Tideholm/Sanctum chest/container loot if this character lacks achievement 2612
        -- (never clear acctRec.dragonguardChestDoneDay!)
        I.ApplyDragonguardOperativeStatus(charRec, false, numCompleted, numRequired)
        return
    elseif isComplete == nil and not (charRec.unlocks and charRec.unlocks.dragonguardChest) then
        return
    end
    I.ApplyDragonguardOperativeStatus(charRec, true, numCompleted, numRequired)
    if acctRec.dragonguardChestDoneDay == todayKey then
        return
    end
    acctRec.dragonguardChestDoneDay = todayKey
    acctRec.dragonguardChestLootedBy = DT.charName

    NotifyUI()
end

local function OnDragonguardInteractResult(eventCode, result, interactTargetName)
    if CLIENT_INTERACT_RESULT_SUCCESS and result ~= CLIENT_INTERACT_RESULT_SUCCESS then
        return
    end
    if IsSupplyChestName(interactTargetName) then
        lastSanctumChestTargetMs = GetGameTimeMilliseconds()
    end
end

local function OnDragonguardLootUpdated()
    if GetLootTargetInfo then
        local targetName = GetLootTargetInfo()
        if IsSupplyChestName(targetName) then
            lastSanctumChestTargetMs = GetGameTimeMilliseconds()
        end
    end
end

local function OnDragonguardLootReceived(eventCode, receivedBy, itemName, quantity, soundCategory, lootType, isSelf)
    if not isSelf then return end

    local matched = false
    if GetLootTargetInfo and IsSupplyChestName(GetLootTargetInfo()) then
        matched = true
    elseif lastSanctumChestTargetMs > 0 and (GetGameTimeMilliseconds() - lastSanctumChestTargetMs) <= 5000 then
        matched = true
    elseif GetGameCameraInteractableActionInfo then
        local _, interactName = GetGameCameraInteractableActionInfo()
        if IsSupplyChestName(interactName) then
            matched = true
        end
    end

    if matched then
        lastSanctumChestTargetMs = 0
        MarkDragonguardChestLooted()
    end
end

function Trackers.UpdateDragonguardZoneListener()
    local zIdx = GetUnitZoneIndex and GetUnitZoneIndex("player")
    local zoneId = (zIdx and GetZoneId) and GetZoneId(zIdx) or 0
    local zoneName = SafeLower(GetPlayerActiveZoneName and GetPlayerActiveZoneName() or "")
    local inSanctum = (zoneId == DRAGONGUARD_SANCTUM_ZONE_ID)
        or (zoneName:find("dragonguard sanctum", 1, true) ~= nil)
        or (zoneName:find("tideholm", 1, true) ~= nil)

    local ns = DT.name .. "_DGSanctumLoot"
    if inSanctum and not dragonguardLootRegistered then
        dragonguardLootRegistered = true
        lastSanctumChestTargetMs = 0
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_CLIENT_INTERACT_RESULT, OnDragonguardInteractResult)
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_LOOT_UPDATED, OnDragonguardLootUpdated)
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_LOOT_RECEIVED, OnDragonguardLootReceived)
    elseif not inSanctum and dragonguardLootRegistered then
        dragonguardLootRegistered = false
        lastSanctumChestTargetMs = 0
        EVENT_MANAGER:UnregisterForEvent(ns, EVENT_CLIENT_INTERACT_RESULT)
        EVENT_MANAGER:UnregisterForEvent(ns, EVENT_LOOT_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(ns, EVENT_LOOT_RECEIVED)
    end
end
