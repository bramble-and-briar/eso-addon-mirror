-- Vars: the saved variable, GuildMarketSavedVars, as the plain global table the game loads before the add-on's
-- load event and writes whole at each save. No ZO_SavedVars: its interface table hides the data from a walk of the
-- table it hands back (eso-addon-memory, Seeing whose memory it is).
--
--   Vars.READY      "saved ready" (root, account, megaserver): once, as the add-on loads. root is the saved
--                   table, made empty where nothing was saved; account is GetDisplayName(), megaserver
--                   GetWorldName(). The storage layer hears it and owns everything under root
--   Vars.SaveSoon() asks the game to save within a minute, for a fact that must outlive a crash: the console
--                   writes saved data only with its own saves, and AUTO_SAVING:MarkDirty() has the game's own
--                   autosave make one (console-facts, Saved variables). Call it on a change, never per frame:
--                   each save shows the saving icon. Returns true where it was asked; false where the game has no
--                   autosave or it threw (guarded)
--
-- The saved table is the one other global the add-on writes beside GuildMarket, since the game writes back the
-- global the manifest names.
local GM = GuildMarket
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop

local Vars = {}

Vars.READY = "saved ready"
Signal.Declare(Vars.READY)

local function OnLoaded()
  local root = rawget(_G, GM.savedName)
  if type(root) ~= "table" then
    if root ~= nil then
      Log.Add("saved", "the saved variable was a %s, not a table: begun again empty", type(root))
    end
    root = {}
    _G[GM.savedName] = root
  end
  Signal.Emit(Vars.READY, root, GetDisplayName(), GetWorldName())
end

function Vars.SaveSoon()
  local saving = rawget(_G, "AUTO_SAVING")
  if type(saving) ~= "table" or type(saving.MarkDirty) ~= "function" then
    return false
  end
  return (Guard.Call("save soon", saving.MarkDirty, saving))
end

Signal.On(Loop.LOADED, OnLoaded)

GM.Vars = Vars
