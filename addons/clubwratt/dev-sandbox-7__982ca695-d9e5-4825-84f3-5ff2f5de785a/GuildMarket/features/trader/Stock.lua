-- TraderStock: the trader feature's hands on the game's own trader screen (its results list, its tabs, its
-- button groups, its footer). Everything of that screen the feature reads, sets or hears goes through here, and
-- every hook is a post-hook (Events.Hook): the game's call has run and returned before anything here acts.
--
-- The game makes its trader screen at the first trader opened; Stock.Attach() places the hooks and the buttons
-- then, once (the feature calls it as "trader opened" is heard). Until then every reader answers nothing.
--
--   Stock.Attach() -> true or false   the hooks and buttons are placed (now or before)
--   Stock.Buttons(where, specs)       buttons for one of the game's own groups, added to it at Attach: where is
--                                     "results" (the search results), "sell" or "listings" (those tabs). A spec:
--                                     { button = a word of Input.BUTTONS, name = text or function, shown =
--                                     function, run = function, off = function }, each entered through Guard. A
--                                     button whose keybind the game's own buttons hold is left out, with one
--                                     line. `shown` hides a button that still holds its keybind on the strip;
--                                     `off` (true) keeps it out of the group altogether, so another's button may
--                                     take that keybind meanwhile
--   Stock.Regroup(where)              asks each button's `off` again and puts the group together anew (the group
--                                     is off the strip for the moment it is changed); also done as the cover goes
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
--   Stock.Footer(header, value, here) texts in the game's footer beside the guild's name: a pair of a header and
--                                     its value to the left of it, laid as the game's own pair; a line under it.
--                                     Labels are made at the first call
--   Stock.OnFooter(fn)                fn() after the game has written the guild's name into its footer
--   Stock.Cover(take, again)          the cover of the host "trader" (Shell.Host): puts the trader's own screen
--                                     out of sight and out of the pad's and the strip's way, recording with
--                                     take(undo, value) what gives each thing back. `again()` lays the tooltip
--                                     of the add-on's screen out again (below)
--   Stock.Covered()                   true from the cover to its giving back
--
-- The cover. It makes the active list inactive (the results, or the tab's own list), takes the tabs off the
-- shoulders, stops the screen following the stick on the Sell tab, clears the tab's own tooltip, gives back a
-- lock already held, and puts six controls out of sight: the screen, its header, the tab's own list, the results,
-- the two backgrounds. The header and the tab's list are hidden by their own flags, since the game's own unlock
-- after a request asks each its own IsHidden before it makes the tabs and the list active again. Each is
-- given back by its undo; a list is made active again, and the tabs and the stick taken up again, only while the
-- trader's scene is still shown (as it hides, its input is the game's own to end). The list given back is the one
-- he had before the cover, the results only where they were it: the pages a scan read under the cover were never
-- his to back out of.
--
-- While covered, three things the game does to its own screen are put back after its call (the old add-on stood
-- in front of each with a pre-hook):
--   LockForInput              the screen locks itself as a request goes out, pushing an empty state onto the
--                             strip, which would take the add-on's buttons away: after it, the screen's own
--                             UnlockForInput pops that state again
--                             (the same is done with no cover while Stock.KeepOpen's function says so)
--   ActivateBrowseResults     a page that comes makes the results active, their buttons on the strip and their
--                             cursor on the stick: after it, the results' own Deactivate. The strip drops a button
--                             whose keybind a later one takes, so the results' buttons must never reach it under
--                             the add-on's: for as long as the cover lasts the results' own button group holds no
--                             button (its entries are set aside as the cover goes on, the list not active, and are
--                             the group's again before the list is made active)
--   UpdateItemSelectedTooltip a page that comes lays out or clears the results' tooltip, which is the tooltip
--                             beside the add-on's screen: after it, `again()` lays the screen's own out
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
local TradingHouse = GM.TradingHouse

local Stock = {}

local DEAL_R, DEAL_G, DEAL_B = 1, 0.84, 0.25
local FRAME_TEMPLATE = "ZO_GamepadWhiteOutlineHighlight"
local FRAME_INSET = 4
local FOOTER = "GuildMarket_TraderFooter"
local GROUPS = { results = "GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS", sell = "GAMEPAD_TRADING_HOUSE_SELL",
  listings = "GAMEPAD_TRADING_HOUSE_LISTINGS" }

local attached = false
local mine = {}                 -- by group: the add-on's buttons for it, { spec, descriptor }, in the order given
local isMine = {}               -- by descriptor: true for the add-on's own
local onRow, onFooter, onLeft, keepOpen, words = nil, nil, nil, nil, nil
local wording = false           -- inside the add-on's own writing of the results' empty text
local covered, layAgain = false, nil
local givingBack = false        -- the results made inactive again after a late page of the add-on's own
local footer = nil              -- { header, value, here }; false where the labels could not be made
local aside, asideCount = {}, 0 -- the results' own buttons, while the cover lasts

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

-- Puts the add-on's buttons of one of the game's own groups into it anew: each but those whose spec says it is
-- off now, and those whose keybind the game's own buttons hold. The group is off the strip while it is changed,
-- where it is on it. Under the cover the results' group is set aside and left alone.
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
    local spec, descriptor = list[i].spec, list[i].descriptor
    if taken[descriptor.keybind] then
      if not list[i].said then
        list[i].said = true
        Log.Add("trader", "the game's %s hold %s already: the add-on's button is left out", where, tostring(descriptor.keybind))
      end
    elseif not (spec.off and spec.off() == true) then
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

local function AfterLock(trader)
  if trader.lockedForInput and (covered or (keepOpen and keepOpen() == true)) then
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
    local kind, seconds = TradingHouse.Unawaited()
    givingBack = true
    trader:DeactivateBrowseResults()
    givingBack = false
    Log.Add("trader", "a page of the add-on's own %s (page %s) came %.1f s after what asked for it ended, with nothing "
      .. "awaiting it: not read, and the %s tab's own list given back", kind == TradingHouse.ITEM and "search of an item"
      or kind == TradingHouse.STORE and "search of the whole store" or "page-turning of his search", select(4, TradingHouse.Search()) + 1, seconds, tostring(TradingHouse.Tab()))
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

local function AfterFooter()
  if onFooter then
    onFooter()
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
  Events.Hook(trader, "ActivateBrowseResults", "trader: the results made active", AfterActivate)
  Events.Hook(results, "UpdateItemSelectedTooltip", "trader: the results' tooltip", AfterTooltip)
  Events.Hook(results, "Deactivate", "trader: the results made inactive", AfterDeactivate)
  Events.Hook(results, "SetEmptyText", "trader: the results' empty text", Word)
  Events.Hook(trader, "RefreshGuildNameFooter", "trader: the footer's guild name", AfterFooter)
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
    mine[where][#mine[where] + 1] = { spec = specs[i], descriptor = descriptor }
  end
  Regroup(where)
end

function Stock.Regroup(where)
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

function Stock.OnFooter(fn)
  onFooter = fn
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

-- One pair laid out as the game's own is (zo_guildnamefooter_gamepad.xml): the value, and its header 10 to its
-- left, 4 higher, in the game's header style; the pair stands 40 to the left of `right`.
local function Pair(host, name, right)
  local value = CreateControl(FOOTER .. "Value" .. name, host, CT_LABEL)
  value:SetFont("ZoFontGamepad42")
  value:SetAnchor(BOTTOMRIGHT, right, BOTTOMLEFT, -40, 4)
  local header = CreateControl(FOOTER .. "Header" .. name, host, CT_LABEL)
  header:SetFont("ZoFontGamepad27")
  Controls.Color(header, "normal")
  header:SetAnchor(BOTTOMRIGHT, value, BOTTOMLEFT, -10, -4)
  return header, value
end

-- The labels: a pair to the left of the game's "GUILD" label, and the line under the guild's name, one line,
-- right-aligned.
local function MakeFooter()
  local host = ZO_Gamepad_GuildNameFooter
  local gameLabel = host and host:GetNamedChild("GuildNameLabel")
  if not gameLabel then
    Log.Add("trader", "the game's footer is not as expected: nothing is written beside the guild's name")
    return false
  end
  local header, value = Pair(host, "", gameLabel)
  local here = CreateControl(FOOTER .. "Here", host, CT_LABEL)
  here:SetFont("ZoFontGamepad27")
  Controls.Color(here, "normal")
  here:SetAnchor(TOPRIGHT, host:GetNamedChild("GuildName") or gameLabel, BOTTOMRIGHT, 0, 2)
  here:SetWidth(900)
  here:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
  here:SetMaxLineCount(1)
  here:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
  return { header = header, value = value, here = here }
end

function Stock.Footer(header, value, here)
  if footer == nil then
    footer = MakeFooter()
  end
  if footer then
    footer.header:SetText(header)
    footer.value:SetText(value)
    footer.here:SetText(here)
  end
end

local function Uncovered()
  covered, layAgain = false, nil
end

local function ShowAgain(control)
  control:SetHidden(false)
end

local function HeaderBack(trader)
  if Shown() then
    ZO_GamepadGenericHeader_Activate(trader.header)
  end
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

local function Hide(take, control)
  if control and not control:IsHidden() then
    control:SetHidden(true)
    take(ShowAgain, control)
  end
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
  GroupAside(results.keybindStripDescriptor)
  take(GroupBack, results.keybindStripDescriptor)
  local tabBar = trader.header and trader.header.tabBar
  if type(tabBar) == "table" and tabBar.active then
    ZO_GamepadGenericHeader_Deactivate(trader.header)
    take(HeaderBack, trader)
  end
  if trader:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_SELL and DIRECTIONAL_INPUT:IsListening(trader) then
    DIRECTIONAL_INPUT:Deactivate(trader)
    take(StickBack, trader)
  end
  Hide(take, trader.control)
  Hide(take, trader.header)
  Hide(take, type(trader.currentListObject) == "table" and trader.currentListObject.control or nil)
  Hide(take, results.control)
  Hide(take, ZO_SharedGamepadNavQuadrant_1_Background)
  Hide(take, ZO_SharedGamepadNavQuadrant_2_3_Background)
  covered, layAgain = true, again
  take(Uncovered)
end

function Stock.Covered()
  return covered
end

GM.TraderStock = Stock
