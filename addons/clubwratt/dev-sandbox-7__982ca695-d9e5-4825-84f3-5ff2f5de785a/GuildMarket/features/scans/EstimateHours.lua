-- EstimateHours: for the Scans' log line (TraderRows), each of his guilds' estimate against its real rate, and the
-- same hours: when the pairs of whole scans the estimate takes (TraderTable.Basis) span, the guild's sales its
-- history holds in those hours (each counted once; a day's sum touching them is folded, so not kept to the hour), his
-- own among them, as a rate a day over the same hours, and whether the history reaches them (HistoryHeld.Whole: it
-- holds the last 28 days up to now; else the days it holds); then the listings those pairs found gone: likely sold
-- (nothing cheaper left at the trader, not relisted), the rest (a cheaper one stayed, or relisted: a line keeps the
-- two as one), and those that ran out (their 30 days up; never counted). The sales are counted by one walk of every
-- item's sales in the background (the job "scans: his guilds' sales in their estimates' hours"), begun where a
-- guild's pairs moved; the words say "being counted" until it ends.
--
--   EstimateHours.Compare(row, guildId, estimate, rate) -> text, queued
--                        the words of guild `guildId`'s estimate against its real rate, trader row `row`'s, with the
--                        same hours in brackets; queued true where its pairs joined the walk (EstimateHours.Restart
--                        then begins it anew)
--   EstimateHours.Restart(counted)   the walk begun anew from the first item, for every guild queued; counted() is
--                        called as the walk ends, so the line is told again
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Items = GM.Items
local Sales = GM.Sales
local Work = GM.Work
local HistoryHeld = GM.HistoryHeld

local EstimateHours = {}

local DAY = 86400
local taken = {}
-- The guilds whose sales in their hours are counted: by guild id, the key of the pairs counted (their times
-- summed), what was counted, and the spans; the walk's own by slot.
local real = { key = {}, sales = {}, own = {}, folded = {} }
local walk = { on = false, at = 1, n = 0, guild = {}, key = {}, from = {}, to = {}, spans = {}, sales = {}, own = {},
  folded = {}, counted = nil }

-- Whether `time` lies in one of walk slot q's spans; `width` widens each back (a day's sum: its first second).
local function InSpans(q, time, width)
  local from, to = walk.from[q], walk.to[q]
  for k = 1, walk.spans[q] do
    if time <= to[k] and time + width >= from[k] then
      return true
    end
  end
  return false
end

local function CountItem(item)
  for i = 1, Sales.Open(item) do
    local _, guildId, quantity, _, time, own = Sales.Read(i)
    for q = 1, quantity > 0 and walk.n or 0 do
      if walk.guild[q] == guildId and InSpans(q, time, 0) then
        walk.sales[q], walk.own[q] = walk.sales[q] + 1, walk.own[q] + (own and 1 or 0)
      end
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local _, guildId, sales, _, _, day = Sales.ReadSum(i)
    for q = 1, walk.n do
      if walk.guild[q] == guildId and InSpans(q, day, DAY) then
        walk.folded[q] = walk.folded[q] + sales
      end
    end
  end
end

local function WalkStep(_, deadline)
  local count = Items.Count()
  while walk.at <= count do
    CountItem(walk.at)
    walk.at = walk.at + 1
    if walk.at % 64 == 0 and Clock.Ms() >= deadline then
      return false
    end
  end
  for q = 1, walk.n do
    local g = walk.guild[q]
    real.key[g], real.sales[g], real.own[g], real.folded[g] = walk.key[q], walk.sales[q], walk.own[q], walk.folded[q]
  end
  walk.on, walk.n = false, 0
  if walk.counted then
    walk.counted()
  end
  return true
end

-- The pairs of whole scans guild row's estimate takes: their spans into walk slot q where `q` is given; gives
-- their key (their times summed), first and last time, and what they found gone, likely sold and ran out.
local function Pairs(row, pairs, q)
  local key, first, final, went, lapsed, likely = 0, nil, 0, 0, 0, 0
  for k = 1, pairs do
    local at, window, _, _, w, l, _, _, lk = Traders.Line(row, taken[k])
    key, went, lapsed, likely = key + at, went + w, lapsed + l, likely + lk
    first = (not first or at - window * 3600 < first) and at - window * 3600 or first
    final = at > final and at or final
    if q then
      walk.from[q][k], walk.to[q][k] = at - window * 3600, at
    end
  end
  return key, first or 0, final, went, lapsed, likely
end

-- Puts guild row's pairs in the walk where they are not counted yet; true where the walk must begin anew.
local function Queue(row, guildId, pairs, key)
  if real.key[guildId] == key then
    return false
  end
  for q = 1, walk.n do
    if walk.guild[q] == guildId and walk.key[q] == key then
      return false
    end
  end
  local q = walk.n + 1
  walk.n, walk.guild[q], walk.key[q], walk.spans[q] = q, guildId, key, pairs
  walk.from[q], walk.to[q] = walk.from[q] or {}, walk.to[q] or {}
  Pairs(row, pairs, q)
  return true
end

local walker = { name = "scans: his guilds' sales in their estimates' hours", rank = Work.BACKGROUND, step = WalkStep }

-- The words in brackets after a guild's estimate against its real rate.
local function SameHours(row, guildId, hours, pairs)
  local key, first, final, went, lapsed, likely = Pairs(row, pairs, nil)
  local now = Clock.Seconds()
  local sold = "being counted"
  if real.key[guildId] == key then
    local reach = HistoryHeld.Whole(guildId) and "" or Text.Format("; history may not reach them: it holds %.1f of the "
      .. "last 28 days", HistoryHeld.Days(guildId))
    sold = Text.Format("%.0f sold by its history (%.0f his), ~%s a day%s%s", real.sales[guildId], real.own[guildId],
      Text.Gold(hours > 0 and 24 * real.sales[guildId] / hours or 0), real.folded[guildId] > 0 and Text.Format(", and "
      .. "%.0f in days' sums touching them (not kept to the hour)", real.folded[guildId]) or "", reach)
  end
  return Text.Format(" [in those hours, %s ago to %s ago: %s; of %.0f gone, %.0f likely sold (nothing cheaper left, "
    .. "not relisted), %.0f a cheaper one stayed or relisted (kept as one), and %.0f ran out, not counted]",
    Text.Span(now - first), Text.Span(now - final), sold, went, likely, went - likely, lapsed)
end

function EstimateHours.Compare(row, guildId, estimate, rate)
  local hours, pairs = TraderTable.Basis(row, taken)
  local queued = Queue(row, guildId, pairs, (Pairs(row, pairs, nil)))
  return Text.Format("%s ~%s against %s (%.0f h, %.0f pair(s) of whole scans)%s", (select(2, Traders.Guild(row))),
    Text.Gold(estimate), Text.Gold(rate), hours or 0, pairs or 0, SameHours(row, guildId, hours, pairs)), queued
end

function EstimateHours.Restart(counted)
  walk.counted = counted
  for q = 1, walk.n do
    walk.sales[q], walk.own[q], walk.folded[q] = 0, 0, 0
  end
  walk.at = 1
  if not walk.on then
    walk.on = true
    Work.Add(walker)
  end
end

GM.EstimateHours = EstimateHours
