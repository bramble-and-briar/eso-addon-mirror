-- TradingHouse: the one adapter for the game's guild trader. It turns the trader's events into signals and its
-- values into plain numbers and text, and sends the few requests the add-on makes the game's own way. Nothing
-- else in the add-on reads or calls the trading house.
--
-- The visit (it begins and ends with the interaction, EVENT_OPEN_TRADING_HOUSE and EVENT_CLOSE_TRADING_HOUSE:
-- a scene the game pushes over the trader, its preview or Create Listing, is not the trader left):
--   "trader opened" (guildId, guildName)   the store of that guild is open and the game's trader screen is shown
--                                          (its scene SHOWN: the old add-on's arrival waited for the same)
--   "trader left" (guildId)                the interaction ended, or the player chose another guild's store (the
--                                          other then opens)
--   TradingHouse.Open() -> guildId, guildName   the store open now; nothing where none is
--   TradingHouse.Member() -> true or false      the store open is of a guild the player is in
--
-- The search. Every request the trader's search sends is seen, whoever asked (the player, this add-on, another),
-- and a search's identity is a number that moves on with each new one: another visit, other filters, another order.
--   "search asked" (search, kind, page)    a request went out. kind: TradingHouse.STORE (this add-on's own search
--                                          of the whole store, newest first), TradingHouse.ITEM (its own search
--                                          of one item), TradingHouse.OTHER (anyone else's)
--   "page came" (search, page, slots, more)   the answer came and the game's results list holds it: the page's
--                                          number (the first is 0), how many slots it has (0: an answer with no
--                                          listing) and whether the game says another page follows
--   "search failed" (search, why)          the request was "refused", "timed out" or "given up": no page comes
--   TradingHouse.Search() -> search, kind, plain, page, more
--                                          the search in hand. plain: its filters were read, each one, and none
--                                          narrows it (STORE, OTHER); for ITEM, none but the item's own (no price
--                                          range and no level range, which the game leaves as the player set them)
--   TradingHouse.Item()                    the link an ITEM search was sent for
--   TradingHouse.Searched() -> n           how many requests of a search not the add-on's STORE search went out
--                                          this visit: 0 while the player has started nothing here
--   TradingHouse.Slots() -> n              the slots of the page the results list holds
--   TradingHouse.Listing(slot) -> link, stack, price, quality, name, seller, secondsLeft, id, special, currency
--                                          one slot's listing as the results list holds it (nothing asked of the
--                                          game): the price is for the whole stack; id is the game's id of the
--                                          listing as a table key (a number, or its text where the number cannot
--                                          be a key); special: one of the guild's own items, no listing. Nothing
--                                          for an empty slot (a listing bought off the page)
--   TradingHouse.SearchStore(clear) -> true, or false and why
--                                          sends the whole-store search, newest first: the Browse tab's own Search
--                                          (EnterBrowseResults). With filters set it is refused ("filters") unless
--                                          `clear`, which first presses the tab's own Reset Search. The player's
--                                          order is kept aside and is the search's again at his next search of his
--                                          own and as the trader is left; until then the page on show, the search
--                                          and the list's header agree
--   TradingHouse.SearchItem(link) -> true or false   the game's own search of one item (LoadSearchItem, then the
--                                          Browse tab's Search), in the player's order
--   TradingHouse.KeepFilters() -> kept     the Browse tab's filters as they stand, by the game's own table of
--                                          them (CreateSearchTable), with the visit and the search in hand;
--                                          nothing where no trader is open
--   TradingHouse.PutFiltersBack(kept) -> true or false
--                                          sets them again by the game's own means (LoadSearchTable, as its search
--                                          history does): only at the same trader, and only where nothing was
--                                          searched since they were kept or the search in hand is the add-on's
--                                          own of an item (a search of his made since keeps his filters)
--   TradingHouse.AskPage(page) -> true or false
--                                          asks for a page of the search in hand: the lines of the game's own next
--                                          page (SearchNextPage) with the page named, so a page that did not come
--                                          can be asked for again. The game holds it back itself while its
--                                          cooldown runs or another request is out; one it gives up unsent (the
--                                          trader left, the pending search cancelled) is taken back, so that the
--                                          next search does not go out as that page
--   TradingHouse.Cooldown() -> ms          what is left of the search cooldown
--   TradingHouse.Free() -> true or false   the trader takes a request now (none awaited, the store open)
--
-- A purchase. The game's answer names no listing, so the listing is taken as it is made pending (by its slot or
-- by its id, by anyone) and kept as the purchase is confirmed; the answer then finds it, however late it comes.
--   "purchase answered" (bought, guildId, link, stack, price, ends, seller, id, quality, name, guildName, why)
--                                          the game answered a purchase that was confirmed: bought or refused. The
--                                          quality and name are there where the listing was taken off the page;
--                                          why: a refusal's reason as TradingHouse.Refusal words it, nothing where
--                                          it was bought
--   "purchase given up" (id)               the game's own time-out of a purchase confirmed: no answer is awaited
--                                          now, so the next purchase is not held back (an answer that still comes
--                                          is booked as above)
--   TradingHouse.Refusal(result) -> word   the game's answer to a purchase (a TRADING_HOUSE_RESULT_*) in plain
--                                          words: TradingHouse.NO_GOLD "not enough gold" (CANT_AFFORD_BUYPRICE),
--                                          TradingHouse.GONE "already gone" (ITEM_NOT_FOUND), TradingHouse.OTHER_REFUSAL
--                                          "other" (any other refusal); nothing for SUCCESS
--   TradingHouse.Buy(id, price, link, stack, secondsLeft, seller [, quality, name]) -> true, or false and why
--                                          the purchase's calls for a listing by the game's id of it: clear the
--                                          pending purchase, set it by id and price, confirm. Refused: "busy"
--                                          (the trader awaits another answer), "unanswered" (the purchase before
--                                          it was neither answered nor given up yet, this visit), "not pending"
--
-- The account's own listings, read when the game has fetched them itself (a request of the add-on's own locks the
-- trader's Search), and a listing as it is posted:
--   "own listings came" (guildId, count)   the game's list is current: just fetched, or just one shorter
--   TradingHouse.OwnListing(i) -> link, stack, price, secondsLeft, quality, name
--   "listing posted" (guildId, link, stack, price, quality, name)   the game said the posting went through
--
--   TradingHouse.Keep() -> share           what a seller keeps of a price here after the listing fee and the
--                                          trader's cut (0 to 1); nothing where the game gives none
--
-- How it listens: the game's events through Events, and post-hooks (Events.Hook: they run after the game's own
-- call and touch nothing of it) on the results list's FilterScrollList (the list has taken a page in), the
-- search's ResetPageData, and the engine's ExecuteTradingHouseSearch, SetPendingItemPurchase,
-- SetPendingItemPurchaseByItemUniqueId, ClearPendingItemPurchase, ConfirmPendingItemPurchase and
-- RequestPostItemOnTradingHouse. They are placed at the first trader opened, when the game makes its trader
-- screen; where that screen is not made and shown within ATTACH_FRAMES the visit is not told and one line says so.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Events = GM.Events

local TradingHouse = {}

TradingHouse.STORE, TradingHouse.ITEM, TradingHouse.OTHER = "store", "item", "other"

local ATTACH_FRAMES = 300
local KEEP_PROBE = 1000000

Signal.Declare("trader opened")
Signal.Declare("trader left")
Signal.Declare("search asked")
Signal.Declare("page came")
Signal.Declare("search failed")
Signal.Declare("purchase answered")
Signal.Declare("purchase given up")
Signal.Declare("own listings came")
Signal.Declare("listing posted")

local attached, attachTries = false, 0
local inside = false            -- between the trader's opening and its closing, as the game's events say
local guildId, guildName = nil, ""
-- The search in hand. `expect` is what this add-on's own next new search is (STORE or ITEM), `asking` is true
-- inside one of its own requests, `theirs` holds the player's order while the scan's is the search's.
local s = { id = 0, kind = TradingHouse.OTHER, plain = false, page = 0, more = false, slots = 0, awaiting = false,
  field = nil, up = nil, cameAt = 0, link = nil }
local expect, expectLink, asking = nil, nil, false
local others = 0
local ownPage = false           -- a page this add-on asked for (AskPage) has not been sent yet
local theirs = { kept = false, field = nil, up = nil }
-- The listing pending a purchase, the one whose purchase was confirmed, and the posting sent.
local pending = { live = false }
local sent = { live = false }
local posting = { live = false }
local buying = { live = false }

local function Results()
  local results = GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
  return type(results) == "table" and results or nil
end

-- The id of a listing as a table key: the number itself, or its text where the number is no key (not a number).
local function Key(id)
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

local function GiveOrderBack()
  if theirs.kept then
    theirs.kept = false
    SetOrder(theirs.field, theirs.up)
  end
end

-- After the search's ResetPageData, the first line of every request it makes (DoSearch): a new search of the
-- player's own is sent in his order, and an order he chose himself stands.
local function OnPageDataReset()
  local search = TRADING_HOUSE_SEARCH
  if not theirs.kept or asking or expect == TradingHouse.STORE then
    return
  end
  if not search.useLastExecutedSearchFilters then
    GiveOrderBack()
  elseif search.sortField ~= TRADING_HOUSE_SORT_EXPIRY_TIME or search.sortOrder ~= ZO_SORT_ORDER_DOWN then
    theirs.kept = false
  end
end

-- After the engine's ExecuteTradingHouseSearch: a request went out.
local function OnExecuted(page, field, up, same)
  if not same then
    local unfiltered, noRange = ReadFilters()
    local kind = TradingHouse.OTHER
    if expect == TradingHouse.STORE and unfiltered then
      kind = TradingHouse.STORE
    elseif expect == TradingHouse.ITEM then
      kind = TradingHouse.ITEM
    end
    s.id, s.kind, s.link = s.id + 1, kind, kind == TradingHouse.ITEM and expectLink or nil
    s.plain = (kind == TradingHouse.ITEM and noRange) or (kind ~= TradingHouse.ITEM and unfiltered)
    expect, expectLink = nil, nil
  elseif field ~= s.field or up ~= s.up then
    s.id, s.kind = s.id + 1, TradingHouse.OTHER      -- (the same filters in another order: other pages)
  end
  s.field, s.up, s.awaiting, ownPage = field, up, true, false
  if s.kind ~= TradingHouse.STORE then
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

local function OnListFilled()
  local search = TRADING_HOUSE_SEARCH
  local state = search:GetSearchState()
  if state == TRADING_HOUSE_SEARCH_STATE_NONE then
    local dropped = DropAsk()
    if s.awaiting or expect or dropped then
      s.awaiting, expect, expectLink = false, nil, nil
      Signal.Emit("search failed", s.id, "given up")
    end
  elseif state == TRADING_HOUSE_SEARCH_STATE_COMPLETE and s.awaiting then
    s.awaiting = false
    s.page, s.more, s.slots, s.cameAt = search:GetPage(), search:HasNextPage() == true, search:GetNumItemsOnPage(), Clock.Seconds()
    Signal.Emit("page came", s.id, s.page, s.slots, s.more)
  end
end

local function Fill(record, link, stack, price, secondsLeft, seller, id, since, quality, name)
  record.live, record.guildId, record.guildName, record.link, record.stack, record.price = true, guildId, guildName, link, stack, price
  record.ends, record.seller, record.id, record.quality, record.name = since + secondsLeft, seller, id, quality, name
end

local function FillFromData(record, itemData)
  Fill(record, itemData.itemLink, itemData.stackCount, itemData.purchasePrice, itemData.timeRemaining, itemData.sellerName,
    Key(itemData.itemUniqueId), s.cameAt, itemData.displayQuality, itemData.name)
end

local function OnPendingBySlot(slot)
  local results = Results()
  local itemData = results and slot and results.searchResultItemDataList[slot]
  pending.live = false
  if itemData and not itemData.isGuildSpecificItem then
    FillFromData(pending, itemData)
  end
end

-- The listing of that id on the page the results list holds, or nothing.
local function OnPage(key)
  local results = Results()
  if results then
    for _, itemData in pairs(results.searchResultItemDataList) do
      if Key(itemData.itemUniqueId) == key then
        return itemData
      end
    end
  end
  return nil
end

local function OnPendingById(id, price)
  pending.live = false
  if buying.live then
    Fill(pending, buying.link, buying.stack, price, buying.secondsLeft, buying.seller, Key(id), Clock.Seconds(),
      buying.quality, buying.name)
    return
  end
  local itemData = OnPage(Key(id))
  if itemData then
    FillFromData(pending, itemData)
  else
    Log.Add("buy", "a purchase was made pending by a listing's id that the page on show does not hold: it cannot be booked")
  end
end

local function OnPendingCleared()
  pending.live = false
end

local function OnConfirmed()
  if not pending.live then
    return
  end
  if sent.live then
    Log.Add("buy", "a purchase was confirmed while the one before it was not answered: the answer books the later")
  end
  Fill(sent, pending.link, pending.stack, pending.price, 0, pending.seller, pending.id, pending.ends, pending.quality,
    pending.name)
  sent.guildId, sent.guildName, sent.held = pending.guildId, pending.guildName, true
end

local function OnPostRequested(bag, slot, quantity, price)
  posting.live, posting.guildId, posting.link = true, guildId, GetItemLink(bag, slot)
  posting.stack, posting.price = quantity, price
  posting.quality, posting.name = GetItemDisplayQuality(bag, slot), GetItemName(bag, slot)
end

local function OnResponse(responseType, result)
  local ok = result == TRADING_HOUSE_RESULT_SUCCESS
  if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING then
    if not ok and s.awaiting then
      s.awaiting = false
      Signal.Emit("search failed", s.id, "refused")
    end
  elseif responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING then
    if sent.live then
      sent.live = false
      Signal.Emit("purchase answered", ok, sent.guildId, sent.link, sent.stack, sent.price, sent.ends, sent.seller, sent.id,
        sent.quality, sent.name, sent.guildName, TradingHouse.Refusal(result))
    else
      Log.Add("buy", "a purchase was answered and no listing was known to be pending: not booked")
    end
  elseif responseType == TRADING_HOUSE_RESULT_POST_PENDING then
    if ok and posting.live then
      Signal.Emit("listing posted", posting.guildId, posting.link, posting.stack, posting.price, posting.quality, posting.name)
    end
    posting.live = false
  elseif ok and guildId and (responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING
      or responseType == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING) then
    Signal.Emit("own listings came", guildId, GetNumTradingHouseListings())
  end
end

local function OnTimeout(responseType)
  if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING and s.awaiting then
    s.awaiting = false
    Signal.Emit("search failed", s.id, "timed out")
  elseif responseType == TRADING_HOUSE_RESULT_PURCHASE_PENDING and sent.live and sent.held then
    sent.held = false
    Signal.Emit("purchase given up", sent.id)
  end
end

-- Places the hooks, once, when the game's trader screen is there. True once they are placed.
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
  Events.Hook(_G, "SetPendingItemPurchase", "trader: a purchase pending by slot", OnPendingBySlot)
  Events.Hook(_G, "SetPendingItemPurchaseByItemUniqueId", "trader: a purchase pending by id", OnPendingById)
  Events.Hook(_G, "ClearPendingItemPurchase", "trader: the pending purchase cleared", OnPendingCleared)
  Events.Hook(_G, "ConfirmPendingItemPurchase", "trader: a purchase confirmed", OnConfirmed)
  Events.Hook(_G, "RequestPostItemOnTradingHouse", "trader: a listing posted", OnPostRequested)
  attached = true
  return true
end

local function Leave()
  local was = guildId
  if not was then
    return
  end
  DropAsk()
  GiveOrderBack()
  sent.held = false
  guildId, guildName = nil, ""
  s.id, s.kind, s.plain, s.awaiting, s.slots, s.more = s.id + 1, TradingHouse.OTHER, false, false, 0, false
  expect, expectLink, pending.live, posting.live = nil, nil, false, false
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
    Log.Add("capture", "the game's trader screen was not shown %s frames after a trader opened: this visit is not read", attachTries)
    return
  end
  local id, name = GetCurrentTradingHouseGuildDetails()
  if type(id) ~= "number" or id <= 0 then
    Log.Add("capture", "a trader opened and the game names no guild for it: this visit is not read")
    return
  end
  guildId, guildName = id, tostring(name or "")
  s.id, s.kind, s.plain, s.awaiting = s.id + 1, TradingHouse.OTHER, false, false
  Signal.Emit("trader opened", guildId, guildName)
end

local function OnOpened()
  attachTries, others, inside = 0, 0, true
  Enter()
end

local function OnClosed()
  inside = false
  Leave()
end

local function OnGuildChanged()
  if guildId and GetCurrentTradingHouseGuildDetails() ~= guildId then
    Leave()
    attachTries = 0
    Enter()
  end
end

Events.On(EVENT_OPEN_TRADING_HOUSE, "trader opened", OnOpened)
Events.On(EVENT_CLOSE_TRADING_HOUSE, "trader left", OnClosed)
Events.On(EVENT_TRADING_HOUSE_SELECTED_GUILD_CHANGED, "trader guild", OnGuildChanged)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, "trader answer", OnResponse)
Events.On(EVENT_TRADING_HOUSE_RESPONSE_TIMEOUT, "trader silence", OnTimeout)

TradingHouse.NO_GOLD, TradingHouse.GONE, TradingHouse.OTHER_REFUSAL = "not enough gold", "already gone", "other"

function TradingHouse.Refusal(result)
  if result == TRADING_HOUSE_RESULT_SUCCESS then
    return nil
  elseif result == TRADING_HOUSE_RESULT_CANT_AFFORD_BUYPRICE then
    return TradingHouse.NO_GOLD
  elseif result == TRADING_HOUSE_RESULT_ITEM_NOT_FOUND then
    return TradingHouse.GONE
  end
  return TradingHouse.OTHER_REFUSAL
end

function TradingHouse.Open()
  if guildId then
    return guildId, guildName
  end
  return nil
end

function TradingHouse.Member()
  return guildId ~= nil and IsPlayerInGuild(guildId) == true
end

function TradingHouse.Search()
  return s.id, s.kind, s.plain, s.page, s.more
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
    itemData.sellerName, itemData.timeRemaining, Key(itemData.itemUniqueId), false, itemData.currencyType
end

function TradingHouse.Cooldown()
  return GetTradingHouseCooldownRemaining()
end

function TradingHouse.Free()
  return guildId ~= nil and attached and TRADING_HOUSE_SEARCH:CanDoCommonOperation() == true
end

function TradingHouse.SearchStore(clear)
  if not guildId or not attached then
    return false, "no trader"
  end
  local search = TRADING_HOUSE_SEARCH
  asking = true
  if not ReadFilters() and clear then
    GAMEPAD_TRADING_HOUSE_BROWSE:ResetSearch()
  end
  if not ReadFilters() then
    asking = false
    return false, "filters"
  end
  if not theirs.kept then
    theirs.kept, theirs.field, theirs.up = true, search.sortField, search.sortOrder
  end
  SetOrder(TRADING_HOUSE_SORT_EXPIRY_TIME, ZO_SORT_ORDER_DOWN)
  expect, expectLink = TradingHouse.STORE, nil
  TRADING_HOUSE_GAMEPAD:EnterBrowseResults()
  asking = false
  return true
end

function TradingHouse.SearchItem(link)
  if not guildId or not attached or type(link) ~= "string" then
    return false
  end
  GiveOrderBack()
  asking = true
  expect, expectLink = TradingHouse.ITEM, link
  TRADING_HOUSE_SEARCH:LoadSearchItem(link)
  TRADING_HOUSE_GAMEPAD:EnterBrowseResults()
  asking = false
  return true
end

function TradingHouse.KeepFilters()
  if not guildId or not attached then
    return nil
  end
  return { filters = TRADING_HOUSE_SEARCH:CreateSearchTable(), guildId = guildId, search = s.id }
end

function TradingHouse.PutFiltersBack(kept)
  if not guildId or not attached or type(kept) ~= "table" or kept.guildId ~= guildId
      or (s.id ~= kept.search and s.kind ~= TradingHouse.ITEM) then
    return false
  end
  TRADING_HOUSE_SEARCH:LoadSearchTable(kept.filters)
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
  search:DoSearch()
  asking = false
  return true
end

function TradingHouse.Buy(id, price, link, stack, secondsLeft, seller, quality, name)
  if not TradingHouse.Free() then
    return false, "busy"
  end
  if sent.live and sent.held then
    return false, "unanswered"
  end
  local id64 = type(id) == "string" and StringToId64(id) or id
  buying.live, buying.link, buying.stack, buying.secondsLeft, buying.seller = true, link, stack, secondsLeft, seller
  buying.quality, buying.name = quality, name
  ClearPendingItemPurchase()
  SetPendingItemPurchaseByItemUniqueId(id64, price)
  buying.live = false
  if not pending.live then
    return false, "not pending"
  end
  ConfirmPendingItemPurchase()
  return true
end

function TradingHouse.OwnListing(i)
  local _, name, quality, stack, _, secondsLeft, price = GetTradingHouseListingItemInfo(i)
  local link = GetTradingHouseListingItemLink(i)
  if type(link) ~= "string" or link == "" or type(stack) ~= "number" or stack < 1 then
    return nil
  end
  return link, stack, price, secondsLeft, quality, name
end

function TradingHouse.Keep()
  local _, _, brings = GetTradingHousePostPriceInfo(KEEP_PROBE)
  if type(brings) ~= "number" or brings <= 0 or brings > KEEP_PROBE then
    return nil
  end
  return brings / KEEP_PROBE
end

GM.TradingHouse = TradingHouse
