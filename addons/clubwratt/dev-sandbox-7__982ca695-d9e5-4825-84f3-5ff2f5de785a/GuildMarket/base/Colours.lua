-- Colours: the add-on's colours, each chosen here and nowhere else, so an item's name and a figure that says good or
-- bad read the same on every page that shows them. Each function returns the text it was handed, wrapped in the
-- colour's markup where the rule gives one (a cell's text is markup: "|cRRGGBB...|r"), and makes nothing else.
--
--   Colours.Quality(text, quality)   an item's name in its quality's colour: 0 trash grey, 1 normal white, 2 fine
--                                    green, 3 superior blue, 4 epic purple, 5 legendary gold, 6 mythic orange; the
--                                    text as it is for any other quality (nil: not known)
--   Colours.Signed(signed)           a signed figure as Text.SignedGold writes it (a margin, a profit): in the deal
--                                    colour where it begins "+", dim where it begins "-", as it is at "0"
--   Colours.Deal(text, on)           the text in the deal colour where on (a deal's %, a pace of a day or faster,
--                                    a deal's mark at the trader)
--   Colours.Dim(text)                the text dim (a figure that is not there: the confidence's "-")
--   Colours.Profit(text, gold, money) a figure of his own trading (a profit, its %) by the state of its money
--                                    (MONEY below): made in the deal colour for a gain and LOSS for a loss; listed
--                                    green, gain or loss; held dim, gain or loss; as it is at 0
--   Colours.State(text, money)       the word of his trade's state by the same money: made in the deal colour (a
--                                    loss too), listed green, held as it is
--   Colours.MADE, LISTED, HELD       the states of his trade's money: made (sold), listed (on the market now,
--                                    waiting), held (with him, listed nowhere)
--   Colours.LOSS                     the one loss red, as RRGGBB (Create Listing's fees too)
--   Colours.Danger(text)             the text in the loss red: a press that drops his data for good (the settings
--                                    page's two forgets), TSC's prices two weeks old or more
--   Colours.Warning(text)            the text in the warning orange (the Scans' orange age): TSC's prices a week old
--   Colours.Seen(text, seconds, faded)   how long ago a thing was last seen, the one rule of every age the add-on
--                                    shows of a thing it read: a trader's store (the Scans' Full, Updated, a
--                                    trader's name, its tooltip) and a listing (its Seen, the card's and Create
--                                    Listing's "seen ... ago", base/Cells): the fresh green under 6 hours, the
--                                    warning orange under 3 days, the loss red from 3 days; that colour faded
--                                    where `faded` (a listing more likely gone than not): the colour and the dim
--                                    grey in equal parts (FADE), the grey that alone meant "more likely gone"
--                                    before, so a faded age says both its age and that doubt, neither over the
--                                    other: green 64AF53, orange CC9D6D, red CC6D6D
--   Colours.SEEN_S                   those two edges, in seconds: the Scans' own as they have shown since they
--                                    were built (the specification's section 2), one rule for every sighting's age
--   Colours.STILL, Colours.DIM       the still-there white and the dim, as RRGGBB
--   Colours.Up(text, seconds)        how long a listing has been up, by how long the market has passed it over: the
--                                    fresh green under a day, as it is to a week, the warning orange from a week
--                                    (getting old, as the Scans' ages), the loss red from two weeks
--   Colours.UP_S                     those three edges, in seconds: a definition
--   Colours.Stood(text, shortest, longest)   how long a listing stood before it sold, known as a range, in Up's
--                                    colours where both ends agree on one: green where it surely sold within a day
--                                    (its longest under a day), orange or red where it surely stood a week or two
--                                    (its shortest at or past them), else as it is
--   Colours.Age(text, seconds)       how long ago a sale was made: as it is under a week, dim from a week (WEEK_S:
--                                    evidence a week old)
--   Colours.BUSY                     the busy colour, as RRGGBB: a trader among the busiest (TraderTable.Busy)
--   Colours.GREEN, Colours.ORANGE    the fine quality's green and the warning orange, as RRGGBB: the recent and the
--                                    getting old of Up's and Seen's ages
--   Colours.Busy(text, on)           the text in the busy colour where on (a busy trader's Sold/Day, its guild's
--                                    name on a listing or a sale)
--   Colours.Conf(text, conf)         a confidence by its band: purple from 90, blue from 70, green from 40, else as
--                                    it is
--   Colours.Marked(text, starred, listed, short)   a name with its marks before it, in one fixed order: the Short
--                                    List's green star where short (the game's own favourite star, as the Shopping List
--                                    add-on draws it on its own rows), then the Buy List's
--                                    gold star where starred (its listing, or its item on the Market, is on the
--                                    Buy List), then the Shopping List's purple asterisk where listed (its item is
--                                    on the active Shopping List); the text as it is with neither. Both marks are
--                                    the same glyph and space, so a name after either stands at the same place
--   Colours.DEAL, Colours.OFF        the deal colour's markup and its end, for a text joined in one step where a
--                                    call would make one more string (a deal's mark on the trader's own rows)
--   Colours.Gold(text)               a price in the gold TSC Price Fetcher writes its prices in (a Fair Price, a
--                                    sale's figures beside a row)
--
-- The colours are the old add-on's: its deal gold and grey, and its accents, which are the game's colours of the
-- item qualities (the game's own trader results colour a name by GetInterfaceColor of the item's display quality;
-- those values come from the engine, so the add-on keeps its copy here).
local GM = GuildMarket

local Colours = {}

local OFF = "|r"
local DEAL, DIM = "|cFFD640", "|c999999"
Colours.DEAL, Colours.OFF = DEAL, OFF
Colours.LOSS = "FF4040"
local LOSS = "|c" .. Colours.LOSS
local WARNING = "|cFFA040"
local GREEN, BLUE, PURPLE = "|c2EC40D", "|c3B91FF", "|cA12EF7"
local QUALITY = { [0] = "|cC3C3C3", "|cFFFFFF", GREEN, BLUE, PURPLE, "|cEECA2A", "|cFFAA00" }
local STAR = "|cFFD24A*|r "
local LISTED = PURPLE .. "*|r "      -- (the star's glyph and space, in the epic quality's purple)
local BOTH = STAR .. LISTED
local SHORT = "|c33FF33|t28:28:EsoUI/Art/Collections/Favorite_StarOnly.dds:inheritcolor|t|r "
local GOLD = "|cDBC14D"
local WEEK_S = 7 * 86400                    -- a week: a sale that old reads dim (D3 "dimmer as it grows")
Colours.UP_S = { 86400, WEEK_S, 14 * 86400 }
Colours.SEEN_S = { 6 * 3600, 3 * 86400 }
Colours.STILL, Colours.DIM = "FFFFFF", "999999"
Colours.BUSY = "3FD8C0"
Colours.GREEN, Colours.ORANGE = "2EC40D", "FFA040"
local BUSY = "|c" .. Colours.BUSY
-- The share of the dim grey in a faded colour: equal parts, so a listing more likely gone than not reads as its age
-- and as that doubt alike (James, 2026-12-16: "colored, but it's faded out a little bit"); a definition, not a fit.
local FADE = 0.5

local function Fade(rrggbb)
  local out = ""
  for at = 1, 5, 2 do
    local own, dim = tonumber(string.sub(rrggbb, at, at + 1), 16), tonumber(string.sub(Colours.DIM, at, at + 1), 16)
    out = out .. string.format("%02X", math.floor(own + (dim - own) * FADE + 0.5))
  end
  return out
end

-- Seen's three bands, as they are and faded: made once here, so a cell joins one prefix and makes nothing more.
local SEEN = { GREEN, WARNING, LOSS }
local FADED = { "|c" .. Fade(Colours.GREEN), "|c" .. Fade(Colours.ORANGE), "|c" .. Fade(Colours.LOSS) }

-- The state of his trade's money, each with the colour of its state's word and of its figures, gain and loss: the
-- one rule of both, so a row's word and figures cannot drift apart. Listed takes the fresh green (the Scans' fresh
-- tone); a word with none is as the table writes it (white).
Colours.MADE, Colours.LISTED, Colours.HELD = "made", "listed", "held"
local MONEY = {
  made = { word = DEAL, gain = DEAL, loss = LOSS },
  listed = { word = GREEN, gain = GREEN, loss = GREEN },
  held = { word = nil, gain = DIM, loss = DIM },
}

function Colours.Quality(text, quality)
  local colour = QUALITY[quality]
  return colour and colour .. text .. OFF or text
end

function Colours.Signed(signed)
  local first = string.byte(signed, 1)
  if first == 43 then           -- "+"
    return DEAL .. signed .. OFF
  elseif first == 45 then       -- "-"
    return DIM .. signed .. OFF
  end
  return signed
end

function Colours.Deal(text, on)
  return on and DEAL .. text .. OFF or text
end

function Colours.Dim(text)
  return DIM .. text .. OFF
end

function Colours.Profit(text, gold, money)
  if gold == 0 then
    return text
  end
  local of = MONEY[money]
  return (gold > 0 and of.gain or of.loss) .. text .. OFF
end

function Colours.State(text, money)
  local word = MONEY[money].word
  return word and word .. text .. OFF or text
end

function Colours.Danger(text)
  return LOSS .. text .. OFF
end

function Colours.Warning(text)
  return WARNING .. text .. OFF
end

function Colours.Seen(text, seconds, faded)
  local edges = Colours.SEEN_S
  local band = seconds < edges[1] and 1 or seconds < edges[2] and 2 or 3
  return (faded and FADED or SEEN)[band] .. text .. OFF
end

function Colours.Up(text, seconds)
  local edges = Colours.UP_S
  if seconds < edges[1] then
    return GREEN .. text .. OFF
  elseif seconds < edges[2] then
    return text
  end
  return (seconds < edges[3] and WARNING or LOSS) .. text .. OFF
end

function Colours.Stood(text, shortest, longest)
  local day = Colours.UP_S[1]
  return Colours.Up(text, longest < day and longest or shortest < day and day or shortest)
end

function Colours.Age(text, seconds)
  return seconds < WEEK_S and text or DIM .. text .. OFF
end

function Colours.Busy(text, on)
  return on and BUSY .. text .. OFF or text
end

function Colours.Conf(text, conf)
  if conf >= 90 then
    return PURPLE .. text .. OFF
  elseif conf >= 70 then
    return BLUE .. text .. OFF
  elseif conf >= 40 then
    return GREEN .. text .. OFF
  end
  return text
end

function Colours.Marked(text, starred, listed, short)
  if starred and listed then
    text = BOTH .. text
  elseif starred then
    text = STAR .. text
  elseif listed then
    text = LISTED .. text
  end
  return short and SHORT .. text or text
end

function Colours.Gold(text)
  return GOLD .. text .. OFF
end

GM.Colours = Colours
