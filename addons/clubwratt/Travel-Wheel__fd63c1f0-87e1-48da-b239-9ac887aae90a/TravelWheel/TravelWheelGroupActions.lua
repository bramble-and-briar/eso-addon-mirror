-- TravelWheelGroupActions.lua: Runs a group or instance action from its wheel
-- entry (TravelWheelActionUtils lists them). Each checks with the game first
-- and says on screen why it cannot be done; the calls are the ones the
-- game's own group menu makes, all open to add-ons.

local TravelWheelGroupActions = {}

local Alert = TravelWheel.Alert
local ActionUtils = TravelWheel.ActionUtils
local RideUtils = TravelWheel.RideUtils

-- How long Reset Dungeon waits between switching the difficulty over and back.
local RESET_SWITCH_BACK_MS = 250

---Who Travel to Group Leader goes to: the leader, or, leading a group of
---two, the other member.
---@return string|nil unitTag nil when there is nobody
---@return string who
local function LeaderOrPartner()
    if not IsUnitGroupLeader("player") then
        return GetGroupLeaderUnitTag(), "the group leader"
    end
    if GetGroupSize() == 2 then
        for index = 1, 2 do
            local unitTag = GetGroupUnitTagByIndex(index)
            if unitTag and not AreUnitsEqual(unitTag, "player") then
                return unitTag, "the other member"
            end
        end
    end
    return nil, "the group leader"
end

---@param action TravelWheelAction
---@return boolean sent
local function GoGroupLeader(action)
    local grouped = IsUnitGrouped("player")
    local unitTag, who = nil, "the group leader"
    if grouped then
        unitTag, who = LeaderOrPartner()
    end
    local blocked = ActionUtils.LeaderBlock({
        grouped = grouped,
        isLeader = unitTag == nil,
        who = who,
        online = unitTag ~= nil and unitTag ~= "" and IsUnitOnline(unitTag),
    })
    if not blocked then
        local canJump, result = CanJumpToGroupMember(unitTag)
        blocked = not canJump and RideUtils.JumpResultWords(result, who) or nil
    end
    if blocked then
        Alert(string.format("%s: %s", action.name, blocked))
        return false
    end
    -- By name, as the game's own prompt and menus do: BeamMeUp has reports of
    -- JumpToGroupLeader doing nothing.
    local zoneIndex = GetUnitZoneIndex(unitTag)
    return TravelWheel.RideActions.Start(action.name,
        { { name = GetUnitDisplayName(unitTag), source = "group", zoneId = zoneIndex and GetZoneId(zoneIndex) } }, nil)
end

---@param action TravelWheelAction
---@return boolean sent
local function GoLeaveInstance(action)
    if not CanExitInstanceImmediately() then
        Alert(string.format("%s: you are not in an instance you can leave", action.name))
        return false
    end
    ExitInstanceImmediately()
    return true
end

---@param action TravelWheelAction
---@return boolean sent
local function GoLeaveGroup(action)
    if not IsUnitGrouped("player") then
        Alert(string.format("%s: you are not in a group", action.name))
        return false
    end
    GroupLeave()
    return true
end

---Whether the dungeon difficulty may be changed now; says why not on screen.
---@param action TravelWheelAction
---@return boolean
local function CanChangeDifficulty(action)
    local canChange, reason = CanPlayerChangeGroupDifficulty()
    if canChange then
        return true
    end
    local words = GetString("SI_GROUPDIFFICULTYCHANGEREASON", reason)
    Alert(string.format("%s: %s", action.name, (words and words ~= "") and words or "the game will not change it now"))
    return false
end

---@param veteran boolean
---@return fun(action: TravelWheelAction): boolean
local function GoDifficulty(veteran)
    return function(action)
        if not CanChangeDifficulty(action) then
            return false
        end
        if IsGroupUsingVeteranDifficulty() == veteran then
            Alert(string.format("the dungeon difficulty is %s already", veteran and "Veteran" or "Normal"))
            return false
        end
        SetVeteranDifficulty(veteran)
        Alert(string.format("dungeon difficulty set to %s", veteran and "Veteran" or "Normal"))
        return true
    end
end

---@param action TravelWheelAction
---@return boolean sent
local function GoResetDungeon(action)
    if not CanChangeDifficulty(action) then
        return false
    end
    local veteran = IsGroupUsingVeteranDifficulty()
    SetVeteranDifficulty(not veteran)
    zo_callLater(function()
        SetVeteranDifficulty(veteran)
    end, RESET_SWITCH_BACK_MS)
    Alert(string.format("dungeon reset, still %s", veteran and "Veteran" or "Normal"))
    return true
end

local GO_BY_ACTION = {
    groupLeader = GoGroupLeader,
    leaveInstance = GoLeaveInstance,
    leaveGroup = GoLeaveGroup,
    normal = GoDifficulty(false),
    veteran = GoDifficulty(true),
    resetDungeon = GoResetDungeon,
}

---What an action entry does on the wheel.
---@param destination TravelWheelDestination kind "action"
---@return boolean sent
function TravelWheelGroupActions.Go(destination)
    local action = ActionUtils.Find(destination.action)
    local go = action and GO_BY_ACTION[action.id]
    if not go then
        Alert(string.format("%s: this action is not known to this version", destination.name))
        return false
    end
    return go(action)
end

TravelWheel.GroupActions = TravelWheelGroupActions
