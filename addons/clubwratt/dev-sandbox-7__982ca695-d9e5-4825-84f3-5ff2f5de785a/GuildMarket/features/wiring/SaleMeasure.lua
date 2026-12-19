-- SaleMeasure: the sale chance's rates (engine/SaleRates) measured once a UI load, the support log on or off: a
-- BACKGROUND job begun once settled where a trader was ever read, its measurement made at its first step (the
-- traders' table made by then). Its covers is capture's HistoryHeld.Covers. What it saves is read by the next UI
-- load; nothing of this one moves.
--
-- Each piece is an item's whole making (Figures.Of), as long as the index's own, so it works only at a trader's
-- screen or a screen of the add-on's, where the work has the frame (Work.TRADING), as the sale counts do
-- (features/diag/SaleChecks): the job is added there and taken off as he leaves, the measurement standing where it
-- stood for his return.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Saved = GM.Saved
local Traders = GM.Traders
local HistoryHeld = GM.HistoryHeld
local SaleRates = GM.SaleRates

local SaleMeasure = {}

local begun, ended, at = false, false, false   -- settled with something to measure; the measurement ended; trading
local job

local function Step(j, deadline)
  if not j.c then
    j.c = SaleRates.Measure(Clock.Seconds(), HistoryHeld.Covers)
    return false
  end
  return SaleRates.Step(j.c, deadline)
end

job = { name = "the sale rates", rank = Work.BACKGROUND, step = Step, done = function(_, reason)
  ended = ended or reason ~= "cancelled"
end }

local function Follow()
  local on = job.life ~= nil and not job.life.ended
  if begun and not ended and at ~= on then
    if at then
      Work.Add(job)
    else
      Work.Cancel(job)
    end
  end
end

Loop.Settled("the sale rates", function()
  if begun or not Saved.World() or Traders.Count() == 0 then
    return
  end
  begun = true
  Follow()
end)
Signal.On(Work.DOING, function(what)
  at = what == Work.TRADING
  Follow()
end)

GM.SaleMeasure = SaleMeasure
