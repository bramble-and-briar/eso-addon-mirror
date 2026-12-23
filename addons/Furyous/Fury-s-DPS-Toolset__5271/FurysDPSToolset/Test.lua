-- Fury's DPS Toolset - the DPS Qualification test and card (/fdps test)
-- The standard parse: kill the trial dummy in your house (Target Iron Atronach, Trial: 21 million
-- health) from full to dead, alone. The clock starts with your first hit. Leaving the house,
-- grouping up, calling a companion or dying stops the test.
--
-- The card shows the damage number everyone asks for. A level needs its damage AND its play lines
-- (Report.lua): Basic 80,000 DPS with the kill finished and 85% of the time casting; Advanced
-- 110,000 and 4 of the 6 lines at their aim; Expert 150,000 and all 6.
--
-- The verify code packs the card's numbers with a check worked out from them and your @account.
-- /fdps verify CODE @account shows what it says.

local DT = FurysDPSToolset
local Q = {}
DT.Test = Q

local NAME = "FurysDPSToolset_Test"
local TICK = 500
local DUMMY_LOW, DUMMY_HIGH = 20500000, 21500000   -- the trial dummy's 21 million health
local KILL_SHARE = 0.99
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
local lastResult, lastRec

local function SV() return DT.SV() end
local function Say(text) DT.Msg(text) end

local TIERS = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }
Q.TIERS = TIERS

function Q.Checks()
    return {
        house = GetCurrentZoneHouseId() ~= 0,
        solo = not IsUnitGrouped("player") and not HasActiveCompanion(),
    }
end
local function AllPass(c) return c.house and c.solo end

------------------------------------------------------------------------------
-- The verify code (the same packing as Fury's other role toolsets, with its own key)
------------------------------------------------------------------------------
local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
local KEY = "FurysDPSToolset-Qualify-1"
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

-- a: minutes since BASE_TIME (22 bits), DPS in thousands (9 bits), level (2 bits), lines at their aim (3 bits)
local function MakeCode(card)
    local minutes = math.max(math.floor((card.time - BASE_TIME) / 60), 0) % 4194304
    local a = ((minutes * 512 + math.min(math.floor(card.dps / 1000), 511)) * 4 + card.tier) * 8 + math.min(card.ok, 7)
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
    if #code ~= 18 then return nil, GetString(SI_FURYSDPSTOOLSET_CODE_LENGTH) end
    local a, b = Decode(string.sub(code, 1, 8)), Decode(string.sub(code, 9, 18))
    if not a or not b then return nil, GetString(SI_FURYSDPSTOOLSET_CODE_LETTER) end
    local check = b % 1048576
    local b0 = (b - check) / 1048576
    if Check(a, b0, account) ~= check then return nil, "mismatch" end
    local ok = a % 8; a = (a - ok) / 8
    local tier = a % 4; a = (a - tier) / 4
    local dpsK = a % 512; a = (a - dpsK) / 512
    if tier < 1 or tier > 3 then return nil, "mismatch" end
    return { time = BASE_TIME + a * 60, dpsK = dpsK, tier = tier, ok = ok, number = math.floor(b0 / 65536) }
end

------------------------------------------------------------------------------
-- Copy text window (Copy for Discord, Copy as text, verify)
------------------------------------------------------------------------------
function DT.ShowText(title, hint, text, selectable)
    T = DT.Theme
    if not textWin then
        local win = DT.NewWindow(NAME .. "Text", 640, 520, "")
        local hintLabel = DT.Label(NAME .. "TextHint", win, 16, T.SUB)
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
    DT.ShowWindow(textWin.win)
    if selectable then
        textWin.box:TakeFocus()
        textWin.box:SelectAll()
    end
end

------------------------------------------------------------------------------
-- While a test runs: a small box with the clock, your damage so far and a Stop button.
------------------------------------------------------------------------------
local function ShowHud(text)
    if not hud then
        hud = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Hud")
        hud:SetDimensions(270, 84)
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
        hud.label = DT.Label(NAME .. "HudText", hud.inner, 18, T.VIOLET, TEXT_ALIGN_CENTER)
        hud.label:SetDimensions(254, 24)
        hud.label:SetAnchor(TOP, hud.inner, TOP, 0, 8)
        hud.stop = T.Button(NAME .. "HudStop", hud.inner, GetString(SI_LIBFURY_W_STOP_THE_TEST), function() Q.Cancel() end,
            GetString(SI_FURYSDPSTOOLSET_STOP_TEST_TIP), "danger")
        hud.stop:SetDimensions(170, 30)
        hud.stop:SetAnchor(BOTTOM, hud.inner, BOTTOM, 0, -10)
        local fragment = ZO_HUDFadeSceneFragment:New(hud)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end
    hud.label:SetText(text)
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
-- The Test tab of the DPS Toolset window
------------------------------------------------------------------------------
function Q.Fill(L)
    local AIM = DT.Report.AIM
    local Num = DT.Theme.Num
    local c = Q.Checks()
    L.Add(GetString(SI_FURYSDPSTOOLSET_TEST_INTRO), "sub", 0)
    L.Add(GetString(SI_FURYSDPSTOOLSET_ONLY_DUMMY), "warn")
    L.Add(GetString(SI_LIBFURY_W_BEFORE_YOU_START), "title")
    L.Add((c.house and YES or NO) .. " " .. GetString(c.house and SI_FURYSDPSTOOLSET_IN_A_HOUSE or SI_FURYSDPSTOOLSET_NOT_IN_A_HOUSE))
    L.Add((c.solo and YES or NO) .. " " .. GetString(c.solo and SI_FURYSDPSTOOLSET_ALONE or SI_FURYSDPSTOOLSET_NOT_ALONE))
    L.Add(GetString(SI_FURYSDPSTOOLSET_THE_LEVELS), "title")
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_BASIC_TEXT), Num(AIM.dps[1]), DT.Pct(AIM.castingBasic)))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_ADVANCED_TEXT), Num(AIM.dps[2]), AIM.lines))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_LEVEL_EXPERT_TEXT), Num(AIM.dps[3])))
    L.Add(GetString(SI_FURYSDPSTOOLSET_THE_LINES), "title")
    for _, id in ipairs({ SI_FURYSDPSTOOLSET_AIM_LIGHT, SI_FURYSDPSTOOLSET_AIM_CASTING, SI_FURYSDPSTOOLSET_AIM_KEEP, SI_FURYSDPSTOOLSET_AIM_FINISHER,
        SI_FURYSDPSTOOLSET_AIM_ULTIMATE, SI_FURYSDPSTOOLSET_AIM_RESOURCES }) do
        L.Add(GetString(id))
    end
    L.Add(GetString(SI_FURYSDPSTOOLSET_COUNTING_TEXT), "sub")
    if lastResult then
        L.Add(GetString(SI_FURYSDPSTOOLSET_LAST_RESULT), "title")
        for _, line in ipairs(lastResult) do L.Add(line.text, line.kind) end
        if lastRec then
            L.Add(GetString(SI_FURYSDPSTOOLSET_WHAT_TO_FIX), "title")
            DT.Sheets.FixLines(L, lastRec)
        end
    end
    -- With another role toolset installed: the newest card of every role.
    local all = LibFury.Roles.CardLines(DT.Theme, "/fdps verify")
    if all then
        L.Add(all.title, "title")
        for _, text in ipairs(all.lines) do L.Add(text) end
    end
end

function Q.CanStart() return AllPass(Q.Checks()) and not run end
function Q.LastRecord() return lastRec end

------------------------------------------------------------------------------
-- Running
------------------------------------------------------------------------------
local Stop, Fail

function Q.Running() return run ~= nil end

local function Tick()
    if not run then return end
    local c = Q.Checks()
    if not c.house then return Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_LEFT_HOUSE)) end
    if not c.solo then return Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_GROUP)) end
    local F = DT.Fight.Current()
    if F and F.startMs >= run.armedAt and F.firstHit then   -- never a fight from before Start was pressed
        run.started = true
        run.idleAt = nil
        local ms = GetFrameTimeMilliseconds() - F.firstHit
        ShowHud(string.format(GetString(SI_FURYSDPSTOOLSET_TEST_CLOCK), DT.Clock(ms), T.Num(zo_round(F.dmg * 1000 / math.max(ms, 1000)))))
    elseif not run.started then
        ShowHud(GetString(SI_FURYSDPSTOOLSET_HIT_THE_DUMMY))
    elseif not IsUnitInCombat("player") then
        -- 2026.12.21.10 (Albert: yes): the fight ended and nothing judged it (only light attacks,
        -- so no fight was recorded). The test stops itself in place of staying armed with an old clock.
        local now = GetFrameTimeMilliseconds()
        run.idleAt = run.idleAt or now
        if now - run.idleAt > 5000 then return Q.Cancel() end
    end
end

local function OnDeath(tag, isDead)
    if run and tag == "player" and isDead then Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_DIED)) end
end

function Q.Start()
    T = DT.Theme
    if run then return end
    if not AllPass(Q.Checks()) then
        DT.RefreshPage()
        return
    end
    if IsUnitInCombat("player") or LibFury.Fight.InFight() then
        Say(GetString(SI_FURYSDPSTOOLSET_LEAVE_COMBAT_FIRST))
        return
    end
    run = { armedAt = GetFrameTimeMilliseconds() }
    DT.Fight.Refresh()
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Tick)
    LibFury.Fight.On(NAME, "death", OnDeath)
    Say(GetString(SI_FURYSDPSTOOLSET_TEST_STARTED))
    ShowHud(GetString(SI_FURYSDPSTOOLSET_HIT_THE_DUMMY))
    DT.HidePage()
end

Stop = function()
    if not run then return end
    run = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    LibFury.Fight.Off(NAME, "death")
    HideHud()
    DT.Fight.Refresh()
end

function Q.Cancel()
    if not run then return end
    Stop()
    Say(GetString(SI_FURYSDPSTOOLSET_TEST_STOPPED))
    lastResult, lastRec = { { text = GetString(SI_FURYSDPSTOOLSET_TEST_STOPPED), kind = "sub" } }, nil
    DT.ShowPage("test")
end

Fail = function(why)
    Stop()
    Say(string.format(GetString(SI_FURYSDPSTOOLSET_TEST_FAILED), why))
    T.Alert(GetString(SI_FURYSDPSTOOLSET_TEST_FAILED_SHORT), "bad", 5000, why, true)
    lastResult, lastRec = { { text = why, kind = "bad" } }, nil
    DT.ShowPage("test")
end

-- The fight ended: judge it.
local function OnFightEnd(rec)
    if not run or not run.started then return end
    T = DT.Theme
    if rec.tgtMax < DUMMY_LOW or rec.tgtMax > DUMMY_HIGH then return Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_NOT_DUMMY)) end
    local killed = (rec.tgtDmg or 0) >= rec.tgtMax * KILL_SHARE
    if not killed then return Fail(GetString(SI_FURYSDPSTOOLSET_FAIL_NO_KILL)) end
    Stop()
    local tier, ok, n, need, lines = DT.Report.Level(rec, killed)
    local AIM = DT.Report.AIM
    lastRec = rec
    if tier == 0 then
        lastResult = { { text = GetString(SI_FURYSDPSTOOLSET_NOT_PASSED), kind = "bad" },
            { text = string.format(GetString(SI_FURYSDPSTOOLSET_NEED_BASIC), T.Num(zo_round(rec.dps)), T.Num(AIM.dps[1]), DT.Pct(rec.casting), DT.Pct(AIM.castingBasic)) } }
        Say(GetString(SI_FURYSDPSTOOLSET_NOT_PASSED))
        T.Alert(GetString(SI_FURYSDPSTOOLSET_NOT_PASSED), "warn", 5000, nil, true)
        DT.ShowPage("test")
        return
    end
    local sv = SV()
    -- Cards are shared by all characters, so the count follows the newest card too.
    sv.cardCount = math.max(sv.cardCount, sv.cards[1] and sv.cards[1].number or 0) + 1
    local card = { time = rec.time, tier = tier, dps = rec.dps, ms = rec.ms, ok = ok, lines = n, need = need,
        account = rec.account, character = rec.character, number = sv.cardCount, rec = rec, version = DT.version,
        build = rec.build }
    card.code = MakeCode(card)
    rec.code = card.code
    table.insert(sv.cards, 1, card)
    TrimCards(sv.cards)
    local text = string.format(GetString(SI_FURYSDPSTOOLSET_PASSED_TIER), TIERS[tier], T.Num(zo_round(rec.dps)))
    lastResult = { { text = text, kind = "good" } }
    Say(text)
    T.Alert(text, "good", 6000, nil, true)
    Q.ShowCard(1)
end
DT.Fight.OnEnd(OnFightEnd)

------------------------------------------------------------------------------
-- The card
------------------------------------------------------------------------------
local function DiscordText(card)
    local rec = card.rec
    local out = {
        string.format("**%s** · %s", GetString(SI_FURYSDPSTOOLSET_CARD_TITLE), TIERS[card.tier]),
        string.format("%s · %s · %s", card.account, card.character, DT.Theme.DateTime(card.time)),
        string.format("**%s** · %s · %s", string.format(GetString(SI_FURYSDPSTOOLSET_N_DPS), DT.Theme.Num(zo_round(card.dps))), DT.Clock(card.ms),
            rec.target or ""),
    }
    for _, line in ipairs(DT.Report.Lines(rec)) do
        out[#out + 1] = (line.ok and "+ " or "- ") .. line.text
    end
    out[#out + 1] = string.format(GetString(SI_FURYSDPSTOOLSET_DISCORD_VERIFY), card.code, card.account)
    return table.concat(out, "\n")
end

local function FillCard()
    local AIM = DT.Report.AIM
    local Num = DT.Theme.Num
    local cards = SV().cards
    shownCard = zo_clamp(shownCard, 1, math.max(#cards, 1))
    local card = cards[shownCard]
    local L = DT.Lines(cardWin)
    cardWin.prev:SetEnabled(shownCard < #cards)
    cardWin.next:SetEnabled(shownCard > 1)
    for _, button in ipairs(cardWin.needCard) do button:SetEnabled(card ~= nil) end
    cardWin.keep:SetText(GetString(card and card.kept and SI_FURYSDPSTOOLSET_FIGHT_UNKEEP or SI_FURYSDPSTOOLSET_FIGHT_KEEP))
    if not card then
        L.Add(GetString(SI_FURYSDPSTOOLSET_NO_CARDS), "sub")
        L.Done()
        return
    end
    local rec = card.rec
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LEVEL), TIERS[card.tier], card.number), "good")
    L.Add(string.format("%s · %s · %s", card.account, card.character, DT.Theme.DateTime(card.time)), "sub")
    if card.kept then L.Add(GetString(SI_FURYSDPSTOOLSET_CARD_KEPT), "sub") end
    if card.build then L.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), card.build), "sub") end
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS), Num(zo_round(card.dps)), DT.Clock(card.ms), rec.target or ""), "warn", 12)
    local function Mark(yes) return (yes and YES or NO) .. " " end
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_BASIC), Num(AIM.dps[1])), "title")
    L.Add(Mark(true) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[1])))
    L.Add(Mark(true) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_CASTING), DT.Pct(rec.casting), DT.Pct(AIM.castingBasic)))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_ADVANCED), Num(AIM.dps[2]), card.need, card.lines), "title")
    L.Add(Mark(card.dps >= AIM.dps[2]) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[2])))
    L.Add(Mark(card.ok >= card.need) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LINES), card.ok, card.lines))
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_EXPERT), Num(AIM.dps[3])), "title")
    L.Add(Mark(card.dps >= AIM.dps[3]) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_DPS_NEEDS), Num(zo_round(card.dps)), Num(AIM.dps[3])))
    L.Add(Mark(card.ok == card.lines) .. string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LINES), card.ok, card.lines))
    L.Add(GetString(SI_FURYSDPSTOOLSET_THE_LINES), "title")
    for _, line in ipairs(DT.Report.Lines(rec)) do L.Add(Mark(line.ok) .. line.text) end
    L.Add(string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_CODE), card.code), "sub", 16)
    L.Done()
end

function Q.ShowCard(index)
    T = DT.Theme
    if not cardWin then
        cardWin = DT.NewWindow(NAME .. "Card", 760, 760, GetString(SI_FURYSDPSTOOLSET_CARD_TITLE), 64)
        T.Paint(cardWin:GetNamedChild("Title"), T.GOLD)
        local function Card() return SV().cards[shownCard] end
        local function Button(suffix, text, tip, width, onClick, after)
            local button = T.Button(NAME .. "Card" .. suffix, cardWin, text, onClick, tip)
            button:SetDimensions(width, 30)
            if after then
                button:SetAnchor(LEFT, after, RIGHT, 8, 0)
            else
                button:SetAnchor(BOTTOMLEFT, cardWin, BOTTOMLEFT, 20, -18)
            end
            return button
        end
        local one = Button("One", GetString(SI_FURYSDPSTOOLSET_SHEET_1_SHORT), GetString(SI_FURYSDPSTOOLSET_SHEET_1_TIP), 90,
            function() if Card() then DT.Sheets.Show(Card().rec, 1) end end)
        local two = Button("Two", GetString(SI_FURYSDPSTOOLSET_SHEET_2_SHORT), GetString(SI_FURYSDPSTOOLSET_SHEET_2_TIP), 90,
            function() if Card() then DT.Sheets.Show(Card().rec, 2) end end, one)
        local copy = Button("Copy", GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_FURYSDPSTOOLSET_COPY_FOR_DISCORD_TIP), 170, function()
            if Card() then DT.ShowText(GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_FURYSDPSTOOLSET_COPY_HINT), DiscordText(Card()), true) end
        end, two)
        cardWin.prev = Button("Prev", GetString(SI_FURYSDPSTOOLSET_OLDER), GetString(SI_FURYSDPSTOOLSET_OLDER_CARD_TIP), 90,
            function() shownCard = shownCard + 1; FillCard() end, copy)
        cardWin.next = Button("Next", GetString(SI_FURYSDPSTOOLSET_NEWER), GetString(SI_FURYSDPSTOOLSET_NEWER_CARD_TIP), 90,
            function() shownCard = shownCard - 1; FillCard() end, cardWin.prev)
        -- Keep: this card stays however many newer ones come (up to 5 kept).
        cardWin.keep = Button("Keep", GetString(SI_FURYSDPSTOOLSET_FIGHT_KEEP), GetString(SI_FURYSDPSTOOLSET_CARD_KEEP_TIP), 130, function()
            local card = Card()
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
                    Say(string.format(GetString(SI_FURYSDPSTOOLSET_CARD_KEPT_FULL), KEEP_MARKED))
                    return
                end
                card.kept = true
            end
            FillCard()
        end, cardWin.next)
        cardWin.needCard = { one, two, copy, cardWin.keep }
    end
    shownCard = index or 1
    FillCard()
    DT.ShowWindow(cardWin)
end

function Q.ShowLastCard() Q.ShowCard(1) end

function Q.Verify(args)
    T = DT.Theme
    local code, account = string.match(args or "", "^%s*(%S+)%s+(@%S+)%s*$")
    if not code then
        Say(GetString(SI_FURYSDPSTOOLSET_VERIFY_HOW))
        return
    end
    DT.ShowText(GetString(SI_LIBFURY_W_VERIFY_A_CARD), GetString(SI_FURYSDPSTOOLSET_WHAT_THE_CODE_SAYS), Q.CheckText(code, account), false)
end

-- What one code says, as text. A code for all roles ("T:.../H:.../D:...") goes to LibFury,
-- which asks each role's toolset for its part.
function Q.CheckText(code, account)
    T = DT.Theme
    if LibFury.Roles.IsAllCode(code) then return LibFury.Roles.CheckAll(code, account) end
    local card, why = ReadCode(code, account)
    local text
    if not card then
        text = why == "mismatch" and string.format(GetString(SI_FURYSDPSTOOLSET_CODE_MISMATCH), account) or why
    else
        text = table.concat({
            string.format(GetString(SI_FURYSDPSTOOLSET_CODE_MATCHES), account),
            "",
            string.format(GetString(SI_FURYSDPSTOOLSET_CARD_LEVEL), TIERS[card.tier], card.number),
            string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_WHEN), T.DateTime(card.time)),
            string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_DPS), T.Num(card.dpsK * 1000)),
            string.format(GetString(SI_FURYSDPSTOOLSET_VERIFY_LINES), card.ok),
        }, "\n")
    end
    return text
end
