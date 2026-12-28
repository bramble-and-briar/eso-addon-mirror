-- Relevance: the filters the listings and sales pages share, and the one rule each of them hides a row by, so a row
-- hidden on one page is hidden on every page by the same function (pages-bar-design 3.1, invariant I3). In the
-- engine, below the features, since one feature never uses another's module. Makes no table.
--
--   Relevance.FILTERS            by id, the filters' declarations (Views.Declare's shape) a page lists in its order,
--                                each but Relevant with its sentence for the card beside the page (about):
--     relevant   tick, off until he ticks it, and left as he set it by the right stick's click (Views: stays;
--                James, 2026-12-16: 'R3 should not mess with the setting on any view where the user set it'): a
--                listing worth his look (WHICH LISTINGS ARE RELEVANT, below), his own always; a sale by its status. It hides by
--                a page's own rows (a listing, an item's best listing, a sale, an item's sales), so each page words its
--                sentence: Relevance.Tick(about)
--     seen       choice Any, 6h, 24h, 3d, This Week: a listing last seen standing within that, his own always; This
--                Week: since this week's change of traders (Stands.Began; the last 7 days while no week is known), so
--                what was seen only at a guild that may hold no trader any more is hidden. Left as he set it by the
--                right stick's click (James, 2026-12-26: 'a seen filter that does not clear on the listings page')
--     age        choice Any, 1d, 3d, 7d, 14d: a listing put up within that
--     busy       tick "Busy Traders" ("Busy"): a listing or a sale at a busy trader (TraderTable.Busy)
--     seller     choice All, Others, Yours: whose listing or sale
--     status     set Sold, Likely Sold, Unlikely, Removed, Relisted, You Bought: a sale's or a going's status
--                (Relevance.Status)
--   Relevance.Tick(about) -> the Relevant tick's declaration with a page's sentence for it, and the sentence the
--                                Market's Category ends on, that Reset Search leaves it: a table made as the
--                                page's view is declared, once
--   Relevance.Shown(values, those) -> text   how to see again the rows of a page whose filters hide all of them:
--                                with Relevant on, untick it to show `those` (the rows it hides, in the page's
--                                words), with a Seen set, set it to Any, since the click leaves both; else the
--                                click shows them
--   Relevance.Listing(values, unfit, put, seen, now, trader, own) -> true or false
--                                whether a listing passes every filter in `values` (a page's filter values by id;
--                                a filter the page lacks is nil and hides nothing). `unfit` what Relevance.Piece found
--                                of it, `put` its put-up, `seen` when it was last seen standing, `now` the reading's
--                                clock, `trader` its number (0 none), `own` true for his own listing
--   Relevance.Fresh(put, seen, now) -> true or false   the Market's Seen Fresh: likely still there (Still.There) alone
--   Relevance.Begin(J, trader, isPage)   the listings of the item last made (Figures.Of) are to be judged, those at `trader`
--                                alone where one is given; `isPage`: they are a page's rows, which the tick never
--                                empties (below). J: the judging's state, a table the caller keeps and hands in again
--   Relevance.Piece(J, into) -> true or false    a piece of the judging, some PIECE of the item's facts, a millisecond of the
--                                console's; true once it is over. The item is the one last made at every piece. into[i], for
--                                standing listing i (Figures.Listing's): 0 where it is relevant, else why not:
--                                Relevance.GONE, PLACELESS, DEAR or BEATEN (ELSEWHERE: not at `trader`). Of the level shown it leaves J.fair (its Fair
--                                Price), J.bound (the dearest price for one that passes, 0 none) and J.low (the cheapest
--                                for one that passes at a busy trader, 0 none)
--   Relevance.Why(unfit) -> text or nothing   why such a listing is not relevant, for the words beside its row
--   Relevance.Tallied(tally) -> text   what the listings counted by their `unfit` come to, for the log
--   Relevance.LIKELY             0.5: a going is likely sold from this chance up, a definition (more likely sold than
--                                not), the one cut the item's Sales and a guild's Sales read
--   Relevance.Status(sale, bought, relisted, removed, chance) -> status
--                                a row's status on the sales pages, one of Relevance.SOLD (a confirmed sale or a
--                                day's sum), BOUGHT (a going he bought), RELISTED (relisted, or relisted and
--                                undercut), REMOVED (his guild's history says it was not sold), LIKELY (any other
--                                going of chance LIKELY or more), UNLIKELY (any other)
--   Relevance.Relevant(status) -> true or false   Sold, You Bought and Likely Sold are relevant
--   Relevance.Sale(values, status, listed, trader, own) -> true or false
--                                whether a sale or a going passes every filter in `values`: Relevant (its status),
--                                Status (`listed`: the page's set keeps its status in), Busy Traders, Seller (`own`:
--                                his sale as seller)
--   Relevance.Followed(followups) -> true or false
--                                whether a listing covered by `followups` proving reads (Still.Followups) was followed
--                                up: 2 or more, a read after the one that found it. The words beside a row read it
--   Relevance.Counted(shown, of) -> text   the Relevant tick's count, the rows the filters show of all the page's
--                                rows: "37 of 40"
--
-- WHICH LISTINGS ARE RELEVANT (James, 2026-12-26: 'pack in the stuff that actually matters to the relevant filter'): those that
-- matter to someone deciding what to buy or what price to beat. A listing is relevant where all three hold:
--   he can still buy it      it is likely still there (Still.There), and its guild not likely without a trader this week
--                            (TraderTable.Placeless), or one of his own, whose store he opens at any banker
--   its price is one people pay   it asks no more for one than the mark nine in ten of the item's sales went for or under, seen
--                            and guessed, each at its weight in the Fair Price. One sale's doubt (less by what the price set aside of them) stands
--                            among them at half again the Fair Price, so with few sales or none that is the
--                            bound, and the more sales are known the more they alone say. With no Fair Price, none is too dear
--   a buyer has a reason to go there   at a trader that is not busy (TraderTable.Busy) it is cheaper for one than the busy ones
--                            ask for as many: their listings that pass the first two, taken from the cheapest up until they
--                            hold its stack. So one unit asked low at a busy trader sends nobody there for two hundred
-- Each is held to what sells alike (its group: a gear's level and quality). A deal that he can still buy is always relevant.
-- Where none at all would be, the cheapest he can still buy is: a page of an item is never emptied by the tick.
-- Where the listings are those of one trader, he looks at that trader on purpose: with no other's among them the third hides none.
local GM = GuildMarket
local Text = GM.Text
local Evidence = GM.Evidence
local Sorted = GM.Sorted
local Deal = GM.Deal
local Still = GM.Still
local Stands = GM.Stands
local TraderTable = GM.TraderTable

local Relevance = {}

local DAY = 86400
local AGES = { { id = "any", label = "Any" }, { id = "d1", label = "1d", seconds = DAY },
  { id = "d3", label = "3d", seconds = 3 * DAY }, { id = "d7", label = "7d", seconds = 7 * DAY },
  { id = "d14", label = "14d", seconds = 14 * DAY } }
local WEEK = 7 * DAY
local SEEN = { { id = "any", label = "Any" }, { id = "h6", label = "6h", seconds = 6 * 3600 },
  { id = "h24", label = "24h", seconds = DAY }, { id = "d3", label = "3d", seconds = 3 * DAY },
  { id = "week", label = "This Week", week = true } }
local SELLERS = { { id = "all", label = "All" }, { id = "others", label = "Others" }, { id = "yours", label = "Yours" } }
local FOLLOWED_LEAST = 2         -- a proving read after the one that found it: two in all
-- A price is one people pay up to the mark at this share of the item's sales, with one sale's doubt (as engine/rule/Price
-- has it) at this many times the Fair Price. Chosen on 145 items of the owner's logs, at 2,128 past moments, by what sold in
-- the three days after: 88 of 100 sales lay at or under this bound, and 27 of 100 asks over it. One multiple of the Fair Price
-- for every item that lets as many sales by (1.75) cuts 19 of 100 asks.
local PAID_SHARE, DOUBT, DOUBT_AT = 0.9, 1, 1.5
local PIECE = 256                -- the facts a piece of the judging walks
Relevance.LIKELY = 0.5
Relevance.SOLD, Relevance.LIKELY_SOLD, Relevance.UNLIKELY = "sold", "likely", "unlikely"
Relevance.REMOVED, Relevance.RELISTED, Relevance.BOUGHT = "removed", "relisted", "bought"
Relevance.GONE, Relevance.PLACELESS, Relevance.DEAR, Relevance.BEATEN, Relevance.ELSEWHERE = 1, 2, 3, 4, 5
local WHY = { "Not relevant: more likely gone than still there", "Not relevant: its guild likely has no trader this week",
  "Not relevant: dearer than it sells for", "Not relevant: no cheaper than at the busy traders" }
local STATUSES = { { id = "sold", label = "Sold" }, { id = "likely", label = "Likely Sold" },
  { id = "unlikely", label = "Unlikely" }, { id = "removed", label = "Removed" }, { id = "relisted", label = "Relisted" },
  { id = "bought", label = "You Bought" } }

-- The Busy Traders tick's sentence: the rule in a player's words, then the busy line as it stands now and how many
-- it makes busy (and that it will move a little, while his guilds' sales are still being read), or why none stands
-- (TraderTable.BusyLine: too few traders measured, or every one selling the same): worded as the card is laid, one
-- text a laying.
local function BusyAbout()
  local line, busy, voters, settled = TraderTable.BusyLine()
  local now
  if line then
    now = Text.Format("Right now a trader is busy from %s sold a day: %s of the %s traders measured.", Text.Gold(line),
      Text.Count(busy), Text.Count(voters))
      .. (settled and "" or " The line settles once your guilds' sales are read.")
  elseif voters < TraderTable.BUSY_FROM then
    now = Text.Format("No trader is busy until scans have measured %s traders.", Text.Count(TraderTable.BUSY_FROM))
  else
    now = Text.Format("No trader is busy now: the %s traders measured all sell the same.", Text.Count(voters))
  end
  return "Shows only what is at a busy trader. The traders your scans have measured split into two groups by what each sells a day (the Scans' Sold/Day; your own guilds' by their real sales), each group as alike inside as it can be: the upper group is busy, and its guilds are teal on these pages. "
    .. now
end

Relevance.FILTERS = {
  relevant = { id = "relevant", kind = "tick", label = "Relevant", default = false, stays = true },
  seen = { id = "seen", kind = "choice", label = "Seen", default = "any", options = SEEN, stays = true,
    about = "Shows only listings seen standing within that long, by a scan of their trader or a search. This Week: since traders last changed hands, so nothing seen only before that. Your own listings always show. Reset Search leaves your choice here as it is." },
  age = { id = "age", kind = "choice", label = "Age", default = "any", options = AGES,
    about = "Shows only listings put up within that long: a day, 3, 7 or 14 days. Any shows every age." },
  busy = { id = "busy", kind = "tick", label = "Busy Traders", short = "Busy", default = false, about = BusyAbout },
  seller = { id = "seller", kind = "choice", label = "Seller", default = "all", options = SELLERS,
    about = "Whose rows show: everyone's (All), other players' (Others) or your own (Yours)." },
  status = { id = "status", kind = "set", label = "Status", options = STATUSES,
    about = "Which rows show, by what became of the listing. Sold: a sale your guild's history holds. Likely Sold and Unlikely: a listing that vanished between two scans, by whether it more likely sold or was taken down. Removed: your guild's history shows it did not sell. Relisted: put up again. You Bought: you bought it. Press one to leave it out." },
}

function Relevance.Tick(about)
  local relevant = Relevance.FILTERS.relevant
  return { id = relevant.id, kind = relevant.kind, label = relevant.label, default = relevant.default,
    stays = relevant.stays, about = about .. " Reset Search leaves your choice here as it is." }
end

function Relevance.Shown(values, those)
  local seen = values.seen ~= nil and values.seen ~= "any"
  if values.relevant and seen then
    return "Untick Relevant or set Seen to Any to show more; R3 puts the other filters back."
  elseif values.relevant then
    return "Untick Relevant to show " .. those .. "; R3 puts the other filters back."
  elseif seen then
    return "Set Seen to Any to show those last seen before that; R3 puts the other filters back."
  end
  return "R3 shows them again."
end

local function Within(id)
  for i = 2, #AGES do
    if AGES[i].id == id then
      return AGES[i].seconds
    end
  end
  return nil
end

-- Whether a listing last seen at `seen` passes the Seen filter's choice `id`.
local function SeenSince(id, seen, now)
  for i = 2, #SEEN do
    local option = SEEN[i]
    if option.id == id then
      return seen >= (option.week and Stands.Began(now) or now - (option.seconds or WEEK))
    end
  end
  return true
end

function Relevance.Fresh(put, seen, now)
  return Still.There(put, seen, now)
end

-- THE JUDGING. The points of the price just made stand in order of group, then price, a listing before a sale of its price
-- (engine/rule/Price numbers them; Sorted.order): one walk from the cheapest up meets each listing with every cheaper sale
-- counted. The listings of one price are held against the busy traders once all of them are met.
local In, Out, order = Evidence.In, Evidence.Out, Sorted.order

-- A listing he can still buy, not relevant for `why`: relevant all the same where it is a deal.
local function Unless(i, why)
  return select(3, Deal.Listing(In, Out, i)) == 1 and 0 or why
end

-- The listings of the price just passed, from J.from to `to` of the order: those of a quiet trader that the busy ones beat.
local function Compare(J, into, to)
  for k = J.from, J.units > 0 and to or 0 do
    local i = order[k]
    if i <= In.listings and into[i] == 0 and In.listingStack[i] <= J.units and not TraderTable.Busy(In.listingTrader[i]) then
      into[i] = Unless(i, Relevance.BEATEN)
    end
  end
end

-- The points from place k on are of group g, or of another price of it: `each` for one.
local function Turn(J, k, g, each)
  if g ~= J.group then
    J.group, J.run, J.units, J.isDoubted = g, 0, 0, false
    J.fair, J.bounds[g], J.lows[g] = Out.by.price[g], 0, 0
    -- (where sales were set aside as of a market that is over, the doubt is less by as much: it stands among them as before)
    local left, aside = Out.by.weightSeen[g] + Out.by.weightGuessed[g], Out.by.aside[g]
    J.doubt = left > 0 and DOUBT * left / (left + aside) or DOUBT
    J.most = PAID_SHARE * (left + J.doubt) - 1e-9
  end
  J.from, J.each, J.met = k, each, false      -- (met: whether a listing of this price was)
  if not J.isDoubted and each > J.fair * DOUBT_AT then
    J.isDoubted, J.run = true, J.run + J.doubt
    if J.run >= J.most and J.bounds[g] == 0 then
      J.bounds[g] = J.fair * DOUBT_AT
    end
  end
end

-- What listing i is by what the walk has met: 0, or why it is not relevant.
local function Judge(J, i, g, each)
  local trader, put = In.listingTrader[i], In.listingEnds[i] - Evidence.LISTING_S
  if J.trader and trader ~= J.trader then
    return Relevance.ELSEWHERE
  elseif not Still.There(put, put + In.listingAge[i], In.now) then
    return Relevance.GONE
  elseif TraderTable.Placeless(trader) and In.traderOwn[trader] ~= 1 then
    return Relevance.PLACELESS
  end
  J.first = (J.first == 0 or each < In.listingEach[J.first]) and i or J.first
  if J.bounds[g] > 0 and each > J.bounds[g] then
    return Unless(i, Relevance.DEAR)
  elseif TraderTable.Busy(trader) then
    J.units, J.lows[g] = J.units + In.listingStack[i], J.lows[g] > 0 and J.lows[g] or each
  end
  return 0
end

function Relevance.Begin(J, trader, isPage)
  J.trader, J.isPage, J.at, J.from, J.group, J.each, J.first, J.units = trader, isPage, 1, 1, 0, nil, 0, 0
  J.met, J.doubt = false, DOUBT
  J.bounds, J.lows = J.bounds or {}, J.lows or {}
end

function Relevance.Piece(J, into)
  local listed = In.listings
  local sold = listed + In.sales
  local gone = sold + In.goings
  local last = gone + In.outsides
  local to = J.at + PIECE - 1 < last and J.at + PIECE - 1 or last
  for k = J.at, to do
    local p = order[k]
    local g, each, weight
    if p <= listed then
      g, each = Out.listingGroup[p], In.listingEach[p]
    elseif p <= sold then
      g, each, weight = Out.saleGroup[p - listed], In.saleEach[p - listed], Out.saleWeight[p - listed]
    elseif p <= gone then
      g, each, weight = Out.goingGroup[p - sold], In.goingEach[p - sold], Out.goingWeight[p - sold]
    end
    if g and (each ~= J.each or g ~= J.group) then       -- (an outside figure is no sale and no listing)
      if J.met then
        Compare(J, into, k - 1)
      end
      Turn(J, k, g, each)
    end
    if weight then
      J.run = J.run + weight
      if J.bounds[g] == 0 and J.run >= J.most and J.fair > 0 then
        J.bounds[g] = each
      end
    elseif g then
      into[p], J.met = Judge(J, p, g, each), true
    end
  end
  J.at = to + 1
  if to < last then
    return false
  end
  Compare(J, into, last)
  local g, kept = Out.group, 0
  for i = 1, J.isPage and listed or 0 do
    kept = kept + (into[i] == 0 and 1 or 0)
  end
  if J.isPage and kept == 0 and J.first > 0 then
    into[J.first] = 0
  end
  J.fair = Out.price
  J.bound = g > 0 and J.fair > 0 and (J.bounds[g] > 0 and J.bounds[g] or J.fair * DOUBT_AT) or 0
  J.low = g > 0 and J.lows[g] or 0
  return true
end

function Relevance.Listing(values, unfit, put, seen, now, trader, own)
  local relevant = own or unfit == 0
  local within = Within(values.age)
  local shown = (values.relevant ~= true or relevant) and (own or SeenSince(values.seen, seen, now)) and (not within or now - put <= within)
    and (values.busy ~= true or (trader > 0 and TraderTable.Busy(trader) == true))
    and (values.seller ~= "others" or not own) and (values.seller ~= "yours" or own)
  return shown and true or false
end

function Relevance.Why(unfit)
  return WHY[unfit]
end

function Relevance.Tallied(tally)
  return Text.Format("%s likely gone, %s at a guild likely without a trader this week, %s too dear, %s no cheaper than at the busy traders",
    Text.Whole(tally[Relevance.GONE] or 0), Text.Whole(tally[Relevance.PLACELESS] or 0), Text.Whole(tally[Relevance.DEAR] or 0),
    Text.Whole(tally[Relevance.BEATEN] or 0))
end

function Relevance.Status(sale, bought, relisted, removed, chance)
  if sale then
    return Relevance.SOLD
  elseif bought then
    return Relevance.BOUGHT
  elseif relisted then
    return Relevance.RELISTED
  elseif removed then
    return Relevance.REMOVED
  end
  return chance >= Relevance.LIKELY and Relevance.LIKELY_SOLD or Relevance.UNLIKELY
end

function Relevance.Relevant(status)
  return status == Relevance.SOLD or status == Relevance.BOUGHT or status == Relevance.LIKELY_SOLD
end

function Relevance.Sale(values, status, listed, trader, own)
  return (values.relevant ~= true or Relevance.Relevant(status)) and listed
    and (values.busy ~= true or (trader > 0 and TraderTable.Busy(trader) == true))
    and (values.seller ~= "others" or not own) and (values.seller ~= "yours" or own)
end

function Relevance.Followed(followups)
  return followups >= FOLLOWED_LEAST
end

function Relevance.Counted(shown, of)
  return Text.Count(shown) .. " of " .. Text.Count(of)
end

GM.Relevance = Relevance
