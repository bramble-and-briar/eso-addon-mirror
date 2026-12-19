-- SaleCount: the counts a sale model is checked on, made once a UI load and written into the log, so the
-- player's ordinary export (/gm export) carries them (sale-model-vetting.md, decided 5: counts, never a model's
-- answer; the brief's commit 5). At his own guilds' traders a vanished listing's fate is known from the guild's
-- history (engine/ItemFates): those are the labelled cases a model is scored on, on the Mac, from these lines.
-- No figure reads anything here.
--
--   SaleCount.New(now, covers) -> c     a count to step: `covers(guildId, from, to)` as ItemFates takes it
--                                       (capture's HistoryHeld.Covers, handed in by features/diag/SaleChecks)
--   SaleCount.Step(c, deadlineMs) -> finished
--                                       items until the deadline, each read once (its sales, goings, listings);
--                                       past the last, the lines' pieces until the deadline: each line written, and
--                                       every trader's lines walked one trader a piece (ENDS)
--   SaleCount.LINES_MOST                the most lines written, whatever the size of the data
--
-- Every count covers the last SPAN_S (28 days) before `now`. "His traders": the traders of his own guilds
-- (TraderTable's own). Found: a read found it gone (or a stopped scan's range), a sale read from his guild's history
-- ended it, or written by a build before this one ("before": nothing kept beside it). Fate: sold, removed, not
-- known (ItemFates). Age band at vanishing: its age when it went (30 days less its hours left; Traders.AgeBand).
--   sale V01  his traders' vanished listings (not his purchases) by age band: found x fate as sold/removed/unknown,
--             and `rule`, today's rule's chance from the going's own digit summed over the read-found (clear / 9
--             where FREE, else 0: the rule's chance at another guild's trader is the greater of that and the share
--             of the item's sales seen that paid at least its price, which needs the item's whole making and is
--             left out), with `free`, how many of them were FREE
--   sale V02  one line for the read-found and one for the sale-ended: sold/removed/unknown by sign (read-found: the
--             rule's how; sale-ended: its own verdict, or not yet judged), by price band at the other traders
--             (facts/Beside; "not kept" for a going of before), cheaper copies elsewhere (none, some, not kept), and
--             company: alone, or with others of its item gone from its trader in the same read (same `when`), by
--             the same seller only or by another (not known where a seller is not kept)
--   sale V03  the whole reads' lines of every trader in the span by window band (WINDOW_H): how many, their new,
--             went and window hours, how many keep age bands, and the youngest band's before and went; and at his
--             traders, his guilds' sales (not his own) in the span, those inside a line's window (watched hours)
--             and those of them a going matched (ItemFates.Listing)
--   sale V04  one line per trader of his and one for the other traders pooled: by class of item (CLASS: its
--             confirmed sales in the span, his guilds' and not his own: 0, 1 to 3, 4 to 20, over 20) the items'
--             listing-hours there in the span (standing listings and goings, each from its put-up or the span's
--             start to its end, its going or now), vanished listings and confirmed sales; and vanished by price band.
--             Then lines of each trader's youngest-band went/before from its banded lines in the span
--   sale V05  his traders' FREE goings a read found gone, sold/removed/unknown by what became of their cheaper
--             copies (same kind, less for one, at another trader, up before it was found gone and not ended or gone
--             before it was last seen), in its district (TraderTable.DistrictAt at its gap's middle) and elsewhere
--             apart: none; stood (one was still there when it was found gone: still standing and seen at or after
--             then, Still.SeenAt, or found gone itself only after it); unseen (none stood, and one still standing
--             was not seen since); gone (every one found gone too, its gap overlapping this one's). James,
--             2026-12-18: "listings with more expensive copies nearby that were deemed to not sell, versus if that
--             cheaper copy was actually missing"
local GM = GuildMarket
local Log = GM.Log
local Clock = GM.Clock
local Items = GM.Items
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local ItemFates = GM.ItemFates
local Still = GM.Still

local SaleCount = {}

local SPAN_S = 28 * 86400       -- the span every count covers: the 28 days the rule reads sales back over
local RUN_S = 30 * 86400        -- a listing runs 30 days from when it was put up
local WINDOW_H = { 4, 8, 14, 21 }   -- the window bands' upper edges, hours (the design's 3.4 bands of `u`)
local CLASS = { 0, 3, 20 }      -- an item's class by its confirmed sales: 0, 1 to 3, 4 to 20, over 20 (doubt (e))
local LINE_MOST = 1600          -- a line stops here (the library keeps a line of at most 1,900 bytes)
local OWN_MOST = 8              -- his traders given a V04 line each; past it they are pooled with the others
SaleCount.LINES_MOST = 1 + 2 + 1 + (OWN_MOST + 1) + 4 + 1
local RATE_LINES = 4            -- of those, the lines of the traders' young-band rates

local SOLD, REMOVED = ItemFates.SOLD, ItemFates.REMOVED
local BOUGHT, SEARCH, FREE = Goings.BOUGHT, Goings.SEARCH, Goings.FREE
local floor, format, concat = math.floor, string.format, table.concat
local AGES = { "<1d", "1-3d", "3-7d", "7-14d", ">14d" }
local FOUND = { "read", "sale", "before" }
local SIGNS = { "free", "undercut", "relisted", "both", "unjudged" }
local BANDS = { "notkept", "underhalf", "under", "over", "overtwice", "nonestood" }
local CHEAPER = { "nocheaper", "cheaper", "cheapernotkept" }
local COMPANY = { "alone", "sameseller", "otherseller", "notknown" }
local WINDOWS = { "<=4h", "5-8h", "9-14h", "15-21h", ">21h" }
local CLASSES = { "0", "1-3", "4-20", ">20" }
local SHADES = { "none", "stood", "unseen", "gone" }
local NONE, STOOD, UNSEEN, GONE = 1, 2, 3, 4
local OVER = { [NONE] = 0, [GONE] = 1, [UNSEEN] = 2, [STOOD] = 3 }   -- of two copies' shades, the one a going takes

local fates = ItemFates.New()
-- One item's sales and goings, as ItemFates reads them, by slot (made once, filled again for each item).
local S = { n = 0, order = {}, guild = {}, kind = {}, quantity = {}, total = {}, time = {}, own = {}, summed = {} }
local G = { n = 0, order = {}, how = {}, trader = {}, kind = {}, stack = {}, total = {}, time = {}, window = {},
  left = {}, clear = {}, found = {}, seller = {}, band = {}, cheaper = {}, verdict = {} }
-- The item's standing listings for V05 (`item`: whose they are; filled at the item's first FREE going of his).
local L = { item = 0, n = 0, kind = {}, trader = {}, each = {}, put = {}, ends = {}, seen = {} }

local function Zeros(n)
  local t = {}
  for i = 1, n do
    t[i] = 0
  end
  return t
end

function SaleCount.New(now, covers)
  local c = { now = now, from = now - SPAN_S, covers = covers, item = 1, phase = 1, t = 1, out = {}, lines = 0, size = 0,
    slots = {}, own = {}, nOwn = 0,
    m1 = Zeros(45), rule = Zeros(5), free = Zeros(5), m2 = Zeros(2 * 18 * 3), m5 = Zeros(2 * 4 * 3),
    m3 = Zeros(7 * 5), watch = Zeros(3), m4 = Zeros((OWN_MOST + 1) * 18), wFrom = {}, wTo = {}, wN = {} }
  TraderTable.At(now)                 -- (made where it is stale, as every reader of it does)
  local own = select(6, TraderTable.Arrays())
  for t = 1, Traders.Count() do
    if own[t] == 1 then
      c.nOwn = c.nOwn + 1
      c.own[c.nOwn] = t
      c.slots[t] = c.nOwn <= OWN_MOST and c.nOwn or OWN_MOST + 1
      local n = 0
      for i = 1, Traders.Lines(t) do
        local at, window = Traders.Line(t, i)
        n = n + 1
        c.wFrom[t * 64 + n], c.wTo[t * 64 + n] = at - window * 3600, at
      end
      c.wN[t] = n
    end
  end
  return c
end

local function Band(edges, x)
  for b = 1, #edges do
    if x <= edges[b] then
      return b
    end
  end
  return #edges + 1
end

-- The item's sales into S; returns its confirmed sales in the span (his guilds', not his own) and adds those of
-- his traders to V04's confirmed sales by trader (in `bySlot`, the item's class not yet known).
local function FillSales(c, item, bySlot)
  local n, confirmed = 0, 0
  for i = 1, Sales.Open(item) do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    n = n + 1
    S.order[n], S.guild[n], S.kind[n], S.quantity[n], S.total[n], S.time[n] = n, guildId, kind, quantity, price, time
    S.own[n], S.summed[n] = own and 1 or 0, 0
    if time >= c.from and not own then
      confirmed = confirmed + 1
      local t = Traders.Number(guildId)
      local slot = t and c.slots[t]
      if slot then
        bySlot[slot] = (bySlot[slot] or 0) + 1
      end
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    n = n + 1
    S.order[n], S.guild[n], S.kind[n], S.quantity[n], S.total[n], S.time[n] = n, guildId, kind, units, gold, day
    S.own[n], S.summed[n] = 0, 1
    confirmed = confirmed + (day >= c.from and sales or 0)
  end
  S.n = n
  return confirmed
end

local function Newer(a, b)
  return G.time[a] > G.time[b]
end

-- The item's goings into G (newest first in G.order).
local function FillGoings(item)
  local n = Goings.Open(item)
  for i = 1, n do
    local kind, trader, stack, price, when, how, left, window, clear = Goings.Read(i)
    local seller, band, cheaper, ended, verdict = Goings.Signs(i)
    G.order[i], G.kind[i], G.trader[i], G.stack[i], G.total[i], G.time[i] = i, kind, trader, stack, price, when
    G.how[i], G.left[i], G.window[i], G.clear[i] = how > Goings.BOTH and how - SEARCH or how, left, window * 3600, clear
    G.found[i] = not seller and 3 or ended and 2 or 1
    G.seller[i], G.band[i], G.cheaper[i], G.verdict[i] = seller or -1, band or 0, cheaper or -1, verdict or 0
  end
  for i = n + 1, #G.order do
    G.order[i] = nil
  end
  G.n = n
  table.sort(G.order, Newer)
end

-- Its company: alone, with others of its item gone from its trader at the same hour by its seller only, by another,
-- or not known.
local function Company(g)
  local same, other, unknown = false, false, false
  for j = 1, G.n do
    if j ~= g and G.trader[j] == G.trader[g] and G.time[j] == G.time[g] then
      if G.seller[j] <= 0 or G.seller[g] <= 0 then
        unknown = true
      elseif G.seller[j] == G.seller[g] then
        same = true
      else
        other = true
      end
    end
  end
  return other and 3 or unknown and 4 or same and 2 or 1
end

local function Add(t, i, by)
  t[i] = t[i] + by
end

local function FillListings(item)
  local n = 0
  for i = 1, Listings.Open(item) do
    local kind, at, stack, price, ends = Listings.Read(i)
    n = n + 1
    L.kind[n], L.trader[n], L.each[n], L.put[n], L.ends[n] = kind, at, price / stack, ends - RUN_S, ends
    L.seen[n] = Still.SeenAt(at, ends - RUN_S, 0, 0)
  end
  L.n, L.item = n, item
end

-- V05: the shade of going g's cheaper copies in its district and elsewhere (NONE, STOOD, UNSEEN, GONE).
local function Shades(g)
  local kind, trader, each = G.kind[g], G.trader[g], G.total[g] / G.stack[g]
  local to = G.time[g]
  local from = to - G.window[g]
  local mid = to - G.window[g] / 2
  local home = TraderTable.DistrictAt(trader, mid)
  local near, far = NONE, NONE
  for i = 1, L.n + G.n do
    local at, shade
    if i <= L.n then
      if L.kind[i] == kind and L.trader[i] ~= trader and L.each[i] < each and L.put[i] <= to and L.ends[i] >= to then
        at, shade = L.trader[i], L.seen[i] >= to and STOOD or UNSEEN
      end
    else
      local j = i - L.n
      if j ~= g and G.kind[j] == kind and G.trader[j] ~= trader and G.total[j] / G.stack[j] < each
          and G.time[j] + G.left[j] * 3600 - RUN_S <= to and G.time[j] > from then
        at, shade = G.trader[j], G.time[j] - G.window[j] >= to and STOOD or GONE
      end
    end
    if at then
      if home ~= 0 and TraderTable.DistrictAt(at, mid) == home then
        near = OVER[shade] > OVER[near] and shade or near
      else
        far = OVER[shade] > OVER[far] and shade or far
      end
    end
  end
  return near, far
end

-- V01 and V02: one going of his traders in the span.
local function CountOwn(c, g)
  local fate = ItemFates.Of(fates, g) or 3
  local found = G.found[g]
  local age = Traders.AgeBand((720 - G.left[g]) * 3600)
  Add(c.m1, ((found - 1) * 3 + fate - 1) * 5 + age, 1)
  if found == 1 and G.how[g] == FREE then
    Add(c.rule, age, G.clear[g] / 9)
    Add(c.free, age, 1)
    if L.item ~= c.item then
      FillListings(c.item)
    end
    local near, far = Shades(g)
    Add(c.m5, (near - 1) * 3 + fate, 1)
    Add(c.m5, (4 + far - 1) * 3 + fate, 1)
  end
  if found == 3 then
    return
  end
  local base = (found - 1) * 18 * 3 + fate - 3
  local sign = found == 1 and G.how[g] - 1 or (G.verdict[g] == 0 and 5 or G.verdict[g] - 1)
  Add(c.m2, base + sign * 3, 1)
  Add(c.m2, base + (6 + G.band[g]) * 3, 1)
  Add(c.m2, base + (12 + (G.band[g] == 0 and 2 or G.cheaper[g] > 0 and 1 or 0)) * 3, 1)
  Add(c.m2, base + (14 + Company(g)) * 3, 1)
end

-- Hours of [a, b] inside the span.
local function Hours(c, a, b)
  a = a > c.from and a or c.from
  b = b < c.now and b or c.now
  return b > a and (b - a) / 3600 or 0
end

-- V04 of one item: listing-hours, vanished and confirmed sales by trader slot and the item's class.
local function CountItem(c, item, class, bySlot)
  local m4 = c.m4
  for slot = 1, OWN_MOST + 1 do
    Add(m4, (slot - 1) * 18 + class * 3, bySlot[slot] or 0)
    bySlot[slot] = nil
  end
  for i = 1, Listings.Open(item) do
    local _, at, _, _, ends = Listings.Read(i)
    local slot = c.slots[at] or OWN_MOST + 1
    Add(m4, (slot - 1) * 18 + class * 3 - 2, Hours(c, ends - RUN_S, ends))
  end
  for g = 1, G.n do
    local slot = c.slots[G.trader[g]] or OWN_MOST + 1
    if G.how[g] ~= BOUGHT and G.time[g] >= c.from then
      local put = G.time[g] + G.left[g] * 3600 - RUN_S
      Add(m4, (slot - 1) * 18 + class * 3 - 2, Hours(c, put, G.time[g]))
      Add(m4, (slot - 1) * 18 + class * 3 - 1, 1)
      Add(m4, (slot - 1) * 18 + 12 + G.band[g] + 1, 1)
      if slot <= OWN_MOST then
        CountOwn(c, g)
      end
    end
  end
end

-- V03's watched sales: his guilds' sales at his traders in the span, inside a line's window, and matched.
local function CountWatch(c)
  for s = 1, S.n do
    local t = S.summed[s] == 0 and S.own[s] == 0 and S.time[s] >= c.from and Traders.Number(S.guild[s])
    if t and c.slots[t] then
      local inside = false
      for i = 1, c.wN[t] do
        inside = inside or (S.time[s] > c.wFrom[t * 64 + i] and S.time[s] <= c.wTo[t * 64 + i])
      end
      Add(c.watch, 1, 1)
      if inside then
        Add(c.watch, 2, 1)
        Add(c.watch, 3, ItemFates.Listing(fates, s) and 1 or 0)
      end
    end
  end
end

local bySlot = {}

local function Item(c, item)
  local confirmed = FillSales(c, item, bySlot)
  FillGoings(item)
  ItemFates.Settle(fates, S, G, c.covers)
  CountWatch(c)
  CountItem(c, item, Band(CLASS, confirmed), bySlot)
end

-- The lines' parts, joined once a line.
local parts, np = {}, 0

local function Put(text)
  np = np + 1
  parts[np] = text
end

local function N(x)
  return format("%.0f", x)
end

local function Write(code, head)
  local text = head .. concat(parts, " ", 1, np)
  np = 0
  if code == 1 then Log.Add("sale V01", "%s", text)
  elseif code == 2 then Log.Add("sale V02", "%s", text)
  elseif code == 3 then Log.Add("sale V03", "%s", text)
  elseif code == 4 then Log.Add("sale V04", "%s", text)
  else Log.Add("sale V05", "%s", text) end
end

local function Triple(t, i)
  return N(t[i]) .. "/" .. N(t[i + 1]) .. "/" .. N(t[i + 2])
end

local function V01(c)
  for age = 1, 5 do
    local cell = AGES[age] .. ":"
    for found = 1, 3 do
      local at = ((found - 1) * 3) * 5 + age
      cell = cell .. " " .. FOUND[found] .. "=" .. N(c.m1[at]) .. "/" .. N(c.m1[at + 5]) .. "/" .. N(c.m1[at + 10])
    end
    Put(cell .. " rule=" .. format("%.2f", c.rule[age]) .. " free=" .. N(c.free[age]) .. ";")
  end
  Write(1, "his " .. N(c.nOwn) .. " traders, 28 days, vanished (not bought) by age band at vanishing; found=sold/removed/unknown: ")
end

local function V02(c)
  local names = { SIGNS, BANDS, CHEAPER, COMPANY }
  local firsts = { 1, 6, 12, 15 }
  for found = 1, 2 do
    for group = 1, 4 do
      for k = 1, #names[group] do
        if not (found == 1 and group == 1 and k == 5) then
          Put(names[group][k] .. "=" .. Triple(c.m2, ((found - 1) * 18 + firsts[group] + k - 2) * 3 + 1))
        end
      end
    end
    Write(2, (found == 1 and "found gone by a read" or "ended by his guild's sale") .. " at his traders, 28 days, "
      .. "sold/removed/unknown: ")
  end
end

local function V05(c)
  for side = 1, 2 do
    Put(side == 1 and "in its district:" or "elsewhere:")
    for k = 1, 4 do
      Put(SHADES[k] .. "=" .. Triple(c.m5, ((side - 1) * 4 + k - 1) * 3 + 1) .. (k == 4 and side == 1 and ";" or ""))
    end
  end
  Write(5, "his traders' free goings found gone by a read, 28 days, by their cheaper copies (stood: one still there "
    .. "when it was found gone; unseen: one not seen since; gone: every one found gone too, in a gap overlapping its "
    .. "own), sold/removed/unknown: ")
end

-- V03's count of one trader's whole reads' lines in the span (trader c.t); true once every trader is counted.
local function CountLines(c)
  local t = c.t
  if t > Traders.Count() then
    return true
  end
  for i = 1, Traders.Lines(t) do
    local at, window, _, _, went, _, new = Traders.Line(t, i)
    if at >= c.from then
      local base = (Band(WINDOW_H, window) - 1) * 7
      Add(c.m3, base + 1, 1)
      Add(c.m3, base + 2, new)
      Add(c.m3, base + 3, went)
      Add(c.m3, base + 4, window)
      if Traders.Bands(t, i, c.out) then
        Add(c.m3, base + 5, 1)
        Add(c.m3, base + 6, c.out[1])
        Add(c.m3, base + 7, c.out[6])
      end
    end
  end
  c.t = t + 1
  return false
end

local function V03(c)
  for w = 1, 5 do
    local b = (w - 1) * 7
    Put(format("%s: lines=%s new=%s went=%s hours=%s banded=%s young=%s/%s;", WINDOWS[w], N(c.m3[b + 1]),
      N(c.m3[b + 2]), N(c.m3[b + 3]), N(c.m3[b + 4]), N(c.m3[b + 5]), N(c.m3[b + 7]), N(c.m3[b + 6])))
  end
  Put(format("his guilds' sales at his traders: sales=%s watched=%s matched=%s", N(c.watch[1]), N(c.watch[2]),
    N(c.watch[3])))
  Write(3, "whole reads' lines of every trader, 28 days, by window band (young=went/before, under a day), then his "
    .. "guilds' sales at his traders, inside a line's window, matched to a going: ")
  c.t = 1                             -- (Rates walks the traders from the first)
  return true
end

local function V04(c)
  for slot = 1, OWN_MOST + 1 do
    local name = slot <= OWN_MOST and c.own[slot] and ("trader " .. N(c.own[slot])) or (slot > OWN_MOST and "others")
    if name then
      for class = 1, 4 do
        local b = (slot - 1) * 18 + (class - 1) * 3
        Put(format("class %s: hours=%s vanished=%s sales=%s;", CLASSES[class], N(c.m4[b + 1]), N(c.m4[b + 2]),
          N(c.m4[b + 3])))
      end
      for band = 0, 5 do
        Put(BANDS[band + 1] .. "=" .. N(c.m4[(slot - 1) * 18 + 12 + band + 1]))
      end
      Write(4, name .. (slot > OWN_MOST and " (pooled), " or ", ") .. "28 days, by class of item; vanished by price band: ")
    end
  end
end

-- Each trader's youngest-band went/before over its banded lines in the span, in at most RATE_LINES lines: one
-- trader (c.t) a call; true once the last line is written.
local function Rates(c)
  local t = c.t
  if t > Traders.Count() then
    Write(4, "young-band went/before by trader (last): ")
    return true
  end
  c.t = t + 1
  local before, went, out = 0, 0, c.out
  for i = 1, Traders.Lines(t) do
    if Traders.Line(t, i) >= c.from and Traders.Bands(t, i, out) then
      before, went = before + out[1], went + out[6]
    end
  end
  if before > 0 then
    local cell = N(t) .. "=" .. N(went) .. "/" .. N(before)
    if c.size + #cell > LINE_MOST - 100 then
      c.lines = c.lines + 1
      Write(4, "young-band went/before by trader (" .. N(c.lines) .. "): ")
      c.size = 0
      if c.lines >= RATE_LINES then
        return true
      end
    end
    Put(cell)
    c.size = c.size + #cell + 1
  end
  return false
end

local function Once(write)
  return function(c)
    write(c)
    return true
  end
end

-- The pieces past the last item, in order, each run until it says it is done: a line written, or one trader's lines
-- counted, so a step looks at its deadline between any two of them.
local ENDS = { Once(V01), Once(V02), Once(V05), CountLines, V03, Once(V04), Rates }

function SaleCount.Step(c, deadlineMs)
  local count = Items.Count()
  repeat
    if c.item <= count then
      Item(c, c.item)
      c.item = c.item + 1
    elseif ENDS[c.phase](c) then
      c.phase = c.phase + 1
      if c.phase > #ENDS then
        return true
      end
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

GM.SaleCount = SaleCount
