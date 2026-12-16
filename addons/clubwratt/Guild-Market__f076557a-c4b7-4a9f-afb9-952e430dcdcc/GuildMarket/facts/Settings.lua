-- Settings: the few values the rules and the screens are set by, saved under the root's `settings`.
--
--   Settings.Default(name, value)  the module that owns a setting names it and its value where none is saved; a
--                                  second default for one name is an error
--   Settings.Get(name)             the saved value, else the default; an unknown name is an error
--   Settings.Set(name, value)      saves a value; where it differs from what stood, the version rises
--   Settings.Version()             a number that rises with every change, so that what was derived under the
--                                  settings can tell it is stale
--   Settings.CHANGED               "setting changed" (name): a saved value changed, told after Set
--
-- A value is a number, a text or true or false. Settings set by the player and values read from the game (the
-- trader's cut) are kept alike.
local GM = GuildMarket
local Signal = GM.Signal
local Saved = GM.Saved

local Settings = {}

Settings.CHANGED = "setting changed"
Signal.Declare(Settings.CHANGED)

local defaults = {}
local saved = nil
local version = 0

Saved.Part("settings", function(world, root)
  return true
end, function(world, root)
  saved = root.settings
  version = version + 1
end)

function Settings.Default(name, value)
  if type(name) ~= "string" or value == nil then
    error("Settings.Default takes a name and a value", 2)
  end
  if defaults[name] ~= nil then
    error("Settings.Default: \"" .. name .. "\" has a default already", 2)
  end
  defaults[name] = value
end

function Settings.Get(name)
  local default = defaults[name]
  if default == nil then
    error("Settings.Get: no setting \"" .. tostring(name) .. "\"", 2)
  end
  local value = saved and saved[name]
  if value == nil then
    return default
  end
  return value
end

function Settings.Set(name, value)
  if defaults[name] == nil then
    error("Settings.Set: no setting \"" .. tostring(name) .. "\"", 2)
  end
  if not saved or saved[name] == value then
    return
  end
  saved[name] = value
  version = version + 1
  Signal.Emit(Settings.CHANGED, name)
end

function Settings.Version()
  return version
end

GM.Settings = Settings
