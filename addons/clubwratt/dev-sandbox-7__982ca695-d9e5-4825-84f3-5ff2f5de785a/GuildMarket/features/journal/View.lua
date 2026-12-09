-- TradesView: the Trades tab's view, `trades`: a row is one of the player's purchases, one of his own sales, or a
-- flip (a sale of his that a purchase of his before it covers), newest first at first. Its reading is
-- TradesReading's; its cells and the words beside a row are worded here, when the row comes into sight, from the
-- reading's numbers. The words beside a row are the item's own tooltip (beside) with the trade's lines under it
-- (Tooltips.Lines "trades", added only while a row of this view is under the cursor and the tooltip is its item's).
--
--   TradesView.Words(M, slot, add)  the trade's lines beside its row, each through add(text)
--   TradesView.TEXTS               the view's fixed texts by name
-- Declares the view "trades" (Views.Declare) as this file loads. Its rows answer get(row, name) for what, item,
-- kind, link, name, trader, guild, guildName, stack, total, each, level, quality; ends and seller are nil.
local GM = GuildMarket
local Text = GM.Text
local Room = GM.Room
local Settings = GM.Settings
local Items = GM.Items
local Journal = GM.Journal
local Traders = GM.Traders
local Deal = GM.Deal
local Views = GM.Views
local Shell = GM.Shell
local Tooltips = GM.Tooltips
local Matching = GM.Matching
local TradesReading = GM.TradesReading

local TradesView = {}

local TEXTS = {
  reading = "Reading the ledger.",
  noRoom = "Add-on memory is at %s of the 90 MB the game switches every add-on off at, so your trades are not read. Close the game and start it again (a UI reload gives little back), then open Trades.",
  noneYet = "None yet. What you buy at any guild trader and what you sell in your guilds shows here as it happens, kept %s days.",
  words = "No trade of yours of the kinds ticked matches the words in the search box.",
  noneOf = "None of your %s is kept yet: a flip is a sale of yours that a purchase of yours before it covers, a sale one that none covers.",
  bought = "Bought %s for %s (%s each) at %s, %s.",
  paid = "Paid %s each; Fair Price when bought: %s (%s).",
  fairNow = "Fair Price now: %s.",
  allSold = "Every unit of it sold, as the matching counts your sales of the item, oldest purchase first.",
  gone = "%s not with you nor listed: gone from your hands some way the ledger does not see (used, mailed, a sale it missed).",
  left = "%s left: %s (%s of them in your listings).",
  estimateBought = "An estimate: your sales of the item are matched to your purchases, oldest purchase first.",
  sold = "Sold %s for %s in %s, %s.",
  fees = "After the guild's fees: %s.",
  listedFair = "Listed at %s each; Fair Price when listed: %s (%s).",
  listed = "Listed at %s each.",
  uncovered = "No purchase of yours before it covers it: no cost or profit is counted.",
  covered = "Bought before it%s for %s: profit %s on %s, %s.",
  coveredOf = " (%s of its %s)",
  estimateSold = "An estimate: matched to your purchases of the item, oldest purchase first.",
}
TradesView.TEXTS = TEXTS

local S = Matching.STATE
local BOUGHT = Matching.BOUGHT
local STATE_CELL = { [S.NOT_LISTED] = "Not listed", [S.PART] = "Listed", [S.LISTED] = "Listed", [S.RESOLD] = "Resold",
  [S.GONE] = "Gone" }
local STATE_WORDS = { [S.NOT_LISTED] = "Not Listed", [S.PART] = "Part Listed", [S.LISTED] = "Listed" }
local GOLD, DIM, OFF = "|cFFD640", "|c999999", "|r"
local Format, Gold, Count = Text.Format, Text.Gold, Text.Count
local abs = math.abs

local function Each(M, slot)
  return M.price[slot] / M.units[slot]
end

local function Signed(gold)
  local signed = Text.SignedGold(gold)
  local first = string.sub(signed, 1, 1)
  if first == "+" then
    return GOLD .. signed .. OFF
  elseif first == "-" then
    return DIM .. signed .. OFF
  end
  return signed
end

-- How a price stood against a Fair Price: "level", or "12% under", "3% over".
local function Against(each, fair)
  local percent = Deal.Return(each - fair, fair)
  if percent == 0 then
    return "level"
  end
  return Text.Percent(abs(percent)) .. (percent > 0 and " over" or " under")
end

local function KindOf(M, row)
  local kind = M.kind[row]
  if kind <= 0 or Items.Kinds(M.item[row]) < kind then
    return nil
  end
  local _, _, level, quality = Items.Kind(kind)
  return level, quality
end

-- The item's name in its quality's colour (the game's GetItemQualityColor).
local function NameCell(row)
  local M = TradesReading.Current()
  if not M then
    return ""
  end
  local name = Items.Name(M.item[row]) or ""
  local _, quality = KindOf(M, row)
  return quality and GetItemQualityColor(quality):Colorize(name) or name
end

local function StateCell(row)
  local M = TradesReading.Current()
  if not (M and M.done) then
    return ""
  end
  local state = M.state[row]
  if M.sort[row] == BOUGHT then
    local word, left = STATE_CELL[state], M.left[row] - M.gone[row]
    if state == S.PART then
      return word .. " " .. Count(M.given[row]) .. "/" .. Count(left)
    elseif left > 0 then
      return word .. " " .. Count(left)
    end
    return word
  elseif state == S.FLIPPED then
    if M.covered[row] < M.units[row] then
      return "Flipped " .. Count(M.covered[row]) .. "/" .. Count(M.units[row])
    end
    return "Flipped " .. Count(M.covered[row])
  end
  return "Sold"
end

local function PriceCell(row)
  local M = TradesReading.Current()
  if not M then
    return ""
  end
  local units = M.units[row]
  local text = Gold(Each(M, row))
  if units > 1 then
    text = text .. " (" .. Count(units) .. ")"
  end
  local fair = TradesReading.FairNow(M, row)
  if fair > 0 then
    text = text .. " / " .. Gold(fair)
  end
  return text
end

local function ProfitCell(row)
  local M = TradesReading.Current()
  if not (M and M.done) then
    return ""
  end
  if M.state[row] == S.SOLD then
    return Signed(M.net[row])
  elseif TradesReading.Has(M, row) then
    return Gold(M.cost[row]) .. " " .. Signed(M.profit[row])
  end
  return ""
end

local function PercentCell(row)
  local M = TradesReading.Current()
  local percent = M and M.done and TradesReading.Percent(M, row)
  return percent and Text.Percent(percent) or ""
end

local function WhenCell(row)
  local M = TradesReading.Current()
  return M and Text.Span(M.now - M.time[row]) or ""
end

local function GuildCell(row)
  local M = TradesReading.Current()
  return M and TradesReading.GuildName(M, M.guild[row]) or ""
end

local function BoughtWords(M, slot, add)
  local units, each, fair = M.units[slot], Each(M, slot), M.fair[slot]
  local guild = TradesReading.GuildName(M, M.guild[slot])
  add(Format(TEXTS.bought, Count(units), Gold(M.price[slot]), Gold(each),
    guild ~= "" and (guild .. "'s trader") or "a guild trader", Text.Ago(M.now - M.time[slot])))
  if fair > 0 then
    add(Format(TEXTS.paid, Gold(each), Gold(fair), Against(each, fair)))
  end
  local now = TradesReading.FairNow(M, slot)
  if now > 0 then
    add(Format(TEXTS.fairNow, Gold(now)))
  end
  if not M.done then
    return
  end
  local state, gone = M.state[slot], M.gone[slot]
  if state == S.RESOLD and gone == 0 then
    add(TEXTS.allSold)
    return
  end
  if state ~= S.GONE and state ~= S.RESOLD then
    add(Format(TEXTS.left, Count(M.left[slot] - gone), STATE_WORDS[state], Count(M.given[slot])))
  end
  if gone > 0 then
    add(Format(TEXTS.gone, Count(gone)))
  end
  if state ~= S.GONE and state ~= S.RESOLD then
    add(TEXTS.estimateBought)
  end
end

local function SoldWords(M, slot, add)
  local guild, each, fair = TradesReading.GuildName(M, M.guild[slot]), Each(M, slot), M.fair[slot]
  add(Format(TEXTS.sold, Count(M.units[slot]), Gold(M.price[slot]), guild ~= "" and guild or "a guild of yours",
    Text.Ago(M.now - M.time[slot])))
  add(Format(TEXTS.fees, Gold(Deal.Net(M.price[slot], Settings.Get("keep")))))
  if fair > 0 then
    add(Format(TEXTS.listedFair, Gold(each), Gold(fair), Against(each, fair)))
  else
    add(Format(TEXTS.listed, Gold(each)))
  end
  local now = TradesReading.FairNow(M, slot)
  if now > 0 then
    add(Format(TEXTS.fairNow, Gold(now)))
  end
  if not M.done then
    return
  end
  if M.state[slot] ~= S.FLIPPED then
    add(TEXTS.uncovered)
    return
  end
  local covered, units = M.covered[slot], M.units[slot]
  local of = covered < units and Format(TEXTS.coveredOf, Count(covered), Count(units)) or ""
  add(Format(TEXTS.covered, of, Gold(M.cost[slot]), Text.SignedGold(M.profit[slot]),
    Gold(M.profit[slot] + M.cost[slot]), Text.Percent(TradesReading.Percent(M, slot))))
  add(TEXTS.estimateSold)
end

function TradesView.Words(M, slot, add)
  if M.sort[slot] == BOUGHT then
    BoughtWords(M, slot, add)
  else
    SoldWords(M, slot, add)
  end
end

local function Link(M, row)
  local kind = M.kind[row]
  return Items.Link(M.item[row], kind > 0 and kind or 1)
end

local GET = {
  what = function() return "trade" end,
  item = function(M, row) return M.item[row] end,
  kind = function(M, row) return M.kind[row] > 0 and M.kind[row] or nil end,
  link = Link,
  name = function(M, row) return Items.Name(M.item[row]) end,
  trader = function(M, row) return Traders.Number(M.guild[row]) end,
  guild = function(M, row) return M.guild[row] end,
  guildName = function(M, row) return TradesReading.GuildName(M, M.guild[row]) end,
  stack = function(M, row) return M.units[row] end,
  total = function(M, row) return M.price[row] end,
  each = Each,
  level = function(M, row) return (KindOf(M, row)) end,
  quality = function(M, row) return select(2, KindOf(M, row)) end,
}

local function Get(row, name)
  local M = TradesReading.Current()
  local read = GET[name]
  if not (M and read and type(row) == "number" and row >= 1 and row <= M.n) then
    return nil
  end
  return read(M, row)
end

local function Empty(ask)
  if not Room.For(TradesReading.ROOM_MB) then
    return Format(TEXTS.noRoom, Text.Whole(Room.Pool() or 0))
  end
  if not Journal.Newest() then
    return Format(TEXTS.noneYet, Text.Whole(Journal.DAYS))
  end
  if ask.words and ask.words ~= "" then
    return TEXTS.words
  end
  local purchases, sales, flips = TradesReading.Wanted(ask.filters or {})
  local kinds = {}
  if purchases then kinds[#kinds + 1] = "purchases" end
  if sales then kinds[#kinds + 1] = "sales" end
  if flips then kinds[#kinds + 1] = "flips" end
  return Format(TEXTS.noneOf, table.concat(kinds, " or "))
end

local function Beside(row)
  local M = TradesReading.Current()
  return M and Link(M, row) or nil
end

Views.Declare({
  name = "trades",
  columns = {
    { id = "name", header = "Item", width = 285, align = "left", sorts = true, first = "up", cell = NameCell },
    { id = "state", header = "State", width = 158, sorts = true, first = "up", cell = StateCell },
    { id = "price", header = "Price", width = 190, sorts = true, first = "down", cell = PriceCell },
    { id = "profit", header = "Profit", width = 130, sorts = true, first = "down", cell = ProfitCell },
    { id = "percent", header = "%", width = 101, sorts = true, first = "down", cell = PercentCell },
    { id = "when", header = "When", width = 70, sorts = true, first = "down", cell = WhenCell },
    { id = "guild", header = "Guild", width = 132, sorts = true, first = "up", cell = GuildCell },
  },
  sort = { column = "when", order = "down" },
  filters = {
    { id = "purchases", kind = "tick", label = "Purchases", default = false },
    { id = "sales", kind = "tick", label = "Sales", default = false },
    { id = "flips", kind = "tick", label = "Flips", default = false },
    { id = "when", kind = "choice", label = "When", default = "any", options = {
      { id = "any", label = "Any Time" }, { id = "day", label = "Last 24 Hours" }, { id = "days3", label = "Last 3 Days" },
      { id = "days7", label = "Last 7 Days" }, { id = "days30", label = "Last 30 Days" } } },
    { id = "words", kind = "words", label = "Search" },
  },
  read = TradesReading.Start,
  empty = Empty,
  reading = TEXTS.reading,
  beside = Beside,
  get = Get,
})

Tooltips.Lines("trades", function(itemLink, add)
  local place, M, row = Shell.Place(), TradesReading.Current(), Shell.Row()
  if not (place and place.view == "trades" and M and type(row) == "number" and row <= M.n) then
    return
  end
  local item = Items.Find(itemLink)
  if item and Items.Into(item) == M.item[row] then
    TradesView.Words(M, row, add)
  end
end)

GM.TradesView = TradesView
