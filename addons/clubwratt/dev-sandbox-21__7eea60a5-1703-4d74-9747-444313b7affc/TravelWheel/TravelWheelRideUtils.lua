-- TravelWheelRideUtils.lua: Pure: what a refusal of a trip to another player
-- means, and the words for one that cannot be made.

local TravelWheelRideUtils = {}

---A set of the game's constants by name: one this client does not have is left out.
---@param names string[]
---@return table<integer, boolean>
local function Constants(names)
    local set = {}
    for _, name in ipairs(names) do
        local value = rawget(_G, name)
        if value ~= nil then
            set[value] = true
        end
    end
    return set
end

-- Refusals that are about the player travelled to (in a loading screen, gone
-- offline, in a full instance): another player in the zone may still do.
local TARGET_SOCIAL_ERRORS = Constants({
    "SOCIAL_RESULT_NO_LOCATION",
    "SOCIAL_RESULT_CHARACTER_NOT_FOUND",
    "SOCIAL_RESULT_ACCOUNT_OFFLINE",
    "SOCIAL_RESULT_CANT_JUMP_INVALID_TARGET",
    "SOCIAL_RESULT_CANT_JUMP_TARGET_PREVIEWING_HOUSE",
    "SOCIAL_RESULT_DESTINATION_FULL",
})
local TARGET_JUMP_FAILURES = Constants({
    "JUMP_RESULT_JUMP_FAILED",
    "JUMP_RESULT_JUMP_FAILED_INSTANCE_FULL",
    "JUMP_RESULT_JUMP_FAILED_INSTANCE_CAP_REACHED",
    "JUMP_RESULT_JUMP_FAILED_NO_SOCIAL",
})

---@param reason integer SocialActionResult
---@return boolean
function TravelWheelRideUtils.IsTargetSocialError(reason)
    return TARGET_SOCIAL_ERRORS[reason] == true
end

---@param reason integer JumpResult
---@return boolean
function TravelWheelRideUtils.IsTargetJumpFailure(reason)
    return TARGET_JUMP_FAILURES[reason] == true
end

---The game's reason a jump to a player fails, in plain words.
---@param result integer|nil JumpToPlayerResult
---@param who string "the group leader", a friend's name
---@return string
function TravelWheelRideUtils.JumpResultWords(result, who)
    local formats = {
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_SOLO_ZONE") or -1] = "%s is somewhere only they can be",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_ZONE_COLLECTIBLE_LOCKED") or -2] = "you do not have the zone %s is in",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_PLAYER_DIFFICULTY_LOCKED") or -3] = "you have not unlocked the difficulty %s is in",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_CROSS_ALLIANCE_LOCKED") or -4] = "%s is in a campaign of another alliance",
        [rawget(_G, "JUMP_TO_PLAYER_RESULT_PLAYER_OFFLINE") or -5] = "%s is offline",
    }
    return string.format(formats[result] or "the game cannot take you to %s from here", who)
end

TravelWheel.RideUtils = TravelWheelRideUtils
