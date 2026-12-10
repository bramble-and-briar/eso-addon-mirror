-- FindDeals: Next Deal and Find Deals on the trader's own results, and the reading of a filtered search to its
-- last page. The pages are turned the game's way (TradingHouse.AskPage: the lines of its own next page); each
-- page is read by capture as any page is, and judged by TraderMarks.
--
-- Buttons on the results (TraderStock):
--   left stick   "Next Deal (n)", n the deals on the page: the cursor to the next deal down the page, round. In
--                sight where the page has a deal. While a flow "handoff" runs the button is out of the results'
--                group altogether (that stick is then the hand-off's Back to Market), and in it again as that
--                flow ends
--   right stick  "Find Deals": in sight where the search in hand has a further page and neither a scan, a reading
--                nor a hand-off runs, and while Find Deals itself turns pages (a press then stops it)
--
-- The flow "findDeals": "findDeals: turn a page", "findDeals: judge the page", "findDeals: stop on a deal".
-- From the page after the one in hand it asks for each next page, waits for it and for its judging, and stops on
-- the first page with a deal, the results' cursor on the deal that leaves the most. It ends once:
--   "done"        a page with a deal is up            alert: "N deal(s) on page P, the best +12K (R page(s) read)."
--   "last page"   no further page                     alert: "no deal up to the last page (R page(s) read)."
--   "stopped"     Find Deals pressed again            alert: "stopped (R page(s) read)."
--   "no answer"   a page did not come in TRIES asks   alert: "the trader did not answer (R page(s) read)."
--   "back"        the results were left, another search began, or the add-on's screen went up over them
--   "his search"  the search in hand is another than the one it began on
--   "left"        the trader was left
-- Its start is told too: "looking for deals from the next page on. Back stops it." Each alert begins "Guild
-- Market: "; the last three ends are the player's own doing and are told nowhere but the log's "flow:" line.
--
-- The flow "readSearch": "findDeals: turn a page", "readSearch: go on": the same turning with no judging, to the
-- last page, each page left to capture's reading before the next is asked for. It ends as "last page", or as the
-- turning ends above, and tells nothing: the button's own words say what it does.
--
--   FindDeals.FLOW, FindDeals.READ    "findDeals", "readSearch"
--   FindDeals.Toggle()                starts Find Deals, or stops it where it turns pages
--   FindDeals.Read()                  starts the reading of the search in hand; the flow, or nothing
local GM = GuildMarket
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local Stock = GM.TraderStock
local Marks = GM.TraderMarks

local FindDeals = {}

FindDeals.FLOW, FindDeals.READ = "findDeals", "readSearch"

local TURN, JUDGE, STOP, ON = "findDeals: turn a page", "findDeals: judge the page", "findDeals: stop on a deal", "readSearch: go on"
local ANSWER_MS = 20000         -- a page asked for that has neither come nor failed by then is asked for again
local TRIES = 4
local JUDGE_MS = 5000           -- a page not judged by then is taken as it stands
local READ_MS = 5000            -- a page capture has not read by then is passed
local PREFIX = "Guild Market: "

local function Tell(text)
  Log.Add("trader", "told: %s", text)
  ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. text)
end

local function Busy()
  return Scan.Running() ~= nil or Flow.Running(FindDeals.READ) ~= nil or Flow.Running("handoff") ~= nil
end

-- The answer to the page asked for: the next step, another ask, or the flow's end. Nothing: the wait goes on.
local function Answered(c, signal, search, page)
  if signal == "page came" and search == c.search and page == c.asked then
    c.asked, c.tries, c.pages = nil, 0, c.pages + 1
    return Flow.NEXT
  elseif signal == "search failed" and page == "given up" then
    return Flow.End("back")
  elseif signal == Flow.TIMEOUT or (signal == "search failed" and search == c.search) then
    c.asked, c.tries = nil, c.tries + 1
    if c.tries >= TRIES then
      return Flow.End("no answer")
    end
    return Flow.To(TURN)
  end
  return nil
end

Flow.Step(TURN, function(flow, c, signal, search, page)
  if TradingHouse.Open() ~= c.guildId then
    return Flow.End("left")
  end
  if c.asked then
    return Answered(c, signal, search, page) or Flow.Wait(ANSWER_MS, "page came", "search failed")
  end
  local now, _, _, at, more = TradingHouse.Search()
  if now ~= c.search then
    return Flow.End("his search")
  elseif not more then
    return Flow.End("last page")
  elseif not TradingHouse.AskPage(at + 1) then
    return Flow.End("no answer")
  end
  if not c.took then
    -- (however it ends, a page it asked for is taken back unsent, or awaited by nobody: not read, his list kept)
    c.took = true
    Flow.Took(flow, TradingHouse.Withdraw, (select(2, TradingHouse.Search())))
  end
  c.asked = at + 1
  return Flow.Wait(ANSWER_MS, "page came", "search failed")
end)

Flow.Step(JUDGE, function(flow, c, signal)
  if signal == Marks.JUDGED or signal == Flow.TIMEOUT then
    return Flow.NEXT
  end
  return Flow.Wait(JUDGE_MS, Marks.JUDGED)
end)

Flow.Step(STOP, function(flow, c)
  local deals = Marks.Deals()
  if deals == 0 then
    return Flow.To(TURN)
  end
  local slot, margin = Marks.Best()
  Stock.Select(slot)
  c.deals, c.best, c.page = deals, margin, select(4, TradingHouse.Search()) + 1
  return Flow.NEXT
end)

Flow.Step(ON, function(flow, c, signal)
  if signal == "search read" or signal == Flow.TIMEOUT then
    return Flow.To(TURN)
  end
  return Flow.Wait(READ_MS, "search read")
end)

Flow.Define(FindDeals.FLOW, { TURN, JUDGE, STOP })
Flow.Define(FindDeals.READ, { TURN, ON })

local function Begin(name)
  local guildId = TradingHouse.Open()
  if not guildId then
    return nil
  end
  return Flow.Start(name, { guildId = guildId, search = (TradingHouse.Search()), pages = 0, tries = 0 })
end

function FindDeals.Toggle()
  local flow = Flow.Running(FindDeals.FLOW)
  if flow then
    return Flow.Cancel(flow, "stopped")
  end
  flow = Begin(FindDeals.FLOW)
  if flow and not flow.ended then
    Tell("looking for deals from the next page on. Back stops it.")
  end
  Stock.Refresh()
end

function FindDeals.Read()
  local flow = Begin(FindDeals.READ)
  Stock.Refresh()
  return flow
end

local function Cancel(reason)
  local flow = Flow.Running(FindDeals.FLOW)
  if flow then
    Flow.Cancel(flow, reason)
  end
  flow = Flow.Running(FindDeals.READ)
  if flow then
    Flow.Cancel(flow, reason)
  end
end

Stock.OnLeft(function()
  Cancel("back")
end)

Signal.On("trader left", function()
  Cancel("left")
end)

local ENDS = { ["last page"] = "no deal up to the last page", stopped = "stopped", ["no answer"] = "the trader did not answer" }

Signal.On("flow ended", function(name, reason, c)
  if name == "handoff" then
    return Stock.Regroup("results")
  end
  if name ~= FindDeals.FLOW and name ~= FindDeals.READ then
    return
  end
  Stock.Refresh()
  if name ~= FindDeals.FLOW then
    return
  end
  local read = " (" .. Text.Whole(c.pages) .. " page(s) read)."
  if reason == "done" then
    Tell(Text.Whole(c.deals) .. " deal(s) on page " .. Text.Whole(c.page) .. ", the best " .. Text.SignedGold(c.best) .. read)
  elseif ENDS[reason] then
    Tell(ENDS[reason] .. read)
  end
end)

Stock.Buttons("results", {
  { button = "left stick",
    name = function() return "Next Deal (" .. Text.Whole(Marks.Deals()) .. ")" end,
    shown = function() return Marks.Deals() > 0 end,
    off = function() return Flow.Running("handoff") ~= nil end,
    run = function()
      local slot = Marks.Next((Stock.Cursor()))
      if slot then
        Stock.Select(slot)
      end
    end },
  { button = "right stick", name = "Find Deals",
    shown = function()
      return Flow.Running(FindDeals.FLOW) ~= nil or (select(5, TradingHouse.Search()) == true and not Busy())
    end,
    run = FindDeals.Toggle },
})

GM.FindDeals = FindDeals
