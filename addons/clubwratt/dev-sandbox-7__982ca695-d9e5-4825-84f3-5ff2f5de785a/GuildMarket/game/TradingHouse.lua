-- TradingHouse: the one adapter for the game's guild trader: the visit, the search and the screen. It turns the
-- trader's events into signals and its values into plain numbers and text, and sends the few requests the add-on
-- makes the game's own way. The player's own dealings there (a purchase, a posting, a cancel, his listings) are
-- the adapter game/Dealings.lua's. Nothing else in the add-on reads or calls the trading house.
--
-- The visit (it begins and ends with the interaction, EVENT_OPEN_TRADING_HOUSE and EVENT_CLOSE_TRADING_HOUSE:
-- a scene the game pushes over the trader, its preview or Create Listing, is not the trader left):
--   "trader opening"                       the game opened a store (EVENT_OPEN_TRADING_HOUSE), its screen not yet
--                                          shown: the first sign of a visit, for the trail
--   "trader opened" (guildId, guildName)   the store of that guild is open and the game's trader screen is shown
--                                          (its scene SHOWN: the old add-on's arrival waited for the same)
--   "trader left" (guildId)                the interaction ended, or the player chose another guild's store (the
--                                          other then opens)
--   TradingHouse.Open() -> guildId, guildName   the store open now; nothing where none is
--   "trader tab" (tab)                     the trader's screen turned to another of its lists (its header's L1 or R1,
--                                          its own search's history or name list): the game's SetCurrentListObject
--                                          (tradinghouse_gamepad.lua:345-381), the one way it changes the list in sight
--   TradingHouse.InSight() -> true or false   the trader's scene is shown (or showing): no scene of the game's,
--                                          Create Listing or the preview, is over it, and it is not on its way out
--   TradingHouse.Tab() -> tab              the list the trader's screen has turned to: "browse", "sell" or "listings"
--                                          (its three tabs, :97-120), "search" (any other: the Browse tab's search
--                                          history or name list, :408-426); nothing where the screen is not made
--   TradingHouse.ToBrowse()                the Browse tab's own list in sight, by the game's own turn to it (what its
--                                          Back does from the search history or the name list, :413-426)
--   TradingHouse.Where() -> where, kiosk, stores   where the store open was opened: TradingHouse.STALL, a guild
--                                          trader's stall he walked up to, or TradingHouse.BANKER, a guild store
--                                          opened from a banker. The game's two signs, read as the store opens:
--                                          kiosk, whether the one he talks to is a guild trader (IsUnitGuildKiosk of
--                                          "interact"; never yet read on a console at that moment); stores, how many
--                                          guilds' stores he may choose between there (GetNumTradingHouseGuilds: a
--                                          stall offers its own guild's, a banker his guilds'; the game's own Guild
--                                          switch reads it). A banker's only where both say so: no guild trader and
--                                          more than one store. Every other reading is a stall, so a kiosk sign that
--                                          misreads cannot take a stall for a banker; a player in one guild is not
--                                          told apart at a banker (one store there too) and is taken to be at a stall
--
-- The search. Every request the trader's search sends is seen, whoever asked (the player, this add-on, another),
-- and a search's identity is a number that moves on with each new one: another visit, other filters, another order.
--   "search handed" (kind)                 this add-on handed the game its own search (SearchStore, SearchItem): the
--                                          game sends it at once, or holds it while its cooldown runs or another
--                                          answer is awaited (DoSearchWhenReady), and then "search asked" follows
--   "search asked" (search, kind, page)    a request went out. kind: TradingHouse.STORE (this add-on's own search
--                                          of the whole store, newest first), TradingHouse.ITEM (its own search
--                                          of one item), TradingHouse.SAVED (its own run of a saved search),
--                                          TradingHouse.OTHER (anyone else's)
--   "page came" (search, page, slots, more)   the answer came and the game's results list holds it: the page's
--                                          number (the first is 0), how many slots it has (0: an answer with no
--                                          listing) and whether the game says another page follows
--   "search failed" (search, why, words)   the request was "refused", "timed out" or "given up": no page comes; or
--                                          "not sent": the game ended this add-on's own search without sending it
--                                          (its name match found no item of the name, or the name was too short:
--                                          tradinghouse_shared.lua:501-507), words saying which
--   TradingHouse.Search() -> search, kind, plain, page, more
--                                          the search in hand. plain: its filters were read, each one, and none
--                                          narrows it (STORE, OTHER); for ITEM, none but the item's own (no price
--                                          range and no level range, which the game leaves as the player set them)
--   TradingHouse.Item()                    the link an ITEM search was sent for
--   TradingHouse.Searched() -> n           how many requests of a search not the add-on's own went out this visit: 0
--                                          while the player has started nothing here
--   TradingHouse.Slots() -> n              the slots of the page the results list holds
--   TradingHouse.Listing(slot) -> link, stack, price, quality, name, seller, secondsLeft, id, special, currency
--                                          one slot's listing as the results list holds it (nothing asked of the
--                                          game), its time left counted on from when its page came, however long the page
--                                          has been on show: the price is for the whole stack; id is the game's id of the
--                                          listing as a table key (a number, or its text where the number cannot
--                                          be a key); special: one of the guild's own items, no listing. Nothing
--                                          for an empty slot (a listing bought off the page)
--   TradingHouse.Key(id) -> key            the game's id of a listing as a table key (TradingHouse.Listing's id)
--   TradingHouse.SearchStore(clear) -> true, or false and why
--                                          sends the whole-store search, newest first: the Browse tab's own Search
--                                          (EnterBrowseResults). With filters set it is refused ("filters") unless
--                                          `clear`, which first presses the tab's own Reset Search. The player's
--                                          order is kept aside and is the search's again at his next search of his
--                                          own and as the trader is left; until then the page on show, the search
--                                          and the list's header agree
--   TradingHouse.SearchSaved(search) -> true or false   the game's own run of a saved search (LoadSearchTable, as its
--                                          Search History's, then the Browse tab's Search), the cheapest for one
--                                          first; his own order is kept aside as SearchStore keeps it
--   TradingHouse.SearchItem(link, cheapest) -> true, filled; or false   the game's own search of one item (LoadSearchItem,
--                                          then the Browse tab's Search), in the player's order, or with `cheapest`
--                                          the cheapest for one first (his order kept aside), with the item
--                                          category the game fills taken off (All Items: its exact name finds it in
--                                          any): `filled` names the category it had filled, nothing for All; and
--                                          with no price range (the game leaves his standing, which would hide the
--                                          item's listings outside it: KeepFilters first)
--   TradingHouse.Held() -> true or false   the page that came last is still in hand: false from the first line of
--                                          any request of the game's search, whoever's (its ResetPageData empties the
--                                          list while the search's id still stands), to the next page
--   TradingHouse.KeepFilters() -> kept     the Browse tab's filters as they stand, by the game's own table of
--                                          them (CreateSearchTable), with the visit and the search in hand;
--                                          nothing where no trader is open
--   TradingHouse.PutFiltersBack(kept) -> true or false
--                                          sets them again by the game's own means (LoadSearchTable, as its search
--                                          history does): only at the same trader, and only where nothing was
--                                          searched since they were kept or the search in hand is the add-on's
--                                          own of an item or a saved one (a search of his made since keeps his
--                                          filters, one that waits for the cooldown too). As the trader is left the
--                                          tab has none: they are set as the next one opens, since the game keeps its
--                                          filters between traders
--   TradingHouse.AskPage(page) -> true or false
--                                          asks for a page of the search in hand: the lines of the game's own next
--                                          page (SearchNextPage) with the page named, so a page that did not come
--                                          can be asked for again. The game holds it back itself while its
--                                          cooldown runs or another request is out; one it gives up unsent (the
--                                          trader left, the pending search cancelled) is taken back, so that the
--                                          next search does not go out as that page
--   TradingHouse.ASKING (on)               a signal told inside AskPage: true just before the game is handed the
--                                          request, false just after it, for who holds the trader's screen
--                                          (features/trader/Stock)
--   TradingHouse.Withdraw(kind) -> true or false
--                                          takes back a request of this add-on's own that the game still holds
--                                          unsent (its cooldown, or another answer awaited), as the results' own
--                                          Back does (CancelPendingSearch): kind TradingHouse.STORE for its search
--                                          of the whole store and the pages it asks for, TradingHouse.ITEM for its
--                                          search of one item, TradingHouse.SAVED for its run of a saved one,
--                                          TradingHouse.OTHER for a page it asked of his own
--                                          search (Find Deals). One already sent cannot be taken back: its answer is
--                                          noted as awaited by nobody (TradingHouse.Unawaited) and comes as any
--                                          page does. False where nothing of that kind waits unsent
--   TradingHouse.Yield() -> true or false  makes way for a request of the player's own (a purchase): a search of
--                                          this add-on's, whoever asked it, that the game still holds unsent is
--                                          taken back, and its asker is told "search failed" (search, "withdrawn")
--                                          so that it asks again when its turn comes. A search of his own stays.
--                                          False where nothing of the add-on's waits unsent
--   TradingHouse.Unawaited() -> kind, seconds   while the answer of such a request lands (from "page came" to
--                                          the end of the game's own handling of it): its kind, and the seconds
--                                          since its asker ended; nothing otherwise
--   TradingHouse.Cooldown() -> ms          what is left of the search cooldown
--   TradingHouse.Request() -> text         how the add-on's request handed over last stands, for a log line: how long
--                                          ago, whether the game sent it and said it awaits it, or holds it still, and each
--                                          thing the game holds a search back for (CanPerformSearch): what it awaits, its
--                                          cooldown flag beside the engine's own figure, a name match, the trader
--                                          itself; an error it said since; the loading screens since the cooldown was told of
--   TradingHouse.Free() -> true or false   the trader takes a request now: the store open, no answer awaited, no
--                                          search waiting inside the game to be sent (the game holds one back
--                                          while its cooldown runs and sends it by itself, tradinghouse_shared.lua
--                                          :466-472: a request sent meanwhile would go out beside it), and no
--                                          request just sent that the game has not yet said it awaits (Unheard)
--   TradingHouse.Sent()                    a purchase went out (Dealings), for Unheard; a search is seen going out
--                                          here
--   TradingHouse.Unheard() -> ms or nil    the milliseconds since a request went out that the game has not yet
--                                          said it awaits, UNHEARD_MS at the most; nil where none. The game says
--                                          so a frame or more after the request (EVENT_TRADING_HOUSE_AWAITING_RESPONSE:
--                                          +6 to +145 ms after a purchase's confirm on his console), and until then
--                                          its own search object reads nothing awaited: a request sent meanwhile goes
--                                          nothing out, and the game says only EVENT_TRADING_HOUSE_ERROR (console.log
--                                          118056: a purchase confirmed as a search had just gone out, "error 14",
--                                          never answered). The game's word that it awaits (any request's: it then
--                                          awaits one, and takes none), an answer or a time-out end it; an error does
--                                          not, since it may be another request's, and the hold then runs its time
--   TradingHouse.Awaits() -> what, seconds, lock, queued   what the game's trader awaits an answer to, by its own
--                                          search object: "a search", "a purchase", "a posting", "a cancel", "his
--                                          listings" or nothing; for how long; its screen's lock: "held", "undone"
--                                          (by an add-on: the game holds it while it awaits), "given up" (the game's
--                                          own time-out) or nothing; and whether a search waits to be sent (queued)
--
-- A state left standing. The game's search holds a request back, with no end and no word, while its own fields say a
-- cooldown runs or an answer is awaited (CanPerformSearch, tradinghouse_shared.lua:552-558). Only the game's events move those
-- fields, and one told into a loading screen may be lost. Each is held to what the engine or the game's own rule says, and
-- put right by the game's own means, never by a rule of ours; a search held then goes out by the game's own wait, and
-- one line says which it was (C14):
--   the cooldown's flag (hasSearchCooldown)   after the UI's load only its event clears it, and a trader's closing does not
--                                          (:209, :229-237), so left on it holds every later search, his own too, until
--                                          the UI reloads. Stale where the engine's figure (GetTradingHouseCooldownRemaining) is
--                                          0 and GRACE_MS have passed since the end the game told of: the event's own handler
--                                          clears it (OnSearchCooldownUpdate)
--   an answer awaited since before this visit   the closing clears it (:229-234), unless the game's word that it awaits came after,
--                                          or the closing was never told. The game gives up a request of its own within 20 s
--                                          (console.log 5558-19671) and its search then lets the next one out, though the engine may refuse
--                                          that one for a while (6732, error 14: Scan asks again): where AWAITED_MOST_MS
--                                          have passed and it has not, its time-out was lost, and its own handler of that
--                                          is called (OnResponseTimeout). An answer awaited since this visit began is
--                                          never touched: a request sent beside it is not answered (Unheard)
--   a search waiting as a trader opens        one of the visit before, its closing never told: cancelled as the closing
--                                          does (CancelPendingSearch), and that visit ended here too (OnOpened)
-- The first two are looked at as a trader opens and as a search of the add-on's is handed over, and once more when they must
-- be over (Look). A name match never answered needs none: the scan's Reset Search ends it.
--
-- How it listens: the game's events through Events, and post-hooks (Events.Hook: they run after the game's own
-- call and touch nothing of it) on the results list's FilterScrollList (the list has taken a page in), the
-- search's ResetPageData, and the engine's ExecuteTradingHouseSearch. They are placed at the first trader opened,
-- when the game makes its trader screen; where that screen is not made and shown within ATTACH_FRAMES the visit is not told and one line says so.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop
local Guard = GM.Guard

local TradingHouse = {}

TradingHouse.STORE, TradingHouse.ITEM, TradingHouse.OTHER, TradingHouse.SAVED = "store", "item", "other", "saved"
TradingHouse.STALL, TradingHouse.BANKER = "stall", "banker"
TradingHouse.ASKING = "page asking"

local ATTACH_FRAMES = 300

Signal.Declare("trader opening")
Signal.Declare("trader opened")
Signal.Declare("trader left")
Signal.Declare("search handed")
Signal.Declare(TradingHouse.ASKING)
Signal.Declare("search asked")
Signal.Declare("page came")
Signal.Declare("search failed")
Signal.Declare("trader tab")

local attached, attachTries = false, 0
local inside = false            -- between the trader's opening and its closing, as the game's events say
local guildId, guildName = nil, ""
local kiosk, stores = false, 0  -- the game's sign of where the store open was opened (TradingHouse.Where)
-- The search in hand. `expect` is what this add-on's own next new search is (STORE, ITEM or SAVED), `asking` is true
-- inside one of its own requests, `theirs` holds the player's order while the add-on's (ourField, ourUp) is the search's.
local s = { id = 0, kind = TradingHouse.OTHER, plain = false, page = 0, more = false, slots = 0, awaiting = false,
  field = nil, up = nil, cameAt = 0, link = nil }
local expect, expectLink, asking = nil, nil, false
local others = 0
local ownPage = false           -- a page this add-on asked for (AskPage) has not been sent yet
local yielding = false          -- TradingHouse.Yield is taking a search back
local theirs = { kept = false, field = nil, up = nil, ourField = nil, ourUp = nil }
local left = { guildId = nil, id = 0, kind = nil }   -- the trader left last, and the search in hand there
local owed = nil                -- his filters, kept at a trader left before they were put back
local awaitedAt = 0             -- when the game last said it awaits an answer (ms)
local unheardAt = nil           -- when a request went out that the game has not yet said it awaits (ms), or nil
local UNHEARD_MS = 1000
local GRACE_MS = 1000           -- after the end of a cooldown the game told of, before its flag is taken as stale
local AWAITED_MOST_MS = 30000   -- an answer awaited so long with no time-out told: the time-out was lost
local cooldown = { at = nil, ms = 0, screens = 0 }   -- what the game last said of its search cooldown, when (ms), and loading screens since
local openedAt = 0              -- when the game opened the trader's store (ms)
-- The add-on's request handed over last: when, when it was sent, whether the game said it awaits it, an error since.
local handed = { at = nil, sent = nil, heard = false, fault = nil }
-- A request of the add-on's own whose asker ended while its answer was on the way (asked), and that answer while it
-- lands (came: from the results list's filling to the end of the game's handling of the search's state).
local orphan = { asked = false, came = false, at = 0 }

local function Results()
  local results = GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
  return type(results) == "table" and results or nil
end

-- The id of a listing as a table key: the number itself, or its text where the number is no key (not a number).
function TradingHouse.Key(id)
  if type(id) == "number" and id == id then
    return id
  end
  return Id64ToString(id)
end

-- Whether one value of the game's table of a search is a range with neither end set.
local function OpenRange(value)
  return type(value) == "table" and value[1] == nil and value[2] == nil
end

-- Reads the filters of the search being sent, from the table the game itself makes of them: whether no filter
-- narrows it, and whether no range is set. A value of a form not known here reads as a filter.
local function ReadFilters()
  local search = TRADING_HOUSE_SEARCH
  local filters = search:CreateSearchTable()
  local unfiltered, noRange = true, true
  local category = filters.SearchCategory
  if category ~= nil then
    local params = type(ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS) == "table" and ZO_TRADING_HOUSE_CATEGORY_KEY_TO_PARAMS[category]
    unfiltered = type(params) == "table" and params:IsAllItemsCategory() == true
  end
  for key, value in pairs(filters) do
    if key == "NameSearch" then
      unfiltered = unfiltered and value == ""
    elseif key == "SearchCategory" or key == "SearchSubcategory" then
      unfiltered = unfiltered and true
    elseif type(value) == "table" then
      local open = OpenRange(value)
      unfiltered, noRange = unfiltered and open, noRange and open
    else
      unfiltered = unfiltered and value == 1      -- (a dropdown at its first choice, which is "any")
    end
  end
  return unfiltered, noRange
end

local function SetOrder(field, up)
  local search, results = TRADING_HOUSE_SEARCH, Results()
  search.sortField, search.sortOrder = field, up
  local group = results and results.sortHeaderGroup
  if type(group) == "table" and type(group.SelectHeaderByKey) == "function" then
    group:SelectHeaderByKey(field, true, nil, up)
    results.currentSortKey, results.currentSortOrder = field, up
  end
end

-- The search in an order of the add-on's, his own kept aside.
local function Order(field, up)
  if not theirs.kept then
    theirs.kept, theirs.field, theirs.up = true, TRADING_HOUSE_SEARCH.sortField, TRADING_HOUSE_SEARCH.sortOrder
  end
  theirs.ourField, theirs.ourUp = field, up
  SetOrder(field, up)
end

local function GiveOrderBack()
  if theirs.kept then
    theirs.kept = false
    SetOrder(theirs.field, theirs.up)
  end
end

-- After the search's ResetPageData, the first line of every request it makes (DoSearch): a new search of the
-- player's own is sent in his order, and an order he chose himself stands.
local function OnPageDataReset()
  s.held = false
  local search = TRADING_HOUSE_SEARCH
  if not theirs.kept or asking or expect then
    return
  end
  if not search.useLastExecutedSearchFilters then
    GiveOrderBack()
  elseif search.sortField ~= theirs.ourField or search.sortOrder ~= theirs.ourUp then
    theirs.kept = false
  end
end

-- After the engine's ExecuteTradingHouseSearch: a request went out.
local function OnExecuted(page, field, up, same)
  local ours = asking or ownPage or expect ~= nil
  orphan.asked = false
  if not same then
    local unfiltered, noRange = ReadFilters()
    local kind = TradingHouse.OTHER
    if expect == TradingHouse.STORE and unfiltered then
      kind = TradingHouse.STORE
    elseif expect == TradingHouse.ITEM or expect == TradingHouse.SAVED then
      kind = expect
    end
    s.id, s.kind, s.link = s.id + 1, kind, kind == TradingHouse.ITEM and expectLink or nil
    s.plain = (kind == TradingHouse.ITEM and noRange) or (kind ~= TradingHouse.ITEM and unfiltered)
    expect, expectLink = nil, nil
  elseif field ~= s.field or up ~= s.up then
    -- (the same filters in another order: other pages. An item's own name narrows them still: never the whole store)
    s.id, s.kind, s.plain = s.id + 1, TradingHouse.OTHER, s.plain and s.kind ~= TradingHouse.ITEM
  end
  -- (said awaited inside the call itself, where the game says so at once: the stand-in's engine does. Read wrong, the
  -- trader is only taken as free a little sooner, as before the hold)
  local heard = awaitedAt == Clock.Ms() and TRADING_HOUSE_SEARCH.awaitingResponseType == TRADING_HOUSE_RESULT_SEARCH_PENDING
  s.field, s.up, s.awaiting, s.ours, ownPage = field, up, true, ours, false
  unheardAt = not heard and Clock.Ms() or nil
  if ours and not handed.sent then
    handed.sent, handed.heard = Clock.Ms(), heard
  end
  if s.kind == TradingHouse.OTHER then
    others = others + 1
  end
  Signal.Emit("search asked", s.id, s.kind, page)
end

-- After the results list's FilterScrollList: the list has built its rows anew from the page the game holds.
-- A page this add-on asked for that the game gave up before sending it (the trader left, a pending search
-- cancelled) is taken back: the game's search keeps a page number and "the same filters" until a request is sent,
-- and the next search, whoever's, would go out as that page.
local function DropAsk()
  local search = TRADING_HOUSE_SEARCH
  if ownPage and not search.waitingToSearch then
    ownPage = false
    search.targetPage = nil
    search.useLastExecutedSearchFilters = false
    return true
  end
  return false
end

-- The game's reason for a search it ended unsent, in words.
local function Outcome(outcome)
  if outcome == TRADING_HOUSE_SEARCH_OUTCOME_NO_NAME_MATCHES then
    return "its name match found no item of that name"
  elseif outcome == TRADING_HOUSE_SEARCH_OUTCOME_NAME_SEARCH_TOO_SHORT then
    return "the name too short to search"
  end
  return "the game's outcome " .. tostring(outcome)
end

local function OnListFilled()
  local search = TRADING_HOUSE_SEARCH
  local state = search:GetSearchState()
  if state == TRADING_HOUSE_SEARCH_STATE_NONE then
    local dropped = DropAsk()
    if (s.awaiting or expect or dropped) and not yielding then
      s.awaiting, expect, expectLink = false, nil, nil
      Signal.Emit("search failed", s.id, "given up")
    end
  elseif state == TRADING_HOUSE_SEARCH_STATE_COMPLETE and expect and not s.awaiting and not yielding then
    -- (the game ended the add-on's own search without a request: no page and no answer comes for it)
    expect, expectLink = nil, nil
    Signal.Emit("search failed", s.id, "not sent", Outcome(search:GetSearchOutcome()))
  elseif state == TRADING_HOUSE_SEARCH_STATE_COMPLETE and s.awaiting then
    s.awaiting, s.held, orphan.came, orphan.asked = false, true, orphan.asked, false
    s.page, s.more, s.slots, s.cameAt = search:GetPage(), search:HasNextPage() == true, search:GetNumItemsOnPage(), Clock.Seconds()
    Signal.Emit("page came", s.id, s.page, s.slots, s.more)
  end
end

local function OnResponse(responseType, result)
  unheardAt = nil
  if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING and result ~= TRADING_HOUSE_RESULT_SUCCESS and s.awaiting then
    s.awaiting = false
    Signal.Emit("search failed", s.id, "refused")
  end
end

local function OnTimeout(responseType)
  unheardAt = nil
  if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING and s.awaiting then
    s.awaiting = false
    Signal.Emit("search failed", s.id, "timed out")
  end
end

-- Places the hooks, once, when the game's trader screen is there. True once they are placed.
local function OnListObject()
  Signal.Emit("trader tab", TradingHouse.Tab())
end

local function Attach()
  if attached then
    return true
  end
  local results, search = Results(), TRADING_HOUSE_SEARCH
  if not results or type(results.FilterScrollList) ~= "function" or type(results.searchResultItemDataList) ~= "table"
      or type(search) ~= "table" or type(GAMEPAD_TRADING_HOUSE_BROWSE) ~= "table" or type(TRADING_HOUSE_GAMEPAD) ~= "table" then
    return false
  end
  Events.Hook(results, "FilterScrollList", "trader: the results list filled", OnListFilled)
  Events.Hook(search, "ResetPageData", "trader: a search begins", OnPageDataReset)
  Events.Hook(_G, "ExecuteTradingHouseSearch", "trader: a search sent", OnExecuted)
  if type(TRADING_HOUSE_GAMEPAD.SetCurrentListObject) == "function" then   -- (the gamepad screen's own; :345)
    Events.Hook(TRADING_HOUSE_GAMEPAD, "SetCurrentListObject", "trader: the list in sight changed", OnListObject)
  end
  -- (heard after the game's own listeners of the search's state, the results' among them: an answer has landed)
  search:RegisterCallback("OnSearchStateChanged", Guard.Wrap("trader: the search's state", function()
    orphan.came = false
  end))
  attached = true
  return true
end

-- The milliseconds until the game's cooldown flag, or an answer it awaits since before this visit, is stale (above): 0 or
-- less where it is, nothing where there is none to look at.
local function CooldownDue(search)
  if search.hasSearchCooldown ~= true then
    return nil
  end
  local told = cooldown.at and cooldown.at + cooldown.ms + GRACE_MS - Clock.Ms() or 0
  return math.max(GetTradingHouseCooldownRemaining(), told)
end

local function AnswerDue(search)
  if search.awaitingResponseType == nil or search.awaitingResponseTimedOut or awaitedAt >= openedAt then
    return nil
  end
  return awaitedAt + AWAITED_MOST_MS - Clock.Ms()
end

local LookLater, LookNoMore

-- A state left standing put right: which, when it was found, and how the search stood before.
local function Mend(what, when, mend, search, value)
  if Log.On() then
    Log.Add("capture C14", "the trader's search was stuck and is put right %s: %s; before: %s", when, what, TradingHouse.Request())
  end
  mend(search, value)
end

-- Each state held to its rule: put right where it is stale; else looked at again when it must be over, whether or not a search
-- waits by then (his own is not seen handed over).
local function Look(when)
  local search = TRADING_HOUSE_SEARCH
  local flag, answer = CooldownDue(search), AnswerDue(search)
  if flag and flag <= 0 then
    Mend("its cooldown flag was on with no cooldown running", when, search.OnSearchCooldownUpdate, search, 0)
    flag = nil
  end
  if answer and answer <= 0 then
    Mend("it awaited an answer from before this visit, its time-out never told", when, search.OnResponseTimeout, search)
    answer = nil
  end
  if flag or answer then
    LookLater(math.ceil(math.min(flag or answer, answer or flag)))
  end
end

LookLater, LookNoMore = Events.Timer("trader: a search held", function()
  if guildId then
    Look("while a search waited for it")
  end
end)

local function Leave()
  local was = guildId
  if not was then
    return
  end
  LookNoMore()
  DropAsk()
  GiveOrderBack()
  orphan.asked, orphan.came = false, false
  left.guildId, left.id, left.kind, s.held = was, s.id, s.kind, false
  guildId, guildName, unheardAt = nil, "", nil
  s.id, s.kind, s.plain, s.awaiting, s.slots, s.more = s.id + 1, TradingHouse.OTHER, false, false, 0, false
  expect, expectLink = nil, nil
  Signal.Emit("trader left", was)
end

local Enter

local function EnterLater()
  attachTries = attachTries + 1
  Events.Later("trader: the screen awaited", 0, Enter)
end

function Enter()
  if guildId or not inside then
    return
  end
  local scene = TRADING_HOUSE_GAMEPAD_SCENE
  if not Attach() or type(scene) ~= "table" or scene:GetState() ~= SCENE_SHOWN then
    if attachTries < ATTACH_FRAMES then
      return EnterLater()
    end
    Log.Add("capture C09", "the game's trader screen was not shown %s frames after a trader opened: this visit is not read", attachTries)
    return
  end
  local id, name = GetCurrentTradingHouseGuildDetails()
  if type(id) ~= "number" or id <= 0 then
    Log.Add("capture C09", "a trader opened and the game names no guild for it: this visit is not read")
    return
  end
  guildId, guildName = id, tostring(name or "")
  kiosk, stores = IsUnitGuildKiosk("interact") == true, tonumber(GetNumTradingHouseGuilds()) or 0
  s.id, s.kind, s.plain, s.awaiting = s.id + 1, TradingHouse.OTHER, false, false
  handed.at = nil
  Look("as a trader opened")
  if owed then
    TRADING_HOUSE_SEARCH:LoadSearchTable(owed)
    owed = nil
  end
  Signal.Emit("trader opened", guildId, guildName)
end

local function OnOpened()
  local search = TRADING_HOUSE_SEARCH
  if attached and search.waitingToSearch then
    Mend("a search of the visit before still waited, its closing never told", "as a trader opened", search.CancelPendingSearch, search)
  end
  Leave()                     -- (nothing to leave, but where the closing was never told)
  attachTries, others, inside, openedAt = 0, 0, true, Clock.Ms()
  Loop.Need()                 -- (he has turned to trading: what waited for that begins)
  Signal.Emit("trader opening")
  Enter()
end

local function OnClosed()
  inside = false
  Leave()
end

local function OnGuildChanged()
  if guildId and GetCurrentTradingHouseGuildDetails() ~= guildId then
    Leave()
    attachTries, others = 0, 0            -- (a search made in the other guild's store is none of this one's)
    Enter()
  end
end

Events.On(EVENT_OPEN_TRADING_HOUSE, "trader opened", OnOpened)
Events.On(EVENT_CLOSE_TRADING_HOUSE, "trader left", OnClosed)
Events.On(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, "trader guild", OnGuildChanged)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, "trader answer", OnResponse)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_TIMEOUT, "trader silence", OnTimeout)
Events.On(EVENT_TRADING_HOUSE_AWAITING_RESPONSE, "trader awaits", function(responseType)
  awaitedAt, unheardAt = Clock.Ms(), nil
  handed.heard = handed.heard or (handed.sent ~= nil and responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING)
end)
Events.On(EVENT_TRADING_HOUSE_SEARCH_COOLDOWN_UPDATE, "trader cooldown", function(ms)
  cooldown.at, cooldown.ms, cooldown.screens = Clock.Ms(), ms, 0
end)
Events.On(EVENT_PLAYER_ACTIVATED, "trader: a loading screen over", function()
  cooldown.screens = cooldown.screens + 1
end)
Events.On(EVENT_TRADING_HOUSE_ERROR, "trader error", function(code)
  handed.fault = code
end)

function TradingHouse.Open()
  if guildId then
    return guildId, guildName
  end
  return nil
end

function TradingHouse.InSight()
  local scene = TRADING_HOUSE_GAMEPAD_SCENE
  local state = type(scene) == "table" and scene:GetState() or nil
  return state == SCENE_SHOWN or state == SCENE_SHOWING
end

function TradingHouse.Tab()
  local screen = TRADING_HOUSE_GAMEPAD
  local list = type(screen) == "table" and screen.currentListObject or nil
  if list == nil then
    return nil
  elseif list == GAMEPAD_TRADING_HOUSE_BROWSE then
    return "browse"
  elseif list == GAMEPAD_TRADING_HOUSE_SELL then
    return "sell"
  elseif list == GAMEPAD_TRADING_HOUSE_LISTINGS then
    return "listings"
  end
  return "search"
end

function TradingHouse.ToBrowse()
  TRADING_HOUSE_GAMEPAD:SetCurrentListObject(GAMEPAD_TRADING_HOUSE_BROWSE)
end

function TradingHouse.Where()
  if not guildId then
    return nil
  end
  local banker = not kiosk and stores > 1
  return banker and TradingHouse.BANKER or TradingHouse.STALL, kiosk, stores
end

function TradingHouse.Search()
  return s.id, s.kind, s.plain, s.page, s.more
end

function TradingHouse.Held()
  return s.held == true
end

function TradingHouse.Item()
  return s.link
end

function TradingHouse.Searched()
  return others
end

function TradingHouse.Slots()
  return s.slots
end

function TradingHouse.Listing(slot)
  local results = Results()
  local itemData = results and results.searchResultItemDataList[slot]
  if not itemData then
    return nil
  end
  if itemData.isGuildSpecificItem then
    return nil, itemData.stackCount, itemData.purchasePrice, itemData.displayQuality, itemData.name, itemData.sellerName, 0,
      nil, true, itemData.currencyType
  end
  return itemData.itemLink, itemData.stackCount, itemData.purchasePrice, itemData.displayQuality, itemData.name,
    itemData.sellerName, itemData.timeRemaining - (Clock.Seconds() - s.cameAt), TradingHouse.Key(itemData.itemUniqueId), false, itemData.currencyType
end

function TradingHouse.Cooldown()
  return GetTradingHouseCooldownRemaining()
end

function TradingHouse.Sent()
  unheardAt = Clock.Ms()
end

function TradingHouse.Unheard()
  local ms = unheardAt and Clock.Ms() - unheardAt
  if ms and ms < UNHEARD_MS then
    return ms
  end
  return nil
end

function TradingHouse.Free()
  local search = TRADING_HOUSE_SEARCH
  return guildId ~= nil and attached and search:CanDoCommonOperation() == true and search.waitingToSearch ~= true
    and TradingHouse.Unheard() == nil
end

function TradingHouse.Awaits()
  local search, screen = TRADING_HOUSE_SEARCH, TRADING_HOUSE_GAMEPAD
  if type(search) ~= "table" or type(screen) ~= "table" then
    return nil
  end
  local t = search.awaitingResponseType
  local what = t and (t == TRADING_HOUSE_RESULT_SEARCH_PENDING and "a search" or t == TRADING_HOUSE_RESULT_PURCHASE_PENDING
    and "a purchase" or t == TRADING_HOUSE_RESULT_POST_PENDING and "a posting" or "another answer")
  local lock = what and (search.awaitingResponseTimedOut and "given up" or screen.lockedForInput and "held" or "undone")
  return what, what and (Clock.Ms() - awaitedAt) / 1000 or 0, lock, search.waitingToSearch == true
end

function TradingHouse.Request()
  local search, now = TRADING_HOUSE_SEARCH, Clock.Ms()
  local what, seconds, lock, queued = TradingHouse.Awaits()
  local name = search.features and search.features.nameSearchFeature
  local text = "no request of the add-on's handed over at this visit"
  if handed.at then
    text = string.format("handed over %.1f s before, %s", (now - handed.at) / 1000, not handed.sent and "never sent"
      or string.format("sent %.1f s after, %s", (handed.sent - handed.at) / 1000, handed.heard and "said awaited" or "not said awaited"))
  end
  return text .. string.format("; the game awaits %s, a search waiting inside it: %s, its cooldown flag %s with %.0f ms left by the engine%s, "
    .. "a name match pending: %s, at the trader: %s%s", what and string.format("%s for %.1f s (its screen %s)", what, seconds, lock) or "nothing",
    queued and "yes" or "no", search.hasSearchCooldown and "on" or "off", GetTradingHouseCooldownRemaining(),
    cooldown.at and string.format(" (the game last told of %.0f ms, %.1f s and %.0f loading screen(s) before)", cooldown.ms,
      (now - cooldown.at) / 1000, cooldown.screens) or "",
    name and name:HasPendingNameMatch() and "yes" or "no", search:IsAtTradingHouse() and "yes" or "no",
    handed.fault and ", error " .. tostring(handed.fault) .. " since" or "")
end

-- A request of the add-on's goes to the game (`hand` hands it over). The flag is looked at before, but not with a search waiting
-- inside the game: cleared then, this one would go out at once and the game's wait send it a second time; and after, where
-- the game holds it.
local function Hand(hand, target)
  local search = TRADING_HOUSE_SEARCH
  handed.at, handed.sent, handed.heard, handed.fault = Clock.Ms(), nil, false, nil
  if not search.waitingToSearch then
    Look("as the add-on hands over a search")
  end
  hand(target)
  if search.waitingToSearch then
    Look("while a search waited for it")
  end
end

-- The add-on's own new search goes out as one: a sort or a page he asked for that the game gave up unsent (he left while its
-- cooldown ran) leaves its page number and "the filters of the search before" on the game's search until a request is sent
-- (ZO_TradingHouseSearch:ChangeSort, SearchNextPage, CancelPendingSearch), and this one would go out as that.
local function Anew()
  local search = TRADING_HOUSE_SEARCH
  if not search.waitingToSearch then
    search.targetPage, search.useLastExecutedSearchFilters = nil, false
  end
end

function TradingHouse.SearchStore(clear)
  if not guildId or not attached then
    return false, "no trader"
  end
  asking = true
  if not ReadFilters() and clear then
    GAMEPAD_TRADING_HOUSE_BROWSE:ResetSearch()
  end
  if not ReadFilters() then
    asking = false
    return false, "filters"
  end
  Order(TRADING_HOUSE_SORT_EXPIRY_TIME, ZO_SORT_ORDER_DOWN)
  expect, expectLink = TradingHouse.STORE, nil
  Signal.Emit("search handed", TradingHouse.STORE)
  Anew()
  Hand(TRADING_HOUSE_GAMEPAD.EnterBrowseResults, TRADING_HOUSE_GAMEPAD)
  asking = false
  return true
end

-- The category the game's own search of an item filled, taken off again: All Items, with the category's own
-- filters, by the category's own Reset (what the Browse tab's Reset Search does). The game picks it from the item's
-- link and can pick one the trader does not file the item under (James, 2026-12-12: a Companion's Necklace "sets
-- the category filter to armor, even though it's supposed to be jewelry"); and its match of the item's name is
-- narrowed by the filters applied (tradinghouse_shared.lua:273-278), so under a wrong one it matches nothing and the
-- game ends the search unsent (:501-507), or the search finds nothing. The exact name alone finds the item in every
-- category, as the game itself searches an item it can place in none (tradinghousecategories_shared.lua:143-145).
-- The name of the category it had filled; nothing where it filled All.
local function CategoryOff()
  local features = TRADING_HOUSE_SEARCH.features
  local category = type(features) == "table" and features.searchCategoryFeature or nil
  local params = category and category:GetCategoryParams()
  if not params or params:IsAllItemsCategory() then
    return nil
  end
  local name = params:GetFormattedName()
  category:ResetSearch()
  return type(name) == "string" and name ~= "" and name or tostring(params:GetKey())
end

-- A search of the add-on's whose filters are set goes out.
local function Send(kind, cheapest)
  if cheapest then
    Order(TRADING_HOUSE_SORT_SALE_PRICE_PER_UNIT, ZO_SORT_ORDER_UP)
  end
  Signal.Emit("search handed", kind)
  Anew()
  Hand(TRADING_HOUSE_GAMEPAD.EnterBrowseResults, TRADING_HOUSE_GAMEPAD)
  asking = false
  return true
end

function TradingHouse.SearchItem(link, cheapest)
  if not guildId or not attached or type(link) ~= "string" then
    return false
  end
  GiveOrderBack()
  asking = true
  expect, expectLink = TradingHouse.ITEM, link
  TRADING_HOUSE_SEARCH:LoadSearchItem(link)
  local filled = CategoryOff()
  TRADING_HOUSE_SEARCH.features.priceRangeFeature:ResetSearch()
  return Send(TradingHouse.ITEM, cheapest), filled
end

function TradingHouse.SearchSaved(saved)
  if not guildId or not attached then
    return false
  end
  asking = true
  GAMEPAD_TRADING_HOUSE_BROWSE:ResetSearch()   -- (a part the saved one does not name would stand as the last search left it)
  TRADING_HOUSE_SEARCH:LoadSearchTable(saved)
  expect, expectLink = TradingHouse.SAVED, nil   -- (after the reset, which takes a search back and what was awaited with it)
  return Send(TradingHouse.SAVED, true)
end

function TradingHouse.KeepFilters()
  if not guildId or not attached then
    return nil
  end
  return { filters = TRADING_HOUSE_SEARCH:CreateSearchTable(), guildId = guildId, search = s.id }
end

function TradingHouse.PutFiltersBack(kept)
  local at, search = guildId and s or left, TRADING_HOUSE_SEARCH
  if not attached or type(kept) ~= "table" or kept.guildId ~= (guildId or left.guildId)
      or (at.id ~= kept.search and at.kind ~= TradingHouse.ITEM and at.kind ~= TradingHouse.SAVED)
      or (search.waitingToSearch and not (expect or ownPage)) then
    return false
  elseif not guildId then
    owed = kept.filters
    return false
  end
  search:LoadSearchTable(kept.filters)
  return true
end

function TradingHouse.AskPage(page)
  if not guildId or not attached or type(page) ~= "number" or page < 0 then
    return false
  end
  local search = TRADING_HOUSE_SEARCH
  asking = true
  search.targetPage = page                         -- (tradinghouse_shared.lua:440-446, the page named)
  search.useLastExecutedSearchFilters = true
  ownPage = true
  Signal.Emit(TradingHouse.ASKING, true)
  Hand(search.DoSearch, search)
  Signal.Emit(TradingHouse.ASKING, false)
  asking = false
  return true
end

function TradingHouse.Withdraw(kind)
  local search = TRADING_HOUSE_SEARCH
  local mine = expect == kind or (ownPage and (kind == TradingHouse.STORE or kind == s.kind))
  if not attached or not mine or search.waitingToSearch ~= true then
    if attached and s.awaiting and s.ours and s.kind == kind then
      orphan.asked, orphan.at = true, Clock.Ms()
    end
    return false
  end
  expect, expectLink = nil, nil
  search:CancelPendingSearch()
  DropAsk()
  return true
end

function TradingHouse.Yield()
  local search = TRADING_HOUSE_SEARCH
  if not attached or search.waitingToSearch ~= true or not (expect or ownPage) then
    return false
  end
  expect, expectLink = nil, nil
  yielding = true             -- (the game tells its list of the cancel: that is no search given up)
  search:CancelPendingSearch()
  yielding = false
  DropAsk()
  Signal.Emit("search failed", s.id, "withdrawn")
  return true
end

function TradingHouse.Unawaited()
  if orphan.came then
    return s.kind, (Clock.Ms() - orphan.at) / 1000
  end
  return nil
end

GM.TradingHouse = TradingHouse
