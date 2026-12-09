-- Guard: every way the game enters the add-on (an event, a callback, a hook, a frame's update) runs through
-- here, so a throw in the add-on never reaches the game's own call chain. A throw is written to the log once for
-- its label and text, counted, and swallowed.
--
--   Guard.Wrap(label, fn)        returns a function that runs fn with its arguments and returns what fn returns;
--                                where fn throws it returns nothing. It never throws
--   Guard.Call(label, fn, ...)   the same for one call: returns true and fn's results, or false and the error
--   Guard.Thrown()               how many throws were caught since the add-on loaded
--   Guard.Doors(enter, leave)    sets the one observer of the add-on's doors: enter() as the outermost guarded
--                                entry begins and leave(label) as it returns. A guarded call made inside another
--                                is not a door. Guard.Doors(nil, nil) takes the observer away; with none set a
--                                door costs one comparison
--
-- A guarded call that does not throw makes no garbage: results pass through as they are, never in a table.
local GM = GuildMarket
local Log = GM.Log

local Guard = {}

-- How many different throws (a label and a text) are remembered so each is written once. Past this many, a throw
-- not yet remembered is counted and not written, so texts that differ every time cannot fill the log.
local REMEMBERED_MOST = 100

local depth = 0
local doorEnter, doorLeave = nil, nil
local doorOpen = false      -- the observer heard enter() for the entry under way, so it is owed leave(label)
local thrown = 0
local written, writtenCount = {}, 0

local function Report(label, err)
  thrown = thrown + 1
  local text = tostring(err)
  local key = tostring(label) .. "\n" .. text
  if written[key] or writtenCount >= REMEMBERED_MOST then
    return
  end
  written[key] = true
  writtenCount = writtenCount + 1
  Log.Add("error", "%s: %s", tostring(label), text)
  if writtenCount == REMEMBERED_MOST then
    Log.Add("error", "%.0f different errors written: later ones are counted and not written", REMEMBERED_MOST)
  end
end

-- The guarded call has returned: the door is left, a throw reported, and pcall's results passed on as they are.
local function Leave(label, ran, ...)
  depth = depth - 1
  if depth == 0 and doorOpen then
    doorOpen = false
    if doorLeave then
      pcall(doorLeave, label)
    end
  end
  if not ran then
    Report(label, (...))
  end
  return ran, ...
end

function Guard.Call(label, fn, ...)
  depth = depth + 1
  if depth == 1 and doorEnter then
    doorOpen = true
    pcall(doorEnter)
  end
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

function Guard.Doors(enter, leave)
  doorEnter, doorLeave = enter, leave
end

GM.Guard = Guard
