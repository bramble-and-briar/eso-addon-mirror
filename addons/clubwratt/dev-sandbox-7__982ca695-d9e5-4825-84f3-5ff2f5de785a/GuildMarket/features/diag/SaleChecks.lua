-- SaleChecks: the sale model's counts (engine/SaleCount) written once a UI load into the log, so the player's
-- ordinary export carries them: a BACKGROUND job begun at "settled", where the support log is on (base/Log.On), its
-- count made at its first step (the traders' table made by then). Its covers is capture's HistoryHeld.Covers.
-- Where no trader was ever read there is nothing to count, and nothing is written (a clean start stays quiet).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Work = GM.Work
local Loop = GM.Loop
local Saved = GM.Saved
local Traders = GM.Traders
local HistoryHeld = GM.HistoryHeld
local SaleCount = GM.SaleCount

local SaleChecks = {}

local begun = false

-- The count is made in a step of its own (the traders' table, his traders' lines), its items and lines from the next.
local function Step(job, deadline)
  if not job.c then
    job.c = SaleCount.New(Clock.Seconds(), HistoryHeld.Covers)
    return false
  end
  return SaleCount.Step(job.c, deadline)
end

local function Settled()
  if begun or not Saved.World() or not Log.On() or Traders.Count() == 0 then
    return
  end
  begun = true
  Work.Add({ name = "the sale model's counts", rank = Work.BACKGROUND, step = Step })
end

Loop.Settled("the sale counts", Settled)

GM.SaleChecks = SaleChecks
