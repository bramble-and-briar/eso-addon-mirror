-- Tab: All Inventories as a tab of the game's gamepad Inventory, after the Craft Bag. The console showed this way
-- to leave every button of the game trusted (export 108: the lines `tab (a1): entered` and the witness after each).
--
-- The tab's place. The Inventory's header rebuilds its tab entries on every refresh (gamepadinventory.lua:1831-1895,
-- genericheaders.lua:646-699): Clear, one AddEntry per entry, Commit. A SecurePostHook on that one tab bar's
-- AddEntry adds the tab's entry right after the Craft Bag's, before the game's own Commit. The entry carries no
-- callback, so the game's TabBar_OnDataChanged calls nothing of the add-on's. The entry cannot be selected from the
-- Inventory's hiding to its next shown (Tab.Frame), so the game's reselect at an opening and a press while it comes
-- up pass it by; the header's pips count only what can be selected, so as the Inventory is shown the bar counts its
-- pips again by its own RefreshPips, and the header shows the tab from then, before any press (Count). The same hook
-- hands the Inventory's tabs, just made, to the safeguard (Trust.Made), which reads their trust and writes nothing.
--
-- The tab's content. As the tab is selected the Inventory steps aside by its own functions, each called by the game
-- as a listener of the tab bar's own "SelectedDataChanged", inside the R1 press: the listener is the game's
-- ZO_MostRecentEventHandler.OnUpdate with a table of the add-on's as its argument (console-facts, "Running the
-- game's own code as the game"), so no function of the add-on's is on the stack of a game step:
--   1 ZO_GamepadInventory.SwitchActiveList(inv, nil)     its list type becomes none, so L1 back is a real switch
--                                                        to the Craft Bag, done by the game; both tooltips reset
--   2 ZO_GamepadInventory.SetActiveKeybinds(inv, HOLD)   its item actions and the Craft Bag's buttons off; HOLD is
--                                                        an empty group, which the game removes at its next switch
--   3 ZO_Gamepad_ParametricList_Screen.DeactivateCurrentList(inv)   the Craft Bag list inactive but still current,
--                                                        so every header refresh keeps the tab bar
--   4 ZO_Gamepad_ParametricList_Screen.SetTextSearchEntryHidden(inv, true)   the Inventory's own search box out of
--                                                        sight, which also shuts its way in: the game enters no
--                                                        header whose box is hidden (zo_gamepadparametric-
--                                                        scrolllistscreen.lua:426-428), nor does Jump to Search on
--                                                        D-pad Right (JumpToSearchScreenUtils.lua:103-105): its
--                                                        Right on the tab is the tab's own search's
--                                                        (src/game/JumpToSearch.lua)
--   5 SCENE_MANAGER.RemoveFragment(SCENE_MANAGER, the Craft Bag list's fragment)
--   6 SCENE_MANAGER.AddFragment(SCENE_MANAGER, the tab's fragment)
--   7 the add-on's own last step: screen.Entered()
-- and as it is left by L1: 5 with the tab's fragment, 4 with false (the box back in sight before the game's own
-- Craft Bag callback, which runs after every listener with a priority, zo_callbackobject.lua:9-19), then
-- screen.Left(); the game's own Craft Bag callback restores the rest. The Inventory closing from the tab (the
-- game's Back) calls screen.Left() and puts the box back in sight, from the frame its hiding is read (Tab.Frame).
--
-- The tab's own search box is made with its list, in the Inventory's header at the Inventory's box's place, and
-- shown only while the tab is up (src/game/SearchBox.lua), so one search box is in sight on every tab.
--
-- The Inventory's scene is read each frame (Tab.Frame); the tab is no listener of it. A scene's listeners are one
-- list every add-on shares, and the game sorts the whole list, by a sort that keeps no order among listeners
-- without a priority, whenever one is added with a priority (zo_callbackobject.lua:9-19, 54-60). Guild Market adds
-- such a one to this scene at its load, and with this add-on's listener in the list as well the sort put another
-- add-on's (AutoBindSetItems, which reads the Inventory's buttons at its showing) ahead of the Inventory's own:
-- it threw on an Inventory not yet built, which ended the scene's showing half way (console export 112: its
-- listener second in the list, the Inventory not initialized). Builds 0.3.0 to 0.3.2 broke the Inventory so.
--
--   Tab.Start(text, screen)   screen.Made(listControl, searchControl) once, at the Inventory's first showing of a UI
--                             load; screen.Entered(); screen.Left()
--   Tab.Frame()               each frame: the Inventory's scene read, for what follows from its showing and hiding
--                             (the tab selectable, and counted in the header, from its shown)
--   Tab.Up() -> true while the tab is the one shown
local AI = AllInventories
local Events = AI.Events

local Tab = {}

local data = { text = "", canSelect = false }  -- the tab's entry in the bar
local HOLD = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
local inv, tabBar, fragment, screen = nil, nil, nil, nil
local up, entries, adding, placed = false, 0, false, false
local steps = nil  -- the game's steps, in order: { handlerFunction = fn, events = {} }

function Tab.Up()
  return up
end

local function SceneShown()
  return GAMEPAD_INVENTORY_ROOT_SCENE:GetState() == SCENE_SHOWN
end

-- The tab's place in the bar.
local function OnAddEntry(self, _, entry)
  if self ~= tabBar or adding then
    return
  end
  if type(entry) == "table" and entry.text == GetString(SI_GAMEPAD_INVENTORY_CRAFT_BAG_HEADER) then
    adding = true
    self:AddEntry("ZO_GamepadTabBarTemplate", data)
    adding = false
    AI.Trust.Made(self, up)
    if not placed then
      placed = true
      AI.Log("tab: placed in the bar, the first time of this UI load")
    end
  end
end

-- Step 6, the add-on's own and the last of each way: nothing of the game's steps runs below it.
local function Done(way)
  if way == "entered" then
    up = true
    entries = entries + 1
    AI.Log("tab: entered (%d this UI load)", entries)
    screen.Entered()
  else
    up = false
    AI.Log("tab: left for %s", tostring(way))
    screen.Left()
  end
end

local function MakeSteps()
  steps = {
    switch = { handlerFunction = ZO_GamepadInventory.SwitchActiveList, events = {} },
    keys = { handlerFunction = ZO_GamepadInventory.SetActiveKeybinds, events = {} },
    deactivate = { handlerFunction = ZO_Gamepad_ParametricList_Screen.DeactivateCurrentList, events = {} },
    box = { handlerFunction = ZO_Gamepad_ParametricList_Screen.SetTextSearchEntryHidden, events = {} },
    remove = { handlerFunction = SCENE_MANAGER.RemoveFragment, events = {} },
    add = { handlerFunction = SCENE_MANAGER.AddFragment, events = {} },
    done = { handlerFunction = AI.Guard("tab done", Done), events = {} },
  }
  steps.order = { steps.switch, steps.keys, steps.deactivate, steps.box, steps.remove, steps.add, steps.done }
end

-- Fills the steps' argument lists for a way; a step with none does nothing.
local function Fill(way, toText)
  if way == "enter" then
    local current = inv:GetCurrentList()
    local gameFragment = current and inv:GetListFragment(current)
    steps.switch.events[1] = { inv }
    steps.keys.events[1] = { inv, HOLD }
    steps.deactivate.events[1] = { inv }
    steps.box.events[1] = { inv, true }
    if gameFragment then
      steps.remove.events[1] = { SCENE_MANAGER, gameFragment }
    end
    steps.add.events[1] = { SCENE_MANAGER, fragment }
    steps.done.events[1] = { "entered" }
  else
    steps.remove.events[1] = { SCENE_MANAGER, fragment }
    steps.box.events[1] = { inv, false }
    steps.done.events[1] = { toText }
  end
end

-- The tab bar's selection changed: the add-on's filter, first of the listeners (priority 1). It only fills the
-- steps' tables and returns.
local function OnSelected(changedList, selected, old)
  if changedList ~= tabBar then
    return
  end
  if selected == data and old ~= data then
    if not SceneShown() or up then
      return -- the game's reselect as the Inventory shows; the tab cannot be selected then (canSelect false)
    end
    Fill("enter")
  elseif old == data and selected ~= data and up then
    Fill("leave", selected and selected.text)
  end
end

local seen = nil       -- the Inventory's scene as last read
local told = {}        -- its states already written once this UI load
local showingAt = nil  -- the clock as its showing was last read
local counted = false  -- the line of the tab's first count in the header written

-- The header shows the selected tab's name over one pip a tab, and counts only the tabs that can be selected
-- (ZO_GamepadTabBarScrollList:RefreshPips, zo_gamepadparametricscrolllisttemplates.lua:191-215), at each Commit of
-- the bar and each change of tab. The showing's own header refresh counts the tab out, since it cannot be selected
-- then; so as the scene is shown and the tab can be, the bar counts again by its own function. It changes no
-- selection, fires no callback, builds no function and writes nothing of the bar: it draws the pips again, and
-- makes the one pip more the first time, as the game makes it at R1.
local function Count(now)
  tabBar:RefreshPips()
  if counted then
    return
  end
  counted = true
  local pool = tabBar.pips and tabBar.pips.pool
  local front = tabBar:GetSelectedData()
  AI.Log("tab: counted in the header as the Inventory's scene was shown, %s ms after its showing was read (the "
    .. "first time of this UI load): %s pips, %s in front; in the bar since the showing's header refresh, not "
    .. "selectable until now; made with the header: its entry and its empty list; left for R1: its rows and its "
    .. "buttons on the strip",
    showingAt and tostring(now - showingAt) or "?", pool and tostring(pool:GetActiveObjectCount()) or "?",
    front and tostring(front.text) or "none")
end

-- The tab can be selected only while the Inventory is shown: from its hiding to its next shown the game's own
-- reselect, as the Inventory shows, lands on a game tab, and a press of R1 while it comes up passes the tab by
-- (OnSelected enters only a shown Inventory). A hiding lasts frames (export 108: 190 to 380 ms from hiding to
-- hidden), so a reading a frame is in time for both.
function Tab.Frame()
  local state = GAMEPAD_INVENTORY_ROOT_SCENE:GetState()
  if state == seen then
    return
  end
  seen = state
  if not told[state] then
    told[state] = true
    AI.Log("tab: the Inventory's scene %s, the first time of this UI load", tostring(state))
  end
  data.canSelect = state == SCENE_SHOWN
  if state == SCENE_SHOWING then
    showingAt = AI.Frame.Clock()
  end
  if up and state ~= SCENE_SHOWN then
    up = false
    AI.Log("tab: the Inventory closed from the tab")
    inv:SetTextSearchEntryHidden(false)
    screen.Left()
  end
  if state == SCENE_SHOWN and tabBar then
    Count(AI.Frame.Clock())
  end
end

-- The Inventory makes its tab bar anew in its first showing (InitializeHeader, gamepadinventory.lua:1963, inside
-- OnDeferredInitialize), so the tab attaches to the one it keeps, right after it is made and before the game's
-- first header refresh.
local function Attach()
  AI.Log("tab: the Inventory has made its header; the tab's list is next")
  tabBar = inv.header.tabBar
  local container = CreateControlFromVirtual("AllInventoriesTab", inv.control.container,
    "ZO_Gamepad_ParametricList_Screen_ListContainer")
  container:SetHidden(true)
  fragment = ZO_SimpleSceneFragment:New(container)
  -- The search box at the Inventory's own box's place, which the header anchors anew at each refresh
  -- (genericheaders.lua:498-528), so the two stand where each other stands.
  local search = CreateControlFromVirtual("AllInventoriesSearch", inv.header, "ZO_Gamepad_TextSearch_HeaderEditbox")
  search:SetHidden(true)
  search:SetAnchor(TOPLEFT, inv.textSearchHeaderControl, TOPLEFT, 0, 0)
  screen.Made(container.list, search)
  AI.Log("tab: its list and buttons are made; the hook on the tab bar is next")
  MakeSteps()
  Events.Hook(tabBar, "AddEntry", "tab entry", OnAddEntry)
  tabBar:RegisterCallback("SelectedDataChanged", AI.Guard("tab select", OnSelected), nil, 1)
  for index = 1, #steps.order do
    tabBar:RegisterCallback("SelectedDataChanged", ZO_MostRecentEventHandler.OnUpdate, steps.order[index], index + 1)
  end
  AI.Log("tab: attached to the Inventory's tab bar")
end

function Tab.Start(text, theScreen)
  inv = GAMEPAD_INVENTORY
  data.text, screen = text, theScreen
  seen = GAMEPAD_INVENTORY_ROOT_SCENE:GetState()
  data.canSelect = SceneShown()
  if inv.initialized then
    Attach()
  else
    Events.Hook(inv, "InitializeHeader", "tab attach", Attach)
  end
end

AI.Tab = Tab
