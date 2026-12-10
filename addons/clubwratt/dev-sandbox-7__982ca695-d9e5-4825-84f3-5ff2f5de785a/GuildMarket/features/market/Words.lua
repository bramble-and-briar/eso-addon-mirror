-- MarketWords: the Market's words. Every cell of a Market row is worded here from numbers the engine handed over
-- (a reading's columns, Figures' record), with Text as the one writer of each kind of figure; the filters' words
-- and the texts of an empty table are here too. Nothing is worked out: a colour is picked by the bands the
-- specification names (R/features/spec.md, section 1).
--
--   Words.HEADERS              by column id: the header's text (the confidence column's is the game's check mark)
--   Words.Name(name, level, quality, starred)   the name in its quality's colour, a gear's level word in brackets
--                              after it, the Buy List's star before it
--   Words.Level(rank)          a gear's level as words from the rank the game answered: "CP 150", "Level 20";
--                              "" for the highest (CP 160), for none and for no answer
--   Words.Conf(price, conf)    the confidence, coloured by its band; a grey "-" with no price
--   Words.Count(n)             a count with separators
--   Words.Age(put, now)        how long a listing has been up; "" where its end is not known (put 0)
--   Words.Price(each, stack, price)   "600 (100) / 1.2K": the price for one, the stack where more than one, the
--                              Fair Price; the first figure alone with no Fair Price
--   Words.Profit(total, margin, price, plain)   what buying costs, then what it leaves, signed and coloured;
--                              the cost alone with no price. plain: no colour (a Buy List row)
--   Words.Percent(percent, deal, price, plain)  "31%", in the deal colour on a deal; "" with no price
--   Words.Sells(tier, plain)   the tier's word, in the deal colour at a day or faster
--   Words.Seen(at, now)        how long since it was seen: green inside half an hour, grey over a day
--   Words.GONE                 a Buy List entry's Seen where the facts no longer hold its listing standing
--   Words.FILTERS              the view's filters, as Views.Declare takes them
--   Words.BuyListCount(count)  the Buy List tick's count, drawn after its label: "Buy List (3)"
--   Words.SeenWithin(id)       a Seen option's span in seconds; nil for any time
--   Words.Kept(value, into)    the engine's names of the categories a value of the categories set keeps in, put in
--                              `into` (emptied first, filled in place); how many. 0 where none is left out
--   Words.On(filters)          the filters that are on, as the empty texts name them
--   Words.READING, NO_SCAN, FAILED, EMPTY_LIST; Words.NoRoom(poolMb); Words.NoMatch(words, on, named)
--                              the texts of a table with no row. named is how many items the words alone find
--                              (nil: not counted)
--
-- Every colour is chosen by Colours, the one rule of an item row's look on every page.
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local LeftOut = GM.Filters.LeftOut

local Words = {}

local TIERS = { [0] = "", "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4
local HIGHEST_RANK = 1160

Words.HEADERS = {
  name = "Item", conf = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t", count = "Listings",
  age = "Age", price = "Price", profit = "Profit", percent = "%", sells = "Sells", seen = "Seen",
}

function Words.Level(rank)
  if not rank or rank <= 0 or rank >= HIGHEST_RANK then
    return ""
  elseif rank > 1000 then
    return "CP " .. Text.Whole(rank - 1000)
  end
  return "Level " .. Text.Whole(rank)
end

function Words.Name(name, level, quality, starred)
  local text = name
  if level ~= "" then
    text = text .. " (" .. level .. ")"
  end
  text = Colours.Quality(text, quality)
  return starred and Colours.Starred(text) or text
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

function Words.Age(put, now)
  if put <= 0 then
    return ""
  end
  return Text.Span(now - put)
end

Words.GONE = "Gone"

function Words.Seen(at, now)
  if at <= 0 then
    return ""
  end
  return Colours.Seen(Text.Span(now - at), now - at)
end

function Words.Price(each, stack, price)
  local text = Text.Gold(each)
  if stack > 1 then
    text = text .. " (" .. Text.Count(stack) .. ")"
  end
  if price > 0 then
    text = text .. " / " .. Text.Gold(price)
  end
  return text
end

function Words.Profit(total, margin, price, plain)
  local cost = Text.Gold(total)
  if price <= 0 then
    return cost
  end
  local signed = Text.SignedGold(margin)
  return cost .. " " .. (plain and signed or Colours.Signed(signed))
end

function Words.Percent(percent, deal, price, plain)
  if price <= 0 then
    return ""
  end
  return Colours.Deal(Text.Percent(percent), deal == 1 and not plain)
end

function Words.Sells(tier, plain)
  return Colours.Deal(TIERS[tier] or "", tier >= DAY_TIER and not plain)
end

-- ---------------------------------------------------------------- the filters

-- The categories, each by the engine's name (Figures.CATEGORIES); the set's value names those left out.
local CATEGORIES = {
  { id = "furnishing", label = "Furnishings" },
  { id = "recipe", label = "Recipes & Plans" }, { id = "motif", label = "Motifs" },
  { id = "gear", label = "Craftable Gear" }, { id = "setgear", label = "Bindable Gear" },
  { id = "companion", label = "Companion Gear" }, { id = "material", label = "Craft Bag" },
  { id = "consumable", label = "Consumables" }, { id = "other", label = "Other" },
}
-- A Seen option: its words in the filter row after "Seen: ", its span, and how an empty text names it.
local SEEN = {
  { id = "any", label = "Any Time" },
  { id = "m30", label = "30 Minutes", seconds = 1800, said = "Seen in 30 Minutes" },
  { id = "h2", label = "2 Hours", seconds = 7200, said = "Seen in 2 Hours" },
  { id = "h6", label = "6 Hours", seconds = 21600, said = "Seen in 6 Hours" },
  { id = "h24", label = "24 Hours", seconds = 86400, said = "Seen in 24 Hours" },
  { id = "w1", label = "1 Week", seconds = 604800, said = "Seen in 1 Week" },
}
local TICKS = { { id = "deals", label = "Deals" }, { id = "fast", label = "Fast Sellers" }, { id = "scalp", label = "Scalp Candidates" } }

Words.FILTERS = {
  { id = "deals", kind = "tick", label = "Deals", default = true },
  { id = "fast", kind = "tick", label = "Fast Sellers", default = false },
  { id = "scalp", kind = "tick", label = "Scalp Candidates", default = false },
  { id = "buyList", kind = "tick", label = "Buy List", default = false },
  { id = "categories", kind = "set", label = "Category", options = CATEGORIES },
  { id = "seen", kind = "choice", label = "Seen", default = "any", options = SEEN },
  { id = "words", kind = "words", label = "Search" },
}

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
  return option and option.seconds or nil
end

function Words.Kept(value, into)
  for i = #into, 1, -1 do
    into[i] = nil
  end
  if value == nil or value == "" then
    return 0
  end
  for i = 1, #CATEGORIES do
    if not LeftOut(value, CATEGORIES[i].id) then
      into[#into + 1] = CATEGORIES[i].id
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
Words.FAILED = "The Market could not be built: its reading met an error twice. Export the log (Settings, Export Log) "
  .. "and send it; it is tried again when a scan changes or after a UI reload."
Words.EMPTY_LIST = "No item matches."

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
