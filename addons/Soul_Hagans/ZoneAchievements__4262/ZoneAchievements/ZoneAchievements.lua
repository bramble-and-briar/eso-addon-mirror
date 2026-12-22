ZoneAchievements = ZoneAchievements or {}
local ZA = ZoneAchievements
ZA.name = "ZoneAchievements"

local L = ZA.L
local ZONE_ACHIEVEMENTS = ZA.ZONE_ACHIEVEMENTS
local ZA_SPECIAL_TYPES = ZA.SPECIAL_TYPES

local string_format = string.format
local string_find = string.find
local string_lower = string.lower
local string_gmatch = string.gmatch
local string_match = string.match
local table_insert = table.insert
local table_remove = table.remove
local table_sort = table.sort
local table_concat = table.concat
local math_floor = math.floor

ZA.Cache = ZA.Cache or {}
ZA.RecentUpdates = ZA.RecentUpdates or {}
ZA.CurrentTab = "zone"
ZA.CurrentFilter = "all"
ZA.LastProcessedId = 0
ZA.LastProcessedTime = 0

local devListenersActive = false

local VET_BLACKLIST = {
    [4062] = true, -- Ветеран Архива I
    [4063] = true, -- Ветеран Архива II
}

-- ================= Зона и достижения =================
function ZA:GetCurrentZoneInfo()
    local zoneId
    local rawZoneName

    if self.DevLockedZoneId and self.DevLockedZoneId > 0 then
        zoneId = self.DevLockedZoneId
        rawZoneName = GetZoneNameById(zoneId)
        if rawZoneName == "" then
            rawZoneName = L.lockedZone
        end
    else
        zoneId = GetUnitWorldPosition("player")
        rawZoneName = ""
        if zoneId > 0 then
            rawZoneName = GetZoneNameById(zoneId)
        end
        if rawZoneName == "" then
            rawZoneName = GetUnitZone("player")
        end
        if rawZoneName == "" then
            rawZoneName = L.unknown
        end
    end

    local cleanZoneName = zo_strformat("<<1>>", rawZoneName)
    return zoneId, cleanZoneName
end

function ZA:GetAchievementInfo(achievementId)
    local name, description, points, icon, completed, earned = GetAchievementInfo(achievementId)
    local cleanName = name and zo_strformat("<<1>>", name) or L.unknown
    local cleanDesc = description and zo_strformat("<<1>>", description) or ""
    return {
        id = achievementId,
        name = cleanName,
        desc = cleanDesc,
        points = points or 0,
        icon = icon or "/esoui/art/icons/icon_missing.dds",
        completed = completed or false,
        earned = earned or false,
    }
end

function ZA:GetAchievementProgress(achievementId)
    local numCriteria = GetAchievementNumCriteria(achievementId)
    if not numCriteria or numCriteria == 0 then
        local completed = select(5, GetAchievementInfo(achievementId))
        return completed and 1 or 0, 1
    end
    local done, total = 0, 0
    for i = 1, numCriteria do
        local _, numCompleted, numRequired = GetAchievementCriterion(achievementId, i)
        done = done + (numCompleted or 0)
        total = total + (numRequired or 0)
    end
    return done, total
end

function ZA:IsVeteranAchievement(achInfo)
    if not achInfo or VET_BLACKLIST[achInfo.id] then return false end
    local keywords = L.vetKeywords or { "ветеран", "veteran", "vétéran" }

    local fullText = zo_strlower(string_format("%s %s", achInfo.name or "", achInfo.desc or ""))
    for _, kw in ipairs(keywords) do
        if string_find(fullText, kw, 1, true) then
            return true
        end
    end

    local numCriteria = GetAchievementNumCriteria(achInfo.id) or 0
    for i = 1, numCriteria do
        local critDesc = GetAchievementCriterion(achInfo.id, i)
        if critDesc and critDesc ~= "" then
            local critText = zo_strlower(critDesc)
            for _, kw in ipairs(keywords) do
                if string_find(critText, kw, 1, true) then
                    return true
                end
            end
        end
    end

    return false
end

function ZA:GetAchievementSpecialType(achievementId)
    if self.SavedVars.SpecialTypes and self.SavedVars.SpecialTypes[achievementId] then
        return self.SavedVars.SpecialTypes[achievementId]
    end
    if ZA_SPECIAL_TYPES and ZA_SPECIAL_TYPES[achievementId] then
        return ZA_SPECIAL_TYPES[achievementId]
    end
    return nil
end

function ZA:SetAchievementSpecialType(achievementId, specialType)
    self.SavedVars.SpecialTypes = self.SavedVars.SpecialTypes or {}

    if specialType == nil then
        self.SavedVars.SpecialTypes[achievementId] = nil
        PlaySound(SOUNDS.DEFAULT_CLICK)
    else
        self.SavedVars.SpecialTypes[achievementId] = specialType
        PlaySound(SOUNDS.BOOK_ACQUIRED)
    end

    self.SavedVars.DevSpecialFormatted = {}
    table_insert(self.SavedVars.DevSpecialFormatted, "ZA_SPECIAL_TYPES = {")
    for id, sType in pairs(self.SavedVars.SpecialTypes) do
        local achName = select(1, GetAchievementInfo(id)) or "Unknown"
        local cleanName = zo_strformat("<<1>>", achName)
        local line = string_format('    [%d] = "%s", -- %s', id, sType, cleanName)
        table_insert(self.SavedVars.DevSpecialFormatted, line)
    end
    table_insert(self.SavedVars.DevSpecialFormatted, "}")

    self:RefreshMainUI()
end

function ZA:BuildZoneCache(zoneId)
    local achievementIds = ZONE_ACHIEVEMENTS[zoneId] or {}
    local zoneCache = {}

    for _, achId in ipairs(achievementIds) do
        local achInfo = self:GetAchievementInfo(achId)
        local done, total = self:GetAchievementProgress(achId)
        table_insert(zoneCache, {
            info = achInfo,
            done = done,
            total = total,
        })
    end

    self.Cache[zoneId] = zoneCache
    return zoneCache
end

-- ================= История =================
function ZA:AddSneezeToHistory(achievementId)
    self.SavedVars.History = self.SavedVars.History or {}

    local done, total = self:GetAchievementProgress(achievementId)
    local completed = select(5, GetAchievementInfo(achievementId))
    local _, zoneName = self:GetCurrentZoneInfo()
    local timestamp = GetTimeStamp()

    local foundIndex = nil
    for i, entry in ipairs(self.SavedVars.History) do
        if entry.achievementId == achievementId then
            foundIndex = i
            break
        end
    end

    if foundIndex then
        local entry = self.SavedVars.History[foundIndex]
        entry.timestamp = timestamp
        entry.done = done
        entry.total = total
        entry.completed = completed
        entry.zoneName = zoneName

        table_remove(self.SavedVars.History, foundIndex)
        table_insert(self.SavedVars.History, 1, entry)
    else
        table_insert(self.SavedVars.History, 1, {
            achievementId = achievementId,
            timestamp = timestamp,
            zoneName = zoneName,
            done = done,
            total = total,
            completed = completed,
        })
    end
end

function ZA:CleanupHistory()
    if not self.SavedVars.History then return end
    local now = GetTimeStamp()
    local history = self.SavedVars.History

    for i = #history, 1, -1 do
        local entry = history[i]
        if (now - entry.timestamp) > 86400 then
            table_remove(history, i)
        end
    end
end

function ZA:FormatTimeElapsed(timestamp)
    local now = GetTimeStamp()
    local elapsed = now - timestamp
    if elapsed < 0 then elapsed = 0 end

    if elapsed < 60 then
        return L.justNow
    elseif elapsed < 3600 then
        local mins = math_floor(elapsed / 60)
        return string_format(L.minutesAgo, mins)
    else
        local hours = math_floor(elapsed / 3600)
        return string_format(L.hoursAgo, hours)
    end
end

-- ================= Dev-режим =================
local function DetectSpecialType(achievementId)
    local rawName, rawDesc = GetAchievementInfo(achievementId)
    local name = zo_strlower(zo_strformat("<<1>>", rawName or ""))
    local desc = zo_strlower(zo_strformat("<<1>>", rawDesc or "")):gsub("\194\160", " ")

    if desc == "" then return nil end

    -- Отсекаем побочные челленджи/механики на отдельных боссах
    if desc:find("после того как", 1, true)
        or desc:find("убедившись", 1, true)
        or desc:find("позвольте", 1, true)
        or desc:find("не убивая", 1, true)
        or desc:find("так, чтобы", 1, true)
        or desc:find("воспользовавшихся", 1, true)
        or desc:find("в ловушках", 1, true)
        or desc:find("за одну фазу", 1, true)
        or desc:find("прервет", 1, true)
        or desc:find("поглотить", 1, true)
        or desc:find("от «", 1, true)
        or desc:find("вместилища", 1, true)
        or desc:find("душителей", 1, true) then
        return nil
    end

    -- 1. Невзгоды (Соло-данжи)
    if desc:find("невзгод", 1, true) then
        if desc:find("по отдельности", 1, true) then
            return "MISFORTUNE_1"
        elseif desc:find("не менее двух", 1, true) then
            return "MISFORTUNE_2"
        elseif desc:find("все намеренные невзгоды", 1, true) then
            return "MISFORTUNE_3"
        end
    end

    local hasSpeed = desc:find("минут", 1, true) ~= nil
        and (desc:find("не более чем за", 1, true) ~= nil
            or desc:find("менее чем за", 1, true) ~= nil
            or desc:find("в течение", 1, true) ~= nil)
    local hasNoDeath = desc:find("не допустив гибели", 1, true) ~= nil
        or desc:find("не погибнув", 1, true) ~= nil
        or desc:find("без единой смерти", 1, true) ~= nil
    local hasHM = desc:find("свиток славной битвы", 1, true) ~= nil
        or desc:find("знамя вызова", 1, true) ~= nil
        or desc:find("повышенной сложности", 1, true) ~= nil
        or desc:find("усложненном режиме", 1, true) ~= nil

    -- 2. Трифекта (таймер + без смертей одновременно)
    if hasSpeed and hasNoDeath then
        return "TRIFECTA"
    end

    -- 3. ХМ, Спидран, Неумирайка
    if hasHM then return "HM" end
    if hasSpeed then return "SPEED" end
    if hasNoDeath then return "NODEATH" end

    -- 4. Ветеранское прохождение (Завоеватель + упоминание ветеранского режима)
    if name:find("^завоеватель") and desc:find("ветеранск", 1, true) then
        return "VET"
    end

    return nil
end
function ZA:ToggleAchievementInDump(zoneId, zoneName, achievementId)
    self.SavedVars.DevDumpRaw = self.SavedVars.DevDumpRaw or {}
    self.SavedVars.DevDumpFormatted = self.SavedVars.DevDumpFormatted or {}
    self.SavedVars.DevZoneOrder = self.SavedVars.DevZoneOrder or {}

    self.SavedVars.DevDumpRaw[zoneId] = self.SavedVars.DevDumpRaw[zoneId] or {}
    local dumpList = self.SavedVars.DevDumpRaw[zoneId]

    local foundIndex = nil
    for i, id in ipairs(dumpList) do
        if id == achievementId then
            foundIndex = i
            break
        end
    end

    local achName = select(1, GetAchievementInfo(achievementId)) or "Unknown Achievement"

    if foundIndex then
        table_remove(dumpList, foundIndex)
        if self.SavedVars.SpecialTypes and self.SavedVars.SpecialTypes[achievementId] then
            self:SetAchievementSpecialType(achievementId, nil)
        else
            PlaySound(SOUNDS.DEFAULT_CLICK)
        end
        d(string_format("|c39DB92[ZA-Dev]|r |cFF0000[-] Removed:|r %s (ID: %d) from zone %s", achName, achievementId, zoneName))
    else
        table_insert(dumpList, achievementId)
        local autoType = DetectSpecialType(achievementId)
        if autoType then
            self:SetAchievementSpecialType(achievementId, autoType)
            d(string_format("|c39DB92[ZA-Dev]|r |c00FF00[+] Added:|r %s (ID: %d) to zone %s |cFFD700[Auto: %s]|r", achName, achievementId, zoneName, autoType))
        else
            PlaySound(SOUNDS.BOOK_ACQUIRED)
            d(string_format("|c39DB92[ZA-Dev]|r |c00FF00[+] Added:|r %s (ID: %d) to zone %s", achName, achievementId, zoneName))
        end
    end

    local orderIndex = nil
    for i, id in ipairs(self.SavedVars.DevZoneOrder) do
        if id == zoneId then
            orderIndex = i
            break
        end
    end

    if #dumpList > 0 then
        if not orderIndex then
            table_insert(self.SavedVars.DevZoneOrder, zoneId)
        end
    else
        self.SavedVars.DevDumpRaw[zoneId] = nil
        if orderIndex then
            table_remove(self.SavedVars.DevZoneOrder, orderIndex)
        end
    end

    self.SavedVars.DevDumpFormatted = {}

    for _, zId in ipairs(self.SavedVars.DevZoneOrder) do
        local rawList = self.SavedVars.DevDumpRaw[zId]
        if rawList and #rawList > 0 then
            table_sort(rawList)
            local idsString = table_concat(rawList, ", ")
            local rawName = GetZoneNameById(zId) or "Unknown Zone"
            local cleanName = zo_strformat("<<1>>", rawName)
            local line = string_format("[%d] = {%s}, -- %s", zId, idsString, cleanName)
            table_insert(self.SavedVars.DevDumpFormatted, line)
        end
    end
end

local function OnPlayerActivated()
    local zoneId, zoneName = ZA:GetCurrentZoneInfo()
    d(string_format("|c39DB92[ZA-Dev]|r Entered: |cFFFF00%s|r (Zone ID: |cFFFF00%d|r)", zoneName, zoneId))
end

local function OnChatMessage(eventCode, channelType, fromName, text, isCustomerService, fromDisplayName)
    if fromDisplayName ~= GetDisplayName() then return end

    local achievementIdStr = string_match(text, "|H%d+:achievement:(%d+):")
    if not achievementIdStr then return end

    local achievementId = tonumber(achievementIdStr)
    if not achievementId or achievementId <= 0 then return end

    local now = GetGameTimeMilliseconds()
    if achievementId == ZA.LastProcessedId and (now - ZA.LastProcessedTime) < 1000 then
        return
    end

    ZA.LastProcessedId = achievementId
    ZA.LastProcessedTime = now

    local zoneId, zoneName = ZA:GetCurrentZoneInfo()
    if zoneId and zoneId > 0 then
        ZA:ToggleAchievementInDump(zoneId, zoneName, achievementId)
    end
end

function ZA:AuditDatabase()
    self.SavedVars.DevDumpRaw = {}
    self.SavedVars.DevZoneOrder = {}
    self.SavedVars.DevDumpFormatted = {}
    self.SavedVars.SpecialTypes = {}
    self.SavedVars.DevSpecialFormatted = {}

    local foundCount = 0
    local zoneCount = 0

    local uniquePerZone = { VET = true, SPEED = true, NODEATH = true, TRIFECTA = true }

    for zoneId, achList in pairs(ZA.ZONE_ACHIEVEMENTS) do
        local existingTypes = {}
        for _, achId in ipairs(achList) do
            local t = ZA.SPECIAL_TYPES and ZA.SPECIAL_TYPES[achId]
            if t then existingTypes[t] = true end
        end

        local missedInZone = {}
        for _, achId in ipairs(achList) do
            if not (ZA.SPECIAL_TYPES and ZA.SPECIAL_TYPES[achId]) then
                local autoType = DetectSpecialType(achId)
                if autoType and not (uniquePerZone[autoType] and existingTypes[autoType]) then
                    table_insert(missedInZone, achId)
                    self.SavedVars.SpecialTypes[achId] = autoType
                    foundCount = foundCount + 1
                end
            end
        end

        if #missedInZone > 0 then
            zoneCount = zoneCount + 1
            table_sort(missedInZone)
            self.SavedVars.DevDumpRaw[zoneId] = missedInZone
            table_insert(self.SavedVars.DevZoneOrder, zoneId)

            local rawName = GetZoneNameById(zoneId) or "Unknown Zone"
            local cleanName = zo_strformat("<<1>>", rawName)
            local line = string_format("[%d] = {%s}, -- %s", zoneId, table_concat(missedInZone, ", "), cleanName)
            table_insert(self.SavedVars.DevDumpFormatted, line)
        end
    end

    d(string_format("|c39DB92[ZA-Audit]|r Готово! Найдено неучтенных тегов: |cFFD700%d|r (в зонах: |cFFD700%d|r). Сделай /reloadui и запусти батник!", foundCount, zoneCount))
end

local function UpdateDevListeners()
    local isDev = ZA.SavedVars.devMode == true
    if isDev and not devListenersActive then
        EVENT_MANAGER:RegisterForEvent(ZA.name, EVENT_CHAT_MESSAGE_CHANNEL, OnChatMessage)
        EVENT_MANAGER:RegisterForEvent(ZA.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
        SLASH_COMMANDS["/zaaudit"] = function()
            ZA:AuditDatabase()
        end
        devListenersActive = true
    elseif not isDev and devListenersActive then
        EVENT_MANAGER:UnregisterForEvent(ZA.name, EVENT_CHAT_MESSAGE_CHANNEL)
        EVENT_MANAGER:UnregisterForEvent(ZA.name, EVENT_PLAYER_ACTIVATED)
        SLASH_COMMANDS["/zaaudit"] = nil
        devListenersActive = false
    end
end

-- ================= События достижений =================
function ZA:RecordRecentUpdate(achievementId)
    if not achievementId or achievementId <= 0 then return end

    local zoneId = self:GetCurrentZoneInfo()
    if not zoneId or zoneId <= 0 then return end

    local zoneAchievements = ZONE_ACHIEVEMENTS[zoneId]
    if not zoneAchievements then return end

    local belongsToZone = false
    for _, id in ipairs(zoneAchievements) do
        if id == achievementId then
            belongsToZone = true
            break
        end
    end

    if belongsToZone then
        self.RecentUpdates[achievementId] = GetFrameTimeSeconds()

        if self.SavedVars.devMode then
            d(string_format("|c39DB92[ZA-Recent]|r Recorded fresh update for achievement ID: %d", achievementId))
        end

        if self:IsMainWindowVisible() then
            self:RefreshMainUI()
        end
    end
end

local function OnAchievementUpdated(eventCode, achievementId)
    local completed = select(5, GetAchievementInfo(achievementId))
    if completed then return end

    ZA:RecordRecentUpdate(achievementId)
    ZA:AddSneezeToHistory(achievementId)
    ZA:ShowToastNotification(achievementId, false)
end

local function OnAchievementAwarded(eventCode, name, points, achievementId)
    ZA:RecordRecentUpdate(achievementId)
    ZA:AddSneezeToHistory(achievementId)
    ZA:ShowToastNotification(achievementId, true)
end

-- ================= Управление и инициализация =================
function ZA:ToggleWindow()
    self:ToggleMainUI()
end

local function RegisterSlashCommands()
    local function SlashCommandParser(extra)
        local args = {}
        for word in string_gmatch(extra, "%S+") do
            table_insert(args, string_lower(word))
        end

        local cmd = args[1] or ""

        if cmd == "dev" then
            ZA.SavedVars.devMode = not ZA.SavedVars.devMode
            UpdateDevListeners()
            local status = ZA.SavedVars.devMode and "|c00FF00ENABLED|r" or "|cFF0000DISABLED|r"
            d(string_format("|c39DB92[ZA]|r Developer Mode is now: %s", status))

        elseif cmd == "test" then
            ZA:ToggleTestToast(true)

        elseif cmd == "recent" then
            local mins = tonumber(args[2])
            if mins and mins > 0 then
                ZA.SavedVars.recentDuration = mins * 60
                ZA:RefreshOptionsUI()
                d(string_format("|c39DB92[ZA]|r [NEW] display duration set to |cFFFF00%d|r min.", mins))
            else
                local curMins = (ZA.SavedVars.recentDuration or 300) / 60
                d(string_format("|c39DB92[ZA]|r Current [NEW] timer: |cFFFF00%d|r min. Example: |cFFFF00/za recent 10|r", curMins))
            end

        elseif cmd == "toast" then
            local arg = args[2] or ""

            if arg == "off" or arg == "disable" then
                ZA.SavedVars.showToast = false
                ZA:RefreshOptionsUI()
                d("|c39DB92[ZA]|r Screen notifications are now |cFF0000DISABLED|r.")

            elseif arg == "on" or arg == "enable" then
                ZA.SavedVars.showToast = true
                ZA:RefreshOptionsUI()
                local curSecs = (ZA.SavedVars.toastDuration or 5000) / 1000
                d(string_format("|c39DB92[ZA]|r Screen notifications are now |c00FF00ENABLED|r (%d sec.).", curSecs))

            else
                local secs = tonumber(arg)
                if secs and secs > 0 then
                    ZA.SavedVars.showToast = true
                    ZA.SavedVars.toastDuration = secs * 1000
                    ZA:RefreshOptionsUI()
                    d(string_format("|c39DB92[ZA]|r Screen notifications |c00FF00ENABLED|r, duration: |cFFFF00%d|r sec.", secs))
                else
                    local status = (ZA.SavedVars.showToast ~= false) and "|c00FF00ENABLED|r" or "|cFF0000DISABLED|r"
                    local curSecs = (ZA.SavedVars.toastDuration or 5000) / 1000
                    d(string_format("|c39DB92[ZA]|r Screen notifications: %s (%d sec.). Commands: |cFFFF00/za toast off|r, |cFFFF00/za toast 6|r", status, curSecs))
                end
            end

        elseif cmd == "id" then
            local zoneId, zoneName = ZA:GetCurrentZoneInfo()
            d(string_format("|c39DB92[ZA-Dev]|r Current Location: |cFFFF00%s|r (Zone ID: |cFFFF00%d|r)", zoneName, zoneId))

        elseif cmd == "lock" then
            local targetId = tonumber(args[2])
            if targetId and targetId > 0 then
                ZA.DevLockedZoneId = targetId
                local zoneName = GetZoneNameById(targetId) or L.unknown
                d(string_format("|c39DB92[ZA-Dev]|r Target zone LOCKED to: |cFFFF00%s|r (ID: |cFFFF00%d|r).", zoneName, targetId))
            else
                d("|cFF0000[ZA-Dev] Error:|r Specify Zone ID. Example: /za lock 1552")
            end

        elseif cmd == "unlock" or cmd == "reset" then
            ZA.DevLockedZoneId = nil
            local zoneId, zoneName = ZA:GetCurrentZoneInfo()
            d(string_format("|c39DB92[ZA-Dev]|r Lock removed. Current location: |cFFFF00%s|r (ID: |cFFFF00%d|r)", zoneName, zoneId))

        else
            ZA:ToggleWindow()
        end
    end

    SLASH_COMMANDS["/za"] = SlashCommandParser
    SLASH_COMMANDS["/zoneach"] = SlashCommandParser
end

local function InitializeSavedVars()
    ZA.SavedVars = ZO_SavedVars:NewAccountWide("ZoneAchievements_SavedVars", 1, nil, {
        left = nil,
        top = nil,
        width = 540,
        height = 580,
        Snapshots = {},
        devMode = false,
        DevDumpRaw = {},
        DevDumpFormatted = {},
        DevZoneOrder = {},
        SpecialTypes = {},
        DevSpecialFormatted = {},
        toastLeft = nil,
        toastTop = nil,
        recentDuration = 300,
        toastDuration = 5000,
        showToast = true,
        History = {},
    }, GetWorldName())

    ZA:CleanupHistory()
end

local function OnAddOnLoaded(event, addonName)
    if addonName ~= ZA.name then return end

    EVENT_MANAGER:UnregisterForEvent(ZA.name, EVENT_ADD_ON_LOADED)

    InitializeSavedVars()
    RegisterSlashCommands()

    ZA:InitToast()
    ZA:InitMainUI()
    ZA:InitOptionsUI()

    UpdateDevListeners()

    EVENT_MANAGER:RegisterForEvent(ZA.name, EVENT_ACHIEVEMENT_UPDATED, OnAchievementUpdated)
    EVENT_MANAGER:RegisterForEvent(ZA.name, EVENT_ACHIEVEMENT_AWARDED, OnAchievementAwarded)

    d("|cFF00FFZoneAchievements загружен!|r Используй |cFFFF00/za|r")
end

EVENT_MANAGER:RegisterForEvent(ZA.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)