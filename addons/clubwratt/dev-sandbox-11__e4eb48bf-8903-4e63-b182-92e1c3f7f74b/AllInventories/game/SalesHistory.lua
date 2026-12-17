-- SalesHistory: James's library LibSalesHistory, where installed (## OptionalDependsOn: LibSalesHistory, so its
-- files load first): the one file that names it. The library fills the game's own store of every guild's sales by
-- itself and says how far back each guild's store is whole; it holds no sale (its src/Api.lua header). Only its
-- documented interface is called: IsWhole and RegisterCallback with GUILD_CHANGED. A library missing, lacking
-- either, or throwing answers as one that says nothing is whole: a throw is told once as a fault (AI.Fault, counted
-- on /ai) and nothing else changes.
--
--   SalesHistory.IsWhole(guildId, sinceS) -> true | false   every sale of the guild from sinceS to now is in the
--                                            game's store, as the library says (LibSalesHistory:IsWhole)
--   SalesHistory.OnGuild(fn) -> text         fn(guildId) as the library tells a guild's store may have moved
--                                            (GUILD_CHANGED); the text says what was found, for the load line
local AI = AllInventories

local SalesHistory = {}

local FAULT = "LibSalesHistory"

local function Library()
  local lib = rawget(_G, "LibSalesHistory")
  return type(lib) == "table" and lib or nil
end

local function Ask(lib, guildId, sinceS)
  return lib:IsWhole(guildId, sinceS)
end

function SalesHistory.IsWhole(guildId, sinceS)
  local lib = Library()
  if not lib then
    return false
  end
  local ok, whole = pcall(Ask, lib, guildId, sinceS)
  if not ok then
    AI.Fault(FAULT, tostring(whole))
    return false
  end
  return whole == true
end

local function Register(lib, fn)
  lib:RegisterCallback(lib.GUILD_CHANGED, fn)
end

function SalesHistory.OnGuild(fn)
  local lib = Library()
  if not lib then
    return "not installed: a listing sold stays counted until its guild's listings are read again or it expires"
  end
  local ok, err = pcall(Register, lib, AI.Guard("sales history: a guild's store moved", fn))
  if not ok then
    AI.Fault(FAULT, tostring(err))
    return "installed, its callback refused: listings sold are taken off at each arrival only"
  end
  return "installed: a listing sold is taken off where the library says its guild's sales are whole"
end

AI.SalesHistory = SalesHistory
