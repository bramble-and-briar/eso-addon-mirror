local ME = AllinOne
local DT = ME.DungeonsTrials
local GF = {}
ME.GroupFinder = GF
GF.share = {}
local Shared = GF.share

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME      = ME.name .. "_GroupFinder"
Shared.TIMER_NAME      = EVENT_NAME .. "Timer"
Shared.TIMEOUT_NAME    = EVENT_NAME .. "Timeout"
Shared.STATUS_NAME     = EVENT_NAME .. "Status"
local ONE_MS          = 30000
local MANY_MS         = 60000
Shared.SEARCH_WAIT_MS  = 30000
Shared.QUIET_EXTRA_MS  = 30000
Shared.BACKOFF_MAX     = 2
Shared.BACKOFF_MS      = 120000
Shared.STATUS_MS       = 1000
Shared.MOVE_SPEED      = 500
Shared.SCALE_SPEED     = 40
Shared.SCALE_MIN       = 60
Shared.SCALE_MAX       = 160
Shared.WIDTH_MIN       = 300
Shared.WIDTH_MAX       = 680
Shared.ROWS_MIN        = 2
Shared.ROWS_MAX        = 15
Shared.PADDING         = 14
Shared.HEADER_HEIGHT   = 70
Shared.ROW_GAP         = 6
Shared.ROW_HEIGHT      = 78
local BASE_SIZE       = 24
Shared.ROLE_WIDTH      = 124
local ROLE_ICON       = 20
Shared.BOX_CORNER      = 16
Shared.ROW_CORNER      = 10
Shared.WHITE_TEXTURE   = "EsoUI/Art/Miscellaneous/white.dds"

Shared.GAMEPLAY_SCENES = { hud = true, hudui = true, siegeBar = true }

Shared.VETERAN_COLOR = { 1, 0.65, 0.19 }
Shared.OTHER_COLOR   = { 0.70, 0.49, 1 }
Shared.NEW_COLOR     = { 0.49, 0.95, 0.56 }
Shared.ALARM_COLOR   = { 1, 0.20, 0.17 }
Shared.TEXT_COLOR    = { 0.96, 0.98, 1 }

Shared.DEFAULTS = {
    groupFinderShow              = false,
    groupFinderCloseOnJoin       = true,
    groupFinderRole              = "any",
    groupFinderDungeons          = "off",
    groupFinderArenas            = "off",
    groupFinderTrials            = "off",
    groupFinderArchive           = false,
    groupFinderPvP               = false,
    groupFinderZone              = false,
    groupFinderCustom            = false,
    groupFinderAlarm             = false,
    groupFinderAlarmDungeons     = {},
    groupFinderAlarmTrials       = {},
    groupFinderAlarmArenas       = {},
    groupFinderAlarmOther        = {},
    groupFinderAlarmSound        = "duelStart",
    groupFinderFont              = "EsoUI/Common/Fonts/FTN57.otf",
    groupFinderScale             = 100,
    groupFinderWidth             = 420,
    groupFinderStretch           = 100,
    groupFinderRows              = 8,
    groupFinderPosX              = 405,
    groupFinderPosY              = -400,
    groupFinderBackground        = true,
    groupFinderBackgroundOpacity = 100,
}
DT:AddDefaults(Shared.DEFAULTS)

local CATEGORIES = {
    { key = "groupFinderDungeons", id = "GROUP_FINDER_CATEGORY_DUNGEON",         modes = true },
    { key = "groupFinderArenas",   id = "GROUP_FINDER_CATEGORY_ARENA",           modes = true },
    { key = "groupFinderTrials",   id = "GROUP_FINDER_CATEGORY_TRIAL",           modes = true },
    { key = "groupFinderArchive",  id = "GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON" },
    { key = "groupFinderPvP",      id = "GROUP_FINDER_CATEGORY_PVP",             expand = true },
    { key = "groupFinderZone",     id = "GROUP_FINDER_CATEGORY_ZONE" },
    { key = "groupFinderCustom",   id = "GROUP_FINDER_CATEGORY_CUSTOM" },
}

GF.modeChoices = {
    { name = "Off",     value = "off"     },
    { name = "Normal",  value = "normal"  },
    { name = "Veteran", value = "veteran" },
    { name = "All",     value = "all"     },
}

GF.roleChoices = {
    { name = "Any",    value = "any"    },
    { name = "DD",     value = "damage" },
    { name = "Tank",   value = "tank"   },
    { name = "Healer", value = "healer" },
}

GF.otherChoices = {
    { name = "Infinite Archive", value = "archive" },
    { name = "PvP",              value = "pvp"     },
    { name = "Zone",             value = "zone"    },
    { name = "Custom",           value = "custom"  },
}

GF.alarmDungeonChoices = {}
GF.alarmTrialChoices   = {}
GF.alarmArenaChoices   = {}

local ALARM_ALL = "*all*"

local ALARM_LISTS = {
    { id = "GROUP_FINDER_CATEGORY_DUNGEON", key = "groupFinderAlarmDungeons", choices = GF.alarmDungeonChoices, all = "All Dungeons" },
    { id = "GROUP_FINDER_CATEGORY_TRIAL",   key = "groupFinderAlarmTrials",   choices = GF.alarmTrialChoices,   all = "All Trials"   },
    { id = "GROUP_FINDER_CATEGORY_ARENA",   key = "groupFinderAlarmArenas",   choices = GF.alarmArenaChoices,   all = "All Arenas"   },
}

local OTHER_CATEGORY_IDS = {
    archive = "GROUP_FINDER_CATEGORY_ENDLESS_DUNGEON",
    pvp     = "GROUP_FINDER_CATEGORY_PVP",
    zone    = "GROUP_FINDER_CATEGORY_ZONE",
    custom  = "GROUP_FINDER_CATEGORY_CUSTOM",
}

Shared.OTHER_KEYS = {
    archive = "groupFinderArchive",
    pvp     = "groupFinderPvP",
    zone    = "groupFinderZone",
    custom  = "groupFinderCustom",
}

local SOUNDS_LIST = {
    { name = "Off",                  value = "off" },
    { name = "Ability Ready",        value = "abilityReady",        sound = "ABILITY_READY" },
    { name = "Achievement Awarded",  value = "achievementAwarded",  sound = "ACHIEVEMENT_AWARDED" },
    { name = "Alert Error",          value = "alertError",          sound = "GENERAL_ALERT_ERROR" },
    { name = "Champion Committed",   value = "championCommitted",   sound = "CHAMPION_POINTS_COMMITTED" },
    { name = "Collectible Unlocked", value = "collectibleUnlocked", sound = "COLLECTIBLE_UNLOCKED" },
    { name = "Duel Accepted",        value = "duelAccepted",        sound = "DUEL_ACCEPTED" },
    { name = "Duel Started",         value = "duelStart",           sound = "DUEL_START" },
    { name = "Justice Bonus",        value = "justiceBonus",        sound = "JUSTICE_PICKPOCKET_BONUS" },
    { name = "Level Up",             value = "levelUp",             sound = "LEVEL_UP" },
    { name = "Map Ping",             value = "mapPing",             sound = "MAP_PING" },
    { name = "New Notification",     value = "newNotification",     sound = "NEW_NOTIFICATION" },
    { name = "Objective Discovered", value = "objectiveDiscovered", sound = "OBJECTIVE_DISCOVERED" },
    { name = "Positive Click",       value = "positiveClick",       sound = "POSITIVE_CLICK" },
    { name = "Quest Complete",       value = "questComplete",       sound = "QUEST_COMPLETED" },
    { name = "Tel Var Gained",       value = "telVarGained",        sound = "TELVAR_GAINED" },
    { name = "Trial Completed",      value = "trialCompleted",      sound = "RAID_TRIAL_COMPLETED" },
    { name = "Ult Ready",            value = "ultimateReady",       sound = "ABILITY_ULTIMATE_READY" },
}
GF.soundChoices = {}
for i = 1, #SOUNDS_LIST do
    GF.soundChoices[i] = { name = SOUNDS_LIST[i].name, value = SOUNDS_LIST[i].value }
end

Shared.PREVIEW_ROWS = {
    {
        key = "p1", categoryText = "Dungeon", primary = "Veteran", isVeteran = true,
        activity = "Lair of Maarselok", preferActivityTitle = true, title = "vLoM HM, need tank",
        leader = "@Player", description = "", supportsRoles = true,
        roles = { tank = 0, heal = 1, dps = 2 }, isNew = true,
    },
    {
        key = "p2", categoryText = "Trial", primary = "Veteran", isVeteran = true, minimumChampionPoints = 160,
        activity = "Sunspire", preferActivityTitle = true, title = "vSS prog",
        leader = "@Player", description = "Discord required", supportsRoles = true,
        roles = { tank = 2, heal = 1, dps = 5 }, isAlarm = true,
    },
    {
        key = "p3", categoryText = "Arena", primary = "Normal",
        activity = "Maelstrom Arena", preferActivityTitle = true, title = "",
        leader = "@Player", description = "Quick run", supportsRoles = false,
    },
}

GF.preview = false
GF.moving  = false

Shared.ready          = false
local active         = false
Shared.hooksInstalled = false
local startOnClose   = false
Shared.paused         = false
Shared.scanActive     = false
Shared.stopRequested  = false
Shared.scanPhase      = "idle"
Shared.scanTasks      = {}
Shared.baseTasks      = {}
Shared.taskIndex      = 0
Shared.scanRows       = {}
Shared.previousRows   = {}
Shared.sourceOrder    = {}
Shared.alarmedKeys    = {}
local namesLoaded    = false
Shared.scanConfig     = {}
Shared.hadScan        = false
Shared.publishedCount = 0
Shared.rows           = {}
Shared.savedFilters   = nil
Shared.categoryFilters = {}
Shared.completedScan  = false
Shared.scanFailed     = false
Shared.timerQueued    = false
Shared.nextScanAt     = nil
Shared.renderQueued   = false
Shared.statusTicking  = false
Shared.rowControls    = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
function Shared.SV()
    return DT:Settings()
end

function Shared.Now()
    return GetFrameTimeMilliseconds()
end

function Shared.ClearTable(value)
    for key in pairs(value) do value[key] = nil end
end

function Shared.ClearArray(value)
    for i = #value, 1, -1 do value[i] = nil end
end

function Shared.Upper(text)
    return zo_strupper(tostring(text or ""))
end

local function Lower(text)
    return zo_strlower(tostring(text or ""))
end

function Shared.Font(offset)
    local font = Shared.SV().groupFinderFont or Shared.DEFAULTS.groupFinderFont
    return string.format("%s|%d|soft-shadow-thin", font, BASE_SIZE + (offset or 0))
end

function Shared.SampleFont()
    return string.format("%s|40|soft-shadow-thin", Shared.SV().groupFinderFont or Shared.DEFAULTS.groupFinderFont)
end

local function CategoryId(definition)
    return rawget(_G, definition.id)
end

function Shared.CategoryName(category)
    local text = GetString("SI_GROUPFINDERCATEGORY", category)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function Shared.ApiReady()
    return GROUP_FINDER_SEARCH_MANAGER ~= nil
        and type(SetGroupFinderFilterCategory) == "function"
        and type(GetGroupFinderSearchListingTitleByIndex) == "function"
end

function Shared.PlayAlarm(value)
    value = value or Shared.SV().groupFinderAlarmSound
    for i = 1, #SOUNDS_LIST do
        local entry = SOUNDS_LIST[i]
        if entry.value == value then
            local sound = entry.sound and SOUNDS[entry.sound]
            if sound then PlaySound(sound) end
            return
        end
    end
end

function Shared.IsOn()
    return Shared.SV().groupFinderShow == true
end

function Shared.AccentColor()
    local r, g, b = ME:AccentRGB()
    return { r, g, b }
end

function Shared.CurrentSceneName()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene and scene.GetName and scene:GetName() or nil
end

--------------------------------------------------
-- Group Finder
--------------------------------------------------
function Shared.GroupFinderShowing()
    if GROUP_FINDER_GAMEPAD_FRAGMENT and GROUP_FINDER_GAMEPAD_FRAGMENT:IsShowing() then return true end
    if GROUP_FINDER_GAMEPAD_LIST_SCENE and GROUP_FINDER_GAMEPAD_LIST_SCENE:IsShowing() then return true end
    if GROUP_FINDER_KEYBOARD_FRAGMENT and GROUP_FINDER_KEYBOARD_FRAGMENT:IsShowing() then return true end
    local name = Shared.CurrentSceneName()
    return name == "GroupFinderGamepad" or name == "group_finder_gamepad_list"
end

local function DisabledInZone()
    return GetGroupFinderStatusReason ~= nil
        and GROUP_FINDER_ACTION_RESULT_FAILED_DISABLED_IN_ZONE ~= nil
        and GetGroupFinderStatusReason() == GROUP_FINDER_ACTION_RESULT_FAILED_DISABLED_IN_ZONE
end

function Shared.CaptureFilters()
    local state = {
        category       = GetGroupFinderFilterCategory(),
        searchString   = GetGroupFinderGroupFilterSearchString(),
        primary        = {},
        secondary      = {},
        groupSizes     = GetGroupFinderFilterGroupSizes(),
        playstyles     = GetGroupFinderFilterPlaystyles(),
        champion       = DoesGroupFinderFilterRequireChampion(),
        voip           = DoesGroupFinderFilterRequireVOIP(),
        inviteCode     = DoesGroupFinderFilterRequireInviteCode(),
        autoAccept     = DoesGroupFinderFilterAutoAcceptRequests(),
        enforceRoles   = DoesGroupFinderFilterRequireEnforceRoles(),
        championPoints = GetGroupFinderFilterChampionPoints(),
    }
    for i = 1, GetGroupFinderFilterNumPrimaryOptions() do
        local _, selected = GetGroupFinderFilterPrimaryOptionByIndex(i)
        state.primary[i] = selected == true
    end
    for i = 1, GetGroupFinderFilterNumSecondaryOptions() do
        local _, selected = GetGroupFinderFilterSecondaryOptionByIndex(i)
        state.secondary[i] = selected == true
    end
    return state
end

function Shared.ApplyFilters(state)
    if not state then return end
    SetGroupFinderFilterCategory(state.category, false)
    UpdateGroupFinderFilterOptions()
    SetGroupFinderGroupFilterSearchString(state.searchString or "")
    for i = 1, GetGroupFinderFilterNumPrimaryOptions() do
        SetGroupFinderFilterPrimaryOptionByIndex(i, state.primary[i] == true)
    end
    for i = 1, GetGroupFinderFilterNumSecondaryOptions() do
        SetGroupFinderFilterSecondaryOptionByIndex(i, state.secondary[i] == true)
    end
    SetGroupFinderFilterGroupSizeFlags(state.groupSizes or 0)
    SetGroupFinderFilterPlaystyleFlags(state.playstyles or 0)
    SetGroupFinderFilterRequiresChampion(state.champion == true)
    SetGroupFinderFilterRequiresVOIP(state.voip == true)
    SetGroupFinderFilterRequiresInviteCode(state.inviteCode == true)
    SetGroupFinderFilterAutoAcceptRequests(state.autoAccept == true)
    SetGroupFinderFilterEnforceRoles(state.enforceRoles == true)
    SetGroupFinderFilterChampionPoints(state.championPoints or 0)
end

function Shared.CaptureCategory(category)
    SetGroupFinderFilterCategory(category, false)
    UpdateGroupFinderFilterOptions()
    return Shared.CaptureFilters()
end

function Shared.ApplyPersonal(state)
    if not state then return end
    SetGroupFinderFilterGroupSizeFlags(state.groupSizes or 0)
    SetGroupFinderFilterPlaystyleFlags(state.playstyles or 0)
    SetGroupFinderFilterRequiresChampion(state.champion == true)
    SetGroupFinderFilterRequiresVOIP(state.voip == true)
    SetGroupFinderFilterRequiresInviteCode(state.inviteCode == true)
    SetGroupFinderFilterAutoAcceptRequests(state.autoAccept == true)
    SetGroupFinderFilterEnforceRoles(state.enforceRoles == true)
    SetGroupFinderFilterChampionPoints(state.championPoints or 0)
end

function Shared.RestoreFilters(categories, final)
    if categories then
        for _, state in pairs(categories) do Shared.ApplyFilters(state) end
    end
    Shared.ApplyFilters(final)
end

function Shared.BroadSearch(category)
    SetGroupFinderFilterCategory(category, false)
    UpdateGroupFinderFilterOptions()
    ResetGroupFinderFilterOptionsToDefault()
    SetGroupFinderGroupFilterSearchString("")
end

function Shared.ClearSearchState()
    local manager = GROUP_FINDER_SEARCH_MANAGER
    if manager and manager.SetSearchState and ZO_GROUP_FINDER_SEARCH_STATES then
        manager:SetSearchState(ZO_GROUP_FINDER_SEARCH_STATES.NONE)
    end
end

function Shared.CategoryCount()
    local sv, count = Shared.SV(), 0
    for i = 1, #CATEGORIES do
        local value = sv[CATEGORIES[i].key]
        if value == true or (CATEGORIES[i].modes and value ~= nil and value ~= "off" and value ~= false) then
            count = count + 1
        end
    end
    return count
end

function Shared.RefreshDelay()
    local count = Shared.CategoryCount()
    if count == 0 then return nil end
    local delay = count > 1 and MANY_MS or ONE_MS
    local backoff = Shared.backoff or 0
    if backoff > 0 then delay = zo_min(zo_max(delay, ONE_MS * 2) * 2 ^ (backoff - 1), Shared.BACKOFF_MS) end
    return delay
end

function Shared.MonitorSearching()
    if Shared.GroupFinderShowing() then return false end
    return Shared.scanActive or (Shared.quietUntil ~= nil and Shared.Now() < Shared.quietUntil)
end

local function HookAlerts()
    if Shared.alertsHooked or not ZO_AlertText_GetHandlers then return end
    local handlers = ZO_AlertText_GetHandlers()
    if type(handlers) ~= "table" then return end
    local function Quiet(eventId)
        local original = eventId and handlers[eventId]
        if type(original) ~= "function" then return end
        handlers[eventId] = function(...)
            if Shared.MonitorSearching() then return end
            return original(...)
        end
    end
    Quiet(EVENT_GROUP_FINDER_LONG_SEARCH_WARNING)
    Quiet(EVENT_GROUP_FINDER_SEARCH_COMPLETE)
    Shared.alertsHooked = true
end

function Shared.BuildTasks(tasks)
    Shared.ClearArray(tasks)
    local sv = Shared.SV()
    for i = 1, #CATEGORIES do
        local definition = CATEGORIES[i]
        local category = CategoryId(definition)
        local value = sv[definition.key]
        local available = category ~= nil
            and (not IsGroupFinderCategoryAvailable or IsGroupFinderCategoryAvailable(category))
        if available and value ~= false and value ~= "off" and value ~= nil then
            if definition.modes then
                if value == "normal" or value == "all" then
                    tasks[#tasks + 1] = { category = category, primaryOption = DUNGEON_DIFFICULTY_NORMAL }
                end
                if value == "veteran" or value == "all" then
                    tasks[#tasks + 1] = { category = category, primaryOption = DUNGEON_DIFFICULTY_VETERAN }
                end
            elseif definition.expand then
                tasks[#tasks + 1] = { category = category, expandPrimary = true }
            else
                tasks[#tasks + 1] = { category = category }
            end
        end
    end
    return tasks
end

function Shared.ExpandTasks(tasks, expanded)
    Shared.ClearArray(expanded)
    for i = 1, #tasks do
        local task = tasks[i]
        if task.expandPrimary then
            Shared.BroadSearch(task.category)
            local count = GetGroupFinderFilterNumPrimaryOptions()
            if count == 0 then
                expanded[#expanded + 1] = { category = task.category }
            else
                for option = 1, count do
                    expanded[#expanded + 1] = { category = task.category, primaryOption = option }
                end
            end
        else
            expanded[#expanded + 1] = task
        end
    end
    return expanded
end

function Shared.PrepareTasks(tasks)
    Shared.ClearTable(Shared.sourceOrder)
    for i = 1, #tasks do
        local task = tasks[i]
        task.sourceKey = string.format("%s:%s", task.category, task.primaryOption or 0)
        task.sourceOrder = i
        Shared.sourceOrder[task.sourceKey] = i
    end
    local changed = false
    for i = #Shared.rows, 1, -1 do
        local row = Shared.rows[i]
        local order = Shared.sourceOrder[row.sourceKey]
        if order then
            row.sourceOrder = order
        else
            table.remove(Shared.rows, i)
            changed = true
        end
    end
    return changed
end

local function CleanText(value)
    local text = tostring(value or "")
    text = text:gsub("|H.-|h(.-)|h", "%1")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
    text = text:gsub("|c%x%x%x%x%x%x", "")
    text = text:gsub("|r", "")
    text = text:gsub("|t.-|t", "")
    text = text:gsub("|u.-|u", "")
    if EscapeMarkup then text = EscapeMarkup(text) end
    return text
end

function Shared.PickList(value)
    local list = {}
    if type(value) == "table" then
        for i = 1, #value do
            if type(value[i]) == "string" and value[i] ~= "" then list[#list + 1] = value[i] end
        end
    end
    return list
end

local function UnnamedText(category)
    return Lower(CleanText(GetString("SI_GROUPFINDERCATEGORY_SINGLESELECTDEFAULT", category)))
end

function Shared.BuildAlarmPicks(sv)
    local picks, other = {}, {}
    for i = 1, #ALARM_LISTS do
        local list = ALARM_LISTS[i]
        local category = rawget(_G, list.id)
        if category then
            local unnamed = UnnamedText(category)
            local set, count = {}, 0
            local names = Shared.PickList(sv[list.key])
            local cleaned, changed = {}, false
            for j = 1, #names do
                local name = names[j]
                if unnamed ~= "" and Lower(name) == unnamed then
                    name = ALARM_ALL
                    changed = true
                end
                if not set[Lower(name)] then
                    set[Lower(name)] = true
                    count = count + 1
                    cleaned[#cleaned + 1] = name
                end
            end
            if changed then sv[list.key] = cleaned end
            picks[category] = { names = set, count = count, unnamed = unnamed }
        end
    end
    local others = Shared.PickList(sv.groupFinderAlarmOther)
    for i = 1, #others do
        local category = rawget(_G, OTHER_CATEGORY_IDS[others[i]] or "")
        if category then other[category] = true end
    end
    return picks, other
end

function Shared.MatchesAlarm(category, secondary)
    local picks = Shared.scanConfig.picks
    local pick = picks and picks[category]
    if pick then
        if pick.count == 0 then return false end
        if pick.names[ALARM_ALL] then return true end
        local name = Lower(secondary)
        if name == "" or name == pick.unnamed then return true end
        return pick.names[name] == true
    end
    return Shared.scanConfig.other ~= nil and Shared.scanConfig.other[category] == true
end

local function RoleCount(role, count)
    local texture = ZO_GetGamepadRoleIcon and ZO_GetGamepadRoleIcon(role)
    local icon = texture and zo_iconFormat(texture, ROLE_ICON, ROLE_ICON) or ""
    return icon .. count
end

function Shared.RoleText(tank, heal, dps)
    return RoleCount(LFG_ROLE_TANK, tank) .. " " .. RoleCount(LFG_ROLE_HEAL, heal) .. " " .. RoleCount(LFG_ROLE_DPS, dps)
end

local ROLE_IDS = { damage = "LFG_ROLE_DPS", tank = "LFG_ROLE_TANK", healer = "LFG_ROLE_HEAL" }

local function RoleData(index, capacity, hasRoles, enforces, choice)
    if not hasRoles then return true, "" end
    local tankWant, tankCount = GetGroupFinderSearchListingRoleStatusCount(index, LFG_ROLE_TANK)
    local healWant, healCount = GetGroupFinderSearchListingRoleStatusCount(index, LFG_ROLE_HEAL)
    local dpsWant, dpsCount = GetGroupFinderSearchListingRoleStatusCount(index, LFG_ROLE_DPS)
    tankWant, tankCount = tonumber(tankWant) or 0, tonumber(tankCount) or 0
    healWant, healCount = tonumber(healWant) or 0, tonumber(healCount) or 0
    dpsWant, dpsCount = tonumber(dpsWant) or 0, tonumber(dpsCount) or 0
    local text = Shared.RoleText(tankCount, healCount, dpsCount)
    local role = ROLE_IDS[choice] and rawget(_G, ROLE_IDS[choice])
    if not role then return true, text end
    if tankCount + healCount + dpsCount >= capacity then return false, text end
    if not enforces then return true, text end
    local wanted, have = dpsWant, dpsCount
    if role == LFG_ROLE_TANK then
        wanted, have = tankWant, tankCount
    elseif role == LFG_ROLE_HEAL then
        wanted, have = healWant, healCount
    end
    return tankWant + healWant + dpsWant < capacity or wanted > have, text
end

local function LeaderChampionPoints(displayName)
    if displayName == "" then return 0 end
    local plain = UndecorateDisplayName and UndecorateDisplayName(displayName) or displayName
    local wanted = Lower(plain)
    for i = 1, GetNumFriends() do
        local friendName = GetFriendInfo(i)
        friendName = UndecorateDisplayName and UndecorateDisplayName(friendName) or friendName
        if Lower(friendName) == wanted then
            local hasCharacter, _, _, _, _, _, cp = GetFriendCharacterInfo(i)
            cp = tonumber(cp) or 0
            if hasCharacter and cp > 0 then return cp end
        end
    end
    for g = 1, GetNumGuilds() do
        local guildId = GetGuildId(g)
        local member = guildId and GetGuildMemberIndexFromDisplayName(guildId, displayName)
        if not member and guildId and plain ~= displayName then
            member = GetGuildMemberIndexFromDisplayName(guildId, plain)
        end
        if member then
            local hasCharacter, _, _, _, _, _, cp = GetGuildMemberCharacterInfo(guildId, member)
            cp = tonumber(cp) or 0
            if hasCharacter and cp > 0 then return cp end
        end
    end
    return 0
end

function Shared.LoadActivityNames()
    if namesLoaded or Shared.scanActive or Shared.GroupFinderShowing() then return end
    local ok, saved = pcall(Shared.CaptureFilters)
    if not ok then return end
    local categories = {}
    local found = 0
    for i = 1, #ALARM_LISTS do
        local list = ALARM_LISTS[i]
        local category = rawget(_G, list.id)
        Shared.ClearArray(list.choices)
        if category then
            list.choices[1] = { name = list.all, value = ALARM_ALL }
            local unnamed = UnnamedText(category)
            local loaded = pcall(function()
                if not categories[category] then categories[category] = Shared.CaptureCategory(category) end
                Shared.BroadSearch(category)
                for option = 1, GetGroupFinderFilterNumSecondaryOptions() do
                    local name = CleanText(GetGroupFinderFilterSecondaryOptionByIndex(option))
                    if name ~= "" and Lower(name) ~= unnamed then
                        list.choices[#list.choices + 1] = { name = name, value = name }
                    end
                end
            end)
            if loaded then found = found + #list.choices - 1 end
        end
    end
    pcall(Shared.RestoreFilters, categories, saved)
    namesLoaded = found > 0
end

function Shared.CaptureResults(task)
    local results = GROUP_FINDER_SEARCH_MANAGER:GetSearchResults() or {}
    for _, data in ipairs(results) do
        local index = data.listingIndex
        local primary, secondary = GetGroupFinderSearchListingOptionsSelectionTextByIndex(index)
        local category = GetGroupFinderSearchListingCategoryByIndex(index)
        local title = CleanText(GetGroupFinderSearchListingTitleByIndex(index))
        local description = CleanText(GetGroupFinderSearchListingDescriptionByIndex(index))
        local rawLeader = CleanText(GetGroupFinderSearchListingLeaderDisplayNameByIndex(index))
        local leaderCp = LeaderChampionPoints(rawLeader)
        local leader = rawLeader
        if ZO_FormatUserFacingDisplayName then leader = ZO_FormatUserFacingDisplayName(leader) end
        if leader ~= "" and leader:sub(1, 1) ~= "@" then leader = "@" .. leader end
        primary = CleanText(primary)
        secondary = CleanText(secondary)
        local categoryText = Shared.CategoryName(category)
        local activity = secondary ~= "" and secondary or (title ~= "" and title or categoryText)
        local preferActivity = category == GROUP_FINDER_CATEGORY_DUNGEON
            or category == GROUP_FINDER_CATEGORY_TRIAL
            or category == GROUP_FINDER_CATEGORY_ARENA
        local capacity = tonumber(GetGroupFinderSearchListingNumRolesByIndex(index)) or 0
        local hasRoles = capacity > 0
        local enforces = hasRoles and DoesGroupFinderSearchListingEnforceRoles(index) == true
        local hasSpace, roleText = RoleData(index, capacity, hasRoles, enforces, Shared.scanConfig.role)
        local requiredCp = 0
        if DoesGroupFinderSearchListingRequireChampion(index) then
            requiredCp = tonumber(GetGroupFinderSearchListingChampionPointsByIndex(index)) or 0
        end
        if hasSpace and requiredCp > (Shared.scanConfig.championPoints or 0) then hasSpace = false end
        if hasSpace then
            local minimumCp = category == GROUP_FINDER_CATEGORY_TRIAL and requiredCp or 0
            Shared.scanRows[#Shared.scanRows + 1] = {
                key                   = string.format("%s\31%s\31%s\31%s\31%s\31%s", category, primary, secondary, leader, title, description),
                sourceKey             = task.sourceKey,
                sourceOrder           = task.sourceOrder,
                categoryText          = categoryText,
                primary               = primary,
                activity              = activity,
                preferActivityTitle   = preferActivity,
                title                 = title,
                leader                = leader,
                leaderChampionPoints  = leaderCp,
                minimumChampionPoints = minimumCp,
                description           = description,
                supportsRoles         = hasRoles,
                roleText              = roleText,
                category              = category,
                secondary             = secondary,
                isAlarm               = Shared.scanConfig.alarm and Shared.MatchesAlarm(category, secondary),
                isVeteran             = primary ~= "" and primary == Shared.scanConfig.veteranText,
            }
        end
    end
end

--------------------------------------------------
-- Events
--------------------------------------------------
local function OnSceneChanged()
    if active then
        if Shared.GroupFinderShowing() then
            Shared.StopTimer()
            if Shared.scanActive then Shared.AbortScan(true) end
        elseif not Shared.scanActive then
            if startOnClose then
                startOnClose = false
                Shared.StopTimer()
                Shared.StartTimer(true)
            else
                Shared.StartTimer(false)
            end
        end
    end
    GF:QueueRender()
end

local function OnGroupJoined(_, _, _, isLocalPlayer)
    if isLocalPlayer == true and Shared.IsOn() and Shared.SV().groupFinderCloseOnJoin == true then
        GF:SetEnabled(false)
    end
end

local function OnStatusChanged()
    local disabled = DisabledInZone() == true
    local wasPaused = Shared.paused
    Shared.paused = disabled
    if not active then return end
    if disabled then
        Shared.PauseForZone()
    elseif wasPaused then
        Shared.StopTimer()
        Shared.StartTimer(true)
        GF:QueueRender()
    end
end

function GF:Activate(on, immediate)
    if on == active then
        if on then Shared.StartTimer(immediate) end
        return
    end
    active = on
    if on then
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsReady", Shared.OnResultsReady)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_JOINED, OnGroupJoined)
        if EVENT_GROUP_FINDER_STATUS_UPDATED then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_FINDER_STATUS_UPDATED, OnStatusChanged)
        end
        OnStatusChanged()
        Shared.StartTimer(immediate)
    else
        startOnClose = false
        Shared.StopMonitoring()
        GROUP_FINDER_SEARCH_MANAGER:UnregisterCallback("OnGroupFinderSearchResultsReady", Shared.OnResultsReady)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_JOINED)
        if EVENT_GROUP_FINDER_STATUS_UPDATED then
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GROUP_FINDER_STATUS_UPDATED)
        end
    end
end

function GF:IsEnabled()
    return Shared.SV().groupFinderShow == true
end

function GF:SetEnabled(value)
    Shared.SV().groupFinderShow = value == true
    self:Refresh(value == true)
    local panel = ME.settingsPanel
    if panel and panel.Refresh then pcall(panel.Refresh, panel) end
end

function GF:EnableFromGroupFinder()
    startOnClose = true
    self:SetEnabled(true)
    SCENE_MANAGER:ShowBaseScene()
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function GF:Init()
    if not Shared.ApiReady() then return end
    HookAlerts()
    self:CreatePanel()
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
    Shared.InstallKeybinds()
    Shared.ready = true
    self:Refresh(true)
end

function GF:OnPlayerActivated()
    if not Shared.ready then return end
    Shared.LoadActivityNames()
    Shared.InstallKeybinds()
    OnStatusChanged()
    self:Refresh(false)
end

function GF:OnReset()
    self.preview = false
    self:Refresh(false)
end
