-- Vars: the saved variable, GuildMarketSavedVars, as the plain global table the game loads before the add-on's
-- load event and writes whole at each save. No ZO_SavedVars: its interface table hides the data from a walk of the
-- table it hands back (eso-addon-memory, Seeing whose memory it is).
--
--   Vars.READY      "saved ready" (root, account, megaserver): once, as the add-on loads. root is the saved
--                   table, made empty where nothing was saved; account is GetDisplayName(), megaserver
--                   GetWorldName(). The storage layer hears it and owns everything under root
--
-- The saved table is the one other global the add-on writes beside GuildMarket, since the game writes back the
-- global the manifest names.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Loop = GM.Loop

local Vars = {}

Vars.READY = "saved ready"
Signal.Declare(Vars.READY)

local function OnLoaded()
  local root = rawget(_G, GM.savedName)
  if type(root) ~= "table" then
    if root ~= nil then
      Log.Add("saved D01", "the saved variable was a %s, not a table: begun again empty", type(root))
    end
    root = {}
    _G[GM.savedName] = root
  end
  Signal.Emit(Vars.READY, root, GetDisplayName(), GetWorldName())
end

Signal.On(Loop.LOADED, OnLoaded)

GM.Vars = Vars
