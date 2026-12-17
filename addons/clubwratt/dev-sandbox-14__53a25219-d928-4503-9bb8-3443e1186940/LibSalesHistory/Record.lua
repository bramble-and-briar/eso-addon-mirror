-- Record: the library's saved data, the few numbers the game's own store of a guild's sales cannot say. Everything
-- else (which sales are held, where the holes are, whether a guild is up to date) is read from the game each time
-- it is needed and never copied here. James, 2026-12-16: "we should actually leverage ZeniMax's client-side game
-- cache that already exists", and of what to save: "When the game's cache holds nothing, we don't know if we've
-- already requested that or not. We don't know if it's actually a blank fill or not. That's the data I think that
-- we should store".
--
-- Saved, by megaserver (guild ids are a megaserver's own). Every value is a number; the keys are these field names,
-- guild ids and the megaserver's name (a few bytes: no saved string comes near the 2,000 bytes that fail a save):
--   LibSalesHistorySavedVars = { v = 2, worlds = { [megaserver] = world } }
--   world = {
--     run       when the run of the game these numbers were last opened in began (Game.RunStart): what the server
--               answered in an earlier run is not taken for truth in this one (below)
--     lane      when the game last refused the lane (seconds; 0: never, or it has worked since)
--     laneStep  how many refusals in a row: the back-off's step (0: none since it last worked)
--     day       the day (days since 1970) the asks are counted of
--     asks      the asks the library has had the game make that day
--     guilds    { [guild id] = record }
--   }
--   record, every time in seconds, 0 where there is none:
--     none        the game last answered an ask of the guild holding no sale of it: the guild had no sale then.
--                 0 again as soon as the game holds a sale of it. A truth of this run alone
--     floorFrom, floorTo
--                 the blank stretch: the game was asked for every sale of the guild from floorFrom up to floorTo
--                 (the time of the oldest sale it held then) and the server had none. A guild younger than the
--                 days wanted is whole by it. A truth of this run alone
--     rest        the fill left the guild short (the game had no more of it): it rests a day
--     restReach   how far down from the present the game held its sales with none missing as it was left short
--                 (the time of the oldest of them; 0: it held none up to date)
--     quiet       the game did not answer for the guild at all: nothing of it is asked until the back-off ends
--     quietStep   how many silences in a row: the back-off's step (0 again at the guild's first answer)
-- Why each is saved: `none` and the blank stretch are what the game's store cannot say (James's words above), kept
-- across the UI loads of one run; `rest`, `restReach`, `quiet`, `quietStep`, `lane` and `laneStep` keep a refusal or
-- a silence from being asked again at every UI load and every start of the game; `day` and `asks` keep the day's
-- ceiling whole across UI loads. A save that fails or is absent costs asks, never truth: the library then behaves as
-- freshly installed.
--
-- What is taken for truth. The game's store is the truth; of the numbers saved only `none` and the blank stretch say
-- anything about which sales there are, and only those written in this run of the game are believed: at the first
-- UI load of a new run they are let go (the server's answers of an earlier run are not this run's knowledge).
--
-- Saved data that is not of this file's shape (an older version, a field missing or of a wrong type, a number out of
-- its range, a guild id that is no number) is let go whole, the world it is in made anew: never half-read.
--
--   Record.Open()            opens the megaserver's world in the saved global (made where absent, made anew where
--                            its shape is not this file's), as the add-on loads
--   Record.World()           the world, or nil before Open
--   Record.Peek(guildId)     the guild's record to read; one of all zeros where it has none (never written to)
--   Record.Of(guildId)       the guild's record to write, made where absent; only for a guild of his (else it throws:
--                            nothing of a guild he is not in is saved)
--   Record.Drop(guildId)     the guild's record goes (he left it)
--   Record.Keep()            the records of guilds the player is in no more go
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Log = I.Log

local Record = {}

local VERSION = 2
local DAY = 86400
local SLACK_S = DAY             -- a saved time this far past the console's clock is still taken (its clock set back)
local RUN_SLACK_S = 30          -- the game run's start, read at two UI loads of one run, agrees within this (the
                                -- calendar clock has whole seconds; the console may correct its clock meanwhile)
Record.STEPS_MOST = 10          -- a back-off's step stops here: 5 min doubled 9 times passes a day, its cap (Fill)
local ASKS_MOST = 100000        -- a day's asks above this are no count the library made (Fill: 360 a day)
local FIELDS = { "none", "floorFrom", "floorTo", "rest", "restReach", "quiet", "quietStep" }
local TIMES = { none = true, floorFrom = true, floorTo = true, rest = true, restReach = true, quiet = true }
local ZERO = { none = 0, floorFrom = 0, floorTo = 0, rest = 0, restReach = 0, quiet = 0, quietStep = 0 }

local world = nil

local function Number(value, most)
  return type(value) == "number" and value == value and value >= 0 and value <= most
end

local function ValidRecord(record, latest)
  if type(record) ~= "table" then
    return false
  end
  for i = 1, #FIELDS do
    local field = FIELDS[i]
    if not Number(record[field], TIMES[field] and latest or Record.STEPS_MOST) then
      return false
    end
  end
  return true
end

local function ValidWorld(w, latest)
  if type(w) ~= "table" or not Number(w.run, latest) or not Number(w.lane, latest)
      or not Number(w.laneStep, Record.STEPS_MOST) or not Number(w.day, latest / DAY)
      or not Number(w.asks, ASKS_MOST) or type(w.guilds) ~= "table" then
    return false
  end
  for id, record in pairs(w.guilds) do
    if type(id) ~= "number" or not ValidRecord(record, latest) then
      return false
    end
  end
  return true
end

-- A new run of the game: what the server answered in the last one is let go; the rests and back-offs stay.
local function NewRun(w, run)
  for _, record in pairs(w.guilds) do
    record.none, record.floorFrom, record.floorTo = 0, 0, 0
  end
  w.run = run
end

function Record.Open()
  local saved = rawget(_G, "LibSalesHistorySavedVars")
  if type(saved) ~= "table" or saved.v ~= VERSION or type(saved.worlds) ~= "table" then
    if saved ~= nil then
      Log.Add("saved: the saved data is not of this version's shape: begun anew")
    end
    saved = { v = VERSION, worlds = {} }
    LibSalesHistorySavedVars = saved
  end
  local name = Game.World()
  local w = saved.worlds[name]
  local run = Game.RunStart()
  if not ValidWorld(w, Game.Seconds() + SLACK_S) then
    if w ~= nil then
      Log.Add("saved: the saved data of %s is not of this version's shape: begun anew", tostring(name))
    end
    w = { run = run, lane = 0, laneStep = 0, day = 0, asks = 0, guilds = {} }
    saved.worlds[name] = w
  elseif math.abs(w.run - run) > RUN_SLACK_S then
    NewRun(w, run)
  end
  world = w
  return w
end

function Record.World()
  return world
end

function Record.Peek(guildId)
  return world and world.guilds[guildId] or ZERO
end

function Record.Of(guildId)
  if not Game.Mine(guildId) then
    error("a record is written only for a guild of the player's (" .. tostring(guildId) .. ")", 2)
  end
  local record = world.guilds[guildId]
  if not record then
    record = { none = 0, floorFrom = 0, floorTo = 0, rest = 0, restReach = 0, quiet = 0, quietStep = 0 }
    world.guilds[guildId] = record
  end
  return record
end

function Record.Drop(guildId)
  if world then
    world.guilds[guildId] = nil
  end
end

function Record.Keep()
  if not world or GetNumGuilds() == 0 then       -- (no guild listed yet: nothing is let go on the game's silence)
    return
  end
  for id in pairs(world.guilds) do
    if not Game.Mine(id) then
      world.guilds[id] = nil
    end
  end
end

I.Record = Record
