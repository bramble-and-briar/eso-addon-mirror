-- Trust (SCAFFOLDING: it goes once exports from ordinary play have shown the tab leaves the game's buttons
-- trusted). The console refuses a private call made under a function it does not trust, and a function the game
-- builds while an add-on's function is on the stack is untrusted for good (console-facts, "Directional input"):
-- a game button so built does nothing when pressed. So half a second after the tab is entered or left, one line
-- reads, with the game's own IsTrustedFunction, what the game will call next: the buttons on the strip that are not
-- the tab's own, the Inventory's tabs and its item actions. Another add-on's own button or item action reads
-- untrusted as always (AutoLoot+'s "AL+: ..."); a game button named there is the fault to look for.
--
-- The Inventory's tabs are closures the game makes anew at each header refresh (gamepadinventory.lua:1831-1896),
-- and a tab press runs the old Craft Bag or Inventory closure, which makes the next ones: so once made untrusted
-- they stay so, press after press, until a refresh entered by the game's own code makes them again (console.log
-- 92776-92784: an L1 made them and the list triggers untrusted; the inventory's full update made them trusted). One
-- line more is written as they are made, from the tab bar's AddEntry hook the tab already has (Tab.lua): the first
-- making of a UI load and each making whose trust differs from the one before, MADE_LINES_MOST a UI load. Its first
-- export (console.log:102440-102442, 102595) reads the first opening's second making untrusted; offline that reading
-- is met by AutoBindSetItems 1.16.5's scene listener, which hides and shows the Inventory from its own code at the
-- first showing of a UI load (AutoBindSetItems.lua:335-339), and by nothing of this add-on's (test/guard.lua, the
-- ends "earlier" and "another").
--
--   Trust.Own(group)      a button group of the tab's own, left out of the count
--   Trust.Soon(after)     asks for the line WAIT_MS from now (the newest reason wins); LINES_MOST a UI load
--   Trust.Made(bar, up)   the Inventory's tabs were just made (the bar's AddEntry of the Craft Bag); up: the tab is
--                         the one shown
local AI = AllInventories
local Events = AI.Events

local Trust = {}

-- The game finishes its own work on a tab change first: the delay under which export 108's witness lines were read.
Trust.WAIT_MS = 500
-- The buffer is every add-on's (4,000 lines); a play session changes tab a few dozen times.
Trust.LINES_MOST = 60

local own, pending, due, lines = {}, nil, 0, 0

function Trust.Own(group)
  for i = 1, #group do
    if group[i] ~= KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor() then
      own[group[i]] = true
    end
  end
end

local trusted, untrusted = 0, {}

local function Begin()
  trusted = 0
  for i = #untrusted, 1, -1 do
    untrusted[i] = nil
  end
end

local function Count(label, fn)
  if type(fn) ~= "function" then
    return
  end
  if IsTrustedFunction(fn) then
    trusted = trusted + 1
  else
    untrusted[#untrusted + 1] = tostring(label)
  end
end

local function Result()
  return ("%d trusted, %d untrusted%s"):format(trusted, #untrusted,
    #untrusted > 0 and (" (" .. table.concat(untrusted, ", ") .. ")") or "")
end

local function Write(after)
  local inv = GAMEPAD_INVENTORY
  Begin()
  for keybind, entry in pairs(KEYBIND_STRIP.keybinds) do
    local descriptor = entry.keybindButtonDescriptor or entry
    if not own[descriptor] then
      Count(keybind, descriptor.callback)
    end
  end
  local buttons = Result()
  Begin()
  local tabBar = inv.header and inv.header.tabBar
  for _, entry in ipairs(tabBar and tabBar.dataList or {}) do
    Count(entry.text, entry.callback)
  end
  local tabs = Result()
  Begin()
  local slotActions = inv.itemActions and inv.itemActions.slotActions
  for _, action in ipairs(slotActions and slotActions.m_slotActions or {}) do
    Count(action[1], action[2])
  end
  AI.Log("trust after %s: buttons not the tab's own: %s; the Inventory's tabs: %s; item actions: %s", after, buttons,
    tabs, Result())
end

local function Tick()
  if pending and AI.Frame.Clock() >= due then
    local after = pending
    pending = nil
    Events.Never("trust")
    if lines < Trust.LINES_MOST then
      lines = lines + 1
      Write(after)
    end
  end
end

function Trust.Soon(after)
  if not pending then
    Events.Every("trust", Tick)
  end
  pending, due = after, AI.Frame.Clock() + Trust.WAIT_MS
end

-- A UI load makes the tabs a few times an opening (each change of tab or list, each inventory or currency event
-- while the Inventory is shown); the lines are written only where the trust changes.
Trust.MADE_LINES_MOST = 20

local made, madeAllTrusted, madeLines = 0, nil, 0
-- A listener as the game's callback object keeps it (zo_callbackobject.lua:3-6).
local CALLBACK, PRIORITY, DELETED = 1, 3, 4

-- The bar's listeners without a priority: the game's own TabBar_OnDataChanged, which a refresh of the header holds
-- off while it makes the tabs when the Inventory refreshes at an event (BLOCK_TABBAR_CALLBACK, genericheaders.lua:
-- 650-652, 695-697; gamepadinventory.lua:103, 137, 153) and keeps in place at a change of list (:344, :370).
local function GameListener(bar)
  local registry = bar.callbackRegistry and bar.callbackRegistry.SelectedDataChanged
  for i = 1, registry and #registry or 0 do
    local listener = registry[i]
    if listener[PRIORITY] == nil and not listener[DELETED] and type(listener[CALLBACK]) == "function" then
      return "in place (a change of list)"
    end
  end
  return "held off (an event's refresh)"
end

function Trust.Made(bar, up)
  made = made + 1
  Begin()
  local list = bar.dataList
  for i = 1, #list do
    Count(list[i].text, list[i].callback)
  end
  local allTrusted = #untrusted == 0
  local changed = allTrusted ~= madeAllTrusted
  local before = madeAllTrusted
  madeAllTrusted = allTrusted
  if not changed or madeLines >= Trust.MADE_LINES_MOST then
    return
  end
  madeLines = madeLines + 1
  AI.Log("trust: the Inventory's tabs made anew: %s (the ones before: %s); making %d of this UI load; the Inventory's "
    .. "scene %s, the tab %s; %s a change of tab; the game's own tab listener %s", Result(),
    before == nil and "none this UI load" or before and "trusted" or "untrusted", made,
    tostring(GAMEPAD_INVENTORY_ROOT_SCENE:GetState()), up and "up" or "down",
    bar:GetFireCallbackDepth() > 0 and "inside" or "outside", GameListener(bar))
end

AI.Trust = Trust
