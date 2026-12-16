-- Health (SCAFFOLDING: it goes once the tab has opened well on the console over ordinary play). On 0.3.0 and 0.3.1
-- the Inventory came up empty with no button working, twice, and the game had to be closed, which loses every log
-- line since the last loading screen: nothing said why. So the screen is tried under a watch: this file reads
-- whether the game's Inventory stands as the game leaves it once shown, and reloads the UI, which saves the log.
--
--   Health.Inventory() -> "away" | "showing" | "well" | "empty"   the Inventory's scene hidden or hiding; still
--                              coming up; shown with a list of the game's own current; shown with none (as the tab
--                              leaves it while the tab is up, and as an opening that failed half way leaves it)
--   Health.Detail() -> text    what the Inventory holds, for the log line of a failed opening
--   Health.Listeners() -> text the listeners of the Inventory's scene in the order the game calls them at each
--                              change of the scene: G the Inventory's own, A AutoBindSetItems' (it throws where it
--                              is called ahead of G at the first showing: Tab.lua's head), p another with a
--                              priority, u another without; a trailing x marks one taken off
--   Health.Sort() -> text      what the game's sort does to a list of listeners: for 2 to 12 listeners without a
--                              priority (a the first added) and then one with, their order after the sort the
--                              game runs. `ab abc ...` is a sort that keeps their order; anything else moves them
--   Health.Now() -> seconds    GetTimeStamp, the wall clock: it runs on across a restart of the game
--   Health.Reload()            ReloadUI("ingame"): the game writes every saved variable, the log among them
local AI = AllInventories

local Health = {}

function Health.Now()
  return GetTimeStamp()
end

function Health.Reload()
  ReloadUI("ingame")
end

function Health.Inventory()
  local state = GAMEPAD_INVENTORY_ROOT_SCENE:GetState()
  if state == SCENE_SHOWING then
    return "showing"
  elseif state == SCENE_SHOWN then
    return GAMEPAD_INVENTORY.currentListType ~= nil and "well" or "empty"
  end
  return "away"
end

local function Size(list)
  return list and list.dataList and #list.dataList or "none"
end

-- A listener as the game's callback object keeps it (zo_callbackobject.lua:3-6).
local CALLBACK, PRIORITY, DELETED = 1, 3, 4

function Health.Listeners()
  local registry = GAMEPAD_INVENTORY_ROOT_SCENE.callbackRegistry
  local list = registry and registry.StateChange
  if not list then
    return "none"
  end
  local own = GAMEPAD_INVENTORY.onStateChangedCallback
  local other = rawget(_G, "AutoBindSetItems")
  other = type(other) == "table" and other.OnInventorySceneStateChange or nil
  local out = {}
  for i = 1, #list do
    local listener = list[i]
    local fn = listener[CALLBACK]
    out[i] = (fn == own and "G" or (other and fn == other) and "A" or listener[PRIORITY] and "p" or "u")
      .. (listener[DELETED] and "x" or "")
  end
  return table.concat(out, " ")
end

-- The game's own order function for listeners (zo_callbackobject.lua:9-19), on lists made here.
local function ByPriority(left, right)
  local l, r = left[PRIORITY], right[PRIORITY]
  if l and r then
    return l < r
  end
  return l ~= nil
end

function Health.Sort()
  local out = {}
  for k = 2, 12 do
    local list = {}
    for i = 1, k do
      list[i] = { string.char(96 + i) }
    end
    list[k + 1] = { "P", nil, 1 }
    table.sort(list, ByPriority)
    local order = {}
    for i = 1, k + 1 do
      order[i] = list[i][1]
    end
    out[#out + 1] = (table.concat(order):gsub("P", ""))
  end
  return table.concat(out, " ")
end

function Health.Detail()
  local inv = GAMEPAD_INVENTORY
  return ("scene %s, initialized %s, list type %s, button group %s, item actions %s, categories %s, tabs %s, "
    .. "the scene's listeners as called: %s"):format(
    tostring(GAMEPAD_INVENTORY_ROOT_SCENE:GetState()), tostring(inv.initialized), tostring(inv.currentListType),
    inv.keybindStripDescriptor and "set" or "none", inv.itemActions and "made" or "none",
    tostring(Size(inv.categoryList)), tostring(Size(inv.header and inv.header.tabBar)), Health.Listeners())
end

AI.Health = Health
