-- MarketWords: the Market's words. Every cell of a Market row is worded here from numbers the engine handed over
-- (a reading's columns, Figures' record), with Text as the one writer of each kind of figure; the filters' words
-- and the texts of an empty table are here too. Nothing is worked out: a colour is picked by the bands the
-- specification names (R/features/spec.md, section 1).
--
--   Words.HEADERS              by column id: the header's text (the confidence column's is the game's check mark)
--   Words.Name(name, level, quality, starred, listed)   the name in its quality's colour, a gear's level word in
--                              brackets after it, its marks before it (Colours.Marked): the Buy List's star where
--                              starred, the Shopping List's asterisk where listed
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
--   Words.Kept(value, into)    the engine's names of the categories a value of the categories set keeps in, put in
--                              `into` (emptied first, filled in place); how many. 0 where none is left out. A
--                              retired category (base/Categories) is kept in where any category split from it is, so
--                              an item whose answer is still the old one shows until the game is asked again
--   Words.On(filters)          the filters that are on, as the empty texts name them, in full words ("Seen in 6
--                              Hours", "without Furnishings + Motifs"): the sentence that explains the row's short
--                              "6h" and "-2"
--   Words.READING, NO_SCAN, FAILED, EMPTY_LIST, EMPTY_SHOPPING; Words.NoRoom(poolMb); Words.NoMatch(words, on, named)
--                              the texts of a table with no row. named is how many items the words alone find
--                              (nil: not counted)
--
-- Every colour is chosen by Colours, the one rule of an item row's look on every page.
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local Views = GM.Views
local LeftOut = GM.Filters.LeftOut

local Words = {}

Words.HEADERS = {
  name = "Item", conf = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t", count = "Listings",
  age = "Age", price = "Price", profit = "Profit", percent = "%", sells = "Sells", seen = "Seen",
}

function Words.Name(name, level, quality, starred, listed)
  local text = name
  if level ~= "" then
    text = text .. " (" .. level .. ")"
  end
  return Colours.Marked(Colours.Quality(text, quality), starred, listed)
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

-- The categories, each by the engine's name (base/Categories: those with a label, in its order); the set's value
-- names those left out. An option split from a retired category carries its id (`was`: ui/Filters).
local CATEGORIES = {}
for _, row in ipairs(GM.Categories.LIST) do
  if row.label then
    CATEGORIES[#CATEGORIES + 1] = { id = row.id, label = row.label, was = row.was }
  end
end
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
  -- 'scalp'"); the log and the empty table's sentence (Words.On) keep the full names.
  { id = "fast", kind = "tick", label = "Fast Sellers", short = "Fast", default = false,
    about = "Shows only fast sellers: items your guilds' sales history holds many sales of in the last days (20 in 7 days unless you changed the settings). A fast seller needs less profit to be a deal." },
  { id = "scalp", kind = "tick", label = "Scalp Candidates", short = "Scalp", default = false,
    about = "Shows only items you could buy out and list again at your own price: 5 listings or fewer in all, a Fair Price of 10K or more, and a sale known in the last 28 days (or, with none, a TSC price and a listing put up in the last 14 days)." },
  -- The two lists of the player's choose the rows alone, one at a time (Views: alone).
  { id = "buyList", kind = "tick", label = "Buy List", default = false, alone = true,
    about = "Shows only the listings you put on your Buy List (Add to Buy List on a listing's row), each a row of its own, to buy when you next stand at its trader. The count is how many it holds. While it is on, the other filters are set aside." },
  { id = "categories", kind = "set", label = "Category", options = CATEGORIES, stays = true,   -- the click leaves them
    about = "Which kinds of item show. Press one in its list to leave it out, and again to put it back; the row says how many are left out. Reset Search leaves your choice here as it is." },
  { id = "seen", kind = "choice", label = "Seen", default = "any", options = SEEN,
    about = "Shows only items with a listing seen within that long, by a scan of its trader or a search. Fresh shows only items with a listing likely still there: seen standing for longer than it has gone unseen since." },
  Views.SEARCH,
}
-- The Shopping List's tick, after the Buy List's, by its whole name: at the row's longest with "Shopping List
-- (12)" his console's 8.2 px a letter leaves 125 px before the search box (no short words needed: ui/Filters.lua's
-- SEARCH_WIDTH was set for it); the stand-in's wider letters are its own guess.
Words.SHOPPING = "shoppingList"
Words.WITH_SHOPPING = {}
for i = 1, #Words.FILTERS do
  Words.WITH_SHOPPING[#Words.WITH_SHOPPING + 1] = Words.FILTERS[i]
  if Words.FILTERS[i].id == "buyList" then
    Words.WITH_SHOPPING[#Words.WITH_SHOPPING + 1] = { id = Words.SHOPPING, kind = "tick", label = "Shopping List",
      default = false, alone = true,
      about = "Shows only the items on your active Shopping List, with the best listing seen of each. The count is how many of them a trader has been seen to hold. While it is on, the other filters are set aside." }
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

local function Holds(list, value)
  for i = 1, #list do
    if list[i] == value then
      return true
    end
  end
  return false
end

function Words.Kept(value, into)
  for i = #into, 1, -1 do
    into[i] = nil
  end
  if value == nil or value == "" then
    return 0
  end
  for i = 1, #CATEGORIES do
    local option = CATEGORIES[i]
    if not LeftOut(value, option.id) then
      into[#into + 1] = option.id
      if option.was and not Holds(into, option.was) then
        into[#into + 1] = option.was
      end
    end
  end
  return #into
end

function Words.On(filters)
  local ticks = ""
  for i = 1, #TICKS do
    if filters[TICKS[i].id] == true then
      ticks = ticks .. (ticks ~= "" and " + " or "") .. TICKS[i].label
    end
  end
  local said = ticks
  local out = ""
  for i = 1, #CATEGORIES do
    if filters.categories and filters.categories ~= "" and LeftOut(filters.categories, CATEGORIES[i].id) then
      out = out .. (out ~= "" and " + " or "") .. CATEGORIES[i].label
    end
  end
  if out ~= "" then
    said = said .. (said ~= "" and ", " or "") .. "without " .. out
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
