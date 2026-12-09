-- Arrival: what the add-on does by itself as the player talks to a guild trader: the Buy List's boxes first, then
-- the Market up inside the trader's own scene, then the scan. One flow, "arrival", begun wherever capture's scan
-- would begin by itself as a trader opens (Scan.Arrival: not at a trader of a guild the player is in, and not
-- while Scan.ByItself is off):
--
--   "arrival: begin"             looks whether to go on at all (below)
--   "buylist: begin the round", "buylist: take the next", "buylist: await its end"
--                                the Buy List's feature's own steps, listed by name: its boxes for the listings of
--                                the list that stand here. They go on to the next step when the round is over
--   "arrival: put the market up" Shell.Home("trader"): the tab he left, inside the trader's scene, whatever the
--                                setting "Scan on arrival" says
--   "arrival: start the scan"    with the setting off, ends here: the Market is up and nothing is searched. Else
--                                waits UP_MS for the screen's first frame, then Scan.Start: the first search goes
--                                out with the Market up. The scan's own first step clears filters left on the
--                                Browse tab by the tab's own Reset Search. Where the Market could not go up (the
--                                shell has no place to open, or the game's trader screen is not as expected: the
--                                cover is then not tried) one line says so and the scan begins at once, without it
--
-- It ends once, with the trader's own screen as the game left it but for the Market where that went up:
--   "done"                       the Market is up and the scan began
--   "left"                       the trader was left, at any step (also where the Buy List's round says so)
--   "his own guild"              the trader is of a guild the player is in: nothing begins
--   "his search"                 he started a search here himself: it stands
--   "a scan runs", "a read is open", "a flow has the trader"   the add-on is at work on this trader already
--   "another tab", "the screen is up"   he turned to the Sell or Listings tab, or the add-on's screen is up already
--   "scan on arrival is off"     the setting: the Buy List's round has run and the Market is up; no scan follows
--   "closed"                     the Market was taken off again before the scan's step (his Back)
--   "no room"                    the Market is up; the scan did not begin for want of memory (Scan writes the line)
--   "filters"                    the Browse tab's filters could not be cleared: one alert says so, the Market is up
--   any other reason Scan.Start refuses with
-- Flow writes one "flow:" line for every end but "done". Started by name where no trader's opening began it, it
-- holds itself to the same: "his own guild" at a trader of a guild of his.
--
--   Arrival.FLOW       "arrival"
--   The setting "scanOnArrival" (true) is declared here; the settings page shows it.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Settings = GM.Settings
local Reads = GM.Reads
local Scan = GM.Scan
local Shell = GM.Shell
local Stock = GM.TraderStock
local TraderHost = GM.TraderHost

local Arrival = {}

Arrival.FLOW = "arrival"

local UP_MS = 100               -- after the Market went up: its first frame is drawn before the first search goes out
local BEGIN, UP, SCAN = "arrival: begin", "arrival: put the market up", "arrival: start the scan"
local BUSY = { "buy", "handoff", "findDeals", "buyListRound" }
local NO_CLEAR = "Guild Market: no scan on arrival: the Browse tab has filters set, and they could not be cleared. Reset Search, then Scan Trader."

Settings.Default("scanOnArrival", true)

-- Why the arrival does not go on at the trader open now; nothing where it may.
local function Barred(context)
  if TradingHouse.Open() ~= context.guildId then
    return "left"
  elseif TradingHouse.Member() then
    return "his own guild"
  elseif TradingHouse.Searched() > 0 then
    return "his search"
  elseif Scan.Running() then
    return "a scan runs"
  elseif Reads.Open() then
    return "a read is open"
  elseif Shell.Place() then
    return "the screen is up"
  elseif (Stock.Tab() or "browse") ~= "browse" then
    return "another tab"
  end
  for i = 1, #BUSY do
    if Flow.Running(BUSY[i]) then
      return "a flow has the trader"
    end
  end
  return nil
end

Flow.Step(BEGIN, function(flow, context)
  local barred = Barred(context)
  if barred then
    return Flow.End(barred)
  end
  return Flow.NEXT
end)

Flow.Step(UP, function(flow, context)
  if TradingHouse.Open() ~= context.guildId then
    return Flow.End("left")
  elseif Shell.Place() then
    return Flow.End("the screen is up")
  end
  context.up = Stock.Attach() and Shell.Home(TraderHost.NAME) == true
  if not context.up then
    Log.Add("trader", "the Market could not go up inside the trader's scene")
  end
  return Flow.NEXT
end)

Flow.Step(SCAN, function(flow, context, signal)
  if Settings.Get("scanOnArrival") ~= true then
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
  -- A search of the Buy List's round for its listing is the add-on's own: only a search of his own stands.
  local _, kind = TradingHouse.Search()
  local searched = TradingHouse.Searched() > 0
  if searched and kind == TradingHouse.OTHER then
    return Flow.End("his search")
  end
  local scan, why = Scan.Start(searched)
  if scan then
    return Flow.NEXT
  end
  if why == "filters" then
    Log.Add("trader", "told: %s", NO_CLEAR)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, NO_CLEAR)
  end
  return Flow.End(why or "no scan")
end)

Flow.Define(Arrival.FLOW, { BEGIN, "buylist: begin the round", "buylist: take the next", "buylist: await its end", UP, SCAN },
  { whileRunning = "replace" })

Scan.Arrival(function(guildId)
  Flow.Start(Arrival.FLOW, { guildId = guildId })
end)

Signal.On("trader left", function()
  local flow = Flow.Running(Arrival.FLOW)
  if flow then
    Flow.Cancel(flow, "left")
  end
end)

GM.Arrival = Arrival
