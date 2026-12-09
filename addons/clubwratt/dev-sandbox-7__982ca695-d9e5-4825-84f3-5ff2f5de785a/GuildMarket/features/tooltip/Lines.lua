-- TooltipLines: the add-on's lines on every item tooltip the game lays out, after the game's own (the inventory,
-- the craft bag, the bank, a trader's results, the add-on's table beside a row, a chat link). In order:
--   "Fair Price: <gold>" with " (<gold>)" for the stack hovered, then the confidence mark: a space, the game's
--       check mark and the figure, painted by its band (under 40 as it stands, 40 to 69 green, 70 to 89 blue, 90 and
--       over purple). Only where the level of the link's own kind has a Fair Price
--   "Low Price: <gold>" (" (<gold>)"): the cheapest standing listing's price for one. Only where one stands
--   "TSC Price: <gold>" (" (<gold>)"), and " (mismatch)" where the outside figure is not of this item's quality:
--       where there is one and there is a Fair Price, or it is a mismatch, or no listing of the item stands
--   "Listings: <count>" in gold. Only where one stands
--   "Sells: <word>" of the level's Sells tier ("minutes", "hours", "day", "week", "2 wk", "month"), in the deals'
--       gold at a day or faster. Left out where no pace is known
-- Gold figures are Text.Gold's, in the gold TSC Price Fetcher writes its prices in (|cDBC14D). The stack hovered is
-- the count the game wrote into the title's name ("Rosin (200)"); one where there is none.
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
--   TooltipLines.Add(link, add, name)   the lines of one tooltip, handed to add(text) one by one (the function
--                                       registered with Tooltips.Lines as \"prices\")
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local Links = GM.Links
local Items = GM.Items
local Settings = GM.Settings
local Outside = GM.Outside
local TraderTable = GM.TraderTable
local Figures = GM.Figures
local Tooltips = GM.Tooltips

local TooltipLines = {}

local GOLD, OFF = "|cDBC14D", "|r"
local DEAL = "|cFFD640"
local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"
local BANDS = { { 90, "|cA12EF7" }, { 70, "|c3B91FF" }, { 40, "|c2EC40D" } }
local TIERS = { "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4

local find, byte, floor = string.find, string.byte, math.floor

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

-- The count the game wrote at the end of the title's name, " (200)"; 1 where there is none. Read in place: the
-- digits, with the separators a language may put among them, between the last " (" and the closing bracket.
local function Stack(name)
  if type(name) ~= "string" or byte(name, -1) ~= 41 then
    return 1
  end
  local at, last = 0, nil
  repeat
    last = at
    at = find(name, " (", at + 1, true)
  until not at
  if last == 0 then
    return 1
  end
  local count = 0
  for i = last + 2, #name - 1 do
    local b = byte(name, i)
    if b >= 48 and b <= 57 then
      count = count * 10 + b - 48
    elseif b ~= 44 and b ~= 46 and b ~= 39 and b ~= 32 then
      return 1
    end
  end
  return count > 1 and count or 1
end

-- One line of a price: each text is made by one joining, so the line is the only text left behind.
local function Price(head, each, stack, note)
  if stack > 1 then
    return head .. GOLD .. Text.Gold(each) .. OFF .. " (" .. GOLD .. Text.Gold(each * stack) .. OFF .. ")" .. (note or "")
  end
  return head .. GOLD .. Text.Gold(each) .. OFF .. (note or "")
end

-- The confidence mark's texts, made once: a figure is 1 to 99.
local marks = {}
for conf = 1, 99 do
  local mark = CHECK .. Text.Whole(conf)
  marks[conf] = " " .. mark
  for i = #BANDS, 1, -1 do
    if conf >= BANDS[i][1] then
      marks[conf] = " " .. BANDS[i][2] .. mark .. OFF
    end
  end
end

local function Mark(conf)
  return marks[Text.Round(conf)] or ""
end

local function Outsider(link, add, stack)
  if not Links.Parse(link) then
    return
  end
  local each, fits = Outside.Figure(Links.id, nil)
  if each > 0 then
    add(Price("TSC Price: ", each, stack, fits == 0 and " (mismatch)" or nil))
  end
end

function TooltipLines.Add(link, add, name)
  local stack = Stack(name)
  local item, kind = Items.Find(link)
  if not item then
    Outsider(link, add, stack)
    return
  end
  local i = Kept(item, kind, Clock.Seconds())
  local count, low = memoCount[i], memoLow[i]
  local price, conf, tier, outside, fits = memoPrice[i], memoConf[i], memoTier[i], memoOutside[i], memoFits[i]
  if price > 0 then
    add(Price("Fair Price: ", price, stack, Mark(conf)))
  end
  if count > 0 then
    add(Price("Low Price: ", low, stack, nil))
  end
  if outside > 0 and (price > 0 or fits == 0 or count == 0) then
    add(Price("TSC Price: ", outside, stack, fits == 0 and " (mismatch)" or nil))
  end
  if count > 0 then
    add("Listings: " .. GOLD .. Text.Count(count) .. OFF)
  end
  if tier > 0 then
    local word = TIERS[tier]
    add("Sells: " .. (tier >= DAY_TIER and (DEAL .. word .. OFF) or word))
  end
end

Tooltips.Lines("prices", TooltipLines.Add)

GM.TooltipLines = TooltipLines
