-- TradesReading: the reading of the Trades page, a job of steps: it reads the player's journal (facts/Journal: his
-- purchases, sales and listings, newest day first) and his lists of listings (facts/Own) into a Matching holder,
-- matches them into the things he traded (Matching), keeps the rows the view and the filters name, puts them in
-- the order asked and hands them over, with the When choice's count "<rows shown> of <rows the view and words keep
-- at any time>". A row is a slot of the holder: a number. The last holder matched whole is kept: a reading that
-- begins while the journal and his lists are as they were (Journal.Changes, Own.Changes), the Keep setting is the
-- same, no listing it holds has reached its end since (the one place a match reads the clock: Matching's EXPIRED)
-- and the room is open (work/Room; little room lets it go at once) takes it up at its ranks, filter and sort, with the clock of now; any other
-- matches anew and lets the kept one go (James, 2026-12-18, of the page taking about 5 s at every opening and every
-- filter: "it was also just kind of slow viewing the trades page in general"). One line when a reading ends:
-- `reading: trades: <view>: read P purchase(s), S sale(s), L listing(s) (N on his lists now); R row(s) in T ms,
-- matched anew | its match kept; K purchase(s) split into J lot(s); lots' units sum to their purchase's in W of P`
-- (Matching.Lots: W short of P is a purchase whose lots hold more or fewer units than it has, an allotment past its
-- cap; which purchase a unit is put to, it cannot see).
--
--   TradesReading.Start(ask, rows) -> cancel      the view's read (ui/Views.lua): ask.sort, ask.order,
--                                   ask.filters (show: a SHOWS id; when: a SPANS id), ask.words
--   TradesReading.Left()            the page was left. The match kept is let go off the page as the journal or his lists change,
--                                   since no reading could take it up again, and KEPT_MS after he left: five thousand
--                                   records are over four megabytes of the console's
--   TradesReading.Current() -> M    the holder of the reading on show (Matching's arrays, M.show the view, M.done
--                                   true once matched), nil with none. The page asked again, its rows stand on the holder
--                                   before until the new ones land (where the room is open for the two)
--   TradesReading.SHOWS             the views by id: all (each lot he traded), purchases, sales, listings (on
--                                   the market now), cancelled
--   TradesReading.Lot(M, row)       what the row is: in All Trades its lot (Matching.LOT: a purchase's held units,
--                                   a sale or listing with the units it drew, a thing he never bought), in
--                                   Purchases Matching.LOT.THING (the purchase's thing), else nil (a record)
--   TradesReading.State(M, row), When(M, row), Guild(M, row)
--                                   what the row's cells say, as numbers: its state (Matching.STATE), and the
--                                   time and guild of the row's own step: a sale's, a listing's (when it went up;
--                                   once he was seen taking it down, or it ran out, then: Matching.Stepped), a
--                                   held lot's purchase; of a thing in one row (one never bought; a purchase in
--                                   Purchases) its latest step's
--   TradesReading.Mailed(M, row) -> true or false   whether the sale the row's state speaks of is known from its
--                                   mail alone, the guild's history not having told it yet (capture/SaleMail): the
--                                   Trades page's Pending
--   TradesReading.Figures(M, row) -> each, units, cost, profit, money
--                                   the row's price for one (the price its state speaks of: what he paid, what it
--                                   is or was listed at, what it sold for; in Purchases what he paid, in the other
--                                   views the record's own), its units, what those units cost him (0: not bought
--                                   here), the profit (signed; nil where none can be said: made where sold, else
--                                   what it would make, at the listed price after fees for units on the market, at
--                                   the Fair Price now for units with him) and the state of its money (Money)
--   TradesReading.Money(M, row)     the state of the row's money by its state (Colours.MADE, LISTED, HELD): made
--                                   once Flipped or Sold, listed while Relisted or Listed, else held
--   TradesReading.Pending(M, purchase) -> gold   what a purchase's units not sold would make, after fees and less
--                                   their cost: on the market at their listings' price, with him at the Fair Price;
--                                   nil where some are with him and the item has no Fair Price
--   TradesReading.FairNow(M, slot) -> gold        the item's Fair Price for one now (Figures.Of, the kind's
--                                   level), asked once an item and kind a reading; 0 none. An item too heavy to make in
--                                   one frame (Readings.Long) reads 0 until it is made (engine/Later), and its rows are
--                                   drawn again then; an order by profit or return waits for it, a share of each frame
--   TradesReading.GuildName(M, guildId) -> text   the guild's name: the trader's as the facts keep it, else
--                                   the game's for one of his guilds; "" none. Once a guild a reading
--   TradesReading.SPANS            seconds of each When option by its id ("any": nil)
--   TradesReading.ROOM_MB          the room asked of Room before a reading begins; refused, none begins
local GM = GuildMarket
local Clock = GM.Clock
local Events = GM.Events
local Text = GM.Text
local Log = GM.Log
local Work = GM.Work
local Room = GM.Room
local Settings = GM.Settings
local Saved = GM.Saved
local Items = GM.Items
local Names = GM.Names
local Journal = GM.Journal
local Own = GM.Own
local Traders = GM.Traders
local Trades = GM.Trades
local Listed = GM.Listed
local GuildHistory = GM.GuildHistory
local Figures = GM.Figures
local Readings = GM.Readings
local Rows = GM.Rows
local Later = GM.Later
local Deal = GM.Deal
local Colours = GM.Colours
local Matching = GM.Matching
local Signal = GM.Signal

local TradesReading = {}

TradesReading.ROOM_MB = 4
TradesReading.SPANS = { day = 86400, days3 = 3 * 86400, days7 = 7 * 86400, days30 = 30 * 86400 }
TradesReading.SHOWS = { all = true, purchases = true, sales = true, listings = true, cancelled = true }

local BOUGHT, SOLD, LISTED = Matching.BOUGHT, Matching.SOLD, Matching.LISTED
local ST = Matching.STATE
local LOT = Matching.LOT
local NONE = -2 ^ 52
local KINDS = 8100
local min, sort, lower = math.min, table.sort, string.lower
local Round = Text.Round
local MONEY = { [ST.BOUGHT] = Colours.HELD, [ST.RELISTED] = Colours.LISTED, [ST.FLIPPED] = Colours.MADE,
  [ST.LISTED] = Colours.LISTED, [ST.SOLD] = Colours.MADE, [ST.CANCELLED] = Colours.HELD, [ST.EXPIRED] = Colours.HELD }

local current = nil
-- The last holder matched whole, with what it was matched from: Journal.Changes, Own.Changes, the Keep setting, the
-- earliest end after its clock of a listing it holds (math.huge none), and the reading's counts for its line.
local kept = nil
local KEPT_MS = 900000           -- as long as a guild's Sales keeps its rows for his way back (features/scans/GuildSold)
local old, oldOff = Events.Timer("trades: the match kept is old", function()
  kept = nil
end)
local scratch = {}               -- Names.Match's answer, the guilds of Own, the names sorted for a rank
local names = {}
local sortKey, sortDown, sortTime, sortFamily = nil, true, nil, nil

function TradesReading.Current()
  return current
end

function TradesReading.Lot(M, row)
  if M.show == "all" then
    return M.lot[row]
  end
  return M.show == "purchases" and LOT.THING or nil
end

-- A thing's state (a purchase's in Purchases, one never bought in All Trades); a held lot Bought; a record's own
-- half of it (a lot drawn, and every row of the other views): a sale Flipped where a purchase of his covered it,
-- else Sold; a listing on the market Relisted where a purchase covered it, else Listed; a listing taken down
-- Cancelled.
function TradesReading.State(M, row)
  local lot = TradesReading.Lot(M, row)
  if lot == LOT.THING then
    return M.state[row]
  elseif lot == LOT.HELD then
    return ST.BOUGHT
  elseif M.sort[row] == SOLD then
    return M.covered[row] > 0 and ST.FLIPPED or ST.SOLD
  elseif M.listing[row] == ST.LISTED then
    return M.covered[row] > 0 and ST.RELISTED or ST.LISTED
  end
  return M.listing[row]
end

function TradesReading.Mailed(M, row)
  local slot = TradesReading.Lot(M, row) == LOT.THING and M.shown[row] or row
  return M.sort[slot] == SOLD and M.mailed[slot] == true
end

function TradesReading.Money(M, row)
  return MONEY[TradesReading.State(M, row)]
end

-- A thing in one row (one he never bought; a purchase in Purchases): its latest step's time. Every other row its
-- own record's: a sale's, a listing's, and a held lot's purchase, so a lot keeps its place when another lot of its
-- purchase is listed or sold after it (LOG 100940, 100962: a stack of 10 he bought, 9 sold over the week; the last
-- one's listing dated all ten rows "now"). A listing off the market is dated by its end where that is known (LOG
-- 110067 to 110336: the listings he took down that hour stood in Cancelled at the days they had gone up).
function TradesReading.When(M, row)
  return TradesReading.Lot(M, row) == LOT.THING and M.last[row] or Matching.Stepped(M, row)
end

function TradesReading.Guild(M, row)
  return TradesReading.Lot(M, row) == LOT.THING and M.lastGuild[row] or M.guild[row]
end

-- What units of a purchase not sold would make: those on the market at their listings' price after fees, the rest
-- at the Fair Price now; nil where some are with him and the item has no Fair Price.
function TradesReading.Pending(M, h)
  local keep = M.keep
  local paid, gain = M.paid[h], 0
  local k = M.linkFirst[h]
  while k ~= 0 do
    local l, c = M.kRec[k], M.kUnits[k]
    if M.sort[l] == LISTED and M.listing[l] == ST.LISTED and c > 0 then
      gain = gain + Deal.Net(M.price[l] * c / M.units[l], keep) - paid * c
    end
    k = M.kNext[k]
  end
  local rest = M.units[h] - M.sold[h] - M.up[h]
  if rest > 0 then
    local fair = TradesReading.FairNow(M, h)
    if fair <= 0 then
      return nil
    end
    gain = gain + Deal.Net(fair * rest, keep) - paid * rest
  end
  return gain
end

-- A purchase's thing: its units, their cost, the profit made on those sold and what the rest would make.
local function Bought(M, h)
  local units = M.units[h]
  local cost = Round(M.paid[h] * units)
  local made = M.sold[h] > 0 and M.profit[h] or 0
  if M.sold[h] >= units then
    return units, cost, made
  end
  local pending = TradesReading.Pending(M, h)
  return units, cost, pending and Round(made + pending) or nil
end

local function EachOf(M, slot)
  return M.price[slot] / M.units[slot]
end

-- A held lot: its units with him, their cost, what they would make at the Fair Price now.
local function Held(M, p)
  local held, paid = Matching.Held(M, p), M.paid[p]
  local fair = TradesReading.FairNow(M, p)
  return paid, held, Round(paid * held), fair > 0 and Round(Deal.Net(fair * held, M.keep) - paid * held) or nil
end

local function Of(M, row)
  local sort, keep = M.sort[row], M.keep
  local lot = TradesReading.Lot(M, row)
  if lot == LOT.HELD then
    return Held(M, row)
  elseif lot == LOT.THING then
    if sort == BOUGHT then
      local units, cost, profit = Bought(M, row)
      return M.paid[row], units, cost, profit
    end
    local shown, state = M.shown[row], M.state[row]
    if state == ST.SOLD then
      return EachOf(M, shown), M.units[shown], 0, M.sort[shown] == SOLD and M.net[shown] or nil
    elseif state == ST.LISTED then
      return EachOf(M, shown), M.units[shown], 0, Deal.Net(M.price[shown], keep)
    end
    return EachOf(M, shown), M.units[shown], 0, nil
  elseif sort == SOLD then
    if M.covered[row] > 0 then
      return EachOf(M, row), M.units[row], M.cost[row], M.profit[row]
    end
    return EachOf(M, row), M.units[row], 0, M.net[row]
  end
  local c = M.covered[row]
  if c == 0 then
    return EachOf(M, row), M.units[row], 0, M.listing[row] == ST.LISTED and Deal.Net(M.price[row], keep) or nil
  end
  local cost = Round(M.paid[row] * c)
  if M.listing[row] == ST.LISTED then
    return EachOf(M, row), M.units[row], cost, Deal.Net(M.price[row] * c / M.units[row], keep) - cost
  end
  local fair = TradesReading.FairNow(M, row)
  return EachOf(M, row), M.units[row], cost, fair > 0 and Deal.Net(fair * c, keep) - cost or nil
end

function TradesReading.Figures(M, row)
  local each, units, cost, profit = Of(M, row)
  return each, units, cost, profit, TradesReading.Money(M, row)
end

local function PriceKey(M, row)
  return (TradesReading.Figures(M, row))
end

local function ProfitKey(M, row)
  local _, _, _, profit = TradesReading.Figures(M, row)
  return profit
end

local function ReturnKey(M, row)
  local _, _, cost, profit = TradesReading.Figures(M, row)
  return cost > 0 and profit and Deal.Return(profit, cost) or nil
end

-- A slot's Fair Price of the item just made (its record F), kept for the reading.
local function Take(M, slot, F)
  local item, kind = M.item[slot], M.kind[slot]
  local fair = kind > 0 and Figures.Level(Figures.Kind(kind)) or F.price
  M.fairNow[item * KINDS + kind] = fair
  return fair
end

-- The heavy items the rows drawn ask for: by item, the slots that wait for it.
local wanted = {}
local heavy = Later.New("a Fair Price on Trades", function(item, F)
  local M, slots = current, wanted[item]
  wanted[item] = nil
  for slot in pairs(slots and M and slots or {}) do
    Take(M, slot, F)
    M.rows:Changed(slot)
  end
end)
-- While a reading puts its rows in order: the slot whose heavy item a figure just asked for lacked, else nil (`ordering`).
local ordering, lacked = false, nil

function TradesReading.FairNow(M, slot)
  local item = M.item[slot]
  local fair = M.fairNow[item * KINDS + M.kind[slot]]
  if fair then
    return fair
  elseif not Readings.Long(item) then
    return Take(M, slot, Figures.Of(item, M.now))
  elseif ordering then
    lacked = slot
    return 0
  end
  local slots = wanted[item] or {}
  wanted[item] = slots
  slots[slot] = true
  Later.Ask(heavy, item)
  return 0
end

function TradesReading.GuildName(M, guildId)
  local name = M.guildName[guildId]
  if name == nil then
    local trader = Traders.Number(guildId)
    if trader then
      local _, said = Traders.Guild(trader)
      name = said
    end
    name = name or GuildHistory.Name(guildId) or ""
    M.guildName[guildId] = name
  end
  return name
end

-- Whether the view keeps the row (the words and When aside).
local function Shown(M, slot)
  local show, kind = M.show, M.sort[slot]
  if show == "all" then
    return M.lot[slot] ~= 0
  elseif show == "purchases" then
    return kind == BOUGHT
  elseif show == "sales" then
    return kind == SOLD
  elseif show == "listings" then
    return kind == LISTED and M.listing[slot] == ST.LISTED
  end
  return kind == LISTED and M.listing[slot] == ST.CANCELLED
end

local function ReadJournal(job, deadline)
  local M = job.M
  while job.day >= job.lastDay do
    local n = Journal.Open(job.day)
    local i = job.i
    while i <= n do
      local kind, guildId, item, itemKind, units, price, time, event, fair, live = Journal.Read(i)
      local into = Items.Into(item)
      local taken = kind == LISTED and event > 0 and Saved.OfMinutes(event) or 0
      Matching.Add(M, kind, guildId, into, into == item and itemKind or 0, units, price, time, fair, live, taken)
      job.read[kind] = job.read[kind] + 1
      i = i + 1
      if Clock.Ms() >= deadline then
        job.i = i
        return false
      end
    end
    job.day, job.i = job.day - 1, 1
  end
  return true
end

local function ReadListings(job)
  local M = job.M
  local guilds = scratch
  for g = 1, Own.Guilds(guilds) do
    local guildId = guilds[g]
    Matching.ListRead(M, guildId, Own.At(guildId))
    for i = 1, Own.Open(guildId) do
      local item, kind, stack, price, ends = Own.Read(i)
      local into = Items.Into(item)
      Matching.Standing(M, guildId, into, into == item and kind or 0, stack, price, ends)
      job.standing = job.standing + 1
    end
  end
  return true
end

local function MatchAll(job, deadline)
  return Matching.Step(job.M, job.keep, deadline)
end

-- The match is whole: kept, with the earliest end after its clock of a listing it holds.
local function Kept(job)
  local M = job.M
  local ends = math.huge
  Matching.Slim(M)
  for slot = 1, M.n do
    local e = M.sort[slot] == LISTED and M.ends[slot] or nil
    if e and e > M.now and e < ends then
      ends = e
    end
  end
  kept = { M = M, journal = job.journal, own = job.own, keep = job.keep, ends = ends, read = job.read,
    standing = job.standing }
  return true
end

-- Name or guild order as a rank by number: the names lowered, sorted once a reading.
local function ByName(a, b)
  local x, y = names[a], names[b]
  if x ~= y then
    return x < y
  end
  return a < b
end

local function Ranks(job)
  if job.sort ~= "name" and job.sort ~= "guild" then
    return true
  end
  local M, list, n = job.M, scratch, 0
  for k in pairs(names) do
    names[k] = nil
  end
  for slot = 1, M.n do
    local key = job.sort == "name" and M.item[slot] or TradesReading.Guild(M, slot)
    if names[key] == nil then
      n = n + 1
      list[n] = key
      names[key] = lower(job.sort == "name" and (Items.Name(key) or "") or TradesReading.GuildName(M, key))
    end
  end
  for i = n + 1, #list do
    list[i] = nil
  end
  sort(list, ByName)
  job.rank = {}
  for i = 1, n do
    job.rank[list[i]] = i
  end
  return true
end

local KEYS = {
  when = TradesReading.When,
  name = function(M, slot, job) return job.rank[M.item[slot]] end,
  guild = function(M, slot, job) return job.rank[TradesReading.Guild(M, slot)] end,
  state = TradesReading.State,
  price = PriceKey,
  profit = ProfitKey,
  percent = ReturnKey,
}

-- The orders a Fair Price has a part in.
local FAIR = { profit = true, percent = true }

-- The figure a slot is ordered by; nothing where a heavy item it rests on was not made by the deadline.
local function KeyOf(job, slot, deadline)
  local M = job.M
  local key = KEYS[job.sort] or KEYS.when
  job.midway = false
  while true do
    ordering, lacked = true, nil
    local value = key(M, slot, job)
    ordering = false
    if not lacked or not FAIR[job.sort] then
      return value or NONE
    end
    local F = Figures.Of(M.item[lacked], M.now, deadline)
    if not F then
      job.midway = true
      return nil
    end
    Take(M, lacked, F)
  end
end

local function Filter(job, deadline)
  local M = job.M
  local slot = job.at
  while slot <= M.n do
    if Shown(M, slot) and (not job.words or job.words[M.item[slot]]) then
      local within = not job.since or TradesReading.When(M, slot) >= job.since
      local value = within and KeyOf(job, slot, deadline)
      if value == nil then
        job.at = slot
        return false
      end
      job.all = job.all + 1
      if within then
        job.m = job.m + 1
        job.order[job.m] = slot
        job.key[slot] = value
        job.when[slot] = TradesReading.When(M, slot)
        job.family[slot] = TradesReading.Lot(M, slot) and M.head[slot] or slot
      end
    end
    slot = slot + 1
    if Clock.Ms() >= deadline then
      job.at = slot
      return false
    end
  end
  job.at = 1
  return true
end

local function Before(x, y)
  local kx, ky = sortKey[x], sortKey[y]
  if kx ~= ky then
    if kx == NONE then return false end
    if ky == NONE then return true end
    if sortDown then return kx > ky end
    return kx < ky
  end
  local tx, ty = sortTime[x], sortTime[y]
  if tx ~= ty then
    return tx > ty
  end
  tx, ty = sortFamily[x], sortFamily[y]
  if tx ~= ty then
    return tx < ty
  end
  return x < y
end

-- A merge sort that stops at its deadline and goes on where it stopped: runs of `width` merged in pairs.
local function SortStep(job, deadline)
  sortKey, sortDown, sortTime, sortFamily = job.key, job.down, job.when, job.family
  local m = job.m
  while job.width < m do
    local width, a, b = job.width, job.order, job.spare
    while job.lo <= m do
      local lo = job.lo
      local mid, hi = min(lo + width - 1, m), min(lo + 2 * width - 1, m)
      local i, j, k = job.mi, job.mj, job.mk
      if k == 0 then
        i, j, k = lo, mid + 1, lo
      end
      while k <= hi do
        if i <= mid and (j > hi or not Before(a[j], a[i])) then
          b[k], i = a[i], i + 1
        else
          b[k], j = a[j], j + 1
        end
        k = k + 1
        if Clock.Ms() >= deadline then
          job.mi, job.mj, job.mk = i, j, k
          return false
        end
      end
      job.mi, job.mj, job.mk = 0, 0, 0
      job.lo = lo + 2 * width
    end
    job.order, job.spare = b, a
    job.width, job.lo = width * 2, 1
  end
  return true
end

-- No row waits for a heavy item any more: another reading begins, or the page goes. (A figure that threw left `ordering` on.)
local function Forget()
  ordering = false
  Later.Clear(heavy)
  for item in pairs(wanted) do
    wanted[item] = nil
  end
end

-- What a row on show is numbered in the holder just matched: the record of its very terms (Rows.Like).
local TERMS = { "sort", "guild", "item", "units", "price", "time" }

local function Same(from, into)
  return function(row)
    return Rows.Like(from, row, into, into.n, TERMS)
  end
end

local function Hand(job, deadline)
  local rows, at = job.rows, job.at
  while at <= job.m do
    rows:Add(job.order[at])
    at = at + 1
    if Clock.Ms() >= deadline then
      job.at = at
      return false
    end
  end
  if current ~= job.M then                -- (the page asked again: its rows stood on the holder before until now)
    rows:Same(Same(current, job.M))
    Forget()                              -- (the rows that waited for a heavy item are that holder's)
    current = job.M
  end
  rows:Counted("when", Text.Count(job.m) .. " of " .. Text.Count(job.all))
  rows:Final()
  job.progress = 1
  -- (the rows are the table's now; what put them in order goes with them)
  job.order, job.spare, job.key, job.when, job.family = nil, nil, nil, nil, nil
  sortKey, sortTime, sortFamily = nil, nil, nil
  local split, lots, summed, purchases = Matching.Lots(job.M)
  Log.Add("reading R01", "trades: %s: read %s purchase(s), %s sale(s), %s listing(s) (%s on his lists now); %s row(s) in "
    .. "%s ms, %s; %s purchase(s) split into %s lot(s); lots' units sum to their purchase's in %s of %s", job.M.show,
    job.read[BOUGHT], job.read[SOLD], job.read[LISTED], job.standing, job.m, Text.Whole(Clock.Ms() - job.began),
    job.reused and "its match kept" or "matched anew", split, lots, summed, purchases)
  return true
end

local PHASES = { ReadJournal, ReadListings, MatchAll, Kept, Ranks, Filter, SortStep, Hand }
local RANKS = 5                         -- the phase a reading from the kept match begins at

local function Step(job, deadline)
  if not job.rows:Live() then
    return true
  end
  while true do
    if not PHASES[job.phase](job, deadline) then
      return false
    end
    job.phase = job.phase + 1
    job.progress = job.phase / (#PHASES + 1)
    if job.phase > #PHASES then
      return true
    end
    if Clock.Ms() >= deadline then
      return false
    end
  end
end

local function Words(text)
  if text == nil or text == "" then
    return nil
  end
  local set, list = {}, scratch
  local n = Names.Match(text, list)
  for i = 1, n do
    set[Items.Into(list[i])] = true
  end
  return set
end

-- The kept match where it still holds at `now` for that Keep setting; nil (and let go) where it does not.
local function Reusable(now, keep)
  if kept and (kept.journal ~= Journal.Changes() or kept.own ~= Own.Changes() or kept.keep ~= keep
      or now >= kept.ends or Room.Look() ~= Room.OPEN) then
    kept = nil
  end
  return kept
end

-- (Little room: the kept match is let go at once, not at the page's next reading.)
Signal.On("room changed", function(room)
  if room ~= Room.OPEN then
    kept = nil
  end
end)

-- The journal or his lists changed off the page: the match kept is of before.
local function Changed()
  if kept and not current and (kept.journal ~= Journal.Changes() or kept.own ~= Own.Changes()) then
    kept = nil
  end
end
for _, signal in ipairs({ Trades.KEPT, "own listings read", "own listing posted", "own listing cancelled", "own listing sold",
  "item folded" }) do
  Signal.On(signal, Changed)
end

function TradesReading.Left()
  Changed()
  if Room.Look() ~= Room.OPEN then
    kept = nil
  end
  if kept then
    old(KEPT_MS)
  end
end

function TradesReading.Start(ask, rows)
  oldOff()
  local newest = Journal.Newest()
  local now, keep = Clock.Seconds(), Settings.Get("keep")
  local reuse = newest and Reusable(now, keep)
  if not reuse then
    kept = nil                          -- (let go before the room is asked for a new one)
  end
  if not newest or not Room.For(TradesReading.ROOM_MB) then
    current = nil
    rows:Final()
    return nil
  end
  local filters = ask.filters or {}
  local M = reuse and reuse.M or Matching.New(now, Listed.RUN_S, Trades.LIST_MATCH_S)
  M.now, M.fairNow, M.guildName, M.keep = now, {}, {}, keep
  M.rows = rows
  Forget()
  M.show = TradesReading.SHOWS[filters.show] and filters.show or "all"
  if not (ask.kept and current and current.done and Room.Look() == Room.OPEN) then
    current = M
  end
  local span = TradesReading.SPANS[filters.when]
  local job = { name = "trades reading", label = "Trades", rank = Work.SCREEN, step = Step, progress = 0,
    M = M, rows = rows, keep = M.keep, sort = ask.sort or "when", down = ask.order ~= "up",
    since = span and M.now - span or nil, words = Words(ask.words), phase = reuse and RANKS or 1, began = Clock.Ms(),
    day = newest, lastDay = newest - Journal.DAYS - 1, i = 1, at = 1, read = reuse and reuse.read or { 0, 0, 0 },
    standing = reuse and reuse.standing or 0, reused = reuse ~= nil, journal = Journal.Changes(), own = Own.Changes(),
    m = 0, all = 0, order = {}, spare = {}, key = {}, when = {}, family = {}, width = 1, lo = 1, mi = 0, mj = 0, mk = 0 }
  Work.Add(job)
  return function(again)
    Work.Cancel(job)
    Forget()
    if not again then
      current = nil
    end
  end
end

GM.TradesReading = TradesReading
