-- TooltipLines: the add-on's lines on every item tooltip the game lays out, after the game's own (the inventory,
-- the craft bag, the bank, a trader's results, the add-on's table beside a row, a chat link). In order:
--   "Fair Price: <gold>" with " (<gold>)" for the stack priced, then the confidence mark: a space, the game's
--       check mark and the figure, painted by its band (under 40 as it stands, 40 to 69 green, 70 to 89 blue, 90 and
--       over purple). Only where the level of the link's own kind has a Fair Price; "Fair Price: ..." while a heavy
--       item never made waits for its making (below)
--   "Low Price: <gold>" (" (<gold>)"): the cheapest standing listing's price for one. Only where one stands
--   "TSC Price: <gold>" (" (<gold>)"), and " (mismatch)" where the outside figure is not of this item's quality:
--       where there is one and there is a Fair Price (or one is waited for), or it is a mismatch, or no listing of
--       the item stands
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
-- THE KEPT FIGURES. The numbers the lines word are kept for PLACES items' kinds, in arrays by place filled as the
-- file loads (so none grows in play), the least lately shown let go first. A place holds what the item's last
-- making left: its kind's Fair Price, confidence, Sells tier and outside figure, and the item's standing listings'
-- count and cheapest, with the clock of that making. Every making refreshes the places of its item,
-- whoever asked it (Figures.Hear: an index job, a Market reading, a trader's marks, Create Listing); a making of an
-- item no place holds adds none (the index's round makes every item), but for a heavy one, which takes a place while one
-- is free, so that its first hover needs no making. A place is FRESH while all that a making of the
-- item reads stands as it stood at that making (Figures.Rests, the one freshness of a figure shown: the item's facts,
-- the traders' figures, the settings, the outside table, the reads, the clock hour). What the index keeps of the item to order
-- it by may be a day old, and says nothing of this. Then:
--   fresh                       the kept figures, nothing made
--   not fresh, light            made now, in the tooltip's frame. Light is a making that fits the share of a frame
--                               where he is, by what the index expects of the item (Index.Cost): a screen's
--                               (Work.SCREEN_MS) at a trader's screen or the add-on's, the light one elsewhere
--                               (Work.Fits)
--   not fresh, heavy, kept      the kept Fair Price, confidence, Sells and TSC, with Low Price and Listings walked
--                               anew from the listings (Figures.Standing: exact, no garbage); made once the cursor
--                               rests on it (THE REST, below), so a cursor run down a page makes nothing
--   heavy, never kept           Low Price, Listings and the kind's outside figure, and "Fair Price: ..." (James,
--                               2026-12-18); made at the rest
-- A setting the rules read (Figures.SETTINGS) changed lets every place go, so no figure from before it shows; any
-- other setting keeps them. "item folded" lets both items' places go. So Low Price and Listings are never older
-- than the facts, a light item's figures never, and a heavy item's Fair Price, confidence, Sells and TSC are those
-- of its last making until he rests on it, through a touch, a trader's move, an outside table's or the hour's.
-- THE REST. A heavy item takes up to a fifth of a second of the console's to make, so once the cursor has rested on it
-- (Tooltips.Rest) it is made by a job, a screen's share of each frame (Figures.Of with the step's deadline), and its lines
-- take the place of those that waited in the tooltip in sight, once, as it is whole (Tooltips.Renew: the game lays its
-- tooltip out no second time). Another item's tooltip, or none in sight, ends the job at its next step; what was made of the
-- item stands in the engine, and a rest on it soon after goes on with it. A fact that comes meanwhile begins the making anew
-- (engine/Figures), so the lines are of one making. While he is away from the add-on with its work off (Work.Rests) no job
-- gets a step: the same steps then run from a timer of their own, a frame apart.
-- An item the facts have never seen gets the outside figure alone, read by the link's item id (Links.Parse) at the
-- first quality: its quality is not known without asking the game, so a figure TSC keeps by quality reads as a
-- mismatch unless it is the first quality's. No table is made, no item is made in a fresh hover, the game is asked
-- nothing but which tooltip is in sight, at a rest.
--
--   TooltipLines.Add(link, add, name, held)   the lines of one tooltip, handed to add(text) one by one (the function
--                                             registered with Tooltips.Lines as "prices"); held the slot's count
--   GuildMarket.ItemPrice(link) -> each, conf     for other add-ons (GuildMarket.API 1, README.md): the price for one of
--                                             the link's item from the same kept figures: the Fair Price and its
--                                             confidence 1 to 99 where there is one, else the outside figure where
--                                             it fits this item and quality, with a confidence of 0; 0, 0 with
--                                             neither. It answers at once: a place not fresh is made first, but a
--                                             heavy item's kept one, which answers as it stands. Guarded, so it never
--                                             throws (a throw answers 0, 0); it asks the game nothing and makes no
--                                             garbage once the item is kept
--
-- Its log line, "engine N04": once, the session's first pricing where a tooltip or an ask made it (its milliseconds,
-- the heap's and the pool's move); and as the UI goes, the hovers and asks of the UI load by the path they took.
local GM = GuildMarket
local Clock = GM.Clock
local Cells = GM.Cells
local Colours = GM.Colours
local Text = GM.Text
local Signal = GM.Signal
local Log = GM.Log
local Links = GM.Links
local Items = GM.Items
local Listings = GM.Listings
local Sales = GM.Sales
local Settings = GM.Settings
local Outside = GM.Outside
local Figures = GM.Figures
local Index = GM.Index
local Work = GM.Work
local Memory = GM.Memory
local Loop = GM.Loop
local Tooltips = GM.Tooltips
local Guard = GM.Guard
local Events = GM.Events

local TooltipLines = {}

local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"
local WAITING = "Fair Price: ..."       -- ("Reading..." is the screen's word for figures on their way: ui/Page)

-- PLACES: the field counts 260 to 330 tooltips a session (the design's count from console.log), so 256 items'
-- kinds hold most of what one session hovers.
local PLACES = 256

local placeItem, placeKind, placePrice, placeConf, placeTier, placeOutside = {}, {}, {}, {}, {}, {}
local placeFits, placeCount, placeLow, placeFacts, placeShared, placeUsed = {}, {}, {}, {}, {}, {}
for i = 1, PLACES do
  placeItem[i], placeKind[i], placePrice[i], placeConf[i], placeTier[i], placeOutside[i] = 0, 0, 0, 0, 0, 0
  placeFits[i], placeCount[i], placeLow[i], placeFacts[i], placeShared[i], placeUsed[i] = 0, 0, 0, 0, 0, 0
end
local shown = 0                 -- a stamp a place takes as it is shown: the least is let go first
local holders = {}              -- item -> how many places hold it, so a making of an item none holds looks no further
-- The UI load's hovers and asks by path (N04).
local told = { fresh = 0, made = 0, kept = 0, waited = 0, rested = 0, passed = 0, asks = 0, asked = 0 }
-- The session's first pricing (N04): whether this file has begun one, and of it, while it is under way, its ms so far
-- and the heap and the pool as it began.
local first = { isBegun = false, isUnder = false, ms = 0, heap = 0, pool = 0 }

local function Find(item, kind)
  if not holders[item] then
    return nil
  end
  for i = 1, PLACES do
    if placeItem[i] == item and placeKind[i] == kind then
      return i
    end
  end
  return nil
end

-- The place least lately shown (a free place, 0, first).
local function Least()
  local least = 1
  for i = 2, PLACES do
    if placeUsed[i] < placeUsed[least] then
      least = i
    end
  end
  return least
end

-- Place i takes what the making just made (F: Figures.Of's record of its item) left for its kind.
local function Fill(i, F)
  local price, conf, _, tier, _, outside, fits = Figures.Level(Figures.Kind(placeKind[i]))
  if price <= 0 and outside <= 0 and placeKind[i] <= Items.Kinds(placeItem[i]) then
    -- (nothing kept of it at its level: the outside figure goes with none of its facts, and is asked for as an unseen one's)
    local id, _, _, quality = Items.Kind(placeKind[i])
    outside, fits = Outside.Figure(id, quality)
  end
  placePrice[i], placeConf[i], placeTier[i], placeOutside[i], placeFits[i] = price, conf, tier, outside, fits
  placeCount[i], placeLow[i] = F.count, F.lowEach
  placeFacts[i], placeShared[i] = Figures.Rests(placeItem[i], F.now)
end

-- Place i let go (0 a free place), or given to the item's kind.
local function Hold(i, item, kind)
  local was = placeItem[i]
  if was ~= 0 then
    holders[was] = holders[was] > 1 and holders[was] - 1 or nil
  end
  if item ~= 0 then
    holders[item] = (holders[item] or 0) + 1
  end
  placeItem[i], placeKind[i] = item, kind
end

-- Every making refreshes the places of its item, one at an older clock too (a reading's: its facts are the newest, and
-- its clock's hour is held to the hover's like any other). The index's round makes every item: one look in `holders`
-- and at its cost for an item no place holds. A heavy one's takes a free place, for the kind that stands for the item.
Figures.Hear(function(item, F)
  if holders[item] then
    for i = 1, PLACES do
      if placeItem[i] == item then
        Fill(i, F)
      end
    end
  elseif Index.Cost(item) > Work.SCREEN_MS then
    local i = Least()
    if placeItem[i] == 0 then
      Hold(i, item, F.repKind > 0 and F.repKind or 1)
      Fill(i, F)
      shown = shown + 1
      placeUsed[i] = shown
    end
  end
end)

local function Drop(item)
  for i = 1, PLACES do
    if placeItem[i] ~= 0 and (item == nil or placeItem[i] == item) then
      Hold(i, 0, 0)
      placeUsed[i] = 0
    end
  end
end
Signal.On("item folded", function(from, into)
  Drop(from)
  Drop(into)
end)
local moves = {}
for i = 1, #Figures.SETTINGS do
  moves[Figures.SETTINGS[i]] = true
end
Signal.On(Settings.CHANGED, function(name)
  if moves[name] then
    Drop(nil)
  end
end)

local function Fresh(i, now)
  local facts, shared = Figures.Rests(placeItem[i], now)
  return placeFacts[i] == facts and placeShared[i] == shared
end

local function Light(item)
  local ms = Index.Cost(item)
  return ms <= Work.SCREEN_MS and Work.Fits(ms)
end

-- The session's first pricing, where this file makes it: what it took (N04).
local function TellFirst(item)
  local heapNow, poolNow = Memory.Heap(), Memory.Pool()
  first.isUnder = false
  Log.Add("engine N04", "the session's first pricing, by a tooltip or an ask: %.0f ms, the heap %+.2f MB, the pool %+.2f "
    .. "MB (an item of %s listing(s), %s sale(s))", first.ms, (heapNow or 0) - (first.heap or 0),
    (poolNow or 0) - (first.pool or 0), Text.Count(Listings.Open(item)), Text.Count(Sales.Open(item)))
end

-- Makes the item and keeps its kind's figures; returns the place. With a deadline (a step's) nothing where that came
-- first: the next ask goes on with it.
local function Make(item, kind, now, deadline)
  if not first.isBegun and Index.Made() == 0 then
    first.isBegun, first.isUnder, first.heap, first.pool = true, true, Memory.Heap(), Memory.Pool()
  end
  local began = Clock.Ms()
  local F = Figures.Of(item, now, deadline)
  first.ms = first.ms + Clock.Ms() - began
  if not F then
    return nil
  end
  local i = Find(item, kind)
  if not i then
    i = Least()
    Hold(i, item, kind)
  end
  Fill(i, F)
  shown = shown + 1
  placeUsed[i] = shown
  if first.isUnder then
    TellFirst(item)
  end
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

-- The lines of one item's figures; waiting: its Fair Price is on its way (price, conf and tier are then 0).
local function Say(add, stack, which, price, conf, tier, outside, fits, count, low, waiting)
  if price > 0 then
    add(Price("Fair Price: ", price, stack, which, Mark(conf)))
  elseif waiting then
    add(WAITING)
  end
  if count > 0 then
    add(Price("Low Price: ", low, stack, which, nil))
  end
  if outside > 0 and (price > 0 or waiting or fits == 0 or count == 0) then
    add(Price("TSC Price: ", outside, stack, which, fits == 0 and " (mismatch)" or nil))
  end
  if count > 0 then
    add("Listings: " .. Colours.Gold(Text.Count(count)))
  end
  if tier > 0 then
    add("Sells: " .. Cells.Sells(tier))
  end
end

-- The lines of what place i holds, all of one making.
local function SayPlace(add, stack, which, i)
  Say(add, stack, which, placePrice[i], placeConf[i], placeTier[i], placeOutside[i], placeFits[i], placeCount[i],
    placeLow[i], false)
end

-- The stack a tooltip prices, and where the title says another, the bracket's " for <stack>".
local function Stack(name, held)
  local inTitle = Tooltips.Count(name)
  local stack = held or inTitle
  return stack, stack ~= inTitle and (" for " .. Text.Count(stack)) or nil
end

-- The lines that take the place of those that waited: the item was just made.
local function Made(link, add, name, held)
  local stack, which = Stack(name, held)
  SayPlace(add, stack, which, (Find(Items.Find(link))))
end

-- THE REST (above): the job, which makes the item of the tooltip laid for `link` (looked for at each step: a fold may have
-- made it another).
local job = { name = "a tooltip's price", rank = Work.SCREEN, link = nil }

function job.step(_, deadline)
  local item, kind
  if Tooltips.Awaited() == job.link then
    item, kind = Items.Find(job.link)
  end
  if not item then
    return true
  end
  local now = Clock.Seconds()
  local i = Find(item, kind)
  if i and Fresh(i, now) then
    told.passed = told.passed + 1      -- (another's making of it came first)
  else
    job.midway = Make(item, kind, now, deadline) == nil
    if job.midway then
      return false
    end
    told.rested = told.rested + 1
  end
  Tooltips.Renew(Made)
  return true
end

local NextFrame, StopFrames
NextFrame, StopFrames = Events.Timer("a tooltip's price, away", function()
  if not job.step(job, Clock.Ms() + Work.SCREEN_MS) then
    NextFrame(0)
  end
end)

local function LetGo()
  StopFrames()
  Work.Cancel(job)
end

local Rested, StopRest
Rested, StopRest = Tooltips.Rest("the tooltip's prices", function(item)
  StopRest()                    -- (so the same item hovered again later waits for its rest again)
  local link = Tooltips.Awaited()
  if not link or Items.Find(link) ~= item then
    told.passed = told.passed + 1
    return
  end
  LetGo()
  job.link = link
  if Work.Rests(Work.SCREEN) then
    NextFrame(0)
  else
    Work.Add(job)
  end
end)

-- A heavy item not fresh: its kept figures (none where no place holds it) with its standing listings walked anew,
-- and its making waits for the cursor to rest.
local function Waiting(add, stack, which, item, kind, i, now)
  Rested(item, kind)
  local count, low = Figures.Standing(item, now)
  if i then
    told.kept = told.kept + 1
    return Say(add, stack, which, placePrice[i], placeConf[i], placeTier[i], placeOutside[i], placeFits[i], count, low,
      false)
  end
  told.waited = told.waited + 1
  Items.Kinds(item)
  local id, _, _, quality = Items.Kind(kind)
  local outside, fits = Outside.Figure(id, quality)
  Say(add, stack, which, 0, 0, 0, outside or 0, fits or 0, count, low, true)
end

function TooltipLines.Add(link, add, name, held)
  local stack, which = Stack(name, held)
  local item, kind = Items.Find(link)
  if not item then
    Outsider(link, add, stack, which)
    return
  end
  local now = Clock.Seconds()
  local i = Find(item, kind)
  if i and Fresh(i, now) then
    told.fresh = told.fresh + 1
    shown = shown + 1
    placeUsed[i] = shown
  elseif Light(item) then
    told.made = told.made + 1
    i = Make(item, kind, now)
  else
    Waiting(add, stack, which, item, kind, i, now)
    return true                 -- (better lines are on their way: Tooltips.Renew)
  end
  SayPlace(add, stack, which, i)
end

Tooltips.Lines("prices", TooltipLines.Add)

local function Each(link)
  local item, kind = Items.Find(link)
  if item then
    told.asks = told.asks + 1
    local now = Clock.Seconds()
    local i = Find(item, kind)
    if i and (Fresh(i, now) or not Light(item)) then
      told.asked = told.asked + 1
      shown = shown + 1
      placeUsed[i] = shown
    else
      i = Make(item, kind, now)
    end
    if placePrice[i] > 0 then
      return placePrice[i], placeConf[i]
    end
    if placeOutside[i] > 0 and placeFits[i] == 1 then
      return placeOutside[i], 0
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

Signal.On(Loop.GOES, function()
  LetGo()
  local hovers = told.fresh + told.made + told.kept + told.waited
  if hovers + told.asks > 0 then
    Log.Add("engine N04", "tooltip prices this UI load: %s hover(s) of a priced item: %s fresh, %s made in the hover (light), "
      .. "%s kept with Low Price and Listings walked (heavy, not fresh), %s waited with no Fair Price (heavy, never "
      .. "made); at a rest %s made, %s with nothing to make; %s ask(s) by other add-ons, %s answered as kept",
      Text.Count(hovers), Text.Count(told.fresh), Text.Count(told.made), Text.Count(told.kept),
      Text.Count(told.waited), Text.Count(told.rested), Text.Count(told.passed), Text.Count(told.asks),
      Text.Count(told.asked))
  end
  for k in pairs(told) do
    told[k] = 0
  end
end)

GM.TooltipLines = TooltipLines
