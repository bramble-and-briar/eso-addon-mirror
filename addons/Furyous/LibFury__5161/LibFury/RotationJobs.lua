-- The rotation bar: the job of each of your skills. A skill gets a first guess from its own text; what you choose is
-- kept by skill, so one that leaves your bars and comes back has its old job again.

local Rot = LibFury.Roles.Rotation

-- The jobs in the order of the list.
Rot.JOBS = { "dot", "spam", "execute", "buff", "build", "charge", "ult", "toggle", "heal", "refill",
    "never" }
Rot.OPENER_MOST = 12

-- A first guess. facts: ult, toggle, charge, builds, line, enemy (its text is about an enemy), heals, overTime, dur, channeled.
function Rot.Guess(facts)
    if facts.ult then return "ult" end
    if facts.toggle then return "toggle" end
    if facts.charge then return "charge" end
    if facts.line then return "execute" end
    if facts.heals and not facts.enemy then return "heal" end
    if facts.dur > 0 and not facts.channeled then
        return facts.enemy and facts.overTime and "dot" or "buff"
    end
    if facts.builds then return "build" end
    return facts.enemy and "spam" or "never"
end

-- Why a skill can't have a job: "timer", "charges", "builds", "ultimate" or nil when it can.
-- Any skill may be a toggle: the game does not mark every one (a scribed banner).
function Rot.Refuses(skill, job)
    if job == "never" then return nil end
    if (skill.ult == true) ~= (job == "ult") then return "ultimate" end
    if (job == "dot" or job == "buff") and skill.dur <= 0 then return "timer" end
    if job == "charge" and not skill.charge then return "charges" end
    if job == "build" and not skill.builds then return "builds" end
    return nil
end

function Rot.NewSaved()
    return { jobs = {}, order = {}, also = {}, free = {}, seconds = {}, refill = {}, opener = {} }
end

-- When a resource builder comes up: which resource ("any", "magicka", "stamina") and under how many percent.
Rot.REFILL = "any30"
local function RefillOf(saved, key)
    local pool, percent = string.match(saved.refill and saved.refill[key] or Rot.REFILL, "^(%a+)(%d+)$")
    return { pool = pool, share = tonumber(percent) / 100 }
end

local function PlaceOf(order, key)
    for place, other in ipairs(order) do
        if other == key then return place end
    end
end

-- Gives every skill on your bars its job. Returns the new ones that were guessed.
function Rot.Learn(saved, skills, Facts)
    local fresh = {}
    for _, skill in ipairs(skills) do
        if not saved.jobs[skill.key] then
            local job = skill.preset or Rot.Guess(Facts(skill))
            saved.jobs[skill.key] = Rot.Refuses(skill, job) and "never" or job
            if not skill.preset then fresh[#fresh + 1] = skill end
        end
        if not PlaceOf(saved.order, skill.key) then saved.order[#saved.order + 1] = skill.key end
    end
    return fresh
end

-- What the order is made from: your skills in your order, with what you chose for each.
function Rot.Setup(saved, skills, options)
    local setup = { skills = {}, opener = {} }
    for name, value in pairs(options) do setup[name] = value end
    local byKey = {}
    for _, skill in ipairs(skills) do byKey[skill.key] = skill end
    for _, key in ipairs(saved.order) do
        local skill = byKey[key]
        if skill then
            local seconds = saved.seconds[key]
            skill.job, skill.also, skill.free = saved.jobs[key], saved.also[key], saved.free[key]
            skill.onCorpse = saved.corpse ~= nil and saved.corpse[key] == true
            skill.refill = skill.job == "refill" and RefillOf(saved, key) or nil
            skill.dur = seconds and seconds * 1000 or skill.ownDur
            setup.skills[#setup.skills + 1] = skill
        end
    end
    for _, key in ipairs(saved.opener) do
        if byKey[key] then setup.opener[#setup.opener + 1] = byKey[key] end
    end
    setup.byKey = byKey
    return setup
end

-- A job for a skill; before = the skill it goes in front of, or nil for the end. Returns why not, or nil.
function Rot.SetJob(saved, skill, job, before)
    local why = Rot.Refuses(skill, job)
    if why then return why end
    local key = skill.key
    if saved.jobs[key] ~= job then saved.also[key] = nil end
    saved.jobs[key] = job
    if before == key then return nil end
    table.remove(saved.order, PlaceOf(saved.order, key))
    table.insert(saved.order, before and PlaceOf(saved.order, before) or #saved.order + 1, key)
    return nil
end

-- Which skills are also cast during the execute. These jobs have no use for it.
local NO_ALSO = { execute = true, toggle = true, heal = true, refill = true, never = true }
Rot.NO_ALSO = NO_ALSO
function Rot.SetAlso(saved, key, also)
    if NO_ALSO[saved.jobs[key]] then return false end
    saved.also[key] = also or nil
    return true
end

-- Which skills wait for a corpse. Offered for one whose text speaks of a corpse, or that has it on.
function Rot.MayWait(saved, skill)
    if saved.corpse and saved.corpse[skill.key] then return true end
    return skill.corpse == true and skill.job ~= "never" and skill.job ~= "toggle" and skill.job ~= "ult"
end
function Rot.SetCorpse(saved, key, on)
    saved.corpse = saved.corpse or {}
    saved.corpse[key] = on or nil
end

-- Puts your skills in the order of a value (your damage per cast), the highest first.
function Rot.SortBy(saved, values)
    local place = {}
    for i, key in ipairs(saved.order) do place[key] = i end
    table.sort(saved.order, function(a, b)
        local x, y = values[a] or 0, values[b] or 0
        if x ~= y then return x > y end
        return place[a] < place[b]
    end)
end

-- The opener after a cast: the next step, and the place of this cast in it (nil when it was no part of it). A step
-- you skipped is left behind; after two casts that are no part of it the opener is over.
local OPENER_SLIPS = 2
function Rot.OpenerAfter(opener, step, slips, key)
    if step > #opener then return step, nil, slips end
    for place = step, #opener do
        if opener[place].key == key then return place + 1, place, 0 end
    end
    slips = slips + 1
    if slips >= OPENER_SLIPS then return #opener + 1, nil, slips end
    return step, nil, slips
end
