-- BuyRound: the Buy List's part at the screens: putting a listing on the list and taking it off, and the round of
-- questions as the player arrives at a trader that holds listings of his list, each asked beside the Market. The
-- list itself is facts/BuyList.
--
-- The action "buyList" (the quinary button; the action "buy" hands its label, showing and press on to it by name
-- wherever the row's listing cannot be bought, so a place lists "buy" alone): on a row whose listing stands at
-- another trader than the one open, or with no trader open, or at the trader open where the screen is not inside the
-- trader's own scene (Create Listing's: Buy stands only inside the trader's, features/buy/Buy), and on every entry
-- of the list itself. "Add to Buy
-- List" puts the row's listing on the list, "Remove from Buy List" takes it off; no box, no search, never a
-- purchase. A row is read only through its view's get(row, name): `what`, `item`, `kind`, `trader`, `guild`,
-- `guildName`, `stack`, `total`, `ends`, `seller`, `alike` (which of the listings alike to it in all of that the
-- row's is, 1 the first in the facts' order; a view that does not say means 1) and `entry`. A row whose `what` is
-- "listing" is on the list as every page marks it (BuyList.Marked): Add puts on an entry of that listing, its end,
-- seller and `alike`, so the row pressed is the one marked; Remove takes that one off (BuyList.Off), and no other
-- row of its alike changes. One whose `what` is "item" (it stands for its item) is on the list where any listing
-- of the item is, and Remove takes that one off; one whose `what` is "entry" is an entry of the list (the Market's
-- Buy List rows, `entry` its place): its button is the
-- list's at any trader, its own included, and whether or not its listing still stands anywhere, so whatever is on
-- the list can be taken off where the list is shown. Any other row has no such button.
--
-- The round. Three steps, registered by name so that the flow of the arrival at a trader lists them, the first
-- ahead of the step that puts the add-on's screen up, the other two after it (and before the scan):
--   "buylist: begin the round", "buylist: take the next", "buylist: await its end"
-- They ask one thing of the flow's context, context.opened (he opened the Market at the trader himself: a search of his
-- own holds the round back no more, and its searches go out over his), and keep their own under context.round. The first writes one thing for
-- the step that puts the screen up: context.show = { place, given, cursor, words }, the Market (place "market")
-- opened on the item the round offers first (given { item, kind }, the cursor word "held": the Market's view lands
-- its cursor on that item's row), words naming it for the log; nil where no round runs. The flow goes on to its
-- next step when the round is over, however it was over; it is ended, as "left", only where the trader was left.
-- The round runs once for each opening of a trader, wherever the arrival lists its steps: at a guild trader's stall
-- he walked up to, of a guild he is in or not (at a guild store opened from a banker the arrival does not run, so
-- nothing is looked for there by itself). Not at all while a scan or a flow "buy" or "findDeals" runs, or
-- once the player has searched here himself. It sends SEARCHES_MOST of the trader's item searches an opening at the
-- most (each a request the game spaces out, about 3 s apart on the console: export 114 read 55 pages in 170 s); a
-- listing found on the page in hand costs none, and where the last search of this round was of the same item and kind,
-- was read and showed all of it, one it did not show is gone without another (round.readOf, the hand-off's seek.read). The entries of the item last
-- looked for go first. What is left waits on the list for the next opening, and one alert says how many.
-- First, each entry of the list at this trader whose end has passed (BuyList.Over) is gone without a search:
-- taken off, told as a listing found gone is, its line saying its end passed. (Those at the other traders go as he puts
-- a listing on, told by their number: so the list holds what he marked and may still stand.) Then for each entry of the list at
-- this trader, newest first, alike entries each one purchase (the entry in hand is
-- found again by BuyList.Key after the list changed under it, and is the one its purchase takes off: BuyList.Hand).
-- On the trader's page it is sought by the seller's name it keeps; where the page shows all of the item and none of
-- it is that seller's, by the five values (item, kind, guild, stack, price) as 1.0.15 sought it, since the name the
-- page gives a seller is not proven the name a scan kept: so an entry is found gone only where nothing alike in the
-- five values (the hand-off's seek.alike). Where nothing alike stands either, the cheapest listing of its item, kind
-- and stack priced under it is asked about instead (seek.cheaper: a seller who took it down and put it up again for
-- less, export 160, console.log 128638-128773), and its purchase takes the entry off as its own would. One line an
-- entry says how it was found: by its seller's name, by the five values with the name kept and the names the page
-- gives, or not (B04). One
-- priced above the gold carried is passed over and
-- stays; else, with the add-on's screen up, the flow "buy" is started for it by name (byItself: its question
-- takes Buy only after the hold; its Back ends the round; the listing is looked for on the trader's own pages
-- first, the search goes out under the screen) and its end awaited. With no screen up (he closed it) the round is
-- over and nothing more is searched for.
--   "done" (bought)        off the list by the booking itself (capture/Purchases, whatever flow bought it); the next
--   "back" (his Back)      it stays, and the round is over: he is left on the Market, the scan follows
--   "refused"              the game's reason "already gone": the listing sent is gone, and no more is proven (it may
--                          be another alike to the entry's). The page in hand shows it still, so the round passes it
--                          over from here on (round.refused, the hand-off's seek.gone) and looks for the entry again:
--                          the next alike is asked about, or the search says it is gone. Any other reason: it stays;
--                          the next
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
-- what the list holds, and the seconds from its start (the store's opening) to its end. Another says what the wait before its
-- first question was made of (RoundTimes).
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
local Sellers = GM.Sellers
local Scan = GM.Scan
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local Alert = GM.Alert
local RoundTimes = GM.RoundTimes

local BuyRound = {}

BuyRound.FLOW = "buyListRound"
BuyRound.STEPS = { "buylist: begin the round", "buylist: take the next", "buylist: await its end" }
BuyRound.SEARCHES_MOST = 10   -- about half a minute of the trader's searches before the scan's first page

local BUY = "buy"
local MARKET, HELD = "market", "held"   -- the place the round's questions are asked beside, and its cursor word
local AWAIT_MS = 900000

local visited = nil     -- the guild whose trader had its round this opening

Signal.Declare("buy list round")
Signal.Declare("buy list set")      -- he put a listing on the Buy List or took one off, with the row's button

local function Words(name, stack, price)
  local each = Text.Gold(stack > 0 and price / stack or price)
  return tostring(name) .. " at " .. each .. (stack > 1 and (" (" .. Text.Whole(stack) .. ")") or "")
end

-- The row's view's get where the row holds a listing for the list, and its `what`. Nothing where the row has no
-- listing, or where a listing (not an entry of the list) stands at the trader open with the screen inside the
-- trader's own scene (the shell's host "trader", features/trader/Host; features share no module, so the name is
-- repeated here as in features/buy/Buy): there the button is Buy. So one of the two always stands on such a row.
local TRADER = "trader"

local function ForList(row, place)
  local view = row ~= nil and Views.Get(place.view) or nil
  local get = view and view.get
  local what = get and get(row, "what")
  if what ~= "listing" and what ~= "item" and what ~= "entry" then
    return nil
  end
  local guildId, total = get(row, "guild"), get(row, "total")
  if not guildId or not total or (what ~= "entry" and guildId == TradingHouse.Open() and place.host == TRADER) then
    return nil
  end
  return get, what
end

-- The seller's number in the facts of a row's seller (0: none).
local function SellerNumber(get, row)
  local seller = get(row, "seller")
  return seller and Sellers.Find(seller) or 0
end

-- The place on the list the row holds, nothing where it holds none: an entry its own; a row that stands for its
-- item, the listing it shows, else any of the item; a listing, as every page marks it (BuyList.Marked, by the row's `alike`: which of
-- the listings alike to it the row is, 1 where the view does not say).
local function OnList(get, row, what)
  if what == "entry" then
    return get(row, "entry")
  end
  return BuyList.Marked(get(row, "item"), get(row, "kind"), get(row, "guild"), get(row, "stack"), get(row, "total"),
    get(row, "ends"), SellerNumber(get, row), get(row, "alike")) or what == "item" and BuyList.OfItem(get(row, "item")) or nil
end

-- Tells him on the screen what was found gone since he was last told (SaidGone): before the next question, and as the
-- round is over, however it is over.
local function TellGone(round)
  if round.goneCount > 0 then
    Alert.Tell("buy B03", (round.goneCount == 1 and round.goneWords .. " is"
      or Text.Whole(round.goneCount) .. " of " .. round.goneWords .. " are") .. " no longer listed here: taken off your Buy List.")
    round.goneWords, round.goneCount = nil, 0
  end
end

-- One listing of the list gone here: off the list by the caller, said in the log; on the screen with those alike to it
-- found gone one after another, in one message (a batch of 23 sold is no 23 messages).
local function SaidGone(round, words, why)
  Log.Add("buy B03", "the Buy List: %s is gone here, %s", words, why)
  if round.goneWords ~= words then
    TellGone(round)
  end
  round.goneWords, round.goneCount = words, round.goneCount + 1
end

-- The entries whose end has passed (BuyList.Over), at this trader, or with no `guildId` at every one: gone without a
-- search, each taken off and said by gone(words). How many.
local function TakeOffEnded(guildId, gone)
  local now, n = Clock.Seconds(), 0
  for place = BuyList.Count(), 1, -1 do       -- (the oldest first: a place taken off moves none of those still to come)
    local _, _, guild, price, stack = BuyList.Read(place)
    if (guildId == nil or guild == guildId) and BuyList.Over(place, now) then
      local words = Words(BuyList.Name(place), stack, price)
      BuyList.Remove(place)
      n = n + 1
      gone(words)
    end
  end
  if n > 0 then
    Saved.Flush()
  end
  return n
end

-- As he puts a listing on: the ended at every trader, told on the screen by their number alone.
local function Tidy()
  local n = TakeOffEnded(nil, function(words)
    Log.Add("buy B03", "the Buy List: %s is taken off: its end passed", words)
  end)
  if n > 0 then
    Alert.Tell("buy B03", Text.Whole(n) .. (n == 1 and " listing on your Buy List has" or " listings on your Buy List have")
      .. " ended: taken off.")
  end
end

Actions.Declare({
  id = "buyList",
  button = "quinary",
  label = function(row, place)
    local get, what = ForList(row, place)
    return get and OnList(get, row, what) and "Remove from Buy List" or "Add to Buy List"
  end,
  shows = function(row, place)
    return ForList(row, place) ~= nil
  end,
  run = function(row, place)
    local get, what = ForList(row, place)
    if not get then
      return
    end
    local item, kind, guildId, stack, price = get(row, "item"), get(row, "kind"), get(row, "guild"), get(row, "stack"),
      get(row, "total")
    local held, let = OnList(get, row, what), 0
    if held and what == "listing" then
      let = BuyList.Off(item, kind, guildId, stack, price, get(row, "ends"), SellerNumber(get, row), get(row, "alike"))
    elseif held then
      BuyList.Remove(held)
    elseif not BuyList.Add(item, kind, Items.Name(item), guildId, get(row, "guildName"), price, stack, Clock.Seconds(),
        get(row, "ends"), get(row, "seller"), get(row, "alike")) then
      Log.Add("buy B03", "the Buy List: %s was not put on: the list cannot keep it", Words(Items.Name(item), stack, price))
      return
    else
      Tidy()
    end
    Saved.Flush()
    Signal.Emit("buy list set")
    Log.Add("buy B03", "the Buy List: %s %s; it holds %s%s", held and "took off" or "put on", Words(Items.Name(item), stack, price),
      Text.Whole(BuyList.Count()), let > 0 and ("; " .. Text.Whole(let) .. " more of it than stand there let go") or "")
    Actions.Refresh()
  end,
})

-- Why no round runs at the trader open now; nothing where one may.
local function Barred(guildId, opened)
  if not guildId then
    return "no trader is open"
  elseif visited == guildId then
    return "this opening had its round"
  elseif not opened and TradingHouse.Searched() > 0 then
    return "he has searched here himself"
  elseif Flow.Running(Scan.FLOW) or Flow.Running(BUY) or Flow.Running("findDeals") then
    return "the trader's pages are in use"
  end
  return nil
end

-- Tells him of the entries here he has not the gold for, each listing's words once a round (round.poor), up to a place:
-- those the round comes past on its way to the next, or all once there is none. He came for a question that does not come
-- (James, 2026-12-12: "The second thing did not pop up").
local function TellPoor(round, upTo, gold)
  local place = BuyList.AtTrader(round.guildId, 1)
  while place and place < upTo do
    local _, _, _, price, stack = BuyList.Read(place)
    local words = Words(BuyList.Name(place), stack, price)
    if price > gold and not round.past[BuyList.Key(place)] and not round.poor[words] then
      round.poor[words] = true
      Log.Add("buy B03", "the Buy List: not enough gold for %s (he carries %s): passed over, it stays", words, Text.Gold(gold))
      Alert.Tell(nil, "Not enough gold for " .. words .. " on your Buy List.")
    end
    place = BuyList.AtTrader(round.guildId, place + 1)
  end
end

-- The place on the list of the next listing at this trader the round is not past (round.past, by the entry's key: a place
-- names another entry as soon as he takes one off or puts one on) that the gold carried covers, and how many of those
-- there are. The item last looked for goes first (round.item, round.kind), whatever order he put them on in: its page is in hand, so
-- 23 of each of two items are two searches.
local function Next(round)
  local gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
  local first, same, n = nil, nil, 0
  local place = BuyList.AtTrader(round.guildId, 1)
  while place do
    local item, kind, _, price = BuyList.Read(place)
    if price <= gold and not round.past[BuyList.Key(place)] then
      first, n = first or place, n + 1
      same = same or item == round.item and kind == round.kind and place or nil
    end
    place = BuyList.AtTrader(round.guildId, place + 1)
  end
  local pick = same or first
  TellPoor(round, pick or BuyList.Count() + 1, gold)
  return pick, n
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
  local barred = Barred(guildId, context.opened)
  if barred then
    Log.Add("buy B03", "the Buy List's round does not run: %s; %s of the list here", barred, Text.Whole(Here(guildId)))
    return Flow.NEXT
  end
  visited = guildId
  local round = { guildId = guildId, here = Here(guildId), offered = 0, searches = 0, read = 0, asked = 0, bought = 0,
    gone = 0, began = Clock.Ms(), past = {}, poor = {}, refused = {}, goneWords = nil, goneCount = 0, item = nil, kind = nil, readOf = nil, rest = false }
  context.round = round
  RoundTimes.Begin()
  Flow.Took(flow, RoundTimes.Over)
  Flow.Took(flow, TellGone, round)
  round.gone = TakeOffEnded(guildId, function(words)
    SaidGone(round, words, "its end passed")
  end)
  local first = Next(round)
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
  BuyList.Hand(nil)
  TellGone(round)
  Log.Add("buy B03", "the Buy List's round is over (%s): %s of the list here, %s looked for with %s search(es) (%s page(s) of "
    .. "them came and were read), %s asked, %s bought, %s gone; the list holds %s; %.1f s from its start", why,
    Text.Whole(round.here), Text.Whole(round.offered), Text.Whole(round.searches), Text.Whole(round.read),
    Text.Whole(round.asked), Text.Whole(round.bought), Text.Whole(round.gone),
    Text.Whole(BuyList.Count()), (Clock.Ms() - round.began) / 1000)
  return Flow.To(BuyRound.STEPS[3])
end

-- Acts on the end of the purchase's flow for the listing in hand: the step to go on with.
local function Ended(context, reason, bought)
  local round = context.round
  BuyList.Hand(nil)
  local place = BuyList.Seek(round.key)
  local gone = reason == "not found" and bought.verdict == "gone"
  round.searches = round.searches + (bought.searched and 1 or 0)
  round.read = round.read + (bought.read and 1 or 0)
  round.asked = round.asked + (bought.offered or 0)
  if bought.read then
    local search, _, plain, _, more = TradingHouse.Search()
    round.readOf = search == bought.came and plain and not more and search or nil
  end
  if reason == "left" or TradingHouse.Open() ~= round.guildId then
    return Flow.End("left")
  elseif reason == "refused" and bought.why == "already gone" then
    round.refused[bought.listing.id] = true
  elseif reason == "done" or gone then
    -- (Bought: the booking took one of it off the list, capture/Purchases; where that was another alike entry, the
    -- one in hand is offered again. Gone: taken off here, where he has not taken it off himself meanwhile.)
    round.bought = round.bought + (gone and 0 or 1)
    round.rest = gone and not bought.searched
    if gone and place then
      BuyList.Remove(place)
      Saved.Flush()
      round.gone = round.gone + 1
      SaidGone(round, Words(round.name, round.stack, round.price), Text.Whole(bought.others or 0) .. " other listing(s) of it")
    end
  elseif reason == "back" then
    return Over(context, "his Back on the question")
  elseif reason == "refused"
      or (reason == "not found" and (bought.verdict == "ranged" or bought.verdict == "not on this page")) then
    round.past[round.key] = true
  else
    return Over(context, reason .. (bought.verdict and (", " .. bought.verdict) or ""))
  end
  return Flow.To(BuyRound.STEPS[2])
end

-- The round's purchase ended with the round, where it is still under way.
local function EndPurchase(bought)
  BuyList.Hand(nil)
  if not bought.ended then
    Flow.Cancel(bought, "cancelled")
  end
end

Flow.Step(BuyRound.STEPS[2], function(flow, context, signal)
  local round = context.round
  if not round then
    return Flow.NEXT
  elseif TradingHouse.Open() ~= round.guildId then
    context.round = nil
    return Flow.End("left")
  end
  if round.rest and signal == nil then
    round.rest = false
    return Flow.Wait(1)       -- (found gone off the page in hand, with no wait: each of a long batch has a frame of its own)
  end
  local place, left = Next(round)
  if not place then
    return Over(context, "no more of the list here")
  elseif not Shell.Place() then
    return Over(context, "the add-on's screen is not up to ask beside")
  end
  local item, kind, _, price, stack = BuyList.Read(place)
  if item ~= round.item or kind ~= round.kind then
    round.readOf = nil         -- (the game's search of an item is of its link's quality too: it says nothing of another kind)
  end
  if round.searches >= BuyRound.SEARCHES_MOST and not round.readOf then
    Alert.Tell("buy B03", Text.Whole(left) .. " more on your Buy List here " .. (left == 1 and "was" or "were")
      .. " not looked for yet: talk to the trader again.")
    return Over(context, "the most searches an opening; the rest wait for the next")
  end
  round.stack, round.price, round.name = stack, price, BuyList.Name(place)
  round.key, round.seller = BuyList.Key(place), BuyList.Seller(place)
  round.offered, round.item, round.kind = round.offered + 1, item, kind
  if round.goneWords ~= Words(round.name, stack, price) then
    TellGone(round)
  end
  round.buying = { seek = { item = item, kind = kind, guildId = round.guildId, stack = stack, price = price,
    seller = round.seller, ends = BuyList.Ends(place), alike = true, cheaper = true, gone = round.refused,
    read = round.readOf }, byItself = true, quietMiss = true }
  BuyList.Hand(round.key)
  round.buying.over = context.opened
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
  BuyList.Hand(nil)
  local flow = Flow.Running(BuyRound.FLOW)
  if flow then
    Flow.Cancel(flow, "left")
  end
end)

GM.BuyRound = BuyRound
