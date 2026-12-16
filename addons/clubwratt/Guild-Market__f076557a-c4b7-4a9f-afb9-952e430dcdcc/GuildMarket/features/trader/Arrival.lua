-- Arrival: what the add-on does by itself as the player talks to a guild trader: the Market up inside the trader's
-- own scene, the Buy List's questions beside it, then the scan. Its two steps that put the Market up and start the
-- scan are the one way a scan begins at a trader: Scan Trader's flow (TraderScan) lists them too, with
-- context.asked, so a scan he asks for by hand is watched from the Market as one begun by itself is. Where he opened the store decides it, by capture's
-- one rule (Scan's, as each trader opens): at a guild trader's stall he walked up to (of a guild he is in or not) the flow "arrival"
-- runs; at a guild store opened from a banker nothing begins by itself (no Market, no Buy List round, no search, no
-- scan), and a scan begins when he presses Scan Trader on his own search's results (TraderScan). One line a store
-- opened says which, with the game's two signs as they read (TradingHouse.Where: kiosk, whether the one he talks to
-- is a guild trader; stores, how many stores he may choose between), and what began by itself:
--   "trader: arrival: <guild>: a trader's stall (signs: kiosk yes, stores 1): the Market, the Buy List's round and
--    the scan begin by itself" (with Scan on arrival off: "the Market and the Buy List's round begin by itself; Scan
--    on arrival is off")
--   "trader: arrival: <guild>: a guild store opened from the banker (signs: kiosk no, stores 5): nothing begins by
--    itself"
-- The flow (not while Scan.ByItself is off):
--
--   "arrival: begin"             looks whether to go on at all (below)
--   "buylist: begin the round"   the Buy List's feature's own step, listed by name: whether its round runs here,
--                                and where it does, what the screen is to be put up on (context.show)
--   "trader: put the market up"  inside the trader's scene, whatever the setting "Scan on arrival" says: the place
--                                context.show names, on its row (Shell.Open(show.place, show.given, { host,
--                                cursor = show.cursor })); with none, Shell.Home("trader"): the tab he left
--   "buylist: take the next", "buylist: await its end"
--                                the Buy List's other two steps: its questions for the listings of the list that
--                                stand here, each beside the screen. They go on to the next step when the round is
--                                over
--   "trader: start the scan"     with the setting off, ends here unless he asked (context.asked): the Market is up
--                                and nothing is searched. Else
--                                waits UP_MS for the screen's first frame, then Scan.Start: the first search goes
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
--   "scan on arrival is off"     the setting: the Buy List's round has run and the Market is up; no scan follows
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
-- Market. One line says so: "trader: arrival cancelled by <press> <where it stood>: nothing up" (or "still up:
-- <what>"). Its presses: "Back", "a tab switch", "his search", "a scene over the trader", "leaving the trader".
--
--   Arrival.FLOW       "arrival"
--   Arrival.UP, Arrival.SCAN   the names of the two steps above that put the Market up and start the scan; a flow
--                      of a scan asked for by hand lists them with context { guildId, asked = true }: neither the
--                      setting nor a search of his own then holds the scan back, and Scan.Start is told he asked
--   Arrival.PLACES     the words for where a store was opened, by TradingHouse.Where's word, for every line that
--                      names it
--   "arrival up"       the signal as the Market went up inside the trader's scene (the step UP), for the trail
--   The setting "scanOnArrival" (true) is declared here; the settings page shows it.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Settings = GM.Settings
local Reads = GM.Reads
local Scan = GM.Scan
local Shell = GM.Shell
local Scenes = GM.Scenes
local Panel = GM.Panel
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost
local Alert = GM.Alert

local Arrival = {}

Arrival.FLOW = "arrival"
Arrival.PLACES = { [TradingHouse.STALL] = "a trader's stall", [TradingHouse.BANKER] = "a guild store opened from the banker" }

local UP_MS = 100               -- after the Market went up: its first frame is drawn before the first search goes out
local LOOK_MS = 100             -- while a read is being written: how often the scan's start is tried again
local READ_WAIT_MS = 15000      -- the longest a read's writing is waited for: a page of 100 takes 1.0 to 1.3 s on
                                -- the console (export 123, "search: a page" done after 1.0 to 1.3 s)
local BEGIN, UP, SCAN = "arrival: begin", "trader: put the market up", "trader: start the scan"
Arrival.UP, Arrival.SCAN = UP, SCAN
local BUSY = { "buy", "findDeals", "buyListRound" }
local NO_CLEAR = "Could not scan: the Browse tab has filters set. Reset Search, then Scan Trader."

Settings.Default("scanOnArrival", true)
Signal.Declare("arrival up")

-- The screen up inside the trader: where the context names a place, that place on its row; else his tab.
local function PutUp(context)
  local show = context.show
  if not show then
    return Shell.Home(TraderHost.NAME) == true
  end
  local up = Shell.Open(show.place, show.given, { host = TraderHost.NAME, cursor = show.cursor }) == true
  if up then
    Log.Add("trader T02", "the place %s is put up inside the trader's scene on %s, for the Buy List's round", show.place,
      tostring(show.words))
  end
  return up
end

local function Away(guildId)
  if TradingHouse.Open() ~= guildId then
    return "leaving the trader"
  elseif not TradingHouse.InSight() then
    return "a scene over the trader"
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
  local away = Away(context.guildId)
  if away == "his search" and context.openedOn == "search" then
    TradingHouse.ToBrowse()
    Log.Add("trader T02", "the game reopened the trader on a search list of the last visit's: turned to Browse, the arrival begins")
    away = Away(context.guildId)
  end
  if away == "leaving the trader" then
    return "left"
  elseif away == "a tab switch" or away == "his search" then
    Log.Add("trader T02", "the arrival ends on another tab: the trader opened on %s and shows %s now", tostring(context.openedOn),
      tostring(TradingHouse.Tab()))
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
-- arrival ended any other way (the scan under way, Scan on arrival off).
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
  if not context.up then
    Log.Add("trader T02", "the Market could not go up inside the trader's scene")
  else
    context.shown = Shell.Place()
    Flow.Took(flow, TakeDown, flow)
    Signal.Emit("arrival up")
  end
  return Flow.NEXT
end)

Flow.Step(SCAN, function(flow, context, signal)
  if not context.asked and Settings.Get("scanOnArrival") ~= true then
    return Flow.End("scan on arrival is off")
  elseif signal == nil and context.up then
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
    Alert.Tell("trader T02", NO_CLEAR)
  end
  return Flow.End(why or "no scan")
end)

Flow.Define(Arrival.FLOW, { BEGIN, "buylist: begin the round", UP, "buylist: take the next", "buylist: await its end",
  SCAN }, { whileRunning = "replace" })

-- The arrival's one line: where he is, the game's two signs as they read, and what begins by itself there.
local function Say(here)
  local guildId, guildName = TradingHouse.Open()
  local where, kiosk, stores = TradingHouse.Where()
  local sign = "signs: kiosk " .. (kiosk and "yes" or "no") .. ", stores " .. stores
  local began = "nothing begins by itself"
  if here then
    began = Settings.Get("scanOnArrival") == true and "the Market, the Buy List's round and the scan begin by itself"
      or "the Market and the Buy List's round begin by itself; Scan on arrival is off"
  end
  Log.Add("trader T02", "arrival: %s: %s (%s): %s", guildName or tostring(guildId), Arrival.PLACES[where], sign, began)
end

Scan.Arrival(function(guildId, here)
  Say(here)
  if here then
    Flow.Start(Arrival.FLOW, { guildId = guildId, openedOn = TradingHouse.Tab() })
  end
end)

-- Where the arrival stood as his press came, in words.
local function Stage(context)
  if not context.up then
    return "before the Market was up"
  elseif Panel.Up() then
    return "with the Buy List's question up"
  elseif context.round then
    return "during the Buy List's round"
  end
  return "before the scan began"
end

-- Asks the one question of the arrival running, as one of the game's signs came; cancels it where the answer is
-- no. `press` names a press the question cannot see (his Back on the Market).
function Cancel(press)
  local flow = Flow.Running(Arrival.FLOW)
  if not flow or flow.ended then
    return
  end
  local context = flow.context
  local why = Away(context.guildId) or press
  if why then
    context.cancelledBy, context.stage = why, Stage(context)
    Flow.Cancel(flow, why == "leaving the trader" and "left" or why)
  end
end

Signal.On("trader tab", function() Cancel() end)
Signal.On("trader left", function() Cancel("leaving the trader") end)
Signal.On("screen hiding", function() Cancel("Back") end)

Signal.On("flow ended", function(name, why, context)
  if name ~= Arrival.FLOW then
    return
  elseif why == "left" and not context.cancelledBy then
    -- (The trader left ends the round's purchase, and with it the round and the arrival, ahead of the question
    -- asked here: still his leaving.)
    context.cancelledBy, context.stage = "leaving the trader", Stage(context)
  elseif not context.cancelledBy then
    return
  end
  local up = {}
  if Shell.Place() then up[#up + 1] = "the place " .. Shell.Place().name end
  if Panel.Up() then up[#up + 1] = "a question" end
  Log.Add("trader T02", "arrival cancelled by %s %s: %s", context.cancelledBy, context.stage,
    #up == 0 and "nothing up" or "still up: " .. table.concat(up, ", "))
end)

GM.Arrival = Arrival
