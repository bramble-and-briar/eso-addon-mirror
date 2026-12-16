TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Refresh = TacticalDisplay.Refresh or {}
local _Refresh = TacticalDisplay.Refresh

local _OpponentTable
local _HideAllOpponents = TacticalDisplay.Panel.HideAllOpponents
local _PinOpponent = TacticalDisplay.Panel.PinOpponent

local _LogDebug = TacticalDisplay.Utilities.LogDebug
local _LogInfo = TacticalDisplay.Utilities.LogInfo
local _LogError = TacticalDisplay.Utilities.LogError

local _debugLog -- boolean

-------------------------------------------------------------------------------
-- Group members
-------------------------------------------------------------------------------

local _groupMembers = {}

local function RefreshGroupMembers()
    local current = {}

    for i = 1, GetGroupSize() do
        local unitTag = GetGroupUnitTagByIndex(i)

        if unitTag and DoesUnitExist(unitTag) then
            local rawName = GetUnitName(unitTag)
            local name = zo_strformat(SI_PLAYER_NAME, rawName)
            current[name] = true
        end
    end

    for name in pairs(current) do
        if not _groupMembers[name] then
            _groupMembers[name] = true
            if _debugLog then
                _LogDebug(string.format("Added group member: %s", name))
            end
        end
    end

    for name in pairs(_groupMembers) do
        if not current[name] then
            _groupMembers[name] = nil
            if _debugLog then
                _LogDebug(string.format("Removed group member: %s", name))
            end
        end
    end
end

local REFRESH_GROUP_NAME = "TacticalDisplay_Refresh_GroupMembers"
local REFRESH_GROUP_DELAY_MS = 100

local _refreshGroupScheduled = false

local function DoRefreshGroup()
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_GROUP_NAME)
    _refreshGroupScheduled = false
    RefreshGroupMembers()
end

local function ScheduleRefreshGroup()
    if _refreshGroupScheduled then
        return
    end
    _refreshGroupScheduled = true

    EVENT_MANAGER:RegisterForUpdate(REFRESH_GROUP_NAME, REFRESH_GROUP_DELAY_MS, DoRefreshGroup)
end

-------------------------------------------------------------------------------
-- Battlegrounds
-------------------------------------------------------------------------------

local function OnBattlegroundGScoreboardUpdateRow(row)
    if not row or not row.data then
        return
    end

    local data = row.data
    if not data.characterName then
        return
    end

    local opponentKey = zo_strformat(SI_PLAYER_NAME, data.characterName)
    if _groupMembers[opponentKey] then
        return
    end

    local opponent = _OpponentTable[opponentKey]
    if opponent then
        if _debugLog then
            _LogDebug(string.format("Pin opponent: %s", opponentKey))
        end
        _PinOpponent(opponent)
    else
        _LogInfo(string.format("Cannot pin opponent: %s", opponentKey))
    end
end

local lastZoneId
local lastBgId

local function OnPlayerActivated(eventCode)
    local zoneIndex = GetUnitZoneIndex("player")
    local zoneId = GetZoneId(zoneIndex)
    local bgId = GetCurrentBattlegroundId()
    if zoneId ~= lastZoneId or bgId ~= lastBgId then
        if _debugLog then
            _LogDebug(string.format("Changed zone into %s", GetZoneNameByIndex(zoneIndex)))
        end
        _HideAllOpponents()
    end
    lastZoneId = zoneId
    lastBgId = bgId
end

-------------------------------------------------------------------------------
-- Public functions
-------------------------------------------------------------------------------

function _Refresh.Initialize(savedVars, debug)
    _debugLog = debug
    _OpponentTable = TacticalDisplay.Data.OpponentTable

    if ZO_Battleground_Scoreboard_Player_Row_Object then
        SecurePostHook(
            ZO_Battleground_Scoreboard_Player_Row_Object, "SetupOnAcquire",
            function(self, panel, poolKey, data)
                OnBattlegroundGScoreboardUpdateRow(self)
            end
        )
        SecurePostHook(
            ZO_Battleground_Scoreboard_Player_Row_Object, "UpdateRow",
            function(self)
                OnBattlegroundGScoreboardUpdateRow(self)
            end
        )
    else
        _LogError("failed to hook into battleground scoreboard")
    end
end

local PLAYER_ACTIVATED_NAME = "TacticalDisplay_Refresh_PlayerActivated"

local _isRefreshEnabled

function _Refresh.Enable()
    if _isRefreshEnabled then
        return
    end

    EVENT_MANAGER:RegisterForEvent(REFRESH_GROUP_NAME, EVENT_GROUP_MEMBER_JOINED, ScheduleRefreshGroup)
    EVENT_MANAGER:RegisterForEvent(REFRESH_GROUP_NAME, EVENT_GROUP_MEMBER_LEFT, ScheduleRefreshGroup)
    EVENT_MANAGER:RegisterForEvent(REFRESH_GROUP_NAME, EVENT_PLAYER_ACTIVATED, ScheduleRefreshGroup)
    EVENT_MANAGER:RegisterForEvent(PLAYER_ACTIVATED_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    _isRefreshEnabled = true
end

function _Refresh.Disable()
    if not _isRefreshEnabled then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(REFRESH_GROUP_NAME, EVENT_GROUP_MEMBER_JOINED)
    EVENT_MANAGER:UnregisterForEvent(REFRESH_GROUP_NAME, EVENT_GROUP_MEMBER_LEFT)
    EVENT_MANAGER:UnregisterForEvent(REFRESH_GROUP_NAME, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(PLAYER_ACTIVATED_NAME, EVENT_PLAYER_ACTIVATED)
    _isRefreshEnabled = false
end

function _Refresh.UpdateParameters(debug)
    _debugLog = debug
end
