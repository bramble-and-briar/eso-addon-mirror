-- What to train and how much gold it takes. No game calls but the texts (NS.Say).
--
-- stats = { speed = { cur, max }, stamina = { cur, max }, carry = { cur, max } }

local NS = RidingTrainer
NS.Logic = {}
local Logic = NS.Logic

Logic.SKILLS = { "carry", "speed", "stamina" }

-- An order is saved as "carry-speed-stamina". The skill at a position of it.
local function split(order)
    local skills = {}
    for skill in order:gmatch("%a+") do skills[#skills + 1] = skill end
    return skills
end
function Logic.At(order, position) return split(order)[position] end

-- The order with the skill moved to the position; the one that was there takes its place.
function Logic.Place(order, position, skill)
    local skills = split(order)
    for i, other in ipairs(skills) do
        if other == skill then skills[i], skills[position] = skills[position], skill break end
    end
    return table.concat(skills, "-")
end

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

local ALERT_NAMES = 3

-- "A", "A and B", "A, B and C", "A, B, C and 2 more"
local function joinNames(names)
    local parts = {}
    for i = 1, math.min(#names, ALERT_NAMES) do parts[i] = names[i] end
    if #names > ALERT_NAMES then parts[#parts + 1] = NS.Say("more", #names - ALERT_NAMES) end
    if #parts == 1 then return parts[1] end
    return NS.Say("listEnd", table.concat(parts, NS.Text.comma, 1, #parts - 1), parts[#parts])
end

-- The login alert's large and small lines; nil when no lesson is ready. lesson: what this character
-- can train, or nil; others: names of the other characters with a lesson ready.
function Logic.Alert(lesson, others)
    if lesson then
        return NS.Say("alertThis"), #others == 0 and lesson or NS.Say("alertAlso", joinNames(others))
    end
    if #others == 0 then return nil end
    if #others == 1 then return NS.Say("alertOther"), others[1] end
    return NS.Say("alertOthers", #others), joinNames(others)
end
