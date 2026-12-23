-- Fury's Healer Toolset - Healer Qualification test and card (/fheal test)
-- A 10 minute healer test on a dummy in your house (Target Centurion, Robust Refabricated is the
-- one made for it: a veteran dungeon dummy with no buffs). Alone, encounter log on. The clock
-- starts when your fight with the dummy starts; leaving combat, leaving the house, dying or
-- grouping up stops the test.
--
-- Levels (counted like Tank Toolset's Qualification Card, both are support roles):
--   Basic     steady casting (40 or more casts a minute; 50 to 60 is the aim), never fully dry
--             (your main resource never at 2% or less), and a heal over time up 80% or more
--   Advanced  and 3 of your buffs, debuffs, synergies or set effects up 50% or more
--   Expert    and 5 of them up 80% or more
-- Only effects you cast count. A buff counts when its skill or set text says it reaches the group;
-- a synergy is up 20 seconds after each cast; a set effect is judged against the most it can be up.
-- Healing done and overheal are shown, never graded: the dummy deals no damage, so almost all of
-- it is overheal. They are there to compare your own runs.
--
-- The verify code packs the card's numbers with a check worked out from them and your @account.
-- /fheal verify CODE @account shows what it says. The encounter log is the real proof.

local HT = FurysHealerToolset
local Q = {}
HT.Test = Q

local NAME = "FurysHealerToolset_Test"
local NEED_MS = 600000
local TICK = 500
local MIN_CPM, AIM_LOW, AIM_HIGH = 40, 50, 60
local HOT_PCT = 0.8
local ADV_N, ADV_PCT = 3, 0.5
local EXP_N, EXP_PCT = 5, 0.8
local DRY = 0.02
local KEEP_CARDS = 10

-- Which cards stay: the 10 newest, plus up to 5 you marked with Keep.
local KEEP_MARKED = 5
local function TrimCards(cards)
    local plain = 0
    for index = 1, #cards do
        if not cards[index].kept then plain = plain + 1 end
    end
    for index = #cards, 1, -1 do
        if plain <= KEEP_CARDS then break end
        if not cards[index].kept then
            table.remove(cards, index)
            plain = plain - 1
        end
    end
end
local YES = "|t18:18:/esoui/art/cadwell/check.dds|t"
local NO = "|t18:18:/esoui/art/buttons/decline_up.dds|t"

local T
local run
local cardWin, textWin, hud
local shownCard = 1
local lastResult

local function SV() return HT.SV() end
local function Say(text) HT.Msg(text) end

local function Clock(ms)
    local s = math.floor(math.max(ms, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local TIERS = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }

------------------------------------------------------------------------------
-- Checks
------------------------------------------------------------------------------
function Q.Checks()
    return {
        house = GetCurrentZoneHouseId() ~= 0,
        solo = not IsUnitGrouped("player") and not HasActiveCompanion(),
        log = IsEncounterLogEnabled(),
    }
end
local function AllPass(c) return c.house and c.solo and c.log end

------------------------------------------------------------------------------
-- The verify code (the same packing as Tank Toolset's, with its own key)
------------------------------------------------------------------------------
local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
local KEY = "FurysHealerToolset-Qualify-1"
local BASE_TIME = 1767225600

local function Hash(text, mod)
    local h = 7
    for i = 1, #text do h = (h * 131 + string.byte(text, i)) % mod end
    return h
end

local function Encode(n, chars)
    local out = {}
    for i = chars, 1, -1 do
        local d = n % 32
        out[i] = string.sub(ALPHABET, d + 1, d + 1)
        n = (n - d) / 32
    end
    return table.concat(out)
end

local function Decode(text)
    local n = 0
    for i = 1, #text do
        local at = string.find(ALPHABET, string.sub(text, i, i), 1, true)
        if not at then return nil end
        n = n * 32 + at - 1
    end
    return n
end

local function Check(a, b0, account)
    return Hash(KEY .. ":" .. a .. ":" .. b0 .. ":" .. zo_strlower(account), 1048573)
end

local function MakeCode(card)
    local minutes = math.max(math.floor((card.time - BASE_TIME) / 60), 0) % 4194304
    local a = ((minutes * 128 + math.min(zo_round(card.cpm), 127)) * 4 + card.tier) * 16 + math.min(card.count, 15)
    local b0 = (card.number % 4096) * 65536 + Hash(zo_strlower(card.account), 65521)
    local b = b0 * 1048576 + Check(a, b0, card.account)
    local text = Encode(a, 8) .. Encode(b, 10)
    return string.sub(text, 1, 6) .. "-" .. string.sub(text, 7, 12) .. "-" .. string.sub(text, 13, 18)
end

local function ReadCode(code, account)
    code = zo_strupper(code or "")
    code = string.gsub(code, "[%s%-]", "")
    code = string.gsub(code, "O", "0")
    code = string.gsub(code, "[IL]", "1")
    if #code ~= 18 then return nil, GetString(SI_FURYSHEALERTOOLSET_CODE_LENGTH) end
    local a, b = Decode(string.sub(code, 1, 8)), Decode(string.sub(code, 9, 18))
    if not a or not b then return nil, GetString(SI_FURYSHEALERTOOLSET_CODE_LETTER) end
    local check = b % 1048576
    local b0 = (b - check) / 1048576
    if Check(a, b0, account) ~= check then return nil, "mismatch" end
    local count = a % 16; a = (a - count) / 16
    local tier = a % 4; a = (a - tier) / 4
    local cpm = a % 128; a = (a - cpm) / 128
    if tier < 1 or tier > 3 then return nil, "mismatch" end
    return { time = BASE_TIME + a * 60, cpm = cpm, tier = tier, count = count, number = math.floor(b0 / 65536) }
end

------------------------------------------------------------------------------
-- Copy text window (Copy for Discord, verify)
------------------------------------------------------------------------------
local function ShowText(title, hint, text, selectable)
    T = HT.Theme
    if not textWin then
        local win = HT.NewWindow(NAME .. "Text", 640, 520, "")
        local hintLabel = HT.Label(NAME .. "TextHint", win, 16, T.SUB)
        hintLabel:SetDimensions(600, 0)
        hintLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 60)
        local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TextBoxBg", win, "ZO_MultiLineEditBackdrop_Keyboard")
        boxBg:SetAnchor(TOPLEFT, hintLabel, BOTTOMLEFT, 0, 8)
        boxBg:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -60)
        local box = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "TextBox", boxBg, "ZO_DefaultEditMultiLineForBackdrop")
        box:SetFont(T.Font(T.FONT_BODY))
        box:SetMultiLine(true)
        box:SetNewLineEnabled(true)
        box:SetMaxInputChars(20000)
        T.SkinEdit(boxBg, box)
        local select = T.Button(NAME .. "TextSelect", win, GetString(SI_LIBFURY_W_SELECT_ALL), function()
            box:TakeFocus()
            box:SelectAll()
        end, GetString(SI_LIBFURY_W_SELECTS_ALL_THE_TEXT_THEN_PRESS))
        select:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -20, -18)
        textWin = { win = win, title = win:GetNamedChild("Title"), hint = hintLabel, box = box, select = select }
    end
    textWin.title:SetText(title)
    textWin.hint:SetText(hint)
    textWin.box:SetText(text)
    textWin.select:SetHidden(not selectable)
    HT.ShowWindow(textWin.win)
    if selectable then
        textWin.box:TakeFocus()
        textWin.box:SelectAll()
    end
end

HT.ShowText = function(...) return ShowText(...) end

------------------------------------------------------------------------------
-- While a test runs: a small box with the clock and a Stop button.
------------------------------------------------------------------------------
local function ShowHud(at)
    if not hud then
        -- The top-level window follows the HUD scenes (not over the map, inventory or settings);
        -- hud.inner is what shows while a test runs.
        hud = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Hud")
        hud:SetDimensions(250, 84)
        hud:SetClampedToScreen(true)
        local pos = SV().testBoxPos
        if pos then
            hud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
        else
            hud:SetAnchor(TOP, GuiRoot, TOP, 0, 90)
        end
        hud:SetHandler("OnMoveStop", function(self)
            SV().testBoxPos = { x = self:GetLeft(), y = self:GetTop() }
        end)
        hud.inner = WINDOW_MANAGER:CreateControl(NAME .. "HudInner", hud, CT_CONTROL)
        hud.inner:SetAnchorFill(hud)
        hud.inner:SetHidden(true)
        T.SoftBack(hud.inner)
        hud.label = HT.Label(NAME .. "HudText", hud.inner, 18, T.VIOLET, TEXT_ALIGN_CENTER)
        hud.label:SetDimensions(234, 24)
        hud.label:SetAnchor(TOP, hud.inner, TOP, 0, 8)
        hud.stop = T.Button(NAME .. "HudStop", hud.inner, GetString(SI_LIBFURY_W_STOP_THE_TEST), function() Q.Cancel() end,
            GetString(SI_FURYSHEALERTOOLSET_STOP_TEST_TIP), "danger")
        hud.stop:SetDimensions(170, 30)
        hud.stop:SetAnchor(BOTTOM, hud.inner, BOTTOM, 0, -10)
        local fragment = ZO_HUDFadeSceneFragment:New(hud)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end
    if at then
        hud.label:SetText(string.format(GetString(SI_FURYSHEALERTOOLSET_TEST_CLOCK), Clock(at)))
    else
        hud.label:SetText(GetString(SI_FURYSHEALERTOOLSET_HIT_THE_DUMMY))
    end
    if hud.inner:IsHidden() then
        hud.inner:SetHidden(false)
        hud:SetMouseEnabled(true)
        hud:SetMovable(true)
    end
end

local function HideHud()
    if hud then
        hud.inner:SetHidden(true)
        hud:SetMouseEnabled(false)
        hud:SetMovable(false)
    end
end

------------------------------------------------------------------------------
-- The test window
------------------------------------------------------------------------------
-- The Test tab of the Healer Toolset window (Page.lua) draws these lines and owns the Start the
-- test and My cards buttons.
local function RefreshTest() HT.RefreshPage("test") end

function Q.Fill(L)
    T = HT.Theme
    local c = Q.Checks()
    L.Add(GetString(SI_FURYSHEALERTOOLSET_TEST_INTRO), "sub")
    L.Add(GetString(SI_LIBFURY_W_BEFORE_YOU_START), "title")
    L.Add((c.house and YES or NO) .. " " .. GetString(c.house and SI_FURYSHEALERTOOLSET_IN_A_HOUSE or SI_FURYSHEALERTOOLSET_NOT_IN_A_HOUSE))
    L.Add((c.solo and YES or NO) .. " " .. GetString(c.solo and SI_FURYSHEALERTOOLSET_ALONE or SI_FURYSHEALERTOOLSET_NOT_ALONE))
    L.Add((c.log and YES or NO) .. " " .. GetString(c.log and SI_FURYSHEALERTOOLSET_LOG_ON or SI_FURYSHEALERTOOLSET_LOG_OFF))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_THE_LEVELS), "title")
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_BASIC_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_ADVANCED_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEVEL_EXPERT_TEXT))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_COUNTING_TEXT), "sub")
    if lastResult then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_LAST_RESULT), "title")
        for _, line in ipairs(lastResult) do L.Add(line.text, line.kind) end
    end
    -- With another role toolset installed: the newest card of every role.
    local all = LibFury.Roles.CardLines(HT.Theme, "/fheal verify")
    if all then
        L.Add(all.title, "title")
        for _, text in ipairs(all.lines) do L.Add(text) end
    end
end

function Q.CanStart() return run == nil and AllPass(Q.Checks()) end

-- Opens the Healer Toolset window on its Test tab.
function Q.ShowTest()
    T = HT.Theme
    HT.ShowPage("test")
end

------------------------------------------------------------------------------
-- Running
------------------------------------------------------------------------------
local Stop, Fail, Pass

function Q.Running() return run ~= nil end

local function Tick()
    if not run then return end
    local now = GetFrameTimeMilliseconds()
    local c = Q.Checks()
    if not c.house then return Fail(GetString(SI_FURYSHEALERTOOLSET_FAIL_LEFT_HOUSE)) end
    if not c.solo then return Fail(GetString(SI_FURYSHEALERTOOLSET_FAIL_GROUP)) end
    if not c.log then return Fail(GetString(SI_FURYSHEALERTOOLSET_FAIL_LOG)) end
    local F = HT.Fight.Current()
    if not run.startMs then
        if F and F.startMs >= run.armedAt then   -- never a fight from before Start was pressed
            run.startMs = F.startMs
            run.fight = F
            T.Alert(GetString(SI_FURYSHEALERTOOLSET_CLOCK_RUNNING), "info", 3000, nil, true)
        else
            ShowHud(nil)
        end
        return
    end
    local at = now - run.startMs
    if F ~= run.fight then return Fail(string.format(GetString(SI_FURYSHEALERTOOLSET_FAIL_FIGHT_ENDED), Clock(at))) end
    ShowHud(at)
    if at >= NEED_MS then Pass() end
end

local function OnDeath(_, tag, isDead)
    if run and tag == "player" and isDead then
        Fail(string.format(GetString(SI_FURYSHEALERTOOLSET_FAIL_DIED), Clock(run.startMs and GetFrameTimeMilliseconds() - run.startMs or 0)))
    end
end

function Q.Start()
    T = HT.Theme
    if run then return end
    if not AllPass(Q.Checks()) then
        RefreshTest()
        return
    end
    if IsUnitInCombat("player") then
        Say(GetString(SI_FURYSHEALERTOOLSET_LEAVE_COMBAT_FIRST))
        return
    end
    -- a fight stays open a few seconds after combat ends: wait for it to close
    if LibFury.Fight.InFight() then
        Say(GetString(SI_FURYSHEALERTOOLSET_LEAVE_COMBAT_FIRST))
        return
    end
    run = { armedAt = GetFrameTimeMilliseconds() }
    HT.Fight.Refresh()
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Tick)
    LibFury.Fight.On(NAME, "death", function(tag, isDead) OnDeath(nil, tag, isDead) end)
    Say(GetString(SI_FURYSHEALERTOOLSET_TEST_STARTED))
    ShowHud(nil)
    HT.HidePage()
end

Stop = function()
    if not run then return end
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    LibFury.Fight.Off(NAME, "death")
    HideHud()
    HT.Fight.Refresh()
end

function Q.Cancel()
    if not run then return end
    Stop()
    Say(GetString(SI_FURYSHEALERTOOLSET_TEST_STOPPED))
    lastResult = { { text = GetString(SI_FURYSHEALERTOOLSET_TEST_STOPPED), kind = "sub" } }
    Q.ShowTest()
end

Fail = function(why)
    Stop()
    Say(string.format(GetString(SI_FURYSHEALERTOOLSET_TEST_FAILED), why))
    T.Alert(GetString(SI_FURYSHEALERTOOLSET_TEST_FAILED_SHORT), "bad", 5000, why, true)
    lastResult = { { text = why, kind = "bad" } }
    Q.ShowTest()
end

-- Advice for the next run, from the card.
local function WorkOn(card)
    local out = {}
    if card.cpm < AIM_LOW then out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_CPM), zo_round(card.cpm), AIM_LOW, AIM_HIGH) end
    if card.early > card.casts / 10 then out[#out + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_WORK_EARLY), card.early) end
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

Pass = function()
    local F, sk = HT.Fight.Current()
    local rows = HT.Fight.Rows(F, sk)
    local _, magMax = GetUnitPower("player", POWERTYPE_MAGICKA)
    local _, stamMax = GetUnitPower("player", POWERTYPE_STAMINA)
    local main = magMax >= stamMax and POWERTYPE_MAGICKA or POWERTYPE_STAMINA
    local low = F.low[main]
    local minutes = NEED_MS / 60000
    local cpm = F.casts / minutes
    local hot = { name = nil, pct = 0 }
    local effects = {}
    for _, r in ipairs(rows) do
        if r.kind == "hot" then
            if r.pct > hot.pct then hot = { name = r.name, pct = r.pct } end
        else
            effects[#effects + 1] = { name = r.name, kind = r.kind, pct = r.pct }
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
    local total = F.healing + F.overheal
    local card = {
        time = os.time(), tier = tier, cpm = cpm, casts = F.casts, early = F.early, count = tier == 3 and exp or adv,
        account = GetDisplayName(), character = zo_strformat("<<1>>", GetUnitName("player")), world = GetWorldName(),
        hotName = hot.name, hotPct = hot.pct, low = low, effects = effects,
        healing = F.healing, hps = F.healing * 1000 / NEED_MS, overPct = total > 0 and F.overheal / total or 0,
        version = HT.version,
    }
    -- Page 2 of the card: everything the fight reader recorded about the test fight.
    card.rec = HT.Fight.EndNow()
    Stop()
    if tier == 0 then
        lastResult = { { text = GetString(SI_FURYSHEALERTOOLSET_NOT_PASSED), kind = "bad" } }
        if not basic.cpm then lastResult[#lastResult + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_NEED_CPM), zo_round(cpm), MIN_CPM) } end
        if not basic.dry then lastResult[#lastResult + 1] = { text = GetString(SI_FURYSHEALERTOOLSET_NEED_DRY) } end
        if not basic.hot then lastResult[#lastResult + 1] = { text = string.format(GetString(SI_FURYSHEALERTOOLSET_NEED_HOT), Pct(hot.pct)) } end
        Say(GetString(SI_FURYSHEALERTOOLSET_NOT_PASSED))
        T.Alert(GetString(SI_FURYSHEALERTOOLSET_NOT_PASSED), "warn", 5000, nil, true)
        Q.ShowTest()
        return
    end
    local sv = SV()
    -- Cards are shared by all characters, so the count follows the newest card too.
    sv.cardCount = math.max(sv.cardCount, sv.cards[1] and sv.cards[1].number or 0) + 1
    card.build = LibFury.Roles.Build()
    card.number = sv.cardCount
    card.code = MakeCode(card)
    table.insert(sv.cards, 1, card)
    TrimCards(sv.cards)
    lastResult = { { text = string.format(GetString(SI_FURYSHEALERTOOLSET_PASSED_TIER), TIERS[tier]), kind = "good" } }
    Say(string.format(GetString(SI_FURYSHEALERTOOLSET_PASSED_TIER), TIERS[tier]))
    T.Alert(string.format(GetString(SI_FURYSHEALERTOOLSET_PASSED_TIER), TIERS[tier]), "good", 6000, nil, true)
    Q.ShowCard(1)
end

------------------------------------------------------------------------------
-- The card
------------------------------------------------------------------------------
local function DiscordText(card)
    local lines = {
        string.format("**%s** · %s", GetString(SI_FURYSHEALERTOOLSET_CARD_TITLE), TIERS[card.tier]),
        string.format("%s · %s · %s", card.account, card.character, HT.Theme.DateTime(card.time)),
        string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_BASIC), zo_round(card.cpm), card.hotName or "-", Pct(card.hotPct)),
        string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_EFFECTS), card.count, card.tier == 3 and "80%" or "50%"),
    }
    for i = 1, math.min(8, #card.effects) do
        local e = card.effects[i]
        lines[#lines + 1] = string.format("- %s · %s", e.name, Pct(e.pct))
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_HEALING), HT.Theme.Short(card.hps), Pct(card.overPct))
    lines[#lines + 1] = string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_VERIFY), card.code, card.account)
    return table.concat(lines, "\n")
end

local cardPage = 1   -- 1: the card, 2: the test fight in full

local function FillCard()
    local cards = SV().cards
    shownCard = zo_clamp(shownCard, 1, math.max(#cards, 1))
    local card = cards[shownCard]
    local L = HT.Lines(cardWin)
    cardWin.prev:SetEnabled(shownCard < #cards)
    cardWin.next:SetEnabled(shownCard > 1)
    cardWin.copy:SetEnabled(card ~= nil)
    cardWin.keep:SetEnabled(card ~= nil)
    cardWin.page:SetEnabled(card ~= nil)
    cardWin.keep:SetText(GetString(card and card.kept and SI_FURYSHEALERTOOLSET_CARD_UNKEEP or SI_FURYSHEALERTOOLSET_CARD_KEEP))
    cardWin.page:SetText(GetString(cardPage == 2 and SI_FURYSHEALERTOOLSET_CARD_PAGE_1 or SI_FURYSHEALERTOOLSET_CARD_PAGE_2))
    if not card then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_NO_CARDS), "sub")
        L.Done()
        return
    end
    if cardPage == 2 then
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LEVEL), TIERS[card.tier], card.number), "good")
        if card.rec then
            HT.Fights.Fill(L, card.rec)
        else
            L.Add(GetString(SI_FURYSHEALERTOOLSET_CARD_NO_PAGE_2), "sub")
        end
        L.Done()
        return
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LEVEL), TIERS[card.tier], card.number), "good")
    L.Add(string.format("%s · %s · %s", card.account, card.character, HT.Theme.DateTime(card.time)), "sub")
    if card.kept then L.Add(GetString(SI_FURYSHEALERTOOLSET_CARD_KEPT), "sub") end
    if card.build then L.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), card.build), "sub") end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_BASIC_STEADY), "title")
    L.Add(YES .. " " .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_CPM), zo_round(card.cpm), AIM_LOW, AIM_HIGH))
    L.Add(YES .. " " .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LOW), Pct(card.low)))
    L.Add(YES .. " " .. string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_HOT), card.hotName or "-", Pct(card.hotPct)))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_ADVANCED_LINE), "title")
    L.Add((card.tier >= 2 and YES or NO) .. " " .. string.format(GetString(SI_FURYSHEALERTOOLSET_EFFECTS_AT), ADV_N, "50%"))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_EXPERT_LINE), "title")
    L.Add((card.tier >= 3 and YES or NO) .. " " .. string.format(GetString(SI_FURYSHEALERTOOLSET_EFFECTS_AT), EXP_N, "80%"))
    L.Add(GetString(SI_FURYSHEALERTOOLSET_EFFECTS_YOU_KEPT_UP), "title")
    for _, e in ipairs(card.effects) do
        L.Add(string.format("%s   %s", e.name, Pct(e.pct)), e.pct >= EXP_PCT and "good" or (e.pct < ADV_PCT and "sub" or nil))
    end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_SHOWN_NOT_GRADED), "title")
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_HEALING), HT.Theme.Short(card.healing), HT.Theme.Short(card.hps), Pct(card.overPct)))
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_EARLY_LINE), card.early))
    local work = WorkOn(card)
    if #work > 0 then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_WORK_ON_NEXT), "title")
        for _, line in ipairs(work) do L.Add(line) end
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_VERIFY_CODE), card.code), "sub", 16)
    L.Done()
end

function Q.ShowCard(index)
    T = HT.Theme
    if not cardWin then
        cardWin = HT.NewWindow(NAME .. "Card", 700, 760, GetString(SI_FURYSHEALERTOOLSET_CARD_TITLE), 64)
        HT.Theme.Paint(cardWin:GetNamedChild("Title"), HT.Theme.GOLD)
        cardWin.copy = T.Button(NAME .. "CardCopy", cardWin, GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), function()
            local card = SV().cards[shownCard]
            if card then ShowText(GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_FURYSHEALERTOOLSET_COPY_HINT), DiscordText(card), true) end
        end, GetString(SI_FURYSHEALERTOOLSET_COPY_FOR_DISCORD_TIP))
        cardWin.copy:SetDimensions(180, 30)
        cardWin.copy:SetAnchor(BOTTOMLEFT, cardWin, BOTTOMLEFT, 20, -18)
        cardWin.prev = T.Button(NAME .. "CardPrev", cardWin, GetString(SI_FURYSHEALERTOOLSET_OLDER), function() shownCard = shownCard + 1; FillCard() end,
            GetString(SI_FURYSHEALERTOOLSET_OLDER_CARD_TIP))
        cardWin.prev:SetDimensions(100, 30)
        cardWin.prev:SetAnchor(LEFT, cardWin.copy, RIGHT, 8, 0)
        cardWin.next = T.Button(NAME .. "CardNext", cardWin, GetString(SI_FURYSHEALERTOOLSET_NEWER), function() shownCard = shownCard - 1; FillCard() end,
            GetString(SI_FURYSHEALERTOOLSET_NEWER_CARD_TIP))
        cardWin.next:SetDimensions(100, 30)
        cardWin.next:SetAnchor(LEFT, cardWin.prev, RIGHT, 8, 0)
        -- Page 2: the whole test fight, as the Fights tab draws a fight.
        cardWin.page = T.Button(NAME .. "CardPage", cardWin, GetString(SI_FURYSHEALERTOOLSET_CARD_PAGE_2), function()
            cardPage = cardPage == 2 and 1 or 2
            FillCard()
        end, GetString(SI_FURYSHEALERTOOLSET_CARD_PAGE_TIP))
        cardWin.page:SetDimensions(100, 30)
        cardWin.page:SetAnchor(LEFT, cardWin.next, RIGHT, 8, 0)
        -- Keep: this card stays however many newer ones come (up to 5 kept).
        cardWin.keep = T.Button(NAME .. "CardKeep", cardWin, GetString(SI_FURYSHEALERTOOLSET_CARD_KEEP), function()
            local card = SV().cards[shownCard]
            if not card then return end
            if card.kept then
                card.kept = nil
                TrimCards(SV().cards)
            else
                local kept = 0
                for _, other in ipairs(SV().cards) do
                    if other.kept then kept = kept + 1 end
                end
                if kept >= KEEP_MARKED then
                    Say(string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_KEPT_FULL), KEEP_MARKED))
                    return
                end
                card.kept = true
            end
            FillCard()
        end, GetString(SI_FURYSHEALERTOOLSET_CARD_KEEP_TIP))
        cardWin.keep:SetDimensions(140, 30)
        cardWin.keep:SetAnchor(LEFT, cardWin.page, RIGHT, 8, 0)
    end
    shownCard = index or 1
    cardPage = 1
    FillCard()
    HT.ShowWindow(cardWin)
end

function Q.ShowLastCard() Q.ShowCard(1) end

function Q.Verify(args)
    T = HT.Theme
    local code, account = string.match(args or "", "^%s*(%S+)%s+(@%S+)%s*$")
    if not code then
        Say(GetString(SI_FURYSHEALERTOOLSET_VERIFY_HOW))
        return
    end
    ShowText(GetString(SI_LIBFURY_W_VERIFY_A_CARD), GetString(SI_FURYSHEALERTOOLSET_WHAT_THE_CODE_SAYS), Q.CheckText(code, account), false)
end

-- What one code says, as text. A code for all roles ("T:.../H:.../D:...") goes to LibFury,
-- which asks each role's toolset for its part.
function Q.CheckText(code, account)
    T = HT.Theme
    if LibFury.Roles.IsAllCode(code) then return LibFury.Roles.CheckAll(code, account) end
    local card, why = ReadCode(code, account)
    local text
    if not card then
        text = why == "mismatch" and string.format(GetString(SI_FURYSHEALERTOOLSET_CODE_MISMATCH), account) or why
    else
        text = table.concat({
            string.format(GetString(SI_FURYSHEALERTOOLSET_CODE_MATCHES), account),
            "",
            string.format(GetString(SI_FURYSHEALERTOOLSET_CARD_LEVEL), TIERS[card.tier], card.number),
            string.format(GetString(SI_FURYSHEALERTOOLSET_VERIFY_WHEN), T.DateTime(card.time)),
            string.format(GetString(SI_FURYSHEALERTOOLSET_VERIFY_CPM), card.cpm),
            string.format(GetString(SI_FURYSHEALERTOOLSET_DISCORD_EFFECTS), card.count, card.tier == 3 and "80%" or "50%"),
            "",
            GetString(SI_FURYSHEALERTOOLSET_VERIFY_NOTE),
        }, "\n")
    end
    return text
end
