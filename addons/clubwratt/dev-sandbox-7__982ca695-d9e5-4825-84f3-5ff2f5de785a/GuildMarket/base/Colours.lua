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
--   Colours.Seen(text, age)          how long since a thing was seen: green within FRESH_S, dim past OLD_S
--   Colours.Conf(text, conf)         a confidence by its band: purple from 90, blue from 70, green from 40, else as
--                                    it is
--   Colours.Starred(text)            the Buy List's star before a name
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
local GREEN, BLUE, PURPLE = "|c2EC40D", "|c3B91FF", "|cA12EF7"
local QUALITY = { [0] = "|cC3C3C3", "|cFFFFFF", GREEN, BLUE, PURPLE, "|cEECA2A", "|cFFAA00" }
local STAR = "|cFFD24A*|r "
local GOLD = "|cDBC14D"
local FRESH_S, OLD_S = 30 * 60, 24 * 3600   -- the specification's "green inside half an hour, grey over a day"

-- The state of his trade's money, each with the colour of its state's word and of its figures, gain and loss: the
-- one rule of both, so a row's word and figures cannot drift apart. Listed takes the fresh green of Seen (the Scans'
-- fresh tone); a word with none is as the table writes it (white).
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

function Colours.Seen(text, age)
  if age <= FRESH_S then
    return GREEN .. text .. OFF
  elseif age > OLD_S then
    return DIM .. text .. OFF
  end
  return text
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

function Colours.Starred(text)
  return STAR .. text
end

function Colours.Gold(text)
  return GOLD .. text .. OFF
end

GM.Colours = Colours
