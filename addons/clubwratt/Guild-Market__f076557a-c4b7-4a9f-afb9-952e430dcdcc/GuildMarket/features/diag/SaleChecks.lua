-- SaleChecks: the sale model's counts (engine/SaleCount) written once a UI load into the log, so the player's
-- ordinary export carries them: a BACKGROUND job, once settled, where the support log is on (base/Log.On), its
-- count made at its first step (the traders' table made by then). Its covers is capture's HistoryHeld.Covers.
-- Where no trader was ever read there is nothing to count, and nothing is written (a clean start stays quiet).
--
-- Every piece of it is long (a step held a frame 54 to 81 ms, 27 times a UI load: console.log 106517 to 107749), so
-- it works only at a trader's screen or a screen of the add-on's, where the work has the frame (Work.TRADING): the
-- job is added there and taken off as he leaves, the count standing where it stood for his return.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Saved = GM.Saved
local Traders = GM.Traders
local HistoryHeld = GM.HistoryHeld
local SaleCount = GM.SaleCount

local SaleChecks = {}

local begun, counted, at = false, false, false   -- settled with something to count; the count ended; he is trading
local job

-- The count is made in a step of its own (the traders' table, his traders' lines), its items and lines from the next.
local function Step(job, deadline)
  if not job.c then
    job.c = SaleCount.New(Clock.Seconds(), HistoryHeld.Covers)
    return false
  end
  return SaleCount.Step(job.c, deadline)
end

job = { name = "the sale model's counts", rank = Work.BACKGROUND, step = Step, done = function(_, reason)
  counted = counted or reason ~= "cancelled"
end }

-- The job follows where he is: on while he trades and the count has not ended, off elsewhere.
local function Follow()
  local on = job.life ~= nil and not job.life.ended
  if begun and not counted and at ~= on then
    if at then
      Work.Add(job)
    else
      Work.Cancel(job)
    end
  end
end

local function Settled()
  if begun or not Saved.World() or not Log.On() or Traders.Count() == 0 then
    return
  end
  begun = true
  Follow()
end

Loop.Settled("the sale counts", Settled)
Signal.On(Work.DOING, function(what)
  at = what == Work.TRADING
  Follow()
end)

GM.SaleChecks = SaleChecks
