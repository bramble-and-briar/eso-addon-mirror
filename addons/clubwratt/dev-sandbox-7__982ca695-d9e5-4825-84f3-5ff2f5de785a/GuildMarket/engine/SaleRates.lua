-- SaleRates: how often his own traders' vanished listings really sold, by how each went and by the situation of
-- its cheaper copies in its district when it went (engine/rule/Chance): the rates every going's chance is priced
-- with. Of his own guilds' traders the fate of a listing found gone is known from the guild's history
-- (engine/ItemFates); those are the labelled cases, measured on this console for this player and no other (James:
-- "some people won't have good own-guild data to go off of": with none, every cell is empty and Chance prices with
-- its stated default).
--
--   (as the tree opens)            the cells this UI load prices with (Evidence's In.chanceSold, In.chanceKnown),
--                                  copied in place: called once, as the saved tree opens, with what the last
--                                  measurement saved (zeros where none was). A measurement made in this load is
--                                  saved for the next and moves nothing now, so every item made in a load agrees
--   SaleRates.Since() -> seconds   when the rates this UI load prices with were measured; 0 where it prices with none,
--                                  a measurement that counted no going included (each week's, for a player whose
--                                  guilds' traders tell nothing: his prices stay as they are). Not when the ones
--                                  saved were: a measurement made in this load replaces those and moves no price now
--   SaleRates.Due(now) -> true or false     whether a measurement is due: none is saved, or the one saved was made
--                                  EVERY_S or more before `now`
--   SaleRates.EVERY_S              a week: the rates are 28 days of his traders' goings, so a day's more moves them
--                                  little, and a measurement is an item's whole making for every item with a going
--                                  (on his console 9 s of the add-on's time and some 6 MB of the pool, console.log
--                                  123419)
--   SaleRates.Measure(now, covers) -> c     a measurement to step, once it is due, whatever the support log
--                                  (features/wiring/SaleMeasure: at a trader's screen or a screen of the add-on's).
--                                  `covers(guildId, from, to)` as ItemFates takes it (capture's HistoryHeld.Covers)
--   SaleRates.Step(c, deadlineMs) -> finished
--                                  items until the deadline, each a whole making where it has a going counted; past
--                                  the last, the cells saved for the next UI load and the line written
--
-- What is counted: over the last SPAN_S (28 days), each going of a trader of his guilds that a read found gone (not
-- one his guild's sale ended: those were found by the sale itself, Gone.Sold; not one he bought; not one written by
-- a build before whether a sale ended it was kept, which says nothing of how it was found: Goings.Ended) and whose fate is sold or
-- removed (a fate not known is the history's gap, not an outcome, and is left out). Its situation's three shares
-- (Chance.Situations, on the item as Figures makes it, the pricer's own making) are added to the three cells of its
-- how and band: each share to known, and to sold where it sold.
--
-- Saved at world.saleRates: { form = FORM, at = seconds, sold = { 60 numbers }, known = { 60 numbers } } by
-- Chance.Cell, its cells all 0 where the measurement counted no going (it prices with none, and says when it was
-- made, so the next is a week on); nothing where none was made or the one made is older than the span. Another form or shape is let go as the tree opens (one line): the next measurement makes it again.
--
-- The line (`sale V06`, while the support log is on): the cells measured; the new chance scored against the
-- fates on the same goings beside the clear digit it replaces (sum and mean squared error; the rates measured on
-- these goings, so the score is in-sample); how mixed their situations were (the mean over goings of the sum of
-- share x (1 - share): 0 where every going is wholly one situation, and the cells' rates pulled toward each other as
-- it grows); and of other guilds' goings on the items walked, how many the sales seen at or above their price
-- raised above their measured chance (Price's other term, which no fate measures).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Saved = GM.Saved
local Items = GM.Items
local Sales = GM.Sales
local Goings = GM.Goings
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local ItemFates = GM.ItemFates
local Evidence = GM.Evidence
local Chance = GM.Chance
local Figures = GM.Figures

local SaleRates = {}

local SPAN_S = 28 * 86400       -- the span counted: the 28 days his guilds' sales are kept (facts/Sales)
SaleRates.EVERY_S = 7 * 86400
local FORM = 1
local CELLS = Chance.CELLS
local FREE, BOTH, BOUGHT, SEARCH = Evidence.WENT_FREE, Evidence.WENT_BOTH, Goings.BOUGHT, Goings.SEARCH
local SOLD, REMOVED = ItemFates.SOLD, ItemFates.REMOVED
local STOOD, TOGETHER, NONE = Chance.STOOD, Chance.TOGETHER, Chance.NONE
local HOWS = { "free", "undercut", "relisted", "both" }
local BAND_NAMES = { "underhalf", "under", "over", "overtwice", "noneup" }
local BANDS = Chance.BANDS
local In, Out = Evidence.In, Evidence.Out
local format, concat = string.format, table.concat

local store = nil               -- world.saleRates
local since = 0                 -- when the rates in use were measured

local function Zeros()
  local t = {}
  for c = 1, CELLS do
    t[c] = 0
  end
  return t
end

local function Sound(t)
  if type(t) ~= "table" or t.form ~= FORM or type(t.at) ~= "number" or type(t.sold) ~= "table"
      or type(t.known) ~= "table" then
    return false
  end
  for c = 1, CELLS do
    if type(t.sold[c]) ~= "number" or type(t.known[c]) ~= "number" or t.sold[c] < 0 or t.known[c] < t.sold[c] then
      return false
    end
  end
  return true
end

local function Use(sold, known)
  for c = 1, CELLS do
    In.chanceSold[c], In.chanceKnown[c] = sold and sold[c] or 0, known and known[c] or 0
  end
end

Saved.Part("saleRates", function()
  return true
end, function(w)
  if w.saleRates ~= nil and not Sound(w.saleRates) then
    Log.Add("saved D01", "the sale rates had another shape and are let go")
    w.saleRates = nil
  elseif w.saleRates ~= nil and w.saleRates.at < Clock.Seconds() - SPAN_S then
    w.saleRates = nil             -- (every going it was measured on is past the span: it speaks for nothing now)
  end
  store = w.saleRates
  Use(store and store.sold, store and store.known)
  since = store and Chance.Measured(In) and store.at or 0
end)

-- One item's sales and goings, as ItemFates reads them, by slot (made once, filled again for each item).
local S = { n = 0, order = {}, guild = {}, kind = {}, quantity = {}, total = {}, time = {}, own = {}, summed = {} }
local G = { n = 0, order = {}, how = {}, trader = {}, kind = {}, stack = {}, total = {}, time = {}, window = {},
  clear = {}, counted = {} }
local fates = ItemFates.New()

local function FillSales(item)
  local n = 0
  for i = 1, Sales.Open(item) do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    n = n + 1
    S.order[n], S.guild[n], S.kind[n], S.quantity[n], S.total[n], S.time[n] = n, guildId, kind, quantity, price, time
    S.own[n], S.summed[n] = own and 1 or 0, 0
  end
  for i = 1, Sales.OpenSums(item) do
    local kind, guildId, _, units, gold, day = Sales.ReadSum(i)
    n = n + 1
    S.order[n], S.guild[n], S.kind[n], S.quantity[n], S.total[n], S.time[n] = n, guildId, kind, units, gold, day
    S.own[n], S.summed[n] = 0, 1
  end
  S.n = n
end

local function Newer(a, b)
  return G.time[a] > G.time[b]
end

-- The item's goings into G (newest first in G.order); `counted` 1 for each the measurement counts (its fate aside).
-- Returns how many are counted.
local function FillGoings(c, item, own)
  local n, counted = Goings.Open(item), 0
  for i = 1, n do
    local kind, trader, stack, price, when, how, _, window, clear = Goings.Read(i)
    how = how > BOTH and how - SEARCH or how
    G.order[i], G.kind[i], G.trader[i], G.stack[i], G.total[i], G.time[i] = i, kind, trader, stack, price, when
    G.how[i], G.window[i], G.clear[i], G.counted[i] = how, window * 3600, clear, 0
    if own[trader] == 1 and how >= FREE and how <= BOTH and stack > 0 and when >= c.from then
      if Goings.Ended(i) == false then      -- (nothing: a build before did not say how it was found, and it is not counted)
        G.counted[i], counted = 1, counted + 1
      end
    end
  end
  for i = n + 1, #G.order do
    G.order[i] = nil
  end
  G.n = n
  table.sort(G.order, Newer)
  return counted
end

function SaleRates.Measure(now, covers)
  TraderTable.At(now)
  return { now = now, from = now - SPAN_S, covers = covers, item = 1, sold = Zeros(), known = Zeros(), n = 0,
    how = {}, fate = {}, s = {}, t = {}, none = {}, band = {}, old = {}, others = 0, raised = 0, traders = 0 }
end

-- One labelled going into the cells and the score's arrays.
local function Count(c, how, sold, s, t, none, band, clear)
  local sold1 = sold and 1 or 0
  local cs, ck = c.sold, c.known
  local a, b, d = Chance.Cell(how, STOOD, band), Chance.Cell(how, TOGETHER, band), Chance.Cell(how, NONE, band)
  cs[a], ck[a] = cs[a] + s * sold1, ck[a] + s
  cs[b], ck[b] = cs[b] + t * sold1, ck[b] + t
  cs[d], ck[d] = cs[d] + none * sold1, ck[d] + none
  local n = c.n + 1
  c.n = n
  c.how[n], c.fate[n], c.s[n], c.t[n], c.none[n], c.band[n] = how, sold1, s, t, none, band
  c.old[n] = how == FREE and clear / 9 or 0
end

-- True once the item is counted; false where the deadline came before its figures were made (c.midway: they are then made
-- on first, its goings and sales not walked again until they are).
local function Item(c, item, own, deadlineMs)
  if not c.midway and FillGoings(c, item, own) == 0 then
    return true
  end
  local wasMidway = c.midway
  c.midway = not Figures.Of(item, Clock.Seconds(), deadlineMs)
  if c.midway then
    return false
  end
  if wasMidway then
    FillGoings(c, item, own)
  end
  FillSales(item)
  ItemFates.Settle(fates, S, G, c.covers)
  if not Chance.Measured(In) then
    Chance.Judge(In)              -- (the making judged them only where a cell held anything)
  end
  local k = 0                   -- the going's place in In: Figures takes those with units, in the same order
  for i = 1, G.n do
    if G.stack[i] > 0 then
      k = k + 1
      local fate = ItemFates.Of(fates, i)
      if G.counted[i] == 1 and (fate == SOLD or fate == REMOVED) then
        local s, t, none, band = Chance.Situations(k)
        Count(c, G.how[i], fate == SOLD, s, t, none, band, G.clear[i])
      elseif In.goingHow[k] < Evidence.OWN and In.goingHow[k] ~= Evidence.WENT_BOUGHT then
        c.others = c.others + 1
        c.raised = c.raised + (Out.goingChance[k] > Chance.Of(In, k) + 1e-9 and 1 or 0)
      end
    end
  end
  return true
end

-- A sum of the cells over the bands of a how and situation (band 0), or over the hows and situations of a band.
local function Sum(t, how, x, band)
  local sum = 0
  for h = how or FREE, how or BOTH do
    for y = x or 1, x or 3 do
      for b = band > 0 and band or 1, band > 0 and band or BANDS do
        sum = sum + t[Chance.Cell(h, y, b)]
      end
    end
  end
  return sum
end

-- The cells' words, the score and the line.
local function Line(c)
  local parts = {}
  for h = 1, 4 do
    local how = FREE + h - 1
    local cells = {}
    for x, name in ipairs({ "stood", "together", "none" }) do
      cells[x] = format("%s=%.0f/%.0f", name, Sum(c.sold, how, x, 0), Sum(c.known, how, x, 0))
    end
    parts[h] = HOWS[h] .. ": " .. concat(cells, " ")
  end
  for b = 1, BANDS do
    parts[#parts + 1] = format("%s=%.0f/%.0f", BAND_NAMES[b], Sum(c.sold, nil, nil, b), Sum(c.known, nil, nil, b))
  end
  local soldCount, new, old, errNew, errOld, mixed = 0, 0, 0, 0, 0, 0
  local R = Chance.Rate
  for g = 1, c.n do
    local how, band = c.how[g], c.band[g]
    local chance = c.s[g] * R(how, STOOD, band, c.sold, c.known) + c.t[g] * R(how, TOGETHER, band, c.sold, c.known)
      + c.none[g] * R(how, NONE, band, c.sold, c.known)
    local y = c.fate[g]
    soldCount, new, old = soldCount + y, new + chance, old + c.old[g]
    errNew, errOld = errNew + (chance - y) ^ 2, errOld + (c.old[g] - y) ^ 2
    mixed = mixed + c.s[g] * (1 - c.s[g]) + c.t[g] * (1 - c.t[g]) + c.none[g] * (1 - c.none[g])
  end
  local n = c.n > 0 and c.n or 1
  return format("the sale chance's cells, his %.0f traders, %.0f days, read-found goings with a known fate, sold/known"
    .. " by how and situation: %s; scored on those %.0f (sold %.0f): the new chance sum %.1f, squared error %.4f; the"
    .. " clear digit sum %.1f, squared error %.4f; mixed %.3f; other guilds' goings on these items: %.0f of %.0f raised"
    .. " by the sales seen at or above their price", c.traders, SPAN_S / 86400, concat(parts, "; "), c.n, soldCount,
    new, errNew / n, old, errOld / n, mixed / n, c.raised, c.others)
end

local function Finish(c)
  local known = 0
  for cell = 1, CELLS do
    known = known + c.known[cell]
  end
  local w = Saved.World()
  if w then
    w.saleRates = { form = FORM, at = c.now, sold = c.sold, known = c.known }
    store = w.saleRates
  end
  Log.Add("sale V06", "%s", Line(c))
end

function SaleRates.Since()
  return since
end

function SaleRates.Due(now)
  return store == nil or now - store.at >= SaleRates.EVERY_S
end

function SaleRates.Step(c, deadlineMs)
  local own = select(6, TraderTable.Arrays())
  if c.item == 1 and not c.midway then
    for t = 1, Traders.Count() do
      c.traders = c.traders + (own[t] == 1 and 1 or 0)
    end
  end
  local count = Items.Count()
  repeat
    if c.item > count then
      Finish(c)
      return true
    end
    c.item = c.item + (Item(c, c.item, own, deadlineMs) and 1 or 0)
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

GM.SaleRates = SaleRates
