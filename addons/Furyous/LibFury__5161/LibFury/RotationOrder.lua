-- The rotation bar: which of your own skills comes next, and the ones after it. Only the order is decided in this
-- file: it asks the game nothing and draws nothing. The fields of setup and state are in docs/CODE-NOTES.md.

local Roles = LibFury.Roles
local Rot = {}
Roles.Rotation = Rot

local DUE_MS = 1000             -- a timed skill comes up when this much of its time is left
local HEAVY_MS = 1500           -- how wide a heavy attack is drawn
local EXECUTE_SHARE = 0.25      -- an execute starts here when neither you nor the skill's text says so
local GROUP_PART = 3            -- before a swap a skill comes early with at most this part of its time left: a third
local MOST = 24                 -- never look further ahead than this many casts

Rot.HEAVY = { key = "heavy", heavy = true, busyMs = HEAVY_MS, where = {} }

local TIMED = { dot = true, buff = true }

-- "Only with a corpse up": such a skill counts only on the bar you are on, where the game shows the corpse, and only
-- while there is one. So the bar never asks for a swap to a skill that is then gone.
local function NoCorpse(state, skill)
    if not skill.onCorpse then return false end
    return skill.where[state.bar] == nil or (state.dark ~= nil and state.dark[skill.key] == true)
end

-- The first skill with this job that may be used now.
local function FirstOf(setup, job, May)
    for _, skill in ipairs(setup.skills) do
        if skill.job == job and May(skill) then return skill end
    end
end

-- Is the enemy low enough for your execute skill at this moment?
function Rot.InExecute(setup, state, at)
    local share = state.share
    if not share then return false end
    share = share - (state.fall or 0) * math.max(0, at - state.now)
    for _, skill in ipairs(setup.skills) do
        if skill.job == "execute" then
            local line = setup.executeShare or skill.line or EXECUTE_SHARE
            return share <= line
        end
    end
    return false
end

-- The timed skill that runs out soonest, once it is due. The kind you put first wins over the time left.
local function Due(setup, state, at, May)
    local best, bestLeft, bestFirst
    for _, skill in ipairs(setup.skills) do
        local left = (state.ends[skill.key] or 0) - at
        if TIMED[skill.job] and left <= DUE_MS and May(skill) then
            local first = skill.job == setup.first
            local better = not best or (first and not bestFirst) or (first == bestFirst and left < bestLeft)
            if better then best, bestLeft, bestFirst = skill, left, first end
        end
    end
    return best
end

-- Before a swap: the timed skill on the bar you are on that runs out within your seconds, so it needs no swap back.
-- Never with more than a third of its time left, or short ones would keep you on this bar for good.
local function BeforeSwap(setup, state, at, May)
    local best, bestLeft
    for _, skill in ipairs(setup.skills) do
        local left = (state.ends[skill.key] or 0) - at
        local line = math.min(setup.groupMs, (skill.dur or 0) / GROUP_PART)
        if TIMED[skill.job] and skill.where[state.bar] and left <= line and left < (bestLeft or math.huge) and May(skill) then
            best, bestLeft = skill, left
        end
    end
    return best
end

local function UltReady(setup, state, skill)
    if setup.ultAt == "off" then return false end
    return state.ult >= math.max(skill.cost or 0, setup.ultAt or 0)
end

local function ChargesFull(setup, state, skill)
    local charge = skill.charge
    return charge ~= nil and (state.charges[charge.key] or 0) >= (setup.chargesAt or charge.full)
end

-- Does a builder still have something to build? Up to what your spender waits for, or all the charges without one.
local function Wanting(setup, state, skill)
    local builds = skill.builds
    if not builds then return false end
    local want = builds.most
    for _, other in ipairs(setup.skills) do
        local charge = other.job == "charge" and other.charge
        if charge and charge.key == builds.key then want = setup.chargesAt or charge.full end
    end
    return (state.charges[builds.key] or 0) < want
end

-- Is the resource a builder is for under its line? Not while an earlier cast of it still runs.
local function RunsDry(state, skill, at)
    if (state.ends[skill.key] or 0) > at then return false end
    local refill = skill.refill
    local magicka, stamina = state.magicka or 1, state.stamina or 1
    if refill.pool == "magicka" then return magicka < refill.share end
    if refill.pool == "stamina" then return stamina < refill.share end
    return math.min(magicka, stamina) < refill.share
end

-- What goes before the order, in a fight or not: a heal, a resource builder, a toggle that is off. A toggle counts only
-- on the bar you are on: one that sits on a single bar goes off with every swap.
local function Urgent(setup, state, at, Usable)
    local heal = state.low and FirstOf(setup, "heal", Usable)
    if heal then return heal, "heal" end
    local refill = FirstOf(setup, "refill", function(skill) return Usable(skill) and RunsDry(state, skill, at) end)
    if refill then return refill, "refill" end
    local toggle = FirstOf(setup, "toggle", function(skill)
        return Usable(skill) and state.on ~= nil and not state.on[skill.key] and skill.where[state.bar] ~= nil
    end)
    if toggle then return toggle, "toggle" end
end

-- Before the fight: only the buffs that don't run.
local function BeforeFight(setup, state, at, May)
    if not setup.beforePull then return nil end
    return Due(setup, state, at, function(skill) return skill.job == "buff" and May(skill) end)
end

-- The order in a fight, whichever bar a skill is on.
local function InFight(setup, state, at, Usable, May, executing)
    local due = Due(setup, state, at, May)
    if due then return due, "due" end
    local ult = FirstOf(setup, "ult", function(skill) return May(skill) and UltReady(setup, state, skill) end)
    if ult then return ult, "ult" end
    local spender = FirstOf(setup, "charge", function(skill) return May(skill) and ChargesFull(setup, state, skill) end)
    if spender then return spender, "charge" end
    local execute = executing and FirstOf(setup, "execute", Usable)
    if execute then return execute, "execute" end
    local builder = FirstOf(setup, "build", function(skill) return May(skill) and Wanting(setup, state, skill) end)
    if builder then return builder, "build" end
    local filler = FirstOf(setup, "spam", May) or FirstOf(setup, "build", May)
    if filler then return filler, "spam" end
    return state.dry and Rot.HEAVY or nil, "heavy"
end

-- The next skill at a moment. state.low = your health is under your line; state.opener = the place in your opener.
function Rot.Pick(setup, state, at)
    local function Usable(skill)
        if skill.shut and not state.made then return false end
        if state.onlyBar and not skill.where[state.onlyBar] then return false end
        if NoCorpse(state, skill) then return false end
        return not (state.broke and state.broke[skill.key])
    end
    local first, why = Urgent(setup, state, at, Usable)
    if first then return first, why end
    local step = setup.opener[state.opener]
    if step and Usable(step) then return step, "opener" end
    if not state.combat then return BeforeFight(setup, state, at, Usable), "before" end
    local executing = Rot.InExecute(setup, state, at)
    local function May(skill) return Usable(skill) and (not executing or skill.also == true) end
    local skill, reason = InFight(setup, state, at, Usable, May, executing)
    local swaps = skill and not skill.heavy and not skill.where[state.bar]
    local early = swaps and (setup.groupMs or 0) > 0 and BeforeSwap(setup, state, at, May)
    if early then return early, "due" end
    return skill, reason
end

-- The skill that is next now. It is chosen for the moment you could cast it (state.since), not for this one: when you
-- are late, more timed skills come due, and the bar must not change its mind while you reach for the key.
function Rot.Next(setup, state, at) return Rot.Pick(setup, state, state.since or at) end

local CALM = { before = true, heal = true, refill = true, toggle = true }     -- none of these starts a fight

-- What a cast changes, as far as it can be known ahead.
local function After(state, skill, at, why)
    if why == "heal" then state.low = false end
    if why == "refill" then state.magicka, state.stamina = nil, nil end
    if why == "toggle" then state.on[skill.key] = true end
    if why == "opener" then state.opener = state.opener + 1 end
    if skill.dur and skill.dur > 0 then state.ends[skill.key] = at + skill.dur end
    if skill.job == "ult" then state.ult = 0 end
    if skill.charge then state.charges[skill.charge.key] = 0 end
    if skill.onCorpse then state.dark[skill.key] = true end      -- it used the corpse up
    local builds = skill.builds
    if builds then
        state.charges[builds.key] = math.min(builds.most, (state.charges[builds.key] or 0) + (builds.count or 1))
    end
    state.combat = state.combat or not CALM[why]
    state.broke, state.dry = nil, nil       -- what you can pay later is not known
end

local function CopyOf(list)
    local copy = {}
    for key, value in pairs(list) do copy[key] = value end
    return copy
end

-- The bar a skill is cast from: the one you are on when it is there too.
function Rot.BarOf(skill, bar)
    if skill.heavy or skill.where[bar] then return bar end
    return (next(skill.where))
end

-- The next casts from `at` until `untilMs`: { { skill, at, why, bar, swap, step } }, times in ms.
-- A stretch with nothing to cast is left out: the next timed skill then stands where it is due.
function Rot.Ahead(setup, state, at, untilMs)
    local sim = CopyOf(state)
    sim.ends, sim.charges, sim.on = CopyOf(state.ends), CopyOf(state.charges), state.on and CopyOf(state.on)
    sim.dark = CopyOf(state.dark or {})
    local list, bar = {}, state.bar
    for _ = 1, MOST do
        if at > untilMs then break end
        local skill, why = (#list == 0 and Rot.Next or Rot.Pick)(setup, sim, at)
        if skill then
            local from = Rot.BarOf(skill, bar)
            list[#list + 1] = { skill = skill, at = at, why = why, bar = from, swap = from ~= bar,
                step = why == "opener" and sim.opener or nil }
            bar, sim.bar = from, from
            After(sim, skill, at, why)
            at = at + skill.busyMs
        else
            at = Rot.NextDue(setup, sim, at)
            if not at then break end
        end
    end
    return list
end

-- When the next timed skill comes up, or nil. In the execute only the skills you added count.
function Rot.NextDue(setup, state, at)
    local executing = state.combat and Rot.InExecute(setup, state, at)
    local soonest
    for _, skill in ipairs(setup.skills) do
        local counts = TIMED[skill.job] and (not executing or skill.also)
            and (state.combat or (setup.beforePull and skill.job == "buff"))
            and not (state.onlyBar and not skill.where[state.onlyBar]) and not NoCorpse(state, skill)
        local due = counts and (state.ends[skill.key] or 0) - DUE_MS
        if due and due > at and due < (soonest or math.huge) then soonest = due end
    end
    return soonest
end

-- May this key be held back? The skill that is next, and what must always work, never is.
local ALWAYS = { ult = true, toggle = true, heal = true, refill = true, never = true }
Rot.ALWAYS = ALWAYS
function Rot.NotDue(setup, state, skill, at)
    if ALWAYS[skill.job] or skill.free then return false end
    local up = Rot.Next(setup, state, at)
    return up ~= nil and not up.heavy and up.key ~= skill.key
end
