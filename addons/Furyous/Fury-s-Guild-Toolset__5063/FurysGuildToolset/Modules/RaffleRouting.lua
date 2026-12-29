-- Raffle, payments: which raffle a payment is for, the Unassigned list, and warnings when two raffles
-- can't tell their payments apart.

local GT = FurysGuildToolset
local U = GT.Util
local Raffle = GT.Raffle

local COLLIDE_TICKETS = 100       -- warn when two prices share a multiple at or below this many tickets

local function Keyword(r)
    return zo_strlower(zo_strtrim(r.mailSubject or ""))
end

local function HasKeyword(r, subject)
    local word = Keyword(r)
    return word ~= "" and zo_strlower(subject or ""):find(word, 1, true) ~= nil
end

-- Raffles selling when the payment arrived that take this kind of payment.
function Raffle:Candidates(d)
    local list = {}
    if not d.who or d.who == "" then return list end
    for _, r in ipairs(self.sv.raffles) do
        local start, finish = self:StartTime(r), self:EndTime(r)
        local live = start and d.ts >= start and d.ts < finish
        local fits = d.src == "mail" and r.useMail or d.src ~= "mail" and r.useBank and r.guildId ~= 0 and d.g == r.guildId
        if live and fits then list[#list + 1] = r end
    end
    return list
end

local function NameList(self, list)
    local names = {}
    for _, r in ipairs(list) do names[#names + 1] = self:Name(r) end
    return table.concat(names, GetString(SI_LIST_AND_SEPARATOR))
end

-- The raffle a payment counts for, or nil. The second result says why it's unclear, when it
-- is (it then belongs on the Unassigned list); the third is "hand", "locked" or "ignored"
-- when the choice was made by hand or by a draw.
function Raffle:Route(d)
    local key = Raffle.SeenKey(d)
    local hand = self.sv.assign[key]
    if hand == "ignore" then return nil, nil, "ignored" end
    if hand then return self:ById(hand), nil, "hand" end   -- nil: its raffle was put away
    local locked = self.sv.locked[key]
    if locked then return self:ById(locked), nil, "locked" end
    local candidates = self:Candidates(d)
    -- A payment first seen after a raffle's winners were drawn (sales ended early with End and draw
    -- now, or the history or mail came in late) is not added to that raffle, which would hand out
    -- tickets after the draw. It goes on the Unassigned list instead.
    local late
    for i = #candidates, 1, -1 do
        local r = candidates[i]
        if r.draw and (d.got or 0) > r.draw.ts then
            if not (d.src == "mail" and Keyword(r) ~= "" and not HasKeyword(r, d.subj)) then late = r end
            table.remove(candidates, i)
        end
    end
    if #candidates == 0 then
        if late then
            return nil, zo_strformat(GetString(SI_FURYSGUILDTOOLSET_RAFFLE_PAID_AFTER_DRAW), self:Name(late))
        end
        return nil
    end
    if #candidates == 1 then
        -- Only one raffle could take it: as before 1.9.0, any amount counts, and a mail counts
        -- when the subject has the raffle's keyword (or it has none).
        local r = candidates[1]
        if d.src == "mail" and Keyword(r) ~= "" and not HasKeyword(r, d.subj) then return nil end
        return r
    end
    local hits = {}
    for _, r in ipairs(candidates) do
        if d.src == "mail" then
            if HasKeyword(r, d.subj) then hits[#hits + 1] = r end
        elseif d.amt % math.max(1, r.price) == 0 then
            hits[#hits + 1] = r
        end
    end
    if #hits == 1 then return hits[1] end
    if d.src == "mail" then
        if #hits == 0 then return nil, GetString(SI_FURYSGUILDTOOLSET_NO_RAFFLE_S_KEYWORD_IS_IN) end
        return nil, string.format(GetString(SI_FURYSGUILDTOOLSET_THE_SUBJECT_HAS_THE_KEYWORDS_OF_RAFFLES), NameList(self, hits))
    end
    if #hits == 0 then return nil, GetString(SI_FURYSGUILDTOOLSET_NOT_A_MULTIPLE_OF_ANY_RAFFLE) end
    return nil, string.format(GetString(SI_FURYSGUILDTOOLSET_A_MULTIPLE_OF_THE_PRICES_OF_RAFFLES), NameList(self, hits))
end

local function FlowOrder(a, b)
    if a.at ~= b.at then return a.at < b.at end
    if a.mail ~= b.mail then return a.mail end   -- at the same second the mail comes first
    return a.i < b.i
end

-- Every payment, routed once: { byRaffle = { [id] = { d, ... } }, unclear = { { d =, why =, candidates =, how =, r = } },
-- passed = { [d] = gold of this deposit that buys no tickets }, owed = mailed gold you still hold }
-- unclear holds the payments still to decide and those decided by hand (to undo).
function Raffle:Routing()
    if self.routing then return self.routing end
    local byRaffle, unclear, open = {}, {}, 0
    local me = zo_strlower(GetDisplayName())
    local flow = {}
    for i, d in ipairs(self.sv.deposits) do
        local r, why, how = self:Route(d)
        if r then
            byRaffle[r.id] = byRaffle[r.id] or {}
            table.insert(byRaffle[r.id], d)
        end
        local pass = r and r.passMail
        if pass and d.src == "mail" then
            flow[#flow + 1] = { d = d, at = d.got or d.ts, mail = true, i = i }
        elseif pass and zo_strlower(d.who) == me then
            flow[#flow + 1] = { d = d, at = d.ts, mail = false, i = i }
        end
        if why then open = open + 1 end
        if why or how == "hand" or how == "ignored" then
            unclear[#unclear + 1] = { d = d, why = why, how = how, r = r, candidates = self:Candidates(d) }
        end
    end
    table.sort(flow, FlowOrder)
    local passed, owed = {}, 0
    for _, f in ipairs(flow) do
        if f.mail then
            owed = owed + f.d.amt
        elseif owed > 0 then
            local part = math.min(owed, f.d.amt)
            passed[f.d] = part
            owed = owed - part
        end
    end
    self.routing = { byRaffle = byRaffle, unclear = unclear, open = open, passed = passed, owed = owed }
    return self.routing
end

-- The gold of a payment that buys tickets: all of it, except the part of your own bank deposit
-- that only passes mailed ticket gold on to the bank.
function Raffle:Counted(d)
    return d.amt - (self:Routing().passed[d] or 0)
end

-- Payments still on the Unassigned list that this raffle (or any raffle, without r) could take.
local function Holds(list, item)
    for _, x in ipairs(list) do
        if x == item then return true end
    end
    return false
end

function Raffle:OpenUnclear(r)
    local count = 0
    for _, u in ipairs(self:Routing().unclear) do
        if u.why and (not r or Holds(u.candidates, r)) then count = count + 1 end
    end
    return count
end

function Raffle:Assign(d, value)
    self.sv.assign[Raffle.SeenKey(d)] = value
    self:Dirty()
    GT.Report:RefreshIfShown()
end

-- Warnings when raffles selling at the same time can't tell their payments apart.
function Raffle:Overlaps(a, b)
    local sa, sb = self:StartTime(a), self:StartTime(b)
    if not sa or not sb or a.draw or b.draw then return false end
    return sa < self:EndTime(b) and sb < self:EndTime(a)
end

local function Gcd(a, b)
    while b ~= 0 do a, b = b, a % b end
    return a
end

-- Two bank raffles of one guild at the same time: the warning when one deposit can fit both, or nil.
local function PriceWarning(self, r, o)
    if not (r.useBank and o.useBank and r.guildId ~= 0 and r.guildId == o.guildId) then return nil end
    if r.price == o.price then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_HAS_THE_SAME_TICKET_PRICE_SO), self:Name(o))
    end
    local both = math.floor(r.price / Gcd(r.price, o.price)) * o.price
    if both / math.max(r.price, o.price) > COLLIDE_TICKETS then return nil end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_A_DEPOSIT_OF_FITS_THE_PRICES), U.FormatGold(both), self:Name(o))
end

-- Two mail raffles at the same time: the warning when a mail can fit both, or nil.
local function MailWarning(self, r, o)
    if not (r.useMail and o.useMail) then return nil end
    local a, b = Keyword(r), Keyword(o)
    if a == "" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ALSO_TAKES_MAIL_SO_THIS_RAFFLE), self:Name(o))
    end
    if b == "" or not (a:find(b, 1, true) or b:find(a, 1, true)) then return nil end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_KEYWORDS_AND_OVERLAP_SO_MAILS), r.mailSubject, o.mailSubject, self:Name(o))
end

function Raffle:Warnings(r)
    local list = {}
    for _, o in ipairs(self.sv.raffles) do
        if o ~= r and self:Overlaps(r, o) then
            list[#list + 1] = PriceWarning(self, r, o)
            list[#list + 1] = MailWarning(self, r, o)
        end
    end
    return list
end

function Raffle:PrintWarnings(r)
    for _, text in ipairs(self:Warnings(r)) do U.Print("%s: %s", self:Tag(r), text) end
end

-- Another raffle selling at the same time takes this kind of payment too.
function Raffle:Shares(r, mail)
    for _, o in ipairs(self.sv.raffles) do
        if o ~= r and self:Overlaps(r, o) then
            if mail and r.useMail and o.useMail then return true end
            if not mail and r.useBank and o.useBank and r.guildId ~= 0 and r.guildId == o.guildId then
                return true
            end
        end
    end
    return false
end

-- For the other raffle files.
Raffle.COLLIDE_TICKETS, Raffle.Keyword, Raffle.Gcd = COLLIDE_TICKETS, Keyword, Gcd
