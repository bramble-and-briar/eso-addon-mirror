-- TraderScan: the scan's button on the trader's own results, its words while a scan runs, and the few messages
-- that answer a press that did not begin a scan.
--
-- The button (tertiary, on the results; TraderStock) names what a press does now:
--   "Stop Scan"               a scan runs: it stops where it stands, and what it read is kept
--   "Resume Scan (page N)"    a scan of this trader stopped short can be taken up (TakeUp.Page): it goes on
--   "Scan Trader"             a scan of the whole store begins (the Browse tab's filters are cleared by the tab's
--                             own Reset Search)
-- Scan Trader and Resume Scan begin the scan the one way a scan begins at a trader, the flow TraderScan.FLOW of
-- the arrival's two steps (Arrival.UP, Arrival.SCAN) with context.asked: the Market goes up over the trader, then
-- the scan, so it is watched from the Market and Back there stops it (TraderHost); only who asked differs from the
-- arrival's. What is on the Short List and was not searched at this visit is searched first, with the Market up, by the
-- Short List's own two steps (features/shortlist/Round); Back from its page goes on to the scan.
-- It is in sight on the results but while Find Deals turns pages, and not at all on a search of his with filters
-- set (a part of the store: its pages are taken in as they come, capture/Search, with no button; James, 2026-12-12:
-- "we should pretty much just have the triangle for "Scan Trader" if it was an empty search").
--
-- Messages, only where his press did not begin a scan (a scan's start, stop and take-up the bar and this button
-- say; build 0.1.94 told four of those too, James 2026-12-12: "remove those alerts"):
--   "Add-on memory is nearly full. Reload the UI, then scan."            Scan Trader refused for want of room
--   "Could not scan: the game does not name this trader's guild."       Scan Trader with no store the game names
--   "Could not scan: this search has filters set. Clear them and search again."
--                                                                        the filters could not be cleared
--   "Trader scans are being forgotten. Scan once that is done."          Scan Trader while Forget trader scans runs
--   "Not scanning: the game had a problem with its save file, so what is scanned now may not be saved. Close the
--    game and start it again to scan."                                   Scan Trader after the game's save error
--                                                                        in this game run (capture/SaveError)
-- A scan's start and its end are in the log and on the screen, not in a message. A press that begins one writes one
-- line as the scan begins: the button's words, the page and the search it was pressed on, and where the store was
-- opened:
--   "trader: Scan Trader pressed (triangle) on page 1 of an empty search at a guild store opened from the banker:
--    the Market up, the scan began" ("the scan began" alone where the Market could not go up). A press that begins
--    none: Flow's own "flow:" line, and a message where one is named above.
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
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local TakeUp = GM.TakeUp
local Stock = GM.TraderStock
local FindDeals = GM.FindDeals
local Arrival = GM.Arrival
local Alert = GM.Alert

local TraderScan = {}

TraderScan.FLOW = "scan trader"
Flow.Define(TraderScan.FLOW, { "shortlist: begin", Arrival.UP, "shortlist: search", Arrival.SCAN })


-- Whether the page on show is of a search with filters set: a part of the store.
local function Filtered()
  local _, kind, plain = TradingHouse.Search()
  return Stock.ResultsUp() and kind == TradingHouse.OTHER and not plain
end

local function Name()
  if Scan.Running() then
    return "Stop Scan"
  end
  local page = TakeUp.Page((TradingHouse.Open()))
  if page then
    return "Resume Scan (page " .. Text.Whole(page) .. ")"
  end
  return "Scan Trader"
end

local REFUSED = {
  ["no trader"] = "Could not scan: the game does not name this trader's guild.",
  filters = "Could not scan: this search has filters set. Clear them and search again.",
  forgetting = "Trader scans are being forgotten. Scan once that is done.",
  ["save error"] = "Not scanning: the game had a problem with its save file, so what is scanned now may not be saved. "
    .. "Close the game and start it again to scan.",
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
  local _, kind, plain, page = TradingHouse.Search()
  Flow.Start(TraderScan.FLOW, { guildId = (TradingHouse.Open()), asked = true, pressed = Name(),
    page = Text.Whole(page + 1), search = SearchWords(kind, plain),
    place = Arrival.PLACES[(TradingHouse.Where())] or "no store" })
end

-- How a press's scan began, or why it did not.
local function Ended(why, context)
  if why == "done" then
    Log.Add("trader T06", "%s pressed (triangle) on page %s of %s at %s: %s", context.pressed, context.page, context.search,
      context.place, context.up and "the Market up, the scan began" or "the scan began")
  elseif why == "no room" then
    Alert.Tell("trader T06", "Add-on memory is nearly full. Reload the UI, then scan.")
  elseif REFUSED[why] then
    Alert.Tell("trader T06", REFUSED[why])
  end
end

-- On the results' rows, and on their column headers, where the game goes while they have no row: after Back on a scan
-- between two pages, Resume Scan is there too.
local BUTTON = { { button = "tertiary", name = Name, run = Press,
  shown = function()
    return Scan.Running() ~= nil or (Flow.Running(FindDeals.FLOW) == nil and not Filtered())
  end } }
Stock.Buttons("results", BUTTON)
Stock.Buttons("headers", BUTTON)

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
  return Scan.Running() ~= nil or Flow.Running(FindDeals.FLOW) ~= nil
end)

-- (Where a scan begins, stops or is taken up the bar and this button say so: no message.)
Signal.On("scan began", function()
  Stock.Words()
  Stock.Refresh()
end)
Signal.On("scan page", function()
  Stock.Words()
end)

Signal.On("scan ended", function()
  Stock.Refresh()
end)

Signal.On("flow ended", function(name, why, context)
  if name == TraderScan.FLOW then
    Ended(why, context)
  end
end)

GM.TraderScan = TraderScan
