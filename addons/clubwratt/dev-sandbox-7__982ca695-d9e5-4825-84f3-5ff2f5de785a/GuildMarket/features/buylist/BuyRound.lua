-- BuyRound: the Buy List's part at the screens: putting a listing on the list and taking it off, and the round of
-- boxes as the player arrives at a trader that holds listings of his list. The list itself is facts/BuyList.
--
-- The action "buyList" (the quinary button; the action "buy" hands its label, showing and press on to it by name
-- wherever the row's listing cannot be bought, so a place lists "buy" alone): on a row whose listing stands at
-- another trader than the one open, or with no trader open. "Add to Buy List" puts the row's listing on the list,
-- "Remove from Buy List" takes it off; no box. A row is read only through its view's get(row, name): `what`,
-- `item`, `kind`, `trader`, `guild`, `guildName`, `stack`, `total`. A row whose `what` is "listing" is on the list
-- where that listing is; one whose `what` is "item" (it stands for its item) is on the list where any listing of
-- the item is, and Remove takes that one off. Any other row has no such button.
--
-- The round. Three steps, registered by name so that the flow of the arrival at a trader lists them ahead of its
-- own (before the Market goes up and before the scan):
--   "buylist: begin the round", "buylist: take the next", "buylist: await its end"
-- They ask nothing of the flow's context and keep their own under context.round. The flow goes on to its next
-- step when the round is over, however it was over; it is ended, as "left", only where the trader was left.
-- The round runs once for each opening of a trader, and not at all: at a trader of a guild the player is in,
-- while a scan or a flow "buy", "handoff" or "findDeals" runs, or once the player has searched here himself.
-- For each listing of the list at this trader, newest first: one priced above the gold carried is passed over and
-- stays; else the flow "buy" is started for it by name (byItself: its box takes Buy only after the hold; the
-- listing is looked for on the trader's own pages first) and its end awaited:
--   "done" (bought)        off the list; the next
--   "refused"              the game's reason "already gone": off the list, and one alert says so; any other
--                          reason: it stays; the next
--   "not found"            verdict "gone": off the list, and one alert says so; "not on this page", "ranged": it
--                          stays; the next. Any other verdict (the trader could not be searched, or the search
--                          was given up: his Back on the results): the round is over
--   "back", "no answer", "not sent", and any other end: the round is over; what is left stays on the list
-- The flow "buyListRound" is those three steps alone, for a start by name.
-- A listing on the list names its trader by the guild's id as the game gives it (facts/BuyList's guildId), as the
-- trader's and the item's screens look for it; a listing the list refuses is told in the log and not put on.
--
--   BuyRound.FLOW         "buyListRound"
--   BuyRound.STEPS        the three step names, in order
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Items = GM.Items
local BuyList = GM.BuyList
local Scan = GM.Scan
local Views = GM.Views
local Actions = GM.Actions

local BuyRound = {}

BuyRound.FLOW = "buyListRound"
BuyRound.STEPS = { "buylist: begin the round", "buylist: take the next", "buylist: await its end" }

local BUY = "buy"
local AWAIT_MS = 900000
local PREFIX = "Guild Market: "

local visited = nil     -- the guild whose trader had its round this opening

local function Tell(text)
  Log.Add("buy", "the Buy List told: %s", text)
  local alert = rawget(_G, "ZO_Alert")
  if alert then
    alert(UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. text)
  end
end

local function Words(name, stack, price)
  local each = Text.Gold(stack > 0 and price / stack or price)
  return tostring(name) .. " at " .. each .. (stack > 1 and (" (" .. Text.Whole(stack) .. ")") or "")
end

-- The row's listing where it is one for the list: its item, kind, guild id, guild's name, stack, price, and
-- whether the row stands for its item. Nothing where the row has no listing or its listing stands at the trader
-- open.
local function ForList(row, place)
  local view = row ~= nil and Views.Get(place.view) or nil
  local get = view and view.get
  local what = get and get(row, "what")
  if what ~= "listing" and what ~= "item" then
    return nil
  end
  local guildId, total = get(row, "guild"), get(row, "total")
  if not guildId or not total or guildId == TradingHouse.Open() then
    return nil
  end
  return get(row, "item"), get(row, "kind"), guildId, get(row, "guildName"), get(row, "stack"), total, what == "item"
end

local function OnList(item, kind, guildId, stack, price, byItem)
  if byItem then
    return BuyList.OfItem(item)
  end
  return BuyList.Find(item, kind, guildId, stack, price)
end

Actions.Declare({
  id = "buyList",
  button = "quinary",
  label = function(row, place)
    local item, kind, guildId, _, stack, price, byItem = ForList(row, place)
    return item and OnList(item, kind, guildId, stack, price, byItem) and "Remove from Buy List" or "Add to Buy List"
  end,
  shows = function(row, place)
    return ForList(row, place) ~= nil
  end,
  run = function(row, place)
    local item, kind, guildId, guildName, stack, price, byItem = ForList(row, place)
    if not item then
      return
    end
    local held = OnList(item, kind, guildId, stack, price, byItem)
    if held then
      BuyList.Remove(held)
    elseif not BuyList.Add(item, kind, Items.Name(item), guildId, guildName, price, stack, Clock.Seconds()) then
      Log.Add("buy", "the Buy List: %s was not put on: the list cannot keep it", Words(Items.Name(item), stack, price))
      return
    end
    Saved.Flush()
    Log.Add("buy", "the Buy List: %s %s; it holds %s", held and "took off" or "put on", Words(Items.Name(item), stack, price),
      Text.Whole(BuyList.Count()))
    Actions.Refresh()
  end,
})

-- Why no round runs at the trader open now; nothing where one may.
local function Barred(guildId)
  if not guildId then
    return "no trader is open"
  elseif visited == guildId then
    return "this opening had its round"
  elseif TradingHouse.Member() then
    return "the trader is of a guild of his"
  elseif TradingHouse.Searched() > 0 then
    return "he has searched here himself"
  elseif Flow.Running(Scan.FLOW) or Flow.Running(BUY) or Flow.Running("handoff") or Flow.Running("findDeals") then
    return "the trader's pages are in use"
  end
  return nil
end

Flow.Step(BuyRound.STEPS[1], function(flow, context)
  local guildId = TradingHouse.Open()
  context.round = nil
  if not guildId or not BuyList.AtTrader(guildId, 1) then
    return Flow.NEXT
  end
  local barred = Barred(guildId)
  if barred then
    Log.Add("buy", "the Buy List's round does not run: %s", barred)
    return Flow.NEXT
  end
  visited = guildId
  context.round = { guildId = guildId, from = 1, offered = 0, bought = 0 }
  return Flow.NEXT
end)

local function Over(context, why)
  local round = context.round
  context.round = nil
  Log.Add("buy", "the Buy List's round is over (%s): %s offered, %s bought", why, Text.Whole(round.offered), Text.Whole(round.bought))
  return Flow.To(BuyRound.STEPS[3])
end

-- Acts on the end of the purchase's flow for the listing in hand: the step to go on with.
local function Ended(context, reason, bought)
  local round = context.round
  local seek = bought.seek
  local place = BuyList.Find(seek.item, seek.kind, round.guildId, round.stack, round.price)
  local gone = (reason == "not found" and bought.verdict == "gone") or (reason == "refused" and bought.why == "already gone")
  if reason == "left" or TradingHouse.Open() ~= round.guildId then
    context.round = nil
    return Flow.End("left")
  elseif reason == "done" or gone then
    round.bought = round.bought + (gone and 0 or 1)
    if place then
      BuyList.Remove(place)
      Saved.Flush()
    end
    if gone then
      Tell(Words(round.name, round.stack, round.price) .. " is no longer listed here: bought or taken down ("
        .. Text.Whole(bought.others or 0) .. " other listing(s) of it here). Taken off the buy list.")
    end
  elseif reason == "refused" or (reason == "not found" and (bought.verdict == "ranged" or bought.verdict == "not on this page")) then
    round.from = (place or round.from) + 1
  else
    return Over(context, reason .. (bought.verdict and (", " .. bought.verdict) or ""))
  end
  return Flow.To(BuyRound.STEPS[2])
end

Flow.Step(BuyRound.STEPS[2], function(flow, context)
  local round = context.round
  if not round then
    return Flow.NEXT
  elseif TradingHouse.Open() ~= round.guildId then
    context.round = nil
    return Flow.End("left")
  end
  local gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
  local place = BuyList.AtTrader(round.guildId, round.from)
  while place do
    local item, kind, _, price, stack = BuyList.Read(place)
    if price <= gold then
      round.from, round.stack, round.price, round.name = place, stack, price, BuyList.Name(place)
      round.offered = round.offered + 1
      round.buying = { seek = { item = item, kind = kind, guildId = round.guildId, stack = stack, price = price },
        byItself = true, quietMiss = true }
      local started = Flow.Start(BUY, round.buying)
      if not started then
        return Over(context, "a purchase is under way")
      elseif started.ended then
        return Ended(context, started.ended, round.buying)
      end
      return Flow.NEXT
    end
    Log.Add("buy", "the Buy List: not enough gold for %s: passed over, it stays", Words(BuyList.Name(place), stack, price))
    place = BuyList.AtTrader(round.guildId, place + 1)
  end
  return Over(context, "no more of the list here")
end)

Flow.Step(BuyRound.STEPS[3], function(flow, context, signal, name, reason, bought)
  local round = context.round
  if not round then
    return Flow.NEXT
  elseif signal == "flow ended" and name == BUY and bought == round.buying then
    return Ended(context, reason, bought)
  elseif signal == Flow.TIMEOUT then
    return Over(context, "no end of the purchase")
  end
  return Flow.Wait(AWAIT_MS, "flow ended")
end)

Flow.Define(BuyRound.FLOW, BuyRound.STEPS)

Signal.On("trader left", function()
  visited = nil
  local flow = Flow.Running(BuyRound.FLOW)
  if flow then
    Flow.Cancel(flow, "left")
  end
end)

GM.BuyRound = BuyRound
