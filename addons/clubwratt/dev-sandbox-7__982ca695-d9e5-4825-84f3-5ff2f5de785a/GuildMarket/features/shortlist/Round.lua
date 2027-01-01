-- ShortRound: the Short List searched at a trader, live, before anything else the add-on searches there (James,
-- 2026-12-31: "anything that's on the short list just gets searched for first"). What is found is held by
-- capture/ShortFound and shown by the page "shortList" (features/market/ShortView.lua).
--
-- An earlier round of the Shopping List's went on 2026-12-16 for his "It's hard to tell what that is or what happened
-- right now": so what is searched stands on the bar by its name ("Short List: Dreugh Wax, 2 of 5") and on the page, and
-- every thing has its own line there when it is over, found or not.
--
-- Two steps, registered by name, for the flows that begin anything at a trader (features/trader: the arrival, the Market
-- opened by him, Scan Trader and Resume Scan, and his press for the Short List alone), the first ahead of every other
-- step that searches or puts the Market up, the second right after the Market is up:
--   "shortlist: begin"    whether there is anything to search here (context.short), nothing asked of the trader: a thing
--                         of the Short List not searched yet at this visit, and the trader's pages not in use. An empty
--                         Short List, or a library that keeps none, leaves the flow as if the two steps were not in it
--   "shortlist: search"   the page "shortList" goes up over the Market, so Back from it is the Market as it was put up;
--                         but not over a Market he opened on an item (context.opened: its given.item), which stays, a
--                         message saying then what was found. The flow "shortList" is run, and the flow goes on to its
--                         next step however that ended, but where the trader was left ("left")
-- The flow "shortList" is a flow of its own, as the Buy List's purchase is, so that Back can end it alone:
--   "search: keep the Browse filters" (capture's: his filters come back as it ends)
--   "shortlist: take the next"        the next thing, or the next page of the one in hand, as the hand-off's seek
--   "handoff: wait for the trader", "handoff: search"   (the hand-off's) the search sent and its page read
--   "shortlist: searched"             its page taken (ShortFound.Take); another page, or the next thing
-- An item is searched by the game's own search of it, a saved search as the Shopping List add-on runs one
-- (LoadSearchTable), both with the cheapest for one first. A saved search is read to PAGES_MOST pages; an item to the
-- first page that shows it, PAGES_MOST at most.
--
-- The bound. The trader takes a search about each 3 s on his console (export 114: 55 pages in 170 s). No new thing is
-- begun once SEARCHES_MOST searches were sent, about a minute, and a saved search begun last may end two pages past
-- that. What is left is due: the page says how many, and his next press for it, Scan Trader included, goes on from there.
-- A thing whose search the trader did not answer is told as not searched; two such on end end the round.
--
-- It ends once:
--   "done"         all searched, or the bound reached
--   "no answer"    the trader answered neither of the last two
--   "back"         Back from the page to the Market (the page's own flow goes on with the Buy List and the scan), or the
--                  add-on's screen taken off: what was read stands, the rest is due
--   "stopped"      his press of Stop Searching on the page
--   "his search"   a search of his own went out
--   "left"         the trader was left
-- While his purchase runs (the flow "buy") the round is held between two searches, and goes on after it.
-- One line a round (T10).
--
-- The actions of the page, by id:
--   "searchShort"       (Triangle, no row needed) at a trader: Search Short List, Search the Rest (n) where some were
--                       searched already, Search Again once all were; Stop Searching while it runs
--   "searchShortThing"  a thing's own line, pressed: that one searched again
-- A press refused for the trader's being busy lets go of nothing that was found.
-- A scan under way is stopped for a search of his, as for a purchase's, and taken up after it.
--
--   The setting "shortListOnArrival" (false) is declared here; the arrival reads it, the settings page shows it.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local Settings = GM.Settings
local TradingHouse = GM.TradingHouse
local ShoppingList = GM.ShoppingList
local ShortFound = GM.ShortFound
local Scan = GM.Scan
local Actions = GM.Actions
local Shell = GM.Shell
local Alert = GM.Alert

local ShortRound = {}

ShortRound.FLOW = "shortList"
ShortRound.STEPS = { "shortlist: begin", "shortlist: search" }
ShortRound.SEARCHES_MOST = 20   -- about a minute of the trader's searches
ShortRound.PAGES_MOST = 3       -- of one thing: the 300 cheapest listings, about 10 s

local PAGE = "shortList"        -- the page's place in Nav
local TAKE, SEARCHED = "shortlist: take the next", "shortlist: searched"
local BUY, SCAN_AGAIN = "buy", "buy: scan again"
local AWAIT_MS = 900000
local TRIES = 3                 -- asks of one page taken back or not read, before the thing is told as not searched
local FAILS = 2

Settings.Default("shortListOnArrival", false)

local WHY = { ["not sent"] = "the game found no item of that name", unread = "its page could not be read" }
local NO_ANSWER = "the trader did not answer"

-- ---------------------------------------------------------------- the round

local function Bar(c)
  c.shown.label = "Short List: " .. ShortFound.Name(c.thing) .. ", " .. Text.Whole(c.nth) .. " of " .. Text.Whole(c.count)
  c.shown.progress = (c.nth - 1) / c.count
end

-- However it ends: the thing in hand let go, the bar, the line; where the page is not up to say it, a message.
local function Over(flow)
  local c = flow.context
  Work.Hide(c.shown)
  if c.thing then
    ShortFound.Drop(c.thing)
  end
  local due = ShortFound.Due()
  Log.Add("trader T10", "the Short List's round is over (%s): %s of %s thing(s) searched with %s search(es), %s for sale here, "
    .. "%s not searched yet; %.1f s", tostring(flow.ended), Text.Whole(c.done), Text.Whole(c.count), Text.Whole(c.searches),
    Text.Whole(c.found), Text.Whole(due), (Clock.Ms() - c.began) / 1000)
  if c.quiet and flow.ended ~= "left" and c.done > 0 then
    Alert.Tell(nil, "Short List: " .. Text.Whole(c.found) .. " of the " .. Text.Whole(c.done) .. " searched for sale here"
      .. (due > 0 and ", " .. Text.Whole(due) .. " not searched yet" or "") .. ". Open Short List, in a row's Actions, shows them.")
  end
end

local function First(flow, c)
  c.began, c.searches, c.done, c.found, c.fails, c.nth = Clock.Ms(), 0, 0, 0, 0, 0
  c.count = 0
  c.shown = Work.Show({ label = "Short List", rank = Work.FRESH, holds = true })
  Flow.Took(flow, Over, flow)
  Flow.Took(flow, TradingHouse.Withdraw, TradingHouse.SAVED)
end

Flow.Step(TAKE, function(flow, c)
  if TradingHouse.Open() ~= c.guildId then
    return Flow.End("left")
  elseif not c.began then
    First(flow, c)
  end
  if not c.thing then
    c.thing = c.searches < ShortRound.SEARCHES_MOST and not (c.key and c.nth > 0) and ShortFound.Next(c.key) or nil
    if not c.thing then
      return Flow.End("done")
    end
    c.nth, c.tries, c.page = c.nth + 1, 0, nil
    ShortFound.Begin(c.thing)
    c.count = c.key and 1 or c.nth + ShortFound.Due()     -- (the list may change meanwhile)
  end
  Bar(c)
  c.seek = { guildId = c.guildId, link = c.thing.link, search = c.thing.search, cheapest = true, page = c.page }
  c.missed, c.verdict, c.read, c.came, c.took = SEARCHED, nil, false, nil, false
  return Flow.NEXT
end)

-- The page that was read is taken while the trader's results hold it: as its reading is told, since a purchase may put
-- another page there before the round's next step. A request of anybody's empties the list at once (TradingHouse.Held):
-- of such a page nothing is said, and it is asked for again.
local function Take(c)
  if not c.took and TradingHouse.Held() then
    c.took = true
    ShortFound.Take(c.thing)
  end
end

Signal.On("search read", function(_, _, _, _, _, _, search)
  local flow = Flow.Running(ShortRound.FLOW)
  local c = flow and flow.context
  if c and c.thing and c.came ~= nil and c.came == search then
    Take(c)
  end
end)

-- The thing in hand is over: searched, or with `why` not.
local function Next(c, why)
  local thing = c.thing
  c.thing = nil
  ShortFound.End(thing, thing.pages == 0 and why or nil)
  if thing.pages > 0 then
    c.done, c.found = c.done + 1, c.found + (thing.here > 0 and 1 or 0)
  end
  return Flow.To(TAKE)
end

-- Whether the thing's next page is to be read: a saved search's, or an item's that no page showed yet. (After a purchase
-- the search in hand may be another: its pages are read no further.)
local function ReadsOn(c)
  local thing = c.thing
  return thing.more and thing.pages < ShortRound.PAGES_MOST and (thing.search ~= nil or thing.here == 0)
    and (TradingHouse.Search()) == c.came
end

Flow.Step(SEARCHED, function(flow, c)
  local verdict = c.verdict
  if verdict == "left" or TradingHouse.Open() ~= c.guildId then
    return Flow.End("left")
  elseif verdict == nil then
    c.searches = c.searches + 1
  end
  if verdict == nil and c.read then
    Take(c)
  end
  if c.took then
    c.fails, c.tries = 0, 0
    if ReadsOn(c) then
      c.page = c.thing.pages
      return Flow.To(TAKE)
    end
    return Next(c)
  end
  c.tries = c.tries + 1
  if c.page == nil and c.tries < TRIES and (verdict == nil or verdict == "withdrawn" or verdict == "given up") then
    return Flow.To(TAKE)        -- (taken back for his purchase to go first, or its page not read: asked again)
  elseif verdict == nil or verdict == "not sent" then
    return Next(c, WHY[verdict or "unread"])
  end
  c.fails = c.fails + 1
  Next(c, NO_ANSWER)
  return c.fails >= FAILS and Flow.End("no answer") or Flow.To(TAKE)
end)

Flow.Define(ShortRound.FLOW, { "search: keep the Browse filters", TAKE, "handoff: wait for the trader", "handoff: search",
  SEARCHED })

local function Stop(why)
  local flow = Flow.Running(ShortRound.FLOW)
  if flow then
    Flow.Cancel(flow, why)
  end
end

-- ---------------------------------------------------------------- the steps of the flows at a trader

-- Why nothing is searched at the trader open now; nothing where it may be.
local function Barred()
  if Flow.Running(ShortRound.FLOW) or Flow.Running(BUY) or Flow.Running("findDeals") then
    return "the trader's pages are in use"
  end
  return nil
end

Flow.Step(ShortRound.STEPS[1], function(_, context)
  context.short = nil
  if ShortFound.Due() > 0 then
    local barred = Barred()
    if barred then
      Log.Add("trader T10", "the Short List's round does not run: %s", barred)
    else
      context.short = { guildId = (TradingHouse.Open()) }
    end
  end
  return Flow.NEXT
end)

-- The page over the Market; not over one he opened on an item.
local function PutUp(context)
  local place = Shell.Place()
  if context.opened and place.given and place.given.item then
    return false
  end
  return place.name == PAGE or Shell.Open(PAGE, nil)
end

local function EndRound(started)
  if not started.ended then
    Flow.Cancel(started, "back")
  end
end

Flow.Step(ShortRound.STEPS[2], function(flow, context, signal, name, reason, c)
  local short = context.short
  if not short then
    return Flow.NEXT
  elseif signal == nil then
    if not Shell.Place() then
      context.short = nil       -- (the Market could not go up: nowhere to say what is searched)
      return Flow.NEXT
    end
    short.quiet = not PutUp(context)
    local started = Flow.Start(ShortRound.FLOW, short)
    if started and not started.ended then
      Flow.Took(flow, EndRound, started)
      return Flow.Wait(AWAIT_MS, "flow ended")
    end
    reason = started and started.ended
  elseif signal == Flow.TIMEOUT then
    Stop("no end")
  elseif name ~= ShortRound.FLOW or c ~= short then
    return Flow.Wait(AWAIT_MS, "flow ended")
  end
  context.short = nil
  return reason == "left" and Flow.End("left") or Flow.NEXT
end)

-- ---------------------------------------------------------------- what stops it, and what holds it

-- Back from the page shows the place under it again, by its own opening. (A place he opens over the page is another
-- opening: the round goes on behind it.)
-- (The page may stand twice, Open Short List pressed on a page over it: each opening has the place it was opened over.)
local shown, under = nil, nil
local unders = setmetatable({}, { __mode = "k" })

Signal.On("place shown", function(name)
  local place = Shell.Place()
  if name == PAGE then
    unders[place] = unders[place] or shown
    under = unders[place]
  elseif place ~= nil and place == under then
    Stop("back")
  end
  shown = place
end)
Signal.On("screen hiding", function() Stop("back") end)
Signal.On("trader left", function() Stop("left") end)
Signal.On("search asked", function(_, kind)
  if kind == TradingHouse.OTHER then
    Stop("his search")
  end
end)

local holding = false

Signal.On("flow began", function(name)
  if name == BUY and not holding and Flow.Running(ShortRound.FLOW) then
    holding = true
    Flow.Hold(ShortRound.FLOW)
  end
end)

Signal.On("flow ended", function(name, reason, c)
  if name == BUY then
    if reason == "not found" and c.verdict == "gone" then
      ShortFound.Left(c.seek)
    end
    if holding then
      holding = false
      Flow.Release(ShortRound.FLOW)
    end
  elseif name == ShortRound.FLOW then
    if c.scanStopped and reason ~= "left" and TradingHouse.Open() == c.guildId then
      Flow.Start(SCAN_AGAIN, { guildId = c.guildId })
    end
    Actions.Refresh()
  end
end)

-- ---------------------------------------------------------------- his presses on the page

local TRADER = "trader"         -- (the shell's host inside the trader's own scene: features/trader/Host)

local function AtTrader(place)
  return place ~= nil and place.host == TRADER and TradingHouse.Open() ~= nil
end

local function Begin(key, again)
  if Barred() then
    return Alert.Tell(nil, "Not searched: the trader is busy with something else. Try again once it is done.")
  elseif again then
    ShortFound.Again(key)
  end
  Flow.Start(ShortRound.FLOW, { guildId = (TradingHouse.Open()), key = key })
  Actions.Refresh()
end

Actions.Declare({
  id = "searchShort", button = "tertiary", rowless = true,
  label = function()
    if Flow.Running(ShortRound.FLOW) then
      return "Stop Searching"
    end
    local due = ShortFound.Due()
    return due == 0 and "Search Again" or ShortFound.Live() and "Search the Rest (" .. Text.Whole(due) .. ")" or "Search Short List"
  end,
  shows = function(_, place)
    return AtTrader(place) and ShoppingList.ShortCount() > 0
  end,
  run = function()
    if Flow.Running(ShortRound.FLOW) then
      return Stop("stopped")
    end
    Begin(nil, ShortFound.Due() == 0)
  end,
})

Actions.Declare({
  id = "searchShortThing", label = "Search This",
  run = function(row, place)
    local key = GM.Views.Get(place.view).get(row, "short")
    if not AtTrader(place) then
      Alert.Tell(nil, "Not searched: the Short List is searched at a guild trader.")
    elseif Flow.Running(ShortRound.FLOW) then
      Alert.Tell(nil, "Not searched: a search of the Short List is under way.")
    elseif key then
      Begin(key, true)
    end
  end,
})

GM.ShortRound = ShortRound
