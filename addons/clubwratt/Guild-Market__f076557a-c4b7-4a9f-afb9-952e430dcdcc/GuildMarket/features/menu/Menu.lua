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
-- Triangle held on the main menu opens the same (James: "When I open my main menu and hold down triangle, I want it
-- to automatically open the market, similar to if we were hovered over an item ... or whatever tab we're on"): one
-- button, "Market", wherever the cursor stands in the menu. It is put once, at the load, among the menu's own
-- buttons (MAIN_MENU_GAMEPAD.keybindStripDescriptor, made as the menu is made: zo_mainmenu_gamepad.lua:922-953),
-- so the game's own screen puts it on the strip and takes it off with its own, as its scene shows and hides
-- (zo_gamepadparametricscrolllistscreen.lua:517-533, 553-565) and as a panel of the menu's takes the strip
-- (:1102-1119): the add-on adds and removes nothing at the menu's changes (crash #96 came as
-- the main menu closed, while the add-on took its button off the strip at each hiding). It is the lookup's hold
-- (features/lookup: on an item, that item in the Market), so the one hold means the Market in both. Where another
-- button holds that hold on the menu (added after the menu's own, it takes the hold: the strip keeps the later),
-- the Market is still the menu's entry.
--
-- The quick wheel's entry opens the same (James, 2026-12-16: "create a quick wheel slot that will open the market"):
-- one entry, "Market", with the menu's icon, put once at the load on LibRadialMenu's list where that library is
-- loaded (game/RadialMenu), so it is on the wheel in whichever slot he puts it on the library's page; where it is not,
-- one ui: line says the entry is absent. Chosen, it is the same opening as a press here, and one ui: line says what
-- it did. The wheel opens only over the world (the game's PrepareForInteraction, utilitywheel_shared.lua: only while
-- the scene hud shows), and as an interaction begins under it the game closes it and calls the entry under the
-- stick (zo_radialmenucontroller.lua:107-108, :81): in an interaction the Market is not asked for, since a scene
-- shown there would end what he is doing (the lookup refuses it for the same reason, features/lookup). In combat
-- and dead it opens as the menu's entry does, which the menu
-- disables in neither (no disableWhen in its data: zo_mainmenu_gamepad.lua:844-862). It is no part of Parts: the
-- library shows it only in a slot he chose for it, so it is placed on no screen unbidden; where the saved data did
-- not open (Parts.failed) it is not put on the list, as no part is placed.
--
--   Menu.ID     "GuildMarketMarket", the entry's id
--   Menu.NAME   "Market", its word in the menu
--   Menu.ASKED, Menu.WHEEL, Menu.OPENED   signals, for the trail: the Market is asked for from the menu (a press or
--               the hold), or from the wheel, and the opening has returned
--   Menu.SCENE (state), Menu.ADDED, Menu.HELD   signals, for the trail: the menu's scene changes ("showing" first,
--               told before anything of this file's runs for it), the entry put into the menu (once a UI load),
--               the held button put among the menu's own buttons (once a UI load)
local GM = GuildMarket
local Parts = GM.Parts
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop
local Scenes = GM.Scenes
local Input = GM.Input
local Shell = GM.Shell
local RadialMenu = GM.RadialMenu

local Menu = {}

Menu.ID = "GuildMarketMarket"
Menu.NAME = "Market"
Menu.ASKED, Menu.WHEEL, Menu.OPENED = "menu market asked", "wheel market asked", "menu market opened"
Menu.SCENE, Menu.ADDED, Menu.HELD = "main menu scene", "menu market added", "menu market held put"
Signal.Declare(Menu.ASKED)
Signal.Declare(Menu.WHEEL)
Signal.Declare(Menu.OPENED)
Signal.Declare(Menu.SCENE)
Signal.Declare(Menu.ADDED)
Signal.Declare(Menu.HELD)
-- The guild history's icon for a trader's sales: the menu's own store icon is the Crown Store's.
local ICON = "EsoUI/Art/Guild/History/Gamepad/gp_guildHistory_trader.dds"
local INVENTORY_SCENE = "gamepad_inventory_root"
local MENU_SCENE = "mainMenuGamepad"

-- Each opening from the menu or the wheel is marked for the trail before (`asked`: Menu.ASKED or Menu.WHEEL) and
-- after (features/diag/Trail), so a game that dies there leaves the next UI load a line ending at the step it
-- reached, once the game's own write has carried it (James, 2026-12-11: a crash "while quickly opening my menu,
-- holding the market button", of which no line was left). The Market is asked for at once, in the press. Returns
-- what the opening did, in words.
local function Open(asked)
  Signal.Emit(asked)
  local opened = Shell.Home()
  Signal.Emit(Menu.OPENED)
  return opened == false and "did not open" or "opened"
end

local function FromMenu()
  Open(Menu.ASKED)
end

local Pressed = Guard.Wrap("the menu's Market", function()
  FromMenu()
end)

-- The held button (its press is entered through Guard by Input).
local BUTTON = { button = "quinary", name = Menu.NAME, run = FromMenu }

-- The menu's scene: told to the trail.
local function OnMenu(state)
  Signal.Emit(Menu.SCENE, state)
end

-- The held button put once among the menu's own buttons.
local function Join()
  local menu = rawget(_G, "MAIN_MENU_GAMEPAD")
  local group = type(menu) == "table" and menu.keybindStripDescriptor or nil
  if type(group) ~= "table" then
    return
  end
  Input.Join(group, "the menu's Market", BUTTON)
  Signal.Emit(Menu.HELD)
end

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
    return nil
  end
  local entry = class:New(Menu.NAME, ICON)
  entry:SetIconTintOnSelection(true)
  entry:SetIconDisabledTintOnSelection(true)
  entry.id = Menu.ID
  entry.data = { name = Menu.NAME, icon = ICON, activatedCallback = Pressed }
  return entry
end

local function Add()
  local entries = rawget(_G, "ZO_MENU_ENTRIES")
  if type(entries) ~= "table" or Placed(entries) then
    return
  end
  local under = InventoryPlace(entries)
  if not under then
    return
  end
  local entry = Entry()
  if not entry then
    return
  end
  table.insert(entries, under + 1, entry)
  Signal.Emit(Menu.ADDED)
  Join()
  Scenes.Watch(MENU_SCENE, "the menu's Market", OnMenu)
end

-- The wheel's entry, chosen (entered through Guard by game/RadialMenu). Read from the game here, beside the
-- adapters, as the lookup reads it: GetInteractionType (public).
local function Chosen()
  local interaction = rawget(_G, "GetInteractionType")
  if interaction and interaction() ~= INTERACTION_NONE then
    Log.Add("ui U21", "the wheel's Market was chosen in an interaction: the Market was not asked for")
    return
  end
  local opened = Open(Menu.WHEEL)
  Log.Add("ui U21", "the wheel's Market was chosen: the Market %s", opened)
end

local WHEEL = { id = "market", name = Menu.NAME, icon = ICON, run = Chosen,
  description = "Open the Market on the tab you last left." }

local function Wheel()
  local added, why = RadialMenu.Add(WHEEL)
  if added then
    Log.Add("ui U21", "the wheel's Market is on LibRadialMenu's list")
  else
    Log.Add("ui U21", "the wheel's Market is absent: %s", why)
  end
end

-- The part placed at the load, its setting read by then (game/Parts: decided as the facts open); the wheel's entry
-- with it, where the saved data opened.
Signal.On(Loop.LOADED, function()
  if Parts.menu then
    Add()
  end
  if not Parts.failed then
    Wheel()
  end
end)

GM.Menu = Menu
