-- Fury's Tank Toolset - the Tank test and its Qualification Card: hold the boss in veteran Asylum Sanctorium for 10
-- minutes, alone, with your taunt up the whole time and without dying. Nothing here runs until you press Start. The
-- running test, the list of cards and their codes are LibFury's (RoleTest.lua there); the card window is our own.

local TT = FurysTankTools
local RoleTest, RoleBox, Roles, FR = LibFury.RoleTest, LibFury.RoleBox, LibFury.Roles, LibFury.Fight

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
local KEEP_CARDS, KEEP_MAX = RoleTest.KEEP_NEWEST, RoleTest.KEEP_MARKED
local ART = "FurysTankTools/Art/"

local T                          -- TT.Theme, set at first use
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

local function AddMajorMinor(text, into)
    for _, kind in ipairs({ "Major %u%a+", "Minor %u%a+" }) do
        for name in string.gmatch(text, kind) do into[name] = true end
    end
end

-- The Major and Minor buffs your slotted skills (both bars) give the group.
local function SkillGroupBuffs(into)
    LibFury.Loadout.EachSkill(function(id)
        local text = Plain(GetAbilityDescription(id, nil, "player"))
        if ReachesGroup(text) then AddMajorMinor(text, into) end
    end)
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
    local sets, limits, group = {}, {}, {}
    for _, set in ipairs(LibFury.Loadout.Sets()) do
        for name in pairs(set.names) do sets[name] = true end
        for _, bonus in ipairs(set.bonuses) do
            if bonus.active then BonusCooldowns(bonus, set.name, limits) end
            if bonus.active and ReachesGroup(bonus.text) then
                group[set.name] = true
                AddMajorMinor(bonus.text, group)
            end
        end
    end
    SkillGroupBuffs(group)
    return sets, limits, group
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

-- Synergies you give count like buffs and debuffs: up for SYNERGY_MS after each cast of the skill that offers one.
-- Who takes it is not reported. 100% = a fresh one every 20 seconds.
local function OnSlotUsed(slot)
    local run = Q.Run()
    if not run.startMs or slot < LibFury.FIRST_SKILL_SLOT or slot > LibFury.ULT_SLOT then return end
    local id = LibFury.Loadout.Slot(slot, GetActiveHotbarCategory())
    if not TT.Fight.GivesSynergy(id) then return end
    run.synergies[Clean(GetAbilityName(id))] = { icon = GetAbilityIcon(id), last = GetFrameTimeMilliseconds() }
end

-- Every half second: which of your effects are up. Kept per sample, so the judging at the end can use what the
-- whole fight showed.
local function Sample(run, tag, now)
    run.samples = run.samples + 1
    local seen = {}
    ReadMine(tag, run.sets, false, seen)
    ReadMine("player", run.group, true, seen)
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

-- 10:00: you passed. Your effects say how far.
local function Pass(run, now)
    local span = now - run.startMs
    if run.downAt then run.downMs = run.downMs + (now - run.downAt) end
    local stats = Q.StatsFinish(span)              -- page 2
    Q.Stop()
    local list, adv, exp = Judged(run)
    local tier = (exp >= EXP_N and 3) or (adv >= ADV_N and 2) or 1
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
    run.sets, run.limits, run.group = WornSets()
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
    cards = "qualifyCards", count = "qualifyCount", kept = "keep", boxPos = "qualifyBoxPos",
    checks = CHECKS, tick = Tick, every = TICK,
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
    Q.AddResult(lines)
end

-- Page 2 of the card counts from Start to the end of the test, and the skills you cast.
local Start, Stop = Q.Start, Q.Stop
function Q.Start()
    Start()
    if not Q.Running() then return end
    FR.On(NAME, "slotUsed", OnSlotUsed)
    Q.StatsArm()
end
function Q.Stop()
    if Q.Running() then
        FR.Off(NAME, "slotUsed")
        Q.StatsStop()
    end
    Stop()
end

-- Small helpers for building windows
local function Label(name, parent, font, color, align)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(TT.Theme.Font(font))
    label:SetColor(color:UnpackRGBA())
    label:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    return label
end

local function Tex(name, parent, file, w, h)
    local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    t:SetTexture(ART .. file)
    t:SetDimensions(w, h)
    t:SetDrawLayer(DL_CONTROLS)
    return t
end

-- A thin outline: four lines of `color` around (x, y, w, h) inside `parent`.
local function Outline(name, parent, x, y, w, h, color, alpha, size)
    size = size or 1
    local r, g, b = color:UnpackRGB()
    local sides = {
        { x, y, w, size }, { x, y + h - size, w, size }, { x, y, size, h }, { x + w - size, y, size, h },
    }
    local lines = {}
    for i, s in ipairs(sides) do
        local line = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        line:SetDrawLayer(DL_BACKGROUND)
        line:SetDrawLevel(3)
        line:SetColor(r, g, b, alpha or 1)
        line:SetDimensions(s[3], s[4])
        line:SetAnchor(TOPLEFT, parent, TOPLEFT, s[1], s[2])
        lines[i] = line
    end
    return lines
end

local function ShowLines(lines, on)
    for _, line in ipairs(lines) do line:SetHidden(not on) end
end

local function Fill(name, parent, x, y, w, h, color, alpha)
    local t = T.Rect(name, parent, color, DL_BACKGROUND, 2)
    t:SetAlpha(alpha or 1)
    t:SetDimensions(w, h)
    t:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    return t
end

-- The card is a window without a frame or title: it is made for a screenshot.
local function CardFrame(name, w, h)
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDimensions(w, h)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(win, false)
    return win
end

local function Hide(win) SCENE_MANAGER:HideTopLevel(win) end

-- The card window
local cardWin
function Q.CardWindow() return cardWin and cardWin.win end
local PressKeep, RefreshKeep, ShowCard
local CW, CH = 780, 1050
local ROWS = 8           -- effect rows shown (2 columns x 4)

local function BuildCard()
    if cardWin then return end
    local win = CardFrame(NAME .. "Card", CW, CH)
    T.SoftBack(win)
    T.KeepOnTop(win)
    T.FadeIn(win)
    local G = ZO_ColorDef:New("E8C66A")
    local GDK = ZO_ColorDef:New("8A7232")
    local c = { win = win, G = G }
    cardWin = c

    -- A soft gold glow behind the crest (our own art, the drawn fade showed as a solid block).
    local glow = Tex(NAME .. "CardGlow", win, "QualifyGlow.dds", 620, 330)
    glow:SetDrawLayer(DL_BACKGROUND)
    glow:SetDrawLevel(2)
    glow:SetAnchor(TOP, win, TOP, 0, 36)

    -- The gold double frame and its corners.
    Outline(NAME .. "CardFrameA", win, 22, 22, CW - 44, CH - 44, G, 0.55)
    Outline(NAME .. "CardFrameB", win, 29, 29, CW - 58, CH - 58, G, 0.22)
    local flips = { { TOPLEFT, 0, 1, 0, 1 }, { TOPRIGHT, 1, 0, 0, 1 }, { BOTTOMLEFT, 0, 1, 1, 0 }, { BOTTOMRIGHT, 1, 0, 1, 0 } }
    for i, f in ipairs(flips) do
        local corner = Tex(NAME .. "CardCorner" .. i, win, "QualifyCorner.dds", 72, 72)
        corner:SetTextureCoords(f[2], f[3], f[4], f[5])
        local x = (f[1] == TOPLEFT or f[1] == BOTTOMLEFT) and 16 or -16
        local y = (f[1] == TOPLEFT or f[1] == TOPRIGHT) and 16 or -16
        corner:SetAnchor(f[1], win, f[1], x, y)
    end

    local close = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "CardClose", win, "ZO_CloseButton")
    close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -40, 40)
    close:SetHandler("OnClicked", function() Hide(win) end)
    T.CloseTip(close)

    local small = LibFury.FONT_15
    c.brand = Label(NAME .. "CardBrand", win, small, T.SUB)
    c.brand:SetText("FURY'S TANK TOOLSET")
    c.number = Label(NAME .. "CardNumber", win, small, T.SUB, TEXT_ALIGN_RIGHT)
    c.number:SetAnchor(TOPRIGHT, win, TOPRIGHT, -80, 50)
    c.brand:SetAnchor(TOPRIGHT, c.number, BOTTOMRIGHT, 0, 2)
    -- Two pages, the card and the tank stats (QualifyStats.lua)
    c.tab1 = T.Button(NAME .. "CardTab1", win, GetString(SI_FURYSTANKTOOLS_N1_CARD), function() end,
        GetString(SI_FURYSTANKTOOLS_PAGE_1_THE_QUALIFICATION_CARD_THIS))
    c.tab1:SetDimensions(90, 28)
    c.tab1:SetAnchor(TOPLEFT, win, TOPLEFT, 96, 42)
    c.tab1:SetEnabled(false)
    c.tab2 = T.Button(NAME .. "CardTab2", win, GetString(SI_FURYSTANKTOOLS_N2_STATS), function() Q.ShowPage(2) end,
        GetString(SI_FURYSTANKTOOLS_PAGE_2_YOUR_TANK_STATS_FROM))
    c.tab2:SetDimensions(90, 28)
    c.tab2:SetAnchor(LEFT, c.tab1, RIGHT, 6, 0)
    -- Keep your best cards, and open any of them.
    c.list = T.Button(NAME .. "CardList", win, GetString(SI_LIBFURY_MY_CARDS), function() Q.ShowList() end,
        GetString(SI_FURYSTANKTOOLS_THE_LIST_OF_YOUR_QUALIFICATION_CARDS))
    c.list:SetDimensions(186, 28)
    c.list:SetAnchor(TOPLEFT, c.tab1, BOTTOMLEFT, 0, 6)
    c.keep = T.Button(NAME .. "CardKeep", win, GetString(SI_FURYSTANKTOOLS_KEEP_THIS_CARD), function() PressKeep(c.card) end)
    c.keep:SetDimensions(186, 28)
    c.keep:SetAnchor(TOPLEFT, c.list, BOTTOMLEFT, 0, 6)
    T.Tip(c.keep, function()
        local card = c.card
        if card and card.keep then return GetString(SI_FURYSTANKTOOLS_KEPT_NEW_PASSES_NEVER_PUSH_THIS) end
        if Q.KeptCount() >= KEEP_MAX then
            return string.format(GetString(SI_FURYSTANKTOOLS_YOU_KEEP_CARDS_ALREADY_THE_MOST), KEEP_MAX)
        end
        return string.format(GetString(SI_FURYSTANKTOOLS_KEEPS_THIS_CARD_NEW_PASSES_NEVER), KEEP_MAX, KEEP_CARDS)
    end)

    -- Crest with the tier's diamonds on the shield.
    c.crest = Tex(NAME .. "CardCrest", win, "QualifyCrest.dds", 190, 190)
    c.crest:SetAnchor(TOP, win, TOP, 0, 62)
    c.pips = {}
    for i = 1, 3 do
        local pip = Tex(NAME .. "CardPip" .. i, win, "QualifyPip.dds", 26, 26)
        pip:SetDrawLevel(2)
        c.pips[i] = pip
    end
    c.kind = Label(NAME .. "CardKind", win, LibFury.FONT_22_THICK, T.SUB, TEXT_ALIGN_CENTER)
    c.kind:SetDimensions(CW - 120, 28)
    c.kind:SetAnchor(TOP, c.crest, BOTTOM, 0, 0)
    c.kind:SetText(GetString(SI_FURYSTANKTOOLS_QUALIFICATION_CARD))
    c.tier = Label(NAME .. "CardTier", win, "$(ANTIQUE_FONT)|60|soft-shadow-thick", G, TEXT_ALIGN_CENTER)
    -- Sized by its text (a fixed width cut "ADVANCED" short).
    c.tier:SetAnchor(TOP, c.kind, BOTTOM, 0, 0)
    for i, side in ipairs({ -1, 1 }) do
        local rule = WINDOW_MANAGER:CreateControl(NAME .. "CardRule" .. i, win, CT_TEXTURE)
        rule:SetDrawLayer(DL_CONTROLS)
        rule:SetDimensions(110, 2)
        if side < 0 then
            rule:SetAnchor(RIGHT, c.tier, LEFT, -6, 4)
            T.Corners(rule, G, 0, 1, 0, 1)
        else
            rule:SetAnchor(LEFT, c.tier, RIGHT, 6, 4)
            T.Corners(rule, G, 1, 0, 1, 0)
        end
    end
    c.who = Label(NAME .. "CardWho", win, LibFury.FONT_24_THICK, T.TEXT, TEXT_ALIGN_CENTER)
    c.who:SetDimensions(CW - 120, 30)
    c.who:SetAnchor(TOP, c.tier, BOTTOM, 0, 2)
    c.where = Label(NAME .. "CardWhere", win, LibFury.FONT_16, T.SUB, TEXT_ALIGN_CENTER)
    c.where:SetDimensions(CW - 120, 22)
    c.where:SetAnchor(TOP, c.who, BOTTOM, 0, 2)

    -- Three framed numbers.
    local tileY, tileW, tileH, gap = 430, 204, 112, 18
    local left = (CW - 3 * tileW - 2 * gap) / 2
    c.tiles = {}
    for i = 1, 3 do
        local x = left + (i - 1) * (tileW + gap)
        Fill(NAME .. "CardTileBg" .. i, win, x, tileY, tileW, tileH, T.SELECT, 0.55)
        Outline(NAME .. "CardTileEdge" .. i, win, x, tileY, tileW, tileH, G, 0.45)
        local head = Label(NAME .. "CardTileHead" .. i, win, LibFury.FONT_15_THICK, G, TEXT_ALIGN_CENTER)
        head:SetDimensions(tileW, 20)
        head:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 8)
        local value = Label(NAME .. "CardTileValue" .. i, win, "$(ANTIQUE_FONT)|42|soft-shadow-thick", T.TEXT, TEXT_ALIGN_CENTER)
        value:SetDimensions(tileW, 50)
        value:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 28)
        local note = Label(NAME .. "CardTileNote" .. i, win, LibFury.FONT_15, T.SUB, TEXT_ALIGN_CENTER)
        note:SetDimensions(tileW, 20)
        note:SetAnchor(TOPLEFT, win, TOPLEFT, x, tileY + 82)
        c.tiles[i] = { head = head, value = value, note = note }
    end

    -- Your buffs and debuffs: two columns, icon, name, %, bar.
    local effY = tileY + tileH + 22
    c.effHead = Label(NAME .. "CardEffHead", win, T.FONT_HEADER, T.BLUE)
    c.effHead:SetAnchor(TOPLEFT, win, TOPLEFT, 64, effY)
    local effLine = WINDOW_MANAGER:CreateControl(NAME .. "CardEffLine", win, CT_TEXTURE)
    effLine:SetDrawLayer(DL_CONTROLS)
    effLine:SetDimensions(200, 1)
    effLine:SetAnchor(LEFT, c.effHead, RIGHT, 12, 2)
    T.FadeRight(effLine, T.BLUE, 0.5)
    c.rows = {}
    local colW, rowH = (CW - 128 - 30) / 2, 44
    for i = 1, ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 64 + col * (colW + 30), effY + 34 + row * rowH
        local base = NAME .. "CardEff" .. i
        local icon = WINDOW_MANAGER:CreateControl(base .. "Icon", win, CT_TEXTURE)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
        local edge = Outline(base .. "IconEdge", win, x - 1, y - 1, 36, 36, GDK, 1)
        local name = Label(base .. "Name", win, LibFury.FONT_17, T.TEXT)
        name:SetDimensions(colW - 44 - 56, 22)
        name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        name:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y)
        local pct = Label(base .. "Pct", win, LibFury.FONT_17_THICK, T.TEXT, TEXT_ALIGN_RIGHT)
        pct:SetDimensions(56, 22)
        pct:SetAnchor(TOPLEFT, win, TOPLEFT, x + colW - 56, y)
        local track = Fill(base .. "Track", win, x + 44, y + 26, colW - 44, 5, T.HOVER, 1)
        local bar = WINDOW_MANAGER:CreateControl(base .. "Bar", win, CT_TEXTURE)
        bar:SetDrawLayer(DL_CONTROLS)
        bar:SetAnchor(TOPLEFT, win, TOPLEFT, x + 44, y + 26)
        T.Corners(bar, T.ESO and T.SUB or T.VIOLET, 0.8, 1, 0.8, 1)   -- ESO accent is white
        c.rows[i] = { icon = icon, name = name, pct = pct, track = track, bar = bar, width = colW - 44, edge = edge }
    end
    c.effNote = Label(NAME .. "CardEffNote", win, LibFury.FONT_14, T.MUTED)
    c.effNote:SetDimensions(CW - 128, 40)
    c.effNote:SetAnchor(TOPLEFT, win, TOPLEFT, 64, effY + 34 + 4 * rowH)

    -- The tier ladder.
    local ladY, ladW, ladH = effY + 34 + 4 * rowH + 44, 204, 58
    c.ladder = {}
    for i = 1, 3 do
        local x = left + (i - 1) * (ladW + gap)
        local bg = Fill(NAME .. "CardLadderBg" .. i, win, x, ladY, ladW, ladH, G, 0.08)
        local pips = {}
        for p = 1, i do
            local pip = Tex(NAME .. "CardLadderPip" .. i .. p, win, "QualifyPip.dds", 18, 18)
            pip:SetAnchor(TOP, win, TOPLEFT, x + ladW / 2 + (p - (i + 1) / 2) * 22, ladY + 8)
            pips[p] = pip
        end
        local text = Label(NAME .. "CardLadderText" .. i, win, LibFury.FONT_16, T.MUTED, TEXT_ALIGN_CENTER)
        text:SetDimensions(ladW, 22)
        text:SetAnchor(TOPLEFT, win, TOPLEFT, x, ladY + 30)
        -- Two outlines: faint for the others, gold for this card's tier.
        local faint = Outline(NAME .. "CardLadderFaint" .. i, win, x, ladY, ladW, ladH, T.MUTED, 0.35)
        local gold = Outline(NAME .. "CardLadderGold" .. i, win, x, ladY, ladW, ladH, G, 1, 2)
        c.ladder[i] = { bg = bg, pips = pips, text = text, faint = faint, gold = gold }
    end

    -- Why this card is not the next tier up (nothing on an Expert card).
    c.why = Label(NAME .. "CardWhy", win, LibFury.FONT_16, T.WARN, TEXT_ALIGN_CENTER)
    c.why:SetDimensions(CW - 128, 0)
    c.why:SetAnchor(TOP, win, TOP, 0, ladY + ladH + 8)

    -- Footer: seal, verify code, and the two buttons stacked on the right.
    local footY = ladY + ladH + 58
    c.seal = Tex(NAME .. "CardSeal", win, "QualifySeal.dds", 64, 64)
    c.seal:SetAnchor(TOPLEFT, win, TOPLEFT, 60, footY + 4)
    local verifyHead = Label(NAME .. "CardVerifyHead", win, LibFury.FONT_14, T.MUTED)
    verifyHead:SetAnchor(TOPLEFT, c.seal, TOPRIGHT, 14, 0)
    verifyHead:SetText(GetString(SI_FURYSTANKTOOLS_VERIFY_IN_GAME_FTANK_VERIFY_CODE))
    c.code = Label(NAME .. "CardCode", win, LibFury.FONT_22_THICK, T.SUB)
    c.code:SetAnchor(TOPLEFT, verifyHead, BOTTOMLEFT, 0, 2)
    c.checks = Label(NAME .. "CardChecks", win, LibFury.FONT_14, T.SUB)
    c.checks:SetAnchor(TOPLEFT, c.code, BOTTOMLEFT, 0, 2)
    c.copy = T.Button(NAME .. "CardCopy", win, GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function() Q.CopyDiscord(c.card) end,
        GetString(SI_FURYSTANKTOOLS_OPENS_ONE_DISCORD_POST_THAT_SUMS), "main")
    c.copy:SetDimensions(170, 30)
    c.copy:SetAnchor(TOPRIGHT, win, TOPRIGHT, -60, footY)
    c.done = T.Button(NAME .. "CardDone", win, GetString(SI_DIALOG_CLOSE), function() Hide(win) end,
        GetString(SI_FURYSTANKTOOLS_CLOSES_THE_CARD_FTANK_CARD_OPENS))
    c.done:SetDimensions(130, 30)
    c.done:SetAnchor(TOP, c.copy, BOTTOM, 0, 6)
end

local function Pct(p)
    return string.format("%d%%", math.floor(p * 100 + 0.5))
end

local function Who(card)
    local account = T.Account(card.account)
    if card.character and card.character ~= "" then return account .. "  ·  " .. card.character end
    return account
end

local function Kept(card)
    local list = {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= ADV_PCT then list[#list + 1] = e end
    end
    return list
end

-- Why a card is not the next tier up: "" on an Expert card.
function Q.WhyNot(card)
    if card.tier >= 3 then return "" end
    local nextTier = card.tier + 1
    local need, pct = (nextTier == 3 and EXP_N or ADV_N), (nextTier == 3 and EXP_PCT or ADV_PCT)
    local have, close = 0, {}
    for _, e in ipairs(card.effects or {}) do
        if e.pct >= pct then
            have = have + 1
        elseif #close < 3 then
            close[#close + 1] = string.format("%s %s", e.name, Pct(e.pct))
        end
    end
    if #close > 0 then
        return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS_CLOSEST),
            TIERS[nextTier], need, Pct(pct), have, table.concat(close, ", "))
    end
    return string.format(GetString(SI_FURYSTANKTOOLS_NOT_IT_NEEDS_EFFECTS),
        TIERS[nextTier], need, Pct(pct), have)
end

-- The card's Keep button.
RefreshKeep = function()
    local card, n = cardWin.card, Q.KeptCount()
    if card.keep then
        cardWin.keep:SetText(string.format(GetString(SI_FURYSTANKTOOLS_KEPT_OF), n, KEEP_MAX))
        cardWin.keep:SetEnabled(true)
    else
        cardWin.keep:SetText(GetString(SI_FURYSTANKTOOLS_KEEP_THIS_CARD))
        cardWin.keep:SetEnabled(n < KEEP_MAX)
    end
end

ShowCard = function(card)
    T = TT.Theme
    BuildCard()
    local c = cardWin
    c.card = card
    c.number:SetText(string.format(GetString(SI_FURYSTANKTOOLS_CARD_NO_V), card.number, card.version or TT.version))
    for i = 1, 3 do
        local pip = c.pips[i]
        pip:SetHidden(i > card.tier)
        pip:ClearAnchors()
        pip:SetAnchor(CENTER, c.crest, CENTER, (i - (card.tier + 1) / 2) * 30, -8)
    end
    c.tier:SetText(zo_strupper(TIERS[card.tier]))
    c.who:SetText(Who(card))
    local world = string.gsub(card.world or "", " Megaserver$", "")
    c.where:SetText(string.format(GetString(SI_FURYSTANKTOOLS_VETERAN_ASYLUM_SANCTORIUM), card.boss or "", world, T.DateTime(card.time)))
    local tiles = {
        { "HELD", Clock(card.lengthMs), GetString(SI_FURYSTANKTOOLS_N10_00_NEEDED) },
        { "TAUNT", TauntText(card.permille), GetString(SI_FURYSTANKTOOLS_NO_GAP_OVER_HALF_A_SECOND) },
        { "DEATHS", "0", GetString(SI_FURYSTANKTOOLS_STOOD_THE_WHOLE_FIGHT) },
    }
    for i, t in ipairs(tiles) do
        c.tiles[i].head:SetText(t[1])
        c.tiles[i].value:SetText(t[2])
        c.tiles[i].note:SetText(t[3])
    end
    local kept = Kept(card)
    local ex, adv = 0, 0
    for _, e in ipairs(kept) do
        adv = adv + 1
        if e.pct >= EXP_PCT then ex = ex + 1 end
    end
    c.effHead:SetText(string.format(GetString(SI_FURYSTANKTOOLS_KEPT_UP_BY_YOU_AT_80), ex, adv))
    local shown = card.effects or {}
    local anySet = false
    for i, row in ipairs(c.rows) do
        local e = shown[i]
        local on = e ~= nil
        row.icon:SetHidden(not on)
        row.name:SetHidden(not on)
        row.pct:SetHidden(not on)
        row.track:SetHidden(not on)
        row.bar:SetHidden(not on or e.pct <= 0)
        ShowLines(row.edge, on)
        if on then
            row.icon:SetTexture(e.icon or "")
            row.name:SetText(e.name .. (e.isSet and " *" or ""))
            if e.isSet then anySet = true end
            row.pct:SetText(Pct(e.pct))
            local color = e.pct >= EXP_PCT and T.TEXT or (e.pct >= ADV_PCT and T.SUB or T.MUTED)
            row.name:SetColor(color:UnpackRGBA())
            row.pct:SetColor(color:UnpackRGBA())
            row.bar:SetDimensions(math.max(1, row.width * math.min(e.pct, 1)), 5)
        end
    end
    local note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT)
    if #shown == 0 then
        note = GetString(SI_FURYSTANKTOOLS_NO_BUFFS_OR_DEBUFFS_ONLY_EFFECTS)   -- no effects shown, so no set either
    elseif anySet then
        note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_YOU_PUT_UP_COUNT_A_WORN_SET)
    end
    if card.synergies then   -- cards that counted the synergies you gave say so
        note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN)
        if #shown == 0 then
            note = GetString(SI_FURYSTANKTOOLS_NO_EFFECTS_SYN)
        elseif anySet then
            note = GetString(SI_FURYSTANKTOOLS_ONLY_EFFECTS_SYN_WORN_SET)
        end
    end
    c.effNote:SetText(note)
    for i = 1, 3 do
        local l = c.ladder[i]
        local this = i == card.tier
        local earned = i <= card.tier
        ShowLines(l.gold, this)
        ShowLines(l.faint, not this)
        l.bg:SetAlpha(this and 0.10 or 0.03)
        l.text:SetText(string.format(GetString(this and SI_FURYSTANKTOOLS_TIER_THIS_CARD
                or (earned and SI_FURYSTANKTOOLS_TIER_EARNED or SI_FURYSTANKTOOLS_TIER_NOT_EARNED)),
            TIERS[i]))
        l.text:SetColor((this and c.G or (earned and T.SUB or T.MUTED)):UnpackRGBA())
        for _, pip in ipairs(l.pips) do pip:SetAlpha(earned and 1 or 0.3) end
    end
    c.why:SetText(Q.WhyNot(card))
    c.code:SetText(card.code)
    c.checks:SetText(GetString(SI_FURYSTANKTOOLS_VETERAN_SOLO_NO_COMPANION_ENCOUNTER_LOG))
    -- Old cards have no page 2.
    c.tab2:SetEnabled(card.stats ~= nil)
    RefreshKeep()
    Q.HideStats()
    RoleBox.Show(T, c.win)
end

-- Letting a card go trims at the next pass, not now (it may be the card on screen).
PressKeep = function(card)
    if not card then return end
    Q.ToggleKept(card)
    RefreshKeep()
    Q.FillList()
end

-- Turn the page. The new page opens where the old one was.
function Q.ShowPage(page)
    T = TT.Theme
    if page == 2 then
        if not cardWin or not cardWin.card then return end
        local x, y = cardWin.win:GetCenter()
        if Q.ShowStats(cardWin.card, x, y) then Hide(cardWin.win) end
    else
        local x, y = Q.StatsCenter()
        Q.HideStats()
        if cardWin and cardWin.card then
            ShowCard(cardWin.card)
            if x then
                cardWin.win:ClearAnchors()
                cardWin.win:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
            end
        end
    end
end

-- The card at a place in the list, 1 = the newest.
function Q.ShowCard(index)
    local card = Q.Cards()[index or 1]
    if card then
        ShowCard(card)
    else
        TT.Msg(GetString(SI_FURYSTANKTOOLS_NO_QUALIFICATION_CARD_YET_FTANK_TEST))
    end
end
function Q.ShowLastCard() Q.ShowCard(1) end
