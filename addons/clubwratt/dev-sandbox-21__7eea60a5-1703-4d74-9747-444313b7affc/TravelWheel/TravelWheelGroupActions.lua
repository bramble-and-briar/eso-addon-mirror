-- TravelWheelGroupActions.lua: Runs a group or instance action from its wheel
-- entry (TravelWheelActionUtils lists them). Each checks with the game first
-- and says on screen why it cannot be done; the calls are the ones the
-- game's own group menu makes, all open to add-ons.

local TravelWheelGroupActions = {}

local Alert = TravelWheel.Alert
local ActionUtils = TravelWheel.ActionUtils

-- How long Reset Dungeon waits between switching the difficulty over and back.
local RESET_SWITCH_BACK_MS = 250

---The game's reason a jump to a group member fails, in plain words.
---@param result integer JumpToPlayerResult
---@return string
local function JumpResultWords(result)
    local words = {
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_SOLO_ZONE") or -1] = "the group leader is somewhere only they can be",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_ZONE_COLLECTIBLE_LOCKED") or -2] = "you do not have the zone the group leader is in",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_PLAYER_DIFFICULTY_LOCKED") or -3] = "you have not unlocked the group leader's difficulty",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_CROSS_ALLIANCE_LOCKED") or -4] = "the group leader is in a campaign of another alliance",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_PLAYER_OFFLINE") or -5] = "the group leader is offline",
    }
    return words[result] or "the game cannot take you to the group leader from here"
end

---@param action TravelWheelAction
---@return boolean sent
local function GoGroupLeader(action)
    local grouped = IsUnitGrouped("player")
    local leaderTag = grouped and GetGroupLeaderUnitTag() or nil
    local canJump, result = false, nil
    if leaderTag and leaderTag ~= "" and not IsUnitGroupLeader("player") then
        canJump, result = CanJumpToGroupMember(leaderTag)
    end
    local blocked = ActionUtils.LeaderBlock({
        grouped = grouped,
        isLeader = IsUnitGroupLeader("player"),
        leaderOnline = leaderTag ~= nil and leaderTag ~= "" and IsUnitOnline(leaderTag),
        canJump = canJump,
    })
    if blocked then
        if blocked == "the game cannot take you to the group leader from here" and result then
            blocked = JumpResultWords(result)
        end
        Alert(string.format("%s: %s", action.name, blocked))
        return false
    end
    Alert(string.format("travelling to %s", GetUnitDisplayName(leaderTag) or "the group leader"))
    JumpToGroupLeader()
    return true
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
