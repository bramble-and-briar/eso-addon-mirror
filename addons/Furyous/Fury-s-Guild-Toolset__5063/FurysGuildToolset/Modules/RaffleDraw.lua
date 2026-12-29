-- Raffle, sales and draw: start and end sales, new and past raffles, and picking the winners.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle
local COLLIDE_TICKETS, Slot, NiceDate, Gcd = Raffle.COLLIDE_TICKETS, Raffle.Slot, Raffle.NiceDate, Raffle.Gcd
local HeldText = Raffle.HeldText

local DRAW_DELAY_S = 60           -- wait this long after the sale ends for late history events

-- Sales

function Raffle:StartNow(r)
    if not self:HasSource(r) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_CHOOSE_HOW_TICKETS_ARE_BOUGHT_IN))
        return
    end
    if r.endAt and r.endAt <= GetTimeStamp() then
        U.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_THE_END_YOU_PICKED_FOR_HAS), self:Name(r), NiceDate(r.endAt)))
        return
    end
    r.startText = ""
    r.startedAt = GetTimeStamp()
    r.endedAt = nil
    self:Dirty()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_STARTED_THEY_END), self:Tag(r), NiceDate(self:EndTime(r)))
    self:PrintWarnings(r)
    GT.Report:RefreshIfShown()
end

function Raffle:EndNow(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_PAYMENTS), self:Name(r)), function()
        r.endedAt = GetTimeStamp()
        self:Dirty()
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_ENDED_CLICK_DRAW_WINNERS), self:Tag(r))
        GT.Report:RefreshIfShown()
    end)
end

-- Puts a raffle on the past list. Its payments stay with it (they are locked once drawn).
function Raffle:Archive(r)
    local tally = self:GetTally(r)
    table.insert(self.sv.past, 1,
        { id = r.id, name = self:Name(r), guildId = r.guildId, prize = r.prize, price = r.price, start = self:StartTime(r),
            finish = self:EndTime(r),
        tickets = tally.total, gold = tally.gold, buyers = #tally.list, draw = r.draw, changes = r.changes })
    while #self.sv.past > 20 do table.remove(self.sv.past) end
    -- Its payments stay with it, so no raffle that comes later counts them again.
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local key = Raffle.SeenKey(d)
        if not self.sv.assign[key] then self.sv.locked[key] = r.id end
    end
end

-- Puts this raffle away and sets up a new one in its place with the same settings, then opens the
-- raffle settings.
function Raffle:NewRaffle(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_PUT_AWAY_AND_SET_UP_A), self:Name(r)), function()
        self:Archive(r)
        local fresh = self:MakeRaffle(r)
        fresh.mailSubject = r.mailSubject
        for i, o in ipairs(self.sv.raffles) do
            if o == r then self.sv.raffles[i] = fresh end
        end
        self.sv.current = fresh.id
        self.view = "raffle"
        self:Dirty()
        U.Print(GetString(SI_FURYSGUILDTOOLSET_READY_FOR_A_NEW_RAFFLE_SET))
        GT.Report:RefreshIfShown()
        self:OpenSettings()
    end)
end

-- A ticket price no raffle has yet, close to this one: 1,000 -> 1,001, 1,003, ...
function Raffle:FreePrice(base)
    local price = base % 2 == 0 and base + 1 or base + 2
    local function Taken(p)
        for _, o in ipairs(self.sv.raffles) do
            if o.price == p then return true end
            local both = math.floor(p / Gcd(p, o.price)) * o.price
            if both / math.max(p, o.price) <= COLLIDE_TICKETS then return true end
        end
        return false
    end
    while Taken(price) do price = price + 2 end
    return price
end

-- A second (third, ...) raffle that sells at the same time as the others.
function Raffle:AddRaffle()
    local from = self:Cur()
    local r = self:MakeRaffle(from)
    r.price = self:FreePrice(from.price)
    table.insert(self.sv.raffles, r)
    self.sv.current = r.id
    self.view = "raffle"
    self:Dirty()
    U.Print(GetString(SI_FURYSGUILDTOOLSET_NEW_RAFFLE_ADDED_A_TICKET_SO), U.FormatGold(r.price))
    GT.Report:RefreshIfShown()
    self:OpenSettings()
end

function Raffle:DeleteRaffle(r)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_RAFFLE),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DELETE_IT_HASN_T_STARTED_SO), self:Name(r)), function()
        for i, o in ipairs(self.sv.raffles) do
            if o == r then table.remove(self.sv.raffles, i); break end
        end
        for key, id in pairs(self.sv.assign) do
            if id == r.id then self.sv.assign[key] = nil end
        end
        self.sv.current = self.sv.raffles[1].id
        self:Dirty()
        GT.Report:RefreshIfShown()
    end)
end

-- Draw

-- now: End and draw now skips the wait for late deposits and the mailbox check.
function Raffle:CanDraw(r, now)
    local status = self:Status(r)
    if status ~= "closed" then
        return false, GetString(SI_FURYSGUILDTOOLSET_TICKET_SALES_HAVEN_T_ENDED_YET)
    end
    if not now and r.useBank and r.guildId ~= 0 and GetTimeStamp() < self:EndTime(r) + DRAW_DELAY_S then
        return false, GetString(SI_FURYSGUILDTOOLSET_WAIT_A_MINUTE_AFTER_SALES_END)
    end
    if not now and r.useMail and self.sv.mailCheckedAt < self:EndTime(r) then
        return false, GetString(SI_FURYSGUILDTOOLSET_OPEN_YOUR_MAILBOX_ONCE_FIRST_SO)
    end
    if not self:IsCaughtUp(r) then
        return false, GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_IS_STILL_LOADING)
    end
    local open = self:OpenUnclear(r)
    if open > 0 then
        return false,
            string.format(GetString(open == 1 and SI_FURYSGUILDTOOLSET_UNASSIGNED_MIGHT_BE_FOR_THIS_RAFFLE_1_PAYMENT_IT
                    or SI_FURYSGUILDTOOLSET_UNASSIGNED_MIGHT_BE_FOR_THIS_RAFFLE_N_PAYMENTS_THEM),
                open)
    end
    if self:GetTally(r).total == 0 then
        return false, GetString(SI_FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS)
    end
    return true
end

-- Picks one ticket among the tickets that may still win. Returns the result or nil.
-- One buyer's tickets that were not drawn before go into the pool. Returns the new pool size.
local function AddTickets(pool, poolSize, ranges, usedTickets)
    for _, range in ipairs(ranges) do
        for t = range[1], range[2] do
            if not usedTickets[t] then
                poolSize = poolSize + 1
                pool[poolSize] = t
            end
        end
    end
    return poolSize
end

local function HoldsTicket(ranges, ticket)
    for _, range in ipairs(ranges) do
        if ticket >= range[1] and ticket <= range[2] then return true end
    end
    return false
end

function Raffle:DrawOne(r, tally, results)
    local won, voided, usedTickets = {}, {}, {}
    for _, res in ipairs(results) do
        if res.void then voided[res.who] = true else won[res.who] = true end
        usedTickets[res.ticket] = true
    end
    -- Eligible tickets: every ticket not drawn before; with one win per person, none of a
    -- winner's; never those of someone whose win was voided (they couldn't take the prize).
    local pool = {}
    local poolSize = 0
    for _, b in ipairs(tally.list) do
        if b.tickets > 0 and not voided[b.who] and not (r.oneWin and won[b.who]) then
            poolSize = AddTickets(pool, poolSize, b.ranges, usedTickets)
        end
    end
    if poolSize == 0 then return nil end
    local ticket = pool[math.random(poolSize)]
    for _, b in ipairs(tally.list) do
        if HoldsTicket(b.ranges, ticket) then
            local res = { n = #results + 1, ticket = ticket, who = b.who, from = b.from, to = b.to, tickets = b.tickets, pool = poolSize,
                slot = #results + 1 }
            if #b.ranges > 1 then res.numbers = Raffle.NumbersText(b.ranges) end
            results[#results + 1] = res
            return res
        end
    end
end

-- Ends sales this second and draws at once. Asks first.
function Raffle:EndAndDraw(r)
    local why
    if not self:IsCaughtUp(r) then why = GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_IS_STILL_LOADING) end
    if self:GetTally(r).total == 0 then why = GetString(SI_FURYSGUILDTOOLSET_NOBODY_HAS_ANY_TICKETS_YET) end
    if why then U.Print(why); return end
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_END_RAFFLE_AND_DRAW_WINNERS),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_END_TICKET_SALES_FOR_NOW_AND), self:Name(r), self.sv.show
            and (GetString(SI_FURYSGUILDTOOLSET_SALES_END_NOW_THE_DRAW_SHOW)) or ""),
        function()
        r.endedAt = GetTimeStamp() - 1
        self:Dirty()
        self.lastStatus[r.id] = "closed"
        self:Draw(r, true)
    end)
end

function Raffle:Draw(r, now)
    local ok, why = self:CanDraw(r, now)
    if not ok then U.Print(why); return end
    -- With the draw show on, Draw winners opens the show WAITING. The winners are drawn when you click
    -- Start in it, so the show can sit on screen (on stream) first.
    if self.sv.show then
        self:OpenShow(r, { count = r.winners, print = true, waiting = self:WaitingText(r, r.winners),
            start = function()
                local ok2, why2 = self:CanDraw(r, now)
                if not ok2 then U.Print(why2); return nil end
                local draw = self:DrawNow(r)
                return draw.results, draw.total
            end,
            after = function() self:DrawAfter(r); self:Show(r) end })
        return
    end
    local draw = self:DrawNow(r)
    for _, res in ipairs(draw.results) do self:PrintResult(r, res) end
    self:DrawAfter(r)
    self:Show(r)
end

-- The draw itself: picks and saves the winners. Can't be redone.
function Raffle:DrawNow(r)
    local tally = self:GetTally(r)
    local draw = { ts = GetTimeStamp(), total = tally.total, results = {} }
    for _ = 1, r.winners do
        if not self:DrawOne(r, tally, draw.results) then break end
    end
    r.draw = draw
    -- Every payment this raffle counted stays with it, whatever raffles come later.
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local key = Raffle.SeenKey(d)
        if not self.sv.assign[key] then self.sv.locked[key] = r.id end
    end
    self:Dirty()
    -- Written to disk soon, so a crash right after the draw does not bring the raffle back undrawn.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
    return draw
end

function Raffle:DrawAfter(r)
    local n = r.draw and #r.draw.results or 0
    if n < r.winners then
        U.Print(GetString(n == 1 and SI_FURYSGUILDTOOLSET_ONLY_COULD_BE_DRAWN_1_WINNER
                or SI_FURYSGUILDTOOLSET_ONLY_COULD_BE_DRAWN_N_WINNERS),
            n)
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_TO_ANNOUNCE_THE_WINNERS_CLICK_WINNERS))
end

function Raffle:PrintResult(r, res)
    if res.replaces then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_REPLACES_TICKET_OF_TICKETS), self:Tag(r), res.n, res.replaces, res.ticket, r.draw.total,
            res.who, HeldText(res), self:ForPrize(r, res))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_DRAW_TICKET_OF_TICKETS), self:Tag(r), res.n, res.ticket, r.draw.total, res.who,
            HeldText(res),
            self:ForPrize(r, res))
    end
end

-- A winner who can't take the prize: their win is voided and another ticket is drawn.
function Raffle:Redraw(r, who)
    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DRAW_A_REPLACEMENT),
        zo_strformat(self.sv.show and (GetString(SI_FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A))
            or GetString(SI_FURYSGUILDTOOLSET_VOID_S_WIN_AND_DRAW_A_2), who),
        function()
        -- With the draw show on, this happens when you click Start in the show.
        if self.sv.show then
            self:OpenShow(r, { count = 1, print = true, waiting = string.format(GetString(SI_FURYSGUILDTOOLSET_REPLACEMENT_FOR), who),
                start = function()
                    local res = self:VoidAndRedraw(r, who)
                    GT.Report:RefreshIfShown()
                    return res and { res } or {}
                end,
                after = function() self:Show(r) end })
            return
        end
        local res = self:VoidAndRedraw(r, who)
        if res then self:PrintResult(r, res) end
        GT.Report:RefreshIfShown()
    end)
end

-- Voids who's win and draws a replacement. Returns the new result, or nil (said why).
function Raffle:VoidAndRedraw(r, who)
    do
        local draw = r.draw
        local voided
        for _, res in ipairs(draw.results) do
            if res.who == who and not res.void then res.void = true; voided = res; break end
        end
        if not voided then return nil end
        self:Dirty()
        local res = self:DrawOne(r, self:GetTally(r), draw.results)
        if res then
            res.replaces = who
            res.slot = Slot(voided)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_TICKETS_ARE_LEFT_TO_DRAW))
        end
        GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
        return res
    end
end

-- " for (prize)" when the prizes differ per winner, else "".
function Raffle:ForPrize(r, res)
    if #self:Prizes(r) < 2 then return "" end
    local prize = self:PrizeFor(r, Slot(res))
    return prize and (" " .. string.format(GetString(SI_FURYSGUILDTOOLSET_OUT_FOR_PRIZE), prize)) or ""
end

function Raffle:WinsOf(r, who)
    local wins = {}
    for _, res in ipairs(r.draw and r.draw.results or {}) do
        if res.who == who then wins[#wins + 1] = res end
    end
    return wins
end
