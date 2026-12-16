-- Log: the one writer of log lines. A line is its area, its code, a colon and its text ("work W01: ..."), so a reader
-- of an export finds every line of one kind by its first word, and every line of one question by its code. The
-- code ties the line to its entry in tools/logs.json, kept out of the add-on's folder: the question its lines answer
-- and its end, kept for good or until a named observation closes the question (tools/logs holds every call to it).
--
--   Log.Add(area, text, ...)   writes one line; `area` is a string literal "<area> <CODE>" (an area of the list
--                              below, a capital and two or three digits); the values fill the text as Text.Format
--                              fills a format
--   Log.Once(key, area, text, ...)   Log.Add the first time `key` is met since the add-on loaded; nothing after:
--                              a refusal that can come again and again is written once
--   Log.To(sink)               sets where lines go: sink(line, area). Lines written before wait, at most
--                              200 of them (the oldest go first), and are handed to the first sink set.
--                              Log.To(nil): lines go nowhere. Those waiting are let go, and from then on a line
--                              is not made at all: Log.Add returns before its text is formatted
--   Log.On()                   true where a line goes somewhere, or may (no sink set yet: it waits); false after
--                              Log.To(nil). The support log's one answer (game/Logger sets it as the facts open, from
--                              LibConsoleLogger's own switch): a diagnostic asks it before it measures anything, and
--                              a caller whose values cost something to make asks it before making them
--   Log.Strict(on)             on (as the file loads): an area that is not "<area> <CODE>" of the list below is an
--                              error, so a test finds it. The add-on's start switches it off for play: nothing is
--                              then looked at, and the line is written as it is (tools/logs holds every call)
--   Log.AREAS                  the list of areas
--
-- A whole number in a line is written with "%.0f" or Text.Whole: "%d" stops at 31 bits on the console.
local GM = GuildMarket
local Text = GM.Text
local match = string.match

local Log = {}

-- Every area a line may be written under. A new kind of line adds its area here.
Log.AREAS = {
  "error",    -- a throw caught by Guard
  "log",      -- the log's own: lines that went unwritten, an area not listed
  "work",     -- what a job took where it took a second or more; the steps that overran, by job, as one goes
  "flow",     -- a flow that ended another way than done; a wait that timed out
  "mem",      -- the pool and the heap; work refused for want of room
  "reading",  -- how long from an ask to the first rows
  "scan",     -- what a scan read and changed
  "saved",    -- what the saved tree weighs by part
  "start",    -- the add-on's start: the saved tree opened or refused
  "facts",    -- a fact refused or a store's upkeep
  "item",     -- every input of one item's price, when its pages open
  "engine",   -- the index and the readings: what was stale, what was made
  "capture",  -- what was read from the game outside a scan: history, own listings, answers, the outside table
  "buy",      -- a purchase, step by step
  "ui",       -- a screen shown, hidden, or one that gave back late
  "code",     -- what the add-on's code took of the pool as its files ran
  "status",   -- the status the player asked for: what is kept, the last reads, the outside table
  "sell",     -- the Create Listing screen: a listing's start price, the buttons added to the screen
  "trader",   -- the add-on on the trader's own screen: its buttons and marks placed, an alert told there
  "step",     -- a step of the add-on's, put on the trail and the saved data asked to be written at once
  "dump",     -- the market data written by /gm export data, in plain numbers (features/probe)
  "sale",     -- the counts a sale model is checked on, once a UI load (engine/SaleCount)
}

local WAITING_MOST = 200

local known = {}
for i = 1, #Log.AREAS do
  known[Log.AREAS[i]] = true
end

local strict = true
local sink = nil
local off = false             -- Log.To(nil): no line is made
-- The lines that wait for a sink: a ring of WAITING_MOST places. `oldest` is the place of the oldest line kept,
-- `waiting` how many are kept, `gone` how many were written over.
local lines, areas = {}, {}
local oldest, waiting, gone = 1, 0, 0

local function Keep(line, area)
  local at = (oldest + waiting - 1) % WAITING_MOST + 1
  if waiting == WAITING_MOST then
    oldest = oldest % WAITING_MOST + 1
    gone = gone + 1
  else
    waiting = waiting + 1
  end
  lines[at], areas[at] = line, area
end

-- A sink that throws loses its line and nothing else.
local function Hand(line, area)
  pcall(sink, line, area)
end

function Log.Add(area, text, ...)
  if off then
    return
  end
  if strict and not known[type(area) == "string" and match(area, "^(%l+) %u[0-9][0-9][0-9]?$") or ""] then
    error("Log.Add: \"" .. tostring(area) .. "\" is no \"<area> <CODE>\" of Log.AREAS", 2)
  end
  local line = area .. ": " .. Text.Format(text, ...)
  if sink then
    Hand(line, area)
  else
    Keep(line, area)
  end
end

local once = {}                -- the keys Log.Once has written for

function Log.Once(key, area, text, ...)
  if not off and not once[key] then
    once[key] = true
    Log.Add(area, text, ...)
  end
end

function Log.On()
  return not off
end

function Log.To(fn)
  sink, off = fn, fn == nil
  if off then
    for i = 1, WAITING_MOST do
      lines[i], areas[i] = nil, nil
    end
    oldest, waiting, gone = 1, 0, 0
    return
  end
  if gone > 0 then
    Log.Add("log L02", "%s earlier line(s) went unwritten: more than %s waited", Text.Whole(gone),
      Text.Whole(WAITING_MOST))
  end
  for i = 0, waiting - 1 do
    local at = (oldest + i - 1) % WAITING_MOST + 1
    Hand(lines[at], areas[at])
    lines[at], areas[at] = nil, nil
  end
  oldest, waiting, gone = 1, 0, 0
end

function Log.Strict(on)
  strict = on and true or false
end

GM.Log = Log
