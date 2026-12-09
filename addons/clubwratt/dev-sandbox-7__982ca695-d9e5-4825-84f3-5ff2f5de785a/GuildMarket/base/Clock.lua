-- Clock: the two clocks the add-on reads, each through a function that can be set. The game's adapter sets them
-- to the game's clocks as the add-on starts; a test sets them to its own. Until they are set both read 0.
--
--   Clock.Ms()                     the frame clock, in milliseconds: for deadlines, time-outs and what work took
--   Clock.Seconds()                the calendar clock, in seconds: for when a thing happened
--   Clock.Set(msFn, secondsFn)     sets where both read from
--
-- Clock.Ms and Clock.Seconds stay the same two functions for good, so a file may keep one in a local.
local GM = GuildMarket

local Clock = {}

local function Zero()
  return 0
end

local readMs, readSeconds = Zero, Zero

function Clock.Ms()
  return readMs()
end

function Clock.Seconds()
  return readSeconds()
end

function Clock.Set(msFn, secondsFn)
  if type(msFn) ~= "function" or type(secondsFn) ~= "function" then
    error("Clock.Set takes two functions: the frame clock and the calendar clock", 2)
  end
  readMs, readSeconds = msFn, secondsFn
end

GM.Clock = Clock
