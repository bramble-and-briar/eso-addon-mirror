-- MarketWords: the Market's words. Every cell of a Market row is worded here from numbers the engine handed over
-- (a reading's columns, Figures' record), with Text as the one writer of each kind of figure; the filters' words
-- and the texts of an empty table are here too. Nothing is worked out: a colour is picked by the bands the
-- specification names (R/features/spec.md, section 1).
--
--   Words.HEADERS              by column id: the header's text (the confidence column's is the game's check mark)
--   Words.ABOUT                by column id: what the column means, beside its header (Views: about); the name's
--                              as nameShopping where the Shopping List add-on is loaded
--   Words.Name(name, level, quality, starred, listed, short)   the name in its quality's colour, a gear's level word in
--                              brackets after it, its marks before it (Colours.Marked): the Buy List's star where
--                              starred, the Shopping List's asterisk where listed, the Short List's green star where short
--   Words.Conf(price, conf)    the confidence, coloured by its band; a grey "-" with no price
--   Words.Count(n)             a count with separators
-- A row's Age, Price, Profit, %, Sells and Seen, and a gear's level word, are base/Cells', as on every page. A Buy
-- List row and a Shopping List row are worded as a Market row is, colours and all (James, 2026-12-12: "It should be
-- nearly identical to the actual market page, like the coloring and everything").
--   Words.GONE                 a Buy List entry's Seen where the facts no longer hold its listing standing
--   Words.FILTERS              the view's filters, as Views.Declare takes them
--   Words.WITH_SHOPPING        the same with the Shopping List's tick after the Buy List's: the view's filters where
--                              the Shopping List add-on is loaded
--   Words.SHOPPING             that tick's id, the one the left stick's click toggles (Views: stick)
--   Words.BuyListCount(count)  the Buy List tick's count, drawn after its label: "Buy List (3)"; the Shopping
--                              List's alike
--   Words.SeenWithin(id) -> seconds, fresh   a Seen option's span in seconds (nil for any time), and true for
--                              Fresh: the listing the row stands for is likely still there (engine/Relevance's rule)
--   Words.PANEL                the opener's id: "Filters" in the row, which opens the Filters panel
--                              (market/Panel.lua) where the rest of the filters are set: the Category tree's (the
--                              panel's filter "category", MarketTree) and a trader search's own ("search",
--                              MarketSearch)
--   Words.On(filters)          the filters that are on, as the empty texts name them, in full words ("Seen in 6
--                              Hours", "in Furnishings / Lights", "Legendary"): the sentence that explains the
--                              row's short "6h"
--   Words.READING, NO_SCAN, FAILED, EMPTY_LIST, EMPTY_SHOPPING; Words.NoRoom(poolMb); Words.NoMatch(words, on, named)
--                              the texts of a table with no row. named is how many items the words alone find
--                              (nil: not counted)
--
-- Every colour is chosen by Colours, the one rule of an item row's look on every page.
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local Views = GM.Views
local Tree = GM.MarketTree

local Words = {}

local PanelCount                -- (below: the opener's words)

Words.HEADERS = {
  name = "Item", conf = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t", count = "Listings",
  age = "Age", price = "Price", profit = "Profit", percent = "%", sells = "Sells", seen = "Seen",
}

Words.ABOUT = {
  icon = "The item's picture.",
  name = "The item's name, in the colour of its quality; a star before it means it is on your Buy List, and gear shows its level in brackets.",
  nameShopping = "The item's name, in the colour of its quality; a star before it means it is on your Buy List, a purple asterisk that it is on your Shopping List or one of its saved searches finds it, and gear shows its level in brackets.",
  conf = "How sure the Fair Price is, from 0 to 100: the more sales and listings agree, the higher. Green from 40, blue from 70, purple from 90; a grey dash means no Fair Price yet.",
  count = "How many listings of the item stand at the traders you have scanned.",
  age = "How long the listing this row shows has been up: the one that leaves the most profit, else the cheapest.",
  price = "The price for one, the stack in brackets, then after the slash the item's Fair Price: what it usually sells for, derived from sales and listings.",
  profit = "What the whole stack costs, then what you would make selling it again at the Fair Price after the trader's fee: gold for a gain, dim for a loss.",
  percent = "That profit as a share of what you pay. Gold when the listing is a deal.",
  sells = "About how long the item takes to sell: minutes, hours, a day, a week, two weeks or a month. Gold when it sells within a day.",
  seen = "How long ago the listing was last seen standing, by a scan of its trader or a search: green within 6 hours, orange in 3 days, red older; faded where it has more likely gone than not.",
}

function Words.Name(name, level, quality, starred, listed, short)
  local text = name
  if level ~= "" then
    text = text .. " (" .. level .. ")"
  end
  return Colours.Marked(Colours.Quality(text, quality), starred, listed, short)
end

function Words.Conf(price, conf)
  if price <= 0 then
    return Colours.Dim("-")
  end
  return Colours.Conf(Text.Whole(conf), conf)
end

function Words.Count(n)
  return Text.Count(n)
end

Words.GONE = "Gone"

-- ---------------------------------------------------------------- the filters

-- A Seen option: its span, how the page's sentence of the filters in force names it, and its words in the filter
-- row after "Seen: " and in its list: the span as the add-on writes every span (Text.Span: "30m", "24h", "7d"), so
-- the row has room (James: "[Seen] could use our shorthand, where it's like 30m or 6h instead of the full text").
local SEEN = {
  { id = "any", label = "Any" },
  { id = "m30", seconds = 1800, said = "Seen in 30 Minutes" },
  { id = "h2", seconds = 7200, said = "Seen in 2 Hours" },
  { id = "h6", seconds = 21600, said = "Seen in 6 Hours" },
  { id = "h24", seconds = 86400, said = "Seen in 24 Hours" },
  { id = "w1", seconds = 604800, said = "Seen in 1 Week" },
}
for i = 2, #SEEN do
  SEEN[i].label = Text.Span(SEEN[i].seconds)
end
SEEN[#SEEN + 1] = { id = "fresh", label = "Fresh", said = "Likely Still There", fresh = true }
local TICKS = { { id = "deals", label = "Deals" }, { id = "fast", label = "Fast Sellers" }, { id = "scalp", label = "Scalp Candidates" } }

Words.FILTERS = {
  { id = "deals", kind = "tick", label = "Deals", default = true,
    about = "Shows only items with a deal: a listing you could buy and sell again at the item's Fair Price, after the trader's fee, for at least the profit your settings ask, of an item that sells fast enough for them. A deal's percent figure is gold." },
  -- In the row by their short words (James: "shorten 'fast sellers' to just 'fast' ... 'scalp candidates' to just
  -- 'scalp'"); the empty table's sentence (Words.On) keeps the full names.
  { id = "fast", kind = "tick", label = "Fast Sellers", short = "Fast", default = false,
    about = "Shows only fast sellers: items your guilds' sales history holds many sales of in the last days (20 in 7 days unless you changed the settings). A fast seller needs less profit to be a deal." },
  { id = "scalp", kind = "tick", label = "Scalp Candidates", short = "Scalp", default = false,
    about = "Shows only items you could buy out and list again at your own price: 5 listings or fewer in all, a Fair Price of 10K or more, and a sale known in the last 28 days (or, with none, a TSC price and a listing put up in the last 14 days)." },
  -- The two lists of the player's choose the rows alone, one at a time (Views: alone).
  { id = "buyList", kind = "tick", label = "Buy List", default = false, alone = true,
    about = "Shows only the listings you put on your Buy List (Add to Buy List on a listing's row), each a row of its own, to buy when you next stand at its trader. The count is how many it holds. While it is on, the other filters are set aside." },
  -- The Filters panel's opener, where the Category filter went (James, 2026-12-19: "it could be a filters button or
  -- something like that, which pops open all the filters that you could possibly use to browse the market"; "the
  -- category is kind of redundant. I think you should probably move that into filters").
  { id = "panel", kind = "open", label = "Filters",
    words = function(values) return PanelCount(values) end,
    open = function() GM.MarketPanel.Open() end,
    about = "Opens every filter the Market browses by beside the list: the trader's own categories, which you can show or hide, quality, level, price and each category's own filters, and Square saves them as a search on your Shopping List. Triangle opens it too." },
  { id = "category", kind = "panel", label = "Category", stays = true,   -- the click leaves them (James, 2026-12-11)
    about = "Which of the trader's categories show, set in the Filters panel: a header, a category or a subcategory, each shown or hidden. Reset Search leaves your choice here as it is." },
  { id = "search", kind = "panel", label = "Search filters",
    about = "What the Filters panel holds a row to beside its categories: the listing's quality, level and price, and a category's own filters such as a trait." },
  { id = "seen", kind = "choice", label = "Seen", default = "any", options = SEEN,
    about = "Shows only items with a listing seen within that long, by a scan of its trader or a search. Fresh shows only items with a listing likely still there: seen standing for longer than it has gone unseen since." },
  Views.SEARCH,
}
-- The Shopping List's tick, after the Buy List's, by its whole name: at the row's longest with "Shopping List
-- (12)" his console's 8.2 px a letter leaves 125 px before the search box (no short words needed: ui/Filters.lua's
-- SEARCH_WIDTH was set for it); the stand-in's wider letters are its own guess.
Words.SHOPPING = "shoppingList"
Words.PANEL = "panel"
Words.WITH_SHOPPING = {}
for i = 1, #Words.FILTERS do
  Words.WITH_SHOPPING[#Words.WITH_SHOPPING + 1] = Words.FILTERS[i]
  if Words.FILTERS[i].id == "buyList" then
    Words.WITH_SHOPPING[#Words.WITH_SHOPPING + 1] = { id = Words.SHOPPING, kind = "tick", label = "Shopping List",
      default = false, alone = true,
      about = "Shows only your active Shopping List: each of its saved searches with the items it finds, then the items you put on it, with the best listing seen of each. The count is how many of the items you put on it a trader has been seen to hold. While it is on, the other filters are set aside." }
  end
end

local function Option(list, id)
  for i = 1, #list do
    if list[i].id == id then
      return list[i]
    end
  end
  return nil
end

function Words.BuyListCount(count)
  return Text.Count(count)
end

function Words.SeenWithin(id)
  local option = Option(SEEN, id)
  return option and option.seconds or nil, option and option.fresh or nil
end

-- How many of the panel's own filters are set: "" for none, else the count, after the opener's label.
function PanelCount(values)
  local n = (values.category or "") ~= "" and 1 or 0
  for _ in string.gmatch(values.search or "", "[^;]+") do
    n = n + 1
  end
  return n > 0 and Text.Count(n) or ""
end

function Words.On(filters)
  local ticks = ""
  for i = 1, #TICKS do
    if filters[TICKS[i].id] == true then
      ticks = ticks .. (ticks ~= "" and " + " or "") .. TICKS[i].label
    end
  end
  local said = ticks
  local model = GM.TradeSearch.Present()   -- (without the game's model of the Browse tab neither filter narrows)
  if model and (filters.category or "") ~= "" then
    said = said .. (said ~= "" and ", " or "") .. "in " .. Tree.Words(filters.category)
  end
  if model and (filters.search or "") ~= "" then
    local _, rest = GM.TradeSearch.Describe(GM.MarketSearch.Of(filters))
    said = said .. (said ~= "" and ", " or "") .. rest
  end
  local seen = Option(SEEN, filters.seen)
  if seen and seen.said then
    said = said .. (said ~= "" and ", " or "") .. seen.said
  end
  return said
end

-- ---------------------------------------------------------------- a table with no row

Words.READING = "Reading the trader scans."
Words.NO_SCAN = "No trader scan is kept. At a guild trader, or in a guild store of your own at a banker, search with "
  .. "nothing set and press Scan Trader: the listings it reads are what this list shows."
Words.FAILED = "The Market could not be shown: deriving its list failed twice. It is tried again when a scan "
  .. "changes, or after a UI reload."
Words.EMPTY_LIST = "No item matches."
Words.EMPTY_SHOPPING = "No item of your Shopping List has been seen at a trader yet. D-pad Left on a row of the Market "
  .. "puts its item on the list."

function Words.NoRoom(poolMb)
  return "Add-on memory is at " .. Text.Whole(poolMb) .. " of the 90 MB the game switches every add-on off at, so the "
    .. "Market is not read. Close the game and start it again (a UI reload gives little back), then open the Market."
end

function Words.NoMatch(words, on, named)
  if words ~= "" and on ~= "" then
    if named == 0 then
      return "No item listed is named \"" .. words .. "\", with the filters on or off."
    end
    local text = "No item named \"" .. words .. "\" passes the filters at the top (" .. on .. ")."
    if named == 1 then
      return text .. " 1 item is named so with the filters off."
    elseif named then
      return text .. " " .. Text.Count(named) .. " items are named so with the filters off."
    end
    return text
  elseif words ~= "" then
    return "No item listed is named \"" .. words .. "\"."
  elseif on ~= "" then
    return "No item listed passes the filters at the top (" .. on .. ")."
  end
  return "No item matches."
end

GM.MarketWords = Words
