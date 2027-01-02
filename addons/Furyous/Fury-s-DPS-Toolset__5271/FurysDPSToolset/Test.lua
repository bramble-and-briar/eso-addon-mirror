-- Fury's DPS Toolset - the DPS Qualification test and card (/fdps test). The standard parse: kill the
-- trial dummy in your house (Target Iron Atronach, Trial: 21 million health) from full to dead, alone.
-- The clock starts with your first hit. Leaving the house, grouping up, calling a companion or dying
-- stops the test. The card shows the damage number everyone asks for.

local DT = FurysDPSToolset
local RoleTest = LibFury.RoleTest
local Mark = RoleTest.Mark

local DUMMY_LOW, DUMMY_HIGH = 20500000, 21500000   -- the trial dummy's 21 million health
local KILL_SHARE = 0.99
local IDLE_MS = 5000   -- out of combat this long with no fight recorded: the test stops itself

local TIERS = RoleTest.TIERS
local Q

-- The Test tab of the DPS Toolset window
local AIM_TEXTS = { SI_FURYSDPSTOOLSET_AIM_LIGHT, SI_FURYSDPSTOOLSET_AIM_CASTING, SI_FURYSDPSTOOLSET_AIM_KEEP,
    SI_FURYSDPSTOOLSET_AIM_FINISHER, SI_FURYSDPSTOOLSET_AIM_ULTIMATE, SI_FURYSDPSTOOLSET_AIM_RESOURCES }

local function AddFixes(L, rec)
    L.Add(GetString(SI_LIBFURY_WHAT_TO_FIX), "title")
    DT.Sheets.FixLines(L, rec)
end

local function FillTest(L)
    local AIM = DT.Report.AIM
    local Num = DT.Theme.Num
    L.Add(GetString(SI_FURYSDPSTOOLSET_TEST_INTRO), "sub", 0)
    L.Add(GetString(SI_FURYSDPSTOOLSET_ONLY_DUMMY), "warn")
    Q.AddChecks(L)
    L.Add(GetString(SI_LIBFURY_TEST_THE_LEVELS), "title")
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_BASIC_TEXT), Num(AIM.dps[1]), DT.Pct(AIM.castingBasic)))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_ADVANCED_TEXT), Num(AIM.dps[2]), AIM.lines))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_EXPERT_TEXT), Num(AIM.dps[3])))
    L.Add(GetString(SI_FURYSDPSTOOLSET_THE_LINES), "title")
    for _, id in ipairs(AIM_TEXTS) do L.Add(GetString(id)) end
    L.Add(GetString(SI_FURYSDPSTOOLSET_COUNTING_TEXT), "sub")
    Q.AddResult(L, AddFixes)
end

-- Your first hit of the fight the test is on, in game ms, or nil while it waits for one.
local function FirstHit(run)
    local F = DT.Fight.Current()
    if F and F.startMs >= run.armedAt then return F.firstHit, F.dmg end   -- never a fight from before Start
end

local function Tick(run)
    local now = GetFrameTimeMilliseconds()
    local hitAt, dmg = FirstHit(run)
    if hitAt then
        run.started = true
        run.idleAt = nil
        local ms = now - hitAt
        Q.ShowBox(string.format(GetString(SI_FURYSDPSTOOLSET_TEST_CLOCK), DT.Clock(ms),
            DT.Theme.Num(zo_round(dmg * 1000 / math.max(ms, 1000)))))
    elseif run.started and not IsUnitInCombat("player") then
        -- The fight ended and nothing judged it (only light attacks, so no fight was recorded).
        run.idleAt = run.idleAt or now
        if now - run.idleAt > IDLE_MS then Q.Cancel() end
    end
end

-- The test ended early: your numbers up to now. The level is what this damage would give with the dummy killed; on
-- another dummy there is none.
local function SoFar(run)
    local now = GetFrameTimeMilliseconds()
    local rec = run.rec
    if not rec then
        local F = FirstHit(run) and DT.Fight.Current()
        if not F or F.casts == 0 or F.dmg == 0 then return nil end
        rec = DT.Fight.Record(now)
    end
    local right = rec.tgtMax >= DUMMY_LOW and rec.tgtMax <= DUMMY_HIGH
    return { ms = rec.ms, tier = right and DT.Report.Level(rec, true) or nil, rec = rec, Draw = function(L)
        L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS), DT.Theme.Num(zo_round(rec.dps)),
            DT.Clock(rec.ms), rec.target or ""), "warn")
        L.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
        DT.Report.Rows(L, rec)
    end }
end

-- The fight ended: judge it.
local function OnFightEnd(rec)
    local run = Q.Run()
    if not run or not run.started then return end
    run.rec = rec
    if rec.tgtMax < DUMMY_LOW or rec.tgtMax > DUMMY_HIGH then
        return Q.Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_NOT_DUMMY))
    end
    if (rec.tgtDmg or 0) < rec.tgtMax * KILL_SHARE then
        return Q.Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_NO_KILL))
    end
    Q.Stop()
    local Num, AIM = DT.Theme.Num, DT.Report.AIM
    local tier, ok, n, need = DT.Report.Level(rec, true)
    if tier == 0 then
        Q.NotPassed({ { text = string.format(GetString(SI_FURYSDPSTOOLSET_NEED_BASIC), Num(zo_round(rec.dps)), Num(AIM.dps[1]),
            DT.Pct(rec.casting), DT.Pct(AIM.castingBasic)) } }, rec)
        return
    end
    local card = { time = rec.time, tier = tier, dps = rec.dps, ms = rec.ms, ok = ok, lines = n, need = need,
        account = rec.account, character = rec.character, rec = rec, version = DT.version, build = rec.build }
    Q.Passed(card, string.format(GetString(SI_FURYSDPSTOOLSET_PASSED_TIER), TIERS[tier], Num(zo_round(rec.dps))))
    rec.code = card.code
end
DT.Fight.OnEnd(OnFightEnd)

-- The card
local function AddDiscord(out, card)
    out[#out + 1] = string.format("**%s** · %s · %s",
        string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), DT.Theme.Num(zo_round(card.dps))), DT.Clock(card.ms), card.rec.target or "")
    for _, line in ipairs(DT.Report.Lines(card.rec)) do
        out[#out + 1] = (line.ok and "+ " or "- ") .. line.text
    end
end

-- What LibFury draws on the card (RoleCard.lua there): three numbers, then the lines with a check or a cross.
local OK_ICON, NO_ICON = "/esoui/art/cadwell/check.dds", "/esoui/art/buttons/decline_up.dds"
local function Spec(card)
    local AIM, Num, rec = DT.Report.AIM, DT.Theme.Num, card.rec
    local rows = {}
    for i, line in ipairs(DT.Report.Lines(rec)) do
        rows[i] = { name = line.name, text = line.you, icon = line.ok and OK_ICON or NO_ICON, level = line.ok and 2 or 0 }
    end
    local why = ""   -- what the next level asks for
    if card.tier == 1 then
        why = string.format(GetString(SI_FURYSDPSTOOLSET_CARD_ADVANCED), Num(AIM.dps[2]), card.need, card.lines)
    elseif card.tier == 2 then
        why = string.format(GetString(SI_FURYSDPSTOOLSET_CARD_EXPERT), Num(AIM.dps[3]))
    end
    return {
        where = DT.Theme.DateTime(card.time),
        tiles = {
            { "DPS", Num(zo_round(card.dps)), rec.target or "" },
            { zo_strupper(GetString(SI_LIBFURY_TIME)), DT.Clock(card.ms), GetString(SI_FURYSDPSTOOLSET_TILE_KILL) },
            { zo_strupper(GetString(SI_FURYSDPSTOOLSET_THE_LINES)), string.format("%d / %d", card.ok, card.lines),
                string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LINES), card.ok, card.lines) },
        },
        rowsHead = GetString(SI_LIBFURY_YOUR_NUMBERS), rows = rows, valueWidth = 110,
        why = why,
    }
end

-- Page 2 of the card: the card as a list, with the buttons of both sheets.
local function FillCard(L, card)
    local AIM = DT.Report.AIM
    local Num = DT.Theme.Num
    local rec = card.rec
    Q.AddHead(L, card)
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS), Num(zo_round(card.dps)), DT.Clock(card.ms), rec.target or ""), "warn", 12)
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_BASIC), Num(AIM.dps[1])), "title")
    L.Add(Mark(true) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[1])))
    L.Add(Mark(true) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_CASTING), DT.Pct(rec.casting), DT.Pct(AIM.castingBasic)))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_ADVANCED), Num(AIM.dps[2]), card.need, card.lines), "title")
    L.Add(Mark(card.dps >= AIM.dps[2])
        .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[2])))
    L.Add(Mark(card.ok >= card.need) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LINES), card.ok, card.lines))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_EXPERT), Num(AIM.dps[3])), "title")
    L.Add(Mark(card.dps >= AIM.dps[3])
        .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[3])))
    L.Add(Mark(card.ok == card.lines) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LINES), card.ok, card.lines))
    L.Add(GetString(SI_LIBFURY_YOUR_NUMBERS), "title")
    DT.Report.Rows(L, rec)
    Q.AddCode(L, card)
end

Q = RoleTest.New(DT, {
    name = "FurysDPSToolset_Test", key = "FurysDPSToolset-Qualify-1", command = "/fdps",
    cards = "cards", count = "cardCount", kept = "kept", boxPos = "testBoxPos",
    checks = { RoleTest.House(SI_FURYSDPSTOOLSET_NOT_IN_A_HOUSE), RoleTest.ALONE },
    tick = Tick, soFar = SoFar,
    elapsed = function(run)
        local hitAt = FirstHit(run)
        return hitAt and GetFrameTimeMilliseconds() - hitAt or 0
    end,
    texts = {
        started = SI_FURYSDPSTOOLSET_TEST_STARTED, waiting = SI_FURYSDPSTOOLSET_HIT_THE_DUMMY,
        stopped = SI_FURYSDPSTOOLSET_TEST_STOPPED, failed = SI_FURYSDPSTOOLSET_TEST_FAILED,
        failedShort = SI_FURYSDPSTOOLSET_TEST_FAILED_SHORT, notPassed = SI_FURYSDPSTOOLSET_NOT_PASSED,
        title = SI_FURYSDPSTOOLSET_CARD_TITLE, noCards = SI_FURYSDPSTOOLSET_NO_CARDS,
    },
    -- the code: DPS in thousands, level, lines at their aim
    sizes = { 512, 4, 8 },
    pack = function(card) return math.floor(card.dps / 1000), card.tier, card.ok end,
    says = function(dpsK, _, ok)
        return string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_DPS), DT.Theme.Num(dpsK * 1000)),
            string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_LINES), ok)
    end,
    width = 760,
    drawn = { brand = "FURY'S DPS TOOLSET", spec = Spec, tips = { page2 = SI_FURYSDPSTOOLSET_CARD_PAGE_TIP } },
    buttons = {
        { key = "One", text = SI_FURYSDPSTOOLSET_SHEET_1_SHORT, width = 90, tip = SI_FURYSDPSTOOLSET_SHEET_1_TIP,
            click = function(card) DT.Sheets.Show(card.rec, 1) end },
        { key = "Two", text = SI_FURYSDPSTOOLSET_SHEET_2_SHORT, width = 90, tip = SI_FURYSDPSTOOLSET_SHEET_2_TIP,
            click = function(card) DT.Sheets.Show(card.rec, 2) end },
    },
    result = function(card) return string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), DT.Theme.Num(zo_round(card.dps))) end,
    fill = FillCard,
    discord = AddDiscord,
})
DT.Test = Q
DT.ShowText = Q.ShowText
Q.Fill = FillTest
