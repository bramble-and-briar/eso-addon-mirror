-- Charges: effects you build up and then spend on a skill (Crux, Seething Fury, Bound Armaments, Grim Focus).
-- How many you have, how many you had when each skill went off, and what the weaker casts cost.
-- How it reads the game and what it can't see: docs/CODE-NOTES.md, "Charges.lua".

local L = LibFury
local Roles = L.Roles
local FR, N, Clean = L.Fight, Roles.Now, L.Text.Clean
local Ch = {}
Roles.Charges = Ch

local NAME = "LibFury_Charges"
local TICK = 500                 -- ms between two looks at what you hold
local BEFORE_MS = 400            -- charges that went this long before a skill's cast were spent by it
local AFTER_MS = 800             -- ... or this long after it
local NATURAL_S = 0.5            -- an effect that fades this close to its own end ran out
local SPEND_WORD = "consum"      -- English skill texts say so of the skills that spend
local TAKEN_WORD = "damage taken" -- ... in the sentence of one that cuts the damage you take
local HOLD_WORD = "active "       -- ... and "per active Crux" of what counts the charges you hold
local HELD_LOW = 1.5             -- fewer charges held than this, on average, is worth a line
local CAP_SHARE = 0.2            -- full for more than this share of a fight is worth a line
local LOST_BAD = 0.05            -- this share of your damage lost is a red line

-- effects: the ids of the effect. full: the charges of a full cast. most: the most you can hold. skills: the skills
-- that spend it, each with its own full; without the list, every skill whose text names the effect has to do with it.
-- gain: damage per charge. soft: spending early can be right. held: skills count what you hold. caps: full adds nothing.
local KINDS = {
    { key = "crux", effects = { 184220 }, full = 3, most = 3, gain = 0.33, soft = true, held = true },
    { key = "whip", effects = { 122658 }, most = 3, gain = 0.33, skills = { [20805] = 3 } },
    { key = "arms", effects = { 203447 }, most = 8, caps = true, skills = { [24165] = 4 } },
    { key = "focus", effects = { 122585, 122586, 122587 }, most = 10, caps = true, skills = { [61902] = 5, [61919] = 5, [61927] = 4 } },
}
local GAIN_TEXT = "|c%x%x%x%x%x%x33|r"   -- how a skill's text writes the 33 of "33% per charge"
local byEffect, byKey = {}, {}
for _, kind in ipairs(KINDS) do
    byKey[kind.key] = kind
    for _, id in ipairs(kind.effects) do byEffect[id] = kind end
end

local function Say(id, ...) return string.format(GetString(id), ...) end

-- What a skill's own text says, in lower case, read once.
local texts = {}
local function TextOf(id)
    local text = texts[id]
    if not text then
        text = zo_strlower(GetAbilityDescription(id))
        texts[id] = text
    end
    return text
end

local function EffectName(kind) return zo_strformat(SI_ABILITY_NAME, GetAbilityName(kind.effects[1])) end

local function Relates(kind, id)
    if kind.skills then return kind.skills[id] ~= nil end
    return string.find(TextOf(id), zo_strlower(EffectName(kind)), 1, true) ~= nil
end

-- Skills seen spending a kind's charges: the game does not say which skills do.
local learned = {}
local function Spends(kind, id)
    if kind.skills or learned[id] then return true end
    return L.LANG == "en" and string.find(TextOf(id), SPEND_WORD, 1, true) ~= nil
end

-- Does a cast of this skill hit harder for each charge? Of the skills found by their text, the ones that spend
-- and name the number.
local function Gains(kind, id)
    if not kind.gain then return false end
    return kind.skills ~= nil or (Spends(kind, id) and string.find(TextOf(id), GAIN_TEXT) ~= nil)
end

-- What a skill or passive gives for each charge you hold: { rate = the percent, text = the game's own sentence },
-- or false. Found by the words of the English skill texts ("per active Crux"), so only there.
local holds = {}
local function ReadHold(kind, id)
    local mark = HOLD_WORD .. zo_strlower(EffectName(kind))
    local plain = string.gsub(string.gsub(GetAbilityDescription(id, nil, "player"), "|c%x%x%x%x%x%x", ""), "|r", "")
    for sentence in string.gmatch(plain, "[^%.]+") do
        local rate = string.find(zo_strlower(sentence), mark, 1, true) and tonumber(string.match(sentence, "(%d+)%%"))
        local taken = string.find(zo_strlower(sentence), TAKEN_WORD, 1, true) ~= nil
        if rate then return { rate = rate, text = zo_strtrim(sentence) .. ".", taken = taken } end
    end
    return false
end

local function Holds(kind, id)
    local known = holds[id]
    if known == nil then
        known = L.LANG == "en" and Relates(kind, id) and ReadHold(kind, id)
        holds[id] = known
    end
    return known
end

-- Calls fn(id) for each passive you bought in your class lines, subclass lines and class mastery.
local function LinePassives(line, fn)
    for index = 1, GetNumSkillAbilities(SKILL_TYPE_CLASS, line) do
        local _, _, _, passive, _, purchased = GetSkillAbilityInfo(SKILL_TYPE_CLASS, line, index)
        if passive and purchased then fn(GetSkillAbilityId(SKILL_TYPE_CLASS, line, index, false)) end
    end
end
local function EachPassive(fn)
    local classId = GetUnitClassId("player")
    for line = 1, GetNumSkillLines(SKILL_TYPE_CLASS) do
        local _, _, isActive, _, _, _, isClassMastery = GetSkillLineDynamicInfo(SKILL_TYPE_CLASS, line)
        local mine = isActive or (isClassMastery and GetSkillLineClassId(SKILL_TYPE_CLASS, line) == classId)
        if mine then LinePassives(line, fn) end
    end
end

-- Everything on your bars and among your passives that counts the charges you hold: { { name, rate, text } }.
local function Gives(kind)
    local list, seen = {}, {}
    local function Look(id)
        local hold = Holds(kind, id)
        local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
        if not hold or seen[name] then return end
        seen[name] = true
        list[#list + 1] = { name = name, rate = hold.rate, text = hold.text, taken = hold.taken }
    end
    L.Loadout.EachSkill(Look)
    EachPassive(Look)
    return list
end

-- The kinds your two bars use: { kind, name, full }, read again when the bars change.
local function AddKinds(found, list, id)
    for _, kind in ipairs(KINDS) do
        if not found[kind.key] and Relates(kind, id) then
            found[kind.key] = true
            local name = kind.skills and zo_strformat(SI_ABILITY_NAME, GetAbilityName(id)) or EffectName(kind)
            list[#list + 1] = { kind = kind, name = name, full = kind.skills and kind.skills[id] or kind.full }
        end
    end
end
local Active = L.Loadout.Cached(function()
    local found, list = {}, {}
    L.Loadout.EachSkill(function(id) AddKinds(found, list, id) end)
    return list
end)

-- What you have now: the charges and when the effect ends (game seconds, 0 = none).
local function Have(kind)
    for _, e in ipairs(FR.Buffs("player")) do   -- lean-ok: every effect on you is asked whether it is this kind
        if byEffect[e.id] == kind then return e.stacks, e.ending end
    end
    return 0, 0
end

-- For the rotation bar: the charges a skill spends ({ key, full, most }), or the ones it builds ({ key, most }), or nil.
-- In a language whose texts don't say "spends", the damage named per charge tells the two apart.
local function SpendsOf(kind, id)
    return Spends(kind, id) or string.find(TextOf(id), GAIN_TEXT) ~= nil
end
function Ch.SpendBy(id)
    for _, kind in ipairs(KINDS) do
        if Relates(kind, id) and SpendsOf(kind, id) then
            return { key = kind.key, full = kind.skills and kind.skills[id] or kind.full, most = kind.most }
        end
    end
end
function Ch.BuildBy(id)
    for _, kind in ipairs(KINDS) do
        if not kind.skills and Relates(kind, id) and not SpendsOf(kind, id) then
            return { key = kind.key, most = kind.most }
        end
    end
end
function Ch.Held(key) return (Have(byKey[key])) end

-- What cuts the damage you take for each charge you hold: { { kind, name, rate } }, read again when the bars change.
local TakenList = L.Loadout.Cached(function()
    local list = {}
    for _, a in ipairs(Active()) do
        for _, g in ipairs(a.kind.held and Gives(a.kind) or {}) do
            if g.taken then list[#list + 1] = { kind = a.kind, name = g.name, rate = g.rate } end
        end
    end
    return list
end)

-- The damage taken that the charges you hold now cut: what is left of a hit (1 = all of it) and the list, each
-- entry with its value now. Every such effect is its own multiplier, on top of Protection and champion stars.
function Ch.TakenLess()
    local left, list = 1, TakenList()
    for _, g in ipairs(list) do
        g.value = g.rate / 100 * Have(g.kind)
        left = left * (1 - g.value)
    end
    return left, list
end

-- The line of What you keep up: one row per kind your bars use.
function Ch.Draw(R, T)
    for _, a in ipairs(Active()) do
        local have = Have(a.kind)
        local color = (have >= a.full and T.GOOD) or (have == 0 and T.MUTED) or T.TEXT
        R.Add(a.name, Say(SI_LIBFURY_CHG_OF, have, a.kind.most), { color = color })
    end
end

-- The fight
local F                          -- the fight being read: { kinds = { key = stat }, list = { stat }, total = damage }
local last                       -- what the last fight said (Ch.Report)
local hitNames = {}              -- ability id of a hit -> its name

local function SpenderOf(st, cast)
    local by = st.by[cast.id]
    if not by then
        by = { name = cast.name, n = 0, weak = 0, zero = 0, dmg = 0, lost = 0, at = {} }
        st.by[cast.id] = by
    end
    return by
end

-- one = 1 counts a cast, -1 takes it out again.
local function Tally(st, cast, one)
    local by, had = SpenderOf(st, cast), math.min(cast.had, st.full)
    by.n, by.at[had + 1] = by.n + one, (by.at[had + 1] or 0) + one
    if had < st.full then by.weak = by.weak + one end
    if had == 0 then by.zero = by.zero + one end
end

-- A cast's damage is known once the next one starts: what the missing charges would have added.
local function Close(st)
    local cast = st.open
    st.open = nil
    if not cast or cast.dmg == 0 then return end
    local by, gain, had = SpenderOf(st, cast), st.kind.gain, math.min(cast.had, st.full)
    by.dmg = by.dmg + cast.dmg
    if had < st.full then by.lost = by.lost + cast.dmg * ((1 + gain * st.full) / (1 + gain * had) - 1) end
end

local function Learn(st, id)
    if Spends(st.kind, id) then return end
    learned[id] = true
    for _, cast in ipairs(st.maybe[id] or {}) do Tally(st, cast, 1) end
    st.maybe[id] = nil
end

-- Charges went down. By a cast just before: that skill spent them. At the effect's own end: they ran out.
-- Else the cast can still come (the game tells the effect first), so the fall is kept for it.
local function Fell(st, from, now, natural)
    if IsUnitDead("player") then return end
    local cast = st.cast
    if cast and now - cast.at <= AFTER_MS then return Learn(st, cast.id) end
    -- a cast the game stopped that took the charges with it all the same: it spent them, so it counts again
    local stopped = st.stopped
    st.stopped = nil
    if stopped and now - stopped.at <= AFTER_MS then
        Learn(st, stopped.id)
        return Tally(st, stopped, 1)
    end
    if natural then
        st.expired, st.expiries = st.expired + from, st.expiries + 1
        return
    end
    st.fall = { from = from, at = now }
end

-- A fade is only looked at a frame later: some effects fade and come back to change their count.
local function Settle(st, now)
    local fade = st.fade
    if not fade or now <= fade.at then return end
    st.fade = nil
    Fell(st, fade.from, fade.at, fade.natural)
end

local function OnEffect(_, changeType, _, _, _, _, endTime, stackCount, _, _, _, _, _, _, _, abilityId)
    local kind = byEffect[abilityId]
    local st = kind and F and F.kinds[kind.key]
    if not st then return end
    local now = GetFrameTimeMilliseconds()
    Settle(st, now)
    if changeType == EFFECT_RESULT_FADED then
        local natural = GetGameTimeSeconds() >= st.ends - NATURAL_S
        if st.cur > 0 then
            st.fade = { from = st.cur, at = now, natural = natural }
        end
        st.cur = 0
        return
    end
    local from, count = st.cur, stackCount
    if st.fade then from, st.fade = st.fade.from, nil end
    st.cur, st.ends = count, endTime
    if count < from then Fell(st, from, now, false) end
end

-- had = for the cast that started the fight: the charges you had when you pressed it.
local function CastOf(st, id, name, now, had)
    Settle(st, now)
    local fall = st.fall
    st.fall = nil
    local spent = fall ~= nil and now - fall.at <= BEFORE_MS
    if had then spent = had > st.cur end
    local cast = { id = id, name = Clean(name), at = now, had = had or (spent and fall.from or st.cur), dmg = 0, spent = spent }
    st.cast, st.stopped = cast, nil
    if spent then Learn(st, id) end
    if Spends(st.kind, id) then
        Tally(st, cast, 1)
    else
        st.maybe[id] = st.maybe[id] or {}
        table.insert(st.maybe[id], cast)
    end
    if Gains(st.kind, id) then
        Close(st)
        st.open = cast
    end
end

-- A skill pressed outside a fight may turn out to be the cast that starts one: what you had then is kept for it.
local pressed

local function OnPressOut(_, _, id)
    pressed = nil
    for _, a in ipairs(Active()) do
        if Relates(a.kind, id) then
            pressed = pressed or { id = id, had = {} }
            pressed.had[a.kind.key] = Have(a.kind)
        end
    end
end

local function OnCast(_, _, id, name, pressedAt)
    if not F or N.Fight().bossDown then return end
    local now = GetFrameTimeMilliseconds()
    local seen = pressedAt and pressed and pressed.id == id and pressed.had or nil
    for _, st in ipairs(F.list) do
        if Relates(st.kind, id) then CastOf(st, id, name, now, seen and seen[st.kind.key]) end
    end
end

-- The cast just counted was stopped before it went off: it leaves the counts, unless the charges already went.
local function StopOf(st, id)
    local cast = st.cast
    if not cast or cast.id ~= id or cast.spent then return end
    st.cast, st.stopped = nil, cast
    if st.open == cast then st.open = nil end
    local maybe = st.maybe[id]
    if maybe and maybe[#maybe] == cast then
        maybe[#maybe] = nil
        return
    end
    Tally(st, cast, -1)
end

local function OnCastStopped(_, _, id)
    if not F then return end
    for _, st in ipairs(F.list) do StopOf(st, id) end
end

local function OnDamage(_, isError, abilityName, _, _, _, _, _, targetType, hitValue, _, _, _, _, _, abilityId)
    if isError or not F or hitValue <= 0 or targetType == COMBAT_UNIT_TYPE_PLAYER then return end
    F.total = F.total + hitValue
    local name = hitNames[abilityId]
    if not name then
        name = Clean(abilityName)
        hitNames[abilityId] = name
    end
    for _, st in ipairs(F.gainful) do
        if st.open and st.open.name == name then st.open.dmg = st.open.dmg + hitValue end
    end
end

local function Sample()
    if not F or N.Fight().bossDown then return end
    local now = GetFrameTimeMilliseconds()
    for _, st in ipairs(F.list) do
        Settle(st, now)
        st.looks, st.sum = st.looks + 1, st.sum + st.cur
        if st.cur >= st.kind.most then st.cap = st.cap + 1 end
    end
end
local Loop = FR.Every(TICK, Sample)

-- The game tells an effect's changes only while a fight with one of its skills is read.
local function Watch(kind, on)
    for _, id in ipairs(kind.effects) do
        local name = NAME .. id
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_EFFECT_CHANGED)
        if on then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_EFFECT_CHANGED, OnEffect)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, id, REGISTER_FILTER_UNIT_TAG, "player")
        end
    end
end

local function Begin()
    local active = Active()
    if #active == 0 or N.Fight().over then return end
    F = { kinds = {}, list = {}, gainful = {}, total = 0 }
    for _, a in ipairs(active) do
        local have, ends = Have(a.kind)
        local st = { kind = a.kind, name = a.name, cur = have, full = a.full, ends = ends, looks = 0, sum = 0, cap = 0,
            expired = 0, expiries = 0, by = {}, maybe = {}, gives = a.kind.held and Gives(a.kind) or nil }
        F.kinds[a.kind.key], F.list[#F.list + 1] = st, st
        if a.kind.gain then F.gainful[#F.gainful + 1] = st end
        Watch(a.kind, true)
    end
    FR.On(NAME, "cast", OnCast)
    FR.On(NAME, "castStopped", OnCastStopped)
    if #F.gainful > 0 then FR.On(NAME, "playerDamage", OnDamage) end
    Loop(true)
end

-- What one kind did in the fight, as it is kept with the fight; nil when there is nothing to say.
local function KindReport(st, total, now)
    Settle(st, now)
    Close(st)
    local spenders = {}
    for _, by in pairs(st.by) do
        by.lost = zo_round(by.lost)
        if by.n > 0 then spenders[#spenders + 1] = by end
    end
    if #spenders == 0 and st.sum == 0 then return nil end
    table.sort(spenders, function(a, b) return a.name < b.name end)
    local kind = st.kind
    return { key = kind.key, name = st.name, full = st.full, most = kind.most, looks = st.looks, sum = st.sum, cap = st.cap,
        expired = st.expired, expiries = st.expiries, total = total, by = spenders, gives = st.gives }
end

local function Finish()
    if not F then return end
    Loop(false)
    FR.Off(NAME, "cast")
    FR.Off(NAME, "castStopped")
    FR.Off(NAME, "playerDamage")
    local now = GetFrameTimeMilliseconds()
    local report = {}
    for _, st in ipairs(F.list) do
        Watch(st.kind, false)
        report[#report + 1] = KindReport(st, F.total, now)
    end
    F, last = nil, #report > 0 and report or nil
end

FR.On(NAME, "pressOut", OnPressOut)

N.OnFight(function(what)
    if what == "start" then
        Finish()
        last = nil
        Begin()
    elseif what == "end" then
        Finish()
    elseif F then
        Loop(what == "back")
    end
end)

-- The charges of the fight that just ended, for its record (Fight.Record puts it there). A toolset can ask
-- before this file was told about the end.
function Ch.Report()
    Finish()
    return last
end

-- "What to fix"

-- "with 2: 3 · with 1: 1 · with 0: 2", the fullest first.
local function Breakdown(by, full)
    local parts = {}
    for had = full - 1, 0, -1 do
        local n = by.at[had + 1] or 0
        if n > 0 then parts[#parts + 1] = Say(SI_LIBFURY_CHG_WITH, had, n) end
    end
    return table.concat(parts, " · ")
end

-- A charge that has its skill's name ("Grim Focus") is written "charges".
local function SpenderFix(Add, T, k, by)
    local charge = k.name ~= by.name and k.name or GetString(SI_LIBFURY_CHG_WORD)
    if by.weak == 0 then
        return Add("good", Say(SI_LIBFURY_CHG_FIX_FULL, by.name, k.full, charge), GetString(SI_LIBFURY_NOTHING_TO_FIX))
    end
    local title = Say(SI_LIBFURY_CHG_FIX_WEAK, by.name, k.full, charge, by.weak, by.n)
    local breakdown = Breakdown(by, k.full)
    if by.lost > 0 and k.total > 0 then
        local share = by.lost / k.total
        local detail = Say(SI_LIBFURY_CHG_FIX_LOST, L.Num(by.lost), T.Fmt("%.1f", share * 100), breakdown)
        return Add(share >= LOST_BAD and "bad" or "warn", title, detail)
    end
    Add("warn", title, Say(byKey[k.key].soft and SI_LIBFURY_CHG_FIX_SOFT or SI_LIBFURY_CHG_FIX_PLAIN, breakdown))
end

-- What the charges you held were worth: a line for each skill and passive that counts them, with the game's own
-- sentence under it. With none found, how many you held.
local function HeldFixes(Add, T, k)
    local held = k.sum / k.looks
    local level, average = held < HELD_LOW and "warn" or "good", T.Fmt("%.1f", held)
    if #(k.gives or {}) == 0 then
        return Add(level, Say(SI_LIBFURY_CHG_FIX_HELD, k.name, average, k.most), GetString(SI_LIBFURY_CHG_FIX_HELD_DETAIL))
    end
    for _, g in ipairs(k.gives) do
        local got = T.Fmt("%.1f", held * g.rate)
        Add(level, Say(SI_LIBFURY_CHG_FIX_GIVES, g.name, got, g.rate * k.most, k.name, average, k.most), g.text)
    end
end

local function KindFixes(Add, T, k, role)
    for _, by in ipairs(k.by) do SpenderFix(Add, T, k, by) end
    if k.looks == 0 then return end
    if byKey[k.key].held and role ~= "dps" then HeldFixes(Add, T, k) end
    if k.expiries > 0 then
        Add("warn", Say(SI_LIBFURY_CHG_FIX_RAN_OUT, k.name, k.expiries, k.expired), GetString(SI_LIBFURY_CHG_FIX_RAN_OUT_DETAIL))
    end
    if byKey[k.key].caps and k.cap / k.looks > CAP_SHARE then
        Add("warn", Say(SI_LIBFURY_CHG_FIX_CAP, k.name, zo_round(k.cap * 100 / k.looks)), GetString(SI_LIBFURY_CHG_FIX_CAP_DETAIL))
    end
end

-- Adds the lines about charges to a fight's "What to fix". charges = rec.charges (nil in older fights),
-- role = "tank", "healer" or "dps": only the first two are told how many they held.
function Ch.Fixes(Add, T, charges, role)
    for _, k in ipairs(charges or {}) do KindFixes(Add, T, k, role) end
end
