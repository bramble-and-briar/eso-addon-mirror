-- Guard: every way the game enters the library (an event, an update, a function of the library's that the game's
-- own code calls) runs through here, so a throw in the library never reaches the game's own call chain. That
-- matters most inside the game's frame: a throw there stops the game's directional-input loop for good
-- (zo_directionalinput.lua:152-170 has no protection). A throw is written to the log once for its kind (its label
-- and its text's first line), counted, and swallowed.
--
--   Guard.Call(label, fn, ...)   runs fn: returns true and fn's results, or false and the error. It never throws
--   Guard.Wrap(label, fn)        returns a function that runs fn with its arguments and returns what fn returns;
--                                where fn throws it returns nothing. It never throws
--   Guard.Thrown()               how many throws were caught since the library loaded
--   Guard.OnThrow(fn)            fn(label) after each throw caught (Fill ends what it was doing)
--
-- A guarded call that does not throw makes no garbage: results pass through as they are, never in a table.
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Log = I.Log

local Guard = {}

local WRITTEN_MOST = 20        -- kinds of throw written; later kinds are counted and not written

local find, sub = string.find, string.sub
local thrown = 0
local written, writtenCount = {}, 0
local onThrow = nil

local function Report(label, err)
  thrown = thrown + 1
  local text = tostring(err)
  local cut = find(text, "\n", 1, true)
  local key = tostring(label) .. "\n" .. (cut and sub(text, 1, cut - 1) or text)
  if not written[key] and writtenCount < WRITTEN_MOST then
    written[key], writtenCount = true, writtenCount + 1
    Log.Add("error: %s: %s", tostring(label), text)
  end
  if onThrow then
    pcall(onThrow, label)
  end
end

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
    return Results(Leave(label, pcall(fn, ...)))
  end
end

function Guard.Thrown()
  return thrown
end

function Guard.OnThrow(fn)
  onThrow = fn
end

I.Guard = Guard
