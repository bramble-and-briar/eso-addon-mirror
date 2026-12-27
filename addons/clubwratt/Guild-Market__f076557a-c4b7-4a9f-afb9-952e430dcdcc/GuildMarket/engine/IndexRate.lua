-- IndexRate: what one unit of an item's making costs, in ms, as the index's makings have shown it, so that a job
-- can tell whether a making fits the share of the frame it has (Work.Fits) and a feature how long one will take.
--
--   IndexRate.Took(units, ms)    a making of `units` (engine/Index's Units: BASE and its facts' class) took `ms`
--   IndexRate.Ms(units) -> ms    what a making of so many units is expected to take: by FIRST_MS a unit until the first
--                                sample
--   IndexRate.Reset()            nothing learned (for the tests: a UI load)
--   IndexRate.Class(n) -> class  the whole number of bits that holds n, up to 15: the class of an item's facts, so
--                                that its making is BASE and 2 to the class units
--
-- What a making costs a unit, in ms: learned from the makings alone, in samples of SAMPLE_MS or more (the console's
-- clock counts whole milliseconds), upward by RATE_UP times at the most a sample and by RATE_DOWN downward. The scheduler's own rate of a job is of all its pieces, and a
-- look of the sweep costs next to nothing: by that rate an hourly round's looks made the longest item seem to fit
-- a light frame. One sample may hold a stall that is no making's (the collector, another add-on's work in the
-- frame): taken whole it taught a rate at which nothing fit, and in a light place only what fits is made, so no
-- later sample brought it down. So a sample raises the rate by so much and no more.
local GM = GuildMarket

local SAMPLE_MS, RATE_DOWN, RATE_UP = 4, 0.25, 2
local FIRST_MS = 0.02           -- the console's: 25,269 items of some 16 units in 8,452 ms (console.log 52167), and
                                -- 40 ms for one of 2,000 facts (52148)
local makeRate, tookMs, tookUnits = nil, 0, 0
local IndexRate = {}

-- A making of `units` took `ms`: the rate moves once a sample is whole.
function IndexRate.Took(units, ms)
  tookMs, tookUnits = tookMs + ms, tookUnits + units
  if tookMs >= SAMPLE_MS then
    local saw = tookMs / tookUnits
    makeRate = makeRate or FIRST_MS   -- (the first sample too may hold a frame's stall: it raises the rate as any other does)
    if saw > makeRate then
      makeRate = saw < makeRate * RATE_UP and saw or makeRate * RATE_UP
    else
      makeRate = makeRate + (saw - makeRate) * RATE_DOWN
    end
    tookMs, tookUnits = 0, 0
  end
end

function IndexRate.Ms(units)
  return units * (makeRate or FIRST_MS)
end

function IndexRate.Reset()
  makeRate, tookMs, tookUnits = nil, 0, 0
end

function IndexRate.Class(n)
  local class = 0
  while n >= 1 and class < 15 do
    n, class = n / 2, class + 1
  end
  return class
end

GuildMarket.IndexRate = IndexRate
