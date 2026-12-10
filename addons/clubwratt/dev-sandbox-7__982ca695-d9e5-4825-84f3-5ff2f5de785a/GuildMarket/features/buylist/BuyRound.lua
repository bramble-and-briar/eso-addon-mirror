-- BuyRound: the Buy List's part at the screens: putting a listing on the list and taking it off, and the round of
-- questions as the player arrives at a trader that holds listings of his list, each asked beside the Market. The
-- list itself is facts/BuyList.
--
-- The action "buyList" (the quinary button; the action "buy" hands its label, showing and press on to it by name
-- wherever the row's listing cannot be bought, so a place lists "buy" alone): on a row whose listing stands at
-- another trader than the one open, or with no trader open, and on every entry of the list itself. "Add to Buy
-- List" puts the row's listing on the list, "Remove from Buy List" takes it off; no box, no search, never a
-- purchase. A row is read only through its view's get(row, name): `what`, `item`, `kind`, `trader`, `guild`,
-- `guildName`, `stack`, `total`. A row whose `what` is "listing" is on the list where that listing is; one whose
-- `what` is "item" (it stands for its item) is on the list where any listing of the item is, and Remove takes that
-- one off; one whose `what` is "entry" is an entry of the list (the Market's Buy List rows): its button is the
-- list's at any trader, its own included, and whether or not its listing still stands anywhere, so whatever is on
-- the list can be taken off where the list is shown. Any other row has no such button.
--
-- The round. Three steps, registered by name so that the flow of the arrival at a trader lists them, the first
-- ahead of the step that puts the add-on's screen up, the other two after it (and before the scan):
--   "buylist: begin the round", "buylist: take the next", "buylist: await its end"
-- They ask nothing of the flow's context and keep their own under context.round. The first writes one thing for
-- the step that puts the screen up: context.show = { place, given, cursor, words }, the Market (place "market")
-- opened on the item the round offers first (given { item, kind }, the cursor word "held": the Market's view lands
-- its cursor on that item's row), words naming it for the log; nil where no round runs. The flow goes on to its
-- next step when the round is over, however it was over; it is ended, as "left", only where the trader was left.
-- The round runs once for each opening of a trader, wherever the arrival lists its steps: at a guild trader's stall
-- he walked up to, of a guild he is in or not (at a guild store opened from a banker the arrival does not run, so
-- nothing is looked for there by itself). Not at all while a scan or a flow "buy", "handoff" or "findDeals" runs, or
-- once the player has searched here himself. It sends SEARCHES_MOST of the trader's item searches an opening at the
-- most (each a request the game spaces out, about 3 s apart on the console: export 114 read 55 pages in 170 s); a
-- listing found on the page in hand costs none. What is left waits on the list for the next opening.
-- For each listing of the list at this trader, newest first: one priced above the gold carried is passed over and
-- stays; else, with the add-on's screen up, the flow "buy" is started for it by name (byItself: its question
-- takes Buy only after the hold; its Back ends the round; the listing is looked for on the trader's own pages
-- first, the search goes out under the screen) and its end awaited. With no screen up (he closed it) the round is
-- over and nothing more is searched for.
--   "done" (bought)        off the list by the booking itself (capture/Purchases, whatever flow bought it); the next
--   "back" (his Back)      it stays, and the round is over: he is left on the Market, the scan follows
--   "refused"              the game's reason "already gone": off the list, and one alert says so; any other
--                          reason: it stays; the next
--   "not found"            verdict "gone" (the item's own search showed all of it, on a page that came and was
--                          read: capture/Search): off the list, and one alert says so; "not on this page",
--                          "ranged": it stays; the next. Any other verdict (the trader could not be searched,
--                          the search was given up: his Back on the results, or its page came and was not read:
--                          "not read"): it stays, and the round is over
--   "no box", "no answer", "not sent", and any other end: the round is over; what is left stays on the list
-- The purchase's flow under way is the round's to end: where the flow the round runs in is cancelled (his press
-- cancels the arrival at a trader), the purchase's flow is cancelled with it and its question closed.
-- The flow "buyListRound" is those three steps alone, for a start by name.
-- One line a round: where it does not run, why, and how many of the list stand here; where it ran, as it ends: how
-- many of the list stand here, how many were looked for and with how many searches, how many of those searches'
-- pages came and were read, asked, bought and found gone,
-- what the list holds, and the seconds from its start (the store's opening) to its end.
-- A listing on the list names its trader by the guild's id as the game gives it (facts/BuyList's guildId), as the
-- trader's and the item's screens look for it; a listing the list refuses is told in the log and not put on.
--
--   BuyRound.FLOW         "buyListRound"
--   BuyRound.STEPS        the three step names, in order
--   BuyRound.SEARCHES_MOST   10
--   "buy list round"      the signal as a round begins at a trader's opening, for the trail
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
local Shell = GM.Shell

local BuyRound = {}

BuyRound.FLOW = "buyListRound"
BuyRound.STEPS = { "buylist: begin the round", "buylist: take the next", "buylist: await its end" }
BuyRound.SEARCHES_MOST = 10   -- about half a minute of the trader's searches before the scan's first page

local BUY = "buy"
local MARKET, HELD = "market", "held"   -- the place the round's questions are asked beside, and its cursor word
local AWAIT_MS = 900000
local PREFIX = "Guild Market: "

local visited = nil     -- the guild whose trader had its round this opening

Signal.Declare("buy list round")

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
-- whether the row stands for its item. Nothing where the row has no listing, or where a listing (not an entry of
-- the list) stands at the trader open: there the button is Buy.
local function ForList(row, place)
  local view = row ~= nil and Views.Get(place.view) or nil
  local get = view and view.get
  local what = get and get(row, "what")
  if what ~= "listing" and what ~= "item" and what ~= "entry" then
    return nil
  end
  local guildId, total = get(row, "guild"), get(row, "total")
  if not guildId or not total or (what ~= "entry" and guildId == TradingHouse.Open()) then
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
  elseif TradingHouse.Searched() > 0 then
    return "he has searched here himself"
  elseif Flow.Running(Scan.FLOW) or Flow.Running(BUY) or Flow.Running("handoff") or Flow.Running("findDeals") then
    return "the trader's pages are in use"
  end
  return nil
end

-- The place on the list of the next listing at this trader from `from` that the gold carried covers; each one
-- passed over for gold is said in the log once a round (round.poor).
local function Next(round, from)
  local gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
  local place = BuyList.AtTrader(round.guildId, from)
  while place do
    local _, _, _, price, stack = BuyList.Read(place)
    if price <= gold then
      return place
    elseif not round.poor[place] then
      round.poor[place] = true
      Log.Add("buy", "the Buy List: not enough gold for %s: passed over, it stays", Words(BuyList.Name(place), stack, price))
    end
    place = BuyList.AtTrader(round.guildId, place + 1)
  end
  return nil
end

-- How many listings of the list stand at this trader.
local function Here(guildId)
  local n, place = 0, BuyList.AtTrader(guildId, 1)
  while place do
    n = n + 1
    place = BuyList.AtTrader(guildId, place + 1)
  end
  return n
end

Flow.Step(BuyRound.STEPS[1], function(flow, context)
  local guildId = TradingHouse.Open()
  context.round, context.show = nil, nil
  if not guildId or not BuyList.AtTrader(guildId, 1) then
    return Flow.NEXT
  end
  local barred = Barred(guildId)
  if barred then
    Log.Add("buy", "the Buy List's round does not run: %s; %s of the list here", barred, Text.Whole(Here(guildId)))
    return Flow.NEXT
  end
  visited = guildId
  local round = { guildId = guildId, from = 1, here = Here(guildId), offered = 0, searches = 0, read = 0, asked = 0, bought = 0,
    gone = 0, began = Clock.Ms(), poor = {} }
  context.round = round
  local first = Next(round, 1)
  if first then
    local item, kind = BuyList.Read(first)
    context.show = { place = MARKET, given = { item = item, kind = kind }, cursor = HELD, words = BuyList.Name(first) }
  end
  Signal.Emit("buy list round")
  return Flow.NEXT
end)

local function Over(context, why)
  local round = context.round
  context.round = nil
  Log.Add("buy", "the Buy List's round is over (%s): %s of the list here, %s looked for with %s search(es) (%s page(s) of "
    .. "them came and were read), %s asked, %s bought, %s gone; the list holds %s; %.1f s from its start", why,
    Text.Whole(round.here), Text.Whole(round.offered), Text.Whole(round.searches), Text.Whole(round.read),
    Text.Whole(round.asked), Text.Whole(round.bought), Text.Whole(round.gone),
    Text.Whole(BuyList.Count()), (Clock.Ms() - round.began) / 1000)
  return Flow.To(BuyRound.STEPS[3])
end

-- Acts on the end of the purchase's flow for the listing in hand: the step to go on with.
local function Ended(context, reason, bought)
  local round = context.round
  local seek = bought.seek
  local place = BuyList.Find(seek.item, seek.kind, round.guildId, round.stack, round.price)
  local gone = (reason == "not found" and bought.verdict == "gone") or (reason == "refused" and bought.why == "already gone")
  round.searches = round.searches + (bought.searched and 1 or 0)
  round.read = round.read + (bought.read and 1 or 0)
  round.asked = round.asked + (bought.offered or 0)
  if reason == "left" or TradingHouse.Open() ~= round.guildId then
    return Flow.End("left")
  elseif reason == "done" or gone then
    -- (Bought: the booking took it off the list, capture/Purchases. Gone: taken off here.)
    round.bought = round.bought + (gone and 0 or 1)
    round.gone = round.gone + (gone and 1 or 0)
    if gone and place then
      BuyList.Remove(place)
      Saved.Flush()
    end
    if gone then
      Tell(Words(round.name, round.stack, round.price) .. " is no longer listed here: bought or taken down ("
        .. Text.Whole(bought.others or 0) .. " other listing(s) of it here). Taken off the buy list.")
    end
  elseif reason == "back" then
    return Over(context, "his Back on the question")
  elseif reason == "refused"
      or (reason == "not found" and (bought.verdict == "ranged" or bought.verdict == "not on this page")) then
    round.from = (place or round.from) + 1
  else
    return Over(context, reason .. (bought.verdict and (", " .. bought.verdict) or ""))
  end
  return Flow.To(BuyRound.STEPS[2])
end

-- The round's purchase ended with the round, where it is still under way.
local function EndPurchase(bought)
  if not bought.ended then
    Flow.Cancel(bought, "cancelled")
  end
end

Flow.Step(BuyRound.STEPS[2], function(flow, context)
  local round = context.round
  if not round then
    return Flow.NEXT
  elseif TradingHouse.Open() ~= round.guildId then
    context.round = nil
    return Flow.End("left")
  end
  local place = Next(round, round.from)
  if not place then
    return Over(context, "no more of the list here")
  elseif not Shell.Place() then
    return Over(context, "the add-on's screen is not up to ask beside")
  elseif round.searches >= BuyRound.SEARCHES_MOST then
    return Over(context, "the most searches an opening; the rest wait for the next")
  end
  local item, kind, _, price, stack = BuyList.Read(place)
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
  Flow.Took(flow, EndPurchase, started)
  return Flow.NEXT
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
