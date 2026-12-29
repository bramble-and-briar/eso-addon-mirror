-- Raffle, draw show: one winner at a time: countdown, the buyers' names spinning and slowing down, then
-- the winner. Next winner waits for your click.

local GT = FurysGuildToolset
local U = GT.Util
local T = GT.Theme
local Raffle = GT.Raffle
local Slot, HeldText = Raffle.Slot, Raffle.HeldText

local SHOW_NAME = "FurysGuildToolset_RaffleShow"
local SHOW_TICK_MS = 40
local SHOW_KEYS = { "Title", "Prize", "Tag", "Big", "Sub", "Marks", "Close", "Solid" }
local SHOW_BUTTONS = { "Full", "Start", "Done", "Next" }
local MARK_DONE = "|t%d:%d:EsoUI/Art/Buttons/checkbox_checked.dds|t"
local MARK_TODO = "|t%d:%d:EsoUI/Art/Buttons/checkbox_unchecked.dds|t"

local function ShowFont(size)
    return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", math.max(math.floor(size + 0.5), 12))
end

local function ShowSound(self, sound)
    if self.sv.showSound then PlaySound(sound) end
end

function Raffle:ShowParts()
    local win = FurysGuildToolset_RaffleShow
    if not win.furyParts then
        local parts = { win = win }
        for _, key in ipairs(SHOW_KEYS) do parts[key] = win:GetNamedChild(key) end
        win.furyParts = parts
    end
    return win.furyParts
end

-- Once, before the first show: the worn look (look "E"), skinned buttons, and the scene manager
-- (without it ShowTopLevel did nothing and the show ran unseen).
function Raffle:ShowSetup()
    if self.showReady then return end
    self.showReady = true
    local p = self:ShowParts()
    T.Window(p.win, { center = true, bar = 64, font = ShowFont(30) })
    p.lineL = p.win:GetNamedChild("ThemeLine")
    p.lineR = p.win:GetNamedChild("ThemeLine2")
    local r, g, b = T.PANEL:UnpackRGB()
    p.Solid:SetColor(r, g, b, 1)
    p.Solid:SetDrawLayer(DL_BACKGROUND)
    p.Solid:SetDrawLevel(0)
    -- The buttons were declared in the XML with no place of their own and didn't show in game. Made
    -- here with T.Button, the way every other Fury window makes its buttons, and anchored at once;
    -- ShowPlaceButtons lines them up.
    local win = p.win
    p.Full = T.Button("$(parent)Full", win, GetString(SI_FURYSGUILDTOOLSET_FULL_SCREEN), function() self:ToggleFullScreen() end,
        function() return self:FullTip() end)
    p.Start = T.Button("$(parent)Start", win, GetString(SI_FURYSGUILDTOOLSET_START), function() self:ShowStart() end,
        function() return self:StartTip() end, "main")
    p.Done = T.Button("$(parent)Done", win, GetString(SI_DIALOG_CLOSE), function() self:HideShow() end,
        GetString(SI_FURYSGUILDTOOLSET_CLOSES_THE_DRAW_SHOW_ESC_DOES))
    p.Next = T.Button("$(parent)Next", win, GetString(SI_FURYSGUILDTOOLSET_NEXT_WINNER), function() self:ShowNext() end,
        GetString(SI_FURYSGUILDTOOLSET_STARTS_THE_COUNTDOWN_FOR_THE_NEXT), "main")
    for _, key in ipairs(SHOW_BUTTONS) do
        p[key]:SetAnchor(BOTTOM, win, BOTTOM, 0, -22)
    end
    p.Done:SetHidden(true)
    p.Next:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(p.win, false)
end

-- Sizes and places, for the window and for full screen. Full screen is laid out for a
-- 1920 by 1080 screen and scaled to yours.
function Raffle:ShowLayout()
    local p = self:ShowParts()
    local win = p.win
    local full = self.sv.showFull
    local w, h, L
    win:ClearAnchors()
    if full then
        w, h = GuiRoot:GetDimensions()
        local k = math.min(w / 1920, h / 1080)
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 0, 0)
        win:SetMovable(false)
        L = { title = 64 * k, prize = 44 * k, tag = 30 * k, big = 170 * k, sub = 48 * k, marks = 40 * k, button = 28 * k,
              bw = 300 * k, bh = 56 * k, gap = 26 * k, side = 160 * k,
              titleY = 70 * k, lineY = 168 * k, prizeY = 196 * k, tagY = 320 * k, bigY = 505 * k, subY = 650 * k, marksY = 750 * k,
              buttonsY = -90 * k, closeX = -36 * k, closeY = 30 * k }
    else
        w, h = 760, 420
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -80)
        win:SetMovable(true)
        L = { title = 30, prize = 20, tag = 16, big = 64, sub = 24, marks = 18, button = 18,
              bw = 170, bh = 30, gap = 12, side = 30,
              titleY = 22, lineY = 64, prizeY = 76, tagY = 112, bigY = 188, subY = 244, marksY = 284,
              buttonsY = -22, closeX = -12, closeY = 18 }
    end
    win:SetDimensions(w, h)
    L.width = w - 2 * L.side
    self.showL = L
    p.Solid:SetHidden(not full)

    local function Line(label, size, y)
        label:SetFont(GT.Theme.Font(ShowFont(size)))
        label:ClearAnchors()
        label:SetAnchor(TOP, win, TOP, 0, y)
        label:SetWidth(L.width)
    end
    Line(p.Title, L.title, L.titleY)
    Line(p.Prize, L.prize, L.prizeY)
    p.Prize:SetMaxLineCount(2)
    Line(p.Tag, L.tag, L.tagY)
    Line(p.Sub, L.sub, L.subY)
    Line(p.Marks, L.marks, L.marksY)
    -- The name has no set width, so it can be measured and stepped down until it fits.
    p.Big:ClearAnchors()
    p.Big:SetAnchor(CENTER, win, TOP, 0, L.bigY)

    if p.lineL then
        p.lineL:ClearAnchors()
        p.lineL:SetAnchor(TOPLEFT, win, TOPLEFT, L.side, L.lineY)
        p.lineL:SetAnchor(BOTTOMRIGHT, win, TOP, 0, L.lineY + (full and 3 or 2))
        p.lineR:ClearAnchors()
        p.lineR:SetAnchor(TOPLEFT, win, TOP, 0, L.lineY)
        p.lineR:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -L.side, L.lineY + (full and 3 or 2))
    end
    p.Close:ClearAnchors()
    p.Close:SetAnchor(TOPRIGHT, win, TOPRIGHT, L.closeX, L.closeY)

    p.Full:SetText(full and (GetString(SI_FURYSGUILDTOOLSET_RESTORE_WINDOW)) or GetString(SI_FURYSGUILDTOOLSET_FULL_SCREEN))
    for _, key in ipairs(SHOW_BUTTONS) do
        p[key]:SetDimensions(L.bw, L.bh)
        -- Start and Next winner are light buttons, so their text has no shadow (Theme).
        p[key]:SetFont(GT.Theme.Font(T.ButtonFont(L.button, key == "Start" or key == "Next")))
    end
    self:ShowPlaceButtons()
    -- The name again, at the new size.
    if self.showBigText then self:ShowSetBig(self.showBigText) end
end

-- The buttons that show sit in one row, centered at the bottom.
function Raffle:ShowPlaceButtons()
    local p, L = self:ShowParts(), self.showL
    -- Which buttons show is kept in p.wanted, not read back with IsHidden(): the layout runs before
    -- the window opens, and while the window is hidden the game answered "hidden" for every button, so
    -- none were placed (none showed, two sat on one spot).
    local wanted = p.wanted or { Full = true, Start = true }
    local shown = {}
    for _, key in ipairs(SHOW_BUTTONS) do
        if wanted[key] then shown[#shown + 1] = p[key] end
    end
    local x = -(#shown * L.bw + (#shown - 1) * L.gap) / 2
    for _, button in ipairs(shown) do
        button:ClearAnchors()
        button:SetAnchor(BOTTOMLEFT, p.win, BOTTOM, x, L.buttonsY)
        x = x + L.bw + L.gap
    end
end

function Raffle:ShowButtons(start, done, nextOne)
    local p = self:ShowParts()
    p.wanted = { Full = true, Start = start, Done = done, Next = nextOne }
    p.Start:SetHidden(not start)
    p.Done:SetHidden(not done)
    p.Next:SetHidden(not nextOne)
    self:ShowPlaceButtons()
end

-- The big line (countdown, spinning names, the winner): steps down in size until it fits.
function Raffle:ShowSetBig(text)
    local p, L = self:ShowParts(), self.showL
    self.showBigText = text
    p.Big:SetText(GT.Theme.Scrub(text))   -- Stealth mode (LibFury)
    local size = L.big
    p.Big:SetFont(GT.Theme.Font(ShowFont(size)))
    while p.Big:GetTextWidth() > L.width and size > 16 do
        size = size * 0.88
        p.Big:SetFont(GT.Theme.Font(ShowFont(size)))
    end
end

-- Under the ticket line: a ticked box for each winner shown, an empty one for each still to come
-- (shapes, not colors).
function Raffle:ShowMarks()
    local st = self.showState
    local p, L = self:ShowParts(), self.showL
    local count = st.list and #st.list or st.count
    if count < 2 then p.Marks:SetText(""); return end
    local size = math.floor(L.marks + 0.5)
    local marks = {}
    for i = 1, count do
        marks[i] = string.format(i <= (st.revealed or 0) and MARK_DONE or MARK_TODO, size, size)
    end
    p.Marks:SetText(table.concat(marks, "   "))
end

function Raffle:ShowTag(text)
    self:ShowParts().Tag:SetText(text)
end

-- opts.start(): run by Start. Returns the results to reveal (a list, maybe empty) and the ticket
--   total, or nil to stay waiting (it printed why).
-- opts.count: how many winners to expect (for the marks while waiting).
function Raffle:OpenShow(r, opts)
    if self.showState then self:HideShow() end
    local names = {}
    for _, b in ipairs(self:GetTally(r).list) do
        if b.tickets > 0 then names[#names + 1] = b.who end
    end
    self.showState = { r = r, opts = opts, i = 0, names = names, count = opts.count or 1, phase = "ready",
        total = opts.total or (r.draw and r.draw.total) or self:GetTally(r).total }
    self:ShowSetup()
    local p = self:ShowParts()
    p.Title:SetText(opts.rehearsal and (GetString(SI_FURYSGUILDTOOLSET_REHEARSAL) .. self:Name(r)) or self:Name(r))
    self:ShowLayout()
    self:ShowReady()
    GT.Report:Hide()
    U.ShowOnTop(p.win)
    if p.win:IsHidden() then
        self.showState = nil
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_DRAW_SHOW_WINDOW_COULDN_T))
        self:Show(r)
    end
end

-- Waiting for Start: nothing drawn yet.
function Raffle:ShowReady()
    local st = self.showState
    local p = self:ShowParts()
    p.Prize:SetText(st.opts.waiting or "")
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_READY))
    p.Big:SetColor(T.TEXT:UnpackRGBA())
    self:ShowSetBig(GetString(SI_FURYSGUILDTOOLSET_GOOD_LUCK))
    p.Sub:SetText(st.total > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW), LibFury.Num(st.total))
        or GetString(SI_FURYSGUILDTOOLSET_PRACTICE_RUN_WITH_SAMPLE_NAMES))
    self:ShowMarks()
    self:ShowButtons(true, false, false)
end

function Raffle:ShowStart()
    local st = self.showState
    if not st or st.phase ~= "ready" then return end
    local list, total = st.opts.start()
    if not list then return end
    st.list, st.started = list, true
    if total then st.total = total end
    if #st.names == 0 then
        for _, res in ipairs(list) do st.names[#st.names + 1] = res.who end
    end
    if #list == 0 then self:HideShow(); return end
    self:ShowNext()
end

function Raffle:ToggleFullScreen()
    self.sv.showFull = not self.sv.showFull
    if self.showState then self:ShowLayout() end
end

function Raffle:FullTip()
    if self.sv.showFull then
        return GetString(SI_FURYSGUILDTOOLSET_BACK_TO_THE_DRAW_SHOW_WINDOW)
    end
    return GetString(SI_FURYSGUILDTOOLSET_FILLS_THE_WHOLE_SCREEN_WITH_THE)
end

function Raffle:StartTip()
    local st = self.showState
    if st and st.opts.rehearsal then
        return GetString(SI_FURYSGUILDTOOLSET_PICKS_PRETEND_WINNERS_AND_STARTS_THE)
    end
    if st and st.opts.replay then
        return GetString(SI_FURYSGUILDTOOLSET_PLAYS_THE_SHOW_AGAIN_WITH_THE)
    end
    return GetString(SI_FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_AND_STARTS)
end

function Raffle:CloseTip()
    local st = self.showState
    if st and not st.started then
        return GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC_NOTHING_HAS_BEEN_DRAWN)
    end
    return GetString(SI_FURYSGUILDTOOLSET_CLOSE_ESC_WINNERS_NOT_SHOWN_YET)
end

-- A practice run of the draw show, to try it before going live. At Start, pretend winners are picked
-- from the tickets sold so far (sample names when there are none yet). Nothing is drawn, saved,
-- printed as a result, posted or mailed, and the real draw is not affected.
function Raffle:RehearseShow(r)
    local wanted = math.max(r.winners or 1, 1)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_CLICK_START_FOR))
    self:OpenShow(r, { rehearsal = true, count = wanted, waiting = self:WaitingText(r, wanted),
        start = function()
            local tally = self:GetTally(r)
            local results, total = {}, tally.total
            if total > 0 then
                for _ = 1, wanted do
                    if not self:DrawOne(r, tally, results) then break end
                end
            end
            if #results == 0 then
                total = 100
                local sample = { "@Sample.Winner", "@Practice.Run", "@Test.Buyer", "@Rehearsal.Name" }
                for i = 1, wanted do
                    local ticket = math.random(total)
                    results[i] = { n = i, slot = i, ticket = ticket, who = sample[(i - 1) % #sample + 1], from = ticket, to = ticket,
                        tickets = 1 }
                end
            end
            return results, total
        end,
        after = function()
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_REHEARSAL_OVER_NOTHING_WAS))
            self:Show(r)
        end })
end

function Raffle:ReplayShow(r)
    local list = {}
    for _, res in ipairs(r.draw and r.draw.results or {}) do
        if not res.void then list[#list + 1] = res end
    end
    if #list == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_THIS_RAFFLE_HAS_NO_WINNERS_TO)); return end
    table.sort(list, function(a, b) return Slot(a) < Slot(b) end)
    self:OpenShow(r, { replay = true, count = #list, waiting = self:WaitingText(r, #list),
        start = function() return list end })
end

-- The prize line while waiting: "3 winners: prize; prize; prize" or "The prize: X".
function Raffle:WaitingText(r, count)
    local prizes = self:Prizes(r)
    local text = #prizes > 0 and table.concat(prizes, ", ") or ""
    if count > 1 then
        return text ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_2), count, text)
            or string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_3), count)
    end
    return text ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_THE_PRIZE_TEXT), text) or ""
end

function Raffle:ShowNext()
    local st = self.showState
    if not st or not st.list then return end
    st.i = st.i + 1
    local res = st.list[st.i]
    if not res then self:HideShow(); return end
    local p = self:ShowParts()
    self:ShowButtons(false, false, false)
    local prize = self:PrizeFor(st.r, Slot(res))
    local count = #st.list > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_WINNER_OF), st.i, #st.list)
        or GetString(SI_FURYSGUILDTOOLSET_THE_WINNER)
    if res.replaces then count = GetString(SI_FURYSGUILDTOOLSET_REPLACEMENT_WINNER) end
    p.Prize:SetText(prize and prize ~= "" and (count .. ": " .. prize) or count)
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_COUNTDOWN))
    p.Big:SetColor(T.VIOLET:UnpackRGBA())
    self:ShowSetBig("")
    p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW), LibFury.Num(st.total)))
    self:ShowMarks()
    st.res = res
    st.phase = "count"
    st.start = GetGameTimeMilliseconds()
    st.shown = nil
    EVENT_MANAGER:RegisterForUpdate(SHOW_NAME, SHOW_TICK_MS, function() self:ShowTick() end)
    self:ShowTick()
end

function Raffle:ShowTick()
    local st = self.showState
    if not st then self:StopShowTimer(); return end
    local p = self:ShowParts()
    local now = GetGameTimeMilliseconds()
    if st.phase == "count" then
        local left = self.sv.showCountdown - math.floor((now - st.start) / 1000)
        if left > 0 then
            if st.shown ~= left then
                st.shown = left
                p.Big:SetColor(T.VIOLET:UnpackRGBA())
                self:ShowSetBig(tostring(left))
                ShowSound(self, SOUNDS.DEFAULT_CLICK)
            end
            return
        end
        st.phase, st.spinStart, st.nextFlip = "spin", now, now
        self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_DRAWING))
        p.Big:SetColor(T.TEXT:UnpackRGBA())
    end
    if st.phase == "spin" then
        local spinMs = self.sv.showSpin * 1000
        local done = (now - st.spinStart) / spinMs
        if done >= 1 then
            self:Reveal()
            return
        end
        if now >= st.nextFlip then
            self:ShowSetBig(st.names[math.random(#st.names)])
            p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_2), math.random(math.max(st.total, 1))))
            ShowSound(self, SOUNDS.DEFAULT_CLICK)
            -- Starts fast and slows down toward the end.
            st.nextFlip = now + 60 + math.floor(done * done * 450)
        end
    end
end

function Raffle:Reveal()
    local st = self.showState
    self:StopShowTimer()
    local res = st.res
    st.phase = "shown"
    st.revealed = st.i
    local p = self:ShowParts()
    self:ShowTag(GetString(SI_FURYSGUILDTOOLSET_WINNER_2))
    p.Big:SetColor(T.GOLD:UnpackRGBA())
    self:ShowSetBig(res.who)
    p.Sub:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_TICKET_OF_HELD_TICKETS), res.ticket, LibFury.Num(st.total), HeldText(res)))
    self:ShowMarks()
    ShowSound(self, SOUNDS.LEVEL_UP)
    if st.opts.print then self:PrintResult(st.r, res) end
    self:ShowButtons(false, true, st.i < #st.list)
end

function Raffle:StopShowTimer()
    EVENT_MANAGER:UnregisterForUpdate(SHOW_NAME)
end

function Raffle:HideShow()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_RaffleShow)
    self:ShowClosed()   -- the window's OnHide calls it too; it only runs once
end

-- The window closed (button, X or Esc). Before Start nothing was drawn. After Start, winners
-- not revealed yet go to chat, so nothing is lost.
function Raffle:ShowClosed()
    self:StopShowTimer()
    local st = self.showState
    if not st then return end
    self.showState = nil
    self.showBigText = nil
    if not st.started then
        if not st.opts.replay then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_SHOW_CLOSED_BEFORE_START_NOTHING))
        end
        self:Show(st.r)
        return
    end
    if st.opts.print then
        for i = (st.revealed or 0) + 1, #st.list do self:PrintResult(st.r, st.list[i]) end
    end
    if st.opts.after then st.opts.after() else self:Show(st.r) end
end
