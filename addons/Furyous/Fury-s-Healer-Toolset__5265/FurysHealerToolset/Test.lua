-- Fury's Healer Toolset - Healer Qualification test and card (/fheal test). A 10 minute healer test on
-- a dummy in your house (Target Centurion, Robust Refabricated is the one made for it: a veteran
-- dungeon dummy with no buffs). Alone, encounter log on. The clock starts when your fight with the
-- dummy starts; leaving combat, leaving the house, dying or grouping up stops the test.

local HT = FurysHealerToolset
local RoleTest = LibFury.RoleTest
local Mark = RoleTest.Mark

local NEED_MS = 600000
local MIN_CPM, AIM_LOW, AIM_HIGH = 40, 50, 60
local HOT_PCT = 0.8
local ADV_N, ADV_PCT = 3, 0.5
local EXP_N, EXP_PCT = 5, 0.8
local DRY = 0.02

local TIERS = RoleTest.TIERS
local Clock = LibFury.Clock
local Q

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

-- The test tab (Page.lua draws the lines and owns the Start the test and My cards buttons)
local function FillTest(L)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_TEST_INTRO), "sub")
    Q.AddChecks(L)
    L.Add(GetString(SI_LIBFURY_TEST_THE_LEVELS), "title")
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_BASIC_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_ADVANCED_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_EXPERT_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_COUNTING_TEXT), "sub")
    Q.AddSetsForOthers(L)
    Q.AddResult(L)
end

-- Advice for the next run, from the card.
local function WorkOn(card)
    local out = {}
    if card.cpm < AIM_LOW then
        out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_CPM), zo_round(card.cpm), AIM_LOW, AIM_HIGH)
    end
    if card.early > card.casts / 10 then
        out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_EARLY), card.early)
    end
    local need = (card.tier <= 1 and ADV_PCT) or EXP_PCT
    if card.tier < 3 then
        local close = {}
        for _, e in ipairs(card.effects) do
            if e.pct < need then close[#close + 1] = e end
        end
        table.sort(close, function(a, b) return a.pct > b.pct end)
        for i = 1, math.min(3, #close) do
            out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_EFFECT), close[i].name, Pct(close[i].pct), Pct(need))
        end
    end
    return out
end

-- What the test judges, from a fight and the minutes it ran: { cpm, low, hot, effects, basic, count, tier }.
local function Judge(F, sk, minutes)
    local _, magMax = GetUnitPower("player", POWERTYPE_MAGICKA)
    local _, stamMax = GetUnitPower("player", POWERTYPE_STAMINA)
    local main = magMax >= stamMax and POWERTYPE_MAGICKA or POWERTYPE_STAMINA
    local low, cpm = F.low[main], F.casts / minutes
    local hot = { name = nil, pct = 0 }
    local effects = {}
    for _, r in ipairs(HT.Fight.Rows(F, sk)) do
        if r.kind == "hot" then
            if r.pct > hot.pct then hot = { name = r.name, pct = r.pct } end
        elseif r.given > 0 or r.pct == 0 then   -- a buff that only you got is left out
            effects[#effects + 1] = { name = r.name, kind = r.kind, pct = r.given }
        end
    end
    local adv, exp = 0, 0
    for _, e in ipairs(effects) do
        if e.pct >= ADV_PCT then adv = adv + 1 end
        if e.pct >= EXP_PCT then exp = exp + 1 end
    end
    local basic = { cpm = cpm >= MIN_CPM, dry = low > DRY, hot = hot.pct >= HOT_PCT }
    local tier = 0
    if basic.cpm and basic.dry and basic.hot then
        tier = (exp >= EXP_N and 3) or (adv >= ADV_N and 2) or 1
    end
    return { cpm = cpm, low = low, hot = hot, effects = effects, basic = basic, count = tier == 3 and exp or adv, tier = tier }
end

local PASSED = { cpm = true, dry = true, hot = true }

-- The three lines Basic asks for, on a card and in the results of a test that ended early.
local function AddBasic(L, basic, cpm, low, hotName, hotPct)
    L.Add(Mark(basic.cpm) .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_CPM), zo_round(cpm), AIM_LOW, AIM_HIGH))
    L.Add(Mark(basic.dry) .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LOW), Pct(low)))
    L.Add(Mark(basic.hot) .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_HOT), hotName or "-", Pct(hotPct)))
end

-- The test ended early: your numbers up to the last moment in combat.
local function SoFar(run)
    if not run.fight or run.fight.samples == 0 or run.combatMs < 1000 then return nil end
    local got = Judge(run.fight, run.skills, run.combatMs / 60000)
    return { ms = run.combatMs, tier = got.tier, effects = got.effects, Draw = function(L)
        AddBasic(L, got.basic, got.cpm, got.low, got.hot.name, got.hot.pct)
    end }
end

-- The 10 minutes are full: judge the fight.
local function Finish()
    local F, sk = HT.Fight.Current()
    local got = Judge(F, sk, NEED_MS / 60000)
    local cpm, low, hot, basic, tier = got.cpm, got.low, got.hot, got.basic, got.tier
    local total = F.healing + F.overheal
    local card = {
        time = os.time(), tier = tier, cpm = cpm, casts = F.casts, early = F.early, count = got.count,
        account = GetDisplayName(), character = zo_strformat("<<1>>", GetUnitName("player")), world = GetWorldName(),
        hotName = hot.name, hotPct = hot.pct, low = low, effects = got.effects,
        healing = F.healing, hps = F.healing * 1000 / NEED_MS, overPct = total > 0 and F.overheal / total or 0,
        version = HT.version, build = LibFury.Roles.Build(),
    }
    -- Page 2 of the card: everything the fight reader recorded about the test fight.
    card.rec = HT.Fight.EndNow()
    Q.Stop()
    if tier > 0 then
        Q.Passed(card, string.format(GetString(SI_FURYSHEALERTOOLSET_PASSED_TIER), TIERS[tier]))
        return
    end
    local missing = {}
    if not basic.cpm then
        missing[#missing + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_NEED_CPM), zo_round(cpm), MIN_CPM) }
    end
    if not basic.dry then
        missing[#missing + 1] = { text = GetString(SI_FURYSHEALERTOOLSET_NEED_DRY) }
    end
    if not basic.hot then
        missing[#missing + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_NEED_HOT), Pct(hot.pct)) }
    end
    Q.NotPassed(missing)
end

local function Tick(run)
    local F, sk = HT.Fight.Current()
    if not run.startMs then
        if F and F.startMs >= run.armedAt then   -- never a fight from before Start was pressed
            run.startMs = F.startMs
            run.fight, run.combatMs = F, 0
            HT.Theme.Alert(GetString(SI_FURYSHEALERTOOLSET_CLOCK_RUNNING), "info", 3000, nil, true)
        end
        return
    end
    local at = GetFrameTimeMilliseconds() - run.startMs
    if F ~= run.fight then
        return Q.Fail(string.format(GetString(SI_LIBFURY_TEST_FIGHT_ENDED), Clock(at)))
    end
    run.skills = sk   -- read again when your bars or gear change
    if IsUnitInCombat("player") then run.combatMs = at end
    Q.ShowBox(string.format(GetString(SI_FURYSHEALERTOOLSET_TEST_CLOCK), Clock(at)))
    if at >= NEED_MS then Finish() end
end

-- The card
local function AddDiscord(out, card)
    out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_BASIC), zo_round(card.cpm), card.hotName or "-",
        Pct(card.hotPct))
    out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_EFFECTS), card.count, card.tier == 3 and "80%" or "50%")
    for i = 1, math.min(8, #card.effects) do
        local e = card.effects[i]
        out[#out + 1] = string.format("- %s · %s", e.name, Pct(e.pct))
    end
    out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_HEALING), HT.Theme.Short(card.hps), Pct(card.overPct))
end

-- Page 2 of the card: the card as a list, then the test fight in full.
local function FillCard(L, card)
    Q.AddHead(L, card)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_BASIC_STEADY), "title")
    AddBasic(L, PASSED, card.cpm, card.low, card.hotName, card.hotPct)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_ADVANCED_LINE), "title")
    L.Add(Mark(card.tier >= 2) .. string.format(GetString(SI_FURYSHEALERTOOLSET_EFFECTS_AT), ADV_N, "50%"))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_EXPERT_LINE), "title")
    L.Add(Mark(card.tier >= 3) .. string.format(GetString(SI_FURYSHEALERTOOLSET_EFFECTS_AT), EXP_N, "80%"))
    L.Add(GetString(SI_LIBFURY_KEPT_UP), "title")
    for _, e in ipairs(card.effects) do
        L.Add(string.format("%s   %s", e.name, Pct(e.pct)), e.pct >= EXP_PCT and "good" or (e.pct < ADV_PCT and "sub" or nil))
    end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SHOWN_NOT_GRADED), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_HEALING), HT.Theme.Short(card.healing), HT.Theme.Short(card.hps),
        Pct(card.overPct)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_EARLY_LINE), card.early))
    local work = WorkOn(card)
    if #work > 0 then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_WORK_ON_NEXT), "title")
        for _, line in ipairs(work) do L.Add(line) end
    end
    Q.AddCode(L, card)
    if card.rec then
        HT.Fights.Head(L, card.rec)
        HT.Fights.Draw(L, card.rec)
    else
        L.Add(GetString(SI_FURYSHEALERTOOLSET_CARD_NO_PAGE_2), "sub")
    end
end

local function ByPct(a, b)
    if a.pct ~= b.pct then return a.pct > b.pct end
    return a.name < b.name
end

-- What LibFury draws on the card (RoleCard.lua there): three numbers, then what you kept up, best first.
local function Spec(card)
    local list, rows, adv, exp = {}, {}, 0, 0
    for i, e in ipairs(card.effects) do
        list[i] = e
        if e.pct >= ADV_PCT then adv = adv + 1 end
        if e.pct >= EXP_PCT then exp = exp + 1 end
    end
    table.sort(list, ByPct)
    for i, e in ipairs(list) do rows[i] = { name = e.name, share = e.pct } end
    local world = string.gsub(card.world or "", " Megaserver$", "")
    return {
        where = string.format("%s  ·  %s", world, HT.Theme.DateTime(card.time)),
        tiles = {
            { zo_strupper(GetString(SI_FURYSHEALERTOOLSET_R_CPM)), tostring(zo_round(card.cpm)),
                string.format("%s %d - %d", GetString(SI_LIBFURY_H_AIM), AIM_LOW, AIM_HIGH) },
            { zo_strupper(GetString(SI_FURYSHEALERTOOLSET_SETUP_HOT)), Pct(card.hotPct), card.hotName or "-" },
            { zo_strupper(GetString(SI_LIBFURY_H_LOWEST)), Pct(card.low), GetString(SI_FURYSHEALERTOOLSET_TILE_DRY) },
        },
        rowsHead = string.format(GetString(SI_LIBFURY_CARD_KEPT_UP_AT), exp, adv), rows = rows,
        rowsNote = GetString(SI_FURYSHEALERTOOLSET_CARD_NOTE),
        why = WorkOn(card)[1],
    }
end

Q = RoleTest.New(HT, {
    name = "FurysHealerToolset_Test", key = "FurysHealerToolset-Qualify-1", command = "/fheal",
    cards = "cards", count = "cardCount", kept = "kept", boxPos = "testBoxPos",
    checks = { RoleTest.House(SI_FURYSHEALERTOOLSET_NOT_IN_A_HOUSE), RoleTest.ALONE, RoleTest.LOG },
    tick = Tick, soFar = SoFar,
    elapsed = function(run) return run.startMs and GetFrameTimeMilliseconds() - run.startMs or 0 end,
    texts = {
        started = SI_FURYSHEALERTOOLSET_TEST_STARTED, waiting = SI_FURYSHEALERTOOLSET_HIT_THE_DUMMY,
        stopped = SI_FURYSHEALERTOOLSET_TEST_STOPPED, failed = SI_FURYSHEALERTOOLSET_TEST_FAILED,
        failedShort = SI_FURYSHEALERTOOLSET_TEST_FAILED_SHORT, notPassed = SI_FURYSHEALERTOOLSET_NOT_PASSED,
        title = SI_FURYSHEALERTOOLSET_CARD_TITLE, noCards = SI_FURYSHEALERTOOLSET_NO_CARDS,
    },
    -- the code: casts per minute, level, effects at the level's share
    sizes = { 128, 4, 16 },
    pack = function(card) return zo_round(card.cpm), card.tier, card.count end,
    says = function(cpm, tier, count)
        return string.format(GetString(SI_FURYSHEALERTOOLSET_VERIFY_CPM), cpm),
            string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_EFFECTS), count, tier == 3 and "80%" or "50%"),
            "", GetString(SI_FURYSHEALERTOOLSET_VERIFY_NOTE)
    end,
    width = 700, buttons = {},
    drawn = { brand = "FURY'S HEALER TOOLSET", spec = Spec, tips = { page2 = SI_FURYSHEALERTOOLSET_CARD_PAGE_TIP } },
    result = function(card)
        return string.format(GetString(SI_FURYSHEALERTOOLSET_CPM_LINE), zo_round(card.cpm)) .. ", "
            .. string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_EFFECTS), card.count, card.tier == 3 and "80%" or "50%")
    end,
    fill = FillCard,
    discord = AddDiscord,
})
HT.Test = Q
HT.ShowText = Q.ShowText
Q.Fill = FillTest
