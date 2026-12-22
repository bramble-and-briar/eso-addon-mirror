-- MarketReadOn: how much of its match the Market reads. A reading hands STEP rows; as the cursor comes within
-- AHEAD rows of their end, the reading goes on for STEP more (Readings.More): the rows on show stand, with their
-- figures, and the next ones by the sort come in after them. James, 2026-12-20: "I'm also curious if you think that
-- we can limit the first market tab to way fewer listings being shown and potentially implement pagination or an
-- infinite scroll if needed".
--
--   ReadOn.FIRST, ReadOn.STEP     the rows of the first screen, and the rows a reading hands at first and at each
--                                 step on
--   ReadOn.Ask(S, left)           the cursor stands `left` rows from the end of the rows of the place whose state
--                                 is S (features/market/View.lua): within AHEAD of it, the reading goes on. Asked
--                                 while a reading, a weave or a count is under way, it is kept in S.wants for that
--                                 one's end; a list of his (the Buy List, the Shopping List), a reading refused or
--                                 failed, or a match passed whole reads on no further
--   ReadOn.Soon(S)                the step on kept in S.wants, asked at the next frame: out of the step of the
--                                 reading or weave whose end it waited for, which is still under way
--   ReadOn.Ended(S, R)            a step on has ended: its line (R02)
--
-- The numbers. The pad held moves 8 units a step at 60 frames a second, four times as fast once it has accelerated
-- (libraries/zo_movementcontroller: 30 rows a second at the most). A step on is a pass of the index and its rows
-- priced: on his console a reading's first screen (the pass and its first 13 items priced) stands 55 to 84 ms after
-- the ask, and each item priced after it takes 3.8 to 6.2 ms of the frames (console.log 129098-129840, R01: (last -
-- first ms) / (rows + 64 spares + 64 unmade)). So STEP is the least number of rows that holds the screen and the lead
-- the pad passes while STEP rows are read, AHEAD that lead. (Its rows come sooner where the reading's spares hold
-- them: Readings.More places those at once.)
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Events = GM.Events
local Readings = GM.Readings

local ReadOn = {}

ReadOn.FIRST = 13               -- the rows in sight (ui/Page.lua's ROWS)
local PAD_ROWS_S, PASS_MS, MAKE_MS = 30, 85, 6.2
ReadOn.STEP = math.ceil((ReadOn.FIRST + PAD_ROWS_S * PASS_MS / 1000) / (1 - PAD_ROWS_S * MAKE_MS / 1000))   -- 20
local STEP = ReadOn.STEP
local AHEAD = STEP - ReadOn.FIRST   -- 7

function ReadOn.Ask(S, left)
  S.wants = nil
  if left > AHEAD or not S.rows or not S.rows:Live() or S.list or S.shop or S.refused or S.failed or not S.R then
    return
  elseif S.reading or S.weaving or S.counting or S.R.pending then
    S.wants = left
    return
  end
  local n = S.R.n
  if not Readings.More(S.callers[S.side], S.spec.limit + STEP) then
    return                      -- (the match passed whole)
  end
  S.spec.limit, S.reading = S.spec.limit + STEP, true
  S.onMs, S.onLeft, S.onN, S.onMade = Clock.Ms(), left, n, S.R.made
end

function ReadOn.Soon(S)
  if S.wants and not S.later then
    S.readOn = S.readOn or function()
      S.later = nil
      if S.wants then ReadOn.Ask(S, S.wants) end
    end
    S.later = Events.Later("the market's read on", 0, S.readOn)
  end
end

function ReadOn.Ended(S, R)
  S.reading = false
  Log.Add("reading R02", "the market at %s read on at the cursor %s rows from the end: %s rows of %s matched (%s before), %s ms after the ask, %s items priced; %s passes%s",
    S.name, S.onLeft, R.n, R.matched, S.onN, Clock.Ms() - S.onMs, R.made - S.onMade, R.passes, R.failed and "; a step threw" or "")
  S.onMs = nil
end

GM.MarketReadOn = ReadOn
