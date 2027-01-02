-- Fury's Tank Toolset - the Tank test and its Qualification Card: hold the boss in veteran Asylum Sanctorium for 10
-- minutes, alone, with your taunt up the whole time and without dying. Nothing here runs until you press Start. The
-- running test, the list of cards and their codes are LibFury's (RoleTest.lua there), the card's window too
-- (RoleCard.lua); what the card shows is in QualifyCard.lua.

local TT = FurysTankTools
TT.qualifyInner = { drawn = {} }   -- drawn: what the card shows, filled by QualifyCard.lua
local I = TT.qualifyInner
local RoleTest, Roles, FR = LibFury.RoleTest, LibFury.Roles, LibFury.Fight

local NAME       = "FurysTankTools_Qualify"
local ZONE_AS    = 1000          -- Asylum Sanctorium
local NEED_MS    = 600000        -- 10:00
local DROP_MAX   = 500           -- a taunt gap longer than this fails the test
local TICK       = 100           -- ms between checks while the test runs
local SAMPLE_EVERY = 5           -- effects are read every 5th check (half a second)
local OUT_MAX    = 2000          -- out of combat this long ends the fight
local SYNERGY_MS = 20000         -- a synergy you cast counts as up this long: each player can take one every 20 seconds
local ADV_N, ADV_PCT = 3, 0.5
local EXP_N, EXP_PCT = 5, 0.8
local TAUNT = { [38254] = true, [38541] = true }
local TIERS = RoleTest.TIERS
local Q
local Clock, Clean, Plain = LibFury.Clock, LibFury.Text.Clean, LibFury.Text.Plain

-- The checks before Start (also watched while the test runs)
local CHECKS = {
    { ok = function() return GetZoneId(GetUnitZoneIndex("player")) == ZONE_AS end, yes = SI_FURYSTANKTOOLS_IN_ASYLUM_SANCTORIUM,
        no = SI_FURYSTANKTOOLS_NOT_IN_ASYLUM_SANCTORIUM, fail = SI_FURYSTANKTOOLS_YOU_LEFT_ASYLUM_SANCTORIUM },
    { ok = function() return GetCurrentZoneDungeonDifficulty() == DUNGEON_DIFFICULTY_VETERAN end,
        yes = SI_FURYSTANKTOOLS_VETERAN_DIFFICULTY, no = SI_FURYSTANKTOOLS_NOT_ON_VETERAN_DIFFICULTY,
        fail = SI_FURYSTANKTOOLS_NOT_ON_VETERAN_DIFFICULTY },
    RoleTest.ALONE, RoleTest.LOG,
}

local function TauntText(permille)
    if permille >= 1000 then return "100%" end
    return TT.Theme.Fmt("%.1f%%", permille / 10)
end

local function EffectsText(count, tier)
    return string.format(GetString(SI_FURYSTANKTOOLS_OF_THEIR_EFFECTS_AT), count, tier == 3 and "80%" or "50%")
end

-- What counts: Major and Minor effects, Crusher, Off Balance and the effects of your sets.
local function Counts(name, sets)
    return sets[name] or TT.Fight.IsMajorMinor(name) or name == "Crusher" or name == Roles.EffectName("Off Balance")
end

-- A skill or set text that reaches the group ("you and your grouped allies", "group members",
-- "allies") gives a buff that counts on you; a self-only one does not.
local function ReachesGroup(text)
    local low = string.lower(text)
    return string.find(low, "group", 1, true) ~= nil or string.find(low, "allies", 1, true) ~= nil
        or string.find(low, " ally", 1, true) ~= nil
end

-- The Major and Minor effects of one skill's or set bonus' text. into.group: the group gets it too, with who gives it
-- (the skill's id or the set's name). into.yours: only you get it.
local function SortEffects(text, giver, into)
    local reaches, yours = ReachesGroup(text), Roles.Skills.OnlyYours(text)
    for name in string.gmatch(text, "M[ai][jn]or %u%a+") do
        if reaches and not yours[name] then
            into.group[name] = into.group[name] or {}
            into.group[name][giver] = true
        else
            into.yours[name] = true
        end
    end
end

-- An active set bonus that says "for N seconds ... once every M seconds" limits the effects it names
-- (the set's own name, and any Major/Minor it applies): they can be up at most N/M of the time.
-- Stonehulk Domination: Major Vulnerability 12 s, once every 15 s = 80%.
local function BonusCooldowns(bonus, setName, into)
    local cd, dur = bonus.every, bonus.lasts
    if not cd or not dur or dur >= cd then return end
    into[setName] = { dur = dur, cd = cd }
    for _, kind in ipairs({ "Major %u%a+", "Minor %u%a+" }) do
        for name in string.gmatch(bonus.text, kind) do into[name] = { dur = dur, cd = cd } end
    end
end

local function WornSets()
    local sets, limits, gives = {}, {}, { group = {}, yours = {} }
    for _, set in ipairs(LibFury.Loadout.Sets()) do
        for name in pairs(set.names) do sets[name] = true end
        for _, bonus in ipairs(set.bonuses) do
            if bonus.active then
                BonusCooldowns(bonus, set.name, limits)
                SortEffects(bonus.text, set.name, gives)
            end
            if bonus.active and ReachesGroup(bonus.text) then
                gives.group[set.name] = { [set.name] = true }
            end
        end
    end
    LibFury.Loadout.EachSkill(function(id) SortEffects(Plain(GetAbilityDescription(id, nil, "player")), id, gives) end)
    return sets, limits, gives
end

-- The first boss your taunt is on, or nil.
local function TauntedBoss()
    for _, tag in ipairs(FR.BOSSES) do
        local alive = DoesUnitExist(tag) and not IsUnitDead(tag)
        if alive and FR.Find(tag, TAUNT, true) then return tag end
    end
    return nil
end

-- Your counted effects on a unit: name -> { icon, start } (start: when this one began, seconds).
local function ReadMine(tag, sets, setsOnly, into)
    for _, e in ipairs(FR.Buffs(tag)) do
        local name = e.byMe and Clean(e.raw)
        local counts = name and (setsOnly and sets[name] or not setsOnly and Counts(name, sets))
        if counts then into[name] = { icon = e.icon, start = e.started } end
    end
end

-- Does this buff on you reach the group? When something else you use gives the same buff to you alone, it counts only
-- while a skill of yours that gives it to the group lasts, from its cast (one without a time lasts on).
local function GivenToGroup(run, name, now)
    local from = run.gives.group[name]
    if not from or not run.gives.yours[name] then return from ~= nil end
    for giver in pairs(from) do
        local cast = run.casts and run.casts[giver]
        local lasts = cast and GetAbilityDuration(giver, nil, "player")
        if cast and (lasts == 0 or now - cast <= lasts) then return true end
    end
    return false
end

-- Synergies you give count like buffs and debuffs: up for SYNERGY_MS after each cast of the skill that offers one.
-- Who takes it is not reported. 100% = a fresh one every 20 seconds.
local function OnCast(_, _, id)
    local run = Q.Run()
    run.casts = run.casts or {}
    run.casts[id] = GetFrameTimeMilliseconds()
    if not run.startMs then return end
    if not TT.Fight.GivesSynergy(id) then return end
    run.synergies[Clean(GetAbilityName(id))] = { icon = GetAbilityIcon(id), last = GetFrameTimeMilliseconds() }
end

-- Every half second: which of your effects are up. Kept per sample, so the judging at the end can use what the
-- whole fight showed.
local function Sample(run, tag, now)
    run.samples = run.samples + 1
    local seen, onYou = {}, {}
    ReadMine(tag, run.sets, false, seen)
    ReadMine("player", run.gives.group, true, onYou)
    for name, info in pairs(onYou) do
        if GivenToGroup(run, name, now) then seen[name] = info end
    end
    for _, set in ipairs(run.forOthers) do
        if Roles.Skills.HelpsOthers(set) then seen[set.name] = { icon = set.icon } end
    end
    for name, s in pairs(run.synergies) do
        if now - s.last <= SYNERGY_MS then seen[name] = { icon = s.icon } end
    end
    for name, info in pairs(seen) do
        local e = run.effects[name] or { name = name, icon = info.icon, up = 0 }
        run.effects[name], e.up = e, e.up + 1
    end
end

-- Share of the time an effect could be up that it was up (0 to 1). An effect a worn set limits
-- (BonusCooldowns) is judged against its most possible: up 12 s of every 15 s is 100%.
local function Judge(e, samples, limits)
    local share = samples > 0 and e.up / samples or 0
    local limit = limits and limits[e.name]
    if not limit then return share, nil end
    return math.min(1, share / (limit.dur / limit.cd)), limit
end

local function ByPct(a, b)
    if a.pct ~= b.pct then return a.pct > b.pct end
    return a.name < b.name
end

-- Your effects with how much of the time they were up, best first; how many reach Advanced's share, and Expert's.
local function Judged(run)
    local list, adv, exp = {}, 0, 0
    for _, e in pairs(run.effects) do
        local pct, limit = Judge(e, run.samples, run.limits)
        list[#list + 1] = { name = e.name, icon = e.icon, pct = pct, isSet = limit ~= nil, cd = limit and limit.cd or nil,
            dur = limit and limit.dur or nil }
        if pct >= ADV_PCT then adv = adv + 1 end
        if pct >= EXP_PCT then exp = exp + 1 end
    end
    table.sort(list, ByPct)
    return list, adv, exp
end

local function TierOf(adv, exp) return (exp >= EXP_N and 3) or (adv >= ADV_N and 2) or 1 end

-- The test ended early: your numbers up to now. Your effects say the level, as they do at the pass.
local function SoFar(run)
    if not run.startMs or run.samples == 0 then return nil end
    local now = GetFrameTimeMilliseconds()
    local ms = math.max(now - run.startMs, 1)
    local down = run.downMs + (run.downAt and now - run.downAt or 0)
    local list, adv, exp = Judged(run)
    return { ms = ms, tier = TierOf(adv, exp), effects = list, Draw = function(lines)
        lines.Row(GetString(SI_LIBFURY_LINE_TAUNT), { false, false, TauntText(math.floor((ms - down) * 1000 / ms + 0.5)) })
    end }
end

-- 10:00: you passed. Your effects say how far.
local function Pass(run, now)
    local span = now - run.startMs
    if run.downAt then run.downMs = run.downMs + (now - run.downAt) end
    local stats = Q.StatsFinish(span)              -- page 2
    Q.Stop()
    local list, adv, exp = Judged(run)
    local tier = TierOf(adv, exp)
    Q.Passed({
        time = os.time(), tier = tier, permille = math.min(math.floor((span - run.downMs) * 1000 / span + 0.5), 1000),
        count = tier == 3 and exp or adv, need = tier == 3 and EXP_PCT or ADV_PCT,
        account = GetDisplayName(), character = Clean(GetUnitName("player")), world = GetWorldName(),
        boss = run.boss, lengthMs = span, longestMs = run.longest, effects = list,
        version = TT.version, stats = stats, synergies = true,      -- synergies you gave were counted (not on older cards)
    }, string.format(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_TEST_PASSED_THE_TEST_IS), TIERS[tier]))
end

-- Your first taunt on the boss starts the clock.
local function StartClock(run, now)
    local tag = TauntedBoss()
    if not tag then return end
    run.startMs, run.lastSeen, run.boss = now, now, Clean(GetUnitName(tag))
    run.ticks, run.samples, run.downMs, run.longest = 0, 0, 0, 0
    run.effects, run.synergies = {}, {}
    run.sets, run.limits, run.gives = WornSets()
    run.forOthers = Roles.Skills.SetsForOthers()
    Q.StatsBegin(now)                              -- page 2 of the card
    TT.Theme.Alert(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_TEST_THE_CLOCK_IS_RUNNING), "info", 3000, run.boss, true)
    TT.Msg(string.format(GetString(SI_FURYSTANKTOOLS_THE_CLOCK_STARTED_ON_HOLD_IT_FOR_10_00), run.boss))
end

-- Is the taunt still on the boss? Returns why the test fails, or nil. A gap counts from the last look that saw it.
local function WatchTaunt(run, tag, now)
    if FR.Find(tag, TAUNT, true) then
        if run.downAt then
            local gap = now - run.downAt
            run.downMs, run.longest, run.downAt = run.downMs + gap, math.max(run.longest, gap), nil
        end
        run.lastSeen = now
        return nil
    end
    run.downAt = run.downAt or run.lastSeen
    if now - run.downAt <= DROP_MAX then return nil end
    return string.format(GetString(SI_FURYSTANKTOOLS_YOUR_TAUNT_ON_WAS_DOWN_FOR), run.boss, Clock(run.downAt - run.startMs))
end

local function WatchCombat(run, now)
    if IsUnitInCombat("player") then
        run.outAt = nil
        return nil
    end
    run.outAt = run.outAt or now
    if now - run.outAt <= OUT_MAX then return nil end
    return string.format(GetString(SI_LIBFURY_TEST_FIGHT_ENDED), Clock(run.outAt - run.startMs))
end

local function Tick(run)
    local now = GetFrameTimeMilliseconds()
    if not run.startMs then return StartClock(run, now) end
    local at, tag = now - run.startMs, FR.BossNamed(run.boss)
    if not tag or IsUnitDead(tag) then
        return Q.Fail(string.format(GetString(SI_FURYSTANKTOOLS_BOSS_LEFT_THE_FIGHT_AT), run.boss, Clock(at)))
    end
    local why = WatchTaunt(run, tag, now) or WatchCombat(run, now)
    if why then return Q.Fail(why) end
    Q.StatsTick(now, tag, TAUNT)
    run.ticks = run.ticks + 1
    if run.ticks % SAMPLE_EVERY == 0 then
        Sample(run, tag, now)
        Q.StatsSample()
    end
    if run.ticks % 10 == 0 then
        Q.ShowBox(string.format(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_10_00), Clock(at)))
    end
    if at >= NEED_MS then Pass(run, now) end
end

-- The clock box, the test itself, the saved cards, their codes and the copy window are the same in every role toolset.
Q = RoleTest.New(TT, {
    name = NAME, key = "FurysTankTools-Qualify-1", command = "/ftank",
    soFar = SoFar, cards = "qualifyCards", count = "qualifyCount", kept = "keep", boxPos = "qualifyBoxPos",
    checks = CHECKS, tick = Tick, every = TICK, drawn = I.drawn,
    elapsed = function(run) return run.startMs and GetFrameTimeMilliseconds() - run.startMs or 0 end,
    texts = {
        started = SI_FURYSTANKTOOLS_QUALIFICATION_TEST_STARTED_TAUNT_THE_BOSS, waiting = SI_FURYSTANKTOOLS_TAUNT_THE_BOSS_TO_START,
        stopped = SI_FURYSTANKTOOLS_QUALIFICATION_TEST_STOPPED, failed = SI_FURYSTANKTOOLS_QUALIFICATION_TEST_FAILED_WHY,
        failedShort = SI_FURYSTANKTOOLS_QUALIFICATION_TEST_FAILED_2, title = SI_FURYSTANKTOOLS_QUALIFICATION_CARD,
        noCards = SI_FURYSTANKTOOLS_NO_CARDS_YET_FTANK_TEST_OPENS,
    },
    -- the code: taunt up in thousandths, level, effects at the level's share
    sizes = { 1024, 4, 16 },
    pack = function(card) return card.permille, card.tier, card.count end,
    says = function(permille, tier, count)
        return string.format(GetString(SI_FURYSTANKTOOLS_TAUNT_UP_HELD_10_00_NO_DEATHS), TauntText(permille)), EffectsText(count, tier),
            "", GetString(SI_FURYSTANKTOOLS_IF_THE_CARD_YOU_WERE_SHOWN), GetString(SI_FURYSTANKTOOLS_A_CODE_CAN_ONLY_CATCH_AN)
    end,
    result = function(card)
        return string.format("%s %s, %s", GetString(SI_LIBFURY_LINE_TAUNT), TauntText(card.permille), EffectsText(card.count, card.tier))
    end,
})
TT.Test, TT.Qualify, TT.ShowText = Q, Q, Q.ShowText

-- The Test tab
function Q.Fill(lines)
    lines.Add(GetString(SI_FURYSTANKTOOLS_HOLD_THE_BOSS_IN_VETERAN_ASYLUM), "sub")
    Q.AddChecks(lines)
    lines.Add(GetString(SI_FURYSTANKTOOLS_THE_TEST_FAILS_WHEN_YOU_DIE), "sub")
    lines.Add(GetString(SI_LIBFURY_TEST_THE_LEVELS), "title")
    lines.Add(GetString(SI_FURYSTANKTOOLS_FOR_VETERAN_TRIALS_ONLY_HARD_MODES))
    lines.Add(GetString(SI_FURYSTANKTOOLS_SYNERGIES_COUNT_TOO), "sub")
    Q.AddSetsForOthers(lines)
    Q.AddResult(lines)
end

-- Page 2 of the card counts from Start to the end of the test, and the skills you cast.
local Start, Stop = Q.Start, Q.Stop
function Q.Start()
    Start()
    if not Q.Running() then return end
    FR.On(NAME, "cast", OnCast)
    Q.StatsArm()
end
function Q.Stop()
    if Q.Running() then
        FR.Off(NAME, "cast")
        Q.StatsStop()
    end
    Stop()
end

I.ADV_N, I.ADV_PCT, I.EXP_N, I.EXP_PCT, I.TauntText = ADV_N, ADV_PCT, EXP_N, EXP_PCT, TauntText
