-- SellRate: the sell rate, listings sold a day for each listing standing (0.064: of 100 listings, about 6 sell a
-- day), of a trader, of the stall it stands at and of its district. James, 2026-12-16: "which stalls actually get a
-- lot of traffic relative to the amount of sellers and listings that are typically there. It's a good ratio for one
-- to bid on". One ratio, by listings: across his traders sellers move with listings, so a ratio by sellers would
-- rank the same (docs/METRICS.md 6.1, 6.12).
--
--   SellRate.Of(sold, trader) -> rate        a sold a day (the trader's Sold as the Scans show it, or his guild's
--                                 real rate) over its listings at its last full scan; nothing where either is none
--   SellRate.Stall(trader, now) -> rate, hours, guilds, others
--                                 of the stall the trader's guild stands at this week (the trader it hired:
--                                 facts/Stalls), over every guild that held it in the lines' 28 days: the hours its
--                                 rate rests on, how many guilds, and whether any of them is another than the
--                                 trader's own (false: the rate is that trader's lines' alone); nothing where the
--                                 stall is not known, or no line of any of its holders is taken
--   SellRate.District(trader, now) -> rate, entries
--                                 of the district the trader stands in: its town's median measured traffic a
--                                 listing (TraderTable.Town, the figure a guess there is made from) and the entries
--                                 it rests on; of a trader standing alone, its own lines' (entries 1); each times
--                                 the scale its Sold takes there (TraderScale.Of). Nothing where none is measured,
--                                 and for a trader that shares its place's words but has no stand noted this week:
--                                 it speaks for no town, so a district is asked of another of its traders
--
-- How a stall's is made. For each guild, its weeks from this one back (WEEKS: the lines taken are of 28 days) are cut
-- into spans of one hired trader. A span's sold and hours are the traders' table's own of those weeks
-- (TraderTable.Span: the traffic's lines and rule), and the guild's listings are its store's at its last full scan,
-- as a town's entries take them. The stall's rate is 24 x the spans' sold over listings, summed, over the spans'
-- hours summed: each guild weighs by the hours it was watched there. Times the district's scale today.
--   The span that reaches this week begins where the traders' table begins the guild's lines (TraderTable.Since: the
--   first of the weeks it stood where it stands), or later where a kept week names another hired trader; so a week
--   whose hired trader was not kept (every week before the stalls were) counts for the stall held this week where
--   the guild's place was the same, as its Sold counts it, and a stall with one holder has the rate of that trader's
--   measured Sold over its listings.
--   A span of weeks before is taken only under a hired trader kept: where the stall is not known the lines speak
--   for no stall (James: "We want to keep all the data but not use it in the places where we don't know if it
--   applies").
--   Where a span ends at a week of another hired trader, a line astride that change is the span's in which its
--   longer part lies (one test for both sides, the one a going's district is taken by), so a pair of scans across a
--   change of stall counts for one of the two stalls and never for both. Where the span begins at Since, the line
--   astride it is left out, as the traffic leaves it.
-- Nothing is saved; the spans are made anew at the first asking after the traders' table or the stalls moved, and
-- at the first of each hour: a line turned 28 days old is then left out (TraderTable.Span takes none older).
local GM = GuildMarket
local Traders = GM.Traders
local Stands = GM.Stands
local Stalls = GM.Stalls
local TraderTable = GM.TraderTable
local TraderScale = GM.TraderScale

local SellRate = {}

local WEEK_S = 7 * 86400
-- This week and the whole weeks before it that the hours of lines taken (TraderTable.FLAT_H) reach into.
local WEEKS = math.ceil(TraderTable.FLAT_H * 3600 / WEEK_S) + 1
local huge, floor = math.huge, math.floor

local _, _, district = TraderTable.Arrays()   -- by trader: its district's number, 0 standing alone
local hired = {}                -- (trader - 1) x WEEKS + week: the number of the trader hired that week (0 none)
local per, hours, guilds, last = {}, {}, {}, {}   -- by hired trader's number: the spans' sold over listings summed,
                                -- their hours, the guilds that gave a span, the last of them
local weeks = {}                -- scratch: Stalls.Weeks
local count = 0
local madeTable, madeStalls, madeBegan, madeHour = nil, nil, nil, nil

local function Keep(guildId)
  local t = Traders.Number(guildId)
  if t and t <= count then
    for week = 1, WEEKS do
      hired[(t - 1) * WEEKS + week] = weeks[week]
    end
  end
end

-- One span of trader t at stall s, added where a line of it is taken (`mid`: TraderTable.Span's).
local function Add(t, s, listings, from, to, mid)
  local sold, h = TraderTable.Span(t, from, to, mid)
  if sold then
    per[s], hours[s] = (per[s] or 0) + sold / listings, (hours[s] or 0) + h
    if last[s] ~= t then
      last[s], guilds[s] = t, (guilds[s] or 0) + 1
    end
  end
end

-- Trader t's weeks cut into spans of one hired trader, the newest first.
local function Spans(t, listings, began)
  local base, week = (t - 1) * WEEKS, 1
  while week <= WEEKS do
    local s, to = hired[base + week], week
    if s ~= 0 then
      while to < WEEKS and (hired[base + to + 1] == s or week == 1 and hired[base + to + 1] == 0) do
        to = to + 1
      end
      local from = began - (to - 1) * WEEK_S
      if week == 1 then
        -- (an unnamed week counts only as far back as the guild stood in this place: Since; a named other ends it,
        -- by the longer part of a line astride the change)
        local since = TraderTable.Since(t)
        local cut = to < WEEKS and hired[base + to + 1] ~= 0 and since and since <= from
        Add(t, s, listings, cut and from or since, huge, cut)
      else
        Add(t, s, listings, from, began - (week - 2) * WEEK_S, true)
      end
    end
    week = to + 1
  end
end

local function Make(now, began)
  for s in pairs(hours) do
    per[s], hours[s], guilds[s], last[s] = nil, nil, nil, nil
  end
  count = Traders.Count()
  for k = 1, count * WEEKS do
    hired[k] = 0
  end
  for k = count * WEEKS + 1, #hired do
    hired[k] = nil
  end
  if not began then
    return
  end
  Stalls.Weeks(now, weeks, Keep)
  for t = 1, count do
    local whole, _, listings = Traders.Info(t)
    if whole > 0 and listings > 0 then
      Spans(t, listings, began)
    end
  end
end

-- The spans made for `now`: anew where the traders' table, the stalls, the trader week or the hour moved since.
local function At(now)
  local began, hour = Stands.Began(now), floor(now / 3600)
  if madeTable ~= TraderTable.Version() or madeStalls ~= Stalls.Version() or madeBegan ~= began or madeHour ~= hour then
    madeTable, madeStalls, madeBegan, madeHour = TraderTable.Version(), Stalls.Version(), began, hour
    Make(now, began)
  end
end

function SellRate.Of(sold, trader)
  local whole, _, listings = Traders.Info(trader)
  if not sold or whole <= 0 or listings <= 0 then
    return nil
  end
  return sold / listings
end

function SellRate.Stall(trader, now)
  At(now)
  local s = trader <= count and hired[(trader - 1) * WEEKS + 1] or 0
  local h = s ~= 0 and hours[s]
  if not h then
    return nil
  end
  return 24 * per[s] / h * (TraderScale.Of(trader) or 1), h, guilds[s], guilds[s] > 1 or last[s] ~= trader
end

function SellRate.District(trader, now)
  local mid, entries = TraderTable.Town(trader)
  if not mid and district[trader] == 0 then
    local sold, h = TraderTable.Span(trader, TraderTable.Since(trader), huge)
    mid, entries = sold and SellRate.Of(24 * sold / h, trader), 1
  end
  if not mid then
    return nil
  end
  return mid * (TraderScale.Of(trader) or 1), entries
end

GM.SellRate = SellRate
