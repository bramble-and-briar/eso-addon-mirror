-- Sample entries: what a tracker shows with "sample data" on (and in the editor's preview), per trigger type,
-- moving like the real thing.

local DT = DebuffTracker
local T = DT.Triggers
local C = DT.Const
local Units = DT.Units
local Compile, TimerState, UltState, PowerState, Summarize = T.Compile, T.TimerState, T.UltState, T.PowerState, T.Summarize
local GateState, MissingState, ReadyState, WithExtras = T.Parts.GateState, T.Parts.MissingState, T.Parts.ReadyState, T.Parts.WithExtras

local TEST_UNITS = { "Iron Atronach", "Ogrim Brute", "Dremora Kynval", "Daedroth", "Lurcher", "Skeever" }

local function Cycle(now, period, offset)
    local phase = (now + offset) % period
    return now - phase, now - phase + period
end

-- Sample entries for "above heads": over every group member when grouped, else over yourself, so
-- the look can be designed anywhere. Alternates present / missing so both looks are visible.
local function HeadTestStates(tracker, c, now)
    local out = {}
    local tags = Units.GroupTags(true)
    local groups = #c.groups > 0 and c.groups or { { label = c.missingName, icon = c.icon } }
    local tr = tracker.trigger
    for ti, tag in ipairs(tags) do
        for gi, g in ipairs(groups) do
            local missing = tr.mode == "missing" or (tr.mode == "always" and (ti + gi) % 3 == 0)
            local s
            if missing then
                s = MissingState("test:" .. tag .. ":" .. gi, g.label, g.icon, Units.NameForTag(tag), false, false)
            else
                local period = 10 + gi * 4 + ti
                local phase = (now + ti * 3 + gi) % period
                s = {
                    key = "test:" .. tag .. ":" .. gi, name = g.label, unitName = Units.NameForTag(tag), icon = g.icon,
                    start = now - phase, expire = now - phase + period, duration = period, stacks = gi == 2 and 2 or 0,
                    active = true, isTarget = false, isBoss = false, mine = true, order = gi,
                }
            end
            s.unitTag = tag
            s.preview = true
            out[#out + 1] = s
        end
    end
    return out
end

local TestStatesOne
-- A buff / ability-timer trigger with no abilities yet has nothing to show: it adds no sample
-- entries (an extra trigger just added would bring four fake enemies with it). With nothing
-- listed anywhere, one placeholder entry keeps the window visible while it's being set up.
local function EmptyTrigger(tr)
    return (tr.type == "effect" or tr.type == "combat") and #tr.abilityIds == 0 and #tr.names == 0
end

function T.TestStates(tracker, now)
    if tracker.display.type == "heads" or tracker.display.type == "onframes" then
        return WithExtras(tracker, now, function(t, n, out)
            for _, s in ipairs(TestStatesOne(t, n)) do out[#out + 1] = s end
            return out
        end)
    end
    local anyFilled = not EmptyTrigger(tracker.trigger)
    for _, x in ipairs(tracker.extraTriggers or {}) do anyFilled = anyFilled or not EmptyTrigger(x) end
    local placeholder = false
    return WithExtras(tracker, now, function(t, n, out)
        if EmptyTrigger(t.trigger) then
            if anyFilled or placeholder then return out end
            placeholder = true
            local one = TestStatesOne(t, n)[1]
            if one then out[#out + 1] = one end
            return out
        end
        local first = #out + 1
        for _, s in ipairs(TestStatesOne(t, n)) do out[#out + 1] = s end
        -- "One entry: how many have it": the sample is one entry too
        if t.trigger.type == "effect" and t.trigger.summary and #out >= first then Summarize(t, Compile(t), out, first, n) end
        return out
    end)
end

-- a sample entry that runs `period` seconds over and over (offset: where in its run it starts)
local function Timed(tr, now, key, name, icon, unit, period, offset, extra)
    local start, expire = Cycle(now, period, offset)
    local s = {
        key = key, name = name, unitName = unit, icon = icon, start = start, expire = expire,
        duration = period, stacks = 0, active = true, isTarget = false, isBoss = false, mine = true,
        order = offset, abilityId = tr.abilityIds[1],
    }
    if extra then for k, v in pairs(extra) do s[k] = v end end
    return s
end

-- Sample entries per trigger type (sample data, the editor's preview)
local function SampleStat(tracker, tr, c, now, out, name, icon)
    local cap = (tr.stat == "penTarget" or tr.stat == "pen") and 18200 or (tr.stat:find("crit") and 125) or 0
    local v = cap > 0 and cap * (0.8 + 0.2 * math.abs(math.sin(now / 3))) or 3200
    -- (the Meter display's caption, accent and number format, as on real entries)
    local fmt = tr.stat:find("crit") and tr.stat ~= "critResist" and "%d%%" or "%d"
    return { { key = "stat", name = C.Label(C.STATS, tr.stat), unitName = TEST_UNITS[1], icon = c.icon, start = 0, expire = 0,
        duration = 0, stacks = 0, active = true, value = v, max = cap > 0 and cap or nil, pct = cap > 0 and v / cap * 100 or 100,
        text = string.format(fmt, math.floor(v)), fmt = fmt, stat = tr.stat, accent = C.STAT_ACCENTS[tr.stat], vsTarget = true,
        caption = (tr.label ~= "" and tr.label) or C.STAT_CAPTIONS[tr.stat],
        detail = "Major Breach 5948, Crusher 2108", order = 1 } }
end

local function SampleGcd(tracker, tr, c, now, out, name, icon)
    -- a skill every 1.2 s, every third a 2.5 s channel
    local cyc = math.floor(now / 1.2)
    local start = cyc * 1.2
    local channel = cyc % 3 == 2
    return { { key = "gcd:test" .. cyc, name = channel and "Radiant Glory" or "Surprise Attack", unitName = "", icon = c.icon,
        start = start, expire = start + 1.0, duration = 1.0, stacks = 0, active = true, mine = true,
        gcdKind = channel and "channel" or "skill", zone = tr.gcdPing and 0.08 or nil, order = 1 } }
end

local function SampleTick(tracker, tr, c, now, out, name, icon)
    -- a tick every 2 s, the gain shown after each
    local start = now - (now % 2)
    return { { key = "tick:" .. tr.powerType, name = C.Label(C.TICK_POWER_TYPES, tr.powerType), unitName = "", icon = c.icon,
        start = start, expire = start + 2, duration = 2, stacks = 0, active = true, fillUp = true, mine = true,
        value = 18000, max = 30000, pct = 60, gain = 1450, gainAt = start, regen = 1450, tickRes = tr.powerType, order = 1 } }
end

local function SampleCombatState(tracker, tr, c, now, out, name, icon)
    local on = math.floor(now / 4) % 2 == 0
    return { { key = "combatState", name = on and tr.combatOnText or tr.combatOffText, unitName = "", icon = c.icon,
        start = on and now - (now % 4) or nil, expire = 0, duration = 0, stacks = 0, active = true, inCombat = on, order = 1 } }
end

local function SampleToggle(tracker, tr, c, now, out, name, icon)
    -- each listed toggle flips on / off every few seconds
    for gi, g in ipairs(#c.groups > 0 and c.groups or { { label = name, icon = icon } }) do
        local on = math.floor((now + gi * 2) / 4) % 2 == 0
        if (on and tr.mode ~= "missing") or (not on and tr.mode ~= "present") then
            out[#out + 1] = { key = "test" .. gi, name = g.label, unitName = "", icon = g.icon, start = now, expire = 0,
                duration = 0, stacks = 0, active = on, toggle = true, slotted = true, isTarget = false, isBoss = false,
                mine = true, order = gi, slot = gi }
        end
    end
    return out
end

local function SampleResource(tracker, tr, c, now, out, name, icon)
    local n = (tr.unit == "group") and 4 or (tr.unit == "boss" and 2 or 1)
    for i = 1, n do
        local pct = 50 + 45 * math.sin(now / 2 + i)
        out[#out + 1] = { key = "test" .. i, name = C.Label(C.POWER_TYPES, tr.powerType), unitName = TEST_UNITS[i],
            icon = c.icon, start = 0, expire = 0, duration = 0, stacks = 0, active = true,
            value = pct * 300, max = 30000, pct = pct, isTarget = i == 1, isBoss = tr.unit == "boss", order = i }
        if tr.powerType == "health" and tr.healthVisuals then
            -- sample: a shield on the first, trauma on the second, can't be healed on the third
            out[#out].healthVisuals = true
            out[#out].shield = (i == 1) and 6000 or 0
            out[#out].trauma = (i == 2 or n == 1) and 4500 or 0
            out[#out].noHeal = (i == 3)
        end
        if tr.calc ~= "none" then
            local v = DT.Procs.Calc(tr.calc, pct, { scalar = tr.calcScalar, start = tr.calcStart, cap = tr.calcCap, div = tr.calcDiv })
            out[i].calc = v
            out[i].calcText = tr.calc == "divide" and DT.Procs.CalcText("divide", v, tr.calcDecimals)
                or string.format("%." .. tr.calcDecimals .. "f", v)
            out[i].text = out[i].calcText
        end
    end
    return out
end

local function SampleCombat(tracker, tr, c, now, out, name, icon)
    if (tr.cooldown or 0) > 0 then
        -- walk through active -> cooldown -> ready
        local cd = math.max(tr.cooldown, tr.duration)
        local period = cd + 3
        local t = now % period
        local start = now - t
        local fake = { start = start, expire = start + tr.duration, duration = tr.duration, cdEnd = start + cd,
            name = name, icon = icon, unitName = "", order = 0, stacks = 0, abilityId = tr.abilityIds[1] }
        out[1] = TimerState("test1", fake, now) or ReadyState("test1", name, icon)
    else
        out[1] = Timed(tr, now, "test1", name, icon, "", tr.duration + 2, 0)
        out[1].duration = tr.duration + 2
    end
    return out
end

local function SampleProcs(tracker, tr, c, now, out, name, icon)
    -- a proc's own tracker: just that proc; otherwise what you have now, or three examples
    -- (active, on cooldown, ready)
    local picks = {}
    if #tr.procOnly > 0 then
        for _, k in ipairs(tr.procOnly) do picks[#picks + 1] = k end
    else
        for _, cand in ipairs(DT.Procs.Candidates(tr)) do picks[#picks + 1] = cand.entry.k end
        if #picks == 0 then picks = { "Burning Spellweave", "Bahsei's Mania", "Roaring Opportunist", "Way of Martial Knowledge", "Pearls of Ehlnofey" } end
    end
    for i, k in ipairs(picks) do
        local e = DT.Procs.Get(k)
        if e and e.on == "power" and e.ultSpent then
            out[#out + 1] = UltState(tr, e, "test" .. i, now)
            out[#out].order = i
        elseif e and e.on == "power" then
            -- the resource drains and refills, so the gauge, the line and the colours can be seen
            local pct = 50 + 48 * math.sin(now / 3 + i)
            out[#out + 1] = PowerState(tr, e, "test" .. i, pct, false)
            out[#out].order = i
        elseif e then
            local d = e.d or 5
            local cd = math.max(e.cd or (d + 6), d)
            local period = cd + 4
            local t = (now + i * 5) % period
            local start = now - t
            local fake = { start = start, expire = start + d, duration = d, cdEnd = start + cd, order = i, stacks = 0 }
            out[#out + 1] = TimerState("test" .. i, fake, now, DT.Procs.DisplayName(e), DT.Procs.Icon(e, tr.procIcon == "set"))
                or ReadyState("test" .. i, DT.Procs.DisplayName(e), DT.Procs.Icon(e, tr.procIcon == "set"))
            out[#out].procKey, out[#out].procKind = e.k, e.t
            if e.gate then
                if e.count then out[#out].stacks = 3 end
                GateState(out[#out], e, 50 + 45 * math.sin(now / 3 + i), e.gate.power == "primary" and "magicka" or nil)
            end
            if e.info then
                local left = 12 - (now + i * 5) % 16
                out[#out].info = left > 0 and left or nil
                out[#out].allies = left > 0 and 4 or 0
            end
            if e.slayer then out[#out].info = 8.1 end
            if e.burst then out[#out].allies = 4 end
        end
    end
    return out
end

-- buffs / debuffs (the default)
local function SampleEffect(tracker, tr, c, now, out, name, icon)
    if tr.mode == "cycle" then
        -- each sample unit walks through every listed ability (8 s each) and then "ready" (5 s)
        local groups = #c.groups > 0 and c.groups or { { label = c.missingName, icon = c.icon } }
        local n = C.TAGGED_SCOPES[tr.scope] and (tr.scope == "boss" and 2 or 1) or 4
        local period = #groups * 8 + 5
        for i = 1, n do
            local t = (now + i * 6) % period
            local gi = math.floor(t / 8) + 1
            local key = "test:cycle:" .. i
            if gi <= #groups then
                local start = now - (t - (gi - 1) * 8)
                out[#out + 1] = { key = key, name = groups[gi].label, unitName = TEST_UNITS[i], icon = groups[gi].icon,
                    start = start, expire = start + 8, duration = 8, stacks = 0, active = true, isTarget = i == 1,
                    isBoss = false, mine = false, order = i, phase = gi }
            else
                local s = MissingState(key, DT.L("<<1>> ready", groups[1].label), groups[1].icon, TEST_UNITS[i], i == 1, false)
                s.phase, s.ready, s.order = 0, true, i
                out[#out + 1] = s
            end
        end
        return out
    end

    if tr.perAbility or tr.mode ~= "present" then
        local groups = #c.groups > 0 and c.groups or { { label = c.missingName, icon = c.icon } }
        for gi, g in ipairs(groups) do
            local present = (tr.mode == "present") or (tr.mode == "always" and gi % 3 ~= 0)
            if present then
                out[#out + 1] = Timed(tr, now, "test" .. gi, g.label, g.icon, "Iron Atronach", 12 + gi * 3, gi * 4,
                    { stacks = gi == 2 and 3 or 0, isBoss = true })
            else
                out[#out + 1] = MissingState("test" .. gi, g.label, g.icon, "Iron Atronach", false, true)
            end
        end
        return out
    end

    local count = C.TAGGED_SCOPES[tr.scope] and (tr.scope == "group" and 4 or 1) or 4
    for i = 1, count do
        out[#out + 1] = Timed(tr, now, "test" .. i, name, icon, tr.scope == "player" and GetUnitName("player") or TEST_UNITS[i],
            15 + i * 2, i * 5, { isTarget = i == 2, stacks = (i == 3) and 2 or 0 })
    end
    return out
end

local SAMPLES = {
    stat = SampleStat,
    gcd = SampleGcd,
    tick = SampleTick,
    combatState = SampleCombatState,
    toggle = SampleToggle,
    resource = SampleResource,
    combat = SampleCombat,
    procs = SampleProcs,
}

TestStatesOne = function(tracker, now)
    local c = Compile(tracker)
    local tr = tracker.trigger
    if tr.type == "group" then return DT.Group.SampleStates(tracker, now) end
    if tr.type == "weave" then return DT.Weave.SampleStates(tracker, now) end
    if tracker.display.type == "heads" or (tracker.display.type == "onframes" and tr.type == "effect") then
        return HeadTestStates(tracker, c, now)
    end
    local g1 = c.groups[1]
    local name = g1 and g1.label or c.missingName
    local icon = g1 and g1.icon or c.icon
    return (SAMPLES[tr.type] or SampleEffect)(tracker, tr, c, now, {}, name, icon)
end
