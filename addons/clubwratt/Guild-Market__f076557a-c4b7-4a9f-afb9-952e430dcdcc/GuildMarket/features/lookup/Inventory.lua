-- LookupInventory: the game's gamepad Inventory as a place the add-on's screen may sit inside, so the lookup's Market
-- opens on an item there with the Inventory still the scene on show (James, 2026-12-17: "Okay, go ahead and build
-- it", to the Market drawn over the Inventory as it already is at the trader and the bank).
--   the Inventory   GAMEPAD_INVENTORY in its scene "gamepad_inventory_root" (ZO_GamepadInventory,
--                   inventory/gamepad/gamepadinventory.lua): one parametric list screen with three lists, the
--                   categories, the items of one category and the Craft Bag (SwitchActiveList, :300-424), the
--                   Inventory and Craft Bag tabs in its header (:1866-1900)
--
-- Why inside: the Inventory asks the console for a save of the player's profile as it hides: in SwitchActiveList as
-- an item list is left, which its scene's hiding runs inside the call that hides it (:199-208, :313-317), and again
-- at its hidden (:214; libraries/utility/zo_platformutils.lua:79). Pushed over the Inventory from the lookup's press,
-- the first save ran inside the press and the pool rose with it: +4.49 to +11.85 MB a press, against +0.08 to +0.59
-- for the Market inside the bank and the guild bank (console.log 109860-109877: 67.46 MB, +11.85 MB in one press,
-- "Low Add-On memory: 79 MB/100 MB", the UI gone two frames later). Inside its scene the Inventory never hides.
--
--   LookupInventory.HOST, LookupInventory.SCENE   "inventory", "gamepad_inventory_root": the shell's host
--                                                 (Shell.Host), no priority over its scene's other listeners
--   LookupInventory.Groups() -> groups or nil     the groups of buttons its three lists put on the strip, once the
--                                                 game has made them (gamepadinventory.lua:642-896: the category
--                                                 list's, an item list's, the Craft Bag's). An item list's holds
--                                                 Square held, for the game's Preview, in sight on an item the game
--                                                 can preview and while a preview is on (:836-871)
--   LookupInventory.Busy(host) -> words or nil    why the Market may not sit inside the Inventory now; nil
--                                                 otherwise, and for any other host:
--                                                   its own list not on: its search box has the focus, or another
--                                                   tab of the header has it that cannot stand aside (below)
--                                                   the game's 3D preview of an item on show (its Square, or Preview
--                                                   Anywhere's entry in Actions): the preview stays the scene's
--
-- The cover, of the shared pieces (ui/Cover) and the Inventory's own. It changes nothing the game's code builds from:
-- no list made current, no keybind group made, no item's actions asked again, no header refreshed, since what the
-- game's code makes while an add-on's code is on the stack is untrusted for good (console-facts, "Closures born on
-- an addon stack are untrusted forever"): the item's actions (Use, Equip, Destroy), the lists' triggers and the
-- header's tabs are made by the game's own code and stay those it made. Taken as the screen comes up:
--   the screen's control, its search box (by its own control, so no way into the search is open while covered: the
--   game's RequestEnterHeader and Jump to Search's D-pad Right both read that control's flag,
--   zo_gamepadparametricscrolllistscreen.lua:426-428, :377-383) and the first quadrant's backdrop out of sight
--   (gamepadingamescenes.lua:863-872); every group of buttons off the strip, put back as it was (the Inventory's
--   own, the item's actions, the list's triggers, the header's tabs, the lookup's, any other add-on's); the current
--   list made inactive by its own Deactivate (no trigger group taken off and made anew, as DeactivateCurrentList and
--   ActivateCurrentList would: zo_gamepadparametricscrolllistscreen.lua:115-141, :189-202) and the screen taken off
--   the pad (it listens itself while a list is current, its search being a header focus: :119-122); the header's
--   tabs inactive; both tooltips cleared.
-- Given back while the scene shows, newest first: the tooltips laid by the Inventory's own layouts for the list in
-- use, the tabs, the screen on the pad, the list active, on the category list the selected item's id its keybinds
-- read (Selected), the strip's groups, the controls in sight; and the screen
-- marked dirty (MarkDirty, :265-272), so in the next frame its own OnUpdate, the handler the game set on its control
-- (:52-56, :72), lays its tooltips and asks the item's actions again on the game's own stack (:218-263). The list's
-- cursor is never moved: Back finds the same list, the same entry under the cursor.
--
-- All Inventories' tab of the Inventory (James, 2026-12-17: the Market there as on the Inventory's own lists). That
-- add-on steps the Inventory aside by the Inventory's own functions as its tab is entered: no list type, an empty
-- group for its buttons, the Craft Bag's list current but inactive, its search box hidden (all-inventories
-- src/game/Tab.lua:13-31), and puts its own list and search box inside the Inventory's control, its own buttons on
-- the strip and its own rows on the pad. Under the cover the shared pieces take what they take anywhere: the
-- Inventory's control out of sight (the tab's list and box with it), every group off the strip (the tab's among
-- them) and put back, the header's tabs inactive, both tooltips cleared. What only that add-on can take is asked of
-- it, by its interface from its API 2: AllInventories.TabUp() says its tab is the one shown, AllInventories.
-- StepAside() takes its rows and search off the pad and stops its tooltips and refreshes, and returns what gives them
-- back, the row's tooltips drawn again by its own code. Nothing of the Inventory's own is given back there (no list
-- made active, no tooltip of the Inventory's laid, no refresh asked): the Inventory stays as the tab left it. An All
-- Inventories without that interface keeps the card on its tab (Busy).
--
-- While covered the Inventory's own code still runs where the game calls it: a slot's update (its
-- SingleSlotInventoryUpdate listener, :124-143; the slot callback, :198) refreshes its categories and asks its
-- item's actions again, which with the list inactive set nothing (:1014-1037); a change of the visual layer
-- refreshes the categories (:62-68); its control's OnUpdate, the refresh after a change, waits for the control to be
-- in sight. Where such a refresh lays the Inventory's tooltips (UpdateCategoryLeftTooltip, UpdateItemLeftTooltip,
-- UpdateRightTooltip) the left one is cleared after it and the shell lays the screen's own beside it again
-- (Shell.Beside), as at the bank.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local Events = GM.Events
local Cover = GM.Cover
local Shell = GM.Shell
local Tooltips = GM.Tooltips

local LookupInventory = {}

LookupInventory.HOST = "inventory"
LookupInventory.SCENE = "gamepad_inventory_root"

local TOOLTIPS = { "UpdateCategoryLeftTooltip", "UpdateItemLeftTooltip", "UpdateRightTooltip" }

local covered = false           -- the Inventory under the cover now

local function Uncovered()
  covered = false
end

-- The Inventory's own tooltips for the list in use, as its showing of that list lays them (SwitchActiveList).
local function Lay(screen)
  local list = screen:GetCurrentList()
  local target = list and list:GetTargetData()
  if list == screen.craftBagList then
    screen:UpdateItemLeftTooltip(target)
    screen:LayoutCraftBagTooltip()
  elseif list == screen.categoryList or list == screen.vengeanceCategoryList then
    screen:UpdateCategoryLeftTooltip(target)
    screen:UpdateRightTooltip()
  else
    screen:UpdateItemLeftTooltip(target)
    screen:UpdateRightTooltip()
  end
end

-- The selected item's id on the category list, which its keybinds read ("More Actions", gamepadinventory.lua:679-681),
-- as the game sets it as that list comes up and as its header is left (:342, :972-977): a refresh of the list under
-- the cover sets it to none, the list being inactive (RefreshKeybinds, :944-950), and its OnUpdate sets it nowhere.
local function Selected(screen)
  local list = screen:GetCurrentList()
  if list and (list == screen.categoryList or list == screen.vengeanceCategoryList) then
    screen:SetSelectedItemUniqueId(screen:GenerateItemSlotData(list:GetTargetData()))
  end
end

-- All Inventories where its tab is the one shown and can stand aside (its API 2); nothing otherwise.
local function Tab()
  local other = rawget(_G, "AllInventories")
  if type(other) == "table" and type(other.TabUp) == "function" and type(other.StepAside) == "function" and other.TabUp() then
    return other
  end
  return nil
end

-- The cover over All Inventories' tab: the shared pieces, and that add-on's own standing aside.
local function TabCover(take, screen, scene, tab)
  local back = tab.StepAside()
  if back then
    take(Cover.While(scene, back))
  end
  Cover.Header(take, scene, screen.header)
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
end

local function InventoryCover(take)
  local screen, scene = rawget(_G, "GAMEPAD_INVENTORY"), rawget(_G, "GAMEPAD_INVENTORY_ROOT_SCENE")
  if type(screen) ~= "table" or not scene or type(screen.GetCurrentList) ~= "function" then
    error("the game's GAMEPAD_INVENTORY is not made: the add-on's screen cannot sit inside it", 2)
  end
  Cover.Hide(take, screen.control)
  Cover.Hide(take, screen.textSearchHeaderControl)
  Cover.Hide(take, rawget(_G, "ZO_SharedGamepadNavQuadrant_1_Background"))
  Cover.Strip(take, scene)
  local tab = Tab()
  if tab then
    TabCover(take, screen, scene, tab)
    covered = true
    take(Uncovered)
    return
  end
  take(Cover.While(scene, function() Selected(screen) end))
  local list = screen:GetCurrentList()
  if list and list:IsActive() then
    list:Deactivate()
    take(Cover.While(scene, function() list:Activate() end))
  end
  if DIRECTIONAL_INPUT:IsListening(screen) then
    DIRECTIONAL_INPUT:Deactivate(screen)
    take(Cover.While(scene, function() DIRECTIONAL_INPUT:Activate(screen, screen.control) end))
  end
  Cover.Header(take, scene, screen.header)
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
  Cover.Tooltip(take, scene, function() Lay(screen) end)
  take(Cover.While(scene, function() screen:MarkDirty() end))
  covered = true
  take(Uncovered)
end

Shell.Host(LookupInventory.HOST, { scene = LookupInventory.SCENE, cover = InventoryCover })

-- The entry the Inventory's left tooltip is of, for the price lines' stack (game/Tooltips, Selected): its own record,
-- set before each item tooltip it lays or laid with it (currentlySelectedData: gamepadinventory.lua:1480-1482,
-- :1773-1775, :1432-1435 as the header is left, before the list is on again), a category's naming no slot (:1133).
-- Not while All Inventories' tab is up, whose rows lay their own. The game's word is stale on a craft bag row
-- (Tooltips' header).
Tooltips.Selected("the inventory's", GAMEPAD_LEFT_TOOLTIP, function()
  local screen, scene = rawget(_G, "GAMEPAD_INVENTORY"), rawget(_G, "GAMEPAD_INVENTORY_ROOT_SCENE")
  local data = scene and scene:IsShowing() and not Tab() and screen.currentlySelectedData
  if data then
    return data.bagId, data.slotIndex
  end
end)

function LookupInventory.Groups()
  local screen = rawget(_G, "GAMEPAD_INVENTORY")
  if type(screen) ~= "table" or type(screen.itemFilterKeybindStripDescriptor) ~= "table" then
    return nil
  end
  return { screen.categoryListKeybindStripDescriptor, screen.itemFilterKeybindStripDescriptor,
    screen.craftBagKeybindStripDescriptor }
end

function LookupInventory.Busy(host)
  local screen = host == LookupInventory.HOST and rawget(_G, "GAMEPAD_INVENTORY")
  if type(screen) ~= "table" or type(screen.GetCurrentList) ~= "function" then
    return nil
  end
  local list = screen:GetCurrentList()
  if not (list and list:IsActive()) and not Tab() then
    return "the inventory's own list is not on (another tab or its search has it)"
  end
  local previewing = rawget(_G, "IsCurrentlyPreviewing")
  if previewing and previewing() then
    return "the game's preview of an item is on show in the inventory"
  end
  return nil
end

local function AfterTooltip()
  if covered then
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    Shell.Beside()
  end
end

Signal.On(Loop.LOADED, function()
  local screen = rawget(_G, "GAMEPAD_INVENTORY")
  if type(screen) ~= "table" then
    return
  end
  for i = 1, #TOOLTIPS do
    if type(screen[TOOLTIPS[i]]) == "function" then
      Events.Hook(screen, TOOLTIPS[i], "lookup: the inventory's tooltip", AfterTooltip)
    end
  end
end)

GM.LookupInventory = LookupInventory
