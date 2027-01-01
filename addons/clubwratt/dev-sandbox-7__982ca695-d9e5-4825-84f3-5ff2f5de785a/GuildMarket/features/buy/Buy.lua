-- Buy: buying the listing of a row at the trader that is open, through the add-on's own question box. One flow,
-- "buy", is the only list of steps that holds capture's step "purchase: send", and that step stands right after
-- the box: the game's buy call is reached only from the Buy of a box that shows the listing sent.
--
-- The question is the add-on's own (ui/Confirm.lua): the side panel at the left of the screen on show, the row in
-- sight beside it. It is asked only with the add-on's screen up: with none (he closed it while the trader was
-- searched) nothing is asked and the flow ends "no box": at once as he backs out of it, where he pressed Buy and no
-- question had come, so his own filters are on the Browse tab again as he comes to it.
--
-- The action "buy" (the quinary button) on a row. A row is read only through its view's get(row, name), by the
-- names every view answers: `what`, `item`, `kind`, `trader`, `guild`, `stack`, `total`, `seller`. A row can be
-- bought where `what` is "listing" or "item" and it answers a guild and a total; an entry of the Buy List (`what`
-- "entry") is never bought: its button is the Buy List's, which takes it off. After a purchase from a row
-- whose `what` is "item" (it stands for its item, not for one listing) the item's next listing at this trader is
-- offered; a row of one listing is bought alone.
-- Its label by the row: "Buy" where the listing stands at the trader that is open and the screen is up inside the
-- trader's scene; "Buy: Awaiting Last Answer" there while a purchase sent has had no answer, its flow's own or one
-- ended before it (a press then only says so); a press while the flow runs otherwise (its listing still looked for,
-- the Buy List's round included) starts nothing, and he is told what is under way; anywhere else the label, the showing and the press of the action "buyList" (the Buy List's
-- feature), where one is declared. Not shown on a row with no listing, nor while a flow "findDeals" runs.
--
-- The flow "buy". Another feature starts it by name:
--   Flow.Start("buy", { seek = { item, kind, guildId, stack, price, ends, seller }, byItself = true, quietMiss = true })
--     seek        the listing wanted: the trader's guild, the price of the whole stack, its end (seconds) or nil, the
--                 seller's name or nil; found again as features/handoff says
--     byItself    the box is raised by the add-on, not at a press of his: its Buy works HOLD_MS after it is up
--                 (seek.read, the search its starter had read: where that page shows the listing gone, none is sent)
--     quietMiss   the starter words a listing not found itself (context.verdict says why, as Handoff gives it)
--     over        the search of the item goes out over a search of the player's own in hand, which else stands: set by
--                 his press of Buy on a row (that listing is what he wants searched, whatever he searched before; his
--                 Browse filters come back as the flow ends) and by the round of a Market he opened himself; not by
--                 what the add-on begins unasked
-- Its steps: capture's "search: keep the Browse filters" (his name, category and price range come back as the
-- flow ends), "buy: hold the scan" (Flow.Hold of the scan, released however the flow ends), "handoff: look on the
-- page", "buy: at hand" (the listing is on the page the results hold: to the box; else, where a scan of this
-- trader is under way (held) and its read was shown the listing (Scan.Shown), to the box with that listing,
-- bought by its id: nothing is searched and the scan reads on, its read whole if it reaches the end; else, where
-- the search in hand is the player's own and not `over`, nothing is searched: verdict "his search"), "handoff: wait for the trader", "handoff:
-- search", "handoff: look on the page", "buy: price it" (what the listing is worth, for the question; an item too heavy to
-- price in one frame is made by a job's steps, and the question waits for it), "buy: confirm" (the question, in BuyQuestion's words: the listing found
-- on the page, its price, the Fair Price and what it leaves resold there (engine/Figures), his gold after; Buy goes
-- on, Back ends),
-- "purchase: send", "buy: sent", "purchase: await the booking", "buy: show it bought" (told from capture's
-- booking alone; from a row that stands for its item, the next cheapest for one at this trader is then looked
-- for and offered by itself, where its price for one is at or under the one just paid). The steps "handoff: ..." are the hand-off feature's and
-- "purchase: ..." capture's, borrowed by name: without the hand-off's folder this list loses those three names.
--
-- It ends once, as one of: "done" (bought), "back" (the box's Back), "not found" (context.verdict: the listing
-- is not on the trader's page, or the trader could not be searched), "refused" (the game refused the purchase),
-- "no answer" (none in Purchases.ANSWER_MS), "not sent" (the trader stayed busy, or the game took no pending
-- purchase), "left" (the trader was left), "dropped" (the scene went from under the box), "no press" (the box
-- stood BOX_MS), "no box" (no screen of the add-on's up to ask beside), "failed". Each end is one line under
-- "buy" and, where his purchase did not happen or he must check something, one message (a purchase made says so
-- by the box closing and the row going: the log's "buy: bought:" line, no message). A box still up when the flow
-- ends is closed.
-- A purchase sent whose flow ended before the game answered (no answer, the trader left) is owed its answer:
-- when capture books it, or the game refuses it, that is told then, whatever ended the flow. No other purchase is
-- sent while the game itself still awaits that answer (Dealings.Awaited: the game's own state, so a purchase the
-- game no longer waits for holds nothing back).
--
-- Where the flow's own search stopped a scan under way, the flow "buy: scan again" takes the scan up once the
-- purchase has ended (Scan.Start, tried for AGAIN_MS); where it could not, the trader's button reads Resume Scan.
-- A purchase by the id the scan's read showed that the game refuses (but for want of gold) is looked for once more
-- today's way: a new flow "buy" with context.searchOnly (the trader's search of the item, then its box). The flow's
-- end line says which way it bought: "; by its id off the scan's read, page N in hand, nothing searched", and, where
-- refused, ": refused (<why>), so the item's search looks for it"; where the listing sought was gone and a cheaper
-- one of it was asked about instead (the hand-off's seek.cheaper), "; gone, a cheaper one asked instead: <it>". Where
-- a purchase was sent, the line ends with
-- what the trader said from the confirm on (Dealings.Trace).
--
--   Buy.FLOW, Buy.BOX     "buy", and the question's name
--   Buy.HOLD_MS           1000; half of it where the question waited for the trader's search or a heavy item's figures
--   Buy.Late()            true while the game awaits the answer of a purchase whose flow has ended
--   "buy question up"     the signal as the question is put up, for the trail
--   "buy priced"          the signal the flow waits for while the item is priced
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Dealings = GM.Dealings
local Work = GM.Work
local Items = GM.Items
local Listings = GM.Listings
local Traders = GM.Traders
local Sellers = GM.Sellers
local Reads = GM.Reads
local Scan = GM.Scan
local Purchases = GM.Purchases
local Figures = GM.Figures
local Readings = GM.Readings
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local Input = GM.Input
local Panel = GM.Panel
local Confirm = GM.Confirm
local ItemInfo = GM.ItemInfo
local Questions = GM.Questions
local BuyQuestion = GM.BuyQuestion
local Alert = GM.Alert

local Buy = {}

Buy.FLOW = "buy"
Buy.BOX = "buy"
Buy.HOLD_MS = 1000
local LATE_HOLD_MS = 500      -- a question that waited for a search or for its item's figures comes apart from his press: one meant for the row buys nothing

local AGAIN = "buy: scan again"
local BOX_MS = 300000
local LOCK_WAIT_MS, LOCK_WAITS = 100, 50     -- a box waits this long, this many times, for a strip the game set aside
local PRICE_MS = 5000          -- a question waits this long for its item's figures, some 0.3 s of steps, then makes them whole
local AGAIN_WAIT_MS = 250
local AGAIN_MS = 10000

local boxUp = false     -- the flow's box is up
local late = nil        -- the purchase sent whose flow ended unanswered: { id, words, bought, before (how many he bought before it) }, for the answer's telling

Signal.Declare("buy question up")
local PRICED = "buy priced"
Signal.Declare(PRICED)

function Buy.Late()
  return late ~= nil and Dealings.Awaited()
end

-- "Rosin at 450 (200) from @Seller"
local function Words(name, stack, price, seller)
  local each = Text.Gold(stack > 0 and price / stack or price)
  return tostring(name) .. " at " .. each .. (stack > 1 and (" (" .. Text.Whole(stack) .. ")") or "")
    .. (seller and (" from " .. tostring(seller)) or "")
end

local function SeekWords(seek)
  return Words(Items.Name(seek.item), seek.stack, seek.price, seek.seller)
end

local function ListingWords(listing)
  return Words(listing.name, listing.stack, listing.price, listing.seller)
end

local function SellerName(trader, place)
  if place and place > 0 and place <= Sellers.Open(trader) then
    return Sellers.Name(Sellers.At(place))
  end
  return nil
end

-- Of an item's standing listings at a trader: how many, and the cheapest for one.
local function Cheapest(item, trader, now)
  local count, best, bestEach = 0, 0, nil
  for i = 1, Listings.Open(item) do
    local _, at, stack, price, ends = Listings.Read(i)
    if at == trader and Listings.Stands(ends, now) then
      count = count + 1
      if not bestEach or price / stack < bestEach then
        best, bestEach = i, price / stack
      end
    end
  end
  if count == 0 then
    return 0
  end
  local kind, _, stack, price, ends, seller = Listings.Read(best)
  return count, kind, stack, price, ends, seller
end

-- The view's get for a row that is a listing or stands for one; nothing for any other row.
local function Getter(row, place)
  local view = row ~= nil and Views.Get(place.view) or nil
  local get = view and view.get
  local what = get and get(row, "what")
  if (what == "listing" or what == "item") and get(row, "guild") and get(row, "total") then
    return get
  end
  return nil
end

-- Whether the row's listing can be bought where the player stands: the screen up inside the trader's own scene (the
-- shell's host "trader", features/trader/Host), where the trader's pages stand that the purchase finds its listing
-- on; inside another scene of the visit (Create Listing's) the Buy List's button stands instead.
local TRADER = "trader"

local function Here(row, place)
  local get = Getter(row, place)
  local open = TradingHouse.Open()
  return get ~= nil and open ~= nil and place.host == TRADER and get(row, "guild") == open and not Flow.Running("findDeals")
end

-- A purchase sent and not yet answered: the flow's own under way, or one whose flow ended before the answer.
local function Awaiting()
  local flow = Flow.Running(Buy.FLOW)
  return Buy.Late() or (flow ~= nil and type(flow.context) == "table" and flow.context.sent ~= nil)
end

-- A press while the purchase's flow runs starts nothing (Flow.Start refuses): he is told what it is doing.
local function Refused()
  local flow = Flow.Running(Buy.FLOW)
  local context = flow and type(flow.context) == "table" and flow.context or {}
  local words = context.seek and SeekWords(context.seek) or "a listing"
  Log.Add("buy B02", "a press of Buy was refused: the purchase's flow%s of %s runs", context.byItself and " the add-on began"
    or "", words)
  Alert.Tell("buy B02", "Nothing was bought yet: a purchase of " .. words .. " is under way. Try again once it is done.")
end

local function Pressed(row, place)
  if Awaiting() then
    Alert.Tell("buy B02", "Nothing was bought: the last purchase's answer has not come yet.")
    return
  end
  local get = Getter(row, place)
  local seek = { item = get(row, "item"), kind = get(row, "kind"), guildId = get(row, "guild"), stack = get(row, "stack"),
    price = get(row, "total"), seller = get(row, "seller"), ends = get(row, "ends"),
    cheapest = get(row, "cheapest") }     -- (a row found by a search the cheapest first is looked for by one: ShortView's)
  local trader = get(row, "trader")
  local run = get(row, "what") == "item" and trader ~= nil and not Flow.Running(Scan.FLOW)
    and Cheapest(seek.item, trader, Clock.Seconds()) > 1
  if not Flow.Start(Buy.FLOW, { seek = seek, run = run, over = true }) then
    Refused()
  end
end

Actions.Declare({
  id = "buy",
  button = "quinary",
  label = function(row, place)
    if row == nil or Here(row, place) then
      return Awaiting() and "Buy: Awaiting Last Answer" or "Buy"
    end
    local list = Actions.Get("buyList")
    return list and list.label(row, place) or "Buy"
  end,
  shows = function(row, place)
    if Here(row, place) then
      return true
    end
    local list = Actions.Get("buyList")
    return list ~= nil and list.shows(row, place) == true
  end,
  run = function(row, place)
    if Here(row, place) then
      return Pressed(row, place)
    end
    local list = Actions.Get("buyList")
    if list then
      list.run(row, place)
    end
  end,
})

Flow.Step("buy: hold the scan", function(flow, context)
  Flow.Hold(Scan.FLOW)
  Flow.Took(flow, Flow.Release, Scan.FLOW)
  context.missed, context.bought, context.offered = "buy: confirm", 0, 0
  return Flow.NEXT
end)

Flow.Step("buy: at hand", function(flow, context)
  if context.listing then
    return Flow.To("buy: price it")
  end
  -- (A scan of this trader under way, held, was shown the listing: bought by its id, nothing searched.)
  context.offPage = not context.searchOnly and Scan.Shown(context.seek) or nil
  if context.offPage then
    context.listing, context.verdict = context.offPage, nil
    return Flow.To("buy: price it")
  elseif context.verdict == "gone" and context.seek.read then
    return Flow.To("buy: confirm")          -- (the page in hand was read for its starter and shows all of the item)
  end
  local _, kind = TradingHouse.Search()
  if kind == TradingHouse.OTHER and TradingHouse.Searched() > 0 and not context.over then
    context.verdict = "his search"
    return Flow.To("buy: confirm")
  end
  context.verdict = nil
  return Flow.NEXT
end)

-- What the listing is worth: the Fair Price for one (0 not known), and what the listing leaves resold at it (the
-- engine's own margin and percent of the listing where the facts hold it), and the quality of its kind. `now`: the clock
-- the item was made at, where a job made it.
local function Worth(seek, listing, now)
  Figures.Of(seek.item, now or Clock.Seconds())
  local trader = Traders.Number(seek.guildId)
  local i = trader and Figures.Find(seek.kind, trader, listing.stack, listing.price)
  local price, margin, percent = 0, nil, nil
  local level, quality = Figures.Kind(seek.kind)
  if i then
    margin, percent = select(8, Figures.Listing(i))
    price = select(14, Figures.Listing(i))
  else
    price = level and Figures.Level(level, quality) or 0
  end
  return { fair = price or 0, margin = margin, percent = percent, quality = quality }
end

-- The item of a question under way, made in steps; ended however it ends, the flow goes on.
local pricing = { name = "the price of a purchase he is asked about", rank = Work.SCREEN, item = 0, now = 0 }

function pricing.step(job, deadline)
  job.midway = Figures.Of(job.item, job.now, deadline) == nil
  return not job.midway
end

function pricing.done(_, reason)
  if reason ~= "cancelled" then
    Signal.Emit(PRICED)
  end
end

-- (The flow goes on in the job's own step, so the item just made is read before another can be.)
Flow.Step("buy: price it", function(flow, context, signal)
  local seek = context.seek
  if context.listing and signal == nil and Readings.Long(seek.item) and not Work.Rests(Work.SCREEN) then
    pricing.item, pricing.now = seek.item, Clock.Seconds()
    Work.Await(Work.Add(pricing))
    Flow.Took(flow, Work.Cancel, pricing)
    return Flow.Wait(PRICE_MS, PRICED)
  end
  Work.Cancel(pricing)          -- (the wait ran out: the item is made here, and the next listing's making begins anew)
  context.waited = signal ~= nil or context.searched == true     -- (it comes seconds after his press, or a fifth of one)
  context.worth = context.listing and Worth(seek, context.listing, signal == PRICED and pricing.now or nil)
  return Flow.NEXT
end)

-- The question's facts (BuyQuestion), the listing's name worded the one way an item's name is (Items.Name; the
-- game's own wording where the item has none yet): a page's listing carries the game's raw name ("dreugh wax^n").
local function Question(seek, listing, worth, guildName)
  listing.name = Items.Name(seek.item) or ItemInfo.Title(listing.name)
  return { name = listing.name, quality = listing.quality or worth.quality, icon = Questions.Icon(seek.item, seek.kind),
    stack = listing.stack, price = listing.price, fair = worth.fair, margin = worth.margin, percent = worth.percent,
    seller = listing.seller, guild = guildName, gold = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) }
end

-- Where the cursor of the screen beside the question stands: on the row of the item asked about, or not.
local function CursorWords(seek)
  local place, row = Shell.Place(), Shell.Row()
  local view = place and Views.Get(place.view)
  local on = row ~= nil and view and view.get and view.get(row, "item") == seek.item
  return on and "the cursor on its row" or "the cursor not on its row"
end

local function CloseBox()
  if boxUp then
    Panel.Close("dropped")
  end
end

Flow.Step("buy: confirm", function(flow, context, signal, name, result)
  local open, guildName = TradingHouse.Open()
  if open ~= context.seek.guildId then
    return Flow.End("left")
  elseif signal == nil or (signal == Flow.TIMEOUT and context.lockWaits) then
    if not context.listing then
      return Flow.End("not found")
    elseif not Shell.Place() then
      return Flow.End("no box")
    end
    -- The trader's screen sets the strip aside from a request to its answer and takes its own layer off as the
    -- answer comes: a box put up meanwhile would lose its buttons to that. The box waits for the strip. (Under
    -- the add-on's screen the trader's lock is undone as it is made, features/trader/Stock.lua's AfterLock; the
    -- wait stands for whatever else may hold the strip.)
    if Input.Layers() > 0 and not Panel.Up() and (context.lockWaits or 0) < LOCK_WAITS then
      context.lockWaits = (context.lockWaits or 0) + 1
      return Flow.Wait(LOCK_WAIT_MS)
    end
    context.lockWaits = nil
    context.offered = context.offered + 1
    context.question = Question(context.seek, context.listing, context.worth, guildName)
    if not Confirm.Ask({ name = Buy.BOX, title = BuyQuestion.TITLE, text = BuyQuestion.Text(context.question),
        yes = BuyQuestion.YES, no = BuyQuestion.NO,
        holdMs = context.byItself and Buy.HOLD_MS or context.waited and LATE_HOLD_MS or nil }) then
      context.behind = (Panel.Up() or Input.Layers() > 0) and true or nil
      return Flow.End("no box")
    end
    boxUp = true
    Flow.Took(flow, CloseBox)
    Signal.Emit("buy question up")
    Log.Add("buy B02", "the question is up%s beside the place %s, %s: %s", context.byItself and " by itself" or "",
      Shell.Place().name, CursorWords(context.seek), ListingWords(context.listing))
    return Flow.Wait(BOX_MS, Confirm.ANSWERED)
  elseif signal == Flow.TIMEOUT then
    return Flow.End("no press")
  elseif signal ~= Confirm.ANSWERED or name ~= Buy.BOX then
    return Flow.Wait(BOX_MS, Confirm.ANSWERED)
  elseif result == "yes" then
    return Flow.NEXT
  end
  return Flow.End(result == "no" and "back" or "dropped")
end)

-- (The game keeps one purchase awaiting its answer, the latest: an answer owed from before is this one's now.)
Flow.Step("buy: sent", function(flow, context)
  context.sent, context.asked, context.told = context.listing, true, BuyQuestion.Bought(context.question)
  late = nil
  Actions.Refresh()
  return Flow.NEXT
end)

Flow.Step("buy: show it bought", function(flow, context)
  if not context.booked then
    error("the step after the booking was reached with nothing booked")
  end
  context.booked, context.sendWaited, context.sent = nil, nil, nil
  context.bought = context.bought + 1
  Actions.Refresh()
  Log.Add("buy B02", "bought: %s", BuyQuestion.Bought(context.question))   -- (the box closing and the row going say it)
  local seek = context.seek
  local trader = Traders.Number(seek.guildId)
  if context.run and trader then
    local count, kind, stack, price, ends, seller = Cheapest(seek.item, trader, Clock.Seconds())
    if count > 0 and price * context.listing.stack <= context.listing.price * stack then
      seek.kind, seek.stack, seek.price, seek.ends, seek.seller = kind, stack, price, ends, SellerName(trader, seller)
      context.listing, context.verdict, context.byItself, context.over = nil, nil, true, nil
      return Flow.To("handoff: look on the page")
    end
  end
  return Flow.NEXT
end)

Flow.Define(Buy.FLOW, { "search: keep the Browse filters", "buy: hold the scan", "handoff: look on the page", "buy: at hand", "handoff: wait for the trader",
  "handoff: search", "handoff: look on the page", "buy: price it", "buy: confirm", "purchase: send", "buy: sent",
  "purchase: await the booking", "buy: show it bought" })

Flow.Step(AGAIN, function(flow, context, signal)
  if TradingHouse.Open() ~= context.guildId then
    return Flow.End("left")
  elseif Flow.Running(Scan.FLOW) then
    return Flow.NEXT
  end
  if not Reads.Open() and TradingHouse.Free() then
    local started, why = Scan.Start(true)
    if started or why == "running" then
      return Flow.NEXT
    elseif why ~= "a read is open" then
      return Flow.End("not taken up")     -- (the trader's button reads Resume Scan: no message)
    end
  end
  context.giveUpAt = context.giveUpAt or Clock.Ms() + AGAIN_MS
  if Clock.Ms() >= context.giveUpAt then
    return Flow.End("busy")
  end
  return Flow.Wait(AGAIN_WAIT_MS)
end)

Flow.Define(AGAIN, { AGAIN }, { whileRunning = "replace" })

local MISSED = "Nothing was bought: the trader cannot be searched now."
-- A refused purchase in words, by the game's reason (capture's "purchase refused").
local REFUSED = {
  ["already gone"] = "Nothing was bought: the listing is no longer there (bought or taken down).",
  ["not enough gold"] = "Nothing was bought: not enough gold.",
}
local REFUSED_OTHER = "Nothing was bought: the trader refused it."

-- What he is told as the flow ends, by its reason; nothing for an end that needs no word.
local function EndText(reason, context)
  if context.again then
    return nil              -- (a purchase off the scan's read refused: looked for again by the item's search, below)
  elseif reason == "not found" and (context.bought or 0) > 0 then
    return nil              -- (the next of the item, offered by itself after one was bought, is gone: he asked for none)
  elseif reason == "refused" then
    if context.quietMiss and context.why == "already gone" then
      return nil
    end
    return REFUSED[context.why] or REFUSED_OTHER
  elseif reason == "no answer" then
    return "No word from the trader in " .. Text.Whole(Purchases.ANSWER_MS / 1000)
      .. " seconds. Check your inventory and mail before buying it again."
  elseif reason == "not sent" then
    if Dealings.Awaited() then
      return "Nothing was bought: the last purchase's answer has not come yet."
    elseif (context.sendWaited or 0) > Purchases.SEND_WAIT_MS then
      return "Nothing was bought: the trader stayed busy with a search."
    end
    return "Nothing was bought: the game would not take the purchase from the add-on."
  elseif reason == "no box" and context.behind then
    return "Nothing was bought: the question could not come while another panel or list was open."
  elseif reason == "not found" and not context.quietMiss then
    local verdict = context.verdict
    if verdict == "his search" or verdict == "gone" or verdict == "ranged" or verdict == "not on this page" then
      return "Nothing was bought: " .. SeekWords(context.seek) .. " is not on the trader's page."
    end
    return MISSED
  end
  return nil
end

-- (After one was bought it is not "nothing".)
local function After(bought, words)
  return words and (bought or 0) > 0 and (string.gsub(words, "^Nothing was bought", "No other was bought")) or words
end

local function EndWords(reason, context)
  return After(context.bought, EndText(reason, context))
end

Signal.On("flow ended", function(name, reason, context)
  if name ~= Buy.FLOW then
    return
  end
  local seek = type(context) == "table" and context.seek or nil
  if not seek then
    return
  end
  -- A purchase by the id the scan's read showed, refused but for want of gold: where the game would not take it
  -- off a page not in hand (never seen on his console: console.log 20992 says it does), today's way follows: the
  -- trader's search of the item, and its box.
  context.again = reason == "refused" and context.offPage ~= nil and context.why ~= Dealings.NO_GOLD
    and TradingHouse.Open() == seek.guildId and not context.searchOnly or nil
  local words = EndWords(reason, context)
  if context.sent and reason ~= "refused" then
    late = { id = context.sent.id, words = ListingWords(context.sent), bought = context.told, before = context.bought }
  end
  if context.again then
    context.untold = EndWords(reason, { why = context.why })      -- (told by the search that follows, or at its end)
  elseif not words and context.untold and not context.asked and (context.offered or 0) == 0 then
    words = context.untold            -- (it ended with no question: he pressed Buy and saw nothing of it since)
  end
  if words then
    Alert.Tell("buy B02", words)
  end
  Log.Add("buy B02", "the purchase's flow ended as \"%s\"%s: %s bought, %s%s%s%s", reason,
    context.verdict and (" (" .. context.verdict .. ")") or "", Text.Whole(context.bought or 0), SeekWords(seek),
    context.offPage and ("; by its id off the scan's read, page " .. Text.Whole((select(4, TradingHouse.Search())) + 1)
      .. " in hand, nothing searched" .. (context.again and ": refused (" .. tostring(context.why)
      .. "), so the item's search looks for it" or "")) or "", context.by == "cheaper" and context.listing
      and ("; gone, a cheaper one asked instead: " .. ListingWords(context.listing)) or "",
    context.asked and "; " .. Dealings.Trace() or "")
  if context.again then
    Flow.Start(Buy.FLOW, { seek = seek, run = context.run, over = context.over, searchOnly = true, byItself = true,
      untold = context.untold })
  elseif context.scanStopped and reason ~= "left" and TradingHouse.Open() == seek.guildId then
    Flow.Start(AGAIN, { guildId = seek.guildId })
  end
  Actions.Refresh()
end)

Signal.On(Confirm.ANSWERED, function(name)
  if name == Buy.BOX then
    boxUp = false
  end
end)

-- An answer that comes after its flow gave up: capture books it, and it is told here as what it is.
Signal.On("purchase booked", function(_, _, _, _, _, _, id)
  if late and late.id == id then
    Alert.Tell("buy B02", late.bought)
    late = nil
    Actions.Refresh()
  end
end)

Signal.On("purchase refused", function(_, id, why)
  if late and late.id == id then
    Alert.Tell("buy B02", After(late.before, REFUSED[why] or REFUSED_OTHER))
    late = nil
    Actions.Refresh()
  end
end)

Signal.On("purchase given up", function()
  Actions.Refresh()
end)

-- (No scan is taken up after it: Back on the Market stops one.)
Signal.On("screen hiding", function()
  local flow = Flow.Running(Buy.FLOW)
  if flow and not flow.context.byItself and (flow.context.offered or 0) == 0 then
    flow.context.scanStopped = nil
    Flow.Cancel(flow, "no box")
  end
end)

Signal.On("trader left", function()
  local flow = Flow.Running(Buy.FLOW)
  if flow then
    Flow.Cancel(flow, "left")
  end
  Actions.Refresh()
end)

GM.Buy = Buy
