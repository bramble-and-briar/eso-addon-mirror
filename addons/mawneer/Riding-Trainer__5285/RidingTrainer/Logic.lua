-- What to train and how much gold it takes. Pure Lua: no game calls.
--
-- stats = { speed = { cur, max }, stamina = { cur, max }, carry = { cur, max } }

local NS = RidingTrainer
NS.Logic = {}
local Logic = NS.Logic

Logic.SKILLS = { "carry", "speed", "stamina" }

-- The skill orders offered in the settings.
Logic.ORDERS = {
    "carry-speed-stamina", "carry-stamina-speed",
    "speed-carry-stamina", "speed-stamina-carry",
    "stamina-carry-speed", "stamina-speed-carry",
}

-- The first skill of the order that is not at its cap; nil when all are.
function Logic.Next(stats, order)
    for skill in order:gmatch("%a+") do
        local s = stats[skill]
        if s and s.cur < s.max then return skill end
    end
    return nil
end

-- A lesson goes into one skill, so points past a skill's cap are lost: count skill by skill.
function Logic.Lessons(stats, perLesson)
    local n = 0
    for _, skill in ipairs(Logic.SKILLS) do
        local s = stats[skill]
        n = n + math.ceil(math.max(0, s.max - s.cur) / math.max(1, perLesson))
    end
    return n
end

-- Gold the character should leave the bank with. mode: "all" | "one" | "none".
function Logic.GoldWanted(mode, lessons, cost)
    if mode == "all" then return lessons * cost end
    if mode == "one" then return math.min(lessons, 1) * cost end
    return 0
end

-- Gold to take out: only what is missing, and no more than the bank can give.
function Logic.Withdrawal(wanted, carried, available)
    return math.max(0, math.min(wanted - carried, available))
end
