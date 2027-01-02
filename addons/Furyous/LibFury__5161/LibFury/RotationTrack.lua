-- The rotation bar: what the game says right now, for the order. Your skills and their timers, charges, ultimate,
-- health, light attacks and bashes, and whether the enemy can be hurt. Everything stops with Track.Run(false).

local L = LibFury
local Roles = L.Roles
local FR, S, Ch, Rot = L.Fight, Roles.Skills, Roles.Charges, Roles.Rotation
local Track = {}
Rot.Track = Track

local NAME = "LibFury_Rotation"
local LOOK_MS = 100             -- between two looks at timers and health
local TOLD_MS = 900             -- charges show up to half a second after the cast that changes them
local STAY_MS = 4000            -- what the bar asks for stays this long while you are late with it
local TELL_MS = 700             -- a timer has to be gone this long before its effect counts as over
local TREND_MS = 8000           -- how fast the enemy falls is taken over this long
local IMMUNE_MS = 1000          -- a light attack the enemy was immune to tells it for this long
local KEEP_PAST = 20            -- casts kept for the past side of the bar
local GCD_MS = 1000
local LOCKED_MS = 3000          -- the game also locks your bar for a moment after every swap: that is no one-bar build
local LIGHT_SLOT = 1
local WHEEL, WOLF = HOTBAR_CATEGORY_QUICKSLOT_WHEEL, HOTBAR_CATEGORY_WEREWOLF

local HasWord, Plain = L.Text.HasWord, L.Text.Plain
local light = Rot.NewLight()
local casts, castAt, shown = {}, {}, {}
local readyAt, bashed, immuneUntil, openerAt = 0, false, 0, 1
local pauseEnds = 0              -- when the short wait after your last skill is over
local trend = {}
local running = false
local state = { ends = {}, charges = {}, on = {}, dark = {}, ult = 0, opener = 1, combat = false, bar = HOTBAR_CATEGORY_PRIMARY }
Track.casts, Track.state = casts, state

-- Your skills

local GROUND
local function IsGround(id)
    GROUND = GROUND or GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_GROUND)
    return GetAbilityTargetDescription(id, nil, "player") == GROUND
end

local function NewSkill(sk, id, slot, bar)
    local info, toggle = S.Info(sk, id, slot), IsAbilityDurationToggled(id, "player") == true
    local dur = toggle and 0 or info.dur
    local skill = { key = id, name = info.name, icon = info.icon, where = {}, dur = dur, ownDur = dur, toggle = toggle,
        busyMs = info.busyMs, line = info.line and info.line / 100, ult = info.ult, channeled = info.channeled,
        charge = Ch.SpendBy(id), builds = Ch.BuildBy(id), ground = IsGround(id),
        corpse = HasWord(zo_strlower(Plain(GetAbilityDescription(id, nil, "player"))), SI_LIBFURY_MATCH_CORPSE) }
    if info.ult then skill.cost = GetSlotAbilityCost(slot, COMBAT_MECHANIC_FLAGS_ULTIMATE, bar) end
    return skill
end
Track.NewSkill = NewSkill

-- The skills on both bars, each once: { key, name, icon, where = { [bar] = slot }, ... }.
Track.Skills = L.Loadout.Cached(function()
    local sk, list, byKey = S.Cached(), {}, {}
    L.Loadout.EachSkill(function(id, slot, bar)
        local skill = byKey[id]
        if not skill then
            skill = NewSkill(sk, id, slot, bar)
            byKey[id], list[#list + 1] = skill, skill
        end
        skill.where[bar] = skill.where[bar] or slot
    end)
    return list
end)

-- What the first guess of a skill's job is made from.
function Track.Facts(skill)
    local low = zo_strlower(Plain(GetAbilityDescription(skill.key, nil, "player")))
    local facts = { ult = skill.ult, toggle = skill.toggle, charge = skill.charge, builds = skill.builds,
        line = skill.line, dur = skill.ownDur, channeled = skill.channeled, enemy = HasWord(low, SI_LIBFURY_MATCH_ENEMY),
        heals = S.Kinds(skill.key) ~= nil, overTime = S.OverTime(low) }
    return facts
end

-- Reading the game

-- When a skill's effect ends. It counts from your key: a trap has to arm and other skills land late, and until then
-- the game shows no timer, the one of the cast before, or a short one. Once it shows this cast's own timer (one that
-- ends in the second half of the skill's time or later), that one counts, also when it is gone early.
local function EndOf(skill, saved, now)
    local key = skill.key
    local cast = castAt[key]
    local own = cast and skill.dur > 0 and cast + skill.dur or 0
    if saved.seconds[key] then return own end
    local left = 0
    for bar, slot in pairs(skill.where) do left = math.max(left, GetActionSlotEffectTimeRemaining(slot, bar)) end
    if not cast then return left > 0 and now + left or 0 end
    if left > 0 and now + left >= own - skill.dur / 2 then shown[key] = { at = now, ends = now + left } end
    local seen = shown[key]
    if not seen then return own end
    return now - seen.at > TELL_MS and math.min(seen.at, seen.ends) or seen.ends
end

-- Can you pay for a skill? The game's own answer counts only for the bar you are on: for the other one it can say no
-- although you have plenty (seen for all of a bar, until it was swapped to). There the cost is held against what you have.
local POOLS = { COMBAT_MECHANIC_FLAGS_MAGICKA, COMBAT_MECHANIC_FLAGS_STAMINA }
local function CanPay(skill)
    local here = skill.where[state.bar]
    if here then return not ActionSlotHasCostFailure(here, state.bar) end
    local bar, slot = next(skill.where)
    for _, power in ipairs(POOLS) do
        if GetSlotAbilityCost(slot, power, bar) > GetUnitPower("player", power) then return false end
    end
    return true
end

-- A skill that takes a corpse can't be cast without one. The game answers that only for the bar you are on.
local function NoCorpse(skill)
    local slot = skill.where[state.bar]
    return slot ~= nil and skill.corpse and ActionSlotHasNonCostStateFailure(slot, state.bar)
end

-- "Only with a corpse up": the game lights the button while a corpse is there, and tells it only for the bar you are
-- on. Just after its key it counts as dark: the game needs a moment to see that the corpse is used up.
local function IsDark(skill, now)
    if now - (castAt[skill.key] or -TELL_MS) < TELL_MS then return true end
    local slot = skill.where[state.bar]
    return slot == nil or not ActionSlotHasActivationHighlight(slot, state.bar)
end

-- Skills you want to cast all the time. Only when one of these can't be paid does a heavy attack help: an ultimate
-- that is not full yet says nothing about your resources.
local STEADY = { dot = true, buff = true, spam = true, build = true, charge = true, execute = true }

local function ReadUse(skill)
    if skill.shut ~= nil then return end        -- the werewolf's ultimate: Wolf.Ult knows
    local pays = CanPay(skill)
    if pays and not NoCorpse(skill) then return end
    state.broke = state.broke or {}
    state.broke[skill.key] = true
    if not pays and STEADY[skill.job] then state.dry = true end
end

local lockedBar, lockedAt
local readAt, told = 0, {}

-- The one bar you can use, or nil: only when it stays locked for longer than a swap does.
local function OnlyBar(now)
    local _, locked = GetActiveWeaponPairInfo()
    if not locked then
        lockedBar = nil
        return nil
    end
    if lockedBar ~= state.bar then lockedBar, lockedAt = state.bar, now end
    return now - lockedAt >= LOCKED_MS and lockedBar or nil
end

-- The bar you are on: "yours" (front or back), "wolf", or "other" for one that replaces yours (Volendrung's, one a quest
-- gives you): none of your skills is on that one and no swap leads back.
local YOURS = { [HOTBAR_CATEGORY_PRIMARY] = true, [HOTBAR_CATEGORY_BACKUP] = true }
local function BarKind()
    local bar = GetActiveHotbarCategory()
    if YOURS[bar] then return "yours" end
    return bar == WOLF and Rot.Wolf.Has() and "wolf" or "other"
end

-- Is there nothing to ask for on this bar? After a change of the kind, what was going on before counts no more.
local kindWas
function Track.Away()
    local kind = BarKind()
    if kindWas and kind ~= kindWas then
        light, bashed, readyAt, readAt, told, lockedBar = Rot.NewLight(), false, 0, 0, {}, nil
    end
    kindWas = kind
    return kind == "other"
end
function Track.IsWolf() return GetActiveHotbarCategory() == WOLF end

-- The enemy's health as a share, and how much of it goes each millisecond.
local function ReadEnemy(now)
    local tag = FR.Target()
    if not tag then
        state.share, state.fall, trend = nil, nil, {}
        return
    end
    local health, most = GetUnitPower(tag, POWERTYPE_HEALTH)
    state.share = most > 0 and health / most or nil
    local name = GetUnitName(tag)
    if trend.name ~= name or not trend.at then trend = { name = name, at = now, share = state.share } end
    local passed = now - trend.at
    if passed >= GCD_MS then state.fall = math.max(0, ((trend.share or 0) - (state.share or 0)) / passed) end
    if passed >= TREND_MS then trend.at, trend.share = now, state.share end
    local value = GetUnitAttributeVisualizerEffectInfo(tag, ATTRIBUTE_VISUAL_UNWAVERING_POWER, STAT_MITIGATION,
        ATTRIBUTE_HEALTH, POWERTYPE_HEALTH)
    state.immune = (value or 0) > 0 or now < immuneUntil
end

local function ShareOf(power)
    local now, most = GetUnitPower("player", power)
    return most > 0 and now / most or nil
end

-- Is a toggle on? The game says so for its slot, or its effect runs on you: a scribed banner shows only that way.
-- Just after its key it counts as on: the game needs a moment, and a second press turns it off.
local function IsOn(skill, now)
    if now - (castAt[skill.key] or -TELL_MS) < TELL_MS then return true end
    for bar, slot in pairs(skill.where) do
        if IsSlotToggled(slot, bar) then return true end
    end
    return FR.Names("player")[skill.name] == true
end

local function ReadYou(setup, now)
    state.magicka, state.stamina = ShareOf(COMBAT_MECHANIC_FLAGS_MAGICKA), ShareOf(COMBAT_MECHANIC_FLAGS_STAMINA)
    local health, most = GetUnitPower("player", POWERTYPE_HEALTH)
    state.low = setup.healAt ~= nil and most > 0 and health / most < setup.healAt
    state.bar, state.combat = GetActiveHotbarCategory(), IsUnitInCombat("player")
    local wolf = state.bar == WOLF
    state.ult = wolf and Rot.Wolf.Ult(now) or GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    state.onlyBar = not wolf and OnlyBar(now) or nil
end

-- Your charges. Just after a cast that builds or spends some, what it will make of them: without that the bar asks for
-- the builder once more until the game shows the new charge.
local function ChargesOf(key, now)
    local held, t = Ch.Held(key), told[key]
    if not t then return held end
    if now - t.at > TOLD_MS or (t.spent and held < t.held) then
        told[key] = nil
        return held
    end
    return t.spent and t.want or math.max(held, t.want)
end

-- The state the order is made from, read again at most every LOOK_MS, and at once after a swap.
function Track.Read(setup, saved, now)
    if now - readAt < LOOK_MS and state.bar == GetActiveHotbarCategory() then return state end
    readAt = now
    ReadYou(setup, now)
    ReadEnemy(now)
    light:Settle(now)
    state.since = readyAt > 0 and readyAt < now and now - readyAt < STAY_MS and readyAt or nil
    state.now, state.opener, state.broke, state.dry = now, openerAt, nil, nil
    for _, skill in ipairs(setup.skills) do
        if skill.dur > 0 then state.ends[skill.key] = EndOf(skill, saved, now) end
        if skill.job == "toggle" then state.on[skill.key] = IsOn(skill, now) end
        if skill.charge then state.charges[skill.charge.key] = ChargesOf(skill.charge.key, now) end
        if skill.onCorpse then state.dark[skill.key] = IsDark(skill, now) end
        ReadUse(skill)
    end
    return state
end

-- When the next skill can go off.
function Track.ReadyAt(now) return math.max(readyAt, now) end
-- How long nothing went off although it could, in ms. No time counts as lost while the enemy is immune.
function Track.Lost(now)
    if not state.combat or state.immune or readyAt == 0 then return 0 end
    return math.max(0, now - readyAt)
end

-- While skills wait on each other the game may tell that short wait instead of the potion's own: then the time read
-- before it counts.
local drinkAt, drankAt = 0, nil

-- The potion in your quickslot: { what, name, icon, due, at, drankAt }, or nil without one. due = its own wait is over,
-- at = the game takes it: the short wait after a skill must be over too, a channel needn't be.
-- drankAt = when you drank the last one, nil when that is not known.
function Track.Potion(now)
    local slot = GetCurrentQuickslot()
    local link = GetSlotItemLink(slot, WHEEL)
    if link == "" or GetItemLinkItemType(link) ~= ITEMTYPE_POTION then return nil end
    if (GetSlotItemCount(slot, WHEEL) or 0) == 0 then return nil end
    local left, whole, shared = GetSlotCooldownInfo(slot, WHEEL)
    if not shared then
        drinkAt = now + left
        if left > 0 then drankAt = drinkAt - whole end
    end
    local due = math.max(now, drinkAt)
    return { what = "potion", name = zo_strformat("<<1>>", GetItemLinkName(link)), icon = GetSlotTexture(slot, WHEEL),
        due = due, at = math.max(due, pauseEnds, shared and now + left or 0), drankAt = drankAt }
end

-- What you can use beside your skills: the synergy you are offered, and in a fight your potion.
function Track.Extras(now, look)
    local list = {}
    if look.synergy then
        local has, name, icon = GetCurrentSynergyInfo()
        if has then
            list[1] = { what = "synergy", name = zo_strformat("<<1>>", name), icon = icon, at = now }
        end
    end
    if look.potion and state.combat then list[#list + 1] = Track.Potion(now) end
    return list
end

-- What you do

-- What a cast does to your charges, before the game shows it. A timed skill may build some too, but later.
local BUILDS = { build = true, spam = true }
local function Expect(skill, now)
    local builds = BUILDS[skill.job] and skill.builds
    local kind = builds or (skill.job == "charge" and skill.charge)
    if not kind then return end
    local want = builds and math.min(kind.most, ChargesOf(kind.key, now) + 1) or 0
    told[kind.key] = { at = now, held = Ch.Held(kind.key), spent = not builds, want = want }
end

-- cast(mark) with every skill that went off, over() when the fight ends; no cast = this toolset listens no more.
local listeners = {}
function Track.OnCast(owner, cast, over) listeners[owner] = cast and { cast = cast, over = over } or nil end

local function SkillOf(id, slot, bar)
    local wolf = bar == WOLF
    local key = wolf and Rot.Wolf.KeyOf(id, slot) or id
    for _, skill in ipairs(wolf and Rot.Wolf.Skills() or Track.Skills()) do   -- lean-ok: at most twelve skills
        if skill.key == key then return skill end
    end
end

local function OnCast(slot, bar, id, _, pressedAt)
    local skill = SkillOf(id, slot, bar)
    if not skill then return end
    local key = skill.key
    local at = pressedAt or GetFrameTimeMilliseconds()
    local before = casts[1]
    local mark = { skill = skill, at = at, bar = bar, lost = before and Track.Lost(at) or 0, bash = bashed,
        swap = before ~= nil and before.bar ~= bar and YOURS[bar] and YOURS[before.bar] or false }
    light:Cast(mark, at)
    table.insert(casts, 1, mark)
    casts[KEEP_PAST + 1] = nil
    readyAt, bashed, readAt, pauseEnds = at + skill.busyMs, false, 0, at + GCD_MS
    if not (bar == WOLF and Rot.Wolf.IsFar(id)) then castAt[key], shown[key] = at, nil end
    Expect(skill, GetFrameTimeMilliseconds())
    for _, listener in pairs(listeners) do listener.cast(mark) end
end

-- The skill was stopped before it went off: as if it was never cast.
local function OnStopped(slot, bar, id)
    local key = bar == WOLF and Rot.Wolf.KeyOf(id, slot) or id
    if not casts[1] or casts[1].skill.key ~= key then return end
    table.remove(casts, 1)
    castAt[key], shown[key], readAt, told, pauseEnds = nil, nil, 0, {}, 0
end

local function OnSlot(slot)
    if slot == LIGHT_SLOT then light:Press(GetFrameTimeMilliseconds()) end
end

local function OnHit(_, isError, _, _, slotType)
    if not isError and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then
        light:Answer("hit", GetFrameTimeMilliseconds())
    end
end

local function OnMiss(result, _, _, _, slotType)
    if slotType ~= ACTION_SLOT_TYPE_LIGHT_ATTACK then return end
    light:Answer("noHit", GetFrameTimeMilliseconds())
    if result == ACTION_RESULT_IMMUNE then immuneUntil = GetFrameTimeMilliseconds() + IMMUNE_MS end
end

local function OnBash() bashed = true end

-- The opener is over with the fight, and starts again with the next one.
function Track.SetOpener(step) openerAt, readAt = step, 0 end

local function OnFight(what)
    if what == "end" then
        openerAt, readyAt, trend, told = 1, 0, {}, {}
        for _, listener in pairs(listeners) do listener.over() end
        return
    end
    for i = #casts, 1, -1 do casts[i] = nil end
    light, bashed, immuneUntil, readyAt = Rot.NewLight(), false, 0, 0
end

local FEEDS = { cast = OnCast, castStopped = OnStopped, slotUsed = OnSlot, playerDamage = OnHit, playerMiss = OnMiss,
    bash = OnBash, fight = OnFight }

-- Goes up with every change of the synergy you are offered, so the bar is drawn again at once.
Track.offers = 0
local function OnOffer() Track.offers = Track.offers + 1 end

function Track.Run(on)
    if on == running then return end
    running = on
    if on then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SYNERGY_ABILITY_CHANGED, OnOffer)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_SYNERGY_ABILITY_CHANGED)
    end
    for feed, fn in pairs(FEEDS) do
        if on then FR.On(NAME, feed, fn) else FR.Off(NAME, feed) end
    end
end

-- Last cast of a skill, in ms, or nil.
function Track.CastAt(key) return castAt[key] end
function Track.LightDone() return light.pressed ~= nil or light.answer ~= nil end
