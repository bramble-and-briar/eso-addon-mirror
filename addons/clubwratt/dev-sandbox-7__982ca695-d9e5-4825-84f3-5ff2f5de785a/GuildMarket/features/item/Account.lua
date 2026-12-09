-- ItemAccount: the account of one item's price in the log, written when the item's pages open: the inputs of the
-- price that weighed most as the rule read them, so a reader of an export can follow how the figures were made.
-- The log's buffer is shared by every add-on, so an account is at most forty lines and an item's is written once a
-- UI load.
--
--   ItemAccount.Open(item)   asks for the item's account. Written as a job of the queue (rank BACKGROUND), a few
--                            lines a step, never on a tooltip and never per frame. Asked again for an item whose
--                            account was begun since the UI loaded, nothing. Asked for another item, the account
--                            under way stops
--
-- The lines, each under the area "item" (base/Log.lua):
--   the item: name, number, kinds, the level and quality shown
--   its rows: the standing listings, the cheapest, the one that stands for it
--   the price: the Fair Price, its confidence, what it stands on (how), its voices, spread and marks, whether its
--     sales held it down; the outside figure and whether it fits (a figure that does not fit prices nothing)
--   the pace: tier and wait, the rate and what proves it; the deal: margin, percent, floor, verdict, frame
--   the TOP standing listings that weighed most in the price (Evidence.Out.listingWeight): price for one, stack,
--     level, trader with its guild and its rank (TraderTable.Rank, 0 to 1), when it ends, its weight in the
--     price, its margin and percent, deal or not
--   the TOP sales the rule read that weighed most (Evidence.In's sales of the item, a day's sums among them;
--     Evidence.Out.saleWeight)
--   the TOP listings found gone that weighed most (Evidence.Out.goingWeight): price for one, stack, trader and
--     rank, when found gone, its window, how it went, how clear it stood of cheaper copies (0 to 9), the chance
--     the rule gives it of having been a sale
--   the end, with the counts of each, those left out among them
-- Numbers are whole gold (Text.Whole), shares to three places; spans compact (Text.Span).
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Log = GM.Log
local Work = GM.Work
local Items = GM.Items
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Evidence = GM.Evidence
local Figures = GM.Figures

local ItemAccount = {}

local LINES_A_STEP = 12
local TOP = 11                  -- of each kind: with the head's six lines and the end's one, forty lines
local HOW = { [0] = "nothing", "the listings standing", "the sales his guilds saw", "listings that went",
  "the outside figure" }
local WENT = { "he bought it", "gone, nothing cheaper left at its trader", "gone while a cheaper one stayed",
  "its seller put it up again", "a cheaper one stayed and it was put up again" }

local Whole, Span = Text.Whole, Text.Span
local In, Out = Evidence.In, Evidence.Out

local begun = {}                -- by item: true once its account was begun since the UI loaded
local picked = {}               -- the places of the heaviest of one kind, heaviest first (the job's scratch)
local job = nil

local function Share(n)
  return Text.Format("%.3f", n)
end

-- The places of the TOP heaviest of weights[1..n] into `picked`, heaviest first, the earlier first among equals;
-- returns how many.
local function Pick(weights, n)
  local count = 0
  for i = 1, n do
    local weight = weights[i]
    if count < TOP or weight > weights[picked[count]] then
      if count < TOP then
        count = count + 1
      end
      local at = count
      while at > 1 and weights[picked[at - 1]] < weight do
        picked[at] = picked[at - 1]
        at = at - 1
      end
      picked[at] = i
    end
  end
  return count
end

local function Head(J, F)
  local name = J.called
  Log.Add("item", "%s (item %s, %s kind(s)), shown at level %s quality %s", name, Whole(J.item), Whole(Items.Kinds(J.item)),
    Whole(F.level), Whole(F.quality))
  Log.Add("item", "%s: rows: %s listing(s), %s unit(s), at %s trader(s); cheapest %s for one (stack %s, trader %s); "
    .. "standing for it %s for one (stack %s, trader %s)", name, Whole(F.count), Whole(F.units), Whole(F.traders),
    Whole(F.lowEach), Whole(F.lowStack), Whole(F.lowTrader), Whole(F.repEach), Whole(F.repStack), Whole(F.repTrader))
  Log.Add("item", "%s: Fair Price %s, confidence %s, standing on %s; %s voice(s), spread %s, marks %s to %s; held down "
    .. "by its sales: %s", name, Whole(F.price), Whole(F.conf), HOW[F.how] or Whole(F.how), Share(F.voices),
    Share(F.spread), Whole(F.markLow), Whole(F.markHigh), F.bound == 1 and "yes" or "no")
  Log.Add("item", "%s: outside figure %s, %s", name, Whole(F.outside), F.outside <= 0 and "none"
    or F.outsideFits == 1 and "of this item and quality: one voice" or "of another quality or a mixed lot: shown, prices nothing")
  Log.Add("item", "%s: sells: tier %s, wait %sh; rate %s a day over %s day(s) of %s sale(s), proven %s; known in 28 "
    .. "days %s, seen in the days counted %s at %s for one, fast %s", name, Whole(F.tier), Share(F.wait), Share(F.rate),
    Whole(F.days), Share(F.sold), Share(F.proven), Share(F.known), Whole(F.seen), Whole(F.seenEach), Whole(F.fast))
  Log.Add("item", "%s: deal: margin %s, %s percent, floor %s, deal %s (why %s), frame %s, scalp %s", name,
    Whole(F.margin), Whole(F.percent), Whole(F.floor), Whole(F.deal), Whole(F.why), Whole(F.frame), Whole(F.scalp))
end

local function ListingLine(J, i)
  local _, trader, stack, total, each, ends, _, margin, percent, deal, _, weight, level = Figures.Listing(i)
  Log.Add("item", "%s: listing %s: %s for one, stack %s (%s), level %s, trader %s %s rank %s, ends in %s, weight %s, "
    .. "margin %s, %s percent, deal %s", J.called, Whole(i), Whole(each), Whole(stack), Whole(total), Whole(level),
    Whole(trader), select(2, Traders.Guild(trader)) or "", Share(TraderTable.Rank(trader)), Span(ends - J.now),
    Share(weight), Whole(margin), Whole(percent), Whole(deal))
end

local function SaleLine(J, i)
  Log.Add("item", "%s: sale %s: %s for one, %s unit(s), %s sale(s), %s ago, guild %s, level %s", J.called, Whole(i),
    Whole(In.saleEach[i]), Whole(In.saleUnits[i]), Whole(In.saleCount[i]), Span(J.now - In.saleTime[i]),
    Whole(In.saleGuild[i]), Whole(In.saleLevel[i]))
end

local function GoingLine(J, i)
  local _, trader, stack, _, each, when, how, window, clear, chance, level = Figures.Going(i)
  Log.Add("item", "%s: going %s: %s for one, stack %s, level %s, trader %s rank %s, found gone %s ago, window %s, "
    .. "%s, clear %s of 9, chance %s", J.called, Whole(i), Whole(each), Whole(stack), Whole(level), Whole(trader),
    Share(TraderTable.Rank(trader)), Span(J.now - when), Span(window), WENT[how > 5 and how - 4 or how] or Whole(how), Whole(clear), Share(chance))
end

-- One step: the record made again (an answer kept where nothing changed), then lines from where the last step
-- stopped. Stages: 0 the head, 1 the listings, 2 the sales, 3 the goings, 4 the end; each of 1 to 3 picks its
-- heaviest as it begins (J.at 0).
local function Step(J, deadline)
  local F = Figures.Of(J.item, J.now)
  local written = 0
  while written < LINES_A_STEP do
    local n = J.stage == 1 and F.listings or J.stage == 2 and In.sales or F.goings
    if J.stage == 0 then
      Head(J, F)
      J.stage, J.at, written = 1, 0, written + 6
    elseif J.stage == 4 then
      Log.Add("item", "%s: the account ends: %s listing(s), %s sale(s), %s going(s); the %s weightiest of each written",
        J.called, Whole(F.listings), Whole(In.sales), Whole(F.goings), Whole(TOP))
      return true
    elseif J.at == 0 then
      J.count = Pick(J.stage == 1 and Out.listingWeight or J.stage == 2 and Out.saleWeight or Out.goingWeight, n)
      J.at = 1
    elseif J.at <= J.count and picked[J.at] <= n then
      local line = J.stage == 1 and ListingLine or J.stage == 2 and SaleLine or GoingLine
      line(J, picked[J.at])
      J.at, written = J.at + 1, written + 1
    else
      J.stage, J.at = J.stage + 1, 0
    end
    if Clock.Ms() >= deadline then
      return false
    end
  end
  return false
end

local function Done()
  job = nil
end

function ItemAccount.Open(item)
  if begun[item] then
    return
  end
  if job then
    Work.Cancel(job)
  end
  begun[item] = true
  job = Work.Add({ name = "item: account", rank = Work.BACKGROUND, step = Step, done = Done,
    item = item, now = Clock.Seconds(), called = Items.Name(item) or "", stage = 0, at = 0, count = 0 })
end

GM.ItemAccount = ItemAccount
