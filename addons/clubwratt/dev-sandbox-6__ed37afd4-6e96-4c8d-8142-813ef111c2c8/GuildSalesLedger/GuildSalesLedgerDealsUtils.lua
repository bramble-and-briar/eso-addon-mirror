-- GuildSalesLedgerDealsUtils.lua: what buying a trader's listing and selling it on would bring (pure).
local GSL = GuildSalesLedger
local QueryUtils = GSL.QueryUtils

local DealsUtils = {}

-- A guild average stands on at least this many sales; one odd sale is no market.
DealsUtils.MIN_GUILD_SALES = 3

-- How fast an item sells, read from how long ago its second-newest known sale was (the user,
-- 2026-12-05: "Seeing multiple sales within a given day is probably the best. Multiple within a
-- week would be second best. Multiple within 2 weeks, multiple within 4 weeks, that pretty much
-- tells us the volume"). The quicker, the higher; 0 where two sales are not known in four weeks.
-- (From 2026-12-07, gsl-cad, "within a given day" is any day the counts prove, not the last 24
-- hours alone: four sales in 3 days are two inside one of its days. DealsUtils.Tier.)
-- A sale is one the guilds' history holds or, in the Market's index, a listing a scan or a
-- search found gone with time left (not one the player bought, nor one its seller put up anew).
-- Two paces above them (the storage rework, step 4; the user, 2026-12-06 15:20: "We can also add
-- an "h" to the sells column for things that sell hourly ... We can also add a "m" which is for
-- items and stacks that sell like crazy, numerous per hour"; 15:25: "You can just use "hours" and
-- "minutes" rather than h and m"): `hours`, 24 or more sales in the last 3 days (one every three
-- hours); `minutes`, 48 or more in the last 24 hours (two an hour) where `hours` holds too. Every
-- pace is read from counts now (QueryUtils.PaceAddSale), sales not units: a stack of 200 bought
-- once is one sale.
-- From the demand build (gsl-demand, 2026-12-07) the six words stand and mean a wait: how long one
-- competitively priced listing of the item can expect to stand at a busy trader before it sells,
-- read from the sell rate (QueryUtils.PaceWait; its edges are QueryUtils.WAITS, one table). The
-- owner, 2026-12-07 about 03:30: "Minute means up to an hour. Hour means any number of hours, really,
-- just not a full day. It's all really subjective, but it's just supposed to show ultra-fast sells,
-- fast sells, and quick sells. If it's a day amount, that's still relatively quick. Pretty much, I
-- want to be able to determine, if I listed a competitive price, how long I can expect to wait for
-- the item to sell if it's in a high-traffic area." This supersedes the counts above (two or more
-- sales in a day, a week, ...; 24 in 3 days; 48 in 24 hours), whose numbers the ladder keeps: a
-- saved "Deals: sells at least" means the same step.
DealsUtils.TIER_DAYS = { 28, 14, 7, 1 }     -- the days the four slower words name (their edges in hours: QueryUtils.WAITS)
DealsUtils.TIER_LABELS = { [0] = "", "month", "2 wk", "week", "day", "hours", "minutes" }                       -- a table's cell
-- (Through 0.37.2: "no two sales known in four weeks", "two or more sales in four weeks", "... in two weeks",
-- "... in a week", "... in a day", "24 or more sales in 3 days", "48 or more sales in 24 hours".)
DealsUtils.TIER_WORDS = { [0] = "not known: fewer than two sales seen in four weeks", "a listing at a busy trader waits two weeks or longer", "a listing at a busy trader waits one to two weeks",
    "a listing at a busy trader waits two days to a week", "a listing at a busy trader waits about a day", "a listing at a busy trader waits hours", "a listing at a busy trader waits under an hour" }
DealsUtils.MAX_TIER = 6
-- How often an item sells, as one line of its tooltip, in the word its Sells column shows
-- (2026-12-06, part D; the user, 2026-12-06: "It would also be nice if the tooltip has that sells
-- data. Instead of "sales latest," "sales 7-day," "sales 30-day," just say how often it sells in one
-- line."): the label of its pace (TIER_LABELS), and where no pace is known (fewer than two sales known
-- in four weeks, the column's blank) these words, so not known is told from not there.
DealsUtils.PACE_UNKNOWN = "not known"

---The word for a pace: its label, read off TIER_LABELS, so a pace added there needs nothing here.
---@param tier integer|nil DealsUtils.Tier's
---@return string "minutes", "hours", "day", "week", "2 wk", "month"; PACE_UNKNOWN where none is known
function DealsUtils.PaceWord(tier)
    local label = DealsUtils.TIER_LABELS[tier or 0]
    if label == nil or label == "" then
        return DealsUtils.PACE_UNKNOWN
    end
    return label
end
-- The pace is highlighted, in the deals' gold (DEAL_COLOR), only where it is a day or faster; slower
-- paces and none known are plain, the colour of ordinary text (the user, 2026-12-06 19:00: "The pace
-- cadence should be only highlighted if it's day, hour, or minute."). This supersedes the Sells column's
-- accents of 0.30.0 (a day purple, a week blue, two weeks green; the user, 2026-12-06: "suggestions for
-- where to use green, blue, and purple accent colors") and its gold on a fast seller whose pace had no
-- accent; the words of the tooltip, beside a row and on the card were plain whatever the pace. The rule
-- goes by rank, not by word: a pace ranked above the day (hours, minutes) is highlighted as it is.
DealsUtils.DAY_TIER = 4     -- a wait of about a day (QueryUtils.WAITS); through 0.37.2 two sales inside a day

---Whether a pace is highlighted: the one rule every surface of the Sells word asks.
---@param tier integer|nil DealsUtils.Tier's
---@return boolean the pace is a day or faster
function DealsUtils.PaceHighlighted(tier)
    return (tier or 0) >= DealsUtils.DAY_TIER
end
DealsUtils.WEEK_TIER = 3    -- a wait within a week; through 0.37.2 two sales inside a week

-- A row of the Market is framed in gold, as a deal is among a trader's own results (DealsActions'
-- Frame), where it is a really good deal (the user, 2026-12-06, about 21:25: "I think that within our
-- own view, if it is a pretty high-confidence sell that frequently, the profit number is pretty large,
-- and the percent is also pretty large, then it should be a highlighted row (with a gold border on
-- that row's item)"). His words, read as numbers here, once, so a word from him changes them:
--   FRAME_CONF  "pretty high-confidence": the confidence figure 70 or more, the band from 70 to 89 and
--               the one over it (FinderUtils.ConfidenceBand; the table paints them blue and purple)
--   FRAME_TIER  "sell that frequently": two sales known inside a week or faster (WEEK_TIER)
--   "the profit number is pretty large, and the percent is also pretty large": the deal rule's own
--               floors, which the row's `deal` already holds, and on top of them the two figures the
--               settings page sets (gsl-settings, 2026-12-08; James, 2026-12-08 about 22:35: "I need the
--               ability in settings to set the threshold for the profit amount and percent for when we
--               determine that it's a super deal and it's outlined in gold"): the saved frameGoldK, the
--               thousands of gold the deal leaves at least, and framePercent, the percent of its price it
--               leaves at least, by Return, the one writer of the % the row shows. Their defaults, 3
--               (a fast seller's deal floor, GSL.Fixed.quickGoldK: the smallest margin any deal has) and
--               0, frame every row framed before them and no other.
DealsUtils.FRAME_CONF = 70
DealsUtils.FRAME_TIER = DealsUtils.WEEK_TIER
-- The two figures' ranges, the settings page's sliders': 1K to 100K, 0 to 100%.
DealsUtils.FRAME_GOLD_K_MIN, DealsUtils.FRAME_GOLD_K_MAX = 1, 100
DealsUtils.FRAME_PERCENT_MAX = 100

---A figure of Gold frame: profit at least as it is saved: whole thousands within the range. Called where it is
---written (the row, the load), never where it is read.
---@param value any
---@return integer
function DealsUtils.FrameGoldK(value)
    local k = math.floor((tonumber(value) or GSL.Fixed.quickGoldK) + 0.5)
    return math.max(DealsUtils.FRAME_GOLD_K_MIN, math.min(DealsUtils.FRAME_GOLD_K_MAX, k))
end

---A figure of Gold frame: percent at least as it is saved: a whole percent within the range. Where it is written.
---@param value any
---@return integer
function DealsUtils.FramePercent(value)
    local percent = math.floor((tonumber(value) or 0) + 0.5)
    return math.max(0, math.min(DealsUtils.FRAME_PERCENT_MAX, percent))
end

---Whether a row of the Market is framed in gold: its listing is a deal, on a price of FRAME_CONF or
---more, of an item that sells at FRAME_TIER's pace or faster, and the deal leaves at least the saved
---frameGoldK thousand gold and framePercent percent of its price. Arithmetic on the row and the saved
---data alone: nothing made, as it runs for every row drawn.
---@param row table Finder.Trade's or Finder.LiveRows' { deal: table|nil, conf: integer|nil, tier: integer|nil }
---@return boolean
function DealsUtils.GoldFrame(row)
    local deal = row.deal
    if deal == nil or (row.conf or 0) < DealsUtils.FRAME_CONF or (row.tier or 0) < DealsUtils.FRAME_TIER then
        return false
    end
    local saved = GSL.state.savedVars
    if deal.margin < saved.frameGoldK * 1000 then
        return false
    end
    local least = saved.framePercent
    return least <= 0 or (DealsUtils.Return(deal.margin, deal.price) or 0) >= least
end

---The frame's rule in force, in a line of the log: its two figures and its fixed parts.
---@param goldK integer
---@param percent integer
---@return string "profit 3K+ and 0%+, confidence 70+, sells within a week or faster, on a deal (5K+, 3K+ on a fast seller)"
function DealsUtils.FrameText(goldK, percent)
    local fixed = GSL.Fixed
    return string.format("profit %s+ and %d%%+, confidence %d+, sells within a %s or faster, on a deal (%s+, %s+ on a fast seller)", QueryUtils.Gold(goldK * 1000), percent,
        DealsUtils.FRAME_CONF, DealsUtils.TIER_LABELS[DealsUtils.FRAME_TIER], QueryUtils.Gold(fixed.dealGoldK * 1000), QueryUtils.Gold(fixed.quickGoldK * 1000))
end
-- A deal is one only on an item that sells at least this fast (GSL.Fixed.dealPace, 1: through 0.37.3 the
-- Deals: sells at least setting; 0: on any). The user, 2026-12-05: "filtered by whether or not those things actually
-- sell a moderate amount, not just that we have one sale recorded 30 days ago".
-- (DEFAULT_MIN_TIER = 1 stood here; it had no reader since the lean pass fixed the settings, 2026-12-07, and went.)

---@param tier integer
---@param rule table Deals.Rule's
---@return boolean the item sells fast enough for a listing of it to be a deal
function DealsUtils.Sells(tier, rule)
    return tier >= (rule.minTier or 0)
end

---The step of the ladder an item's sell rate says (QueryUtils.PaceWait): the wait one competitively
---priced listing can expect at a busy trader, set against the one table of edges (QueryUtils.WAITS).
---0 where no rate is proved (fewer than two sales seen in the 3 days and in the 28). A rate that is
---proved has a step, the lowest (month) where the wait it gives is past four weeks: two or more sales
---seen in four weeks are a month's step, as they were through 0.37.2 (the owner's amendment: "then
---week, two weeks, month as today"), so an item known to sell slowly keeps its word and its place
---under "Deals: sells at least month", the default (found in review, 2026-12-07: read from the proven
---rate alone, two sales in four weeks prove a wait of 34 days and fell to "not known").
---(Through 0.37.2 a pace was counts back from now, and the steps "two or more sales within a day, a
---week, two weeks, four", read from 2026-12-07 02:30 over any window the counts proved (gsl-cad; the
---owner: "the Daedra Blood maggots, is showing a sales frequency of a week, but there's tons and tons
---of sales that have happened over the course of a day"). He then asked whether that fix had been
---thought through, 2026-12-07 about 03:00; the rate is the answer. Counts back from now dated every
---going at its window's start, counted a costlier listing gone while cheaper ones stayed, and left
---out the goings at a trader whose scan was dropped: reports/demand/design.md, section 8.)
---@param pace number|nil the packed rate
---@param _now integer|nil (not read: the rate was taken at its own `now`)
---@return integer tier 0 to 6
function DealsUtils.Tier(pace, _now)
    return DealsUtils.TierOfWait((QueryUtils.PaceWait(pace)))
end

---The step a wait has: under an edge's hours, that edge's step (an hour is hours, not minutes; a day
---is day, not hours); past the last edge the lowest step.
---The one table of edges (QueryUtils.WAITS), for the front's wait (Tier) and for the wait at any price
---(the flow, QueryUtils.FlowWait; gsl-flowbuild, 2026-12-07).
---@param wait number|nil hours (QueryUtils.PaceWait, or QueryUtils.FlowWait); nil: no rate is proved
---@return integer tier 0 to 6
function DealsUtils.TierOfWait(wait)
    if not wait then
        return 0
    end
    local edges = QueryUtils.WAITS
    for index = 1, #edges do
        if wait < edges[index][1] then
            return edges[index][2]
        end
    end
    return 1
end

---A span of hours in words: "40 min", "5 h", "3 d".
local function SpanWords(hours)
    if hours < 1 then
        return string.format("%dm", math.max(1, math.floor(hours * 60 + 0.5)))
    elseif hours < 48 then
        return string.format("%dh", math.floor(hours + 0.5))
    end
    return string.format("%dd", math.floor(hours / 24 + 0.5))
end

---The longer words of an item's rate, for its card: the wait, and what it is made of.
---@param pace number|nil the packed rate
---@return string "a listing at a busy trader waits hours (about 8 h): 8 sale(s) seen in 3 days, one about every 4 h over the 14 trader(s) it is on offer at"
function DealsUtils.WaitWords(pace)
    local wait, n, perDay, _proven, offer, days = QueryUtils.PaceWait(pace)
    local tier = DealsUtils.Tier(pace)
    if not wait or perDay <= 0 then
        return DealsUtils.TIER_WORDS[0]
    end
    return GSL.Fmt("%s (about %s): %d sale(s) seen in %s, one about every %s over the %d trader(s) it is on offer at", DealsUtils.TIER_WORDS[tier], SpanWords(wait), n,
        days == 3 and "3 days" or "4 weeks", SpanWords(24 / perDay), math.floor(offer + 0.5))
end

---The second-newest of up to four times.
---@return integer|nil
function DealsUtils.Second(a, b, c, d)
    local first, second = 0, 0
    local function Take(time)
        if time and time > 0 then
            if time > first then
                first, second = time, first
            elseif time > second then
                second = time
            end
        end
    end
    Take(a)
    Take(b)
    Take(c)
    Take(d)
    return second > 0 and second or nil
end

---The faster of two paces: the one DealsUtils.Tier ranks higher, the first where they rank alike.
---(A pace is counts from the storage rework on, QueryUtils.PaceAddSale: which of two is the faster
---is read off their ranks, where through 0.33.0 the later of two times was.)
---From the demand build a pace is a rate, and one whose traders that list the item are counted (the
---Market's index's, one item's read's: it holds the guilds' sales too, shared out over those traders)
---stands before one that is not (the guilds' sales read alone would say the rate of all their
---traders together as one trader's).
---@param a number|nil a pace
---@param b number|nil
---@return number|nil
function DealsUtils.FasterPace(a, b)
    if not a then
        return b
    end
    if not b then
        return a
    end
    local countedA, countedB = select(8, QueryUtils.PaceRead(a)), select(8, QueryUtils.PaceRead(b))
    if countedA ~= countedB then
        return countedA and a or b
    end
    return DealsUtils.Tier(b) > DealsUtils.Tier(a) and b or a
end

---What deals are put in order by: how fast the item sells first, and among those that sell as
---fast, the return on the price (the user: "the deals that are most valuable are the ones that
---are just easy flips ... I'm kind of leaning on percentage as probably the best thing to go by").
---@param tier integer DealsUtils.Tier's
---@param margin integer|nil what the deal leaves; nil: no deal
---@param price integer|nil the listing's price
---@return number higher comes first
function DealsUtils.Rank(tier, margin, price)
    local percent = margin and price and DealsUtils.Return(margin, price) or 0
    return tier * 1000000 + math.max(0, math.min(999999, percent))
end
-- What a seller keeps of a price where the trader will not say (1% listing fee, 7% cut).
DealsUtils.DEFAULT_KEEP_SHARE = 0.92

local GOLD = "|cDBC14D"
local GREEN = "|c40E040"
-- A deal's own colour on a row: its margin, its frame and its prices. No item quality has it
-- brighter (a fine item's name is green, which is why the margin is not).
DealsUtils.DEAL_COLOR = { 1, 0.84, 0.25 }
local DEAL = "|cFFD640"
local OFF = "|r"
local EPSILON = 1e-6

---Words of a pace as a line of text shows them: in the deals' gold where PaceHighlighted says so, else as they are.
---@param tier integer|nil DealsUtils.Tier's
---@param words string
---@return string
function DealsUtils.PaceText(tier, words)
    if DealsUtils.PaceHighlighted(tier) then
        return DEAL .. words .. OFF
    end
    return words
end

-- A fast seller is an item the guilds sold this many times in the Days counted (GSL.Fixed.fastSales, 20); a
-- listing of one is a deal from a smaller margin (GSL.Fixed.quickGoldK, 3: 3,000), since it is sold again within
-- the day and, a material, waits in the craft bag without taking a place. Both were settings through 0.37.3.
-- (DEFAULT_FAST_SALES = 20 and DEFAULT_QUICK = 3000 stood here; they had no reader since the lean pass and went.)

---@param guildSales integer|nil the guilds' sales of the item in the Days counted
---@param rule table { threshold: integer, quick: integer, fastSales: integer (0: no item is a fast seller) }
---@return boolean the item is a fast seller
function DealsUtils.Fast(guildSales, rule)
    return (rule.fastSales or 0) > 0 and (guildSales or 0) >= rule.fastSales
end

---@param guildSales integer|nil
---@param rule table
---@return integer the margin a listing of the item has to leave to be a deal
function DealsUtils.Floor(guildSales, rule)
    if DealsUtils.Fast(guildSales, rule) then
        return math.min(rule.quick or rule.threshold, rule.threshold)
    end
    return rule.threshold
end

---The share of a price its seller keeps, from what the trader takes of a probe price.
---@param probe integer a price
---@param fee integer the listing fee on it
---@param cut integer the trader's cut of it
---@return number between 0 and 1
function DealsUtils.KeepShare(probe, fee, cut)
    if type(probe) ~= "number" or probe <= 0 or type(fee) ~= "number" or type(cut) ~= "number" or fee + cut <= 0 or fee + cut >= probe then
        return DealsUtils.DEFAULT_KEEP_SHARE
    end
    return (probe - fee - cut) / probe
end

---What a sale leaves its seller after the listing fee and the trader's cut: the one writer of that figure (gsl-trades,
---card 2: a deal's margin and an own sale's net on the Trades tab are both it).
---@param price number what the sale went for
---@param keepShare number DEFAULT_KEEP_SHARE, or KeepShare's from the game's figures
---@return integer
function DealsUtils.Net(price, keepShare)
    return math.floor(price * keepShare + EPSILON)
end

---The gold left after buying a listing and selling it at an average, fee and cut paid.
---@param price integer the listing's price
---@param stack integer
---@param average number the price for one it would sell at
---@param keepShare number
---@return integer negative where the listing costs more than it would bring
function DealsUtils.Margin(price, stack, average, keepShare)
    return DealsUtils.Net(average * stack, keepShare) - price
end

---A price's speed in words (gsl-flowbuild, 2026-12-07; QueryUtils.FlowSpeed), for a card and the listing screen.
---@param speed number|nil percent a day; nil: not known
---@return string "not known", "steady", "rising 7.4% a day", "falling 2.8% a day"
function DealsUtils.SpeedWords(speed)
    local step = QueryUtils.FlowStep(speed)
    if not step then
        return DealsUtils.PACE_UNKNOWN
    elseif step == 0 then
        return "steady"
    end
    return string.format("%s %.1f%% a day", speed > 0 and "rising" or "falling", math.abs(speed))
end

-- The price's arrow (gsl-flowbuild, 2026-12-07; the owner, about 04:15: "I like the idea of adding a rising or
-- falling symbol, probably colored too, based on how rapidly it is up or down, seemingly."): the game's own gamepad
-- arrows, inline in a label's text, taking the colour of the text around them. No arrow characters (the verifier's
-- amendment 11: "The trend uses the game's arrow textures, not ▲▼ characters, until a console has shown those
-- characters."). An inline texture of the game's art is how the Market's Conf column draws its tick (TableUtils.CONF_ICON).
DealsUtils.ARROW_UP = "|t24:24:EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds:inheritcolor|t"
DealsUtils.ARROW_DOWN = "|t24:24:EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds:inheritcolor|t"
local RED = "|cFF4040"

---The arrows of a speed's step (QueryUtils.FlowStep): one for a slow move, two for a faster one, the two in colour
---for a fast one, green rising and red falling (the router's call a; the design's choice 1).
---@param step integer|nil
---@return string "" where the speed is not known or steady
function DealsUtils.SpeedArrow(step)
    if not step or step == 0 then
        return ""
    end
    local one, size = step > 0 and DealsUtils.ARROW_UP or DealsUtils.ARROW_DOWN, math.abs(step)
    local arrows = size >= 2 and (one .. one) or one
    if size >= 3 then
        return (step > 0 and GREEN or RED) .. arrows .. "|r"
    end
    return arrows
end

---A wait in the Sells ladder's own word with its figure, for a row: "hours (about 8 h)".
---@param wait number|nil hours; nil: no rate
---@return string
function DealsUtils.WaitShort(wait)
    if not wait then
        return DealsUtils.PACE_UNKNOWN
    end
    -- (A wait past four weeks keeps the ladder's lowest word, "month", with its figure beside it: the first half's
    -- TierOfWait as its review left it, any proved rate keeps "month". Before that merge this said "slower".)
    return string.format("%s (about %s)", DealsUtils.TIER_LABELS[DealsUtils.TierOfWait(wait)], SpanWords(wait))
end

---Those ahead of a listing in words: how many are listed at or under its price, and what they count for by their
---traders' traffic where that differs (a quiet trader's listing counts for less, a tied one for a half).
---@return string "none", "12", "29 (28 by traffic)", "5 (2.5 by traffic)"
local function AheadWords(ahead, cheaper, tied)
    local listed = (cheaper or 0) + (tied or 0)
    if listed == 0 then
        return "none"
    end
    local count = QueryUtils.Number(listed)
    local by = (ahead or 0) >= 10 and QueryUtils.Number(ahead) or (string.format("%.1f", ahead or 0):gsub("%.0$", ""))
    return by == count and count or string.format("%s (%s by traffic)", count, by)
end

---The Create Listing screen's rows of an item's flow at the price shown (the design's rule E as amended: amendment
---11, rows of the game's own price-row template, not one sentence; TSC stays in its own row). Each { label, figure }.
---@param at table { price: for one, wait, ahead, cheaper, tied (QueryUtils.FlowWait's and FlowAhead's at it), speed, now: what it goes for now, nowWait: the wait there }
---@return table { wait, ahead, trend, now|nil }: `now` only where the price is above what the item goes for now
function DealsUtils.FlowRows(at)
    local step = QueryUtils.FlowStep(at.speed)
    local rows = {
        wait = { "Sells in", DealsUtils.WaitShort(at.wait) },
        ahead = { "Ahead of it", AheadWords(at.ahead, at.cheaper, at.tied) },
        trend = { "Price trend", step == nil and DealsUtils.PACE_UNKNOWN or step == 0 and "steady" or string.format("%s %.1f%% a day", DealsUtils.SpeedArrow(step), math.abs(at.speed)) },
    }
    if at.now and at.nowWait and at.price and at.price > at.now + 0.5 then
        rows.now = { "At " .. QueryUtils.Each(math.floor(at.now + 0.5)), DealsUtils.WaitShort(at.nowWait) }
    end
    return rows
end

---The TSC gap's words (the design's "TSC's figure and its gap"; the owner, 2026-12-07 about 04:15: "TSC is a static
---snapshot that could be weeks old"): TSC's figure is what other players see, said beside the live price where the
---two stand FLOW.TSC_GAP apart or more, either way. It changes no figure.
---@param tsc number|nil TSC's figure for one
---@param live number|nil what the item goes for now, or its Fair Price
---@param word string|nil what `live` is called: "live" (nil), or "listed" where it is the listings' price alone, no sale behind it
---@return string|nil "Others see TSC 61.3K; live 150K (2.4x)"
function DealsUtils.TscGap(tsc, live, word)
    if not (tsc and live) or tsc <= 0 or live <= 0 then
        return nil
    end
    if math.max(live / tsc, tsc / live) < 1 + QueryUtils.FLOW.TSC_GAP then
        return nil
    end
    return string.format("Others see TSC %s; %s %s (%.1fx)", QueryUtils.Gold(tsc), word or "live", QueryUtils.Gold(live), live / tsc)     -- (gsl-close, 2026-12-07: the card's gold by the one formatter; exact through 0.40.0)
end

---The card's lines of an item's flow.
---(Where the item has too few sales for a recent side, QueryUtils.FlowRecent's nil, NOW is the listings' own clear price
---with no sale behind it: the card says so and does not call it what the item goes for, and the gap's word is "listed".
---The review of the flow build, F3: the Warcaller's lead, no sale known, read "Goes for now: 8,800" and "live 8,800".)
---@param at table { fair, wait, ahead, cheaper, tied (at Fair), now, recent (the recent side; nil: too few sales), conf, confNow, speed, recentSide, olderSide, tsc }
---@return string[]
function DealsUtils.FlowCard(at)
    local FLOW = QueryUtils.FLOW
    local lines = {}
    if at.fair then
        -- ("none ahead", "12 ahead", "5 ahead (2.5 by traffic)")
        local ahead = AheadWords(at.ahead, at.cheaper, at.tied)
        local count, by = string.match(ahead, "^(%S+)(.*)$")
        -- (gsl-close, 2026-12-07, the router's call A9: the card's flow lines write gold by the one formatter (the sell
        -- screen alone keeps exact gold), and a wait not known leaves its clause out, as every other surface leaves an
        -- unknown pace out. Through 0.40.0: "At Fair Price 1,867: ...", "At Fair Price 600: sells in not known, none ahead".)
        lines[#lines + 1] = string.format("At Fair Price %s: %s%s ahead%s", QueryUtils.Gold(at.fair), at.wait and ("sells in " .. DealsUtils.WaitShort(at.wait) .. ", ") or "", count, by)
        if at.now and math.floor(at.now + 0.5) < math.floor(at.fair + 0.5) then
            if at.recent then
                lines[#lines + 1] = string.format("Goes for now: %s", QueryUtils.Gold(at.now))
                    .. ((at.conf and at.confNow) and string.format("; confidence %d against it (%d in the Fair Price)", at.confNow, at.conf) or "")
            else
                lines[#lines + 1] = string.format("Too few sales to say what it goes for now; the cheapest listings stand near %s", QueryUtils.Gold(at.now))
                    .. ((at.conf and at.confNow) and string.format("; confidence %d against that (%d in the Fair Price)", at.confNow, at.conf) or "")
            end
        end
    end
    local step = QueryUtils.FlowStep(at.speed)
    local recentN, olderN, days = at.recentSide and at.recentSide.n or 0, at.olderSide and at.olderSide.n or 0, FLOW.RECENT_H / 24
    if step == nil then
        lines[#lines + 1] = string.format("Price trend: %s (%d sales in %s, %d before; %d a side are needed)", DealsUtils.PACE_UNKNOWN, recentN, QueryUtils.Span(days * 86400), olderN, FLOW.MIN_SALES)
    else
        lines[#lines + 1] = string.format("Price trend: %s%s (%d sales in %s against %d before)", step ~= 0 and (DealsUtils.SpeedArrow(step) .. " ") or "", DealsUtils.SpeedWords(at.speed), recentN, QueryUtils.Span(days * 86400), olderN)
    end
    lines[#lines + 1] = DealsUtils.TscGap(at.tsc, at.now or at.fair, (at.now and not at.recent) and "listed" or nil)
    return lines
end

---A listing as a question of flow (gsl-flowbuild, 2026-12-07; QueryUtils, "the flow: the deal"): bought and
---put up again at a busy trader, what it resells at within the limit and what that leaves. The owner,
---2026-12-07: "It all kind of hinges on the flow of traffic and demand, not necessarily just two within
---15%. It's got to be, I think, more intelligent than that."
---@param flow table one item's flow (Finder.Flow's: line, pace, fair, recent, soldStack)
---@param price integer the listing's price
---@param stack integer
---@param skip integer|nil the listing's place in the flow's line (left out of those ahead); nil: it is not in the line
---@param guildSales integer|nil the guilds' sales of the item in the Days counted (the floor's: DealsUtils.Floor)
---@param rule table Deals.Rule's
---@param keepShare number
---@return table { now, lots, limit, resale|nil, wait|nil, margin|nil, floor, deal: boolean, why: "rate"|"wait"|"floor"|nil, skip }
function DealsUtils.Flow(flow, price, stack, skip, guildSales, rule, keepShare)
    local _w1, _n, _perDay, proven = QueryUtils.PaceWait(flow.pace)
    -- (NOW with the bought listing left out: it no longer stands ahead of its own resale.)
    local now = QueryUtils.FlowNow((QueryUtils.FlowClear(flow.line, flow.fair, proven, skip)), flow.recent)
    local lots = QueryUtils.FlowLots(stack, flow.soldStack)
    local limit = QueryUtils.FlowLimit(rule.minTier)
    local resale, wait, why = QueryUtils.FlowResale(flow.line, now, flow.pace, limit, skip, lots)
    local floor = DealsUtils.Floor(guildSales, rule)
    local margin = resale and DealsUtils.Margin(price, stack, resale, keepShare) or nil
    local deal = margin ~= nil and margin >= floor
    if resale and not deal then
        why = "floor"
    end
    return { now = now, lots = lots, limit = limit, resale = resale, wait = wait, margin = margin, floor = floor, deal = deal, why = why, skip = skip }
end

---A listing judged by flow, in words, for a card that describes it (gsl-flowbuild, 2026-12-07). The deal's limit
---is said here in its own words (the verifier's amendment 8 asked it of the help text of "Deals: sells at least",
---which left the settings page with the lean pass the same night: the limit is GSL.Fixed.dealPace read as a wait).
---(The deal's NOW is worked with the bought listing left out of its own line, DealsUtils.Flow: where that puts the
---resale above what the item goes for with the listing standing, the card's figure, the words say which price it is.
---The review of the flow build, F1: the Chameleon Phial's stack of 42 read "Goes for now: 1,071" and a resale at 1,406
---on one card with no word between them.)
---@param verdict table DealsUtils.Flow's
---@param standing number|nil what the item goes for now with the listing standing (the flow's `now`); nil: not known
---@return string
function DealsUtils.FlowDealWords(verdict, standing)
    local lots = (verdict.lots or 1) > 1 and string.format(" as %d listings", verdict.lots) or ""
    local once = (standing and verdict.resale and verdict.resale > standing + 0.5) and ", what it goes for once this one is bought" or ""
    if verdict.deal then
        return string.format("Put up again at %s%s: sells in %s%s, leaves %s", QueryUtils.Gold(verdict.resale), once, DealsUtils.WaitShort(verdict.wait), lots, QueryUtils.Gold(verdict.margin))     -- (gsl-close, 2026-12-07: the card's gold by the one formatter, here and on the next line; exact through 0.40.0)
    elseif verdict.why == "floor" then
        return string.format("Put up again at %s%s%s it leaves %s, under the deal floor of %s: no deal by flow", QueryUtils.Gold(verdict.resale), once, once ~= "" and "," or "", QueryUtils.Gold(verdict.margin), QueryUtils.Gold(verdict.floor))
    elseif verdict.why == "wait" then
        return string.format("Put up again%s it would wait longer than %s, the deal's limit: no deal by flow", lots, verdict.limit and SpanWords(verdict.limit) or "any limit")
    end
    return "How fast it sells is not known: no deal by flow"
end

---A listing against both averages.
---@param price integer
---@param stack integer
---@param tsc number|nil TSC Price Fetcher's average for one
---@param guild number|nil the guilds' average for one
---@param guildSales integer the sales behind it
---@param keepShare number
---@return integer|nil margin the lower of the two margins there are; nil with no average to go by
---@return integer|nil marginTsc
---@return integer|nil marginGuild nil where the guilds sold it too rarely to say
---@return integer|nil marginWent nil where too few listings of it were seen to sell
---(0.31.0: a third figure, `went`: what listings of it at other traders probably sold for, the
---middle of them, GoneUtils.Middle. The lowest of the three is the margin, as of the two before.)
function DealsUtils.Judge(price, stack, tsc, guild, guildSales, keepShare, went)
    local marginTsc = type(tsc) == "number" and tsc > 0 and DealsUtils.Margin(price, stack, tsc, keepShare) or nil
    local marginGuild = type(guild) == "number" and guild > 0 and (guildSales or 0) >= DealsUtils.MIN_GUILD_SALES and DealsUtils.Margin(price, stack, guild, keepShare) or nil
    local marginWent = type(went) == "number" and went > 0 and DealsUtils.Margin(price, stack, went, keepShare) or nil
    local margin = marginTsc
    if marginGuild and (not margin or marginGuild < margin) then
        margin = marginGuild
    end
    if marginWent and (not margin or marginWent < margin) then
        margin = marginWent
    end
    return margin, marginTsc, marginGuild, marginWent
end

---The lowest of the figures there are for what an item goes for.
---@param tsc number|nil|false TSC's average
---@param guild number|nil|false the guilds' average, where it counts
---@param went number|nil|false what listings of it probably sold for
---@return number|nil
function DealsUtils.Lowest(tsc, guild, went)
    local lowest = tsc or nil
    if guild and (not lowest or guild < lowest) then
        lowest = guild
    end
    if went and (not lowest or went < lowest) then
        lowest = went
    end
    return lowest
end

-- (DealsUtils.Signed, a signed gold with commas ("+7,930"), went with its last caller: QueryUtils.SignedGold writes a
-- profit everywhere. gsl-close, 2026-12-07.)

---What a margin is of the price paid, in whole percent.
---@param margin integer
---@param price integer|nil
---@return integer|nil nil without a price
function DealsUtils.Return(margin, price)
    if type(price) ~= "number" or price <= 0 then
        return nil
    end
    -- (gsl-close, 2026-12-07, the router's call V15: the one rounding of a percent, a half away from zero as gold
    -- rounds, so a loss of exactly 12.5% reads -13% on every page beside a gold loss of 12.5 that reads -13. Through
    -- 0.40.0 math.floor(x + 0.5): -12%. The one value shown that changes, by one, and only at exactly n.5 of a loss.)
    return QueryUtils.Round(margin / price * 100)
end

---The mark a deal's row carries after its name: the gold it leaves and what that is of the price,
---since 10,000 on a listing of 500,000 is not worth the errand.
---@param margin integer
---@param price integer|nil the listing's price
---@return string "+7.93K 32%" in the deal colour ("+7.93K" without a price)
function DealsUtils.Mark(margin, price)
    local share = DealsUtils.Return(margin, price)
    -- (On the one gold formatter, as the Market's Profit says the same margin: review R2 of 0.33.0,
    -- F2; the user asked for K and M with three figures on every table. Until then QueryUtils.Short:
    -- "+12k" where the Market said "+12.5K", and "1000k" for 999,500. A mark is only of a margin
    -- above 0, so its sign is always "+".)
    return DEAL .. QueryUtils.SignedGold(margin) .. (share and string.format(" %d%%", share) or "") .. OFF
end

---The tooltip's lines for the listing the cursor is on.
---@param marginTsc integer|nil
---@param marginGuild integer|nil
---@param threshold integer margins from here up are written in green
---@param marginListed integer|nil what it leaves sold at the Market's figure for the item, where that is less than by its own averages
---@param whose string|nil that figure: "gear" (the lowest average of any kind of the gear), else what its listings ask
---@param deal boolean|nil the row's own verdict (DealsUtils.IsDeal: the floor AND how fast it sells), which alone decides the deals' gold; nil: a caller with no row, by the floor alone
---@return string[]|nil nil with no average to go by
function DealsUtils.Lines(marginTsc, marginGuild, threshold, marginListed, whose, marginWent, deal)
    local lines = {}
    -- The deals' gold is what makes it a deal: where the Market has a price for it, only that one can, above
    -- its averages as well as below them (2026-12-06, part C; through part B: "where its listings ask
    -- less than its averages, only theirs can").
    -- (flowmkt, 2026-12-07; the values audit's V1 and V12. The owner, 2026-12-07: "there should be a focus on
    -- consistency: pretty much looking for where values surface in different places, making sure all the values
    -- are correct and the same everywhere." And 2026-12-06: "Everywhere throughout our add-on should definitely
    -- be using the same prices". So where the Market has a price there is ONE line, the profit by it, which is
    -- the figure the mark on the row is judged by; through 0.39.0 three more stood above it, the profit against
    -- TSC's, the guilds' and the sold average, none of them the row's. With no Market price the averages are
    -- what the listing is judged by, and their lines stay. And a deal is the deals' gold here as on a row
    -- (DEAL, FFD640); through 0.39.0 it was a green of the tooltip's own, 40E040, where green in the same
    -- tooltip also meant a confidence of 40 to 69.)
    -- (The review of flowmkt, 2026-12-07, its blocker: the colour is the ROW's verdict, the one its mark is given
    -- by, DealsUtils.IsDeal. By the floor alone a line was in the deals' gold on a listing with no mark: an item
    -- no sale is proved of, or one whose TSC average alone leaves the floor while the lowest does not.)
    local function Line(text, margin)
        if margin then
            local gold = margin >= threshold
            if deal ~= nil then
                gold = deal
            end
            -- (By the one formatter of gold, signed: QueryUtils.SignedGold, 2026-12-06, part D; DealsUtils.Signed through part C.)
            lines[#lines + 1] = string.format("Resell at %s: %s%s%s net", text, gold and DEAL or GOLD, QueryUtils.SignedGold(margin), OFF)
        end
    end
    if marginListed then
        Line(whose == "gear" and "its level's price" or whose == "average" and "the Market's price" or "what its listings ask", marginListed)
        return lines
    end
    Line("TSC avg", marginTsc)
    Line("guild avg", marginGuild)
    Line("sold avg", marginWent)
    if #lines == 0 then
        return nil
    end
    return lines
end

---Whether a listing at a trader is a deal: what it leaves reaches the floor the item has today AND the item
---sells as fast as deals ask. The one verdict of a trader's page: the mark on the row, the page's count of deals
---and the colour of the tooltip's margin all ask it (flowmkt's review, 2026-12-07; the owner, 2026-12-07: "making
---sure all the values are correct and the same everywhere"). Through 0.39.0 the two marks wrote the test out
---themselves and the tooltip asked the floor alone.
---@param margin integer|nil what the listing leaves by the figure it is judged by (DealsActions' Judge)
---@param guildSales integer|nil
---@param tier integer|nil how fast it sells (DealsUtils.Tier)
---@param rule table Deals.Rule's
---@return boolean
function DealsUtils.IsDeal(margin, guildSales, tier, rule)
    return margin ~= nil and margin >= DealsUtils.Floor(guildSales, rule) and DealsUtils.Sells(tier or 0, rule)
end

---Best first; among equals, the listing higher up the page.
---@param deals table[] each { margin = integer, slot = integer }
function DealsUtils.Sort(deals)
    table.sort(deals, function(a, b)
        if a.margin ~= b.margin then
            return a.margin > b.margin
        end
        return a.slot < b.slot
    end)
end

---The deal the Next Deal button goes to: the one after the deal the cursor is on, the best otherwise.
---@param count integer deals on the page
---@param current integer|nil the position of the deal the cursor is on
---@return integer|nil
function DealsUtils.NextPosition(count, current)
    if count <= 0 then
        return nil
    end
    if not current then
        return 1
    end
    return current % count + 1
end

GSL.DealsUtils = DealsUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("DealsUtils")
end
