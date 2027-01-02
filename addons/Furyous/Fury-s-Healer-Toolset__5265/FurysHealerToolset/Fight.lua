-- Fury's Healer Toolset - one reader for the fight. Everything else asks here: your casts and heals,
-- overheal, what you keep up, your group's health, and deaths. It only listens while a feature that
-- needs it is on (or a test runs). A fight starts when you enter combat and ends after 3 seconds out
-- of combat.

local HT = FurysHealerToolset
local Now = LibFury.Roles.Now
local FI = {}
HT.Fight = FI
FI.inner = {}   -- what the Fight files share
local I = FI.inner

local NAME = "FurysHealerToolset_Fight"
local TICK = 200            -- ms between samples
local UPTIME_EVERY = 3      -- uptime is read every 3rd sample (600 ms)
local REVIEW_MS = 5000      -- a death review looks back this far
local KEEP_MS = 6000        -- health and heals are kept this long
local WINDOW_MS = 5000      -- report: raw healing and activity in 5 second windows
local FULL = 0.99           -- report: main resource counts as full at 99%
local DRY = 0.02
local OFF_BALANCE_ID = 62988 -- Off Balance (LibCombat's id; the name is matched too)
local REACH_MS = 1000       -- More facts: gains of one buff within 1 second are one cast
local SPIKE_BACK = 10       -- More facts: group health compared with 10 samples (2 seconds) ago
local SPIKE_DROP = 0.2      -- a fast drop: average group health down 20 points in that time
local SPIKE_GAP = 5000      -- one drop at most every 5 seconds
local SHIELD_MS = 3000      -- report: who gets your shield this long after the cast was reached by it
local LANDS_EARLY = 300     -- a shield can land this long before its cast is told
local CAST_CUT = 1000       -- a cast this close to the end of the fight is not judged
local GROUP_SHIELD = 3      -- a shield that never reached this many players is not one for the group
local TOP_HEALS = 5         -- More facts: your biggest heals
local MENDING = { "Major Mending", "Minor Mending" }

local DIRECT = { [ACTION_RESULT_HEAL] = true, [ACTION_RESULT_CRITICAL_HEAL] = true }

local listening = false
local Spike, ReadTarget
local F           -- the fight now (nil out of a fight)
local waiting     -- the fight while its bosses are dead and adds keep you in combat
local resting = false   -- out of combat for a moment (the fight ends 3 seconds later, or goes on)
local sk          -- what your skills and sets give (Skills.Scan), read at the fight's start
local endListeners = {}

local Clean = LibFury.Text.Clean
local ENGLISH = LibFury.LANG == "en"
local function Norm(name) return (string.gsub(zo_strlower(name or ""), "%-", " ")) end

-- The skill scan only while a fight runs.
function FI.Current() return F, F and sk or nil end
function FI.OnEnd(fn) endListeners[#endListeners + 1] = fn end

-- Uptime: share of the fight a row was up, judged against the most a limited set effect can be.
function FI.Rows(fight, skills)
    local list = {}
    if not fight or not skills or fight.samples == 0 then return list end
    for _, row in ipairs(skills.rows) do
        local share, given = (fight.up[row.key] or 0) / fight.samples, (fight.given[row.key] or 0) / fight.samples
        -- A set's "once every N seconds" limit only when no slotted skill also gives this effect.
        local limit = not row.fromSkill and skills.limits[row.name] or nil
        if limit then
            local most = limit.dur / limit.cd
            share, given = math.min(1, share / most), math.min(1, given / most)
        end
        -- A class passive's effect that never showed this fight (it may only reach others) is left out.
        if not (row.passive and share == 0) then
            list[#list + 1] = { key = row.key, name = row.name, kind = row.kind, pct = share, given = given, limited = limit ~= nil }
        end
    end
    table.sort(list, function(a, b)
        if a.pct ~= b.pct then return a.pct > b.pct end
        return a.name < b.name
    end)
    return list
end

-- Events
local healNames = {}         -- raw ability name -> its formatted name (formatted once)
-- The big-heal buffs (Major and Minor Mending and the like) you carry right now.
local function MendingOn(x)
    local on = {}
    for _, e in ipairs(LibFury.Fight.Buffs("player")) do
        if x.mending[e.name] then on[e.name] = true end
    end
    return on
end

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
    -- Kept by name ("Name^Mx" made plain, the same way Review reads the group's names); a heal with no
    -- target name still counts, but its list is kept for no one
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
    Now.Overheal(F.oh, now, target, overflow, DIRECT[result] == true, hitValue + overflow)
    if F.x then
        local top = F.x.top
        if #top < TOP_HEALS or raw > top[#top].v then
            top[#top + 1] = { v = raw, on = MendingOn(F.x) }
            table.sort(top, function(a, b) return a.v > b.v end)
            if #top > TOP_HEALS then table.remove(top) end
        end
    end
end

-- Damage your shields absorbed, on you and your group.
local shieldNames = {}       -- skill id -> its formatted name
local function ShieldName(id)
    local name = shieldNames[id]
    if not name then
        name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
        shieldNames[id] = name
    end
    return name
end

local function OnShield(amount, id)
    if not F then return end
    F.shielded = F.shielded + amount
    local name = ShieldName(id)
    F.absorbed[name] = (F.absorbed[name] or 0) + amount
end

-- Report: who each cast reached. Every skill is followed; the report keeps the ones that absorbed damage.
local function CloseCast(name)
    local cast = F.reaching[name]
    F.reaching[name] = nil
    local by = F.reach[name]
    if not by then
        by = { casts = 0, players = 0, most = 0, group = 0, missed = {} }
        F.reach[name] = by
    end
    local reached, landed = 0, F.landed[name] or {}
    for tag, member in pairs(cast.members) do
        if (landed[tag] or 0) >= cast.at - LANDS_EARLY then
            reached = reached + 1
        else
            local miss = by.missed[member.who] or { n = 0, far = 0 }
            miss.n, miss.far = miss.n + 1, miss.far + (member.far and 1 or 0)
            by.missed[member.who] = miss
        end
    end
    by.casts, by.players, by.most = by.casts + 1, by.players + reached, math.max(by.most, reached)
    by.group = math.max(by.group, cast.size)
end

local function OpenCast(name, now)
    if GetGroupSize() < GROUP_SHIELD then return end
    if F.reaching[name] then CloseCast(name) end
    local cast = { at = now, members = {}, size = 0 }
    for _, tag in ipairs(LibFury.Fight.GroupTags()) do
        if IsUnitOnline(tag) and not IsUnitDead(tag) then
            local far = not AreUnitsEqual(tag, "player") and not IsUnitInGroupSupportRange(tag)
            cast.members[tag] = { who = HT.Who(tag), far = far }
            cast.size = cast.size + 1
        end
    end
    F.reaching[name] = cast
end

local function CloseCasts(now, age)
    for name, cast in pairs(F.reaching) do
        if now - cast.at >= age then CloseCast(name) end
    end
end

local function OnOwnEffect(change, _, _, tag, _, _, _, _, _, _, _, _, _, _, id)
    if not F or change == EFFECT_RESULT_FADED then return end
    if tag == "player" then tag = GetLocalPlayerGroupUnitTag() end
    if not tag then return end
    local name = ShieldName(id)
    local landed = F.landed[name]
    if not landed then
        landed = {}
        F.landed[name] = landed
    end
    landed[tag] = GetFrameTimeMilliseconds()
end

local function OnSlotUsed(slot)
    if F and slot == 1 then F.lightAt = GetFrameTimeMilliseconds() end   -- a light attack
end

-- A skill of yours that went off.
local function OnCast(slot, _, id)
    if not F then return end
    local now = GetFrameTimeMilliseconds()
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
    OpenCast(name, now)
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
-- One member in range: which of the grid's buffs they have, and which of those are yours.
local function SampleBuffs(m, tag, cols)
    local has = {}
    for _, e in ipairs(LibFury.Fight.Buffs(tag)) do
        local name, byMe = e.name, e.byMe
        if byMe then
            has[name] = "me"
        elseif not has[name] then
            has[name] = "other"
        end
    end
    for _, col in ipairs(cols) do
        if has[col] then m.has[col] = (m.has[col] or 0) + 1 end
        if has[col] == "me" then m.mine[col] = (m.mine[col] or 0) + 1 end
    end
end

local function Members()
    local cols = {}
    for _, line in ipairs(HT.HudLines("grid")) do
        if HT.LineOn("grid", line.key) then cols[#cols + 1] = LibFury.Roles.EffectName(line.key) end
    end
    if #cols == 0 then return end
    F.cols = cols
    for _, tag in ipairs(LibFury.Fight.GroupTags()) do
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
            SampleBuffs(m, tag, cols)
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
-- Your effect on the enemy that carries the name of one of your weapon enchants: counted once per look.
local function CountEnchant(x, norm, name, seen)
    for _, header in ipairs(x.enchants) do
        if string.find(header, norm, 1, true) then
            seen[norm] = true
            local clean = zo_strformat(SI_ABILITY_NAME, name)
            x.ench[clean] = (x.ench[clean] or 0) + 1
            return
        end
    end
end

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
            CountEnchant(x, norm, name, seen)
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

-- Synergies you take: LibFury's fight counter tells them apart.
local function CountsTaken() return listening and HT.SV().fightsOn and HT.LineOn("keep", "took") end
Now.User(function(Want)
    -- A kept fight has its charges only while LibFury's fight counter runs
    if listening then Want("time") end
    if CountsTaken() then Want("took") end
    return listening
end)
Now.OnSynergy(function(name)
    if F and F.took then F.took[name] = (F.took[name] or 0) + 1 end
end)

-- What the test counts: the rows that are up and reach others.
local function CountGiven(up, now)
    local target = LibFury.Fight.Target()
    for key in pairs(up) do
        local row = sk.byKey[key]
        if row and HT.Skills.ForOthers(sk, row, now, target) then F.given[key] = (F.given[key] or 0) + 1 end
    end
end

local function Sample()
    if not F or resting then return end
    local now = GetFrameTimeMilliseconds()
    F.ticks = F.ticks + 1
    CloseCasts(now, SHIELD_MS)
    local hpSum, hpN = 0, 0
    for _, tag in ipairs(LibFury.Fight.GroupTags()) do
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
    -- While you are dead the game reports empty magicka and stamina. That is not running dry: no
    -- lowest value, no time dry, no time full and no spike reading are taken then.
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
    F.boss = F.boss or LibFury.Fight.BossName()
    if F.ticks % UPTIME_EVERY == 0 then
        local up = HT.Skills.Up(sk, now, LibFury.Fight.Target())
        for key in pairs(F.x and up or {}) do
            if not F.x.first[key] then F.x.first[key] = now - F.startMs end
        end
        local target = F.x and LibFury.Fight.Target()
        if target then ReadTarget(F.x, now - F.startMs, target) end
        if DoesUnitExist("boss1") and (HT.SV().fightsOn or HT.Test.Running()) then Members() end
        F.samples = F.samples + 1
        for key in pairs(up) do F.up[key] = (F.up[key] or 0) + 1 end
        CountGiven(up, now)
    end
end

-- Start and end of a fight
local function NewExtra()
    local x = {
        burst = 0, kindBy = {}, first = {}, ults = 0, ultGain = 0, ultLast = (GetUnitPower("player", POWERTYPE_ULTIMATE)),
        targetSamples = 0, ob = 0, obMine = 0, obName = Norm(GetAbilityName(OFF_BALANCE_ID)), ench = {}, enchants = {},
        buffs = {}, open = {}, reach = {}, hp = {}, spikes = 0, spikeMag = 0, spikeLow = 1, spikeAt = -SPIKE_GAP,
        top = {}, mending = {}, stacks = {}, armorSum = 0, armorMax = 0,
        breach = { [LibFury.Roles.EffectName("Major Breach")] = 5948, [LibFury.Roles.EffectName("Minor Breach")] = 2974 },
    }
    for _, weapon in ipairs(LibFury.Loadout.Weapons()) do
        if weapon.enchant ~= "" then x.enchants[#x.enchants + 1] = zo_strlower(weapon.enchant) end
    end
    for _, row in ipairs(sk.rows) do
        if row.kind == "buff" then x.buffs[row.name] = true end
    end
    for _, english in ipairs(MENDING) do x.mending[LibFury.Roles.EffectName(english)] = true end
    return x
end

local Loop = LibFury.Fight.Every(TICK, Sample)

local function Start()
    sk = HT.Skills.Scan()
    resting = false
    local now = GetFrameTimeMilliseconds()
    F = {
        startMs = now, time = os.time(), zone = zo_strformat("<<1>>", GetUnitZone("player")),
        casts = 0, woven = 0, lightAt = 0, castAt = 0, early = 0, healing = 0, overheal = 0, shielded = 0,
        absorbed = {}, reaching = {}, reach = {}, landed = {},
        syn = {}, heals = {}, health = {}, deaths = {},
        ticks = 0, samples = 0, up = {}, given = {}, dryMs = 0, fullMs = 0, backTicks = 0,
        rawBy = {}, rawWin = {}, winBy = {}, castBy = {}, activeWin = {}, members = {},
        took = CountsTaken() and {} or nil,
        low = { [POWERTYPE_MAGICKA] = 1, [POWERTYPE_STAMINA] = 1 },
        oh = Now.NewOverheal(),
    }
    if HT.Fights.Needed() and HT.AnyFacts() then F.x = NewExtra() end
    Loop(true)
end

local function Finish(endMs)
    F, waiting = F or waiting, nil
    if not F then return end
    Loop(false)
    local fight, skills = F, sk
    local ended = endMs or GetFrameTimeMilliseconds()
    CloseCasts(ended, CAST_CUT)
    F = nil
    local ms = ended - fight.startMs
    if ms < 3000 then return end
    local record = I.Record(fight, skills, ms)
    for _, fn in ipairs(endListeners) do fn(record, fight, skills) end
    return record
end

-- LibFury's fight bounds: "start", or "end" 3 seconds after you left combat (leftAt).
local function OnFight(kind, _, leftAt)
    if kind == "start" then
        waiting = nil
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
            if before then row.untilMs, row.groupUntil = before.untilMs, before.groupUntil end
        end
    end
end

-- The last boss died, or one came back: until then nothing is counted (every reader above needs F).
local function OnBreak(out, _, byBoss)
    if not byBoss then
        resting = out   -- out of combat, and the fight may still go on: these seconds are not part of what you kept up
        return
    end
    if out then
        if F then CloseCasts(GetFrameTimeMilliseconds(), CAST_CUT) end
        F, waiting = nil, F
    else
        F, waiting = F or waiting, nil
        Rescan()
    end
end

-- The game's events come through LibFury's shared fight reader: when Tank Toolset or another Fury
-- addon reads the same feed, the game sends it once for both.
local LFF = LibFury.Fight
local FEEDS = {
    fight = OnFight,
    fightBreak = OnBreak,
    slotUsed = OnSlotUsed,
    cast = OnCast,
    death = function(tag, isDead) OnDeath(nil, tag, isDead) end,
    bars = Rescan,
    playerHeal = function(...) OnHeal(nil, ...) end,
    shieldGiven = OnShield,
    ownEffect = OnOwnEffect,
}
local EXTRA_FEEDS = {
    groupEffect = function(...) OnGroupEffect(nil, ...) end,
    ultimate = function(...) OnUltimate(nil, ...) end,
}

local function Listen(on)
    if on == listening then return end
    listening = on
    Now.Refresh()
    for feed, fn in pairs(FEEDS) do
        if on then LFF.On(NAME, feed, fn) else LFF.Off(NAME, feed) end
    end
    if on then
        if LFF.InFight() and not F and not waiting then Start() end
    else
        Loop(false)
        F, sk, waiting = nil, nil, nil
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
    local facts = HT.Fights.Needed()
    Listen(facts or HT.Test.Running())
    ListenFeed("groupEffect", facts and sv.xReach)
    ListenFeed("ultimate", facts and sv.xUlt)
end
HT.OnRefresh(FI.Refresh)

I.FI, I.WINDOW_MS, I.GROUP_SHIELD, I.MENDING, I.CloseReach = FI, WINDOW_MS, GROUP_SHIELD, MENDING, CloseReach
