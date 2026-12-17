-- RadialMenu: the one adapter for LibRadialMenu, another author's console library that adds a wheel of add-ons'
-- entries to the game's quick wheel, its slots filled by the player on the library's own settings page. The
-- manifest names it under OptionalDependsOn, so where it is loaded its files have run before the add-on's. Of the
-- library only what the owner's other add-ons with a wheel entry call is called (Zen Mode's and Satchel Exchange's
-- RadialActions): RegisterAddon(addonId, addonName) and RegisterEntry(addonId, entryName, entryId, entryIcon,
-- callback, description), read in its version 9 (LibRadialMenu.lua:53-75). Nothing else of the add-on calls it.
--
--   RadialMenu.Add(entry) -> true, or false and why
--                   entry = { id, name, icon, description, run }: one entry of the add-on's, under its name
--                   (ADDON_NAME), the add-on itself registered with the library at the first. The library keeps it
--                   and shows it only in a slot he puts it in; chosen there, run() is called from the wheel's code
--                   (the library hands the callback to the wheel's menu, LibRadialMenu.lua:94-95, which calls it as
--                   an entry is chosen), guarded, so a throw is one error line and never reaches the wheel. False
--                   where the library is not loaded, lacks either function, or threw
local GM = GuildMarket
local Guard = GM.Guard

local RadialMenu = {}

local ADDON_ID = "GuildMarket"        -- the add-on's key in the library's tables
local ADDON_NAME = "Guild Market"     -- the line the wheel shows under an entry's name (LibRadialMenu.lua:93)

local registered = false              -- the add-on is registered with the library (RegisterAddon empties its entries)

local function Library()
  local lib = rawget(_G, "LibRadialMenu")
  if type(lib) == "table" and type(lib.RegisterAddon) == "function" and type(lib.RegisterEntry) == "function" then
    return lib
  end
  return nil
end

function RadialMenu.Add(entry)
  local lib = Library()
  if not lib then
    return false, "LibRadialMenu is not loaded"
  end
  if not registered then
    local ran, why = Guard.Call("the wheel's add-on", lib.RegisterAddon, lib, ADDON_ID, ADDON_NAME)
    if not ran then
      return false, "LibRadialMenu threw: " .. tostring(why)
    end
    registered = true
  end
  local run = entry.run
  local ran, why = Guard.Call("the wheel's entry", lib.RegisterEntry, lib, ADDON_ID, entry.name, entry.id, entry.icon,
    Guard.Wrap("the wheel's " .. entry.name, function() run() end), entry.description)
  if not ran then
    return false, "LibRadialMenu threw: " .. tostring(why)
  end
  return true
end

GM.RadialMenu = RadialMenu
