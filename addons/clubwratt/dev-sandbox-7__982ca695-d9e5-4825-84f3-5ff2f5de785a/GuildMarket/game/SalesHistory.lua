-- SalesHistory: the library LibSalesHistory, which Guild Market requires (## DependsOn: LibSalesHistory>=2, the game
-- loads no Guild Market without it), and which fills the game's own store of each of his guilds' sales by itself,
-- every guild he is in, in the background, with the game's own code making each ask: the one file of Guild Market
-- that names it. Guild Market asks the game for no history itself, and asks the library for nothing: it reads it, and
-- may hold it off. It holds no sale: the sales are read from the game's store, as ever (capture/History). Only the
-- library's documented interface is called (its src/Api.lua header); every number of the library's (its span, its
-- day's asks) is the library's own and is read from it where needed, never written here.
--
--   SalesHistory.Present()      whether the library's global is there. Asked at the load event, when every add-on's
--                               files have run (the dependency loads it first); false only where something loads
--                               Guild Market without it (the tests' worlds that leave it out), and then nothing else
--                               here is called but Rests, which answers nil
--   SalesHistory.Host()         its two callbacks are heard from now on, as GUILD and STATE. Once a UI load
--   SalesHistory.Hold(on)       Guild Market holds the library off (nothing is asked while it holds), or lets it go;
--                               the library bounds how long holds keep it off in all (its Hold, Api.lua)
--   SalesHistory.WholeSince(guildId) -> time or nil   from that time (seconds) to now the game's store holds every
--                               sale of the guild, a stretch the library asked for and found empty counted as held
--   SalesHistory.Filling() -> guildId or nil   the guild the library is filling now; nil where it fills none
--   SalesHistory.Waits()        the library waits to begin (another add-on's own ask of the game is out)
--   SalesHistory.Span() -> days  the library's span, its SPAN_DAYS (nil where the library is not working)
--   SalesHistory.Progress() -> daysHeld, daysAll, guildsDone, guilds   the whole of its work as one measure: each
--                               guild of his with a guild store counts the library's span, one it is done with
--                               (whole, or resting) all of it; daysHeld / daysAll never falls back over a fill
--   SalesHistory.Rests(guildId) -> why, time   where the library asks nothing of the guild for now: why, one of
--                               SHORT (the game has no more of it), SILENT (the game did not answer for it), TRIED
--                               (its newest sales were asked for once this UI load), LIBRARY (the library itself
--                               rests), and when it is asked again (seconds since 1970; 0: at the next UI load);
--                               nil where it does not rest, or where the library is not there
--   SalesHistory.Unavailable() -> why, time   where the library cannot fill: why, one of GAME (this version of the
--                               game lacks what its technique needs: until the game changes), REFUSED (the game refused
--                               its request, or the request did not run or failed: it asks again at `time`, seconds
--                               since 1970; 0: not before the next UI load), BROKEN (the library's own call threw, or it
--                               lacks a function Guild Market calls: until it is mended); nil where it can fill
--   SalesHistory.GUILD          "sales history guild" (guildId): a guild's WholeSince or state may have moved (each
--                               answer moves it; a guild he joins or leaves is told too)
--   SalesHistory.STATE          "sales history state": the library's state moved (a fill began or ended, a turn to
--                               the next guild, a pause)
-- The library tells both after its own step is over, never inside the game's call; each is heard under its own guard.
-- Every call answers in numbers, booleans, nil or the constants here, and makes nothing.
-- One guard (Call): every call into the library goes through it. A library that lacks the function, or whose call
-- throws, answers nil (the throw written by Guard), and the library reads BROKEN from then on: it is called no more
-- this UI load, so one throw is all, and Guild Market goes on with what it holds (the listings seen at traders); no
-- call of the library's can stop its load or a screen.
local GM = GuildMarket
local Guard = GM.Guard
local Signal = GM.Signal

local SalesHistory = {}

SalesHistory.GUILD = "sales history guild"
SalesHistory.STATE = "sales history state"
Signal.Declare(SalesHistory.GUILD)
Signal.Declare(SalesHistory.STATE)

SalesHistory.SHORT, SalesHistory.SILENT, SalesHistory.TRIED, SalesHistory.LIBRARY = "short", "silent", "tried",
  "library"
SalesHistory.GAME, SalesHistory.REFUSED, SalesHistory.BROKEN = "game", "refused", "broken"

local broken = false          -- a call of the library's threw, or it lacked the function: BROKEN from then on

local function Library()
  return rawget(_G, "LibSalesHistory")
end

function SalesHistory.Present()
  return type(Library()) == "table"
end

local function Answer(ran, ...)
  if ran then
    return ...
  end
  broken = true
end

-- The one guard: the library's function `name` called with a colon, under Guard (`label`: Guard's words for it).
local function Call(name, label, ...)
  if broken then
    return
  end
  local lib = Library()
  local fn = type(lib) == "table" and lib[name]
  if type(fn) ~= "function" then
    broken = true
    Guard.Call(label, error, "LibSalesHistory has no " .. name)
    return
  end
  return Answer(Guard.Call(label, fn, lib, ...))
end

-- A constant of the library's, or nil.
local function Constant(name)
  local lib = Library()
  return type(lib) == "table" and lib[name] or nil
end

local OnGuild = Guard.Wrap("LibSalesHistory's guild changed", function(guildId)
  Signal.Emit(SalesHistory.GUILD, guildId)
end)

local OnState = Guard.Wrap("LibSalesHistory's state changed", function()
  Signal.Emit(SalesHistory.STATE)
end)

function SalesHistory.Host()
  Call("RegisterCallback", "LibSalesHistory:RegisterCallback", Constant("GUILD_CHANGED"), OnGuild)
  Call("RegisterCallback", "LibSalesHistory:RegisterCallback", Constant("STATE_CHANGED"), OnState)
end

function SalesHistory.Hold(on)
  Call("Hold", "LibSalesHistory:Hold", GM.name, on)
end

function SalesHistory.WholeSince(guildId)
  return Call("WholeSince", "LibSalesHistory:WholeSince", guildId)
end

function SalesHistory.Filling()
  local state, detail = Call("State", "LibSalesHistory:State")
  return state ~= nil and state == Constant("FILLING") and detail or nil
end

function SalesHistory.Waits()
  local state, detail = Call("State", "LibSalesHistory:State")
  return state ~= nil and state == Constant("PAUSED") and detail == Constant("ASKING")
end

function SalesHistory.Span()
  local span = Constant("SPAN_DAYS")
  return type(span) == "number" and span or nil
end

function SalesHistory.Progress()
  local held, all, done, count = Call("Progress", "LibSalesHistory:Progress")
  if type(held) ~= "number" or type(all) ~= "number" or type(done) ~= "number" or type(count) ~= "number" then
    return 0, 0, 0, 0
  end
  return held, all, done, count
end

function SalesHistory.Rests(guildId)
  if not SalesHistory.Present() then
    return nil
  end
  local state, time, why = Call("GuildState", "LibSalesHistory:GuildState", guildId)
  if state == nil or state ~= Constant("RESTING") then
    return nil
  end
  return why == Constant("SHORT") and SalesHistory.SHORT or why == Constant("SILENT") and SalesHistory.SILENT
    or why == Constant("TRIED") and SalesHistory.TRIED or SalesHistory.LIBRARY, type(time) == "number" and time or 0
end

function SalesHistory.Unavailable()
  if not SalesHistory.Present() then
    return nil
  end
  local state, detail, why = Call("State", "LibSalesHistory:State")
  if broken then
    return SalesHistory.BROKEN, 0
  elseif state == Constant("UNAVAILABLE") then
    return SalesHistory.GAME, 0
  elseif state == Constant("RESTING") and why ~= nil and (why == Constant("END_REFUSED")
      or why == Constant("END_NOT_RUN") or why == Constant("END_FAILED")) then
    return SalesHistory.REFUSED, type(detail) == "number" and detail or 0
  end
  return nil
end

GM.SalesHistory = SalesHistory
