-- The rotation bar: a preview without a fight. A made-up enemy loses its health in a minute and your own skills are
-- cast at the right moment, so you see what your setup does before you try it.

local Rot = LibFury.Roles.Rotation

local FIGHT_MS = 60000          -- the made-up enemy lives this long
local ULT_SECOND = 8            -- ultimate gained a second
local MISS_EVERY = 7            -- every so many casts one light attack is left out, to show the mark
local LATE_EVERY, LATE_MS = 9, 400
local KEEP_PAST = 12
local POTION_MS = 45000         -- between two potions
local PAUSE_MS = 1000           -- the short wait after a skill, no potion goes off in it
local OFFER_EVERY, OFFER_AT, OFFER_MS = 15000, 5000, 3000       -- a made-up synergy: how often, when, how long
local OFFER_ICON = "/esoui/art/icons/ability_undaunted_004.dds"

local Preview = {}
Preview.__index = Preview

-- wolf = with the werewolf bar
function Rot.NewPreview(now, wolf) return setmetatable({ startAt = now, wolf = wolf == true }, Preview):Restart(now) end

function Preview:Restart(now)
    self.startAt, self.readyAt, self.n, self.casts, self.step, self.slips = now, now + 1000, 0, {}, 1, 0
    self.potionAt, self.pauseEnds = now, now
    self.made = { now = now, combat = true, ends = {}, charges = {}, on = {}, ult = 0, opener = 1, share = 1, fall = 1 / FIGHT_MS,
        bar = self.wolf and HOTBAR_CATEGORY_WEREWOLF or HOTBAR_CATEGORY_PRIMARY, made = true }
    return self
end

function Preview:Read(setup, now)
    if now - self.startAt >= FIGHT_MS then self:Restart(now) end
    local state = self.made
    state.ult = math.min(500, state.ult + ULT_SECOND * (now - state.now) / 1000)
    state.now, state.share, state.opener = now, 1 - (now - self.startAt) / FIGHT_MS, self.step
    local late = self.n > 0 and self.n % LATE_EVERY == 0 and LATE_MS or 0
    if now >= self.readyAt + late then self:Cast(setup, now) end
    return state
end

function Preview:Cast(setup, now)
    local state = self.made
    local skill = Rot.Pick(setup, state, now)
    if not skill then return end
    local before, bar = self.casts[1], Rot.BarOf(skill, state.bar)
    self.n = self.n + 1
    local place
    self.step, place, self.slips = Rot.OpenerAfter(setup.opener, self.step, self.slips, skill.key)
    table.insert(self.casts, 1, { skill = skill, at = now, bar = bar, swap = before ~= nil and bar ~= before.bar, step = place,
        lost = before and math.max(0, now - self.readyAt) or 0, light = self.n % MISS_EVERY == 0 and "notPressed" or "hit" })
    self.casts[KEEP_PAST + 1] = nil
    state.bar, self.readyAt, self.pauseEnds = bar, now + skill.busyMs, now + PAUSE_MS
    if self.potionAt <= now then self.potionAt = now + POTION_MS end
    if skill.dur > 0 then state.ends[skill.key] = now + skill.dur end
    if skill.job == "ult" then state.ult = 0 end
    if skill.job == "toggle" then state.on[skill.key] = true end
    if skill.charge then state.charges[skill.charge.key] = 0 end
    local builds = skill.builds
    if builds then state.charges[builds.key] = math.min(builds.most, (state.charges[builds.key] or 0) + 1) end
end

function Preview:Extras(now, look)
    local list, into = {}, (now - self.startAt) % OFFER_EVERY
    if look.synergy and into >= OFFER_AT and into < OFFER_AT + OFFER_MS then
        list[1] = { what = "synergy", name = GetString(SI_BINDING_NAME_USE_SYNERGY), icon = OFFER_ICON, at = now }
    end
    local potion = look.potion and Rot.Track.Potion(now)
    if potion then
        potion.due = math.max(now, self.potionAt)
        potion.at = math.max(potion.due, self.pauseEnds)
        list[#list + 1] = potion
    end
    return list
end

function Preview:ReadyAt(now) return math.max(self.readyAt, now) end
function Preview:Lost(now) return math.max(0, now - self.readyAt) end
