-- TraderStock: the trader feature's hands on the game's own trader screen (its results list, its tabs, its
-- button groups). Everything of that screen the feature reads, sets or hears goes through here, and
-- every hook is a post-hook (Events.Hook): the game's call has run and returned before anything here acts.
--
-- The game makes its trader screen at the first trader opened; Stock.Attach() places the hooks and the buttons
-- then, once (the feature calls it as "trader opened" is heard). Until then every reader answers nothing.
--
--   Stock.Attach() -> true or false   the hooks and buttons are placed (now or before)
--   Stock.Buttons(where, specs)       buttons for one of the game's own groups, added to it at Attach: where is
--                                     "results" (the search results), "sell" or "listings" (those tabs). A spec:
--                                     { button = a word of Input.BUTTONS, name = text or function, shown =
--                                     function, run = function }, each entered through Guard. A button whose
--                                     keybind the game's own buttons hold is left out, with one line. `shown`
--                                     hides a button, which still holds its keybind on the strip. With `takes =
--                                     true` the button takes its keybind over: whatever button of the group holds
--                                     that keybind (told by the keybind alone, never by its words) is taken out
--                                     of the group, with one line naming it, and stays out until the UI loads
--                                     again
--   Stock.Refresh()                   the results' buttons ask their names and showing again
--   Stock.Rows(fn)                    fn(control, slot, link, stack, price) after the game has set a results row
--                                     up: the slot and the listing it was set up for
--   Stock.Frame(control, on)          the gold outline round a results row, in sight or not
--   Stock.Mark(control, text)         text after the row's name, and the row's two prices in the deal colour
--   Stock.Redraw()                    the game sets the rows in sight up again (each passes Stock.Rows' fn)
--   Stock.ResultsUp()                 the results list is active: its buttons are on the strip, its cursor moves
--   Stock.OnLeft(fn)                  fn() after the results list was made inactive by anything but the cover:
--                                     the player backed out of the results, or a new search began
--   Stock.Cursor() -> slot, link      the listing under the results' cursor; nothing with none
--   Stock.Select(slot)                the results' cursor to that slot, scrolled into view
--   Stock.SellItem(), Stock.ListedItem() -> link   the item under the cursor of the Sell tab, of the Listings tab
--   Stock.Words(fn)                   fn() -> text or nothing: the add-on's words for the place where the results
--                                     list has no row. Wherever the game writes its own there (a search goes
--                                     out, a search ends empty) the add-on's are written after it, while fn
--                                     gives any; Stock.Words() with no function writes them now
--   Stock.KeepOpen(fn)                fn() -> true while the add-on turns the trader's pages with the results in
--                                     sight (a scan, Find Deals): the screen's lock for a request is then given
--                                     back after the game's call, as under the cover, so the results' buttons
--                                     (the add-on's Stop among them) and the game's Back stay on the strip
--   Stock.Cover(take, again)          the cover of the host "trader" (Shell.Host): puts the trader's own screen
--                                     out of sight and out of the pad's and the strip's way, recording with
--                                     take(undo, value) what gives each thing back. `again()` lays the tooltip
--                                     of the add-on's screen out again (below)
--   Stock.Covered()                   true from the cover to its giving back
--
-- The cover, of the shared pieces (ui/Cover) and the trader's own. It makes the active list inactive (the results,
-- or the tab's own list), takes the tabs off the shoulders, stops the screen following the stick on the Sell tab, clears the tab's own tooltip, gives back a
-- lock already held, and puts seven controls out of sight: the screen, its header, the header's search box, the
-- tab's own list, the results, the two backgrounds. The header and the tab's list are hidden by their own flags,
-- since the game's own unlock after a request asks each its own IsHidden before it makes the tabs and the list
-- active again. Each is
-- given back by its undo; a list is made active again, and the tabs and the stick taken up again, only while the
-- trader's scene is still shown (as it hides, its input is the game's own to end). The list given back is the one
-- he had before the cover, the results only where they were it: the pages a scan read under the cover were never
-- his to back out of.
--
-- The results' selection is unheard while the cover lasts: their scroll list's selection callback is set aside and
-- put back, as it was, before the list is given back. The list still selects and scrolls (its highlight's template
-- keeps its selections on, zo_scrolltemplates.lua:779-785; with neither, a page's Activate would scroll to an index
-- never set and throw, :2834-2836, :1873) and calls no callback (:1719-1720). Every page that comes makes the
-- results active (tradinghouse_browseresults_gamepad.lua:200-237), and their Activate puts the cursor on the page's
-- first row, whose OnSelectionChanged lays the game's tooltip of it (:146-163) in the right tooltip, the one beside
-- the add-on's screen; the Deactivate after it (below) took the cursor off again and cleared it. Unseen (the
-- add-on's card was laid over it in the same call), each page so cost one layout of the game's and two of the
-- add-on's card, about 0.16 MB of the pool apiece (skill eso-addon-memory): the first inside the door "trader: the
-- results' tooltip" (the console's largest at traders, +21.36 MB in 124 entries over a session, 129375), the second
-- inside "trader: the results made active"; and each OnSelectionChanged drew the rows again (zo_sortfilterlist.lua:
-- 268-271). Unheard, a page lays nothing and the card stands. Nothing of the add-on's needs the callback under the
-- cover: Find Deals and the detours end or hide as the add-on's screen goes up.
--
-- The search box is put out of sight by its own control too, where it is in sight: on the Sell tab alone, the game
-- showing it as that tab is turned to and hiding it on the others (tradinghouse_gamepad.lua:370-380, :536-543).
-- Whether the trader has a search to enter is read from that control's own flag (IsTextSearchEntryHidden, :181-187),
-- by the game's RequestEnterHeader (:250) and by another add-on's way into a search (Jump to Search, on right on the
-- D-pad while the trader's scene shows, which it still does under the cover). With the flag left as it was, right
-- on a Market row over the Sell tab also put the hidden trader into its search header, its Select and Back on the
-- strip over the Market's and its keyboard asked for (test/features/trader/jumptosearch_test.lua), as at the banks
-- (features/lookup/Bank). It is given back in sight on the tab it was hidden on: the tab under the cover is the one
-- he left, since the cover holds the tabs (their shoulders off, the header hidden by its own flag so the game's
-- unlock leaves them off: :581-583) and the tab's list and buttons, and the add-on turns no tab of the trader's
-- while its screen is up.
--
-- While covered, three things the game does to its own screen are put back after its call (the old add-on stood
-- in front of each with a pre-hook):
--   LockForInput              the screen locks itself as a request goes out, pushing an empty state onto the
--                             strip, which would take the add-on's buttons away: after it, the screen's own
--                             UnlockForInput pops that state again
--                             (the same is done with no cover while Stock.KeepOpen's function says so).
--                             Emptying the strip and filling it again lays every button out anew: the filling
--                             alone made 10 KB of tables a time on his console (console.log 136043, "trader: the
--                             screen locked": 1.7 MB in 167 entries). The game locks twice a page, as a page is
--                             asked for and as it hears that the answer is awaited. So under the cover, where the
--                             lock changes nothing he sees, the flag the game's LockForInput asks first
--                             (tradinghouse_gamepad.lua:565) is set just before those calls and taken off right
--                             after them (Lend, Return): the game finds its screen locked and leaves the strip as
--                             it is. It is never left set past them: the game's unlock would then take a state off
--                             the strip that nobody put on. A search the add-on begins (SearchStore, SearchItem)
--                             still locks once as it is asked for
--   ActivateBrowseResults     a page that comes makes the results active, their buttons on the strip and their
--                             cursor on the stick: after it, the results' own Deactivate. The strip drops a button
--                             whose keybind a later one takes, so the results' buttons must never reach it under
--                             the add-on's: for as long as the cover lasts the results' own button group holds no
--                             button (its entries are set aside as the cover goes on, the list not active, and are
--                             the group's again before the list is made active)
--   UpdateItemSelectedTooltip a call of it lays out or clears the results' tooltip, which is the tooltip beside the
--                             add-on's screen: after it, `again()` lays the screen's own out. A page no longer
--                             reaches it (the selection is unheard, above); the results' own OnHiding and the
--                             preview call it directly
--
-- With no cover, a page of the add-on's own that lands after what asked for it ended (TradingHouse.Unawaited: he
-- backed out of a scan or a purchase's search) is put back the same way, on whatever tab he is: the game makes its results active (hidden on another tab), so his
-- stick and Back would go to them and one more Back would be needed (James, 20:41: "When I click back, it just
-- returns to the trader, and that's it"). After the game's ActivateBrowseResults, its own DeactivateBrowseResults
-- gives the tab's list back (tradinghouse_gamepad.lua:393-406), with one line. His own searches' pages are left as
-- the game shows them.
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log
local Events = GM.Events
local Controls = GM.Controls
local Input = GM.Input
local Cover = GM.Cover
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse

local Stock = {}

local DEAL_R, DEAL_G, DEAL_B = 1, 0.84, 0.25
local FRAME_TEMPLATE = "ZO_GamepadWhiteOutlineHighlight"
local FRAME_INSET = 4
local GROUPS = { results = "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS", sell = "GAMEPAD_TRADING_HOUSE_SELL",
  listings = "GAMEPAD_TRADING_HOUSE_LISTINGS" }

local attached = false
local mine = {}                 -- by group: the add-on's buttons for it, { descriptor, takes, said }, in the order given
local isMine = {}               -- by descriptor: true for the add-on's own
local onRow, onLeft, keepOpen, words = nil, nil, nil, nil
local wording = false           -- inside the add-on's own writing of the results' empty text
local covered, layAgain = false, nil
local kept = nil                -- the results' selection callback, set aside while the cover lasts (Unheard)
local givingBack = false        -- the results made inactive again after a late page of the add-on's own
local aside, asideCount = {}, 0 -- the results' own buttons, while the cover lasts
local lent = false              -- the screen's lock is set by Lend, for the game's next LockForInput alone

local function Trader()
  local trader = TRADING_HOUSE_GAMEPAD
  return type(trader) == "table" and trader or nil
end

local function Results()
  local results = GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS
  return type(results) == "table" and results or nil
end

-- Whether the trader's scene is shown and not on its way out.
local function Shown()
  local scene = TRADING_HOUSE_GAMEPAD_SCENE
  return type(scene) == "table" and scene:GetState() == SCENE_SHOWN
end

local function Descriptor(where, spec)
  local label = "the trader's " .. where .. ", " .. spec.button
  local descriptor = { keybind = Input.BUTTONS[spec.button], alignment = KEYBIND_STRIP_ALIGN_LEFT,
    callback = Guard.Wrap(label, spec.run) }
  if type(spec.name) == "function" then
    local named = Guard.Wrap(label .. ", its name", spec.name)
    descriptor.name = function()
      return named() or ""
    end
  else
    descriptor.name = spec.name
  end
  if spec.shown then
    local shown = Guard.Wrap(label .. ", its showing", spec.shown)
    descriptor.visible = function()
      return shown() == true
    end
  end
  return descriptor
end

-- An add-on's button that takes its keybind over (`takes`): each button of the group on that keybind that is not
-- the add-on's goes out of the group, off the strip until the UI loads again, with one line naming it.
local function Take(where, entry, group)
  local keybind = entry.descriptor.keybind
  for i = #group, 1, -1 do
    local each = group[i]
    if each.keybind == keybind and not isMine[each] then
      table.remove(group, i)
      Log.Add("trader T11", "the %s's button \"%s\" is off the strip: the add-on's %s holds its %s", where,
        type(each.name) == "string" and each.name or "(a " .. type(each.name) .. ")", tostring(entry.descriptor.name),
        keybind)
    end
  end
end

-- Puts the add-on's buttons of one of the game's own groups into it anew: each but those whose keybind the game's
-- own buttons hold, unless it takes the keybind over. The group is off the strip while it is changed, where it is on it. Under the cover the results'
-- group is set aside and left alone.
local function Regroup(where)
  local owner = rawget(_G, GROUPS[where])
  local group = type(owner) == "table" and owner.keybindStripDescriptor or nil
  local list = mine[where]
  if not attached or not list or type(group) ~= "table" or (covered and where == "results") then
    return
  end
  local onStrip = KEYBIND_STRIP:HasKeybindButtonGroup(group)
  if onStrip then
    KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
  end
  local taken = {}
  for i = #group, 1, -1 do
    if isMine[group[i]] then
      table.remove(group, i)
    elseif group[i].keybind then
      taken[group[i].keybind] = true
    end
  end
  for i = 1, #list do
    local entry = list[i]
    local descriptor = entry.descriptor
    if entry.takes then
      Take(where, entry, group)
      taken[descriptor.keybind] = true
      group[#group + 1] = descriptor
    elseif taken[descriptor.keybind] then
      if not entry.said then
        entry.said = true
        Log.Add("trader T07", "the game's %s hold %s already: the add-on's button is left out", where, tostring(descriptor.keybind))
      end
    else
      taken[descriptor.keybind] = true
      group[#group + 1] = descriptor
    end
  end
  if onStrip then
    KEYBIND_STRIP:AddKeybindButtonGroup(group)
  end
end

local function AfterRow(_, control, itemData)
  if onRow and control and itemData and itemData.slotIndex then
    onRow(control, itemData.slotIndex, itemData.itemLink, itemData.stackCount, itemData.purchasePrice)
  end
end

local function Lend()
  local trader = Trader()
  if covered and trader and not trader.lockedForInput then
    trader.lockedForInput, lent = true, true
  end
end

local function Return()
  if lent then
    Trader().lockedForInput, lent = false, false
  end
end

local function AfterLock(trader)
  if lent then
    Return()
  elseif trader.lockedForInput and (covered or (keepOpen and keepOpen() == true)) then
    trader:UnlockForInput()
  end
end

local function Word()
  local results = Results()
  local text = attached and results and words and words() or nil
  if text and not wording then
    wording = true
    results:SetEmptyText(text)
    wording = false
  end
end

local function AfterActivate(trader)
  local results = Results()
  if covered and results then
    results:Deactivate()
  elseif results and TradingHouse.Unawaited() then
    givingBack = true
    trader:DeactivateBrowseResults()
    givingBack = false
  end
end

local function AfterDeactivate()
  if not covered and not givingBack and onLeft then
    onLeft()
  end
end

local function AfterTooltip()
  if covered and layAgain then
    layAgain()
  end
end

function Stock.Attach()
  if attached then
    return true
  end
  local trader, results = Trader(), Results()
  if not trader or not results or type(results.keybindStripDescriptor) ~= "table" or type(results.SetupResultItemRow) ~= "function" then
    return false
  end
  attached = true
  Events.Hook(results, "SetupResultItemRow", "trader: a results row set up", AfterRow)
  Events.Hook(trader, "LockForInput", "trader: the screen locked", AfterLock)
  -- (the line before the game tells its screen that an answer is awaited: tradinghouse_shared.lua:240-243)
  Events.Hook(TRADING_HOUSE_SEARCH, "SetAwaitingResponseType", "trader: an answer awaited", Lend)
  Events.Hook(trader, "ActivateBrowseResults", "trader: the results made active", AfterActivate)
  Events.Hook(results, "UpdateItemSelectedTooltip", "trader: the results' tooltip", AfterTooltip)
  Events.Hook(results, "Deactivate", "trader: the results made inactive", AfterDeactivate)
  Events.Hook(results, "SetEmptyText", "trader: the results' empty text", Word)
  for where in pairs(mine) do
    Regroup(where)
  end
  return true
end

function Stock.Buttons(where, specs)
  if not GROUPS[where] then
    error("Stock.Buttons: no group \"" .. tostring(where) .. "\"", 2)
  end
  mine[where] = mine[where] or {}
  for i = 1, #specs do
    local descriptor = Descriptor(where, specs[i])
    isMine[descriptor] = true
    mine[where][#mine[where] + 1] = { descriptor = descriptor, takes = specs[i].takes }
  end
  Regroup(where)
end

function Stock.Refresh()
  local results = Results()
  if attached and results and results:IsActive() then
    KEYBIND_STRIP:UpdateKeybindButtonGroup(results.keybindStripDescriptor)
  end
end

function Stock.Rows(fn)
  onRow = fn
end

function Stock.OnLeft(fn)
  onLeft = fn
end

function Stock.Frame(control, on)
  local frame = control.guildMarketFrame
  if frame == nil and on then
    frame = Controls.Make(control:GetName() .. "GuildMarketDeal", control, FRAME_TEMPLATE)
    frame:ClearAnchors()
    frame:SetAnchor(TOPLEFT, control, TOPLEFT, FRAME_INSET, FRAME_INSET)
    frame:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -FRAME_INSET, -FRAME_INSET)
    frame:SetEdgeColor(DEAL_R, DEAL_G, DEAL_B, 1)
    control.guildMarketFrame = frame
  end
  if frame then
    frame:SetHidden(not on)
  end
end

function Stock.Mark(control, text)
  local name = control.nameLabel
  if name then
    name:SetText(tostring(name:GetText() or "") .. "  " .. text)
  end
  if control.unitPriceLabel then
    control.unitPriceLabel:SetColor(DEAL_R, DEAL_G, DEAL_B, 1)
  end
  if control.priceLabel then
    control.priceLabel:SetColor(DEAL_R, DEAL_G, DEAL_B, 1)
  end
end

function Stock.Redraw()
  local results = Results()
  if attached and results then
    results:RefreshVisible()
  end
end

function Stock.ResultsUp()
  local results = Results()
  return attached and results ~= nil and results:IsActive() == true
end

function Stock.Cursor()
  local results = Results()
  local data = attached and results and results:GetSelectedData() or nil
  if type(data) ~= "table" or data.isGuildSpecificItem or type(data.itemLink) ~= "string" or data.itemLink == "" then
    return nil
  end
  return data.slotIndex, data.itemLink
end

function Stock.Select(slot)
  local results = Results()
  local data = attached and results and results.searchResultItemDataList[slot] or nil
  if data then
    ZO_ScrollList_SelectDataAndScrollIntoView(results.list, data, nil, true)
  end
end

local function Target(global)
  local tab = rawget(_G, global)
  local list = type(tab) == "table" and tab.itemList or nil
  return type(list) == "table" and list:GetTargetData() or nil
end

function Stock.SellItem()
  local data = Target(GROUPS.sell)
  if not data then
    return nil
  end
  local bag, index = ZO_Inventory_GetBagAndIndex(data)
  local link = bag and index and GetItemLink(bag, index) or nil
  return type(link) == "string" and link ~= "" and link or nil
end

function Stock.ListedItem()
  local data = Target(GROUPS.listings)
  local link = type(data) == "table" and data.itemLink or nil
  return type(link) == "string" and link ~= "" and link or nil
end

function Stock.Words(fn)
  if fn then
    words = fn
  else
    Word()
  end
end

function Stock.KeepOpen(fn)
  keepOpen = fn
end

local function Uncovered()
  Return()
  covered, layAgain = false, nil
end

local function StickBack(trader)
  if Shown() and trader:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_SELL and not DIRECTIONAL_INPUT:IsListening(trader) then
    DIRECTIONAL_INPUT:Activate(trader, trader.control)
  end
end

-- The list made inactive by the cover is active again.
local function ListBack(list)
  local results = Results()
  if not Shown() or not results then
    return
  end
  if list == results then
    if not results:IsActive() then
      results:Activate()
    end
    return
  end
  list:Activate()
  if type(list.UpdateItemSelectedTooltip) == "function" and type(list.itemList) == "table" then
    list:UpdateItemSelectedTooltip(list.itemList:GetTargetData())
  end
end

-- The results' selection unheard, and heard again: the scroll list still selects (its highlight's template keeps
-- its selections on, zo_scrolltemplates.lua:779-785, so its index and its scroll stand) but calls no callback
-- (:1719-1720), the game's own put back as it was (zo_sortfilterlist_gamepad.lua:15).
local function Unheard(list)
  kept, list.selectionCallback = list.selectionCallback, nil
end

local function Heard(list)
  list.selectionCallback, kept = kept, nil
end

-- The results' button group emptied in place, and filled again: the game holds the one table.
local function GroupAside(group)
  asideCount = #group
  for i = asideCount, 1, -1 do
    aside[i], group[i] = group[i], nil
  end
end

local function GroupBack(group)
  for i = 1, asideCount do
    group[i], aside[i] = aside[i], nil
  end
  asideCount = 0
  Regroup("results")
end

function Stock.Cover(take, again)
  local trader, results = Trader(), Results()
  if not attached or not trader or not results then
    error("the game's trader screen is not made: the add-on's screen cannot sit inside it", 2)
  end
  if trader.lockedForInput then
    trader:UnlockForInput()
  end
  local list = results:IsActive() and results or trader.currentListObject
  if type(list) == "table" then
    list:Deactivate()
    take(ListBack, list)
    if list ~= results and type(list.itemList) == "table" then
      GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    end
  end
  Unheard(results.list)
  take(Heard, results.list)
  GroupAside(results.keybindStripDescriptor)
  take(GroupBack, results.keybindStripDescriptor)
  Cover.Header(take, TRADING_HOUSE_GAMEPAD_SCENE, trader.header)
  if trader:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_SELL and DIRECTIONAL_INPUT:IsListening(trader) then
    DIRECTIONAL_INPUT:Deactivate(trader)
    take(StickBack, trader)
  end
  Cover.Hide(take, trader.control)
  Cover.Hide(take, trader.header)
  Cover.Hide(take, trader.textSearchHeaderControl)
  Cover.Hide(take, type(trader.currentListObject) == "table" and trader.currentListObject.control or nil)
  Cover.Hide(take, results.control)
  Cover.Hide(take, ZO_SharedGamepadNavQuadrant_1_Background)
  Cover.Hide(take, ZO_SharedGamepadNavQuadrant_2_3_Background)
  covered, layAgain = true, again
  take(Uncovered)
end

function Stock.Covered()
  return covered
end

Signal.On(TradingHouse.ASKING, function(on)
  if on then
    Lend()
  else
    Return()
  end
end)

GM.TraderStock = Stock
