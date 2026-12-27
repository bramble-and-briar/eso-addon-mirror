-- Guard: every way the game enters the add-on (an event, a callback, a hook, a frame's update) runs through
-- here, so a throw in the add-on never reaches the game's own call chain. A throw is written to the log once a
-- UI load for its kind (its label and its text's first line), with its whole text, counted, and swallowed; a
-- kind's repeats are only counted, and told in one line as their count reaches 10, 100, 1,000 ... and at Tally.
--
--   Guard.Wrap(label, fn)        returns a function that runs fn with its arguments and returns what fn returns;
--                                where fn throws it returns nothing. It never throws
--   Guard.Call(label, fn, ...)   the same for one call: returns true and fn's results, or false and the error
--   Guard.Thrown()               how many throws were caught since the add-on loaded
--   Guard.Tally()                writes, for each kind written whose repeats grew since they were last told, one
--                                line of how many times it came again (game/Loop calls it as the UI goes)
--
-- A guarded call that does not throw makes no garbage: results pass through as they are, never in a table.
local GM = GuildMarket
local Log = GM.Log

local Guard = {}

-- How many kinds of throw (a label and the first line of its text) are remembered so each is written once. Past
-- this many, a throw of a kind not yet remembered is counted and not written, so texts that differ every time
-- cannot fill the log.
local REMEMBERED_MOST = 100

local find, sub = string.find, string.sub

local thrown = 0
local written, writtenCount = {}, 0   -- by kind: its number among those written; how many are written
local kinds, again, told = {}, {}, {}  -- by number: the kind, the times it came again, the count last told

-- A throw's kind: its label and its text's first line. On the console the text goes on with the game's traceback
-- and each frame's locals, which differ from one call to the next (a row's number), so the same fault at another
-- row is the same kind; the key copies only that first line, and the rest is written once, with the first.
local function Kind(label, text)
  local cut = find(text, "\n", 1, true)
  return tostring(label) .. "\n" .. (cut and sub(text, 1, cut - 1) or text)
end

-- One line of how many times a kind written came again this UI load.
local function Tell(k)
  told[k] = again[k]
  Log.Add("error E01", "%s came again %.0f time(s) this UI load, written once above", (string.gsub(kinds[k], "\n", ": ")),
    again[k])
end

-- Whether a count is 10, 100, 1,000 ...: the counts a repeat is told at.
local function Round(n)
  local power = 10
  while power < n do
    power = power * 10
  end
  return power == n
end

local function Report(label, err)
  thrown = thrown + 1
  local text = tostring(err)
  local key = Kind(label, text)
  local k = written[key]
  if k then
    again[k] = again[k] + 1
    if Round(again[k]) then
      Tell(k)
    end
    return
  end
  if writtenCount >= REMEMBERED_MOST then
    return
  end
  writtenCount = writtenCount + 1
  written[key], kinds[writtenCount], again[writtenCount], told[writtenCount] = writtenCount, key, 0, 0
  Log.Add("error E01", "%s: %s", tostring(label), text)
  if writtenCount == REMEMBERED_MOST then
    Log.Add("error E01", "%.0f different errors written: later ones are counted and not written", REMEMBERED_MOST)
  end
end

function Guard.Tally()
  for k = 1, writtenCount do
    if again[k] > told[k] then
      Tell(k)
    end
  end
end

-- The guarded call has returned: a throw is reported, and pcall's results passed on as they are.
local function Leave(label, ran, ...)
  if not ran then
    Report(label, (...))
  end
  return ran, ...
end

function Guard.Call(label, fn, ...)
  return Leave(label, pcall(fn, ...))
end

local function Results(ran, ...)
  if ran then
    return ...
  end
end

function Guard.Wrap(label, fn)
  return function(...)
    return Results(Guard.Call(label, fn, ...))
  end
end

function Guard.Thrown()
  return thrown
end

GM.Guard = Guard
