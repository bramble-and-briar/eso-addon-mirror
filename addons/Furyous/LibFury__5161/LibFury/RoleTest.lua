-- The Qualification tests of the role toolsets. Tank, Healer and DPS Toolset share what is here: the
-- running test, its small box, the cards and their codes. A toolset keeps its own rules and what its
-- card shows. The fields of `o` are listed in docs/CODE-NOTES.md on GitHub.

local L = LibFury
local Roles, RoleBox = L.Roles, L.RoleBox

local TIERS = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }
local KEEP_NEWEST = 10     -- cards that stay by themselves
local KEEP_MARKED = 5      -- cards you keep; newer ones never push them out
local TICK = 500           -- ms between looks while a test runs, unless the toolset looks more often

local RoleTest = { TIERS = TIERS, KEEP_NEWEST = KEEP_NEWEST, KEEP_MARKED = KEEP_MARKED }
L.RoleTest = RoleTest

function RoleTest.Mark(ok)
    return ok and "|t18:18:/esoui/art/cadwell/check.dds|t " or "|t18:18:/esoui/art/buttons/decline_up.dds|t "
end
local Mark = RoleTest.Mark

-- The checks before Start: ok(), the texts for yes and no, why the test fails when it turns false, and fix() for
-- one that Start can put right itself.
function RoleTest.House(no)
    return { ok = function() return GetCurrentZoneHouseId() ~= 0 end,
        yes = SI_LIBFURY_TEST_IN_HOUSE, no = no, fail = SI_LIBFURY_TEST_LEFT_HOUSE }
end

RoleTest.ALONE = { ok = function() return not IsUnitGrouped("player") and not HasActiveCompanion() end,
    yes = SI_LIBFURY_TEST_ALONE, no = SI_LIBFURY_TEST_NOT_ALONE, fail = SI_LIBFURY_TEST_JOINED }

RoleTest.LOG = { ok = function() return IsEncounterLogEnabled() end, fix = function() SetEncounterLogEnabled(true) end,
    yes = SI_LIBFURY_TEST_LOG_ON, no = SI_LIBFURY_TEST_LOG_OFF, fail = SI_LIBFURY_TEST_LOG_WENT_OFF }

-- The box while a test runs: one line and a Stop button. It follows the HUD scenes (not over the map,
-- inventory or settings); box.inner is what shows while a test runs.
local function AddBox(Q, A, o)
    local box

    local function Build()
        local T, name = A.Theme, o.name .. "Hud"
        box = WINDOW_MANAGER:CreateTopLevelWindow(name)
        box:SetDimensions(270, 84)
        box:SetClampedToScreen(true)
        local pos = A.SV()[o.boxPos]
        if pos then
            box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
        else
            box:SetAnchor(TOP, GuiRoot, TOP, 0, 90)
        end
        box:SetHandler("OnMoveStop", function(self)
            A.SV()[o.boxPos] = { x = self:GetLeft(), y = self:GetTop() }
        end)
        local inner = WINDOW_MANAGER:CreateControl(name .. "Inner", box, CT_CONTROL)
        inner:SetAnchorFill(box)
        inner:SetHidden(true)
        T.SoftBack(inner)
        box.inner = inner
        box.label = RoleBox.Label(T, name .. "Text", inner, 18, T.VIOLET, TEXT_ALIGN_CENTER)
        box.label:SetDimensions(254, 24)
        box.label:SetAnchor(TOP, inner, TOP, 0, 8)
        local stop = T.Button(name .. "Stop", inner, GetString(SI_LIBFURY_W_STOP_THE_TEST), function() Q.Cancel() end,
            GetString(SI_LIBFURY_TEST_STOP_TIP), "danger")
        stop:SetDimensions(170, 30)
        stop:SetAnchor(BOTTOM, inner, BOTTOM, 0, -10)
        local fragment = ZO_HUDFadeSceneFragment:New(box)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end

    local function SetOn(on)
        box.inner:SetHidden(not on)
        box:SetMouseEnabled(on)
        box:SetMovable(on)
    end

    function Q.ShowBox(text)
        if not box then Build() end
        box.label:SetText(text)
        if box.inner:IsHidden() then SetOn(true) end
    end

    function Q.HideBox()
        if box then SetOn(false) end
    end
end

local tests = {}             -- the test of every role toolset that is installed

-- The saved cards, newest first, and their codes.
local function AddCards(Q, A, o)
    local Code = Roles.Code(o.key)

    function Q.Cards() return A.SV()[o.cards] or {} end

    function Q.KeptCount()
        local n = 0
        for _, card in ipairs(Q.Cards()) do
            if card[o.kept] then n = n + 1 end
        end
        return n
    end

    function Q.TrimCards(cards) Roles.TrimCards(cards, o.kept, KEEP_NEWEST) end

    -- Keeps the card, or lets it go again. false: there is no room for one more.
    function Q.ToggleKept(card)
        if card[o.kept] then
            card[o.kept] = nil
        elseif Q.KeptCount() < KEEP_MARKED then
            card[o.kept] = true
        else
            return false
        end
        return true
    end

    -- Several toolsets' characters share the cards, so the count follows the newest card too.
    function Q.AddCard(card)
        local sv, cards = A.SV(), Q.Cards()
        card.number = math.max(sv[o.count] or 0, cards[1] and cards[1].number or 0) + 1
        local packed = Code.Minutes(card.time)
        for i, value in ipairs({ o.pack(card) }) do
            packed = packed * o.sizes[i] + math.min(value, o.sizes[i] - 1)
        end
        card.code = Code.Make(packed, card.number, card.account)
        table.insert(cards, 1, card)
        sv[o.count], sv[o.cards] = card.number, cards
        Q.TrimCards(cards)
    end

    -- What a code says: { packed values }, time and card number, or nil and why not.
    local function Read(code, account)
        local packed, number = Code.Read(code, account)
        if number == "length" then return nil, GetString(SI_LIBFURY_CODE_LENGTH) end
        if number == "letter" then return nil, GetString(SI_LIBFURY_CODE_LETTER) end
        packed = packed or 0   -- a wrong code: level 0, which no card has
        local values = {}
        for i = #o.sizes, 1, -1 do
            values[i] = packed % o.sizes[i]
            packed = (packed - values[i]) / o.sizes[i]
        end
        if not TIERS[values[2]] then
            return nil, string.format(GetString(SI_LIBFURY_CODE_MISMATCH), account)
        end
        return values, Code.Time(packed), number
    end

    -- What a code of this toolset says, or nil and why it is none.
    function Q.Says(code, account)
        local values, time, number = Read(code, account)
        if not values then return nil, time end
        return table.concat({
            string.format(GetString(SI_LIBFURY_CODE_MATCHES), account),
            "",
            string.format(GetString(SI_LIBFURY_CARD_LEVEL), TIERS[values[2]], number),
            string.format(GetString(SI_LIBFURY_CODE_WHEN), A.Theme.DateTime(time)),
            o.says(unpack(values)),
        }, "\n")
    end
    tests[#tests + 1] = Q

    -- A code for all roles ("T:.../H:.../D:...") asks each role's toolset for its part. A code of one role
    -- fits only that role's test, so any of the toolsets can check it.
    function Q.CheckText(code, account)
        if Roles.IsAllCode(code) then return Roles.CheckAll(code, account) end
        local text, why = Q.Says(code, account)
        for _, test in ipairs(tests) do text = text or test.Says(code, account) end
        return text or why
    end

    local show
    function Q.ShowText(...)
        show = show or RoleBox.TextWindow(A.Theme, o.name .. "Text")
        show(...)
    end

    function Q.Verify(args)
        local code, account = string.match(args or "", "^%s*(%S+)%s+(@%S+)%s*$")
        if not code then
            A.Msg(string.format(GetString(SI_LIBFURY_CODE_HOW), o.command .. " verify"))
            return
        end
        Q.ShowText(GetString(SI_LIBFURY_W_VERIFY_A_CARD), GetString(SI_LIBFURY_CODE_SAYS), Q.CheckText(code, account), false)
    end

    function Q.AddLevel(lines, card)
        lines.Add(string.format(GetString(SI_LIBFURY_CARD_LEVEL), TIERS[card.tier], card.number), "good")
    end
end

-- My cards: the ones you keep, then your newest. Click one to open it.
local function AddList(Q, A, o)
    local win

    function Q.FillList()
        if not win or win:IsHidden() then return end
        local lines = A.Lines(win)
        local groups = { kept = {}, newest = {} }
        for index, card in ipairs(Q.Cards()) do
            table.insert(card[o.kept] and groups.kept or groups.newest, { index, card })
        end
        local function Group(title, list)
            if #list == 0 then return end
            lines.Add(title, "title")
            for _, entry in ipairs(list) do
                local index, card = entry[1], entry[2]
                lines.Row(string.format(GetString(SI_LIBFURY_CARD_LEVEL), TIERS[card.tier], card.number),
                    { false, false, A.Theme.DateTime(card.time) }, GetString(SI_LIBFURY_CARD_OPENS), function()
                        SCENE_MANAGER:HideTopLevel(win)
                        Q.ShowCard(index)
                    end)
                lines.Add(o.result(card), "sub", 0)
            end
        end
        lines.Add(string.format(GetString(SI_LIBFURY_CARDS_HINT), KEEP_MARKED, KEEP_NEWEST), "sub", 0)
        Group(string.format(GetString(SI_LIBFURY_CARDS_KEPT_OF), #groups.kept, KEEP_MARKED), groups.kept)
        Group(GetString(SI_LIBFURY_CARDS_NEWEST), groups.newest)
        if #Q.Cards() == 0 then lines.Add(GetString(o.texts.noCards), "warn", 16) end
        lines.Done()
    end

    -- The list, or the card you opened from it.
    function Q.OpenWindow()
        local card = Q.CardWindow()
        return card and not card:IsHidden() and card or win
    end

    function Q.ShowList()
        if not win then
            win = A.NewWindow(o.name .. "List", 700, 620, GetString(SI_LIBFURY_MY_CARDS), 20)
            A.Theme.KeepSize(win, { sides = "height" })
        end
        A.ShowWindow(win)
        Q.FillList()
    end
end

-- The Test tab: what a test that ended early had counted.
local function AddSoFar(lines, soFar)
    lines.Add(string.format(GetString(SI_LIBFURY_TEST_SO_FAR), L.Clock(soFar.ms)), "title")
    if soFar.tier == 0 then
        lines.Add(GetString(SI_LIBFURY_TEST_SO_FAR_NONE), "warn")
    elseif soFar.tier then
        lines.Add(string.format(GetString(SI_LIBFURY_TEST_SO_FAR_LEVEL), TIERS[soFar.tier]), "good")
    end
    lines.Add(GetString(SI_LIBFURY_TEST_SO_FAR_NO_CARD), "sub")
    if soFar.Draw then soFar.Draw(lines) end
    if soFar.effects and #soFar.effects > 0 then
        lines.Add(GetString(SI_LIBFURY_KEPT_UP), "title")
        for _, e in ipairs(soFar.effects) do
            local kind = e.pct >= 0.8 and "good" or e.pct < 0.5 and "sub" or nil
            lines.Row(e.name, { false, false, { zo_round(e.pct * 100) .. "%", kind } })
        end
    end
end

-- How a test ended, and the parts of the Test tab that every toolset has.
local function AddResults(Q, A, o, P)
    -- What the test counted before it ended early. o.soFar(run) gives { ms, tier, effects, Draw(lines), rec }, or nil
    -- when the clock never started. Read before Q.Stop(), which lets go of the fight.
    local function SoFar()
        local run = Q.Run()
        return run and o.soFar and o.soFar(run) or nil
    end

    -- The Test tab when a test ended early: why, and the results up to then.
    local function EndEarly(text, kind)
        local soFar = SoFar()
        Q.Stop()
        P.last = { { text = text, kind = kind }, soFar = soFar, rec = soFar and soFar.rec }
    end

    function Q.Cancel()
        if not Q.Run() then return end
        local text = GetString(o.texts.stopped)
        EndEarly(text, "sub")
        A.Msg(text)
        Q.ShowTest()
    end

    function Q.Fail(why)
        EndEarly(why, "bad")
        A.Msg(string.format(GetString(o.texts.failed), why))
        A.Theme.Alert(GetString(o.texts.failedShort), "bad", 5000, why, true)
        Q.ShowTest()
    end

    -- Done, but below Basic: `lines` say what was missing, rec is the fight.
    function Q.NotPassed(lines, rec)
        local text = GetString(o.texts.notPassed)
        A.Msg(text)
        A.Theme.Alert(text, "warn", 5000, nil, true)
        table.insert(lines, 1, { text = text, kind = "bad" })
        lines.rec = rec
        P.last = lines
        Q.ShowTest()
    end

    function Q.Passed(card, text)
        Q.AddCard(card)
        A.Msg(text)
        A.Theme.Alert(text, "good", 6000, nil, true)
        P.last = { { text = text, kind = "good" }, rec = card.rec }
        Q.ShowCard(1)
    end

    function Q.AddChecks(lines)
        lines.Add(GetString(SI_LIBFURY_W_BEFORE_YOU_START), "title")
        for _, check in ipairs(o.checks) do
            local ok = check.ok()
            lines.Add(Mark(ok or check.fix ~= nil) .. GetString(ok and check.yes or check.no))
        end
    end

    -- A worn set that helps your group but never you: when it counts.
    function Q.AddSetsForOthers(lines)
        for _, set in ipairs(LibFury.Roles.Skills.SetsForOthers()) do
            lines.Add(string.format(GetString(SI_LIBFURY_TEST_SET_FOR_OTHERS), set.name, set.above), "sub")
        end
    end

    -- The last result, then, with another role toolset installed, the newest card of every role.
    -- more(lines, rec) adds what the toolset has to say about the fight.
    function Q.AddResult(lines, more)
        if P.last then
            lines.Add(GetString(SI_LIBFURY_TEST_LAST_RESULT), "title")
            for _, line in ipairs(P.last) do lines.Add(line.text, line.kind) end
            if P.last.soFar then AddSoFar(lines, P.last.soFar) end
            if more and P.last.rec then more(lines, P.last.rec) end
        end
        local all = Roles.CardLines(A.Theme, o.command .. " verify")
        if not all then return end
        lines.Add(all.title, "title")
        for _, text in ipairs(all.lines) do lines.Add(text) end
    end
end

-- Start, stop and the end of a test, and the parts of the Test tab that every toolset has.
local function AddRun(Q, A, o)
    local P = {}
    local run

    function Q.Run() return run end
    function Q.Running() return run ~= nil end
    function Q.LastRecord() return P.last and P.last.rec end
    -- The result: once you are out of combat, because an open window takes the mouse.
    function Q.ShowTest()
        if not IsUnitInCombat("player") then return A.ShowPage("test") end
        local name = o.name .. "Result"
        L.Fight.On(name, "combat", function(inCombat)
            if inCombat then return end
            L.Fight.Off(name, "combat")
            if not run then A.ShowPage("test") end
        end)
    end

    local function Unmet(fixable)
        for _, check in ipairs(o.checks) do
            if not check.ok() and not (fixable and check.fix) then return check end
        end
    end

    function Q.CanStart() return run == nil and Unmet(true) == nil end

    local function Tick()
        local check = Unmet()
        if check then return Q.Fail(GetString(check.fail)) end
        o.tick(run)
    end

    local function OnDeath(tag, isDead)
        if tag == "player" and isDead then
            Q.Fail(string.format(GetString(SI_LIBFURY_TEST_DIED_AT), L.Clock(o.elapsed(run))))
        end
    end

    local Loop = L.Fight.Every(o.every or TICK, Tick)

    function Q.Start()
        if not Q.CanStart() then return A.RefreshPage("test") end
        -- a fight stays open a few seconds after combat ends: wait for it to close
        if IsUnitInCombat("player") or L.Fight.InFight() then
            return A.Msg(GetString(SI_LIBFURY_TEST_LEAVE_COMBAT))
        end
        for _, check in ipairs(o.checks) do
            if not check.ok() then check.fix() end
        end
        run = { armedAt = GetFrameTimeMilliseconds() }
        L.Fight.KeepWhole(true)
        A.Fight.Refresh()
        Loop(true)
        L.Fight.On(o.name, "death", OnDeath)
        A.Msg(GetString(o.texts.started))
        Q.ShowBox(GetString(o.texts.waiting))
        A.HidePage()
    end

    function Q.Stop()
        if not run then return end
        run = nil
        L.Fight.KeepWhole(false)
        Loop(false)
        L.Fight.Off(o.name, "death")
        Q.HideBox()
        A.Fight.Refresh()
    end

    AddResults(Q, A, o, P)
end

-- The card window: the toolset's own buttons, then Copy for Discord, Older, Newer and Keep.
local function AddCardWindow(Q, A, o)
    local win
    local at = 1               -- the card on screen, 1 = the newest
    local previous             -- while building: the button before this one

    local function Card() return Q.Cards()[at] end

    function Q.FillCard()
        local count = #Q.Cards()
        at = zo_clamp(at, 1, math.max(count, 1))
        local card = Card()
        win.older:SetEnabled(at < count)
        win.newer:SetEnabled(at > 1)
        for _, button in ipairs(win.needCard) do button:SetEnabled(card ~= nil) end
        win.keep:SetText(GetString(card and card[o.kept] and SI_LIBFURY_CARD_UNKEEP or SI_LIBFURY_CARD_KEEP))
        local lines = RoleBox.Lines(A.Theme, win)
        if card then o.fill(lines, card, win) else lines.Add(GetString(o.texts.noCards), "sub") end
        lines.Done()
    end

    function Q.CopyCard(card)
        local out = {
            string.format("**%s** · %s", GetString(o.texts.title), TIERS[card.tier]),
            string.format("%s · %s · %s", card.account, card.character, A.Theme.DateTime(card.time)),
        }
        o.discord(out, card)
        out[#out + 1] = string.format(GetString(SI_LIBFURY_CARD_VERIFY), o.command .. " verify", card.code, card.account)
        Q.ShowText(GetString(SI_LIBFURY_W_COPY_FOR_DISCORD), GetString(SI_LIBFURY_CARD_COPY_HINT), table.concat(out, "\n"), true)
    end

    local function KeepCard()
        if not Q.ToggleKept(Card()) then
            A.Msg(string.format(GetString(SI_LIBFURY_CARD_KEPT_FULL), KEEP_MARKED))
            return
        end
        Q.TrimCards(Q.Cards())
        Q.FillCard()
        Q.FillList()
    end

    local function Turn(by)
        return function()
            at = at + by
            Q.FillCard()
        end
    end

    local function Button(key, text, width, tip, onClick)
        local button = A.Theme.Button(o.name .. "Card" .. key, win, GetString(text), onClick, GetString(tip))
        button:SetDimensions(width, 30)
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, 8, 0)
        else
            button:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -18)
        end
        previous = button
        return button
    end

    local function Build()
        local T = A.Theme
        win = RoleBox.Window(T, o.name .. "Card", o.width, 760, GetString(o.texts.title), 64)
        T.Paint(win:GetNamedChild("Title"), T.GOLD)
        T.KeepSize(win, { sides = "height" })
        win.needCard = {}
        if o.drawn then   -- this window is page 2 of the drawn card (RoleCard.lua)
            Button("PageOne", SI_LIBFURY_CARD_PAGE_1, 90, SI_LIBFURY_CARD_PAGE_1_TIP, function() Q.ShowCard(at) end)
        end
        for _, own in ipairs(o.buttons) do
            local button = Button(own.key, own.text, own.width, own.tip, function() own.click(Card()) end)
            win.needCard[#win.needCard + 1] = button
            win[own.key] = button
        end
        local copy = Button("Copy", SI_LIBFURY_W_COPY_FOR_DISCORD, 170, SI_LIBFURY_CARD_COPY_TIP, function() Q.CopyCard(Card()) end)
        win.older = Button("Prev", SI_LIBFURY_CARD_OLDER, 90, SI_LIBFURY_CARD_OLDER_TIP, Turn(1))
        win.newer = Button("Next", SI_LIBFURY_CARD_NEWER, 90, SI_LIBFURY_CARD_NEWER_TIP, Turn(-1))
        win.keep = Button("Keep", SI_LIBFURY_CARD_KEEP, 130, SI_LIBFURY_CARD_KEEP_TIP, KeepCard)
        table.insert(win.needCard, copy)
        table.insert(win.needCard, win.keep)
    end

    function Q.ShowCard(index)
        if not win then Build() end
        at = index or 1
        Q.FillCard()
        RoleBox.Show(A.Theme, win)
    end

    function Q.ShowLastCard() Q.ShowCard(1) end
    function Q.CardWindow() return win end

    -- The first lines of a card.
    function Q.AddHead(lines, card)
        Q.AddLevel(lines, card)
        lines.Add(string.format("%s · %s · %s", card.account, card.character, A.Theme.DateTime(card.time)), "sub")
        if card[o.kept] then lines.Add(GetString(SI_LIBFURY_CARD_KEPT), "sub") end
        if card.build then lines.Add(string.format(GetString(SI_LIBFURY_ARMORY_BUILD), card.build), "sub") end
    end

    function Q.AddCode(lines, card)
        lines.Add(string.format(GetString(SI_LIBFURY_CARD_CODE), card.code), "sub", 16)
    end
end

-- A is the toolset's own table: A.Theme, A.SV() and A.Msg(text), and with o.tick also A.Fight.Refresh(),
-- A.ShowPage(tab), A.HidePage() and A.RefreshPage(tab).
function RoleTest.New(A, o)
    local Q = {}
    AddBox(Q, A, o)
    AddCards(Q, A, o)
    AddList(Q, A, o)
    if o.tick then
        AddRun(Q, A, o)
    end
    if o.fill then AddCardWindow(Q, A, o) end
    if o.drawn then RoleTest.AddDrawn(Q, A, o) end
    return Q
end
