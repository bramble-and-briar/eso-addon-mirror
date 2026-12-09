-- ItemByPrice: the view `byPrice`, an item's standing listings in steps of price, cheapest first, as the rule
-- Depth makes them (ItemReadings.Steps). Given `item`. A row is a step's slot in the reading's holder.
--
-- Columns: Price (the step's lowest price; "<price> +" for the step of the dear ones), Standing ("<listings>
-- (<units>)" where every listing counts whole in the wait, "<counted by traffic> of <listings> (<units>)" where
-- fewer count, "0 of <listings>" where none), Ahead (the listings under the step: "none", "12", or "12 (4.5 by
-- traffic)" where by their traders' traffic they count for another figure; "" on the dear step), Sells In (the
-- wait there: "<tier word> (about <span>)", "not known" where no rate is known), Age (its oldest listing's), Marks
-- (which of "Fair Price" and "TSC" the rule marks in the step). Sorts: Price (cheapest first, the default),
-- Standing (most first), Ahead (fewest first), Sells In (soonest first), Age (oldest first); Marks by its words.
-- The words beside a step: what stands in it, what a new listing at its price meets, and its marks.
-- Empty: "No listing of it stands in the scans kept and it has no Fair Price yet, so there is no price to step from."
--
--   get(row, name): what "step", item, name, each (the step's lowest price).   ItemByPrice.VIEW  "byPrice"
local GM = GuildMarket
local Text = GM.Text
local Signal = GM.Signal
local Items = GM.Items
local Figures = GM.Figures
local Pace = GM.Pace
local Depth = GM.Depth
local Readings = GM.Readings
local ItemReadings = GM.ItemReadings
local Views = GM.Views
local Shell = GM.Shell
local Clock = GM.Clock
local ItemWords = GM.ItemWords

local ItemByPrice = {}

ItemByPrice.VIEW = "byPrice"

local EMPTY = "No listing of it stands in the scans kept and it has no Fair Price yet, so there is no price to step from."
-- By column: the holder's column a row is put in order by.
local KEYS = { name = "low", standing = "count", ahead = "ahead", sellsIn = "wait", age = "oldest" }

local R = nil
local shown = { item = 0, outside = 0 }
local order = {}

local function Before(a, b)
  local key = R[order.key]
  local va, vb = key[a], key[b]
  if va ~= vb then
    if order.down then
      return va > vb
    end
    return va < vb
  end
  return a < b
end

-- The rule's marks of a step: whether the Fair Price, and the outside figure that fits, fall in it.
local function Marked(row)
  local marks = R.marks[row]
  return marks % 2 == Depth.MARK_FAIR, marks >= Depth.MARK_OUTSIDE
end

local function Marks(row)
  local fair, outside = Marked(row)
  if fair and outside then
    return "Fair Price, TSC"
  end
  return fair and "Fair Price" or outside and "TSC" or ""
end

-- A count that may be a fraction: whole from 10, else to one decimal, a whole one with none.
local function Number(x)
  if x >= 10 then
    return Text.Count(Text.Round(x))
  end
  return (Text.Format("%.1f", x):gsub("%.0$", ""))
end

local function Standing(row)
  local count, counted = Text.Count(R.count[row]), Number(R.counted[row])
  if R.counted[row] <= 0 then
    return "0 of " .. count
  end
  return (counted == count and count or (counted .. " of " .. count)) .. " (" .. Text.Count(R.units[row]) .. ")"
end

local function SellsIn(row)
  local wait = R.wait[row]
  if wait <= 0 then
    return "not known"
  end
  return ItemWords.Tier(Pace.TierOf(wait)) .. " (about " .. Text.Span(wait * 3600) .. ")"
end

local function Ahead(row)
  if row == R.dearer then
    return ""
  end
  if R.aheadCount[row] <= 0 then
    return "none"
  end
  local whole, by = Text.Count(R.aheadCount[row]), Number(R.ahead[row])
  return by == whole and whole or (whole .. " (" .. by .. " by traffic)")
end

local function Read(ask, rows)
  local item = ask.given and ask.given.item
  if not item then
    rows:Final()
    return nil
  end
  shown.item = item
  local F = Figures.Of(item, Clock.Seconds())
  shown.outside = F.outside
  R = ItemReadings.Steps(ItemByPrice.VIEW, item, function(holder)
    if holder.pending or not rows:Live() then
      return
    end
    local n = holder.n
    for i = 1, n do
      order[i] = holder.order[i]
    end
    for i = #order, n + 1, -1 do
      order[i] = nil
    end
    order.key = KEYS[ask.sort] or "low"
    order.down = ask.order == "down"
    table.sort(order, Before)
    for i = 1, n do
      rows:Add(order[i])
    end
    rows:Final()
  end)
  return function()
    Readings.Cancel(ItemByPrice.VIEW)
  end
end

local function Has(row)
  return R ~= nil and type(row) == "number" and row >= 1 and row <= R.slots
end

local function Words(row)
  local low = Text.Gold(R.low[row])
  local text = Text.Count(R.count[row]) .. " listing(s) (" .. Text.Count(R.units[row]) .. " units) from " .. low
    .. (row == R.dearer and " up" or (" to under " .. Text.Gold(R.low[row] + R.width))) .. ", at "
    .. Text.Count(R.traders[row]) .. " trader(s)."
  if row ~= R.dearer then
    text = text .. "\nA new listing at " .. low .. ": " .. Ahead(row) .. " ahead; sells in " .. SellsIn(row) .. ", at a busy trader."
  end
  local fair, outside = Marked(row)
  if fair then
    text = text .. "\nFair Price: " .. Text.Gold(R.price) .. "."
  end
  if outside then
    text = text .. "\nTSC: " .. Text.Gold(shown.outside) .. "."
  end
  return text
end

Views.Declare({
  name = ItemByPrice.VIEW,
  columns = {
    { id = "name", header = "Price", width = 150, align = "left", sorts = true, first = "up",
      cell = function(row) return row == R.dearer and (Text.Gold(R.low[row]) .. " +") or Text.Gold(R.low[row]) end },
    { id = "standing", header = "Standing", width = 160, sorts = true, first = "down",
      cell = Standing },
    { id = "ahead", header = "Ahead", width = 180, sorts = true, first = "up", cell = Ahead },
    { id = "sellsIn", header = "Sells In", width = 215, sorts = true, first = "up", cell = SellsIn },
    { id = "age", header = "Age", width = 83, sorts = true, first = "down", cell = function(row) return Text.Span(R.oldest[row]) end },
    { id = "marks", header = "Marks", width = 292, align = "left", sorts = "text", first = "up", cell = Marks, text = Marks },
  },
  sort = { column = "name", order = "up" },
  read = Read,
  reading = "Reading the trader scans.",
  empty = EMPTY,
  beside = function(row)
    if not Has(row) then return nil end
    return nil, Items.Name(shown.item), Words(row)
  end,
  get = function(row, name)
    if not Has(row) then return nil end
    if name == "what" then return "step"
    elseif name == "item" then return shown.item
    elseif name == "name" then return Items.Name(shown.item)
    elseif name == "each" then return R.low[row]
    end
    return nil
  end,
})

Signal.On("item touched", function(item)
  local place = Shell.Place()
  if place and place.view == ItemByPrice.VIEW and place.given and place.given.item == item then
    Shell.Again()
  end
end)

GM.ItemByPrice = ItemByPrice
