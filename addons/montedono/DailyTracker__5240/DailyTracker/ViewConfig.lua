-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- ViewConfig.lua: Tab, column, row, and section visibility, ordering, pinning,
-- collapsing, filter modes, and cross-account feature column queries on DT.DataStore.

local DT = DailyTracker
local DataStore = DT.DataStore
local internal = DataStore._internal

local PREFERRED_SERVERS = internal.PREFERRED_SERVERS
local SERVER_RANK = internal.SERVER_RANK
local TIER_RANK = internal.TIER_RANK

local DeepCopy = internal.DeepCopy
local GetCurrentAccountKey = internal.GetCurrentAccountKey
local NormalizeServerName = internal.NormalizeServerName
local BuildAccountRankMap = internal.BuildAccountRankMap
local BuildOrderedCharIds = internal.BuildOrderedCharIds
local NormalizeCharOrder = internal.NormalizeCharOrder

local SET_STATIONS_FILTER_MODES = { available = true, all = true, missing = true }
local STICKERBOOK_FILTER_MODES = { incomplete = true, summary = true, all = true }

local function IsMapFlag(settingKey, id)
    local settings = DataStore.settings
    return settings ~= nil
        and id ~= nil
        and type(settings[settingKey]) == "table"
        and settings[settingKey][id] == true
end

local function SetMapFlag(settingKey, id, enabled)
    local settings = DataStore.settings
    if not settings or type(id) ~= "string" or id == "" then return end
    if type(settings[settingKey]) ~= "table" then
        settings[settingKey] = {}
    end
    settings[settingKey][id] = enabled and true or nil
end

local function ClearMapFlag(settingKey)
    if not DataStore.settings then return end
    DataStore.settings[settingKey] = {}
end

local function GetEnumSetting(settingKey, validSet, defaultVal)
    local mode = DataStore.settings and DataStore.settings[settingKey]
    if mode ~= nil and validSet[mode] then
        return mode
    end
    return defaultVal
end

local function SetEnumSetting(settingKey, validSet, mode, defaultVal)
    if not DataStore.settings then return end
    DataStore.settings[settingKey] = (mode ~= nil and validSet[mode]) and mode or defaultVal
end

local function BuildAccountFilter(accounts)
    if type(accounts) ~= "table" then return nil end
    local filter = {}
    for _, acct in ipairs(accounts) do
        local norm = DataStore.NormalizeAccountName(acct)
        if norm ~= "" then filter[norm] = true end
    end
    return filter
end

-- Shared helper: reorder an item by 1-based visible targetIndex over hidden items.
-- Returns the new full ID order array if changed, or nil if no-op.
local function ReorderIdsOverHidden(allIds, isHiddenFn, targetId, targetVisibleIndex)
    local count = #allIds
    if count <= 1 then return nil end

    local ids = {}
    local fromIdx = nil
    local fromVisIdx = nil
    local visCount = 0
    for i = 1, count do
        local id = allIds[i]
        ids[i] = id
        if not isHiddenFn(id) then
            visCount = visCount + 1
            if id == targetId then
                fromVisIdx = visCount
            end
        end
        if id == targetId then
            fromIdx = i
        end
    end
    if not fromIdx then return nil end

    if not fromVisIdx then
        local destIdx = math.max(1, math.min(count, math.floor(targetVisibleIndex)))
        if destIdx == fromIdx then return nil end
        table.remove(ids, fromIdx)
        table.insert(ids, destIdx, targetId)
        return ids
    end

    if visCount <= 1 then return nil end
    local destVis = math.max(1, math.min(visCount, math.floor(targetVisibleIndex)))
    if destVis == fromVisIdx then return nil end

    table.remove(ids, fromIdx)

    local visPositions = {}
    for i = 1, #ids do
        if not isHiddenFn(ids[i]) then
            table.insert(visPositions, i)
        end
    end

    local insertIdx = (destVis <= #visPositions)
        and visPositions[destVis]
        or (visPositions[#visPositions] + 1)

    table.insert(ids, insertIdx, targetId)
    return ids
end

-- Shared helper: apply a saved ID order to an already canonically-sorted array of items,
-- appending any newly discovered items at the end in canonical order.
local function ApplyCustomIdOrder(items, getId, savedOrder)
    if type(savedOrder) ~= "table" or #savedOrder == 0 then
        return items
    end
    local byId = {}
    for _, item in ipairs(items) do
        local id = getId(item)
        if id ~= nil and id ~= "" then
            byId[id] = item
        end
    end
    local ordered = {}
    local seen = {}
    for _, id in ipairs(savedOrder) do
        if type(id) == "string" and id ~= "" and byId[id] and not seen[id] then
            seen[id] = true
            table.insert(ordered, byId[id])
        end
    end
    for _, item in ipairs(items) do
        local id = getId(item)
        if id ~= nil and id ~= "" and not seen[id] then
            seen[id] = true
            table.insert(ordered, item)
        end
    end
    return ordered
end

local function ReorderAccountColumn(getColsFn, isHiddenFn, settingKey, colId, targetVisibleIndex)
    if not DataStore.settings or type(colId) ~= "string" or colId == "" or type(targetVisibleIndex) ~= "number" then
        return false
    end
    local allCols = getColsFn(true)
    local allIds = {}
    for i, col in ipairs(allCols) do
        allIds[i] = col.colId
    end
    local newOrder = ReorderIdsOverHidden(allIds, isHiddenFn, colId, targetVisibleIndex)
    if not newOrder then return false end
    DataStore.settings[settingKey] = newOrder
    return true
end

-- Move a character to exact 1-based visible position targetIndex in acctRec.charOrder
-- (accounting for any hidden character columns so Move Left/Right and drag-reorder map cleanly).
-- Returns true if the order changed, false otherwise.
function DataStore.ReorderCharacter(server, accountName, charId, targetIndex)
    if not charId or charId == "" or type(targetIndex) ~= "number" then return false end
    local acctRec = DataStore.GetAccountRecord(server, accountName, false)
    if not acctRec or type(acctRec.characters) ~= "table" or type(acctRec.characters[charId]) ~= "table" then
        return false
    end

    local order = NormalizeCharOrder(acctRec)
    local newOrder = ReorderIdsOverHidden(
        order,
        function(cid) return DataStore.IsCharColHidden(server, accountName, cid) end,
        charId,
        targetIndex
    )
    if not newOrder then return false end
    acctRec.charOrder = newOrder
    return true
end

-- Reset an account's character column order back to live ESO character-select order
-- (for the active account/server) or alphabetical name order (for other accounts/servers).
function DataStore.ResetCharacterOrder(server, accountName)
    server = server or DT.server
    accountName = accountName or DT.account
    local acctRec = DataStore.GetAccountRecord(server, accountName, false)
    if not acctRec or type(acctRec.characters) ~= "table" then return false end

    local liveOrder = nil
    local isCurrentAcct = (server == DT.server)
        and (DataStore.NormalizeAccountName(accountName) == GetCurrentAccountKey())

    if isCurrentAcct and GetNumCharacters and GetCharacterInfo then
        local numChars = GetNumCharacters()
        if numChars > 0 then
            local ids = {}
            for i = 1, numChars do
                local _, _, _, _, _, _, id = GetCharacterInfo(i)
                if id and id ~= "" then
                    table.insert(ids, id)
                end
            end
            if #ids == numChars then
                liveOrder = ids
            end
        end
    end

    acctRec.charOrder = BuildOrderedCharIds(acctRec, liveOrder and { liveOrder } or nil)
    return true
end

-- Return ordered list of view tabs across all recorded servers & accounts.
-- Canonical default order:
--   1. NA Primaries (Settings order) -> 2. NA Alternates (Settings order)
--   3. EU Primaries (Settings order) -> 4. EU Alternates (Settings order)
--   5. PTS Primaries -> PTS Alternates (if any)
--   6. Vanity (NA) -> 7. Vanity (EU) -> 8. Vanity (PTS) (accounts alphabetical within each Vanity tab)
-- If settings.tabOrder is non-empty, preserves custom drag-and-drop order and anchors any newly
-- discovered tab next to its nearest existing default neighbor, locking it into settings.tabOrder.
function DataStore.GetViewTabs(includeHidden)
    local tabs = {}
    if not DataStore.root or type(DataStore.root.servers) ~= "table" then return tabs end

    local settings = DataStore.settings
    local primaryRank = BuildAccountRankMap(settings and settings.primaryAccountOrder)
    local alternateRank = BuildAccountRankMap(settings and settings.alternateAccountOrder)

    local BIG_RANK = 1000000
    local vanityTabs = {}

    local orderedServers = {}
    local seenServers = {}
    for _, server in ipairs(PREFERRED_SERVERS) do
        if type(DataStore.root.servers[server]) == "table" then
            table.insert(orderedServers, server)
            seenServers[server] = true
        end
    end
    local extraServers = {}
    for server, srvRec in pairs(DataStore.root.servers) do
        if type(server) == "string" and server ~= "" and not seenServers[server] and type(srvRec) == "table" then
            table.insert(extraServers, server)
        end
    end
    table.sort(extraServers)
    for _, server in ipairs(extraServers) do
        table.insert(orderedServers, server)
    end

    for _, server in ipairs(orderedServers) do
        local srvRec = DataStore.root.servers[server]
        if type(srvRec) == "table" and type(srvRec.accounts) == "table" then
            local primaries = {}
            local alternates = {}
            local vanityAccounts = {}

            for acctKey, acctRec in pairs(srvRec.accounts) do
                if type(acctRec) == "table" then
                    local hasChars = type(acctRec.characters) == "table" and next(acctRec.characters) ~= nil
                    if hasChars or acctRec.lastLoginDay ~= nil then
                        local tier = DataStore.GetAccountTier(acctKey)
                        if tier == "primary" then
                            table.insert(primaries, {
                                key = acctKey,
                                displayName = acctRec.displayName or acctRec.account or acctKey,
                                tier = tier,
                            })
                        elseif tier == "alternate" then
                            table.insert(alternates, {
                                key = acctKey,
                                displayName = acctRec.displayName or acctRec.account or acctKey,
                                tier = tier,
                            })
                        else
                            table.insert(vanityAccounts, acctKey)
                        end
                    end
                end
            end

            table.sort(primaries, function(a, b)
                local ra = primaryRank[a.key] or BIG_RANK
                local rb = primaryRank[b.key] or BIG_RANK
                if ra ~= rb then return ra < rb end
                return a.key < b.key
            end)

            table.sort(alternates, function(a, b)
                local ra = alternateRank[a.key] or BIG_RANK
                local rb = alternateRank[b.key] or BIG_RANK
                if ra ~= rb then return ra < rb end
                return a.key < b.key
            end)

            for _, group in ipairs({ primaries, alternates }) do
                for _, item in ipairs(group) do
                    local shortName = (item.displayName or item.key):gsub("^@", "")
                    table.insert(tabs, {
                        id = string.format("%s:%s", server, item.key),
                        label = string.format("%s (%s)", shortName, server),
                        server = server,
                        tier = item.tier,
                        accounts = { item.key },
                        isCombinedVanity = false,
                    })
                end
            end

            if #vanityAccounts > 0 then
                vanityAccounts = DataStore.GetOrderedVanityAccounts(server, vanityAccounts)
                table.insert(vanityTabs, {
                    id = string.format("%s:__vanity__", server),
                    label = string.format("Vanity (%s)", server),
                    server = server,
                    tier = "vanity",
                    accounts = vanityAccounts,
                    isCombinedVanity = true,
                })
            end
        end
    end

    for _, vTab in ipairs(vanityTabs) do
        table.insert(tabs, vTab)
    end

    -- Dedicated cross-account Set Stations tab (tracks primary home Grand Master stations)
    table.insert(tabs, {
        id = "__set_stations__",
        label = "Set Stations",
        server = DT.server,
        tier = "meta",
        accounts = {},
        isCombinedVanity = false,
        isSetStationsTab = true,
    })

    -- Dedicated cross-account Stickerbook tab (tracks Item Set Collection progress via LMAS / native API)
    table.insert(tabs, {
        id = "__stickerbook__",
        label = "Stickerbook",
        server = DT.server,
        tier = "meta",
        accounts = {},
        isCombinedVanity = false,
        isStickerbookTab = true,
    })

    local tabOrder = settings and settings.tabOrder
    if type(tabOrder) == "table" and #tabOrder > 0 then
        local byId = {}
        for _, t in ipairs(tabs) do
            byId[t.id] = t
        end

        -- Deduplicate saved tabOrder while preserving all saved IDs (including temporarily absent tabs)
        local posById = {}
        local cleanedOrder = {}
        for _, id in ipairs(tabOrder) do
            if type(id) == "string" and id ~= "" and not posById[id] then
                table.insert(cleanedOrder, id)
                posById[id] = #cleanedOrder
            end
        end
        tabOrder = cleanedOrder
        settings.tabOrder = tabOrder

        local function InsertLocked(pos, newId)
            table.insert(tabOrder, pos, newId)
            for idx = pos, #tabOrder do
                posById[tabOrder[idx]] = idx
            end
        end

        -- Default-Neighbor Anchor Insertion with lock-in for any newly discovered tab
        for i = 1, #tabs do
            local newId = tabs[i].id
            if not posById[newId] then
                local insertPos = nil

                -- 1. Nearest canonical predecessor already in tabOrder -> insert immediately after it
                for j = i - 1, 1, -1 do
                    local predPos = posById[tabs[j].id]
                    if predPos then
                        insertPos = predPos + 1
                        break
                    end
                end

                -- 2. Else nearest canonical successor already in tabOrder -> insert immediately before it
                if not insertPos then
                    for j = i + 1, #tabs do
                        local succPos = posById[tabs[j].id]
                        if succPos then
                            insertPos = succPos
                            break
                        end
                    end
                end

                -- 3. Else append at end
                if not insertPos then
                    insertPos = #tabOrder + 1
                end

                InsertLocked(insertPos, newId)
            end
        end

        local ordered = {}
        for _, id in ipairs(tabOrder) do
            local t = byId[id]
            if t then
                table.insert(ordered, t)
            end
        end
        tabs = ordered
    end

    if includeHidden then
        return tabs
    end

    local visible = {}
    for _, t in ipairs(tabs) do
        if not DataStore.IsTabHidden(t.id) then
            table.insert(visible, t)
        end
    end
    return visible
end

-- Tab hide/unhide helpers (keyed by tab.id)
function DataStore.IsTabHidden(tabId)
    return IsMapFlag("hiddenTabs", tabId)
end

function DataStore.SetTabHidden(tabId, hidden)
    SetMapFlag("hiddenTabs", tabId, hidden)
end

function DataStore.UnhideAllTabs()
    ClearMapFlag("hiddenTabs")
end

function DataStore.GetHiddenTabs()
    local list = {}
    local hiddenMap = DataStore.settings and DataStore.settings.hiddenTabs
    if type(hiddenMap) ~= "table" or next(hiddenMap) == nil then return list end
    local allTabs = DataStore.GetViewTabs(true)
    for _, tab in ipairs(allTabs) do
        if hiddenMap[tab.id] == true then
            table.insert(list, { id = tab.id, label = tab.label })
        end
    end
    return list
end

-- Move a view tab (identified by tab.id) to exact 1-based visible position targetIndex
-- in settings.tabOrder (accounting for any hidden tabs). Returns true if the order changed.
function DataStore.ReorderTab(tabId, targetIndex)
    if not DataStore.settings or type(tabId) ~= "string" or tabId == "" or type(targetIndex) ~= "number" then
        return false
    end
    local allTabs = DataStore.GetViewTabs(true)
    local ids = {}
    local activeSet = {}
    for i = 1, #allTabs do
        local id = allTabs[i].id
        ids[i] = id
        activeSet[id] = true
    end

    local newActiveIds = ReorderIdsOverHidden(ids, DataStore.IsTabHidden, tabId, targetIndex)
    if not newActiveIds then return false end

    local prevOrder = DataStore.settings.tabOrder
    if type(prevOrder) ~= "table" or #prevOrder == 0 then
        DataStore.settings.tabOrder = newActiveIds
        return true
    end

    local merged = {}
    local seen = {}
    local nextActive = 1
    for _, id in ipairs(prevOrder) do
        if type(id) == "string" and id ~= "" and not seen[id] then
            if activeSet[id] then
                local nextId = newActiveIds[nextActive]
                if nextId then
                    seen[nextId] = true
                    table.insert(merged, nextId)
                    nextActive = nextActive + 1
                end
            else
                seen[id] = true
                table.insert(merged, id)
            end
        end
    end
    while nextActive <= #newActiveIds do
        local nextId = newActiveIds[nextActive]
        if not seen[nextId] then
            seen[nextId] = true
            table.insert(merged, nextId)
        end
        nextActive = nextActive + 1
    end
    DataStore.settings.tabOrder = merged
    return true
end

-- Reset tab order back to canonical default:
-- NA Primaries -> NA Alternates -> EU Primaries -> EU Alternates -> PTS -> Vanity (NA/EU/PTS)
function DataStore.ResetTabOrder()
    if not DataStore.settings then return false end
    DataStore.settings.tabOrder = {}
    return true
end

-- Return ordered list of character records belonging to a view tab.
-- Filters out hidden character columns unless includeHidden == true.
function DataStore.GetCharactersForTab(tab, includeHidden)
    local list = {}
    if not tab or type(tab.accounts) ~= "table" then return list end
    for _, acctName in ipairs(tab.accounts) do
        local acctRec = DataStore.GetAccountRecord(tab.server, acctName, false)
        if acctRec and type(acctRec.characters) == "table" then
            for _, charId in ipairs(BuildOrderedCharIds(acctRec, { acctRec.charOrder })) do
                local rec = acctRec.characters[charId]
                if rec and (includeHidden or not DataStore.IsCharColHidden(tab.server, acctName, charId)) then
                    table.insert(list, rec)
                end
            end
        end
    end
    return list
end

-- Character column hide/unhide helpers (keyed by server:acctKey:charId)
function DataStore.MakeCharColKey(server, accountName, charId)
    if type(server) ~= "string" or server == "" or type(charId) ~= "string" or charId == "" then
        return ""
    end
    local acctKey = DataStore.NormalizeAccountName(accountName)
    if acctKey == "" then return "" end
    return string.format("%s:%s:%s", server, acctKey, charId)
end

function DataStore.IsCharColHidden(server, accountName, charId)
    local hiddenMap = DataStore.settings and DataStore.settings.hiddenCharCols
    if type(hiddenMap) ~= "table" or next(hiddenMap) == nil then return false end
    local key = DataStore.MakeCharColKey(server, accountName, charId)
    if key == "" then return false end
    return hiddenMap[key] == true
end

function DataStore.SetCharColHiddenByKey(colKey, hidden)
    SetMapFlag("hiddenCharCols", colKey, hidden)
end

function DataStore.SetCharColHidden(server, accountName, charId, hidden)
    local key = DataStore.MakeCharColKey(server, accountName, charId)
    if key == "" then return end
    DataStore.SetCharColHiddenByKey(key, hidden)
end

function DataStore.UnhideAllCharCols(server, accounts)
    if not DataStore.settings or type(DataStore.settings.hiddenCharCols) ~= "table" then return end
    if server == nil and accounts == nil then
        ClearMapFlag("hiddenCharCols")
        return
    end
    local acctFilter = BuildAccountFilter(accounts)
    local toRemove = {}
    for key, isHid in pairs(DataStore.settings.hiddenCharCols) do
        if isHid then
            local srv, acctKey = key:match("^([^:]+):([^:]+):(.+)$")
            if srv and acctKey then
                local srvMatch = (server == nil or srv == server)
                local acctMatch = (acctFilter == nil or acctFilter[acctKey] == true)
                if srvMatch and acctMatch then
                    table.insert(toRemove, key)
                end
            end
        end
    end
    for _, key in ipairs(toRemove) do
        DataStore.settings.hiddenCharCols[key] = nil
    end
end

-- Return sorted list of hidden character column entries: { key, name, account, server, charId }
-- If server/accounts are provided, filters to matching tab scope; if omitted, returns all hidden character columns.
function DataStore.GetHiddenCharCols(server, accounts)
    local list = {}
    local hiddenMap = DataStore.settings and DataStore.settings.hiddenCharCols
    if type(hiddenMap) ~= "table" or next(hiddenMap) == nil then return list end

    local acctFilter = BuildAccountFilter(accounts)

    for key, isHid in pairs(hiddenMap) do
        if isHid and type(key) == "string" then
            local srv, acctKey, charId = key:match("^([^:]+):([^:]+):(.+)$")
            if srv and acctKey and charId then
                local srvMatch = (server == nil or srv == server)
                local acctMatch = (acctFilter == nil or acctFilter[acctKey] == true)
                if srvMatch and acctMatch then
                    local acctRec = DataStore.GetAccountRecord(srv, acctKey, false)
                    local charRec = acctRec and type(acctRec.characters) == "table" and acctRec.characters[charId] or nil
                    local dispAcct = (acctRec and (acctRec.displayName or acctRec.account)) or acctKey
                    local charName = (charRec and charRec.name and charRec.name ~= "") and charRec.name or charId
                    table.insert(list, {
                        key = key,
                        name = charName,
                        account = dispAcct,
                        accountKey = acctKey,
                        server = srv,
                        charId = charId,
                    })
                end
            end
        end
    end

    table.sort(list, function(a, b)
        local sa = SERVER_RANK[a.server] or 9
        local sb = SERVER_RANK[b.server] or 9
        if sa ~= sb then return sa < sb end
        if a.server ~= b.server then return a.server < b.server end
        if a.accountKey ~= b.accountKey then return a.accountKey < b.accountKey end
        local na = (a.name or ""):lower()
        local nb = (b.name or ""):lower()
        if na ~= nb then return na < nb end
        return tostring(a.charId) < tostring(b.charId)
    end)

    return list
end

-- Row pin / hide helpers
function DataStore.IsRowPinned(rowId)
    return IsMapFlag("pinnedRows", rowId)
end

function DataStore.TogglePinRow(rowId, label)
    if not DataStore.settings or not rowId then return end
    if type(DataStore.settings.pinnedRows) ~= "table" then
        DataStore.settings.pinnedRows = {}
    end
    if type(DataStore.settings.pinnedRowLabels) ~= "table" then
        DataStore.settings.pinnedRowLabels = {}
    end
    if DataStore.settings.pinnedRows[rowId] then
        DataStore.settings.pinnedRows[rowId] = nil
        DataStore.settings.pinnedRowLabels[rowId] = nil
    else
        DataStore.settings.pinnedRows[rowId] = true
        if type(label) == "string" and label ~= "" then
            DataStore.settings.pinnedRowLabels[rowId] = label
        end
        if type(DataStore.settings.hiddenRows) == "table" then
            DataStore.settings.hiddenRows[rowId] = nil
        end
    end
end

function DataStore.GetPinnedRowLabel(rowId)
    if not DataStore.settings or type(DataStore.settings.pinnedRowLabels) ~= "table" or not rowId then
        return nil
    end
    local lbl = DataStore.settings.pinnedRowLabels[rowId]
    if type(lbl) == "string" and lbl ~= "" then
        return lbl
    end
    return nil
end

function DataStore.GetPinnedRows()
    if not DataStore.settings or type(DataStore.settings.pinnedRows) ~= "table" then
        return {}
    end
    return DataStore.settings.pinnedRows
end

function DataStore.IsRowHidden(rowId)
    return IsMapFlag("hiddenRows", rowId)
end

function DataStore.SetRowHidden(rowId, hidden)
    SetMapFlag("hiddenRows", rowId, hidden)
end

function DataStore.UnhideAllRows()
    ClearMapFlag("hiddenRows")
end

function DataStore.IsTodoRowHidden(rowId)
    return IsMapFlag("hiddenTodoRows", rowId)
end

function DataStore.SetTodoRowHidden(rowId, isHidden)
    SetMapFlag("hiddenTodoRows", rowId, isHidden)
end

function DataStore.UnhideAllTodoRows()
    ClearMapFlag("hiddenTodoRows")
end

local BUILTIN_ROW_LABELS = {
    crafting = "Crafting",
    craft_leveled = "Leveled",
    trait_research = "Trait Research",
    research_scroll = "Research Scroll",
    riding = "Riding",
    shadowy_supplier = "Shadowy Supplier",
    dragonguard = "Dragonguard",
    dragonguard_chest = "Dragonguard Chest",
    tales_of_tribute = "Tales of Tribute",
    undaunted_maj = "Undaunted Maj",
    undaunted_glirion = "Undaunted Glirion",
    undaunted_urgarlag = "Undaunted Urgarlag",
    infinite_archive = "Infinite Archive",
    random_dungeon = "Random Dungeon",
    battleground = "Battleground",
    char_level = "Character Level",
    companions = "Companions",
    skill_class = "Class Skills",
    skill_antiquities = "Excavation/Scrying",
    skill_legerdemain = "Legerdemain",
    skill_db = "Dark Brotherhood",
    skill_ava = "Alliance War",
    skill_fighters = "Fighters",
    skill_mages = "Mages",
    skill_psijic = "Psijic",
    skill_thieves = "Thieves",
    skill_undaunted_delve = "Undaunted (Delve)",
    acct_daily_login = "Daily Login",
    acct_clear_email = "Clear Email",
    acct_dragonguard_chest = "DGuard Chest",
    acct_companion_buffs = "Comp Buffs",
    acct_set_stations = "Set Stations",
    evt_cyro_bruma = "Event: Bruma",
    evt_cyro_cheydinhal = "Event: Cheydinhal",
    evt_cyro_chorrol = "Event: Chorrol",
    evt_cyro_cropsford = "Event: Cropsford",
    evt_cyro_vlastarus = "Event: Vlastarus",
    evt_imperial_city = "Event: Imperial City",
    evt_witches_crow = "Event: Crowborne Horror",
    evt_witches_hollowjack = "Event: Hollowjack",
    evt_old_life = "Event: Old Life",
    evt_new_life = "Event: New Life",
    evt_nl_castle_charm = "Breda: Castle Charm",
    evt_nl_fish_boon = "Breda: Fish Boon Feast",
    evt_nl_five_clawed = "Breda: Five-Clawed Guile",
    evt_nl_lava_foot = "Breda: Lava Foot Stomp",
    evt_nl_mud_ball = "Breda: Mud Ball Merriment",
    evt_nl_signal_fire = "Breda: Signal Fire Sprint",
    evt_nl_snow_bear = "Breda: Snow Bear Plunge",
    evt_nl_stonetooth = "Breda: Stonetooth Bash",
    evt_nl_war_orphan = "Breda: War Orphan's Sojourn",
    evt_nl_betnikh = "Anicus: Betnikh's Boon",
    evt_nl_cold_war = "Anicus: Cold War",
    evt_nl_desert_sea = "Anicus: Desert and the Sea",
    evt_nl_dragons_hoard = "Anicus: Dragon's Hoard",
    evt_nl_food = "Anicus: Food for New Life",
    evt_nl_dakoi = "Anicus: Hunt for Dakoi",
    evt_nl_garth = "Anicus: Judgment of Garth",
    evt_nl_mudman = "Anicus: The Mudman",
    evt_jesters = "Event: Jester's Festival",
    evt_jubilee = "Event: Anniversary Jubilee",
    evt_zenithar = "Event: Zeal of Zenithar",
}

local function BuildSortedRowEntriesFromMap(rowMap)
    local list = {}
    if type(rowMap) ~= "table" then return list end

    local dynamicLabels = nil
    local function FindDynamicLabel(rowId)
        if dynamicLabels == nil then
            dynamicLabels = {}
            if DataStore.root and type(DataStore.root.servers) == "table" then
                for _, srvRec in pairs(DataStore.root.servers) do
                    if type(srvRec) == "table" and type(srvRec.accounts) == "table" then
                        for _, acctRec in pairs(srvRec.accounts) do
                            if type(acctRec) == "table" and type(acctRec.characters) == "table" then
                                for _, charRec in pairs(acctRec.characters) do
                                    if type(charRec) == "table" then
                                        for evtKey, evtRec in pairs(charRec.eventDailies or {}) do
                                            if not dynamicLabels[evtKey] and type(evtRec) == "table" and type(evtRec.label) == "string" and evtRec.label ~= "" then
                                                dynamicLabels[evtKey] = evtRec.label
                                            end
                                        end
                                        for zKey, zRec in pairs(charRec.zoneDailies or {}) do
                                            if not dynamicLabels[zKey] and type(zRec) == "table" and type(zRec.label) == "string" and zRec.label ~= "" then
                                                dynamicLabels[zKey] = zRec.label
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return dynamicLabels[rowId]
    end

    for rowId, isHid in pairs(rowMap) do
        if isHid and type(rowId) == "string" and rowId ~= "" then
            local label = BUILTIN_ROW_LABELS[rowId]
                or DataStore.GetPinnedRowLabel(rowId)
                or FindDynamicLabel(rowId)
                or rowId
            table.insert(list, { id = rowId, label = label })
        end
    end

    table.sort(list, function(a, b)
        local la = (a.label or ""):lower()
        local lb = (b.label or ""):lower()
        if la ~= lb then return la < lb end
        return a.id < b.id
    end)

    return list
end

-- Return sorted list of hidden row entries: { { id = rowId, label = friendlyLabel }, ... }
function DataStore.GetHiddenRowEntries()
    if not DataStore.settings then return {} end
    return BuildSortedRowEntriesFromMap(DataStore.settings.hiddenRows)
end

-- Return sorted list of hidden TO DO row entries: { { id = rowId, label = friendlyLabel }, ... }
function DataStore.GetHiddenTodoRows()
    if not DataStore.settings then return {} end
    return BuildSortedRowEntriesFromMap(DataStore.settings.hiddenTodoRows)
end

local DEFAULT_SECTION_ORDER = {
    "_sec_crafting",
    "_sec_daily",
    "_sec_events",
    "_sec_zones",
    "_sec_skills",
    "_sec_account",
}

local DEFAULT_SECTION_SET = {}
for _, id in ipairs(DEFAULT_SECTION_ORDER) do
    DEFAULT_SECTION_SET[id] = true
end

function DataStore.GetSectionOrder()
    local saved = DataStore.settings and DataStore.settings.sectionOrder

    local order = {}
    local seen = {}
    if type(saved) == "table" then
        for _, id in ipairs(saved) do
            if DEFAULT_SECTION_SET[id] and not seen[id] then
                seen[id] = true
                table.insert(order, id)
            end
        end
    end

    -- Insert any newly introduced default sections at their natural neighbor position
    for i, id in ipairs(DEFAULT_SECTION_ORDER) do
        if not seen[id] then
            local insertPos = #order + 1
            for j = i + 1, #DEFAULT_SECTION_ORDER do
                local nextId = DEFAULT_SECTION_ORDER[j]
                for idx, curId in ipairs(order) do
                    if curId == nextId then
                        insertPos = idx
                        break
                    end
                end
                if insertPos <= #order then break end
            end
            table.insert(order, insertPos, id)
            seen[id] = true
        end
    end

    if DataStore.settings then
        DataStore.settings.sectionOrder = order
    end
    return order
end

function DataStore.MoveSectionRelative(sectionId, visibleSectionIds, delta)
    if not DataStore.settings or not sectionId or not delta or delta == 0 then return false end
    local order = DataStore.GetSectionOrder()
    local vis = (type(visibleSectionIds) == "table" and #visibleSectionIds > 1) and visibleSectionIds or order

    local visIdx = nil
    for i, id in ipairs(vis) do
        if id == sectionId then
            visIdx = i
            break
        end
    end
    if not visIdx then return false end

    local targetVisIdx = visIdx + delta
    if targetVisIdx < 1 or targetVisIdx > #vis then return false end
    local neighborId = vis[targetVisIdx]

    local curPos, neighborPos = nil, nil
    for i, id in ipairs(order) do
        if id == sectionId then curPos = i end
        if id == neighborId then neighborPos = i end
    end
    if not curPos or not neighborPos or curPos == neighborPos then return false end

    table.remove(order, curPos)
    table.insert(order, neighborPos, sectionId)
    DataStore.settings.sectionOrder = order
    return true
end

function DataStore.MoveSectionToEdge(sectionId, toTop)
    if not DataStore.settings or not sectionId then return false end
    local order = DataStore.GetSectionOrder()
    local curPos = nil
    for i, id in ipairs(order) do
        if id == sectionId then
            curPos = i
            break
        end
    end
    if not curPos then return false end
    local targetPos = toTop and 1 or #order
    if curPos == targetPos then return false end
    table.remove(order, curPos)
    table.insert(order, targetPos, sectionId)
    DataStore.settings.sectionOrder = order
    return true
end

function DataStore.ResetSectionOrder()
    if not DataStore.settings then return end
    DataStore.settings.sectionOrder = DeepCopy(DEFAULT_SECTION_ORDER)
end

-- Helpers for persisting collapsed/expanded state of character/account activity sections
function DataStore.IsSectionCollapsed(sectionKey)
    return IsMapFlag("collapsedSections", sectionKey)
end

function DataStore.SetSectionCollapsed(sectionKey, isCollapsed)
    SetMapFlag("collapsedSections", sectionKey, isCollapsed)
end

function DataStore.ToggleSectionCollapsed(sectionKey)
    if not DataStore.settings or type(sectionKey) ~= "string" or sectionKey == "" then return false end
    local nextState = not DataStore.IsSectionCollapsed(sectionKey)
    DataStore.SetSectionCollapsed(sectionKey, nextState)
    return nextState
end

function DataStore.ExpandAllSections()
    ClearMapFlag("collapsedSections")
end

function DataStore.HasCollapsedSections()
    if not DataStore.settings or type(DataStore.settings.collapsedSections) ~= "table" then
        return false
    end
    for _, collapsed in pairs(DataStore.settings.collapsedSections) do
        if collapsed == true then
            return true
        end
    end
    return false
end

-- Helpers for hiding/showing columns on the Set Stations tab
function DataStore.IsSetStationColHidden(colId)
    return IsMapFlag("hiddenSetStationCols", colId)
end

function DataStore.SetSetStationColHidden(colId, hidden)
    SetMapFlag("hiddenSetStationCols", colId, hidden)
end

function DataStore.UnhideAllSetStationCols()
    ClearMapFlag("hiddenSetStationCols")
end

function DataStore.GetSetStationsFilterMode()
    return GetEnumSetting("setStationsFilter", SET_STATIONS_FILTER_MODES, "missing")
end

function DataStore.SetSetStationsFilterMode(mode)
    SetEnumSetting("setStationsFilter", SET_STATIONS_FILTER_MODES, mode, "missing")
end

local function AccountHasVisibleCharacters(server, acctKey)
    local acctRec = DataStore.GetAccountRecord(server, acctKey, false)
    if not acctRec or type(acctRec.characters) ~= "table" then return false end
    for charId, rec in pairs(acctRec.characters) do
        if type(rec) == "table" and not DataStore.IsCharColHidden(server, acctKey, charId) then
            return true
        end
    end
    return false
end

-- Return vanity accounts on a server ordered by settings.vanityAccountOrder[server] (alphabetical fallback).
function DataStore.GetOrderedVanityAccounts(server, rawAccounts)
    local list = {}
    local seen = {}
    if type(rawAccounts) == "table" then
        for _, acct in ipairs(rawAccounts) do
            local norm = DataStore.NormalizeAccountName(acct)
            if norm ~= "" and not seen[norm] then
                seen[norm] = true
                table.insert(list, norm)
            end
        end
    else
        local srvRec = DataStore.GetServerRecord(server, false)
        if srvRec and type(srvRec.accounts) == "table" then
            for acctKey, acctRec in pairs(srvRec.accounts) do
                if type(acctRec) == "table" then
                    local hasChars = type(acctRec.characters) == "table" and next(acctRec.characters) ~= nil
                    if (hasChars or acctRec.lastLoginDay ~= nil) and DataStore.GetAccountTier(acctKey) == "vanity" then
                        local norm = DataStore.NormalizeAccountName(acctKey)
                        if norm ~= "" and not seen[norm] then
                            seen[norm] = true
                            table.insert(list, norm)
                        end
                    end
                end
            end
        end
    end

    table.sort(list)

    local savedByServer = DataStore.settings and DataStore.settings.vanityAccountOrder
    local saved = (type(savedByServer) == "table" and type(server) == "string") and savedByServer[server] or nil
    if type(saved) == "table" and #saved > 0 then
        local normalizedSaved = {}
        for _, acct in ipairs(saved) do
            local norm = DataStore.NormalizeAccountName(acct)
            if norm ~= "" then
                table.insert(normalizedSaved, norm)
            end
        end
        return ApplyCustomIdOrder(list, function(k) return k end, normalizedSaved)
    end
    return list
end

-- Reorder a vanity account on a server to 1-based targetVisibleAcctIndex among vanity accounts
-- that currently have at least one visible (non-hidden) character column.
function DataStore.ReorderVanityAccount(server, acctKey, targetVisibleAcctIndex)
    if not DataStore.settings or type(server) ~= "string" or server == "" or type(targetVisibleAcctIndex) ~= "number" then
        return false
    end
    local normAcct = DataStore.NormalizeAccountName(acctKey)
    if normAcct == "" then return false end

    local allVanity = DataStore.GetOrderedVanityAccounts(server)
    local newOrder = ReorderIdsOverHidden(
        allVanity,
        function(k) return not AccountHasVisibleCharacters(server, k) end,
        normAcct,
        targetVisibleAcctIndex
    )
    if not newOrder then return false end

    if type(DataStore.settings.vanityAccountOrder) ~= "table" then
        DataStore.settings.vanityAccountOrder = {}
    end
    DataStore.settings.vanityAccountOrder[server] = newOrder
    return true
end

function DataStore.ResetVanityAccountOrder(server)
    if not DataStore.settings then return false end
    if type(DataStore.settings.vanityAccountOrder) ~= "table" then
        DataStore.settings.vanityAccountOrder = {}
        return true
    end
    if type(server) == "string" and server ~= "" then
        DataStore.settings.vanityAccountOrder[server] = nil
    else
        DataStore.settings.vanityAccountOrder = {}
    end
    return true
end

-- Return ordered account+server column descriptors for the Set Stations tab:
-- Primary & Alternate accounts (always eligible) + any Vanity account that has scanned Grand Master stations.
-- Pass includeHidden = true to include columns the user has hidden.
function DataStore.GetSetStationColumns(includeHidden)
    local cols = {}
    if not DataStore.root or type(DataStore.root.servers) ~= "table" then return cols end

    for server, srvRec in pairs(DataStore.root.servers) do
        if type(srvRec) == "table" and type(srvRec.accounts) == "table" then
            for acctKey, acctRec in pairs(srvRec.accounts) do
                if type(acctRec) == "table" then
                    local tier = DataStore.GetAccountTier(acctKey)
                    local hasScan = false
                    local ss = acctRec.setStations
                    if type(ss) == "table" and type(ss.stations) == "table" then
                        for _, st in pairs(ss.stations) do
                            if type(st) == "table" and (st.lastScanned or 0) > 0 then
                                hasScan = true
                                break
                            end
                        end
                    end
                    if tier ~= "vanity" or hasScan then
                        local colId = string.format("%s:%s", server, acctKey)
                        local isHidden = DataStore.IsSetStationColHidden(colId)
                        local disp = acctRec.displayName or acctRec.account or acctKey
                        local shortName = disp:gsub("^@", "")
                        table.insert(cols, {
                            colId = colId,
                            isHidden = isHidden,
                            isSetStationCol = true,
                            server = server,
                            account = disp,
                            accountKey = acctKey,
                            tier = tier,
                            name = string.format("%s (%s)", shortName, server),
                            acctRec = acctRec,
                        })
                    end
                end
            end
        end
    end

    local settings = DataStore.settings
    local primaryRank = BuildAccountRankMap(settings and settings.primaryAccountOrder)
    local alternateRank = BuildAccountRankMap(settings and settings.alternateAccountOrder)
    local BIG_RANK = 1000000

    table.sort(cols, function(a, b)
        local ta = TIER_RANK[a.tier] or 9
        local tb = TIER_RANK[b.tier] or 9
        if ta ~= tb then return ta < tb end
        local sa = SERVER_RANK[a.server] or 9
        local sb = SERVER_RANK[b.server] or 9
        if sa ~= sb then return sa < sb end
        if a.server ~= b.server then return a.server < b.server end
        if a.tier == "primary" then
            local ra = primaryRank[a.accountKey] or BIG_RANK
            local rb = primaryRank[b.accountKey] or BIG_RANK
            if ra ~= rb then return ra < rb end
        elseif a.tier == "alternate" then
            local ra = alternateRank[a.accountKey] or BIG_RANK
            local rb = alternateRank[b.accountKey] or BIG_RANK
            if ra ~= rb then return ra < rb end
        end
        return a.accountKey < b.accountKey
    end)

    cols = ApplyCustomIdOrder(cols, function(c) return c.colId end, DataStore.settings and DataStore.settings.setStationColOrder)

    if includeHidden then
        return cols
    end
    local visible = {}
    for _, col in ipairs(cols) do
        if not col.isHidden then
            table.insert(visible, col)
        end
    end
    return visible
end

function DataStore.ReorderSetStationColumn(colId, targetVisibleIndex)
    return ReorderAccountColumn(
        DataStore.GetSetStationColumns,
        DataStore.IsSetStationColHidden,
        "setStationColOrder",
        colId,
        targetVisibleIndex
    )
end

function DataStore.ResetSetStationColOrder()
    if not DataStore.settings then return false end
    DataStore.settings.setStationColOrder = {}
    return true
end

-- Helpers for hiding/showing columns and filtering on the Stickerbook tab
function DataStore.IsStickerbookColHidden(colId)
    return IsMapFlag("hiddenStickerbookCols", colId)
end

function DataStore.SetStickerbookColHidden(colId, hidden)
    SetMapFlag("hiddenStickerbookCols", colId, hidden)
end

function DataStore.UnhideAllStickerbookCols()
    ClearMapFlag("hiddenStickerbookCols")
end

function DataStore.GetStickerbookFilterMode()
    return GetEnumSetting("stickerbookFilter", STICKERBOOK_FILTER_MODES, "incomplete")
end

function DataStore.SetStickerbookFilterMode(mode)
    SetEnumSetting("stickerbookFilter", STICKERBOOK_FILTER_MODES, mode, "incomplete")
end

-- Return ordered account+server column descriptors for the Stickerbook tab:
-- Merges LibMultiAccountSets.GetServerAndAccountList(true) and DailyTrackerData,
-- showing Primary & Alternate accounts plus any Vanity account present in LMAS
-- (and always including the currently logged-in account as fallback).
-- Ordered: Primary -> Alternate -> Vanity, NA -> EU -> PTS (respecting configured tier order).
function DataStore.GetStickerbookColumns(includeHidden)
    local byColId = {}
    local curAcctKey = GetCurrentAccountKey()

    local function UpsertCol(server, rawAccount, acctRec, inLMAS, lmasServer, lmasAccount)
        if type(server) ~= "string" or server == "" then return end
        local acctKey = DataStore.NormalizeAccountName(rawAccount)
        if acctKey == "" then return end
        local colId = string.format("%s:%s", server, acctKey)
        local entry = byColId[colId]
        local disp = (type(rawAccount) == "string" and rawAccount ~= "" and rawAccount) or acctKey

        if not entry then
            local tier = DataStore.GetAccountTier(acctKey)
            entry = {
                colId = colId,
                isHidden = DataStore.IsStickerbookColHidden(colId),
                isStickerbookCol = true,
                server = server,
                account = disp,
                accountKey = acctKey,
                tier = tier,
                name = string.format("%s (%s)", disp:gsub("^@", ""), server),
                acctRec = acctRec,
                inLMAS = inLMAS == true,
                lmasServer = lmasServer or server,
                lmasAccount = lmasAccount or disp,
            }
            byColId[colId] = entry
        else
            if acctRec and not entry.acctRec then
                entry.acctRec = acctRec
            end
            if inLMAS then
                entry.inLMAS = true
                if lmasServer and lmasServer ~= "" then
                    entry.lmasServer = lmasServer
                end
                if lmasAccount and lmasAccount ~= "" then
                    entry.lmasAccount = lmasAccount
                    entry.account = lmasAccount
                    entry.name = string.format("%s (%s)", lmasAccount:gsub("^@", ""), server)
                end
            end
        end
    end

    -- 1. Accounts known to LibMultiAccountSets (if installed)
    if LibMultiAccountSets and LibMultiAccountSets.GetServerAndAccountList then
        local ok, serverList = pcall(LibMultiAccountSets.GetServerAndAccountList, true)
        if ok and type(serverList) == "table" then
            for _, srvEntry in ipairs(serverList) do
                if type(srvEntry) == "table" and type(srvEntry.server) == "string" and type(srvEntry.accounts) == "table" then
                    local rawSrvName = srvEntry.server
                    local srvName = NormalizeServerName(rawSrvName)
                    if srvName ~= "" then
                        for _, rawAcct in ipairs(srvEntry.accounts) do
                            if type(rawAcct) == "string" and rawAcct ~= "" then
                                local acctRec = DataStore.GetAccountRecord(srvName, rawAcct, false)
                                UpsertCol(srvName, rawAcct, acctRec, true, rawSrvName, rawAcct)
                            end
                        end
                    end
                end
            end
        end
    end

    -- 2. Primary & Alternate accounts (plus current account) from DailyTrackerData
    if DataStore.root and type(DataStore.root.servers) == "table" then
        for server, srvRec in pairs(DataStore.root.servers) do
            if type(srvRec) == "table" and type(srvRec.accounts) == "table" then
                for acctKey, acctRec in pairs(srvRec.accounts) do
                    if type(acctRec) == "table" then
                        local tier = DataStore.GetAccountTier(acctKey)
                        local isCurrent = (server == DT.server and acctKey == curAcctKey)
                        local colId = string.format("%s:%s", server, acctKey)
                        if tier ~= "vanity" or isCurrent or byColId[colId] then
                            local disp = acctRec.displayName or acctRec.account or acctKey
                            UpsertCol(server, disp, acctRec, false, server, disp)
                        end
                    end
                end
            end
        end
    end

    -- 3. Always ensure currently logged-in account is included (graceful fallback without LMAS)
    if DT.server and DT.server ~= "" and curAcctKey ~= "" then
        local curRec = DataStore.GetAccountRecord(DT.server, DT.account, false)
        UpsertCol(DT.server, DT.account, curRec, false, DT.server, DT.account)
    end

    local settings = DataStore.settings
    local primaryRank = BuildAccountRankMap(settings and settings.primaryAccountOrder)
    local alternateRank = BuildAccountRankMap(settings and settings.alternateAccountOrder)

    local cols = {}
    for _, col in pairs(byColId) do
        table.insert(cols, col)
    end

    local BIG_RANK = 1000000

    table.sort(cols, function(a, b)
        local ta = TIER_RANK[a.tier] or 9
        local tb = TIER_RANK[b.tier] or 9
        if ta ~= tb then return ta < tb end
        local sa = SERVER_RANK[a.server] or 9
        local sb = SERVER_RANK[b.server] or 9
        if sa ~= sb then return sa < sb end
        if a.server ~= b.server then return a.server < b.server end
        if a.tier == "primary" then
            local ra = primaryRank[a.accountKey] or BIG_RANK
            local rb = primaryRank[b.accountKey] or BIG_RANK
            if ra ~= rb then return ra < rb end
        elseif a.tier == "alternate" then
            local ra = alternateRank[a.accountKey] or BIG_RANK
            local rb = alternateRank[b.accountKey] or BIG_RANK
            if ra ~= rb then return ra < rb end
        end
        return a.accountKey < b.accountKey
    end)

    cols = ApplyCustomIdOrder(cols, function(c) return c.colId end, settings and settings.stickerbookColOrder)

    if includeHidden then
        return cols
    end
    local visible = {}
    for _, col in ipairs(cols) do
        if not col.isHidden then
            table.insert(visible, col)
        end
    end
    return visible
end

function DataStore.ReorderStickerbookColumn(colId, targetVisibleIndex)
    return ReorderAccountColumn(
        DataStore.GetStickerbookColumns,
        DataStore.IsStickerbookColHidden,
        "stickerbookColOrder",
        colId,
        targetVisibleIndex
    )
end

function DataStore.ResetStickerbookColOrder()
    if not DataStore.settings then return false end
    DataStore.settings.stickerbookColOrder = {}
    return true
end

-- Return sorted list of known craftable sets from the shared catalog: { { id = setId, name = name }, ... }
function DataStore.GetCraftableSetList()
    local list = {}
    if not DataStore.root or type(DataStore.root.craftableSets) ~= "table" then return list end
    for setId, entry in pairs(DataStore.root.craftableSets) do
        local numId = tonumber(setId)
        local name = type(entry) == "table" and entry.name or tostring(entry or "")
        if numId and numId > 0 and name ~= "" then
            table.insert(list, { id = numId, name = name })
        end
    end
    table.sort(list, function(a, b)
        local la = a.name:lower()
        local lb = b.name:lower()
        if la ~= lb then return la < lb end
        return a.id < b.id
    end)
    return list
end
