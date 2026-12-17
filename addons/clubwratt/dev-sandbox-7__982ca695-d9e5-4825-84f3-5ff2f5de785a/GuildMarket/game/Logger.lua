-- Logger: where the log's lines go, and the command that sends them. LibConsoleLogger is optional, and the support
-- log has no switch of the add-on's own: it follows the library's. Where the library is loaded and enabled (its own
-- settings page, "Console Logger", or LibConsoleLogger:Enable()), each line goes to its buffer under the add-on's
-- scope ("[GuildMarket] "), never to chat; else no line is made at all (Log.To(nil)), so a player without the
-- library, or with it switched off, pays for none of the log, and the diagnostics measure nothing. The buffer is
-- exported to the owner's Mac from the library's settings page, or with
--
--   /gm export             (or /guildmarket export, where another add-on holds /gm)
--
--   Logger.Decide()    reads once, as the facts open (the settings page tells it, with the parts), whether the
--                      library is loaded and says it is enabled (LibConsoleLogger:IsEnabled()): on, lines go to its
--                      buffer; off, nowhere. A change of the library's switch takes effect at the next UI load.
--                      Until it is read, lines wait in Log. Log.On() says which holds
--
-- As its file loads, Logger switches Log's strict areas off for play (an area not listed is written under "log",
-- never thrown) and registers the command. The library has loaded before the facts open, since it is an optional
-- dependency and so loads ahead. The game's own source holds no /gm (lang/en_client.lua, its SI_SLASH_ words).
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Events = GM.Events

local Logger = {}

local scoped = nil              -- the library's logger for the add-on's scope, asked for once

local function Library()
  local lib = rawget(_G, "LibConsoleLogger")
  if type(lib) == "table" then
    return lib
  end
  return nil
end

local function Buffer(line)
  scoped:Buffer(line)
end

-- The library's logger for the add-on's scope, nil where there is none to have.
local function Scoped()
  if scoped == nil then
    local lib = Library()
    local ran, made = false, nil
    if lib and type(lib.For) == "function" then
      ran, made = Guard.Call("the logger's scope", lib.For, lib, GM.name)
    end
    scoped = ran and type(made) == "table" and type(made.Buffer) == "function" and made or false
  end
  return scoped or nil
end

-- Whether the library is loaded and says it is enabled.
local function Enabled()
  local lib = Library()
  if not lib or type(lib.IsEnabled) ~= "function" then
    return false
  end
  local ran, enabled = Guard.Call("the logger's switch", lib.IsEnabled, lib)
  return ran and enabled == true
end

function Logger.Decide()
  local on = Enabled() and Scoped() ~= nil
  Log.To(on and Buffer or nil)
end

-- The library's method of that name, where it has one.
local function Method(name)
  local lib = Library()
  return lib and type(lib[name]) == "function" and lib or nil
end

-- /gm export: asks LibConsoleLogger to export its buffer; true where it was asked.
local function Export()
  local lib = Method("Export")
  if not lib then
    return false
  end
  lib:Export()
  return true
end

Log.Strict(false)
if not Events.Command("/gm export", "export", Export) then
  Log.Add("log L01", "another add-on holds /gm: the export is /guildmarket export")
end
Events.Command("/guildmarket export", "export", Export)

GM.Logger = Logger
