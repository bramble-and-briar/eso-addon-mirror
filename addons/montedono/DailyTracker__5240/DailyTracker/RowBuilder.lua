-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- RowBuilder.lua: Public RowBuilder facade, all-accounts alert summary,
-- dynamic event/zone discovery, TO DO mirror, and ordered character-tab row builder.

local DT = DailyTracker

DT.RowBuilder = DT.RowBuilder or {}
local RowBuilder = DT.RowBuilder
local Internal = RowBuilder._internal

local BLANK_CELL = Internal.BLANK_CELL
local EMPTY_TABLE = Internal.EMPTY_TABLE

local HasActiveQuestEntry = Internal.HasActiveQuestEntry
local GetEffectiveMailExpiry = Internal.GetEffectiveMailExpiry
local FormatMailExpiry = Internal.FormatMailExpiry
local IsAccountTalesOfTributeUnlocked = Internal.IsAccountTalesOfTributeUnlocked
local EvalStandardDailyTask = Internal.EvalStandardDailyTask
local EvalRiding = Internal.EvalRiding
local EvalCrafting = Internal.EvalCrafting
local EvalLFG = Internal.EvalLFG
local EvalCharacterLevel = Internal.EvalCharacterLevel
local EvalClassSkills = Internal.EvalClassSkills
local EvalDualSkillLine = Internal.EvalDualSkillLine
local EvalLegerdemain = Internal.EvalLegerdemain
local EvalSkillWithOptionalDaily = Internal.EvalSkillWithOptionalDaily
local EvalAccountLogin = Internal.EvalAccountLogin
local EvalAccountMail = Internal.EvalAccountMail
local EvalDragonguardChest = Internal.EvalDragonguardChest
local EvalCraftingLeveled = Internal.EvalCraftingLeveled
local EvalTraitResearch = Internal.EvalTraitResearch
local EvalResearchScroll = Internal.EvalResearchScroll
local EvalCompanions = Internal.EvalCompanions
local EvalAccountCompanionBuffs = Internal.EvalAccountCompanionBuffs
local EvalAccountSetStationsSummary = Internal.EvalAccountSetStationsSummary

-- Non-quest rows can never be READY_TURN_IN, so TO DO scanning can fast-path on doThis overrides.
local NON_QUEST_TODO_ROWS = {
    char_level        = true,
    companions        = true,
    skill_class       = true,
    skill_antiquities = true,
    skill_ava         = true,
    skill_legerdemain = true,
    craft_leveled     = true,
    trait_research    = true,
    research_scroll   = true,
    riding            = true,
    dragonguard_chest = true,
    random_dungeon    = true,
    battleground      = true,
    skill_psijic      = true,
}

-- Session memoization of pre-upgrade pinned evt_/zone_ IDs whose labels could not be resolved on any server.
local unresolvedPinnedLabelCache = {}

-- Static eval options for core daily task rows (avoids per-cell table allocations).
local OPTS_SHADOWY_SUPPLIER   = { title = "Shadowy Supplier (Remains-Silent)", unlockKey = "shadowySupplier" }
local OPTS_DRAGONGUARD        = { title = "Dragonguard Sanctum Dailies", unlockKey = "dragonguard" }
local OPTS_TOT_UNLOCKED       = { title = "Tales of Tribute Daily", unlockKey = "talesOfTribute", isUnlocked = true }
local OPTS_TOT_LOCKED         = { title = "Tales of Tribute Daily", unlockKey = "talesOfTribute", isUnlocked = false }
local OPTS_UNDAUNTED_MAJ      = { title = "Undaunted Pledge: Maj al-Ragath", minLevel = 45 }
local OPTS_UNDAUNTED_GLIRION  = { title = "Undaunted Pledge: Glirion", minLevel = 45 }
local OPTS_UNDAUNTED_URGARLAG = { title = "Undaunted Pledge: Urgarlag", minLevel = 45 }
local OPTS_INFINITE_ARCHIVE   = { title = "Infinite Archive Daily" }

-- Canonical catalog Event Daily rows (matches QuestCatalog.lua; revealed when settings.showAllRows == true)
local CANONICAL_EVENT_ROWS = {
    { id = "evt_cyro_bruma",         label = "Event: Bruma" },
    { id = "evt_cyro_cheydinhal",    label = "Event: Cheydinhal" },
    { id = "evt_cyro_chorrol",       label = "Event: Chorrol" },
    { id = "evt_cyro_cropsford",     label = "Event: Cropsford" },
    { id = "evt_cyro_vlastarus",     label = "Event: Vlastarus" },
    { id = "evt_imperial_city",      label = "Event: Imperial City" },
    { id = "evt_witches_crow",       label = "Event: Crowborne Horror" },
    { id = "evt_witches_hollowjack", label = "Event: Hollowjack" },
    { id = "evt_old_life",           label = "Event: Old Life" },
    -- New Life Festival: Breda (9) + Anicus Novius (8)
    { id = "evt_nl_castle_charm",    label = "Breda: Castle Charm" },
    { id = "evt_nl_fish_boon",       label = "Breda: Fish Boon Feast" },
    { id = "evt_nl_five_clawed",     label = "Breda: Five-Clawed Guile" },
    { id = "evt_nl_lava_foot",       label = "Breda: Lava Foot Stomp" },
    { id = "evt_nl_mud_ball",        label = "Breda: Mud Ball Merriment" },
    { id = "evt_nl_signal_fire",     label = "Breda: Signal Fire Sprint" },
    { id = "evt_nl_snow_bear",       label = "Breda: Snow Bear Plunge" },
    { id = "evt_nl_stonetooth",      label = "Breda: Stonetooth Bash" },
    { id = "evt_nl_war_orphan",      label = "Breda: War Orphan's Sojourn" },
    { id = "evt_nl_betnikh",         label = "Anicus: Betnikh's Boon" },
    { id = "evt_nl_cold_war",        label = "Anicus: Cold War" },
    { id = "evt_nl_desert_sea",      label = "Anicus: Desert and the Sea" },
    { id = "evt_nl_dragons_hoard",   label = "Anicus: Dragon's Hoard" },
    { id = "evt_nl_food",            label = "Anicus: Food for New Life" },
    { id = "evt_nl_dakoi",           label = "Anicus: Hunt for Dakoi" },
    { id = "evt_nl_garth",           label = "Anicus: Judgment of Garth" },
    { id = "evt_nl_mudman",          label = "Anicus: The Mudman" },
    { id = "evt_jesters",            label = "Event: Jester's Festival" },
    { id = "evt_jubilee",            label = "Event: Anniversary Jubilee" },
    { id = "evt_zenithar",           label = "Event: Zeal of Zenithar" },
}

-- Seasonal holiday festival event rows (only available while that festival is active)
local SEASONAL_HOLIDAY_EVENTS = {
    evt_witches_crow       = true,
    evt_witches_hollowjack = true,
    evt_old_life           = true,
    evt_new_life           = true,
    evt_nl_castle_charm    = true,
    evt_nl_fish_boon       = true,
    evt_nl_five_clawed     = true,
    evt_nl_lava_foot       = true,
    evt_nl_mud_ball        = true,
    evt_nl_signal_fire     = true,
    evt_nl_snow_bear       = true,
    evt_nl_stonetooth      = true,
    evt_nl_war_orphan      = true,
    evt_nl_betnikh         = true,
    evt_nl_cold_war        = true,
    evt_nl_desert_sea      = true,
    evt_nl_dragons_hoard   = true,
    evt_nl_food            = true,
    evt_nl_dakoi           = true,
    evt_nl_garth           = true,
    evt_nl_mudman          = true,
    evt_jesters            = true,
    evt_jubilee            = true,
    evt_zenithar           = true,
    evt_whitestrake        = true,
    evt_undaunted_event    = true,
    evt_pan_tamriel        = true,
}

local function IsSeasonalHolidayEvent(evtKey)
    if SEASONAL_HOLIDAY_EVENTS[evtKey] then return true end
    if type(evtKey) ~= "string" then return false end
    return evtKey:sub(1, 12) == "evt_holiday_" or evtKey:sub(1, 7) == "evt_nl_"
end

-- Maps multi-row seasonal events to their shared festival family so completing/accepting
-- any quest in a festival marks the whole festival as currently active on that server.
local function GetSeasonalFestivalGroup(evtKey)
    if evtKey == "evt_new_life" or evtKey == "evt_old_life"
        or (type(evtKey) == "string" and evtKey:sub(1, 7) == "evt_nl_")
    then
        return "new_life"
    elseif evtKey == "evt_witches_crow" or evtKey == "evt_witches_hollowjack" then
        return "witches"
    end
    return evtKey
end

local function GetServersTable()
    if not DT.DataStore then return EMPTY_TABLE end
    if DT.DataStore.GetServers then
        return DT.DataStore.GetServers() or EMPTY_TABLE
    end
    return (DT.DataStore.root and DT.DataStore.root.servers) or EMPTY_TABLE
end

--------------------------------------------------------------------------------
-- All-Accounts Alert Summary (Top Strip + /dt alerts)
--------------------------------------------------------------------------------

local function CompareAccountAlerts(a, b)
    if a.severity ~= b.severity then return a.severity < b.severity end
    local ka, kb = a.sortKey or 9999, b.sortKey or 9999
    if ka ~= kb then return ka < kb end
    return a.text < b.text
end

local function CompareDynamicEntries(a, b)
    if a.label ~= b.label then return a.label < b.label end
    return a.id < b.id
end

function RowBuilder.GetAccountAlerts()
    local alerts = {}
    if not DT.DataStore then return alerts end
    local servers = GetServersTable()
    if next(servers) == nil then return alerts end

    local settings = DT.DataStore.GetSettings() or EMPTY_TABLE
    local warnDays = settings.mailWarnDays or 7
    local critDays = settings.mailCriticalDays or 3
    local now = GetTimeStamp()

    for server, srvRec in pairs(servers) do
        -- Skip PTS alerts while playing on Live megaservers
        if server ~= "PTS" or DT.server == "PTS" then
            local todayKey = DT.ResetTime.GetTodayKey(server)
            for acctName, acctRec in pairs(srvRec.accounts or EMPTY_TABLE) do
                local hasChars = acctRec.characters and next(acctRec.characters) ~= nil
                local hasLogin = (acctRec.lastLoginDay ~= nil) or ((acctRec.lastLoginTime or 0) > 0)
                if hasChars or hasLogin then
                    local tier = DT.DataStore.GetAccountTier(acctName)
                    local displayAcct = acctRec.displayName or acctRec.account or acctName
                    local shortAcct = tostring(displayAcct):gsub("^@", "")

                    -- Mail expiration alert
                    if tier ~= "vanity" or settings.alertVanityMail then
                        local expTs, isInferred, _, isSubDayAtScan = GetEffectiveMailExpiry(acctRec)
                        if expTs then
                            local daysLeft = DT.ResetTime.GetDaysRemaining(expTs, now)
                            if type(daysLeft) == "number" and daysLeft == daysLeft then
                                local label, level = FormatMailExpiry(daysLeft, isInferred, isSubDayAtScan, critDays, warnDays)
                                if level == "crit" then
                                    table.insert(alerts, {
                                        severity = 1,
                                        sortKey = daysLeft,
                                        text = string.format("|cFF5555MAIL %s(%s): %s|r", shortAcct, server, label),
                                    })
                                elseif level == "warn" then
                                    table.insert(alerts, {
                                        severity = 2,
                                        sortKey = daysLeft,
                                        text = string.format("|cFFDD44Mail %s(%s): %s|r", shortAcct, server, label),
                                    })
                                end
                            end
                        elseif (acctRec.mailUnreadCount or 0) > 0 then
                            table.insert(alerts, {
                                severity = 2,
                                sortKey = 999,
                                text = string.format("|cFFDD44Mail %s(%s): %d unread|r", shortAcct, server, acctRec.mailUnreadCount),
                            })
                        end
                    end

                    -- Daily Login alert (Primary/Alternate by default, optional for Vanity)
                    if tier ~= "vanity" or settings.alertVanityLogin then
                        if type(acctRec.lastLoginDay) ~= "number" or acctRec.lastLoginDay < todayKey then
                            table.insert(alerts, {
                                severity = 3,
                                sortKey = 9999,
                                text = string.format("|c99CCFFLogin %s(%s)|r", shortAcct, server),
                            })
                        end
                    end
                end
            end
        end
    end

    table.sort(alerts, CompareAccountAlerts)
    return alerts
end

--------------------------------------------------------------------------------
-- Build Complete Ordered Row List for a View Tab
--------------------------------------------------------------------------------

local function IsEventRecRecentlyActive(evtRec, todayKey, lookbackDays)
    if type(evtRec) ~= "table" then return false end
    -- Require a live quest pickup (acceptedDay) or completion (doneDay) within a tight window
    -- so pre-existing banked journal quests cannot mark an off-season festival as active.
    local activeWindow = math.min(math.max(tonumber(lookbackDays) or 14, 0), 2)
    if type(evtRec.acceptedDay) == "number" then
        local age = DT.ResetTime.DaysBetweenKeys(todayKey, evtRec.acceptedDay)
        if age >= 0 and age <= activeWindow then
            return true
        end
    end
    if type(evtRec.doneDay) == "number" then
        local age = DT.ResetTime.DaysBetweenKeys(todayKey, evtRec.doneDay)
        if age >= 0 and age <= activeWindow then
            return true
        end
    end
    return false
end

local function ShouldShowDynamicRow(entriesByChar, charsById, todayKey, lookbackDays, rowId)
    if DT.DataStore.IsRowPinned(rowId) then return true end
    for _, entry in pairs(entriesByChar) do
        if HasActiveQuestEntry(entry) and entry.startedDay then
            return true
        end
        if entry.doneDay and DT.ResetTime.DaysBetweenKeys(todayKey, entry.doneDay) <= lookbackDays then
            return true
        end
    end
    if type(charsById) == "table" then
        for _, charRec in pairs(charsById) do
            if charRec and DT.DataStore.GetOverride(charRec, rowId, todayKey) ~= nil then
                return true
            end
        end
    end
    return false
end

function RowBuilder.BuildRowsForTab(tab, characters, numVisibleCols, uiState)
    local rows = {}
    if not tab then return rows end

    local server = tab.server
    local todayKey = DT.ResetTime.GetTodayKey(server)
    local todayStr = DT.ResetTime.FormatDayKey(todayKey)
    local secsUntilReset = DT.ResetTime.GetSecondsUntilNextReset(server)
    local now = GetTimeStamp()
    local settings = DT.DataStore.GetSettings() or EMPTY_TABLE
    local warnDays = settings.mailWarnDays or 7
    local critDays = settings.mailCriticalDays or 3
    local lookbackDays = settings.lookbackDays or 14
    local showAllRows = (settings.showAllRows == true)
    local showMaxedSkills = (settings.showMaxedSkillRows == true)

    local charsById = {}
    local realChars = {}
    for _, charRec in ipairs(characters) do
        if not charRec.isPlaceholder then
            table.insert(realChars, charRec)
            if charRec.charId then
                charsById[charRec.charId] = charRec
            end
        end
    end

    local sectionsById = {}
    local sectionVisibleRowsById = {}

    local function WrapCachedEval(rowDef)
        if not rowDef or rowDef._evalCached or type(rowDef.eval) ~= "function" then return end
        local origEval = rowDef.eval
        local cache = {}
        if rowDef.isAccountRow and not tab.isCombinedVanity then
            local cacheCol1 = {}
            rowDef.eval = function(c, visColIndex, globalColIndex)
                if visColIndex == 1 then
                    local res = cacheCol1[c]
                    if res ~= nil then return res end
                    res = origEval(c, visColIndex, globalColIndex)
                    cacheCol1[c] = res
                    return res
                end
                local res = cache[c]
                if res ~= nil then return res end
                res = origEval(c, visColIndex, globalColIndex)
                cache[c] = res
                return res
            end
        else
            rowDef.eval = function(c, visColIndex, globalColIndex)
                local res = cache[c]
                if res ~= nil then return res end
                res = origEval(c, visColIndex, globalColIndex)
                cache[c] = res
                return res
            end
        end
        rowDef._evalCached = true
    end

    local function FilterMaxedRows(rowDefs)
        if showAllRows or showMaxedSkills or #realChars == 0 then
            return rowDefs
        end
        local filtered = {}
        for _, rowDef in ipairs(rowDefs) do
            if not rowDef.autoHideIfAllMax or DT.DataStore.IsRowPinned(rowDef.id) then
                table.insert(filtered, rowDef)
            else
                local evalCache = {}
                local allMax = true
                for _, ch in ipairs(realChars) do
                    local res = rowDef.eval(ch)
                    evalCache[ch] = res
                    if not res or res.isMaxed ~= true then
                        allMax = false
                    end
                end
                if not allMax then
                    local origEval = rowDef.eval
                    rowDef.eval = function(c, visColIndex, globalColIndex)
                        if evalCache[c] ~= nil then
                            return evalCache[c]
                        end
                        local r = origEval(c, visColIndex, globalColIndex)
                        evalCache[c] = r
                        return r
                    end
                    rowDef._evalCached = true
                    table.insert(filtered, rowDef)
                end
            end
        end
        return filtered
    end

    local function BuildStandardSection(sectionId, sectionLabel, sectionRows)
        local visible = {}
        for _, rowDef in ipairs(sectionRows) do
            if showAllRows or not DT.DataStore.IsRowHidden(rowDef.id) then
                local hideForAllDone = false
                if rowDef.autoHideIfAllDone and not showAllRows
                    and not DT.DataStore.IsRowPinned(rowDef.id)
                    and #realChars > 0 and type(rowDef.eval) == "function"
                then
                    local origEval = rowDef.eval
                    local evalCache = {}
                    local anyDone = false
                    local anyEligibleNotDone = false
                    for _, ch in ipairs(realChars) do
                        local res = origEval(ch)
                        evalCache[ch] = res
                        if res then
                            if res.isDoneToday then
                                anyDone = true
                            elseif not res.isUnavailable and res.bg ~= RowBuilder.COLORS.NA then
                                anyEligibleNotDone = true
                            end
                        end
                    end
                    if anyDone and not anyEligibleNotDone then
                        hideForAllDone = true
                    else
                        rowDef.eval = function(c, visColIndex, globalColIndex)
                            if evalCache[c] ~= nil then
                                return evalCache[c]
                            end
                            local r = origEval(c, visColIndex, globalColIndex)
                            evalCache[c] = r
                            return r
                        end
                        rowDef._evalCached = true
                    end
                end
                if not hideForAllDone then
                    table.insert(visible, rowDef)
                end
            end
        end
        if #visible > 0 then
            sectionVisibleRowsById[sectionId] = visible
            local isCollapsed = DT.DataStore.IsSectionCollapsed and DT.DataStore.IsSectionCollapsed(sectionId) or false
            local headerLabel = isCollapsed
                and string.format("[+] %s (%d)", sectionLabel, #visible)
                or string.format("[-] %s", sectionLabel)
            local secRows = {
                {
                    id = sectionId,
                    label = headerLabel,
                    isSection = true,
                    isReorderableSection = true,
                    isCollapsibleSection = true,
                    isActivityCollapsible = true,
                    collapseKey = sectionId,
                    isCollapsed = isCollapsed,
                    itemCount = #visible,
                    tooltip = (DT.IsGamepadMode and DT.IsGamepadMode())
                        and string.format("%s\n|cAAAAAA(Press Primary to %s; use Actions to reorder or expand/collapse)|r",
                            sectionLabel, isCollapsed and "expand" or "collapse")
                        or string.format("%s\n|cAAAAAA(Left-click to %s; right-click to reorder or expand/collapse)|r",
                            sectionLabel, isCollapsed and "expand" or "collapse"),
                },
            }
            if not isCollapsed then
                for _, rowDef in ipairs(visible) do
                    table.insert(secRows, rowDef)
                end
            end
            sectionsById[sectionId] = secRows
        end
    end

    -- Account-level lookup caches for this tab build
    local function GetAccountCacheKey(charRec)
        local acctName = charRec and charRec.account
        if not acctName then return "" end
        if DT.DataStore.NormalizeAccountName then
            return DT.DataStore.NormalizeAccountName(acctName)
        end
        return tostring(acctName):lower()
    end

    local acctRecordCache = {}
    local function GetAccountRecordForChar(charRec)
        local cacheKey = GetAccountCacheKey(charRec)
        if cacheKey == "" then return nil end
        local cached = acctRecordCache[cacheKey]
        if cached == nil then
            cached = DT.DataStore.GetAccountRecord(server, charRec.account, false) or false
            acctRecordCache[cacheKey] = cached
        end
        return cached or nil
    end

    local totUnlockedCache = {}
    local function IsTalesOfTributeUnlockedForChar(charRec)
        if charRec and charRec.unlocks and charRec.unlocks.talesOfTribute then
            return true
        end
        local cacheKey = GetAccountCacheKey(charRec)
        if cacheKey == "" then return false end
        local cached = totUnlockedCache[cacheKey]
        if cached == nil then
            local acctRec = DT.DataStore.GetAccountRecord(server, charRec.account, false)
            cached = IsAccountTalesOfTributeUnlocked(acctRec)
            totUnlockedCache[cacheKey] = cached
        end
        return cached
    end

    local summersetCache = {}
    local function HasJewelryAccessForChar(charRec)
        local cacheKey = GetAccountCacheKey(charRec)
        if cacheKey == "" then return true end
        local cached = summersetCache[cacheKey]
        if cached == nil then
            local acctRec = DT.DataStore.GetAccountRecord(server, charRec.account, false)
            cached = (not acctRec) or (acctRec.hasSummersetAccess ~= false)
            summersetCache[cacheKey] = cached
        end
        return cached
    end

    local firstPrimaryOrAltCache = {}
    local function IsFirstPrimaryOrAltForChar(charRec)
        if not charRec or not charRec.charId then return false end
        if tab.isCombinedVanity or (tab.tier ~= "primary" and tab.tier ~= "alternate") then
            return false
        end
        local cached = firstPrimaryOrAltCache[charRec.charId]
        if cached == nil then
            if DT.DataStore and DT.DataStore.IsFirstPrimaryOrAltChar then
                cached = DT.DataStore.IsFirstPrimaryOrAltChar(charRec, server) == true
            else
                cached = (realChars[1] == charRec)
            end
            firstPrimaryOrAltCache[charRec.charId] = cached
        end
        return cached
    end

    -- 1. CRAFTING & RIDING SECTION
    local craftingRows = FilterMaxedRows({
        { id = "crafting", label = "Crafting", eval = function(c) return EvalCrafting(c, todayKey, HasJewelryAccessForChar(c), todayStr) end },
        { id = "craft_leveled", label = "Leveled", autoHideIfAllMax = true, eval = function(c) return EvalCraftingLeveled(c, todayKey, HasJewelryAccessForChar(c)) end },
        { id = "trait_research", label = "Trait Research", autoHideIfAllMax = true, eval = function(c) return EvalTraitResearch(c, todayKey, now, HasJewelryAccessForChar(c), IsFirstPrimaryOrAltForChar(c)) end },
        { id = "research_scroll", label = "Research Scroll", autoHideIfAllMax = true, eval = function(c) return EvalResearchScroll(c, todayKey, now, HasJewelryAccessForChar(c), IsFirstPrimaryOrAltForChar(c)) end },
        { id = "riding", label = "Riding", autoHideIfAllMax = true, eval = function(c) return EvalRiding(c, todayKey, now, server, todayStr, secsUntilReset) end },
    })
    BuildStandardSection("_sec_crafting", "CRAFTING & RIDING", craftingRows)

    -- 2. DAILY ACTIVITIES SECTION
    local function MakeStandardTaskRow(id, label, opts)
        return {
            id = id,
            label = label,
            eval = function(c)
                return EvalStandardDailyTask(c, c.tasks and c.tasks[id], id, todayKey, opts, todayStr)
            end,
        }
    end

    local dragonguardRow = MakeStandardTaskRow("dragonguard", "Dragonguard", OPTS_DRAGONGUARD)
    local hideDragonguardChestForAllNA = false
    if not showAllRows and not DT.DataStore.IsRowPinned("dragonguard_chest") and #realChars > 0 then
        local origDgEval = dragonguardRow.eval
        local dgEvalCache = {}
        local allDragonguardNA = true
        for _, ch in ipairs(realChars) do
            local res = origDgEval(ch)
            dgEvalCache[ch] = res
            local isNA = (res ~= nil) and (res.bg == RowBuilder.COLORS.NA or res.text == "N/A")
            local hasChestUnlock = (ch.unlocks and ch.unlocks.dragonguardChest == true)
            if (not isNA) or hasChestUnlock then
                allDragonguardNA = false
            end
        end
        dragonguardRow.eval = function(c, visColIndex, globalColIndex)
            if dgEvalCache[c] ~= nil then
                return dgEvalCache[c]
            end
            local r = origDgEval(c, visColIndex, globalColIndex)
            dgEvalCache[c] = r
            return r
        end
        dragonguardRow._evalCached = true
        hideDragonguardChestForAllNA = allDragonguardNA
    end

    local dailyRows = {
        MakeStandardTaskRow("shadowy_supplier", "Shadowy Supplier", OPTS_SHADOWY_SUPPLIER),
        dragonguardRow,
    }
    if not hideDragonguardChestForAllNA then
        table.insert(dailyRows, {
            id = "dragonguard_chest",
            label = "Dragonguard Chest",
            autoHideIfAllDone = true,
            eval = function(c)
                return EvalDragonguardChest(c, GetAccountRecordForChar(c), todayKey, server, todayStr, secsUntilReset)
            end,
        })
    end
    table.insert(dailyRows, {
        id = "tales_of_tribute", label = "Tales of Tribute",
        eval = function(c)
            local totOpts = IsTalesOfTributeUnlockedForChar(c) and OPTS_TOT_UNLOCKED or OPTS_TOT_LOCKED
            return EvalStandardDailyTask(c, c.tasks and c.tasks.tales_of_tribute, "tales_of_tribute", todayKey, totOpts, todayStr)
        end,
    })
    table.insert(dailyRows, MakeStandardTaskRow("undaunted_maj", "Undaunted Maj", OPTS_UNDAUNTED_MAJ))
    table.insert(dailyRows, MakeStandardTaskRow("undaunted_glirion", "Undaunted Glirion", OPTS_UNDAUNTED_GLIRION))
    table.insert(dailyRows, MakeStandardTaskRow("undaunted_urgarlag", "Undaunted Urgarlag", OPTS_UNDAUNTED_URGARLAG))
    table.insert(dailyRows, MakeStandardTaskRow("infinite_archive", "Infinite Archive", OPTS_INFINITE_ARCHIVE))
    table.insert(dailyRows, {
        id = "random_dungeon", label = "Random Dungeon",
        eval = function(c) return EvalLFG(c, "dungeon", "random_dungeon", "Random Dungeon (Transmute Bonus)", todayKey, server, todayStr, secsUntilReset) end,
    })
    table.insert(dailyRows, {
        id = "battleground", label = "Battleground",
        eval = function(c) return EvalLFG(c, "bg", "battleground", "Random Battleground (Transmute Bonus)", todayKey, server, todayStr, secsUntilReset) end,
    })
    BuildStandardSection("_sec_daily", "DAILY ACTIVITIES", dailyRows)

    local pinnedRows = DT.DataStore.GetPinnedRows and DT.DataStore.GetPinnedRows() or EMPTY_TABLE

    -- 3 & 4. DYNAMIC EVENT & ZONE DAILIES SECTIONS
    local function BuildDynamicDailySection(opts)
        local prefix = opts.prefix
        local prefixLen = #prefix
        local field = opts.charField
        local checkSeasonal = (opts.checkSeasonal == true)
        local catalog = {}
        local activeFestivalGroups = {}

        for _, charRec in ipairs(realChars) do
            for key, rec in pairs(charRec[field] or EMPTY_TABLE) do
                if type(rec) == "table" then
                    unresolvedPinnedLabelCache[key] = nil
                    local info = catalog[key]
                    if not info then
                        info = { label = tostring(rec.label or key), byChar = {}, recentlyActive = false }
                        catalog[key] = info
                    end
                    info.byChar[charRec.charId] = rec
                    if checkSeasonal and IsEventRecRecentlyActive(rec, todayKey, lookbackDays) then
                        info.recentlyActive = true
                        activeFestivalGroups[GetSeasonalFestivalGroup(key)] = true
                    end
                end
            end
        end

        if showAllRows and opts.canonicalRows then
            for _, entry in ipairs(opts.canonicalRows) do
                catalog[entry.id] = catalog[entry.id] or { label = entry.label, byChar = {}, recentlyActive = false }
            end
        end

        local canonicalLabels = nil
        local needServerScan = showAllRows or (checkSeasonal and opts.canonicalRows ~= nil)
        local function SeedRow(rowId)
            if type(rowId) ~= "string" or rowId:sub(1, prefixLen) ~= prefix or catalog[rowId] then return end
            local lbl = DT.DataStore.GetPinnedRowLabel and DT.DataStore.GetPinnedRowLabel(rowId) or nil
            if not lbl and opts.canonicalRows then
                if not canonicalLabels then
                    canonicalLabels = {}
                    for _, entry in ipairs(opts.canonicalRows) do
                        canonicalLabels[entry.id] = entry.label
                    end
                end
                lbl = canonicalLabels[rowId]
            end
            local needsLabel = (lbl == nil) and (not unresolvedPinnedLabelCache[rowId])
            catalog[rowId] = {
                label = lbl or rowId,
                byChar = {},
                recentlyActive = false,
                needsLabel = needsLabel,
            }
            if needsLabel or (checkSeasonal and IsSeasonalHolidayEvent(rowId)) then
                needServerScan = true
            end
        end

        for rowId, isPinned in pairs(pinnedRows) do
            if isPinned == true then
                SeedRow(rowId)
            end
        end
        for _, charRec in ipairs(realChars) do
            if type(charRec.overrides) == "table" then
                for rowId in pairs(charRec.overrides) do
                    if type(rowId) == "string" and rowId:sub(1, prefixLen) == prefix
                        and DT.DataStore.GetOverride(charRec, rowId, todayKey) ~= nil
                    then
                        SeedRow(rowId)
                    end
                end
            end
        end
        if checkSeasonal and not needServerScan then
            for key, info in pairs(catalog) do
                if IsSeasonalHolidayEvent(key) and not info.recentlyActive and not activeFestivalGroups[GetSeasonalFestivalGroup(key)] then
                    needServerScan = true
                    break
                end
            end
        end

        if needServerScan then
            local srvRec = DT.DataStore.GetServerRecord and DT.DataStore.GetServerRecord(server, false)
            if srvRec and type(srvRec.accounts) == "table" then
                for _, acctRec in pairs(srvRec.accounts) do
                    if type(acctRec) == "table" and type(acctRec.characters) == "table" then
                        for _, otherChar in pairs(acctRec.characters) do
                            if type(otherChar) == "table" and type(otherChar[field]) == "table" then
                                for key, rec in pairs(otherChar[field]) do
                                    if type(rec) == "table" then
                                        unresolvedPinnedLabelCache[key] = nil
                                        local info = catalog[key]
                                        if not info and showAllRows then
                                            info = { label = tostring(rec.label or key), byChar = {}, recentlyActive = false }
                                            catalog[key] = info
                                        elseif info and info.needsLabel and type(rec.label) == "string" and rec.label ~= "" then
                                            info.label = rec.label
                                            info.needsLabel = false
                                        end
                                        if checkSeasonal and IsEventRecRecentlyActive(rec, todayKey, lookbackDays) then
                                            if info then info.recentlyActive = true end
                                            activeFestivalGroups[GetSeasonalFestivalGroup(key)] = true
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            -- Cross-server label fallback only for pre-upgrade pinned rows still missing a label
            local stillMissingLabel = false
            for _, info in pairs(catalog) do
                if info.needsLabel then
                    stillMissingLabel = true
                    break
                end
            end
            if stillMissingLabel then
                for srvName, otherSrv in pairs(GetServersTable()) do
                    if srvName ~= server and type(otherSrv) == "table" and type(otherSrv.accounts) == "table" then
                        for _, acctRec in pairs(otherSrv.accounts) do
                            if type(acctRec) == "table" and type(acctRec.characters) == "table" then
                                for _, otherChar in pairs(acctRec.characters) do
                                    if type(otherChar) == "table" and type(otherChar[field]) == "table" then
                                        for key, rec in pairs(otherChar[field]) do
                                            local info = catalog[key]
                                            if info and info.needsLabel and type(rec) == "table" and type(rec.label) == "string" and rec.label ~= "" then
                                                info.label = rec.label
                                                info.needsLabel = false
                                                unresolvedPinnedLabelCache[key] = nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            -- Memoize any pinned IDs still unresolved across all servers so subsequent refreshes skip cross-server scans.
            for key, info in pairs(catalog) do
                if info.needsLabel then
                    unresolvedPinnedLabelCache[key] = true
                    info.needsLabel = false
                end
            end
        end

        -- When a multi-quest seasonal festival (e.g. New Life, Witches) is active on this server,
        -- automatically surface all canonical quests belonging to that festival so players can
        -- track every remaining quest without having to accept each one first.
        if checkSeasonal and opts.canonicalRows and next(activeFestivalGroups) ~= nil then
            for _, entry in ipairs(opts.canonicalRows) do
                if activeFestivalGroups[GetSeasonalFestivalGroup(entry.id)] == true then
                    local info = catalog[entry.id]
                    if not info then
                        info = { label = entry.label, byChar = {}, recentlyActive = true, activeFestival = true }
                        catalog[entry.id] = info
                    else
                        info.activeFestival = true
                    end
                end
            end
        end

        local visibleEntries = {}
        for key, info in pairs(catalog) do
            local isActiveFestivalRow = checkSeasonal and (info.activeFestival == true)
            if showAllRows or ((isActiveFestivalRow or ShouldShowDynamicRow(info.byChar, charsById, todayKey, lookbackDays, key)) and not DT.DataStore.IsRowHidden(key)) then
                local isAvailable = (not checkSeasonal) or (not IsSeasonalHolidayEvent(key))
                    or (info.recentlyActive == true) or (activeFestivalGroups[GetSeasonalFestivalGroup(key)] == true)
                table.insert(visibleEntries, { id = key, label = info.label, isAvailable = isAvailable })
            end
        end
        table.sort(visibleEntries, CompareDynamicEntries)

        if #visibleEntries > 0 then
            local rowDefs = {}
            for _, entry in ipairs(visibleEntries) do
                local evalOpts = checkSeasonal
                    and { title = entry.label, isAvailable = entry.isAvailable }
                    or { title = entry.label }
                table.insert(rowDefs, {
                    id = entry.id,
                    label = entry.label,
                    eval = function(charRec)
                        return EvalStandardDailyTask(charRec, charRec[field] and charRec[field][entry.id], entry.id, todayKey, evalOpts, todayStr)
                    end,
                })
            end
            BuildStandardSection(opts.sectionId, opts.sectionLabel, rowDefs)
        end
    end

    BuildDynamicDailySection({
        prefix = "evt_",
        charField = "eventDailies",
        sectionId = "_sec_events",
        sectionLabel = "EVENT DAILIES",
        canonicalRows = CANONICAL_EVENT_ROWS,
        checkSeasonal = true,
    })

    BuildDynamicDailySection({
        prefix = "zone_",
        charField = "zoneDailies",
        sectionId = "_sec_zones",
        sectionLabel = "ZONE DAILIES",
        checkSeasonal = false,
    })

    -- 5. SKILLS & MASTERY SECTION
    local function MakeSkillDailyRow(id, label, skillKey, taskKey, title)
        return {
            id = id,
            label = label,
            autoHideIfAllMax = true,
            eval = function(c) return EvalSkillWithOptionalDaily(c, skillKey, taskKey, id, title, todayKey, todayStr) end,
        }
    end

    local function MakeDualSkillRow(id, label, keyA, shortA, keyB, shortB, title)
        return {
            id = id,
            label = label,
            autoHideIfAllMax = true,
            eval = function(c) return EvalDualSkillLine(c, keyA, shortA, keyB, shortB, id, title, todayKey) end,
        }
    end

    local skillRowDefs = FilterMaxedRows({
        { id = "char_level", label = "Character Level", autoHideIfAllMax = true, eval = function(c) return EvalCharacterLevel(c, todayKey) end },
        { id = "companions", label = "Companions", autoHideIfAllMax = true, eval = function(c) return EvalCompanions(c, todayKey) end },
        { id = "skill_class", label = "Class Skills", autoHideIfAllMax = true, eval = function(c) return EvalClassSkills(c, todayKey) end },
        MakeDualSkillRow("skill_antiquities", "Excavation/Scrying", "excavation", "E", "scrying", "S", "Excavation / Scrying"),
        { id = "skill_legerdemain", label = "Legerdemain", autoHideIfAllMax = true, eval = function(c) return EvalLegerdemain(c, todayKey, todayStr) end },
        MakeSkillDailyRow("skill_db", "Dark Brotherhood", "dark_brotherhood", "db_daily", "Dark Brotherhood"),
        MakeDualSkillRow("skill_ava", "Alliance War", "assault", "A", "support", "S", "Alliance War (Assault / Support)"),
        MakeSkillDailyRow("skill_fighters", "Fighters", "fighters", "fighters_daily", "Fighters Guild"),
        MakeSkillDailyRow("skill_mages", "Mages", "mages", "mages_daily", "Mages Guild"),
        MakeSkillDailyRow("skill_psijic", "Psijic", "psijic", nil, "Psijic Order"),
        MakeSkillDailyRow("skill_thieves", "Thieves", "thieves", "thieves_daily", "Thieves Guild"),
        MakeSkillDailyRow("skill_undaunted_delve", "Undaunted (Delve)", "undaunted", "undaunted_delve", "Undaunted (Bolgrul Delve)"),
    })
    BuildStandardSection("_sec_skills", "SKILLS & MASTERY", skillRowDefs)

    -- 6. ACCOUNT SECTION
    -- For Primary/Alternate accounts with enough visible character columns, lay out horizontally in 2 rows:
    --   Row 1: ACCOUNT | Daily Login | Clear Email | Comp Buffs | Set Stations
    --   Row 2: (empty) | <value>     | <value>     | <value>    | <value>
    -- For Vanity accounts (or narrow tabs with fewer columns), keep vertical.
    local function MakeAccountRowDef(id, label, evalAcctFn, allowOverride)
        return {
            id = id,
            label = label,
            isAccountRow = true,
            scope = "account",
            allowOverride = allowOverride,
            eval = function(charRec, visColIndex)
                if not tab.isCombinedVanity and (visColIndex or 1) > 1 then
                    return BLANK_CELL
                end
                local acctRec = DT.DataStore.GetAccountRecord(server, charRec.account, false)
                return evalAcctFn(acctRec)
            end,
        }
    end

    local accountItemDefs = {
        MakeAccountRowDef("acct_daily_login", "Daily Login", function(a) return EvalAccountLogin(a, todayKey, todayStr) end),
        MakeAccountRowDef("acct_clear_email", "Clear Email", function(a) return EvalAccountMail(a, now, warnDays, critDays) end),
        MakeAccountRowDef("acct_companion_buffs", "Comp Buffs", EvalAccountCompanionBuffs),
        MakeAccountRowDef("acct_set_stations", "Set Stations", EvalAccountSetStationsSummary),
    }

    local visibleAcctItems = {}
    for _, item in ipairs(accountItemDefs) do
        if showAllRows or not DT.DataStore.IsRowHidden(item.id) then
            table.insert(visibleAcctItems, item)
        end
    end

    if #visibleAcctItems > 0 then
        sectionVisibleRowsById["_sec_account"] = visibleAcctItems
        local isAcctCollapsed = DT.DataStore.IsSectionCollapsed and DT.DataStore.IsSectionCollapsed("_sec_account") or false
        local useHorizontalAccount = (not tab.isCombinedVanity) and ((numVisibleCols or 0) >= #visibleAcctItems)
        if isAcctCollapsed then
            sectionsById["_sec_account"] = {
                {
                    id = "_sec_account",
                    label = string.format("[+] ACCOUNT (%d)", #visibleAcctItems),
                    isSection = true,
                    isReorderableSection = true,
                    isCollapsibleSection = true,
                    isActivityCollapsible = true,
                    collapseKey = "_sec_account",
                    isCollapsed = true,
                    itemCount = #visibleAcctItems,
                    tooltip = (DT.IsGamepadMode and DT.IsGamepadMode())
                        and "ACCOUNT\n|cAAAAAA(Press Primary to expand; use Actions to reorder or expand/collapse)|r"
                        or "ACCOUNT\n|cAAAAAA(Left-click to expand; right-click to reorder or expand/collapse)|r",
                },
            }
        elseif useHorizontalAccount then
            sectionsById["_sec_account"] = {
                {
                    id = "_sec_account",
                    label = "[-] ACCOUNT",
                    isSection = true,
                    isReorderableSection = true,
                    isCollapsibleSection = true,
                    isActivityCollapsible = true,
                    collapseKey = "_sec_account",
                    isCollapsed = false,
                    itemCount = #visibleAcctItems,
                    isHorizontalAccountHeader = true,
                    headerCells = visibleAcctItems,
                    tooltip = (DT.IsGamepadMode and DT.IsGamepadMode())
                        and "ACCOUNT\n|cAAAAAA(Press Primary to collapse; use Actions to reorder or expand/collapse)|r"
                        or "ACCOUNT\n|cAAAAAA(Left-click to collapse; right-click to reorder or expand/collapse)|r",
                },
                {
                    id = "_sec_account_values",
                    label = "",
                    isHorizontalAccountValues = true,
                    isAccountRow = true,
                    scope = "account",
                    items = visibleAcctItems,
                },
            }
        else
            BuildStandardSection("_sec_account", "ACCOUNT", visibleAcctItems)
        end
    end

    -- Assemble all non-empty sections in the user's configured section order
    local secOrder = (DT.DataStore.GetSectionOrder and DT.DataStore.GetSectionOrder())
        or { "_sec_crafting", "_sec_daily", "_sec_events", "_sec_zones", "_sec_skills", "_sec_account" }

    -- Auto-hiding "TO DO" section at the very top of character pages:
    -- Collects every visible (non-hidden) row where at least one visible column is ready to turn in
    -- (READY_TURN_IN) or has an active, available, unfinished "Do This" override (even if the row's
    -- home section is collapsed), excluding rows explicitly hidden from TO DO via DataStore.IsTodoRowHidden.
    local function CollectActiveTodoCols(rowDef)
        if not rowDef or not rowDef.id or type(rowDef.eval) ~= "function" then return nil end
        local activeCols = nil

        if rowDef.scope == "account" then
            if not rowDef.allowOverride then return nil end
            if not tab.isCombinedVanity then
                local ch = characters[1]
                if not ch then return nil end
                local acctRec = DT.DataStore.GetAccountRecord(server, ch.account, false)
                if acctRec then
                    local ov = DT.DataStore.GetOverride(acctRec, rowDef.id, todayKey)
                    if ov and ov.doThis then
                        WrapCachedEval(rowDef)
                        local res = rowDef.eval(ch, 1, 1)
                        local isDoThis = (res and res.isDoThisActive == true) or false
                        local isReadyTurnIn = (res and res.isReadyTurnIn == true) or false
                        if isDoThis or isReadyTurnIn then
                            activeCols = {
                                {
                                    colIndex = 1,
                                    alwaysVisible = true,
                                    name = acctRec.displayName or acctRec.account or "Account",
                                    isDoThis = isDoThis,
                                    isReadyTurnIn = isReadyTurnIn,
                                },
                            }
                        end
                    end
                end
                return activeCols
            end

            for colIdx, ch in ipairs(characters) do
                if ch and ch.account then
                    local acctRec = DT.DataStore.GetAccountRecord(server, ch.account, false)
                    if acctRec then
                        local ov = DT.DataStore.GetOverride(acctRec, rowDef.id, todayKey)
                        if ov and ov.doThis then
                            WrapCachedEval(rowDef)
                            local res = rowDef.eval(ch, colIdx, colIdx)
                            local isDoThis = (res and res.isDoThisActive == true) or false
                            local isReadyTurnIn = (res and res.isReadyTurnIn == true) or false
                            if isDoThis or isReadyTurnIn then
                                activeCols = activeCols or {}
                                table.insert(activeCols, {
                                    colIndex = colIdx,
                                    name = acctRec.displayName or acctRec.account or "Account",
                                    isDoThis = isDoThis,
                                    isReadyTurnIn = isReadyTurnIn,
                                })
                            end
                        end
                    end
                end
            end
            return activeCols
        end

        local isNonQuestRow = (NON_QUEST_TODO_ROWS[rowDef.id] == true)
        local wrapped = false
        for colIdx, ch in ipairs(characters) do
            if not ch.isPlaceholder then
                local shouldEval = true
                if isNonQuestRow then
                    local ov = DT.DataStore.GetOverride(ch, rowDef.id, todayKey)
                    shouldEval = (ov ~= nil and ov.doThis == true)
                end
                if shouldEval then
                    if not wrapped then
                        WrapCachedEval(rowDef)
                        wrapped = true
                    end
                    local res = rowDef.eval(ch, colIdx, colIdx)
                    local isDoThis = (res and res.isDoThisActive == true) or false
                    local isReadyTurnIn = (res and res.isReadyTurnIn == true) or false
                    if isDoThis or isReadyTurnIn then
                        activeCols = activeCols or {}
                        local dispName = ch.name or "?"
                        if tab.isCombinedVanity and ch.account and ch.account ~= "" then
                            dispName = string.format("%s (%s)", dispName, ch.account:gsub("^@", ""))
                        end
                        table.insert(activeCols, {
                            colIndex = colIdx,
                            name = dispName,
                            isDoThis = isDoThis,
                            isReadyTurnIn = isReadyTurnIn,
                        })
                    end
                end
            end
        end
        return activeCols
    end

    local todoRowDefs = {}
    local seenTodoIds = {}
    for _, secId in ipairs(secOrder) do
        local visRows = sectionVisibleRowsById[secId]
        if visRows then
            for _, rowDef in ipairs(visRows) do
                if rowDef.id and not seenTodoIds[rowDef.id]
                    and not (DT.DataStore.IsTodoRowHidden and DT.DataStore.IsTodoRowHidden(rowDef.id))
                then
                    local activeCols = CollectActiveTodoCols(rowDef)
                    if activeCols and #activeCols > 0 then
                        seenTodoIds[rowDef.id] = true
                        local todoRow = {}
                        for k, v in pairs(rowDef) do
                            todoRow[k] = v
                        end
                        todoRow.isTodoMirror = true
                        todoRow.todoActiveCols = activeCols
                        table.insert(todoRowDefs, todoRow)
                    end
                end
            end
        end
    end

    if #todoRowDefs > 0 then
        local isTodoCollapsed = DT.DataStore.IsSectionCollapsed and DT.DataStore.IsSectionCollapsed("_sec_todo") or false
        local todoHeaderLabel = isTodoCollapsed
            and string.format("[+] TO DO (%d)", #todoRowDefs)
            or "[-] TO DO"
        table.insert(rows, {
            id = "_sec_todo",
            label = todoHeaderLabel,
            isSection = true,
            isReorderableSection = false,
            isCollapsibleSection = true,
            isActivityCollapsible = true,
            collapseKey = "_sec_todo",
            isCollapsed = isTodoCollapsed,
            itemCount = #todoRowDefs,
            tooltip = (DT.IsGamepadMode and DT.IsGamepadMode())
                and string.format("TO DO\nActive tasks ready to turn in or flagged 'Do This' on this tab.\n|cAAAAAA(Press Primary to %s; use Actions to expand/collapse)|r",
                    isTodoCollapsed and "expand" or "collapse")
                or string.format("TO DO\nActive tasks ready to turn in or flagged 'Do This' on this tab.\n|cAAAAAA(Left-click to %s; right-click to expand/collapse)|r",
                    isTodoCollapsed and "expand" or "collapse"),
        })
        if not isTodoCollapsed then
            for _, r in ipairs(todoRowDefs) do
                table.insert(rows, r)
            end
        end
    end

    for _, secId in ipairs(secOrder) do
        local secRows = sectionsById[secId]
        if secRows then
            for _, r in ipairs(secRows) do
                table.insert(rows, r)
            end
        end
    end

    return rows
end
