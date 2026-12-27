-- ItemCard: the action `card`, on no button: run by its id where no screen can be opened (the lookup's held
-- button, the trader's results), Actions.Get("card").run(link, place), it shows the item's card over whatever
-- screen is up (Card.Show) once its two readings have ended, a frame or two later.
--
-- The card (fourteen lines at most):
--   title   the item's name
--   text    "Here: <price for one> (<stack>), <price> in all" (or "Here: <price>") where the place it was run from
--           was given a listing's `total` and `stack`; the Fair Price line with its confidence mark, of the level of
--           the link's own kind; "Sells: <tier word> (about <span>)", in the deals' gold at a day or faster
--   lines   "<count> listed at <traders> of <traders read> trader(s), cheapest first" (or "No trader scan is
--           kept"); the cheapest listings, a line each: "<price for one> (<stack>)  <guild>  seen <when>" and the
--           signed profit of a deal; "None listed"; "and <n> more, dearer"; then "Your guilds' sales", "Sales
--           Latest: <when>" (where the latest is a day's sum, its day and count as the Sales page words them,
--           ItemSales.Day: "Sales Latest: 9d-10d ago (12 sales that day)") and "Sales <days>d: <sales> sales,
--           <price for one> avg" of the days counted, or "None on record". The listings take the lines the sales
--           leave
--   buttons none but Back
--
--   ItemCard.Show(link, place) -> true or false   the same as the action's run; false where the link is no item
--                                                 the facts hold (no listing or sale of it was ever read): then he
--                                                 is told so by the item's name (one ui U26 line), since the card
--                                                 stands in for a press that opened nothing, and a press must never
--                                                 end with nothing on the screen and no word (console.log
--                                                 102001-102003, 114305: holds in the bank that showed nothing)
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Settings = GM.Settings
local Items = GM.Items
local Traders = GM.Traders
local Figures = GM.Figures
local ItemReadings = GM.ItemReadings
local Actions = GM.Actions
local Card = GM.Card
local Alert = GM.Alert
local ItemInfo = GM.ItemInfo
local ItemWords = GM.ItemWords
local Cells = GM.Cells
local ItemSales = GM.ItemSales
local Still = GM.Still
local Evidence = GM.Evidence

local ItemCard = {}

local LINES = 14
local LISTINGS, SALES = "card: listings", "card: sales"

local asked = { link = nil, item = 0, kind = 0, here = nil, now = 0 }
local L, S = nil, nil
-- The item's figures the card words, taken in the step that has it made (ItemReadings.Listings' `made`): the readings end
-- frames apart, and another item may be made between.
local F = { count = 0, traders = 0, seen = 0, seenEach = 0, price = 0, conf = 0, tier = 0, wait = 0 }

local function Here(place)
  local given = place and place.given
  local total, stack = given and tonumber(given.total), given and tonumber(given.stack)
  if not (total and stack and stack >= 1) then
    return nil
  end
  if stack > 1 then
    return "Here: " .. Text.Gold(total / stack) .. " (" .. Text.Whole(stack) .. "), " .. Text.Gold(total) .. " in all"
  end
  return "Here: " .. Text.Gold(total)
end

local function Took(made)
  F.count, F.traders, F.seen, F.seenEach = made.count, made.traders, made.seen, made.seenEach
  local _
  F.price, F.conf, _, F.tier, F.wait = Figures.Level(Figures.Kind(asked.kind))
end

local function Top()
  local text = asked.here
  local fair = ItemWords.Fair(F.price, F.conf)
  if fair then
    text = text and (text .. "\n" .. fair) or fair
  end
  if F.tier > 0 then
    local sells = "Sells: " .. Cells.Sells(F.tier) .. " (about " .. Text.Span(F.wait * 3600) .. ")"
    text = text and (text .. "\n" .. sells) or sells
  end
  return text or ""
end

local function SalesLines(out)
  out[#out + 1] = "Your guilds' sales"
  if S.n == 0 then
    out[#out + 1] = "None on record"
    return
  end
  local latest = S.order[1]
  if S.summed[latest] == 1 then
    local day, _, sales = ItemSales.Day(S, latest, asked.now)
    out[#out + 1] = "Sales Latest: " .. day .. " ago (" .. sales .. ")"
  else
    out[#out + 1] = "Sales Latest: " .. Text.Ago(asked.now - S.time[latest])
  end
  if F.seen > 0 then
    out[#out + 1] = "Sales " .. Text.Whole(Settings.Get("daysCounted")) .. "d: " .. Text.Count(F.seen) .. " sales, "
      .. Text.Gold(F.seenEach) .. " avg"
  end
end

local function ListingLine(slot)
  local seen, now = L.seen[slot], asked.now
  local line = Cells.Price(L.each[slot], L.stack[slot], 0) .. "  " .. ItemWords.Guild(L.trader[slot]) .. "  seen "
    .. Cells.Ago(seen, now, Still.There(L.ends[slot] - Evidence.LISTING_S, seen, now))
  if L.deal[slot] == 1 then
    return line .. "  " .. Text.SignedGold(L.margin[slot])
  end
  return line
end

local function Ready()
  if L.pending or S.pending then
    return
  end
  local sales = {}
  SalesLines(sales)
  local lines = {}
  if Traders.Count() == 0 then
    lines[1] = "No trader scan is kept"
  else
    lines[1] = Text.Count(F.count) .. " listed at " .. Text.Count(F.traders) .. " of " .. Text.Count(Traders.Count())
      .. " trader(s), cheapest first"
  end
  local room = LINES - #sales - 1
  if L.n == 0 then
    lines[#lines + 1] = "None listed"
  else
    local shown = L.n <= room and L.n or room - 1
    for position = 1, shown do
      lines[#lines + 1] = ListingLine(L.order[position])
    end
    if shown < L.n then
      lines[#lines + 1] = "and " .. Text.Count(L.n - shown) .. " more, dearer"
    end
  end
  for i = 1, #sales do
    lines[#lines + 1] = sales[i]
  end
  if ItemReadings.Let(LISTINGS) then          -- (the card is words: a heavy item's rows go)
    L = nil
  end
  if ItemReadings.Let(SALES) then
    S = nil
  end
  Card.Show({ title = Items.Name(asked.item) or "", text = Top(), lines = lines })
end

function ItemCard.Show(link, place)
  local item, kind = Items.Find(link)
  if not item then
    local name = ItemInfo.Named(link)
    Alert.Tell("ui U26", "Nothing to show for " .. (name and ItemInfo.Title(name) or "this item")
      .. ": no listing or sale of it has been seen yet.")
    return false
  end
  asked.link, asked.item, asked.kind, asked.here, asked.now = link, item, kind, Here(place), Clock.Seconds()
  L = ItemReadings.Listings(LISTINGS, item, { sort = "each", made = Took }, Ready)
  S = ItemReadings.Sales(SALES, item, Ready)
  return true
end

Actions.Declare({ id = "card", label = "Card", run = ItemCard.Show })

GM.ItemCard = ItemCard
