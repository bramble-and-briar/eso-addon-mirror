-- Menu: the Market's entry in the gamepad main menu, right under Inventory; pressed, it opens the Market as an
-- ordinary opening (Shell.Home: the tab and the row he left), pushed over the menu so Back returns to it.
--
-- How the game builds that menu (ingame/mainmenu/gamepad/zo_mainmenu_gamepad.lua): its entries are made once into
-- the global array ZO_MENU_ENTRIES, and every refresh of the list walks that array again (RefreshMainList), at
-- each showing of the menu. An entry is pressed through its data (SwitchToSelectedScene): with no scene, its
-- activatedCallback is called. Entries are found by id (SelectMenuEntry reads mainMenuEntryToListIndex[id]), never
-- by their place in the array. So one entry put into the array at the add-on's load event is in the list from the
-- menu's next showing on, with no hook on the menu and none of its functions called or replaced: the menu's own
-- code reads the array and calls the entry, and the game's own entries are walked and pressed as before. This is
-- the old add-on's way (its MenuActions), and LibHarvensAddonSettings' entry is made the same way. The id is text,
-- so it never meets the game's numbered ones.
--
-- The entry is made of the game's own class (ZO_GamepadEntryData) as the menu makes its own (CreateEntry). Its
-- press runs guarded, so a throw in the opening never reaches the menu's code. Where the game has no gamepad main
-- menu (no ZO_MENU_ENTRIES), nothing is added and nothing said; where it has one but the entry cannot be put under
-- Inventory, one ui: line says why. Each press writes one ui: line with what the opening did.
--
--   Menu.ID     "GuildMarketMarket", the entry's id
--   Menu.NAME   "Market", its word in the menu
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop
local Shell = GM.Shell

local Menu = {}

Menu.ID = "GuildMarketMarket"
Menu.NAME = "Market"
-- The guild history's icon for a trader's sales: the menu's own store icon is the Crown Store's.
local ICON = "EsoUI/Art/Guild/History/Gamepad/gp_guildHistory_trader.dds"
local INVENTORY_SCENE = "gamepad_inventory_root"

local Pressed = Guard.Wrap("the menu's Market", function()
  local opened = Shell.Home()
  Log.Add("ui", "the main menu's Market was pressed: the Market %s", opened == false and "did not open" or "opened")
end)

-- The Inventory entry's place: by the game's id for it, else by the scene it opens.
local function InventoryPlace(entries)
  local ids = rawget(_G, "ZO_MENU_MAIN_ENTRIES")
  local id = type(ids) == "table" and ids.INVENTORY or nil
  local byScene = nil
  for at = 1, #entries do
    local entry = entries[at]
    if type(entry) == "table" then
      if id ~= nil and entry.id == id then
        return at
      end
      if not byScene and type(entry.data) == "table" and entry.data.scene == INVENTORY_SCENE then
        byScene = at
      end
    end
  end
  return byScene
end

local function Placed(entries)
  for at = 1, #entries do
    if type(entries[at]) == "table" and entries[at].id == Menu.ID then
      return true
    end
  end
  return false
end

local function Entry()
  local class = rawget(_G, "ZO_GamepadEntryData")
  if type(class) ~= "table" or type(class.New) ~= "function" then
    return nil, "the game's entry class is not there"
  end
  local entry = class:New(Menu.NAME, ICON)
  entry:SetIconTintOnSelection(true)
  entry:SetIconDisabledTintOnSelection(true)
  entry.id = Menu.ID
  entry.data = { name = Menu.NAME, icon = ICON, activatedCallback = Pressed }
  return entry, nil
end

local function Add()
  local entries = rawget(_G, "ZO_MENU_ENTRIES")
  if type(entries) ~= "table" or Placed(entries) then
    return
  end
  local under = InventoryPlace(entries)
  if not under then
    Log.Add("ui", "the Market's entry was not added to the main menu: the menu has no Inventory entry")
    return
  end
  local entry, why = Entry()
  if not entry then
    Log.Add("ui", "the Market's entry was not added to the main menu: %s", why)
    return
  end
  table.insert(entries, under + 1, entry)
end

Signal.On(Loop.LOADED, Add)

GM.Menu = Menu
