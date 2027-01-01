-- Arrival: what the add-on does by itself as the player talks to a guild trader, with the setting "Scan on arrival"
-- on: the Market up inside the trader's own scene, the Buy List's questions beside it, then the scan. With it off,
-- nothing: the trader's own screen stays as the game shows it (James, 2026-12-31: "I want the guild market, when the
-- auto scan is disabled, to not open the market when you interact with the trader"), and the Buy List's questions
-- come as he opens the Market there himself (Arrival.Opened, below). Its two steps that put the Market up and start the
-- scan are the one way a scan begins at a trader: Scan Trader's flow (TraderScan) lists them too, with
-- context.asked, so a scan he asks for by hand is watched from the Market as one begun by itself is. Where he opened the store decides it, by capture's
-- one rule (Scan's, as each trader opens): at a guild trader's stall he walked up to (of a guild he is in or not) the flow "arrival"
-- runs; at a guild store opened from a banker nothing begins by itself (no Market, no Buy List round, no search, no
-- scan), and a scan begins when he presses Scan Trader on his own search's results (TraderScan).
-- The flow (not while Scan.ByItself is off):
--
--   "arrival: begin"             looks whether to go on at all (below): with the setting off it ends here, before
--                                anything of the trader's is asked or touched
--   "shortlist: begin"           the Short List's feature's own step, listed by name: whether a thing of it is to be
--                                searched here (features/shortlist/Round)
--   "buylist: begin the round"   the Buy List's feature's own step, listed by name: whether its round runs here,
--                                and where it does, what the screen is to be put up on (context.show)
--   "trader: put the market up"  inside the trader's scene: the place context.show names, on its row (Shell.Open(show.place, show.given, { host,
--                                cursor = show.cursor })); with none, Shell.Home("trader"): the tab he left
--   "shortlist: search"          the Short List's other step: its page over the Market, and its searches, before the
--                                Buy List's questions and the scan; Back from the page ends it and these follow
--   "buylist: take the next", "buylist: await its end"
--                                the Buy List's other two steps: its questions for the listings of the list that
--                                stand here, each beside the screen. They go on to the next step when the round is
--                                over
--   "trader: start the scan"     waits UP_MS for the screen's first frame, then Scan.Start: the first search goes
--                                out with the Market up. Where a read is being written (a page of a search being
--                                read, or the last scan's end: each ends by itself within a second or two on the
--                                console, console.log 53184-53199), it looks again every LOOK_MS, READ_WAIT_MS at
--                                most, and starts the scan once that read is over (James, 21:31: Resume Scan
--                                pressed while a page of his search was read, and after the Buy List's round, ended
--                                "a read is open" and nothing began). The scan's own first step clears filters left on the
--                                Browse tab by the tab's own Reset Search. Where the Market could not go up (the
--                                shell has no place to open, or the game's trader screen is not as expected: the
--                                cover is then not tried) one line says so and the scan begins at once, without it
--
-- With "Scan on arrival" off and the Short List's setting, "Search Short List on arrival", on, and something on it, the
-- flow "short list on arrival" runs instead: the first step, the Short List's two and the Market between them, and there
-- it ends, the page up. No Buy List's question and no scan: the Buy List's still come as he opens the Market himself.
--
-- The Market opened by him. With the setting off, the flow "market opened at the trader" is the Buy List's three
-- steps alone, the Short List's two before them (searched first whatever follows; its page is not put over an item),
-- begun as he first opens the Market at a stall in a visit: by Triangle held on the Browse tab, or on an item of his
-- results, of the Sell tab or of the Listings tab (TraderDetours, the one way he opens it there that is no scan). The
-- screen stays on the item he opened it on; each question names its own. No scan follows. What a step is to come before the
-- round or the scan is listed in both flows, each where it belongs. The other ways in begin no round: Scan Trader and
-- Resume Scan (he asked for a scan, which a question would hold back; the round still comes as he opens the Market
-- after it), View Listings (one item looked up), the Market inside Create Listing (he is pricing what he sells, and
-- nothing can be bought there), /gm (a support command typed in the chat), a store opened from a banker (as above).
-- The main menu and the quick wheel open nothing at a trader. Back on the Market, the trader's scene hiding and the
-- trader left cancel it as they do the arrival; a search of his own stands behind it and holds nothing back.
--
-- It ends once, with the trader's own screen as the game left it but for the Market where that went up:
--   "done"                       the Market is up and the scan began: the scan reads on by itself, newest listings
--                                first, as one run
--   "left"                       the trader was left, at any step (also where the Buy List's round says so)
--   "his search"                 he started a search here himself: it stands
--   "a scan runs", "a read is open", "a flow has the trader"   the add-on is at work on this trader already (where
--                                the scan's step finds a read open, its end names whose: "a read is open: a page of a
--                                search of one item")
--   "another tab", "the screen is up"   he turned to the Sell or Listings tab, or the add-on's screen is up already
--   "scan on arrival is off"     the setting: nothing was put up, asked or searched
--   "closed"                     the Market was taken off again before the scan's step (his Back)
--   "no room"                    the Market is up; the scan did not begin for want of memory (Scan writes the line)
--   "filters"                    the Browse tab's filters could not be cleared: one message says so (the scan he
--                                expects did not begin, and he must act), the Market is up
--   any other reason Scan.Start refuses with
-- Flow writes one "flow:" line for every end but "done".
--
-- Cancelled by his press. The arrival is wanted only while the trader's screen is as it found it: the store it
-- began at open, the trader's scene shown, the Browse tab's own list the one in sight (Away, the one
-- question every step's going on rests on). The first step asks it (so a tab he turned to before the trader's
-- scene had shown holds the Market back: the Market goes up only over the tab the arrival began on), and while
-- the flow runs each of the game's signs asks it again: the trader's list changed (TradingHouse's "trader tab"),
-- the trader's scene changed (Scenes.Watch, taken with the flow), the add-on's screen taken down by his Back
-- ("screen hiding"), the trader left. Where the answer is no, the flow is cancelled at once, by that press's
-- word, and gives back what it put up through its own undo list: the Buy List's question (BuyRound) and the
-- Market. Its presses: "Back", "a tab switch", "his search", "a scene over the trader", "leaving the trader".
--
--   Arrival.FLOW       "arrival"
--   Arrival.SHORT      "short list on arrival"
--   Arrival.OPENED     "market opened at the trader"
--   Arrival.Opened()   he pressed for the Market on the trader's own screen: where it came up and the visit's round is
--                      still to come, the flow OPENED begins
--   Arrival.UP, Arrival.SCAN   the names of the two steps above that put the Market up and start the scan; a flow
--                      of a scan asked for by hand lists them with context { guildId, asked = true }: no search of
--                      his own then holds the scan back, and Scan.Start is told he asked
--   Arrival.PLACES     the words for where a store was opened, by TradingHouse.Where's word
--   "arrival up"       the signal as the Market went up inside the trader's scene (the step UP, or opened by him
--                      with the round to come), for the trail
--   The setting "scanOnArrival" (true) is declared here; the settings page shows it.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Settings = GM.Settings
local Reads = GM.Reads
local Scan = GM.Scan
local ShortFound = GM.ShortFound
local Shell = GM.Shell
local Scenes = GM.Scenes
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost
local Alert = GM.Alert

local Arrival = {}

Arrival.FLOW = "arrival"
Arrival.OPENED = "market opened at the trader"
Arrival.SHORT = "short list on arrival"
Arrival.PLACES = { [TradingHouse.STALL] = "a trader's stall", [TradingHouse.BANKER] = "a guild store opened from the banker" }

local UP_MS = 100               -- after the Market went up: its first frame is drawn before the first search goes out
local LOOK_MS = 100             -- while a read is being written: how often the scan's start is tried again
local READ_WAIT_MS = 15000      -- the longest a read's writing is waited for: a page of 100 takes 1.0 to 1.3 s on
                                -- the console (export 123, "search: a page" done after 1.0 to 1.3 s)
local BEGIN, UP, SCAN = "arrival: begin", "trader: put the market up", "trader: start the scan"
Arrival.UP, Arrival.SCAN = UP, SCAN
local SHORT_BEGIN, SHORT_SEARCH = "shortlist: begin", "shortlist: search"
local BUSY = { "buy", "findDeals", "buyListRound", "shortList" }
local NO_CLEAR = "Could not scan: the Browse tab has filters set. Reset Search, then Scan Trader."

Settings.Default("scanOnArrival", true)
Signal.Declare("arrival up")

local quiet = nil               -- the guild of the stall open where the arrival did nothing and its round is still to come

-- The screen up inside the trader: where the context names a place, that place on its row; else his tab.
local function PutUp(context)
  local show = context.show
  if not show then
    return Shell.Home(TraderHost.NAME) == true
  end
  return Shell.Open(show.place, show.given, { host = TraderHost.NAME, cursor = show.cursor }) == true
end

local function Away(context)
  if TradingHouse.Open() ~= context.guildId then
    return "leaving the trader"
  elseif not TradingHouse.InSight() then
    return "a scene over the trader"
  elseif context.opened then
    return nil                  -- (he opened the Market over the tab he was on: it is the one under it still)
  end
  local tab = TradingHouse.Tab()
  if tab == "search" then
    return "his search"
  elseif tab == "sell" or tab == "listings" then
    return "a tab switch"
  end
  return nil
end

-- Why the arrival does not go on at the trader open now; nothing where it may. The game reopens a trader on the
-- Browse tab's search history or name list where the last visit left it there (tradinghouse_gamepad.lua:428-433:
-- under a replaced header the Browse tab is not selected at the showing): that list is no search of this visit's,
-- so the trader is turned to Browse the game's own way and the arrival begins as at any opening (James, 2026-12-12,
-- back from the bank: "it should have prompted"). A tab he turned to since the opening ends it, with one line.
local function Barred(context)
  local away = Away(context)
  if away == "his search" and context.openedOn == "search" then
    TradingHouse.ToBrowse()
    away = Away(context)
  end
  if away == "leaving the trader" then
    return "left"
  elseif away == "a tab switch" or away == "his search" then
    return "another tab"
  elseif TradingHouse.Searched() > 0 then
    return "his search"
  elseif Scan.Running() then
    return "a scan runs"
  elseif Reads.Open() then
    return "a read is open"
  elseif Shell.Place() then
    return "the screen is up"
  end
  for i = 1, #BUSY do
    if Flow.Running(BUSY[i]) then
      return "a flow has the trader"
    end
  end
  return nil
end

local Cancel

Flow.Step(BEGIN, function(flow, context)
  if Settings.Get("scanOnArrival") ~= true then
    quiet = context.guildId
    if not context.alone then
      return Flow.End("scan on arrival is off")
    end
  end
  local barred = Barred(context)
  if barred then
    return Flow.End(barred)
  end
  local unwatch = Scenes.Watch(TraderHost.SCENE, "trader: the arrival's watch", function(state)
    if state == "hiding" then
      Cancel()
    end
  end)
  if unwatch then
    Flow.Took(flow, unwatch)
  end
  return Flow.NEXT
end)

-- The Market the arrival put up is taken down again where his press cancelled the arrival; it stays where the
-- arrival ended any other way (the scan under way).
local function TakeDown(flow)
  local context = flow.context
  if (context.cancelledBy or flow.ended == "left") and context.shown and Shell.Place() == context.shown then
    Shell.Close()
  end
end

Flow.Step(UP, function(flow, context)
  if TradingHouse.Open() ~= context.guildId then
    return Flow.End("left")
  elseif Shell.Place() then
    return Flow.End("the screen is up")
  end
  context.up = Stock.Attach() and PutUp(context)
  if context.up then
    context.shown = Shell.Place()
    Flow.Took(flow, TakeDown, flow)
    Signal.Emit("arrival up")
  end
  return Flow.NEXT
end)

Flow.Step(SCAN, function(flow, context, signal)
  if signal == nil and context.up then
    return Flow.Wait(UP_MS, "screen hiding")
  end
  local place = Shell.Place()
  if context.up and (signal ~= Flow.TIMEOUT or not place or place.host ~= TraderHost.NAME) then
    return Flow.End("closed")
  elseif TradingHouse.Open() ~= context.guildId then
    return Flow.End("left")
  end
  -- A search of the Buy List's round is the add-on's own: only a search of his own stands.
  local _, kind = TradingHouse.Search()
  local searched = TradingHouse.Searched() > 0
  if searched and kind == TradingHouse.OTHER and not context.asked then
    return Flow.End("his search")
  end
  local scan, why, whose = Scan.Start(context.asked or searched)
  if scan then
    return Flow.NEXT
  elseif why == "a read is open" then
    context.readUntil = context.readUntil or Clock.Ms() + READ_WAIT_MS
    if Clock.Ms() < context.readUntil then
      return Flow.Wait(LOOK_MS, "screen hiding")     -- (the read ends by itself: the scan's start is tried again)
    end
  end
  why = whose and (why .. ": " .. whose) or why
  if why == "filters" and not context.asked then
    Alert.Tell(nil, NO_CLEAR)
  end
  return Flow.End(why or "no scan")
end)

Flow.Define(Arrival.FLOW, { BEGIN, SHORT_BEGIN, "buylist: begin the round", UP, SHORT_SEARCH, "buylist: take the next",
  "buylist: await its end", SCAN }, { whileRunning = "replace" })
Flow.Define(Arrival.SHORT, { BEGIN, SHORT_BEGIN, UP, SHORT_SEARCH }, { whileRunning = "replace" })
Flow.Define(Arrival.OPENED, { SHORT_BEGIN, "buylist: begin the round", SHORT_SEARCH, "buylist: take the next",
  "buylist: await its end" })

Scan.Arrival(function(guildId, here)
  if here then
    local alone = Settings.Get("scanOnArrival") ~= true and Settings.Get("shortListOnArrival") == true and ShortFound.Due() > 0
    Flow.Start(alone and Arrival.SHORT or Arrival.FLOW, { guildId = guildId, openedOn = TradingHouse.Tab(), alone = alone })
  end
end)

function Arrival.Opened()
  local place, guildId = Shell.Place(), quiet
  if not guildId or not place or place.host ~= TraderHost.NAME then
    return
  end
  quiet = nil
  Signal.Emit("arrival up")
  Flow.Start(Arrival.OPENED, { guildId = guildId, opened = true })
end

-- Asks the one question of the arrival running (or of the round he began by opening the Market), as one of the game's signs came; cancels it where the answer is
-- no. `press` names a press the question cannot see (his Back on the Market).
function Cancel(press)
  local flow = Flow.Running(Arrival.FLOW) or Flow.Running(Arrival.SHORT) or Flow.Running(Arrival.OPENED)
  if not flow or flow.ended then
    return
  end
  local context = flow.context
  local why = Away(context) or press
  if why then
    context.cancelledBy = why
    Flow.Cancel(flow, why == "leaving the trader" and "left" or why)
  end
end

Signal.On("trader tab", function() Cancel() end)
Signal.On("trader left", function()
  quiet = nil
  Cancel("leaving the trader")
end)
Signal.On("screen hiding", function() Cancel("Back") end)

GM.Arrival = Arrival
