-- Handoff: from a listing the add-on knows to the same listing on the trader's own pages. Three steps any flow
-- may list by name to find a listing at the trader that is open, and one flow of its own that takes the player
-- from a row of the add-on's screen to the trader's own results for the row's item, and back.
--
-- The steps a flow borrows. Its context holds what is sought and where to go on a miss:
--   context.seek = { item, kind, guildId, stack, price, seller }
--                         the item and kind (facts/Items), the trader's guild, the stack, the price of the whole
--                         stack, and the seller's name where one is to be matched (nil: any seller's)
--   context.missed        the name of the borrowing flow's step to go to when the trader could not be searched
--   "handoff: look on the page"    looks for the listing on the page the trader's results hold now. Found:
--                         context.listing = { id, price, link, stack, secondsLeft, seller, quality, name }, as
--                         capture's step "purchase: send" takes it, and context.verdict nil. Not found:
--                         context.listing nil, and context.verdict what the page says of it (below) unless a
--                         step before already gave one. context.others: how many other listings of the item the
--                         page holds. It asks the game nothing and always goes on to the next step
--   "handoff: wait for the trader" waits until the trader takes a search at once (no answer awaited, no
--                         cooldown), looking every WAIT_MS, FREE_MS at most; then the next step. Else
--                         context.verdict = "busy" and the flow goes to context.missed
--   "handoff: search"     sends the game's own search of the item (capture's Search.Item, which stops a scan
--                         under way: context.scanStopped is then true) and waits for its page, ANSWER_MS at most,
--                         then for capture's read of that page to be over (its "search read" or "search not
--                         read", READ_MS at most: context.read says whether it was read); then the next step
--                         (context.searched is true). Else context.verdict = "refused", "no answer" or "given
--                         up" (the search was cancelled before it was sent: the player's Back on the results) and
--                         the flow goes to context.missed. So a flow that searched goes on with no read of its
--                         page still being written
-- The verdicts of a page that does not hold the listing: "not on this page" (the search has more pages), "ranged"
-- (a price or level range set at the trader may hide it), "gone" (the item's own search showed all of it, and
-- capture read that page: it writes what went, from the same page), "not read" (the item's own search showed all
-- of it, but capture did not read that page: nothing can be said gone), "not shown" (the page is of another
-- search).
--
-- The flow "handoff", started by the action below or by name with the same context and no `missed`:
--   capture's "search: keep the Browse filters" (they come back as the flow ends),
--   "handoff: step aside", "handoff: wait for the trader", "handoff: search", "handoff: look on the page",
--   "handoff: show the find", "handoff: await back"
-- The add-on's screen steps aside inside the trader's scene (Shell.Close: no scene changes), a scan under way is
-- stopped where it stands (what it read is kept; nothing here begins it again under the trader's results), the
-- trader's own results show the item, and one alert says what was found. While the results show a find, the
-- add-on's own button Handoff.BACK ("Back to Market", on Handoff.BACK_BUTTON: a button no place of the screen
-- uses, so the screen may come up under it) is on the strip: its press brings the screen back on the tab and row
-- he left and, where he was on a page opened over the tab, that page again. A search that finds nothing brings
-- the screen back at once. It ends once, as "back", "screen up" (the screen came up another way: looked for
-- every LOOK_MS), "stayed" (the button was not pressed in AWAIT_MS), "left" (the trader was left), "shown" (it
-- began with no screen up: nothing to return to), "replaced", or the verdict of a miss; the button is given back
-- however it ends.
--
--   Signals, for the trail: "listing found" (the listing sought is on the page in hand: "handoff: look on the
--   page"), "trader busy" ("handoff: wait for the trader" found it not yet free: an answer awaited or its cooldown)
--
--   The action "searchTrader" (button Handoff.BUTTON, "Search Trader"): on a row whose listing stands at the
--   trader that is open, the screen up inside the trader's scene and no purchase under way. A row is read only
--   through its view's get(row, name): `what` ("listing" or "item"), `item`, `kind`, `guild`, `stack`, `total`,
--   `seller`
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Flow = GM.Flow
local TradingHouse = GM.TradingHouse
local Input = GM.Input
local Items = GM.Items
local Scan = GM.Scan
local Search = GM.Search
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Shell = GM.Shell

local Handoff = {}

Handoff.FLOW = "handoff"
Handoff.BUTTON = "tertiary"
Handoff.BACK_BUTTON = "left stick"
Handoff.BACK = "Back to Market"

local WAIT_MS = 100
local FREE_MS = 15000
local ANSWER_MS = 20000
local READ_MS = 10000           -- a page's read is a few frames' work; past this it is taken as not read
local AWAIT_MS = 600000
local LOOK_MS = 500
local PREFIX = "Guild Market: "

Signal.Declare("listing found")
Signal.Declare("trader busy")

-- The alert of the game's, and the same words in the log.
local function Tell(text)
  Log.Add("buy", "the hand-off told: %s", text)
  local alert = rawget(_G, "ZO_Alert")
  if alert then
    alert(UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. text)
  end
end

local function Words(name, stack, price)
  local each = Text.Gold(stack > 0 and price / stack or price)
  return tostring(name) .. " at " .. each .. (stack > 1 and (" (" .. Text.Whole(stack) .. ")") or "")
end

-- What the page on show says of a listing it does not hold: gone only on the page of the item's own search that
-- came and was read (context.read).
local function PageVerdict(context)
  local _, kind, plain, _, more = TradingHouse.Search()
  if kind ~= TradingHouse.ITEM or Items.Find(TradingHouse.Item() or "") ~= context.seek.item then
    return "not shown"
  elseif more then
    return "not on this page"
  elseif not plain then
    return "ranged"
  elseif not context.read then
    return "not read"
  end
  return "gone"
end

Flow.Step("handoff: look on the page", function(flow, context)
  local seek = context.seek
  local found, others = nil, 0
  for slot = 1, TradingHouse.Slots() do
    local link, stack, price, _, _, seller = TradingHouse.Listing(slot)
    local item, kind = nil, nil
    if link then
      item, kind = Items.Find(link)
    end
    if item == seek.item then
      if not found and kind == seek.kind and stack == seek.stack and price == seek.price
          and (seek.seller == nil or seek.seller == seller) then
        found = slot
      else
        others = others + 1
      end
    end
  end
  context.listing, context.others = nil, others
  if found then
    local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(found)
    context.listing = { id = id, price = price, link = link, stack = stack, secondsLeft = secondsLeft, seller = seller,
      quality = quality, name = name }
    context.verdict = nil
    Signal.Emit("listing found")
  else
    context.verdict = context.verdict or PageVerdict(context)
  end
  return Flow.NEXT
end)

Flow.Step("handoff: wait for the trader", function(flow, context, signal)
  if signal == nil then
    context.waitUntil = Clock.Ms() + FREE_MS
  end
  if TradingHouse.Open() ~= context.seek.guildId then
    context.verdict = "left"
    return Flow.To(context.missed)
  elseif TradingHouse.Free() and TradingHouse.Cooldown() <= 0 then
    return Flow.NEXT
  elseif Clock.Ms() >= context.waitUntil then
    context.verdict = "busy"
    return Flow.To(context.missed)
  elseif signal == nil then
    Signal.Emit("trader busy")
  end
  return Flow.Wait(WAIT_MS)
end)

Flow.Step("handoff: search", function(flow, context, signal, first, why, ...)
  if signal == nil then
    local seek = context.seek
    context.scanStopped = context.scanStopped or Scan.Running() ~= nil
    context.verdict, context.link, context.came, context.read = nil, Items.Link(seek.item, seek.kind), nil, false
    if not Search.Item(context.link) then
      context.verdict = "refused"
      return Flow.To(context.missed)
    end
    context.searched = true
    return Flow.Wait(ANSWER_MS, "page came", "search failed")
  end
  if context.came then
    -- (its page came: the next step waits for capture's read of it to be over)
    if signal == "search read" and select(5, ...) == context.came then
      context.read = true
      return Flow.NEXT
    elseif (signal == "search not read" and first == context.came) or signal == Flow.TIMEOUT then
      return Flow.NEXT
    end
    return Flow.Wait(READ_MS, "search read", "search not read")
  end
  local search, kind = TradingHouse.Search()
  if signal == "page came" and kind == TradingHouse.ITEM and TradingHouse.Item() == context.link then
    context.came = search
    return Flow.Wait(READ_MS, "search read", "search not read")
  elseif signal == "search failed" then
    context.verdict = why == "timed out" and "no answer" or why
    return Flow.To(context.missed)
  elseif signal == Flow.TIMEOUT then
    context.verdict = "no answer"
    return Flow.To(context.missed)
  end
  return Flow.Wait(ANSWER_MS, "page came", "search failed")
end)

-- The screen back where he left it, on the row he left (his Back to Market: Back returns to the row): a tab's
-- place opened as the tab, else the tab and over it the page he was on.
local function StepBack(context)
  local was = context.place
  context.place = nil
  if not was then
    return
  end
  if Nav.Place(was.name) and Nav.Place(was.name).tab then
    Shell.Open(was.name, was.given, { host = "trader", row = was.row })
    return
  end
  if not Shell.Home("trader") then
    return
  end
  local now = Shell.Place()
  if now and now.name ~= was.name then
    Shell.Open(was.name, was.given, { row = was.row })
  end
end

Flow.Step("handoff: step aside", function(flow, context)
  local place = Shell.Place()
  if place and place.host then
    context.place = { name = place.name, given = place.given, row = Shell.Row() }
    Shell.Close()
  end
  if Scan.Running() then
    context.scanStopped = true
    Scan.Stop("the hand-off")
  end
  context.missed = "handoff: show the find"
  return Flow.NEXT
end)

local MISSES = {
  ["not on this page"] = "%s is not on this page (%s other listing(s) of it here).",
  ["ranged"] = "%s is not among the results: a price or level range set at this trader may hide it (%s other listing(s) of it here).",
  ["gone"] = "%s is no longer listed here: bought or taken down (%s other listing(s) of it here).",
}

Flow.Step("handoff: show the find", function(flow, context)
  local seek = context.seek
  local words = Words(Items.Name(seek.item), seek.stack, seek.price)
  if context.listing then
    Tell(words .. " from " .. tostring(context.listing.seller) .. " is on the trader's page."
      .. (context.place and " Back to Market returns." or ""))
    return Flow.NEXT
  end
  local verdict = context.verdict or "not shown"
  if MISSES[verdict] then
    Tell(Text.Format(MISSES[verdict], words, Text.Whole(context.others or 0)))
  elseif verdict ~= "left" then
    Tell("the trader cannot be searched now for " .. words .. ".")
  end
  StepBack(context)
  return Flow.End(verdict)
end)

local function BackPressed()
  local flow = Flow.Running(Handoff.FLOW)
  if flow then
    -- (The button first: the place coming back may put its own on the same button.)
    Flow.Cancel(flow, "back")
    StepBack(flow.context)
  end
end

local BACK = { { button = Handoff.BACK_BUTTON, name = Handoff.BACK, run = BackPressed } }
local LOOK = Flow.Wait(LOOK_MS)

Flow.Step("handoff: await back", function(flow, context, signal)
  if signal == nil then
    if not context.place then
      return Flow.End("shown")
    end
    context.awaitUntil = Clock.Ms() + AWAIT_MS
    Flow.Took(flow, (Input.Buttons("handoff", BACK)))
  elseif Shell.Place() then
    context.place = nil
    return Flow.End("screen up")
  elseif Clock.Ms() >= context.awaitUntil then
    return Flow.End("stayed")
  end
  return LOOK
end)

Flow.Define(Handoff.FLOW, { "search: keep the Browse filters", "handoff: step aside", "handoff: wait for the trader", "handoff: search",
  "handoff: look on the page", "handoff: show the find", "handoff: await back" }, { whileRunning = "replace" })

Signal.On("trader left", function()
  local flow = Flow.Running(Handoff.FLOW)
  if flow then
    flow.context.place = nil
    Flow.Cancel(flow, "left")
  end
end)

Signal.On("flow ended", function(name, reason, context)
  if name == Handoff.FLOW then
    Log.Add("buy", "the hand-off ended as \"%s\"%s", reason, context.scanStopped and "; it stopped the scan under way" or "")
  end
end)

-- The row's listing at the trader that is open, as a context's seek; nothing where the row has none there.
local function SeekOf(row, place)
  local view = row ~= nil and Views.Get(place.view) or nil
  local get = view and view.get
  local what = get and get(row, "what")
  local open = TradingHouse.Open()
  if (what ~= "listing" and what ~= "item") or not open or get(row, "guild") ~= open or not get(row, "total") then
    return nil
  end
  return { item = get(row, "item"), kind = get(row, "kind"), guildId = open, stack = get(row, "stack"),
    price = get(row, "total"), seller = get(row, "seller") }
end

Actions.Declare({
  id = "searchTrader",
  label = "Search Trader",
  button = Handoff.BUTTON,
  shows = function(row, place)
    return place.host ~= nil and not Flow.Running("buy") and SeekOf(row, place) ~= nil
  end,
  run = function(row, place)
    local seek = SeekOf(row, place)
    if seek then
      Flow.Start(Handoff.FLOW, { seek = seek })
    end
  end,
})

GM.Handoff = Handoff
