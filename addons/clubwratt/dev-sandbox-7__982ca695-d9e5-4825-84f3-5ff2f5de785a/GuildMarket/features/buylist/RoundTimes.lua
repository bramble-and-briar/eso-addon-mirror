-- RoundTimes: what the wait before a question of the Buy List's round is made of. One line a round (B05), as its first
-- question comes up or, with none, as the flow the round ran in ends: when each step came, in ms from the trader's
-- opening, and what the page's reading stood behind as the page came. So an export says which step a slow question
-- waited for: the game's own screen, the trader's cooldown, its answer, the page's reading (an awaited job, work/Work)
-- or the price. The steps are heard from the signals each part tells. Nothing is measured while the support log is off.
--
--   RoundTimes.Begin()    a round begins at the trader opened last
--   RoundTimes.Over()     the flow it ran in ended: the line, where no question has come
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Work = GM.Work
local TradingHouse = GM.TradingHouse
local Loop = GM.Loop

local RoundTimes = {}

local BUY = "buy"
-- The steps of the purchase's flow that are marked, as Flow words them.
local STEPS = { ["flow \"buy\", step \"handoff: wait for the trader\""] = "ready", ["flow \"buy\", step \"buy: confirm\""] = "priced" }

local openings = 0      -- of traders, in this UI load
local round = false     -- a round runs whose line is not written
local at = {}           -- the clock by step: opening, shown, up; of the last search ready, sent, page, read; priced
local searches, jobs, first = 0, 0, nil       -- and how many jobs waited as its page came, the first of them by rank

local function Mark(step)
  if Log.On() then
    at[step] = Clock.Ms()
  end
end

local function After(step)
  return at[step] and "+" .. Text.Whole(at[step] - at.opening) or "-"
end

local function Tell(question)
  round = false
  Log.Add("buy B05", "the Buy List's round, trader %s of this UI load, ms from its opening: its screen shown %s, the Market up %s, "
    .. "search %s sent %s (%s of it waiting for the trader), its page %s, read %s, priced %s, %s%s", Text.Whole(openings),
    After("shown"), After("up"), Text.Whole(searches), After("sent"),
    Text.Whole(at.sent and at.ready and at.sent - at.ready or 0), After("page"), After("read"), After("priced"),
    question and "the question up " .. After("question") or "no question",
    at.page and "; as the page came " .. Text.Whole(jobs) .. " job(s) waited, the first \"" .. tostring(first) .. "\"" or "")
end

function RoundTimes.Begin()
  round = Log.On() and at.opening ~= nil
  searches = 0
end

function RoundTimes.Over()
  if round then
    Tell(false)
  end
end

Signal.On("trader opening", function()
  openings = openings + 1
  for step in pairs(at) do
    at[step] = nil
  end
  Mark("opening")
end)

Signal.On("trader opened", function()
  Mark("shown")
end)

Signal.On("flow step", function(name, label)
  local step = round and name == BUY and STEPS[label]
  if step then
    if step == "ready" then           -- (another search to come: the one before is no part of its wait)
      at.sent, at.page, at.read, at.priced = nil, nil, nil, nil
    end
    Mark(step)
  end
end)

Signal.On("search asked", function(_, kind)
  if round and kind == TradingHouse.ITEM then
    searches = searches + 1
    Mark("sent")
  end
end)

Signal.On("page came", function()
  if round then
    Mark("page")
    jobs, first = Work.Count(), Work.First()
  end
end)

local function Read()
  if round then
    Mark("read")
  end
end
Signal.On("search read", Read)
Signal.On("search not read", Read)

-- (Declared by features that load after this one.)
Signal.On(Loop.LOADED, function()
  Signal.On("arrival up", function()
    Mark("up")
  end)
  Signal.On("buy question up", function()
    if round then
      Mark("question")
      Tell(true)
    end
  end)
end)

GM.RoundTimes = RoundTimes
