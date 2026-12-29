-- Raffle, the Raffle tab: its lines, menus, buttons and export, and the Unassigned view.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle
local Slot, NiceDate, Clock, IsMe = Raffle.Slot, Raffle.NiceDate, Raffle.Clock, Raffle.IsMe
local TicketsWord, Keyword = Raffle.TicketsWord, Raffle.Keyword

local STATUS_TEXT = {
    setup = GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED_SET_IT_UP_WITH),
    scheduled = GetString(SI_FURYSGUILDTOOLSET_SALES_START_IN),
    selling = GetString(SI_FURYSGUILDTOOLSET_SALES_END_IN),
    closed = GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED),
    drawn = GetString(SI_FURYSGUILDTOOLSET_WINNERS_DRAWN_2),
}

function Raffle:TabSummary()
    if self.view == "unassigned" then return self:UnassignedSummary() end
    local r = self:Cur()
    local status = self:Status(r)
    local now = GetTimeStamp()
    local head
    if status == "setup" then head = STATUS_TEXT.setup
    elseif status == "scheduled" then head = string.format(STATUS_TEXT.scheduled, Clock(self:StartTime(r) - now),
            NiceDate(self:StartTime(r)))
    elseif status == "selling" then head = string.format(STATUS_TEXT.selling, Clock(self:EndTime(r) - now), NiceDate(self:EndTime(r)))
    elseif status == "closed" then head = string.format(STATUS_TEXT.closed, NiceDate(self:EndTime(r)))
    else head = string.format(STATUS_TEXT.drawn, NiceDate(r.draw.ts)) end
    if self:Multi() then
        head = string.format(GetString(SI_FURYSGUILDTOOLSET_RAFFLES), self:Name(r), #self.sv.raffles, head)
    end
    local open = self:OpenUnclear()
    local extra = open > 0
        and string.format(GetString(open == 1 and SI_FURYSGUILDTOOLSET_UNASSIGNED_NEW_OTHER_RAFFLES_1_PAYMENT
                or SI_FURYSGUILDTOOLSET_UNASSIGNED_NEW_OTHER_RAFFLES_N_PAYMENTS),
            open)
        or ""
    if not self:HasSource(r) then return head .. extra end
    local tally = self:GetTally(r)
    local loading = self:IsCaughtUp(r) and "" or GetString(SI_FURYSGUILDTOOLSET_BANK_HISTORY_STILL_LOADING)
    local where = {}
    if r.useBank and r.guildId ~= 0 then
        where[#where + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NAME), U.GuildName(r.guildId))
    end
    if r.useMail then
        where[#where + 1] = "mail" .. (Keyword(r) ~= "" and string.format(" (\"%s\")", r.mailSubject) or "")
    end
    local warnings = ""
    for _, text in ipairs(self:Warnings(r)) do warnings = warnings .. "  |c" .. GT.Theme.HEX.ORANGE .. text .. "|r" end
    -- Mailed ticket gold you passed on to the bank, and what you still hold.
    local owed = r.passMail and self:Routing().owed or 0
    if tally.passed > 0 then
        extra = extra .. string.format(GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_YOU_PUT_IN_THE), U.FormatGold(tally.passed))
    end
    if owed > 0 then
        extra = extra .. string.format(GetString(SI_FURYSGUILDTOOLSET_MAILED_GOLD_YOU_STILL_HOLD_YOUR), U.FormatGold(owed))
    end
    -- The running totals come first, right after the countdown.
    local sold = ""
    if status == "selling" then sold = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_SO_FAR), self:TotalsText(r))
    elseif status == "closed" or status == "drawn" then
        sold = string.format(GetString(SI_FURYSGUILDTOOLSET_SOLD_3), self:TotalsText(r))
    end
    return string.format(GetString(r.winners == 1 and SI_FURYSGUILDTOOLSET_A_TICKET_1_WINNER or SI_FURYSGUILDTOOLSET_A_TICKET_N_WINNERS),
        head, sold,
        table.concat(where, " + "), self:PrizeText(r),
        U.FormatGold(r.price), r.winners, (r.oneWin and r.winners > 1) and (GetString(SI_FURYSGUILDTOOLSET_ONE_EACH)) or "",
        loading) .. self:PrizeWarning(r) .. warnings .. extra
end

-- A warning on the top line when several prizes are listed but the number of winners differs.
function Raffle:PrizeWarning(r)
    local count = #self:Prizes(r)
    if count < 2 or count == r.winners then return "" end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_PRIZES_LISTED_FOR_WINNERS), count, r.winners)
end

function Raffle:ResultText(r, b)
    local parts = {}
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        local prize = #self:Prizes(r) > 1 and self:PrizeFor(r, Slot(res))
        parts[#parts + 1] = res.void and string.format(GetString(SI_FURYSGUILDTOOLSET_DRAW_VOID), res.n)
            or (prize and string.format(GetString(SI_FURYSGUILDTOOLSET_WON), prize)
                or string.format(GetString(SI_FURYSGUILDTOOLSET_WON_DRAW), res.n))
    end
    if #parts > 0 then return table.concat(parts, ", ") end
    if b.excluded then return GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT) end
    return ""
end

-- Before the draw, with ticket confirmations on, the Result column shows who is confirmed.
function Raffle:RowResult(r, b)
    local text = self:ResultText(r, b)
    if text == "" and self:ConfirmOn() and not r.draw then return self:ConfirmState(r, b) end
    return text
end

function Raffle:RowTooltip(r, b)
    local lines = { b.who }
    if #b.ranges > 0 then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_TICKETS_2) .. Raffle.NumbersText(b.ranges)
    end
    local paid = b.deposits == 1
        and (b.mails == 1 and SI_FURYSGUILDTOOLSET_PAID_BANK_1_DEPOSIT_1_MAIL or SI_FURYSGUILDTOOLSET_PAID_BANK_1_DEPOSIT_N_MAILS)
        or (b.mails == 1 and SI_FURYSGUILDTOOLSET_PAID_BANK_N_DEPOSITS_1_MAIL or SI_FURYSGUILDTOOLSET_PAID_BANK_N_DEPOSITS_N_MAILS)
    lines[#lines + 1] = string.format(GetString(paid), U.FormatGold(b.gold), b.deposits, b.mails)
    if b.overCap > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_OVER_THE_CAP_OF), b.overCap, r.maxTickets)
    end
    if b.refund > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_NOT_USED_EACH_PAYMENT_S_REMAINDER), U.FormatGold(b.refund),
            b.overCap > 0 and (GetString(SI_FURYSGUILDTOOLSET_AND_GOLD_OVER_THE_LIMIT)) or "")
    end
    if zo_strlower(b.who) == zo_strlower(GetDisplayName()) then
        local tally, owed = self:GetTally(r), self:Routing().owed
        if tally.passed > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OF_YOUR_BANK_DEPOSITS_WAS_TICKET), U.FormatGold(tally.passed))
        end
        if owed > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_STILL_HOLD_OF_MAILED_TICKET), U.FormatGold(owed))
        end
    end
    for _, c in ipairs(r.changes) do
        if c.who == b.who then lines[#lines + 1] = string.format("%s: %s", U.ShownDate(c.ts), c.text) end
    end
    if self:ConfirmOn() then
        local c = r.confirmed[b.who]
        if c then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_CONFIRMATION), c.how == "hand"
                and (GetString(SI_FURYSGUILDTOOLSET_MARKED)) or GetString(SI_FURYSGUILDTOOLSET_MAILED), U.ShownDate(c.ts),
                TicketsWord(c.n or 0))
        elseif b.tickets > 0 then
            lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_TICKET_CONFIRMATION_YET)
        end
    end
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_DRAW_TICKET_OF), res.n, res.ticket, r.draw.total,
            self:ForPrize(r, res), res.void and (GetString(SI_FURYSGUILDTOOLSET_VOIDED)) or "")
    end
    return table.concat(lines, "\n")
end

function Raffle:RowMenu(r, b)
    local items = GT.Report.ContactItems(b.who, { guildId = r.guildId })
    for _, res in ipairs(self:WinsOf(r, b.who)) do
        if not res.void then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_PRIZE_TO) .. b.who,
                fn = function() self:MailWinner(r, res) end }
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_VOID_WIN_DRAW_A_REPLACEMENT),
                fn = function() self:Redraw(r, b.who) end }
            break
        end
    end
    if not r.draw then
        -- A box to type the amount, instead of Add 1 / Add 5 / Remove 1.
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TICKETS), fn = function() self:AskTickets(r, b.who, true) end }
        if b.tickets > 0 then items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_TICKETS),
                fn = function() self:AskTickets(r, b.who, false) end } end
        items[#items + 1] = { label = b.excluded and (GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_IN_THE_DRAW))
            or GetString(SI_FURYSGUILDTOOLSET_LEAVE_OUT_OF_THE_DRAW), fn = function() self:SetExcluded(r, b.who, not b.excluded) end }
        if b.adjust ~= 0
                or b.excluded then items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_HAND_CHANGES),
                    fn = function() self:ResetHand(r, b.who) end } end
    end
    -- Ticket confirmations, one at a time.
    if self:ConfirmOn() and self:CanConfirm(r) and b.tickets > 0 and not IsMe(b.who) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_TICKET_CONFIRMATION),
            fn = function() self:WriteConfirm(r, b.who) end }
        if self:NeedsConfirm(r, b) then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MARK_AS_CONFIRMED_NO_MAIL),
                fn = function() self:MarkConfirmed(r, b.who, b.tickets, "hand") end }
        elseif r.confirmed[b.who] then
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MARK_AS_NOT_CONFIRMED),
                fn = function() r.confirmed[b.who] = nil; GT.Report:RefreshIfShown() end }
        end
    end
    return items
end

function Raffle:MailWinner(r, res)
    local prize = self:PrizeFor(r, Slot(res)) or self:PrizeText(r)
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_WIN_BODY), res.ticket, res.n, prize)
    GT.Actions.Warn(res.who, GetString(SI_FURYSGUILDTOOLSET_OUT_WIN_SUBJECT), body, "mail")
end

Raffle.columns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_BUYER), width = 190,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_GOLD_DURING) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TICKETS_3), width = 80,
        tip = GetString(SI_FURYSGUILDTOOLSET_TICKETS_IN_THE_DRAW_GOLD_TICKET) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NUMBERS), width = 160, tip = GetString(SI_FURYSGUILDTOOLSET_THIS_BUYER_S_TICKET_NUMBERS_THE) },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_DEPOSITED_OR_MAILED_DURING_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOT_USED), width = 110, tip = GetString(SI_FURYSGUILDTOOLSET_GOLD_THAT_DIDN_T_BUY_A) },
    { title = GetString(SI_FURYSGUILDTOOLSET_CHANCE), width = 80, tip = GetString(SI_FURYSGUILDTOOLSET_SHARE_OF_ALL_TICKETS) },
    { title = GetString(SI_FURYSGUILDTOOLSET_LAST_PAYMENT), width = 130 },
    { title = GetString(SI_FURYSGUILDTOOLSET_RESULT), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_WON_WHICH_PRIZE) },
}

Raffle.unassignedColumns = {
    { title = GetString(SI_FURYSGUILDTOOLSET_PAID_BY), width = 190,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_DEPOSITED_OR_MAILED_THE_GOLD) },
    { title = GetString(SI_LIBFURY_W_GOLD), width = 100 },
    { title = GetString(SI_FURYSGUILDTOOLSET_HOW), width = 160, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_BANK_IT_WENT_INTO) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 150 },
    { title = GetString(SI_FURYSGUILDTOOLSET_MAIL_SUBJECT), width = 170 },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHY_IT_S_HERE), width = 250,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHY_IT_COULDN_T_BE_COUNTED) },
}

function Raffle:TabRows()
    if self.view == "unassigned" then return self:UnassignedRows() end
    local r = self:Cur()
    if not self:HasSource(r) then return {} end
    local tally = self:GetTally(r)
    local rows = {}
    for _, b in ipairs(tally.list) do
        local adjust = b.adjust ~= 0 and string.format(" |c" .. GT.Theme.HEX.SUB .. "(%+d)|r", b.adjust) or ""
        local row = {
            cells = {
                b.who,
                tostring(b.tickets) .. adjust,
                Raffle.NumbersText(b.ranges),
                b.gold > 0 and U.FormatGold(b.gold) or "",
                b.refund > 0 and U.FormatGold(b.refund) or "",
                tally.total > 0 and GT.Theme.Fmt("%.1f%%", b.tickets * 100 / tally.total) or "",
                b.last > 0 and U.FormatDate(b.last) or "",
                self:RowResult(r, b),
            },
            -- Worked out when the mouse comes over the row
            tooltip = function() return self:RowTooltip(r, b) end,
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:RowMenu(r, b))
    end
    return rows
end

-- Unassigned payments

function Raffle:UnassignedSummary()
    local open = self:OpenUnclear()
    local head = GetString(SI_FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_GOLD_THAT_MORE_THAN)
    if open == 0 then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_HEAD_NOTHING_LEFT_TO_DECIDE), head)
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_TO_DECIDE_RIGHT_CLICK_ONE_TO), head, open)
end

local function PaymentWhere(d)
    if d.src == "mail" then return "mail" end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NAME), U.GuildName(d.g))
end

function Raffle:UnassignedState(u)
    if u.how == "ignored" then return GetString(SI_FURYSGUILDTOOLSET_IGNORED_BY_YOU) end
    if u.how == "hand" then
        return u.r and string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED_FOR_BY_YOU), self:Name(u.r))
            or GetString(SI_FURYSGUILDTOOLSET_COUNTED_FOR_A_RAFFLE_YOU_PUT)
    end
    return "|c" .. GT.Theme.HEX.ORANGE .. u.why .. "|r"
end

function Raffle:UnassignedMenu(u)
    local d = u.d
    local items = GT.Report.ContactItems(d.who)
    -- that raffle is drawn or put away: keep it
    if u.how == "hand" and (not u.r or u.r.draw) then
        return items
    end
    for _, r in ipairs(u.candidates) do
        if not r.draw and u.r ~= r then
            local n = math.floor(d.amt / math.max(1, r.price))
            items[#items + 1] = { label = string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_COUNT_FOR_1_TICKET
                    or SI_FURYSGUILDTOOLSET_COUNT_FOR_N_TICKETS),
                self:Name(r), n),
                fn = function() self:Assign(d, r.id) end }
        end
    end
    if u.how ~= "ignored" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_IGNORE_NOT_A_RAFFLE_PAYMENT),
            fn = function() self:Assign(d, "ignore") end }
    end
    if u.how then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_UNDO_DECIDE_AGAIN), fn = function() self:Assign(d, nil) end }
    end
    return items
end

function Raffle:UnassignedRows()
    local rows = {}
    local list = {}
    for _, u in ipairs(self:Routing().unclear) do list[#list + 1] = u end
    -- Still to decide first, newest first.
    table.sort(list, function(a, b)
        if (a.why ~= nil) ~= (b.why ~= nil) then return a.why ~= nil end
        return a.d.ts > b.d.ts
    end)
    for _, u in ipairs(list) do
        local d = u.d
        local names = {}
        for _, r in ipairs(u.candidates) do
            names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_A_TICKET_2), self:Name(r), U.FormatGold(r.price),
                Keyword(r) ~= "" and string.format(GetString(SI_FURYSGUILDTOOLSET_KEYWORD), r.mailSubject) or "")
        end
        local row = {
            cells = { d.who, U.FormatGold(d.amt), PaymentWhere(d), U.FormatDate(d.ts), d.subj or "", self:UnassignedState(u) },
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_PAID_BY_ON_RAFFLES_SELLING_THEN), d.who, U.FormatGold(d.amt),
                PaymentWhere(d), U.ShownDate(d.ts),
                #names > 0 and table.concat(names, "; ") or GetString(SI_FURYSGUILDTOOLSET_NONE)),
        }
        rows[#rows + 1] = GT.Report.AddMenu(row, self:UnassignedMenu(u))
    end
    return rows
end

function Raffle:TabExportLines()
    if self.view == "unassigned" then
        local lines = { "Paid by\tGold\tHow\tWhen\tMail subject\tWhy" }
        for _, u in ipairs(self:Routing().unclear) do
            local d = u.d
            lines[#lines + 1] = table.concat({ d.who, d.amt, PaymentWhere(d), U.FormatDate(d.ts), d.subj or "",
                u.why or (u.how == "ignored" and "ignored" or ("counted for " .. (u.r and self:Name(u.r) or "a past raffle"))) }, "\t")
        end
        return lines
    end
    local r = self:Cur()
    local tally = self:GetTally(r)
    local lines = { "Buyer\tTickets\tTicket numbers\tGold\tNot used\tBank deposits\tMails\tHand changes\tLeft out\tResult" }
    for _, b in ipairs(tally.list) do
        local results = {}
        for _,
                res in ipairs(self:WinsOf(r, b.who)) do results[#results + 1] = string.format("draw %d ticket %d%s", res.n, res.ticket,
                    res.void and " void" or "") end
        lines[#lines + 1] = table.concat({ b.who, b.tickets, Raffle.NumbersText(b.ranges), b.gold, b.refund, b.deposits, b.mails, b.adjust,
            b.excluded and "yes" or "", table.concat(results, "; ") }, "\t")
    end
    if r.draw then
        lines[#lines + 1] = ""
        for _, part in ipairs(self:ResultParts(r)) do lines[#lines + 1] = part end
    end
    return lines
end

-- Members tab: give a member raffle tickets as a gift from you, for example a helper. Logged like any
-- hand change ("gift from @you"), so it shows in the buyer's hover text.
function Raffle:GiftRaffles()
    if not self.sv.enabled then return {} end
    local list = {}
    for _, r in ipairs(self.sv.raffles) do
        if not r.draw then list[#list + 1] = r end
    end
    return list
end

-- The ticket amounts as LibCustomMenu submenu entries (Members tab, "Give raffle tickets").
function Raffle:GiftEntries(who)
    local list = self:GiftRaffles()
    local why = "gift from " .. GetDisplayName()
    local entries = {}
    for _, r in ipairs(list) do
        local prefix = #list > 1 and (self:Name(r) .. ": ") or ""
        for _, n in ipairs({ 1, 2, 5, 10 }) do
            entries[#entries + 1] = { label = string.format(GetString(n == 1 and SI_FURYSGUILDTOOLSET_GIVE_1_TICKET
                    or SI_FURYSGUILDTOOLSET_GIVE_N_TICKETS),
                prefix, n),
                callback = function() self:AddTickets(r, who, n, why) end }
        end
        entries[#entries + 1] = { label = prefix .. GetString(SI_FURYSGUILDTOOLSET_GIVE_ANOTHER_AMOUNT),
            callback = function() self:AskTickets(r, who, true, why) end }
    end
    if #entries == 0 then
        entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_IS_SELLING_TICKETS), disabled = true }
    end
    return entries
end

-- The "New / other raffles" button: switch raffles, the Unassigned list, new raffles.
function Raffle:RafflesMenu(control)
    local r = self:Cur()
    ClearMenu()
    if self:Multi() then
        for _, o in ipairs(self.sv.raffles) do
            local mark = (o == r and self.view == "raffle") and "> " or ""
            AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_SHOW_3), mark, self:Name(o), self:StatusShort(o)),
                function() self:Show(o) end)
        end
    end
    local open = self:OpenUnclear()
    if self:Multi() or #self:Routing().unclear > 0 then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_UNASSIGNED_PAYMENTS_TO_DECIDE), self.view == "unassigned" and "> "
                or "", open),
            function()
            self.view = "unassigned"
            GT.Report:RefreshIfShown()
        end)
    end
    if self:Status(r) ~= "setup" then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_PUT_AWAY_AND_SET), self:Name(r)),
            function() self:NewRaffle(r) end)
    end
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_ADD_ANOTHER_RAFFLE_TO_SELL_AT), function() self:AddRaffle() end)
    if self:Multi() and self:Status(r) == "setup" then
        AddCustomMenuItem(string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_NOT_STARTED), self:Name(r)),
            function() self:DeleteRaffle(r) end)
    end
    AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_SETTINGS), function() self:OpenSettings() end)
    ShowMenu(control)
end

function Raffle:TabFooter()
    local menu = { label = GetString(SI_FURYSGUILDTOOLSET_NEW_OTHER_RAFFLES),
        tip = GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_PUTS_THIS_ONE_AWAY),
        fn = function(control) self:RafflesMenu(control) end }
    if self.view == "unassigned" then
        return { { label = GetString(SI_FURYSGUILDTOOLSET_BACK_TO_RAFFLE), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_AGAIN),
                fn = function() self:Show(self:Cur()) end },
            menu }
    end
    local r = self:Cur()
    local status = self:Status(r)
    local footer = {}
    if status == "setup" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_SETTINGS),
            tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_RAFFLE_SETUP_GUILD_PRIZES), fn = function() self:OpenSettings() end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_START_SALES_NOW),
            tip = GetString(SI_FURYSGUILDTOOLSET_STARTS_TICKET_SALES_NOW_THEY_RUN), fn = function() self:StartNow(r) end }
    elseif status == "selling" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_END_SALES_NOW),
            tip = GetString(SI_FURYSGUILDTOOLSET_ENDS_TICKET_SALES_EARLY_SO_YOU), fn = function() self:EndNow(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_END_AND_DRAW_NOW),
            tip = GetString(SI_FURYSGUILDTOOLSET_ENDS_TICKET_SALES_AND_DRAWS_THE), fn = function() self:EndAndDraw(r) end }
    end
    if status == "scheduled" or status == "selling" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ANNOUNCE_IN_GUILD),
            tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_A_RAFFLE_ANNOUNCEMENT_PRIZES_PRICE), fn = function() self:Announce(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_TEXT_FOR_DISCORD),
            tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_RAFFLE_ANNOUNCEMENT_AS_TEXT), fn = function() self:Discord(r) end }
    end
    if status == "closed" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DRAW_WINNERS),
            tip = function() local ok, why = self:CanDraw(r); if not ok then return why end
            return self.sv.show and (GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_NOTHING))
                    or GetString(SI_FURYSGUILDTOOLSET_DRAWS_THE_WINNERS_NOW_EACH_DRAW) end,
                fn = function() self:Draw(r) end }
    end
    if status == "drawn" then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_WINNERS_TO_GUILD_CHAT),
            tip = GetString(SI_FURYSGUILDTOOLSET_PUTS_THE_WINNERS_AND_THEIR_PRIZES), fn = function() self:PostResults(r) end }
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_WINNERS_FOR_DISCORD),
            tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_WINNERS_AND_THEIR_PRIZES), fn = function() self:Discord(r) end }
        if self.sv.show then
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REPLAY_DRAW_SHOW),
                tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START),
                fn = function() self:ReplayShow(r) end }
        end
    end
    -- On every raffle, drawn or not.
    do
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REHEARSE_DRAW_SHOW),
            tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DRAW_SHOW_WAITING_START_2),
            fn = function() self:RehearseShow(r) end }
    end
    footer[#footer + 1] = menu
    return footer
end

-- Before anyone buys a ticket, the Raffle tab shows the raffle itself (when sales run, prizes, price,
-- how to buy, winners) instead of only saying what the tab is for.
local ABOUT = {
    GetString(SI_FURYSGUILDTOOLSET_RUNS_A_GUILD_RAFFLE_MEMBERS_BUY),
    GetString(SI_FURYSGUILDTOOLSET_SET_THE_PRIZE_THE_TICKET_PRICE),
}

function Raffle:AboutTitle()
    if not self.sv.enabled or self.view ~= "raffle" then return nil end
    local r = self:Cur()
    return string.format("%s (%s)", self:Name(r), self:StatusShort(r))
end

function Raffle:AboutLines()
    if not self.sv.enabled or self.view ~= "raffle" then return ABOUT end
    local r = self:Cur()
    local status = self:Status(r)
    local lines = {}
    local start = self:StartTime(r)
    if start then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_TO_YOUR_LOCAL_TIME), NiceDate(start),
            NiceDate(self:EndTime(r)))
    else
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_SALES_START_NOT_SET_SALES_END_TEXT), self:EndText(r))
    end
    local prizes = self:Prizes(r)
    if #prizes > 0 then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_PRIZES)
        for i, prize in ipairs(prizes) do lines[#lines + 1] = string.format("    %d. %s", i, prize) end
    else
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_PRIZES_NONE_LISTED_YET)
    end
    local ways = self:Ways(r)
    if #ways > 0 then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_EACH_TO_BUY), U.FormatGold(r.price),
            table.concat(ways, GetString(SI_FURYSGUILDTOOLSET_OR)))
    else
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TICKETS_EACH_NOBODY_CAN_BUY_YET), U.FormatGold(r.price))
    end
    lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_WINNERS_RULES), self:Rules(r))
    if status == "setup" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NOT_STARTED_CLICK_START_SALES_NOW)
    elseif status == "scheduled" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_HAVEN_T_STARTED_YET_BUYERS)
    elseif status == "selling" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_ARE_OPEN_NO_TICKETS_SOLD)
    elseif status == "closed" then
        lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_SALES_ENDED_WITH_NO_TICKETS_SOLD)
    end
    lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_CHANGE_ANY_OF_THIS_IN_RAFFLE)
    return lines
end

function Raffle:RegisterTab()
    GT.Report:RegisterTab({
        id = "raffle",
        title = function() return self:TabTitle() end,
        tip = GetString(SI_FURYSGUILDTOOLSET_RAFFLE_TICKETS_BOUGHT_WITH_GOLD_DEPOSITED),
        GetOffText = function() return GT:FeatureOffText(self.sv.enabled, GetString(SI_FURYSGUILDTOOLSET_THE_RAFFLE)) end,
        about = function() return self:AboutLines() end,
        aboutTitle = function() return self:AboutTitle() end,
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_TICKETS_YET),
        GetSummary = function() return self:TabSummary() end,
        GetRows = function() return self:TabRows() end,
        columns = function() return self.view == "unassigned" and Raffle.unassignedColumns or Raffle.columns end,
        footer = function() return self:TabFooter() end,
        topBar = function() return self:ConfirmBar() end,         -- Send confirmations
        UpdateTopBar = function() self:UpdateConfirmBar() end,
        GetExportLines = function() return self:TabExportLines() end,
    })
end
