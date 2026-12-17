-- LibSalesHistory: keeps the game's own store of each of the player's guilds' sales (the trader's category of the
-- guild history) whole as far back as its hosts ask, in the background, with no screen and no press. It holds no
-- sale: a host reads sales with the game's own functions. What a host calls is in Api.lua; README.md says how to
-- depend on it.
--
-- The files, in the order the manifest loads them, each pointing only at those above it:
--   Lib      this file: the one global, and the one copy
--   Game     the adapter of the game: what it holds of a guild's sales, its clocks, its memory pool
--   Log      lines to LibConsoleLogger where it is installed and switched on; nothing made otherwise
--   Guard    every entry from the game runs through it, so a throw never reaches the game's own call chain
--   Record   the saved data: the few numbers the game's store cannot say
--   Know     what is known of a guild: from when its sales are whole, from the game's store and the record
--   Lane     the game's own asking, run by the game's own code from the game's own entries
--   Reach    the days below the oldest sale the game holds, asked for by their two times
--   Tell     what the hosts are told, held until the library's own step is over
--   Fill     the driver: which guild, when, and when to stop
--   Api      what a host calls
--   Main     the start: the saved data opened, the game's events heard
--
-- One copy. The game loads the highest ## AddOnVersion of a library installed several times. Should the files of a
-- second copy run all the same, each leaves at its first lines and the first copy stands as it is.
local existing = rawget(_G, "LibSalesHistory")
if type(existing) == "table" and type(existing.internal) == "table" then
  return
end

LibSalesHistory = {
  name = "LibSalesHistory",
  version = 4,                -- the manifest's ## AddOnVersion: a host that needs a later one asks by DependsOn
  internal = {},              -- the library's own parts; no host reads or writes it
}
