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
--   Words.FILTERS              the view's filters, as Views.Declare takes them
--   Words.BuyList(count)       the Buy List tick's label
--   Words.SeenWithin(id)       a Seen option's span in seconds; nil for any time
--   Words.Category(id)         a category option's name in the engine's list; nil for all
--   Words.On(filters)          the filters that are on, as the empty texts name them
--   Words.READING, NO_SCAN, FAILED, EMPTY_LIST; Words.NoRoom(poolMb); Words.NoMatch(words, on, named)
--                              the texts of a table with no row. named is how many items the words alone find
--                              (nil: not counted)
--
-- Colours are constants of the add-on, written as markup in the cell's text: the deal colour and the grey are the
-- old add-on's; green, blue and purple are its accents, which are the game's colours for fine, superior and epic
-- items. White is the label's own colour: no markup.
local GM = GuildMarket
local Text = GM.Text

local Words = {}

local GOLD, DIM, GREEN, BLUE, PURPLE = "|cFFD640", "|c999999", "|c2EC40D", "|c3B91FF", "|cA12EF7"
local QUALITY = { [0] = "|cC3C3C3", "|cFFFFFF", GREEN, BLUE, PURPLE, "|cEECA2A", "|cFFAA00" }
local STAR = "|cFFD24A*|r "
local TIERS = { [0] = "", "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4
local HIGHEST_RANK = 1160
local FRESH, OLD = 30 * 60, 24 * 3600

Words.HEADERS = {
  name = "Item", conf = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t", count = "Listings",
  age = "Age", price = "Price", profit = "Profit", percent = "%", sells = "Sells", seen = "Seen",
}

local function Paint(colour, text)
  return colour .. text .. "|r"
end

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
  local colour = QUALITY[quality]
  if colour then
    text = Paint(colour, text)
  end
  return starred and STAR .. text or text
end

function Words.Conf(price, conf)
  if price <= 0 then
    return Paint(DIM, "-")
  end
  local text = Text.Whole(conf)
  if conf >= 90 then
    return Paint(PURPLE, text)
  elseif conf >= 70 then
    return Paint(BLUE, text)
  elseif conf >= 40 then
    return Paint(GREEN, text)
  end
  return text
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

function Words.Seen(at, now)
  if at <= 0 then
    return ""
  end
  local text = Text.Span(now - at)
  if now - at <= FRESH then
    return Paint(GREEN, text)
  elseif now - at > OLD then
    return Paint(DIM, text)
  end
  return text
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
  local first = string.sub(signed, 1, 1)
  if plain then
    return cost .. " " .. signed
  elseif first == "+" then
    return cost .. " " .. Paint(GOLD, signed)
  elseif first == "-" then
    return cost .. " " .. Paint(DIM, signed)
  end
  return cost .. " " .. signed
end

function Words.Percent(percent, deal, price, plain)
  if price <= 0 then
    return ""
  end
  local text = Text.Percent(percent)
  return deal == 1 and not plain and Paint(GOLD, text) or text
end

function Words.Sells(tier, plain)
  local word = TIERS[tier] or ""
  return tier >= DAY_TIER and not plain and Paint(GOLD, word) or word
end

-- ---------------------------------------------------------------- the filters

local CATEGORIES = {
  { id = "all", label = "All Categories" }, { id = "furnishing", label = "Furnishings" },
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
  { id = "buyList", kind = "tick", label = "Buy List (0)", default = false },
  { id = "category", kind = "choice", label = "Category", default = "all", options = CATEGORIES },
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

function Words.BuyList(count)
  return "Buy List (" .. Text.Count(count) .. ")"
end

function Words.SeenWithin(id)
  local option = Option(SEEN, id)
  return option and option.seconds or nil
end

function Words.Category(id)
  return id ~= "all" and Option(CATEGORIES, id) and id or nil
end

function Words.On(filters)
  local ticks = ""
  for i = 1, #TICKS do
    if filters[TICKS[i].id] == true then
      ticks = ticks .. (ticks ~= "" and " + " or "") .. TICKS[i].label
    end
  end
  local said = ticks
  local category = Words.Category(filters.category) and Option(CATEGORIES, filters.category).label or nil
  if category then
    said = said .. (said ~= "" and ", " or "") .. category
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
