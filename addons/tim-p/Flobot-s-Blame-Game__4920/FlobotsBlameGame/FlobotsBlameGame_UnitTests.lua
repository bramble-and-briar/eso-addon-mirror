-- Flobot's Blame Game release unit tests, run by the Debug Key.
FlobotsBlameGame = FlobotsBlameGame or {}
local this = FlobotsBlameGame
this.UnitTests = this.UnitTests or {}

local function IsNonEmptyString(value)
    return type(value) == "string" and value ~= ""
end

local generationIterations = 200

local testCases = {
    {
        name = "player reasons are non-empty text",
        run = function()
            if #this.playerReasons == 0 then return false end
            for _, reason in ipairs(this.playerReasons) do
                if not IsNonEmptyString(reason) then return false end
            end
            return true
        end,
    },
    {
        name = "every external factor has a name and reasons",
        run = function()
            if #this.externalFactors == 0 then return false end
            for _, factor in ipairs(this.externalFactors) do
                if not IsNonEmptyString(factor.name) or #factor.reasons == 0 then return false end
                for _, reason in ipairs(factor.reasons) do
                    if not IsNonEmptyString(reason) then return false end
                end
            end
            return true
        end,
    },
    {
        name = "player blame chance is a probability",
        run = function()
            local chance = this.constants.PLAYER_BLAME_CHANCE
            return type(chance) == "number" and chance >= 0 and chance <= 1
        end,
    },
    {
        name = "generated blame always has a target and a reason",
        run = function()
            for _ = 1, generationIterations do
                local target, reason = this.GenerateBlame()
                if not IsNonEmptyString(target) or not IsNonEmptyString(reason) then return false end
            end
            return true
        end,
    },
    {
        name = "only one of the player's unit tags counts for a death, and every other group member's does",
        run = function()
            local playerTags = this.IsAnnouncedUnit("player") and 1 or 0
            for i = 1, GetGroupSize() do
                local unitTag = GetGroupUnitTagByIndex(i)
                local isPlayer = AreUnitsEqual(unitTag, "player")
                local isAnnounced = this.IsAnnouncedUnit(unitTag)
                if isPlayer and isAnnounced then playerTags = playerTags + 1 end
                if not isPlayer and not isAnnounced then return false end
            end
            return playerTags == 1
        end,
    },
    {
        name = "time formatting covers seconds, minutes and both",
        run = function()
            local format = this.Utils.FormatTime
            return format(59.9) == "59s" and format(60) == "1m" and format(125) == "2m 5s"
        end,
    },
}

local performanceIterations = 1000
local performanceLimitMilliseconds = 100

function this.UnitTests.ReleaseSuite()
    local passed = 0

    for _, testCase in ipairs(testCases) do
        if testCase.run() then
            passed = passed + 1
        else
            d("FlobotsBlameGame test failed: " .. testCase.name)
        end
    end

    local startedAt = GetGameTimeMilliseconds()
    for _ = 1, performanceIterations do
        this.GenerateBlame()
    end
    local elapsedMilliseconds = GetGameTimeMilliseconds() - startedAt
    if elapsedMilliseconds <= performanceLimitMilliseconds then
        passed = passed + 1
    else
        d("FlobotsBlameGame test failed: blame generation performance (" .. elapsedMilliseconds .. " ms)")
    end

    return passed, #testCases + 1
end
