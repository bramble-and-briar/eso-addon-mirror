-- Raffle, tickets: who bought how many, their ticket numbers, and tickets added or removed by hand.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle

-- At least one way to buy tickets is set up.
function Raffle:HasSource(r)
    return r.useMail or (r.useBank and r.guildId ~= 0)
end

-- Buyers in ticket-number order (first deposit first), with ticket ranges.
-- Result: { list = { buyer, ... }, byName = { [name] = buyer }, total =, gold =, passed = }
-- buyer = { who, gold, paid, deposits, first, last, bought, adjust, tickets, refund, from, to, excluded, passed }
function Raffle:GetTally(r)
    self.tallies = self.tallies or {}
    if self.tallies[r.id] then return self.tallies[r.id] end
    local byName, list = {}, {}
    local function Buyer(who, ts)
        local b = byName[who]
        if not b then
            b = { who = who, gold = 0, paid = 0, deposits = 0, mails = 0, first = ts, last = 0, seen = 0 }
            byName[who] = b
            list[#list + 1] = b
        end
        return b
    end
    local price = math.max(1, r.price)
    local passed = 0
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local amt = self:Counted(d)
        passed = passed + d.amt - amt
        -- A deposit of yours that only passes mailed gold on doesn't make you a buyer.
        if amt > 0 then
            local b = Buyer(d.who, d.ts)
            b.gold = b.gold + amt
            b.paid = b.paid + math.floor(amt / price)   -- each payment on its own; the remainder is dropped
            if d.src == "mail" then b.mails = b.mails + 1 else b.deposits = b.deposits + 1 end
            b.first = math.min(b.first, d.ts)
            b.last = math.max(b.last, d.ts)
            b.seen = math.max(b.seen, d.src == "mail" and d.got or d.ts)   -- mail: when you opened the mailbox (bank: when paid)
        end
    end
    self:MergeNameCase(r, byName)
    for who in pairs(r.adjust) do Buyer(who, math.huge) end
    for who in pairs(r.excluded) do Buyer(who, math.huge) end
    table.sort(list, function(a, b)
        if a.first ~= b.first then return a.first < b.first end
        return a.who < b.who
    end)
    local total, gold = 0, 0
    for _, b in ipairs(list) do
        local bought = b.paid
        local paidFor = bought
        if r.maxTickets > 0 and bought > r.maxTickets then bought = r.maxTickets end
        b.bought = bought
        b.refund = b.gold - bought * price
        b.overCap = paidFor - bought
        b.adjust = r.adjust[b.who] or 0
        b.excluded = r.excluded[b.who] == true
        b.tickets = b.excluded and 0 or math.max(0, bought + b.adjust)
        b.ranges = {}
        if r.numbering ~= "time" and b.tickets > 0 then
            b.from, b.to = total + 1, total + b.tickets
            b.ranges[1] = { b.from, b.to }
            total = total + b.tickets
        end
        gold = gold + b.gold
    end
    if r.numbering == "time" then self:NumberByTime(r, byName, price) end
    total = self:KeepNumbers(r, list, byName, price)
    local tally = { list = list, byName = byName, total = total, gold = gold, passed = passed }
    self.tallies[r.id] = tally
    return tally
end

-- Numbering by time (new raffles): every payment's tickets, and every ticket added by hand, get the
-- next numbers at the time they came in, so someone who buys again later gets numbers spread through
-- the list.
function Raffle:NumberByTime(r, byName, price)
    local real = {}
    for who in pairs(byName) do real[zo_strlower(who)] = who end
    local function Real(who) return real[zo_strlower(who)] or who end
    local blocks, bought, removed, logged = {}, {}, {}, {}
    for _, d in ipairs(self:Routing().byRaffle[r.id] or {}) do
        local n = math.floor(self:Counted(d) / price)
        if r.maxTickets > 0 then n = math.max(0, math.min(n, r.maxTickets - (bought[d.who] or 0))) end
        bought[d.who] = (bought[d.who] or 0) + n
        blocks[#blocks + 1] = { ts = d.ts, who = d.who, n = n }
    end
    for _, e in ipairs(r.hand or {}) do
        local who = Real(e.who)
        logged[who] = (logged[who] or 0) + e.n
        if e.n > 0 then blocks[#blocks + 1] = { ts = e.ts, who = who, n = e.n }
        else removed[who] = (removed[who] or 0) - e.n end
    end
    -- Hand changes made before they were timed (or merged from another spelling): the rest
    -- goes last, or comes off the latest tickets.
    for who, b in pairs(byName) do
        local rest = b.adjust - (logged[who] or 0)
        if rest > 0 then blocks[#blocks + 1] = { ts = math.huge, who = who, n = rest }
        elseif rest < 0 then removed[who] = (removed[who] or 0) - rest end
    end
    for i, block in ipairs(blocks) do block.i = i end
    table.sort(blocks, function(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        return a.i < b.i
    end)
    for i = #blocks, 1, -1 do
        local block = blocks[i]
        local take = math.min(removed[block.who] or 0, block.n)
        if take > 0 then
            block.n = block.n - take
            removed[block.who] = removed[block.who] - take
        end
    end
    local total = 0
    for _, block in ipairs(blocks) do
        local b = byName[block.who]
        if b and block.n > 0 and not b.excluded then
            local last = b.ranges[#b.ranges]
            if last and last[2] == total then last[2] = total + block.n   -- right after their previous tickets
            else b.ranges[#b.ranges + 1] = { total + 1, total + block.n } end
            total = total + block.n
        end
    end
    for _, b in pairs(byName) do
        local count = 0
        for _, range in ipairs(b.ranges) do count = count + range[2] - range[1] + 1 end
        b.tickets = count
        if count > 0 then b.from, b.to = b.ranges[1][1], b.ranges[#b.ranges][2] end
    end
    return total
end

-- Ticket numbers never move.
function Raffle:KeepNumbers(r, list, byName, price)
    if not r.issued then
        r.issued = {}
        for _, b in ipairs(list) do
            for _, range in ipairs(b.ranges) do r.issued[#r.issued + 1] = { who = b.who, from = range[1], to = range[2] } end
        end
        table.sort(r.issued, function(a, b) return a.from < b.from end)
    end
    -- What each person holds now, by lowercase name.
    local held, nextNo = {}, 1
    for _, block in ipairs(r.issued) do
        local key = zo_strlower(block.who)
        held[key] = held[key] or {}
        table.insert(held[key], block)
        nextNo = math.max(nextNo, block.to + 1)
    end
    r.nextTicket = math.max(r.nextTicket or 1, nextNo)
    local function Count(blocks)
        local n = 0
        for _, block in ipairs(blocks or {}) do n = n + block.to - block.from + 1 end
        return n
    end
    -- Take away tickets someone no longer has, from their highest numbers.
    local wanted = {}
    for _, b in ipairs(list) do wanted[zo_strlower(b.who)] = b.tickets end
    local lowestTaken, highestTaken
    for key, blocks in pairs(held) do
        local extra = Count(blocks) - (wanted[key] or 0)
        for i = #blocks, 1, -1 do
            if extra <= 0 then break end
            local block = blocks[i]
            local take = math.min(extra, block.to - block.from + 1)
            highestTaken = math.max(highestTaken or 0, block.to)
            block.to = block.to - take
            lowestTaken = math.min(lowestTaken or block.to + 1, block.to + 1)
            extra = extra - take
        end
    end
    for i = #r.issued, 1, -1 do
        if r.issued[i].to < r.issued[i].from then table.remove(r.issued, i) end
    end
    -- 1.29.0, once for a raffle that was already running: tickets your own deposits of mailed
    -- gold had been given come off here. When they were the last numbers handed out, those
    -- numbers are free again, so the list gets no hole.
    if self.freeTop[r.id] then
        self.freeTop[r.id] = nil
        local top = 0
        for _, block in ipairs(r.issued) do top = math.max(top, block.to) end
        if lowestTaken and lowestTaken > top and highestTaken == r.nextTicket - 1 then
            r.nextTicket = lowestTaken
        end
    end
    -- New tickets go after every number handed out so far, oldest payment first.
    local new = {}
    for _, b in ipairs(list) do
        local n = b.tickets - Count(held[zo_strlower(b.who)])
        if n > 0 then new[#new + 1] = { b = b, n = n } end
    end
    table.sort(new, function(x, y)
        local a, b = x.b.last > 0 and x.b.last or math.huge, y.b.last > 0 and y.b.last or math.huge
        if a ~= b then return a < b end
        return x.b.who < y.b.who
    end)
    for _, item in ipairs(new) do
        local block = { who = item.b.who, from = r.nextTicket, to = r.nextTicket + item.n - 1 }
        r.issued[#r.issued + 1] = block
        r.nextTicket = block.to + 1
    end
    -- Hand each buyer their numbers.
    local total = 0
    for _, b in ipairs(list) do b.ranges = {}; b.from, b.to = nil, nil end
    local byKey = {}
    for _, b in ipairs(list) do byKey[zo_strlower(b.who)] = b end
    for _, block in ipairs(r.issued) do
        local b = byKey[zo_strlower(block.who)]
        if b then
            local last = b.ranges[#b.ranges]
            if last and last[2] + 1 == block.from then last[2] = block.to
            else b.ranges[#b.ranges + 1] = { block.from, block.to } end
            total = total + block.to - block.from + 1
        end
    end
    for _, b in ipairs(list) do
        if b.ranges[1] then b.from, b.to = b.ranges[1][1], b.ranges[#b.ranges][2] end
    end
    return total
end

-- "#4", "#4-8" or "#4-6, #11, #20-21": a buyer's ticket numbers.
function Raffle.NumbersText(ranges)
    local parts = {}
    for _, range in ipairs(ranges) do
        parts[#parts + 1] = range[1] == range[2] and ("#" .. range[1]) or string.format("#%d-%d", range[1], range[2])
    end
    return table.concat(parts, ", ")
end

-- A draw result's holder's tickets, for posts: "4-8" or "#4-6, #11" (numbered by time).
local function HeldText(res)
    if res.numbers then return res.numbers end
    if res.from == res.to then return tostring(res.from) end
    return string.format("%d-%d", res.from, res.to)
end

-- A name typed in the wrong case (@marthowolf for @MarthOWolf) made a second buyer. Hand changes saved
-- under another spelling of a buyer's name move to the buyer's real spelling. If both spellings had
-- tickets added, the wrong-case one is dropped as a repeat.
local function RenameIn(changes, who, right)
    for _, c in ipairs(changes) do
        if c.who == who then c.who = right end
    end
end

function Raffle:MergeNameCase(r, byName)
    local real = {}
    for who in pairs(byName) do real[zo_strlower(who)] = who end
    for _, list in ipairs({ r.adjust, r.excluded }) do
        local moves = {}
        for who, value in pairs(list) do
            local right = real[zo_strlower(who)]
            if right and right ~= who then moves[#moves + 1] = { who, right, value } end
        end
        for _, move in ipairs(moves) do
            local who, right, value = move[1], move[2], move[3]
            list[who] = nil
            local dropped = list == r.adjust and list[right] ~= nil
            if not dropped then list[right] = value end
            RenameIn(r.changes, who, right)
            table.insert(r.changes, { ts = GetTimeStamp(), who = right, text = dropped
                and string.format("hand change under %s (%+d) dropped as a repeat of this one", who, value)
                or string.format("hand change typed as %s moved here", who) })
        end
    end
end

-- The real spelling of a typed name: a buyer, a member of any of your guilds, or a friend.
-- Returns the name, or nil plus up to 5 close matches.
function Raffle:FindAccount(r, typed)
    local want = zo_strlower(U.NormalizeName(typed))
    local close, seen = {}, {}
    local function Check(name)
        if not name or name == "" then return nil end
        local low = zo_strlower(name)
        if low == want then return name end
        if not seen[low] and #close < 5 and (low:find(want:sub(2), 1, true) or want:find(low:sub(2), 1, true)) then
            seen[low] = true
            close[#close + 1] = name
        end
    end
    for _, b in ipairs(self:GetTally(r).list) do
        local hit = Check(b.who)
        if hit then return hit end
    end
    for _, guildId in ipairs(U.GetGuildIds()) do
        for i = 1, GetNumGuildMembers(guildId) do
            local hit = Check((GetGuildMemberInfo(guildId, i)))
            if hit then return hit end
        end
    end
    for i = 1, GetNumFriends() do
        local hit = Check((GetFriendInfo(i)))
        if hit then return hit end
    end
    return nil, close
end

function Raffle:Change(r, who, text)
    table.insert(r.changes, { ts = GetTimeStamp(), who = who, text = text })
    self:Dirty()
    GT.Report:RefreshIfShown()
end

function Raffle:CanChangeTickets(r)
    if r.draw then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_WINNERS_OF_ARE_ALREADY_DRAWN), self:Name(r))
        return false
    end
    return true
end

function Raffle:AddTickets(r, who, n, why)
    if not self:CanChangeTickets(r) then return end
    local new = (r.adjust[who] or 0) + n
    r.adjust[who] = new ~= 0 and new or nil
    -- when, for numbering by time
    if r.hand then
        table.insert(r.hand, { ts = GetTimeStamp(), who = who, n = n })
    end
    local text = string.format("%s %d %s by hand", n > 0 and "added" or "removed", math.abs(n), math.abs(n) == 1 and "ticket" or "tickets")
    if why and why ~= "" then text = text .. ": " .. why end
    self:Change(r, who, text)
    U.Print("%s: %s %s.", self:Tag(r), who, text)
    if n > 0 then self:ConfirmSoon() end
end

-- Asks how many tickets to add or remove by hand, then does it. Removing never takes more
-- than the person has.
function Raffle:AskTickets(r, who, add, why)
    if not self:CanChangeTickets(r) then return end
    local buyer = self:GetTally(r).byName[who]
    local has = buyer and buyer.tickets or 0
    local now = string.format(GetString(has == 1 and SI_FURYSGUILDTOOLSET_HAS_NOW_1_TICKET or SI_FURYSGUILDTOOLSET_HAS_NOW_N_TICKETS), who,
        has)
    if add then
        GT.Actions.AskNumber(GetString(SI_FURYSGUILDTOOLSET_ADD_RAFFLE_TICKETS),
            string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT), who, now), function(n)
            self:AddTickets(r, who, n, why)
        end)
    else
        GT.Actions.AskNumber(GetString(SI_FURYSGUILDTOOLSET_REMOVE_RAFFLE_TICKETS),
            string.format(GetString(SI_FURYSGUILDTOOLSET_HOW_MANY_TICKETS_DO_YOU_WANT_2), who, now), function(n)
            local current = self:GetTally(r).byName[who]
            local most = current and current.tickets or 0
            if most == 0 then return end
            self:AddTickets(r, who, -math.min(n, most))
        end)
    end
end

function Raffle:SetExcluded(r, who, on)
    if not self:CanChangeTickets(r) then return end
    r.excluded[who] = on or nil
    self:Change(r, who, on and "left out of the draw" or "put back in the draw")
end

function Raffle:ResetHand(r, who)
    if not self:CanChangeTickets(r) then return end
    r.adjust[who], r.excluded[who] = nil, nil
    self:Change(r, who, "hand changes undone")
end

-- For the other raffle files.
Raffle.HeldText = HeldText
