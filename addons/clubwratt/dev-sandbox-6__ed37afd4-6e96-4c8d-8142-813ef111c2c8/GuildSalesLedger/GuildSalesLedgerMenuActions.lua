-- GuildSalesLedgerMenuActions.lua: a Market entry in the game's gamepad main menu, right under
-- Inventory (the user, 2026-12-06, about 21:40: "I want there to be a market button right below my
-- main menu, right below where it says Inventory. It'd be nice if, right below that button, there's
-- a market button, and that just pops up a market.").
--
-- How the game builds that list (ingame/mainmenu/gamepad/zo_mainmenu_gamepad.lua): its entries are
-- made once into the global array ZO_MENU_ENTRIES (:641-655), and every refresh of the list clears
-- it and walks that array again (RefreshMainList, :1031-1058), at each showing of the menu
-- (OnShowing, :723-724) and on the game's own events. So one entry put into the array is in the
-- list from the menu's next showing on and survives every refresh, with no hook on the menu and no
-- call into it: the menu's own code reads the array. An entry is activated by its data
-- (SwitchToSelectedScene, :964-989): with no `scene` its `activatedCallback` is called.
--
-- The user's pointer, 2026-12-06 about 21:52: "you might be able to take inspiration from how the
-- PVP UA add-on does it, and you might also be able to figure out a better way by reading the code
-- and using your brain." PvP UA (upstream 4.9, PvPUA_MainMenu.lua) inserts into the same array,
-- after Campaigns, at the world's loading and again at every showing of the menu, and then calls
-- the menu's RefreshLists and UpdateEntryEnabledStates itself. Here: the same array (it is the one
-- place the refresh reads), once, at the add-on's load, and nothing of the menu's is called, since
-- the menu refreshes itself as it shows; an id that is a string, as LibHarvensAddonSettings' entry
-- has, so it stands apart from the game's numbered ones. (Through 0.37.3 the entry was taken out
-- of the array again when its setting, Market in the main menu, was switched off; the setting is
-- fixed on and that went: the lean pass, 2026-12-07.)
--
-- Pressed, it opens the Market window (Browse.Open, pushed, so Back returns to the main menu): the one way in, with its
-- gate, its index and the filters as left. It names no tab: the window shows the tab and the row he left (TableActions,
-- Landed; James, 2026-12-08: "I guess I'm mostly talking about opening it from the menu, right below inventory. ... When
-- you click it, I believe it's always opening the market rather than the previous screen."). Through 0.56.2 it named
-- the Market, and every press opened the Market.
local GSL = GuildSalesLedger

local Menu = {}

Menu.ENTRY_ID = "GuildSalesLedgerMarket"
Menu.NAME = "Market"
-- The guild history's icon for a trader's sales (ingame/guildhistory/guildhistory_manager.lua:100): the
-- menu bar's own store icon is the Crown Store's, at the top of the same list.
local ICON = "EsoUI/Art/Guild/History/Gamepad/gp_guildHistory_trader.dds"
local INVENTORY_SCENE = "gamepad_inventory_root"

local state = "not set up yet"

---@return table|nil entries the game's array of menu entries
---@return integer|nil place where the add-on's entry stands in it
local function Placed()
    local entries = rawget(_G, "ZO_MENU_ENTRIES")
    if type(entries) ~= "table" then
        return nil, nil
    end
    for index = 1, #entries do
        if type(entries[index]) == "table" and entries[index].id == Menu.ENTRY_ID then
            return entries, index
        end
    end
    return entries, nil
end

---The Inventory entry's place: by the game's id for it, else by the scene it opens.
---@param entries table
---@return integer|nil
local function InventoryPlace(entries)
    local ids = rawget(_G, "ZO_MENU_MAIN_ENTRIES")
    local inventoryId = type(ids) == "table" and ids.INVENTORY or nil
    local byScene = nil
    for index = 1, #entries do
        local each = entries[index]
        if type(each) == "table" then
            if inventoryId ~= nil and each.id == inventoryId then
                return index
            end
            if not byScene and type(each.data) == "table" and each.data.scene == INVENTORY_SCENE then
                byScene = index
            end
        end
    end
    return byScene
end

local function Pressed()
    local ok, opened = GSL.SafeCall("MenuOpen", GSL.Browse.Open, true, nil)
    GSL.Count("menuOpens")
    GSL.Log("market menu: pressed: the Market %s; %s", (ok and opened) and "opened" or "did NOT open", GSL.MemText())
end

---@return table|nil entry
---@return string|nil why not
local function MakeEntry()
    local class = rawget(_G, "ZO_GamepadEntryData")
    if type(class) ~= "table" or type(class.New) ~= "function" then
        return nil, "the game's menu entry class is not there"
    end
    local made = class:New(Menu.NAME, ICON)
    if type(made) ~= "table" then
        return nil, "the game's menu entry class made no entry"
    end
    -- As the game's own entries are made (CreateEntry, zo_mainmenu_gamepad.lua:618-639).
    if type(made.SetIconTintOnSelection) == "function" then
        made:SetIconTintOnSelection(true)
    end
    if type(made.SetIconDisabledTintOnSelection) == "function" then
        made:SetIconDisabledTintOnSelection(true)
    end
    made.id = Menu.ENTRY_ID
    made.data = { name = Menu.NAME, icon = ICON, activatedCallback = GSL.Guard("MenuPressed", Pressed) }
    return made, nil
end

---Put the entry in. Run at the add-on's load; run again it changes nothing. (Market in the main
---menu, a switch through 0.37.3, is fixed on: the lean pass, 2026-12-07. What took the entry out
---again when the switch was turned off went with it, and the line that said it was added.)
---@return boolean inMenu the entry is in the game's table now
function Menu.Apply()
    local entries, place = Placed()
    if place then
        return true
    end
    local why = nil
    if not entries then
        why = "the game's table of menu entries is not there"
    end
    local under = entries and InventoryPlace(entries) or nil
    if not why and not under then
        why = "the menu has no Inventory entry"
    end
    local entry = nil
    if not why then
        entry, why = MakeEntry()
    end
    if why then
        state = "not added: " .. why
        GSL.Log("market menu: not added: %s", why)
        return false
    end
    table.insert(entries, under + 1, entry)
    state = "under Inventory"
    return true
end

function Menu.Initialize()
    Menu.Apply()
end

---@return string
function Menu.StateText()
    return state
end

GSL.Menu = Menu

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MenuActions")
end
