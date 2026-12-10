-- TraderScan: the scan's button on the trader's own results, its words while a scan runs, and the few alerts
-- that answer a press.
--
-- The button (tertiary, on the results; TraderStock) names what a press does now:
--   "Stop Scan"               a scan runs: it stops where it stands, and what it read is kept
--   "Stop Reading"            the reading of a filtered search runs (FindDeals' flow "readSearch"): it stops
--   "Read Search"             the search in hand has filters set: its pages are read to the last (each page adds
--                             what it shows; no scan is made of a part of the store)
--   "Resume Scan (page N)"    a scan of this trader stopped short can be taken up (Scan.TakeUp): it goes on
--   "Scan Trader"             a scan of the whole store begins (the Browse tab's filters are cleared by the tab's
--                             own Reset Search)
-- Scan Trader and Resume Scan begin the scan the one way a scan begins at a trader, the flow TraderScan.FLOW of
-- the arrival's two steps (Arrival.UP, Arrival.SCAN) with context.asked: the Market goes up over the trader, then
-- the scan, so it is watched from the Market and Back there stops it (TraderHost); only who asked differs from the
-- arrival's.
-- It is in sight on the results but while Find Deals turns pages or a hand-off shows its find.
--
-- Alerts, each "Guild Market: " and then:
--   "scan stopped at page N: Resume Scan takes it up."      a scan ended as "stopped" (this button, or Back on the
--                                                           Market over the trader) and can be taken up
--   "add-on memory is at N MB. Close the game and start it again before a scan: a UI reload leaves the memory
--    standing."                                             Scan Trader refused for want of room
--   "the game does not name this trader's guild: no scan."  Scan Trader with no store the game names
--   "this search has filters set, so it is not the whole store. Clear them and search again to scan."
--                                                           Scan Trader where the filters could not be cleared
-- A scan's start and its end are in the log and on the screen, not in an alert. A press that begins one writes one
-- line as the scan begins: the button's words, the page and the search it was pressed on, and where the store was
-- opened:
--   "trader: Scan Trader pressed (triangle) on page 1 of an empty search at a guild store opened from the banker:
--    the Market up, the scan began" ("the scan began" alone where the Market could not go up). A press that begins
--    none: Flow's own "flow:" line, and an alert where one is named above.
-- Every scan begun by hand begins here, wherever the store was opened; only what begins by itself differs by place
-- (Scan's rule as each trader opens, Arrival).
--
-- The scan's words. While a scan of the trader open runs, the results list's own empty text (where the game
-- says a search is under way) reads "Scanning <guild>: <listings> listing(s) on <pages> page(s) read. Back stops
-- it and keeps them.", from Scan.Progress: written as the scan begins and as each page is taken, and again after
-- the game writes its own there (Stock.Words).
--
-- The lock. The game's trader screen locks itself for every request, the strip emptied, from the asking to the
-- answer: under a scan that is nearly all the time. While a scan, Find Deals or a search's reading runs with the
-- results in sight the lock is given back after the game's call (Stock.KeepOpen), so Stop Scan, Find Deals and
-- the game's own Back can be pressed. What he presses meanwhile is his: a search of his own ends the scan.
local GM = GuildMarket
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local Room = GM.Room
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local Stock = GM.TraderStock
local FindDeals = GM.FindDeals
local Arrival = GM.Arrival

local TraderScan = {}

TraderScan.FLOW = "scan trader"
Flow.Define(TraderScan.FLOW, { Arrival.UP, Arrival.SCAN })

local PREFIX = "Guild Market: "

local function Tell(text)
  Log.Add("trader", "told: %s", text)
  ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. text)
end

-- Whether the page on show is of a search with filters set: a part of the store.
local function Filtered()
  local _, kind, plain = TradingHouse.Search()
  return Stock.ResultsUp() and kind == TradingHouse.OTHER and not plain
end

local function Name()
  if Scan.Running() then
    return "Stop Scan"
  elseif Flow.Running(FindDeals.READ) then
    return "Stop Reading"
  elseif Filtered() then
    return "Read Search"
  end
  local page = Scan.TakeUp()
  if page then
    return "Resume Scan (page " .. Text.Whole(page + 1) .. ")"
  end
  return "Scan Trader"
end

local REFUSED = {
  ["no trader"] = "the game does not name this trader's guild: no scan.",
  filters = "this search has filters set, so it is not the whole store. Clear them and search again to scan.",
}

-- The search a page of results is of, in words.
local function SearchWords(kind, plain)
  if kind == TradingHouse.STORE then
    return "the add-on's own search of the whole store"
  elseif kind == TradingHouse.ITEM then
    return "a search of one item"
  end
  return plain and "an empty search" or "a search with filters set"
end

local function Press()
  if Scan.Running() then
    return Scan.Stop("stopped")
  end
  local reading = Flow.Running(FindDeals.READ)
  if reading then
    return Flow.Cancel(reading, "stopped")
  elseif Filtered() then
    return FindDeals.Read()
  end
  local _, kind, plain, page = TradingHouse.Search()
  Flow.Start(TraderScan.FLOW, { guildId = (TradingHouse.Open()), asked = true, pressed = Name(),
    page = Text.Whole(page + 1), search = SearchWords(kind, plain),
    place = Arrival.PLACES[(TradingHouse.Where())] or "no store" })
end

-- How a press's scan began, or why it did not.
local function Ended(why, context)
  if why == "done" then
    Log.Add("trader", "%s pressed (triangle) on page %s of %s at %s: %s", context.pressed, context.page, context.search,
      context.place, context.up and "the Market up, the scan began" or "the scan began")
  elseif why == "no room" then
    Tell("add-on memory is at " .. Text.Whole(Text.Round(Room.Pool() or 0)) .. " MB. Close the game and start it again before a scan: a UI reload leaves the memory standing.")
  elseif REFUSED[why] then
    Tell(REFUSED[why])
  end
end

Stock.Buttons("results", { { button = "tertiary", name = Name, run = Press,
  shown = function()
    return (Scan.Running() ~= nil or Flow.Running(FindDeals.FLOW) == nil) and Flow.Running("handoff") == nil
  end } })

Stock.Words(function()
  local guildId, guildName = TradingHouse.Open()
  local pages, listings = Scan.Progress()
  if guildId and pages and Scan.Running() == guildId then
    return "Scanning " .. guildName .. ": " .. Text.Count(listings) .. " listing(s) on " .. Text.Count(pages)
      .. " page(s) read. Back stops it and keeps them."
  end
  return nil
end)

Stock.KeepOpen(function()
  return Scan.Running() ~= nil or Flow.Running(FindDeals.FLOW) ~= nil or Flow.Running(FindDeals.READ) ~= nil
end)

Signal.On("scan began", function()
  Stock.Words()
  Stock.Refresh()
end)
Signal.On("scan page", function()
  Stock.Words()
end)

Signal.On("scan ended", function(guildId, whole, why)
  local page = Scan.TakeUp()
  if not whole and why == "stopped" and page and TradingHouse.Open() == guildId then
    Tell("scan stopped at page " .. Text.Whole(page + 1) .. ": Resume Scan takes it up.")
  end
  Stock.Refresh()
end)

Signal.On("flow ended", function(name, why, context)
  if name == "handoff" then
    Stock.Refresh()
  elseif name == TraderScan.FLOW then
    Ended(why, context)
  end
end)

GM.TraderScan = TraderScan
