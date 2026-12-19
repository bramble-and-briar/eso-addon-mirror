-- TooltipLines: the add-on's lines on every item tooltip the game lays out, after the game's own (the inventory,
-- the craft bag, the bank, a trader's results, the add-on's table beside a row, a chat link). In order:
--   "Fair Price: <gold>" with " (<gold>)" for the stack priced, then the confidence mark: a space, the game's
--       check mark and the figure, painted by its band (under 40 as it stands, 40 to 69 green, 70 to 89 blue, 90 and
--       over purple). Only where the level of the link's own kind has a Fair Price
--   "Low Price: <gold>" (" (<gold>)"): the cheapest standing listing's price for one. Only where one stands
--   "TSC Price: <gold>" (" (<gold>)"), and " (mismatch)" where the outside figure is not of this item's quality:
--       where there is one and there is a Fair Price, or it is a mismatch, or no listing of the item stands
--   "Listings: <count>" in gold. Only where one stands
--   "Sells: <word>" of the level's Sells tier ("minutes", "hours", "day", "week", "2 wk", "month"), in the deals'
--       gold at a day or faster. Left out where no pace is known
-- Gold figures are Text.Gold's, in the gold TSC Price Fetcher writes its prices in (|cDBC14D). The stack priced is
-- the one hovered (James, 2026-12-17: "Pretty much anywhere where I hover at just a stack, it should only show the
-- price for that stack"): the count in the bag slot the tooltip is of where the game says which (game/Tooltips),
-- else the count in the title's name ("Rosin (200)": a listing's, a card's row's), else one. game/Tooltips makes
-- the title say the slot's stack, so the two agree; where it could not, the title keeps the bag's count and the
-- bracket says which stack, " (<gold> for 200)", on each price line, so the figure is not read against the title.
-- The craft bag's row is all of the item, as its title.
--
-- What a tooltip costs: Items.Find(link) (writes nothing) and the numbers the lines word, kept for the last
-- MEMO tooltips by item and kind in arrays by place; the lines' few short texts. Where they are not kept,
-- Figures.Of of the item and Figures.Level of the link's kind make them. An item's are let go as "item touched"
-- or "item folded" names it, and all of them as a version every item shares moves (the settings, the outside
-- table, the traders' table) or the clock's hour turns. No table is made, no item is made, the game is asked
-- nothing. An item the facts have never seen gets the outside figure
-- alone, read by the link's item id (Links.Parse) at the first quality: its quality is not known without asking
-- the game, so a figure TSC keeps by quality reads as a mismatch unless it is the first quality's.
--
--   TooltipLines.Add(link, add, name, held)   the lines of one tooltip, handed to add(text) one by one (the function
--                                             registered with Tooltips.Lines as "prices"); held the slot's count
--   GuildMarket.ItemPrice(link) -> each, conf     for other add-ons (GuildMarket.API 1, README.md): the price for one of
--                                             the link's item from the same kept numbers: the Fair Price and its
--                                             confidence 1 to 99 where there is one, else the outside figure where
--                                             it fits this item and quality, with a confidence of 0; 0, 0 with
--                                             neither. Guarded, so it never throws (a throw answers 0, 0); it asks
--                                             the game nothing and makes no garbage once the item is kept
local GM = GuildMarket
local Clock = GM.Clock
local Cells = GM.Cells
local Colours = GM.Colours
local Text = GM.Text
local Signal = GM.Signal
local Links = GM.Links
local Items = GM.Items
local Settings = GM.Settings
local Outside = GM.Outside
local TraderTable = GM.TraderTable
local Figures = GM.Figures
local Tooltips = GM.Tooltips
local Guard = GM.Guard

local TooltipLines = {}

local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"

local floor = math.floor

-- The numbers of the last MEMO tooltips, by place; an item of 0 is a free place.
local MEMO = 32
local memoItem, memoKind, memoPrice, memoConf, memoTier = {}, {}, {}, {}, {}
local memoOutside, memoFits, memoCount, memoLow = {}, {}, {}, {}
local memoNext, memoSettings, memoOutsideVersion, memoTraders, memoHour = 1, -1, -1, -1, -1
for i = 1, MEMO do
  memoItem[i] = 0
end

local function Drop(item)
  for i = 1, MEMO do
    if memoItem[i] == item then
      memoItem[i] = 0
    end
  end
end
Signal.On("item touched", Drop)
Signal.On("item folded", function(from, into)
  Drop(from)
  Drop(into)
end)

-- The place holding the numbers of the item's kind, made where none does.
local function Kept(item, kind, now)
  local hour = floor(now / 3600)
  if Settings.Version() ~= memoSettings or Outside.Version() ~= memoOutsideVersion or TraderTable.Version() ~= memoTraders
      or hour ~= memoHour then
    memoSettings, memoOutsideVersion, memoTraders, memoHour = Settings.Version(), Outside.Version(), TraderTable.Version(), hour
    for i = 1, MEMO do
      memoItem[i] = 0
    end
  end
  for i = 1, MEMO do
    if memoItem[i] == item and memoKind[i] == kind then
      return i
    end
  end
  local F = Figures.Of(item, now)
  local i = memoNext
  memoNext = i % MEMO + 1
  memoItem[i], memoKind[i], memoCount[i], memoLow[i] = item, kind, F.count, F.lowEach
  local price, conf, _, tier, _, outside, fits = Figures.Level(Figures.Kind(kind))
  memoPrice[i], memoConf[i], memoTier[i], memoOutside[i], memoFits[i] = price, conf, tier, outside, fits
  return i
end

-- One line of a price: each text is made by one joining, so the line is the only text left behind. which is the
-- bracket's " for <stack>", where the stack priced is not the title's.
local function Price(head, each, stack, which, note)
  if stack > 1 or which then
    return head .. Colours.Gold(Text.Gold(each)) .. " (" .. Colours.Gold(Text.Gold(each * stack)) .. (which or "") .. ")"
      .. (note or "")
  end
  return head .. Colours.Gold(Text.Gold(each)) .. (note or "")
end

-- The confidence mark's texts, made once: a figure is 1 to 99, painted by its band (Colours.Conf, as every page).
local marks = {}
for conf = 1, 99 do
  marks[conf] = " " .. Colours.Conf(CHECK .. Text.Whole(conf), conf)
end

local function Mark(conf)
  return marks[Text.Round(conf)] or ""
end

local function Outsider(link, add, stack, which)
  if not Links.Parse(link) then
    return
  end
  local each, fits = Outside.Figure(Links.id, nil)
  if each > 0 then
    add(Price("TSC Price: ", each, stack, which, fits == 0 and " (mismatch)" or nil))
  end
end

function TooltipLines.Add(link, add, name, held)
  local shown = Tooltips.Count(name)
  local stack = held or shown
  local which = stack ~= shown and (" for " .. Text.Count(stack)) or nil
  local item, kind = Items.Find(link)
  if not item then
    Outsider(link, add, stack, which)
    return
  end
  local i = Kept(item, kind, Clock.Seconds())
  local count, low = memoCount[i], memoLow[i]
  local price, conf, tier, outside, fits = memoPrice[i], memoConf[i], memoTier[i], memoOutside[i], memoFits[i]
  if price > 0 then
    add(Price("Fair Price: ", price, stack, which, Mark(conf)))
  end
  if count > 0 then
    add(Price("Low Price: ", low, stack, which, nil))
  end
  if outside > 0 and (price > 0 or fits == 0 or count == 0) then
    add(Price("TSC Price: ", outside, stack, which, fits == 0 and " (mismatch)" or nil))
  end
  if count > 0 then
    add("Listings: " .. Colours.Gold(Text.Count(count)))
  end
  if tier > 0 then
    add("Sells: " .. Cells.Sells(tier))
  end
end

Tooltips.Lines("prices", TooltipLines.Add)

local function Each(link)
  local item, kind = Items.Find(link)
  if item then
    local i = Kept(item, kind, Clock.Seconds())
    if memoPrice[i] > 0 then
      return memoPrice[i], memoConf[i]
    end
    if memoOutside[i] > 0 and memoFits[i] == 1 then
      return memoOutside[i], 0
    end
    return 0, 0
  end
  if not Links.Parse(link) then
    return 0, 0
  end
  local each, fits = Outside.Figure(Links.id, nil)
  if each > 0 and fits == 1 then
    return each, 0
  end
  return 0, 0
end

function GM.ItemPrice(link)
  local ok, each, conf = Guard.Call("price for an add-on", Each, link)
  if ok then
    return each, conf
  end
  return 0, 0
end

GM.TooltipLines = TooltipLines
