local TT = TrophyTracker
TT.name = "TrophyTracker"
TT.version = "1.2.5"

local EM = EVENT_MANAGER
local DEDUPE_MS = 5000

local byName = {}         -- normalized trophy name -> trophy
local byExactEnemy = {}   -- normalized enemy name -> trophy
local phrases = {}        -- { text, trophy }, longest first
local enemyCache = {}     -- normalized enemy name -> trophy, or false
local recentDeaths = {}   -- unit id -> time of death (ms)
local seenEnemies = {}    -- unit id -> name, for enemies in our current fights
local unmatched = {}      -- enemy name -> kills this session
local achievementIds      -- normalized achievement name -> id

function TT.Print(message, ...)
    if select("#", ...) > 0 then message = string.format(message, ...) end
    CHAT_ROUTER:AddSystemMessage("|cC5C29ETrophy Tracker:|r " .. message)
end

-- "Nix-Hound^n" -> "nix hound", "Wolf's Tooth" -> "wolfs tooth"
function TT.Normalize(text)
    text = text:gsub("%^.*$", ""):gsub("'", ""):gsub("\226\128\153", "")
    return (text:lower():gsub("[%s%p]+", " "):gsub("^ ", ""):gsub(" $", ""))
end
local Normalize = TT.Normalize

local function HasPhrase(text, phrase)
    return (" " .. text .. " "):find(" " .. phrase .. " ", 1, true) ~= nil
end

local function BuildLookups()
    for _, achievement in ipairs(TT.ACHIEVEMENTS) do
        for _, trophy in ipairs(achievement.trophies) do
            byName[Normalize(trophy.name)] = trophy
            for _, phrase in ipairs(trophy.match) do
                phrases[#phrases + 1] = { text = phrase, trophy = trophy }
            end
            for _, enemy in ipairs(trophy.exact or {}) do
                byExactEnemy[enemy] = trophy
            end
        end
    end
    table.sort(phrases, function(a, b)
        if #a.text ~= #b.text then return #a.text > #b.text end
        return a.text < b.text
    end)
end

local function LookupEnemy(name)
    if byExactEnemy[name] then return byExactEnemy[name] end
    for _, word in ipairs(TT.IGNORED_WORDS) do
        if HasPhrase(name, word) then return false end
    end
    for _, phrase in ipairs(phrases) do
        if HasPhrase(name, phrase.text) then return phrase.trophy end
    end
    return false
end

function TT.FindTrophyForEnemy(enemyName)
    local name = Normalize(enemyName)
    if enemyCache[name] == nil then enemyCache[name] = LookupEnemy(name) end
    return enemyCache[name] or nil
end

---------------------------------------------------------------------------
-- Stats
---------------------------------------------------------------------------
local NO_STATS = { kills = 0, drops = 0, zones = {} }

function TT.GetStats(trophy)
    return TT.sv.stats[trophy.name] or NO_STATS
end

-- Returns nil until there is at least one kill to divide by.
function TT.GetRate(kills, drops)
    if kills > 0 then return drops / kills end
end

function TT.FormatRate(rate)
    if not rate then return "-" end
    if rate == 0 then return "0%" end
    return string.format("%.2f%%", rate * 100)
end

local function AddToStats(trophy, field, amount)
    local stats = TT.sv.stats[trophy.name]
    if not stats then
        stats = { kills = 0, drops = 0, zones = {} }
        TT.sv.stats[trophy.name] = stats
    end
    stats[field] = stats[field] + amount

    local zoneIndex = GetUnitZoneIndex("player")
    if zoneIndex then
        local zoneId = GetZoneId(zoneIndex)
        local zone = stats.zones[zoneId]
        if not zone then
            zone = { kills = 0, drops = 0 }
            stats.zones[zoneId] = zone
        end
        zone[field] = zone[field] + amount
    end
    TT.RequestRefresh()
    return stats
end

---------------------------------------------------------------------------
-- Kills
---------------------------------------------------------------------------
local NEVER_AN_ENEMY = {
    [COMBAT_UNIT_TYPE_PLAYER] = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET] = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true,
    [COMBAT_UNIT_TYPE_GROUP] = true,
    [COMBAT_UNIT_TYPE_TARGET_DUMMY] = true,
}
local OUR_SIDE = {
    [COMBAT_UNIT_TYPE_PLAYER] = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET] = true,
    [COMBAT_UNIT_TYPE_PLAYER_COMPANION] = true,
    [COMBAT_UNIT_TYPE_GROUP] = true,
}

-- The same death can be reported more than once.
local function IsRepeatedDeath(unitId)
    local now = GetGameTimeMilliseconds()
    for id, time in pairs(recentDeaths) do
        if now - time > DEDUPE_MS then recentDeaths[id] = nil end
    end
    if recentDeaths[unitId] then return true end
    recentDeaths[unitId] = now
    return false
end

-- When someone else lands the kill, the game reports the death without a name.
-- So remember who is who while the fight is going on.
local function Remember(name, unitType, unitId)
    if name and name ~= "" and unitId and unitId ~= 0 and not NEVER_AN_ENEMY[unitType] then
        seenEnemies[unitId] = name
    end
end

function TT.OnWeHit(_, _, _, _, _, _, _, _, targetName, targetType, _, _, _, _, _, targetUnitId)
    Remember(targetName, targetType, targetUnitId)
end

function TT.OnHitMe(_, _, _, _, _, _, sourceName, sourceType, _, _, _, _, _, _, sourceUnitId)
    Remember(sourceName, sourceType, sourceUnitId)
end

-- Covers enemies we only looked at while a group member fought them.
function TT.OnTargetEffect(_, _, _, _, unitTag, _, _, _, _, _, _, _, _, unitName, unitId)
    if IsUnitGrouped("player") and IsUnitAttackable(unitTag) then
        Remember(unitName, nil, unitId)
    end
end

function TT.OnDeath(_, result, _, _, _, _, _, sourceType, targetName, targetType, _, _, _, _, _, targetUnitId)
    if NEVER_AN_ENEMY[targetType] then return end
    local seenName = seenEnemies[targetUnitId]
    seenEnemies[targetUnitId] = nil
    if not targetName or targetName == "" then targetName = seenName end

    if not targetName then
        if TT.debug and not recentDeaths[targetUnitId] then
            TT.Print("Ignored a death: no name (killer type %s, id %s)", tostring(sourceType), tostring(targetUnitId))
        end
        return
    end
    if targetName:find("%^%ax$") then return end -- only player characters have this ending
    if result ~= ACTION_RESULT_DIED_XP and not OUR_SIDE[sourceType] and not seenName then
        if TT.debug and not recentDeaths[targetUnitId] then
            TT.Print("Ignored %s: not your fight (killer type %s)", zo_strformat("<<1>>", targetName), tostring(sourceType))
        end
        return
    end
    if IsRepeatedDeath(targetUnitId) then return end

    local trophy = TT.FindTrophyForEnemy(targetName)
    local displayName = zo_strformat("<<1>>", targetName)
    if trophy then
        local stats = AddToStats(trophy, "kills", 1)
        if TT.debug then TT.Print("%s -> %s (%d kills)", displayName, trophy.name, stats.kills) end
    else
        unmatched[displayName] = (unmatched[displayName] or 0) + 1
        if TT.debug then TT.Print("%s -> no trophy", displayName) end
    end
end

---------------------------------------------------------------------------
-- Drops
---------------------------------------------------------------------------
function TT.OnLoot(_, _, itemLink, quantity, _, lootType, isSelf, isPickpocket, _, _, isStolen)
    if not isSelf or isPickpocket or isStolen or lootType ~= LOOT_TYPE_ITEM then return end
    local _, specializedType = GetItemLinkItemType(itemLink)
    if specializedType ~= SPECIALIZED_ITEMTYPE_COLLECTIBLE_MONSTER_TROPHY then return end

    local trophy = byName[Normalize(GetItemLinkName(itemLink))]
    if not trophy then
        if TT.debug then TT.Print("Unknown trophy: %s", itemLink) end
        return
    end
    local stats = AddToStats(trophy, "drops", quantity)
    TT.Print("%s! %d from %d kills (%s)", itemLink, stats.drops, stats.kills,
        TT.FormatRate(TT.GetRate(stats.kills, stats.drops)))
end

---------------------------------------------------------------------------
-- Achievements
---------------------------------------------------------------------------
local function FindAchievementIds()
    achievementIds = {}
    local wanted = {}
    for _, achievement in ipairs(TT.ACHIEVEMENTS) do wanted[Normalize(achievement.name)] = true end

    local function Scan(categoryIndex, subCategoryIndex, count)
        for i = 1, count do
            local id = GetAchievementId(categoryIndex, subCategoryIndex, i)
            local name = Normalize(zo_strformat("<<1>>", (GetAchievementInfo(id))))
            if wanted[name] then achievementIds[name] = id end
        end
    end
    for categoryIndex = 1, GetNumAchievementCategories() do
        local _, numSubCategories, numAchievements = GetAchievementCategoryInfo(categoryIndex)
        Scan(categoryIndex, nil, numAchievements)
        for subCategoryIndex = 1, numSubCategories do
            local _, numInSubCategory = GetAchievementSubCategoryInfo(categoryIndex, subCategoryIndex)
            Scan(categoryIndex, subCategoryIndex, numInSubCategory)
        end
    end
end

-- Returns the achievement's icon, a table of trophy -> true/false, and whether
-- the achievement is unlocked.
-- Trophies whose criterion can't be identified are left out (unknown).
function TT.GetProgress(achievement)
    if not achievementIds then FindAchievementIds() end
    local collected = {}
    local id = achievementIds[Normalize(achievement.name)]
    if not id then return nil, collected, false end

    local _, _, _, icon, completed = GetAchievementInfo(id)
    if completed then
        for _, trophy in ipairs(achievement.trophies) do collected[trophy] = true end
        return icon, collected, true
    end
    for i = 1, GetAchievementNumCriteria(id) do
        local description, numCompleted, numRequired = GetAchievementCriterion(id, i)
        local text = Normalize(zo_strformat("<<1>>", description))
        local match
        for _, trophy in ipairs(achievement.trophies) do
            if HasPhrase(text, Normalize(trophy.name)) then match = trophy break end
        end
        match = match or TT.FindTrophyForEnemy(text)
        if match then collected[match] = numCompleted >= numRequired end
    end
    return icon, collected, false
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------
local function PrintUnmatched()
    local names = {}
    for name in pairs(unmatched) do names[#names + 1] = name end
    if #names == 0 then
        TT.Print("Every enemy killed this session belongs to a trophy (or nothing has been killed yet).")
        return
    end
    table.sort(names, function(a, b)
        if unmatched[a] ~= unmatched[b] then return unmatched[a] > unmatched[b] end
        return a < b
    end)
    TT.Print("Killed this session, but not linked to a trophy:")
    for i = 1, math.min(#names, 25) do TT.Print("  %s x%d", names[i], unmatched[names[i]]) end
    if #names > 25 then TT.Print("  ...and %d more", #names - 25) end
end

function TT.ResetCounts()
    TT.sv.stats = {}
    TT.RequestRefresh()
    TT.Print("All kill and drop counts erased.")
end

function TT.OnSlashCommand(args)
    local command = Normalize(args or "")
    if command == "" then
        TT.ToggleWindow()
    elseif command == "settings" then
        TT.OpenSettings()
    elseif command == "debug" then
        TT.debug = not TT.debug
        TT.Print("Kill messages %s.", TT.debug and "on" or "off")
    elseif command == "unmatched" then
        PrintUnmatched()
    elseif command == "reset confirm" then
        TT.ResetCounts()
    elseif command == "reset" then
        TT.Print("This erases every kill and drop count. Type /trophies reset confirm to go ahead.")
    else
        TT.Print("/trophies - open or close the window")
        TT.Print("/trophies settings - change fonts and colors")
        TT.Print("/trophies debug - show how each kill is counted")
        TT.Print("/trophies unmatched - enemies killed this session that aren't linked to a trophy")
        TT.Print("/trophies reset - erase all counts")
    end
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------
local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= TT.name then return end
    EM:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    -- Account-wide like the achievements themselves, but separate for each server.
    TT.sv = ZO_SavedVars:NewAccountWide("TrophyTrackerSavedVars", 1, nil,
        { stats = {}, collapsed = {}, settings = TT.DEFAULT_SETTINGS }, GetWorldName())

    BuildLookups()
    TT.InitializeWindow()
    TT.InitializeSettingsMenu()

    for suffix, result in pairs({ DiedXP = ACTION_RESULT_DIED_XP, Died = ACTION_RESULT_DIED }) do
        local eventName = TT.name .. suffix
        EM:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, TT.OnDeath)
        EM:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    for unitType in pairs(OUR_SIDE) do
        local eventName = TT.name .. "WeHit" .. unitType
        EM:RegisterForEvent(eventName, EVENT_COMBAT_EVENT, TT.OnWeHit)
        EM:AddFilterForEvent(eventName, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unitType)
    end
    EM:RegisterForEvent(TT.name .. "HitMe", EVENT_COMBAT_EVENT, TT.OnHitMe)
    EM:AddFilterForEvent(TT.name .. "HitMe", EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForEvent(TT.name, EVENT_EFFECT_CHANGED, TT.OnTargetEffect)
    EM:AddFilterForEvent(TT.name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
    EM:RegisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED, function() seenEnemies = {} end)

    EM:RegisterForEvent(TT.name, EVENT_LOOT_RECEIVED, TT.OnLoot)
    EM:RegisterForEvent(TT.name, EVENT_ACHIEVEMENT_UPDATED, function() TT.RequestRefresh() end)

    SLASH_COMMANDS["/trophies"] = TT.OnSlashCommand
end

EM:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
