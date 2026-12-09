-- Logger: where the log's lines go, and the command the owner types to send them. LibConsoleLogger is optional:
-- where it is there each line goes to its buffer under the add-on's scope ("[GuildMarket] "), never to chat; where
-- it is not, lines go nowhere. The owner exports the buffer to the Mac with
--
--   /gm export             (or /guildmarket export, where another add-on holds /gm)
--
--   Logger.Export()   asks LibConsoleLogger to export its buffer; true where it was asked
--
-- As its file loads, Logger switches Log's strict areas off for play (an area not listed is written under "log",
-- never thrown) and registers the command. At "add-on loaded" it sets the sink: the library has loaded by then,
-- since it is an optional dependency and so loads ahead. Lines written before wait in Log until then.
-- The game's own source holds no /gm (lang/en_client.lua, its SI_SLASH_ words).
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop

local Logger = {}

local function Library()
  local lib = rawget(_G, "LibConsoleLogger")
  if type(lib) == "table" then
    return lib
  end
  return nil
end

local function Drop()
end

local function Start()
  local lib = Library()
  local ran, scoped = false, nil
  if lib and type(lib.For) == "function" then
    ran, scoped = Guard.Call("the logger's scope", lib.For, lib, GM.name)
  end
  if ran and scoped and type(scoped.Buffer) == "function" then
    Log.To(function(line)
      scoped:Buffer(line)
    end)
  else
    Log.To(Drop)
  end
end

function Logger.Export()
  local lib = Library()
  if not lib or type(lib.Export) ~= "function" then
    return false
  end
  lib:Export()
  return true
end

Log.Strict(false)
Signal.On(Loop.LOADED, Start)
if not Events.Command("/gm export", "export", Logger.Export) then
  Log.Add("log", "another add-on holds /gm: the export is /guildmarket export")
end
Events.Command("/guildmarket export", "export", Logger.Export)

GM.Logger = Logger
