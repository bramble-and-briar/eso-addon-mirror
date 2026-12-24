-- Fury's Healer Toolset - one reader for the fight
-- Everything else asks here: your casts and heals, overheal, what you keep up, your group's
-- health, and deaths. It only listens while a feature that needs it is on (or a test runs).
--
-- A fight starts when you enter combat and ends after 3 seconds out of combat. Then it becomes a
-- record (for the fight summary and the test):
--   casts       your skill presses (light and heavy attacks don't count); per minute
--   healing     healing done and overheal (the game's own overflow number)
--   early       early recasts: a heal over time or buff of yours cast again with over a third
--               of its time left
--   rows        what you kept up (Skills.lua), as a share of the fight
--   synergies   synergy skills you cast
--   deaths      for each death: the last 5 seconds of the player's health and your heals on them
--   resources   your lowest magicka and stamina, and time spent dry (2% or less)
--   graph       raw healing per 5 second window and the skill that healed most in each (the
--               Fights tab's healing graph, 2026.12.22.03)
--   trk         your trackers' time up (Trackers.lua; it also keeps the effects seen for its tab)
--   overheal    the overheal trackers (Ink-Scribe's Verve, Spell Power Cure, Maligalig's
--               Maelstrom, Enlivening Overflow)
--   extra       More facts (information only, its own switch): burst heal share, first up after
--               the pull, Off Balance and your weapon enchants on the enemy, players reached per
--               cast, your magicka when group health dropped fast, ultimate, Mending on your
--               biggest heals. Never judged, never part of the test.

local HT = FurysHealerToolset
local FI = {}
HT.Fight = FI

local NAME = "FurysHealerToolset_Fight"
local TICK = 200            -- ms between samples
local UPTIME_EVERY = 3      -- uptime is read every 3rd sample (600 ms)
local REVIEW_MS = 5000      -- a death review looks back this far
local KEEP_MS = 6000        -- health and heals are kept this long
local WINDOW_MS = 5000      -- report: raw healing and activity in 5 second windows
local FULL = 0.99           -- report: main resource counts as full at 99%
local MAX_SKILLS = 12       -- report: skills listed in healing by skill
local DRY = 0.02
local MAX_FIGHTS = 10
local VERVE_TOTAL = 100000  -- Ink-Scribe's Verve: heal or overheal this much for a Crux (Albert 2026-12-20, in game)
local CURE_MS = 5000        -- Spell Power Cure: Major Courage for 5 seconds
local MAELSTROM_CD = 10000  -- Maligalig's Maelstrom: once every 10 seconds
local OVERFLOW_MS = 6000    -- Enlivening Overflow: recovery for 6 seconds
local OFF_BALANCE_ID = 62988 -- Off Balance (LibCombat's id; the name is matched too)
local REACH_MS = 1000       -- More facts: gains of one buff within 1 second are one cast
local SPIKE_BACK = 10       -- More facts: group health compared with 10 samples (2 seconds) ago
local SPIKE_DROP = 0.2      -- a fast drop: average group health down 20 points in that time
local SPIKE_GAP = 5000      -- one drop at most every 5 seconds
local TOP_HEALS = 5         -- More facts: your biggest heals
local MENDING = { "Major Mending", "Minor Mending" }
local ENCHANT_SLOTS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

local DIRECT = { [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true }

local listening = false
local Spike, ReadTarget, Extra
local F           -- the fight now (nil out of a fight)
local sk          -- what your skills and sets give (Skills.Scan), read at the fight's start
local endListeners = {}

local function Clean(name) return zo_strformat("<<1>>", name) end
local ENGLISH = LibFury.LANG == "en"
local ENEMY_ARMOR = 18200   -- an instanced (dungeon and trial) enemy's physical and spell resistance
local function Norm(name) return (string.gsub(zo_strlower(name or ""), "%-", " ")) end

-- The skill scan only while a fight runs; between fights Alerts and Resources rescan on their own.
function FI.Current() return F, F and sk or nil end
function FI.OnEnd(fn) endListeners[#endListeners + 1] = fn end

-- The enemy to read your debuffs on: the first living boss, or a hostile enemy under the crosshair.
local BOSS_TAGS = {}
for i = 1, BOSS_RANK_ITERATION_END do BOSS_TAGS[i] = "boss" .. i end
function HT.TargetUnit()
    for _, tag in ipairs(BOSS_TAGS) do
        if DoesUnitExist(tag) and not IsUnitDead(tag) then return tag end
    end
    if DoesUnitExist("reticleover") and not IsUnitPlayer("reticleover") and not IsUnitDead("reticleover")
        and GetUnitReaction("reticleover") == UNIT_REACTION_HOSTILE then
        return "reticleover"
    end
    return nil
end

------------------------------------------------------------------------------
-- Uptime: share of the fight a row was up, judged against the most a limited set effect can be.
------------------------------------------------------------------------------
function FI.Rows(fight, skills)
    local list = {}
    if not fight or not skills or fight.samples == 0 then return list end
    for _, row in ipairs(skills.rows) do
        local share = (fight.up[row.key] or 0) / fight.samples
        -- A set's "once every N seconds" limit only when no slotted skill also gives this effect.
        local limit = not row.fromSkill and skills.limits[row.name] or nil
        if limit then share = math.min(1, share / (limit.dur / limit.cd)) end
        -- A class passive's effect that never showed this fight (it may only reach others) is left out.
        if not (row.passive and share == 0) then list[#list + 1] = { key = row.key, name = row.name, kind = row.kind, pct = share, limited = limit ~= nil } end
    end
    table.sort(list, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.name < b.name
    end)
    return list
end

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
local function Overheal(o, now, target, overflow, direct, amount)
    o.verve = o.verve + amount
    while o.verve >= VERVE_TOTAL do
        o.verve = o.verve - VERVE_TOTAL
        o.crux = o.crux + 1
    end
    if overflow <= 0 then return end
    if now - (o.cureAt[target] or -CURE_MS) >= CURE_MS then o.cure = o.cure + 1 end
    o.cureAt[target] = now
    if now - (o.flowAt[target] or -OVERFLOW_MS) >= OVERFLOW_MS then o.flow = o.flow + 1 end
    o.flowAt[target] = now
    if direct and now - o.maelAt >= MAELSTROM_CD then
        o.maelAt = now
        o.mael = o.mael + 1
    end
end

local healNames = {}         -- raw ability name -> its formatted name (formatted once)
local function OnHeal(_, result, isError, abilityName, _, _, _, _, targetName, _, hitValue, _, _, _, _, _, _, overflow)
    if isError or not F then return end
    overflow = overflow or 0
    local now = GetFrameTimeMilliseconds()
    F.healing = F.healing + hitValue
    F.overheal = F.overheal + overflow
    -- Report: raw healing (overheal included) by skill and by 5 second window.
    local raw = hitValue + overflow
    local skill = healNames[abilityName]
    if not skill then
        skill = zo_strformat(SI_ABILITY_NAME, abilityName)
        healNames[abilityName] = skill
    end
    if skill ~= "" then F.rawBy[skill] = (F.rawBy[skill] or 0) + raw end
    local window = math.floor((now - F.startMs) / WINDOW_MS) + 1
    F.rawWin[window] = (F.rawWin[window] or 0) + raw
    if skill ~= "" then
        local by = F.winBy[window]
        if not by then
            by = {}
            F.winBy[window] = by
        end
        by[skill] = (by[skill] or 0) + raw
    end
    -- Kept by name ("Name^Mx" made plain, the same way Review reads the group's names); a heal
    -- with no target name (2026.12.21.08) still counts, but its list is kept for no one
    local target = Clean(targetName)
    if target ~= "" then
        local list = F.heals[target]
        if not list then
            list = {}
            F.heals[target] = list
        end
        list[#list + 1] = { t = now, v = hitValue }
        while #list > 0 and now - list[1].t > KEEP_MS do table.remove(list, 1) end
    end
    Overheal(F.oh, now, target, overflow, DIRECT[result] == true, hitValue + overflow)
    if F.x then
        local top = F.x.top
        if #top < TOP_HEALS or raw > top[#top].v then
            local on = {}
            for _, e in ipairs(LibFury.Fight.Buffs("player")) do
                if F.x.mending[e.name] then on[e.name] = true end
            end
            top[#top + 1] = { v = raw, on = on }
            table.sort(top, function(a, b) return a.v > b.v end)
            if #top > TOP_HEALS then table.remove(top) end
        end
    end
end

local function OnSlotUsed(_, slot)
    if not F then return end
    local now = GetFrameTimeMilliseconds()
    if slot == 1 then F.lightAt = now return end   -- a light attack
    if slot < LibFury.FIRST_SKILL_SLOT or slot > LibFury.ULT_SLOT then return end
    local id = HT.Skills.SlotAbility(slot, GetActiveHotbarCategory())
    if not id or id == 0 then return end
    if F.x then
        if slot == LibFury.ULT_SLOT then F.x.ults = F.x.ults + 1 end
        local kinds = F.x.kindBy[id]
        if kinds == nil then
            kinds = HT.Skills.Kinds(id) or false
            F.x.kindBy[id] = kinds
        end
        if kinds and kinds.burst then F.x.burst = F.x.burst + 1 end
    end
    -- A light attack since your last skill: this cast was woven.
    if F.lightAt > F.castAt then F.woven = F.woven + 1 end
    F.castAt = now
    F.casts = F.casts + 1
    -- Report: casts and the longest gap between two casts, by skill; windows with a cast.
    local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
    local by = F.castBy[name]
    if not by then
        by = { n = 0, at = now, gap = 0 }
        F.castBy[name] = by
    end
    if by.n > 0 and now - by.at > by.gap then by.gap = now - by.at end
    by.n, by.at = by.n + 1, now
    F.activeWin[math.floor((now - F.startMs) / WINDOW_MS) + 1] = true
    if HT.Skills.Cast(sk, id, now) then F.early = F.early + 1 end
    for _, row in ipairs(sk.byAbility[id] or {}) do
        if row.kind == "synergy" then F.syn[row.name] = (F.syn[row.name] or 0) + 1 end
    end
end

local function Review(tag, now)
    local key = Clean(GetUnitName(tag))
    local lines = {}
    local health = F.health[key] or {}
    for _, s in ipairs(health) do
        if now - s.t <= REVIEW_MS then lines[#lines + 1] = { t = s.t - now, hp = s.hp } end
    end
    local lastHeal
    for _, h in ipairs(F.heals[key] or {}) do
        if now - h.t <= REVIEW_MS then lines[#lines + 1] = { t = h.t - now, heal = h.v } end
        lastHeal = h.t
    end
    table.sort(lines, function(a, b) return a.t < b.t end)
    return {
        who = HT.Who(tag), at = now - F.startMs, lines = lines,
        healAgo = lastHeal and (now - lastHeal) or nil,
        inRange = tag == "player" or IsUnitInGroupSupportRange(tag),
    }
end

local function OnDeath(_, tag, isDead)
    if not F or not isDead then return end
    if tag ~= "player" and not string.find(tag, "^group%d") then return end
    if tag ~= "player" and AreUnitsEqual(tag, "player") then tag = "player" end
    for _, d in ipairs(F.deaths) do
        if d.tag == tag and F.startMs + d.at > GetFrameTimeMilliseconds() - 2000 then return end
    end
    local d = Review(tag, GetFrameTimeMilliseconds())
    d.tag = tag
    F.deaths[#F.deaths + 1] = d
end

-- Report: your group buffs (the Group buffs box's columns) on each member, boss time only.
local function Members()
    local cols = {}
    for _, buff in ipairs(HT.GRID_BUFFS) do
        if HT.GridColOn(buff) then cols[#cols + 1] = HT.EffectName(buff.name) end
    end
    if #cols == 0 then return end
    F.cols = cols
    for _, tag in ipairs(HT.GroupTags()) do
        local who = HT.Who(tag)
        local m = F.members[who]
        if not m then
            m = { samples = 0, far = 0, has = {}, mine = {} }
            F.members[who] = m
        end
        m.samples = m.samples + 1
        if tag ~= "player" and not IsUnitInGroupSupportRange(tag) then
            m.far = m.far + 1
        else
            local has = {}
            for _, e in ipairs(LibFury.Fight.Buffs(tag)) do
                local name, byMe = e.name, e.byMe
                if byMe then has[name] = "me" elseif not has[name] then has[name] = "other" end
            end
            for _, col in ipairs(cols) do
                if has[col] then m.has[col] = (m.has[col] or 0) + 1 end
                if has[col] == "me" then m.mine[col] = (m.mine[col] or 0) + 1 end
            end
        end
    end
end

-- More facts: your magicka when average group health dropped fast.
Spike = function(x, now, avg)
    local hist = x.hp
    hist[#hist + 1] = avg
    if #hist > SPIKE_BACK + 1 then table.remove(hist, 1) end
    if #hist > SPIKE_BACK and hist[1] - avg >= SPIKE_DROP and now - x.spikeAt >= SPIKE_GAP then
        x.spikeAt = now
        local cur, max = GetUnitPower("player", POWERTYPE_MAGICKA)
        local share = max > 0 and cur / max or 0
        x.spikes = x.spikes + 1
        x.spikeMag = x.spikeMag + share
        if share < x.spikeLow then x.spikeLow = share end
    end
end

-- More facts: how much armor (physical and spell resistance) one debuff takes off, read once per
-- ability from its own text (English client), or the game's fixed values for Major and Minor Breach.
-- Stacking effects whose text gives the value per stack are multiplied by the stacks.
local armorBy = {}
local function ArmorOf(x, id, name)
    local v = armorBy[id]
    if v == nil then
        v = 0
        if ENGLISH then
            local low = zo_strlower(GetAbilityDescription(id))
            local num = string.match(low, "resistance by ([%d,]+)") or string.match(low, "armor by ([%d,]+)")
            if num then v = tonumber((string.gsub(num, ",", ""))) or 0 end
        end
        if v == 0 then v = x.breach[name] or 0 end
        armorBy[id] = v
    end
    return v
end

-- More facts: Off Balance (anyone's) and your weapon enchants on the enemy you fight.
ReadTarget = function(x, at, target)
    x.targetSamples = x.targetSamples + 1
    local ob, obMine = false, false
    local seen, armorSeen, armor = {}, {}, 0
    for _, e in ipairs(LibFury.Fight.Buffs(target)) do
        local name, abilityId, byMe = e.raw, e.id, e.byMe
        local norm = Norm(name)
        -- Stacks of your own stacking debuffs (time at each count).
        if byMe and (e.stacks or 0) >= 1 and e.effectType == BUFF_EFFECT_TYPE_DEBUFF then
            local st = x.stacks[e.name]
            if not st then
                st = {}
                x.stacks[e.name] = st
            end
            st[e.stacks] = (st[e.stacks] or 0) + 1
        end
        -- Armor taken off by every debuff on the enemy (anyone's), each effect counted once.
        if e.effectType == BUFF_EFFECT_TYPE_DEBUFF and not armorSeen[e.name] then
            armorSeen[e.name] = true
            armor = armor + ArmorOf(x, abilityId, e.name) * math.max(1, e.stacks or 1)
        end
        if abilityId == OFF_BALANCE_ID or norm == x.obName or norm == "off balance" then
            ob = true
            if byMe then obMine = true end
        elseif byMe and #norm >= 4 and not seen[norm] then
            for _, header in ipairs(x.enchants) do
                if string.find(header, norm, 1, true) then
                    seen[norm] = true
                    local clean = zo_strformat(SI_ABILITY_NAME, name)
                    x.ench[clean] = (x.ench[clean] or 0) + 1
                    break
                end
            end
        end
    end
    x.armorSum = x.armorSum + armor
    if armor > x.armorMax then x.armorMax = armor end
    if ob then
        x.ob = x.ob + 1
        if obMine then x.obMine = x.obMine + 1 end
        if not x.obFirst then x.obFirst = at end
    end
end

-- More facts: one of your group buffs landing on group members; gains within a second are one cast.
local reachNames = {}
local function CloseReach(x, name, open)
    local r = x.reach[name]
    if not r then
        r = { casts = 0, players = 0 }
        x.reach[name] = r
    end
    r.casts, r.players = r.casts + 1, r.players + open.n
end

local function OnGroupEffect(_, change, _, effectName, unitTag, _, _, _, _, _, _, _, _, _, _, _, sourceType)
    if not F or not F.x or sourceType ~= COMBAT_UNIT_TYPE_PLAYER then return end
    if change ~= EFFECT_RESULT_GAINED and change ~= EFFECT_RESULT_UPDATED then return end
    local name = reachNames[effectName]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, effectName)
        reachNames[effectName] = name
    end
    if not F.x.buffs[name] then return end
    local now = GetFrameTimeMilliseconds()
    local open = F.x.open[name]
    if open and now - open.at <= REACH_MS then
        if not open.units[unitTag] then open.units[unitTag], open.n = true, open.n + 1 end
        return
    end
    if open then CloseReach(F.x, name, open) end
    F.x.open[name] = { at = now, units = { [unitTag] = true }, n = 1 }
end

local function OnUltimate(_, _, _, _, value)
    if not F or not F.x then return end
    if value > F.x.ultLast then F.x.ultGain = F.x.ultGain + value - F.x.ultLast end
    F.x.ultLast = value
end

-- Synergies you take: the game offers one synergy at a time (GetSynergyInfo). When a hit or heal
-- of yours carries that synergy's name within a moment of the offer, you took it. Taking the same
-- synergy again has a 20 second wait, so hits inside that wait are the same use.
local SYN_WAIT = 20000
local SYN_OFFER_MS = 1500
local function OnHit(_, _, isError, abilityName)
    if isError or not F or not F.took or not F.synOffer then return end
    local now = GetFrameTimeMilliseconds()
    if now - F.synOfferAt > SYN_OFFER_MS then return end
    local name = healNames[abilityName]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, abilityName)
        healNames[abilityName] = name
    end
    if name ~= F.synOffer then return end
    local t = F.took[name]
    if t and now - t.at < SYN_WAIT then return end
    if not t then
        t = { n = 0 }
        F.took[name] = t
    end
    t.n, t.at = t.n + 1, now
end
FI.SYN_WAIT = SYN_WAIT

local function Sample()
    if not F then return end
    local now = GetFrameTimeMilliseconds()
    if F.took then
        local offer = GetSynergyInfo()
        if type(offer) == "string" and offer ~= "" then
            F.synOffer, F.synOfferAt = zo_strformat(SI_ABILITY_NAME, offer), now
        end
    end
    F.ticks = F.ticks + 1
    local hpSum, hpN = 0, 0
    for _, tag in ipairs(HT.GroupTags()) do
        local cur, max = GetUnitPower(tag, POWERTYPE_HEALTH)
        local key = Clean(GetUnitName(tag))
        local list = F.health[key]
        if not list then
            list = {}
            F.health[key] = list
        end
        local hp = max > 0 and cur / max or 0
        list[#list + 1] = { t = now, hp = hp }
        while #list > 0 and now - list[1].t > KEEP_MS do table.remove(list, 1) end
        if not IsUnitDead(tag) then hpSum, hpN = hpSum + hp, hpN + 1 end
    end
    -- 2026.12.23.04: while you are dead the game reports empty magicka and stamina. That is not
    -- running dry: no lowest value, no time dry, no time full and no spike reading are taken then.
    local dead = IsUnitDead("player")
    if F.x and hpN > 0 and not dead then Spike(F.x, now, hpSum / hpN) end
    if not dead then
        local mainMax, mainShare = -1, 1
        for _, power in ipairs({ POWERTYPE_MAGICKA, POWERTYPE_STAMINA }) do
            local cur, max = GetUnitPower("player", power)
            local share = max > 0 and cur / max or 1
            if share < F.low[power] then F.low[power] = share end
            if max > mainMax then mainMax, mainShare = max, share end
        end
        -- Time dry counts your main resource only (the bigger pool, as the test does).
        if mainShare <= DRY then F.dryMs = F.dryMs + TICK end
        if mainShare >= FULL then F.fullMs = F.fullMs + TICK end
    end
    if GetActiveHotbarCategory() == HOTBAR_CATEGORY_BACKUP then F.backTicks = F.backTicks + 1 end
    if not F.boss then
        for _, tag in ipairs(BOSS_TAGS) do
            if DoesUnitExist(tag) then
                F.boss = Clean(GetUnitName(tag))
                break
            end
        end
    end
    if F.ticks % UPTIME_EVERY == 0 then
        local up = HT.Skills.Up(sk, now, HT.TargetUnit())
        F.nowUp = up                  -- what is up right now (the lapse warning reads it)
        if F.x then
            for key in pairs(up) do
                if not F.x.first[key] then F.x.first[key] = now - F.startMs end
            end
            local target = HT.TargetUnit()
            if target then ReadTarget(F.x, now - F.startMs, target) end
        end
        if DoesUnitExist("boss1") and (HT.SV().summaryOn or HT.Test.Running()) then Members() end
        if F.trk then HT.Trk.Sample(F.trk, now - F.startMs) end
        F.samples = F.samples + 1
        for key in pairs(up) do F.up[key] = (F.up[key] or 0) + 1 end
    end
end

------------------------------------------------------------------------------
-- Start and end of a fight
------------------------------------------------------------------------------
local function NewExtra()
    local x = {
        burst = 0, kindBy = {}, first = {}, ults = 0, ultGain = 0, ultLast = (GetUnitPower("player", POWERTYPE_ULTIMATE)),
        targetSamples = 0, ob = 0, obMine = 0, obName = Norm(GetAbilityName(OFF_BALANCE_ID)), ench = {}, enchants = {},
        buffs = {}, open = {}, reach = {}, hp = {}, spikes = 0, spikeMag = 0, spikeLow = 1, spikeAt = -SPIKE_GAP,
        top = {}, mending = {}, stacks = {}, armorSum = 0, armorMax = 0,
        breach = { [HT.EffectName("Major Breach")] = 5948, [HT.EffectName("Minor Breach")] = 2974 },
    }
    for _, slot in ipairs(ENCHANT_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local _, header = GetItemLinkEnchantInfo(link)
            if header and header ~= "" then x.enchants[#x.enchants + 1] = zo_strlower(header) end
        end
    end
    for _, row in ipairs(sk.rows) do
        if row.kind == "buff" then x.buffs[row.name] = true end
    end
    for _, english in ipairs(MENDING) do x.mending[HT.EffectName(english)] = true end
    return x
end

local function Start()
    sk = HT.Skills.Scan()
    local now = GetFrameTimeMilliseconds()
    F = {
        startMs = now, time = os.time(), zone = zo_strformat("<<1>>", GetUnitZone("player")),
        casts = 0, woven = 0, lightAt = 0, castAt = 0, early = 0, healing = 0, overheal = 0, syn = {}, heals = {}, health = {}, deaths = {},
        ticks = 0, samples = 0, up = {}, dryMs = 0, fullMs = 0, backTicks = 0,
        rawBy = {}, rawWin = {}, winBy = {}, castBy = {}, activeWin = {}, members = {}, trk = HT.Trk.NewFight(),
        took = HT.SV().keepSynTaken and {} or nil, synOfferAt = 0,
        low = { [POWERTYPE_MAGICKA] = 1, [POWERTYPE_STAMINA] = 1 },
        oh = { verve = 0, crux = 0, cure = 0, cureAt = {}, flow = 0, flowAt = {}, mael = 0, maelAt = -MAELSTROM_CD },
    }
    if HT.SV().summaryOn and HT.AnyFacts() then F.x = NewExtra() end
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Sample)
end

-- More facts as a record (information only).
Extra = function(fight, skills, minutes)
    local x = fight.x
    for name, open in pairs(x.open) do CloseReach(x, name, open) end
    x.open = {}
    local first = {}
    for _, row in ipairs(FI.Rows(fight, skills)) do
        first[#first + 1] = { name = row.name, at = x.first[row.key] }
    end
    local ench = {}
    for name, n in pairs(x.ench) do ench[#ench + 1] = { name = name, pct = fight.samples > 0 and n / fight.samples or 0 } end
    table.sort(ench, function(a, b) return a.name < b.name end)
    local reach = {}
    for name, r in pairs(x.reach) do reach[#reach + 1] = { name = name, casts = r.casts, avg = r.players / r.casts } end
    table.sort(reach, function(a, b) return a.name < b.name end)
    local big = {}
    for _, english in ipairs(MENDING) do
        local name = HT.EffectName(english)
        local n = 0
        for _, heal in ipairs(x.top) do if heal.on[name] then n = n + 1 end end
        big[#big + 1] = { name = name, n = n }
    end
    local stacks = {}
    for name, st in pairs(x.stacks) do
        local most = 0
        for n in pairs(st) do if n > most then most = n end end
        if most >= 2 then
            local parts = {}
            for n = 1, most do
                if st[n] then parts[#parts + 1] = { n = n, pct = fight.samples > 0 and st[n] / fight.samples or 0 } end
            end
            stacks[#stacks + 1] = { name = name, parts = parts }
        end
    end
    table.sort(stacks, function(a, b) return a.name < b.name end)
    local sv = HT.SV()
    local on = {}
    for _, key in ipairs(HT.X_REPORT) do on[key] = sv[key] == true end
    return {
        on = on, stacks = stacks, armorAvg = x.targetSamples > 0 and x.armorSum / x.targetSamples or 0,
        armorMax = x.armorMax, armorOf = ENEMY_ARMOR,
        burst = fight.casts > 0 and x.burst / fight.casts or 0, first = first,
        target = x.targetSamples > 0, ob = fight.samples > 0 and x.ob / fight.samples or 0,
        obMine = fight.samples > 0 and x.obMine / fight.samples or 0, obFirst = x.obFirst,
        ench = ench, hadEnchants = #x.enchants > 0, reach = reach,
        spikes = x.spikes, spikeAvg = x.spikes > 0 and x.spikeMag / x.spikes or 0, spikeLow = x.spikeLow,
        ultPm = minutes > 0 and x.ultGain / minutes or 0, ults = x.ults, big = big, bigN = #x.top,
    }
end

-- The fight as a record to keep (no live tables in it).
local function Record(fight, skills, ms)
    local minutes = ms / 60000
    local syn = {}
    for name, n in pairs(fight.syn) do syn[#syn + 1] = { name = name, casts = n } end
    table.sort(syn, function(a, b) return a.name < b.name end)
    local took
    if fight.took then
        took = {}
        for name, t in pairs(fight.took) do took[#took + 1] = { name = name, n = t.n } end
        table.sort(took, function(a, b) return a.name < b.name end)
    end
    local deaths = {}
    for _, d in ipairs(fight.deaths) do
        deaths[#deaths + 1] = { who = d.who, at = d.at, lines = d.lines, healAgo = d.healAgo, inRange = d.inRange }
    end
    local total = fight.healing + fight.overheal
    -- Report numbers.
    local windows = math.max(1, math.ceil(ms / WINDOW_MS))
    local active, dips, dipMs = 0, 0, 0
    local perWindow = total / windows
    for w = 1, windows do
        if fight.activeWin[w] then active = active + 1 end
        -- A dip: a whole window under half your average raw healing.
        if w < windows and (fight.rawWin[w] or 0) < perWindow / 2 then
            dips = dips + 1
            dipMs = dipMs + WINDOW_MS
        end
    end
    -- The healing graph: every window's raw healing and the skill that healed most in it.
    local graph = { v = {}, top = {} }
    for w = 1, windows do
        graph.v[w] = zo_round(fight.rawWin[w] or 0)
        local best, most = "", 0
        for name, raw in pairs(fight.winBy[w] or {}) do
            if raw > most then best, most = name, raw end
        end
        graph.top[w] = best
    end
    local bySkill = {}
    for name, raw in pairs(fight.rawBy) do
        local by = fight.castBy[name]
        bySkill[#bySkill + 1] = { name = name, share = total > 0 and raw / total or 0, casts = by and by.n or 0, gap = by and by.gap or 0 }
    end
    for name, by in pairs(fight.castBy) do
        if not fight.rawBy[name] then bySkill[#bySkill + 1] = { name = name, share = 0, casts = by.n, gap = by.gap } end
    end
    table.sort(bySkill, function(a, b)
        if a.share ~= b.share then return a.share > b.share end
        return a.name < b.name
    end)
    while #bySkill > MAX_SKILLS do table.remove(bySkill) end
    local members = {}
    for who, m in pairs(fight.members) do
        local buffs = {}
        for _, col in ipairs(fight.cols or {}) do
            buffs[#buffs + 1] = { name = col, pct = m.samples > 0 and (m.has[col] or 0) / m.samples or 0,
                                  mine = m.samples > 0 and (m.mine[col] or 0) / m.samples or 0 }
        end
        members[#members + 1] = { who = who, far = m.samples > 0 and m.far / m.samples or 0, buffs = buffs }
    end
    table.sort(members, function(a, b) return a.who < b.who end)
    return {
        time = fight.time, zone = fight.zone, boss = fight.boss, ms = ms, ended = os.time(), build = LibFury.Roles.Build(),
        casts = fight.casts, woven = fight.woven, cpm = minutes > 0 and fight.casts / minutes or 0, early = fight.early,
        healing = fight.healing, overheal = fight.overheal, hps = ms > 0 and fight.healing * 1000 / ms or 0,
        overPct = total > 0 and fight.overheal / total or 0,
        rows = FI.Rows(fight, skills), syn = syn, took = took, deaths = deaths,
        lowMag = fight.low[POWERTYPE_MAGICKA], lowStam = fight.low[POWERTYPE_STAMINA], dryMs = fight.dryMs,
        crux = fight.oh.crux, cure = fight.oh.cure, mael = fight.oh.mael, flow = fight.oh.flow,
        rawHps = ms > 0 and total * 1000 / ms or 0, active = active / windows, dips = dips, dipMs = dipMs,
        fullMs = fight.fullMs, back = fight.ticks > 0 and fight.backTicks / fight.ticks or 0,
        skills = bySkill, members = members, extra = fight.x and Extra(fight, skills, minutes) or nil,
        graph = graph, trk = fight.trk and HT.Trk.Finish(fight.trk, ms, fight.boss or fight.zone, fight.time) or nil,
    }
end

local function Finish(endMs)
    if not F then return end
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    local fight, skills = F, sk
    F = nil
    local ms = (endMs or GetFrameTimeMilliseconds()) - fight.startMs
    if ms < 3000 then return end
    local record = Record(fight, skills, ms)
    local sv = HT.SV()
    if sv.summaryOn and (fight.boss or not sv.summaryBossOnly) and ms >= sv.summaryMinSeconds * 1000
        and HT.RoleOk("summaryHealerOnly") then
        table.insert(sv.fights, 1, record)
        while #sv.fights > MAX_FIGHTS do table.remove(sv.fights) end
        record.kept = true
    end
    for _, fn in ipairs(endListeners) do fn(record, fight, skills) end
    return record
end

-- LibFury's fight bounds: "start", or "end" 3 seconds after you left combat (leftAt).
local function OnFight(kind, _, leftAt)
    if kind == "start" then
        if not F then Start() end
    else
        Finish(leftAt)
    end
end

-- For the test: end the fight now (its record goes to the listeners).
function FI.EndNow()
    local record = Finish()
    -- Still fighting (the test passed mid-fight): the boxes start a fresh fight right away.
    if listening and IsUnitInCombat("player") then Start() end
    return record
end

-- Bars or gear changed mid-fight: a new scan, keeping the timers of rows that are still there.
local function Rescan()
    if not F then return end
    local old = sk
    sk = HT.Skills.Scan()
    if old then
        for _, row in ipairs(sk.rows) do
            local before = old.byKey[row.key]
            if before then row.untilMs = before.untilMs end
        end
    end
end

-- The game's events come through LibFury's shared fight reader: when Tank Toolset or another Fury
-- addon reads the same feed, the game sends it once for both.
local LFF = LibFury.Fight
local FEEDS = {
    fight = OnFight,
    slotUsed = function(slot) OnSlotUsed(nil, slot) end,
    death = function(tag, isDead) OnDeath(nil, tag, isDead) end,
    bars = Rescan,
    playerHeal = function(...) OnHeal(nil, ...) end,
}
local EXTRA_FEEDS = {
    playerHit = function(...) OnHit(nil, ...) end,
    groupEffect = function(...) OnGroupEffect(nil, ...) end,
    ultimate = function(...) OnUltimate(nil, ...) end,
}

local function Listen(on)
    if on == listening then return end
    listening = on
    for feed, fn in pairs(FEEDS) do
        if on then LFF.On(NAME, feed, fn) else LFF.Off(NAME, feed) end
    end
    if on then
        if LFF.InFight() and not F then Start() end
    else
        EVENT_MANAGER:UnregisterForUpdate(NAME)
        F, sk = nil, nil
    end
end

-- More facts: players reached per cast and ultimate each need one more feed, only while their
-- switch (and the fight summary) is on.
local extraOn = {}
local function ListenFeed(feed, on)
    on = on and true or false
    if on == (extraOn[feed] or false) then return end
    extraOn[feed] = on
    if on then LFF.On(NAME, feed, EXTRA_FEEDS[feed]) else LFF.Off(NAME, feed) end
end

function FI.Refresh()
    local sv = HT.SV()
    local on = (sv.keepOn or sv.summaryOn or sv.alertsOn or sv.trkOn or HT.Test.Running()) == true
    Listen(on)
    local facts = on and sv.summaryOn
    ListenFeed("playerHit", on and sv.keepSynTaken)
    ListenFeed("groupEffect", facts and sv.xReach)
    ListenFeed("ultimate", facts and sv.xUlt)
end
HT.OnRefresh(FI.Refresh)

------------------------------------------------------------------------------
-- /fheal debug: a chat line for each heavy-hit warning, cleanse alert and death review.
------------------------------------------------------------------------------
local debugOn = false
function HT.Debug() return debugOn end
function HT.ToggleDebug()
    debugOn = not debugOn
    HT.Msg(debugOn and GetString(SI_FURYSHEALERTOOLSET_DEBUG_ON) or GetString(SI_FURYSHEALERTOOLSET_DEBUG_OFF))
end
