-- Later: the figures of an item too heavy to make in the frame that asks (Readings.Long), for a page whose rows ask for them
-- as they are drawn. The page draws the row without them and asks here; a job makes the item, a share of each frame, and
-- the page is told in the step that has it whole, where it takes what it shows and draws the row again. The items are
-- made in the order asked.
--
--   Later.New(name, made) -> L      a list of a page's own; name: its job's, for the log. made(item, F): called with the
--                                   item just made (Figures.Of's record, and all that reads it: Figures.Level ...)
--   Later.Ask(L, item)              the item is wanted; one that is wanted already, nothing more
--   Later.Wants(L) -> true or false     whether an item is wanted still (in `made`: another than the one handed)
--   Later.Clear(L)                  the page reads anew or goes: nothing is wanted, and the work ends at once
local GM = GuildMarket
local Clock = GM.Clock
local Work = GM.Work
local Figures = GM.Figures

local Later = {}

-- (L.items[L.at] to L.items[L.n] wait; both start again once none does. L.item is the one under way, taken off them at its
-- first step. One clock serves it to its last: a making goes on at the clock it was begun at.)
local function Step(job, deadlineMs)
  local L = job.list
  if not L.item then
    L.item, L.at, L.now = L.items[L.at], L.at + 1, Clock.Seconds()
  end
  local F = Figures.Of(L.item, L.now, deadlineMs)
  job.midway = F == nil
  if not F then
    return false
  end
  local item = L.item
  L.asked[item] = nil
  L.item = nil
  if L.at > L.n then
    L.at, L.n = 1, 0
  end
  L.made(item, F)
  return L.n == 0
end

function Later.New(name, made)
  local L = { items = {}, asked = {}, n = 0, at = 1, now = 0, item = nil, made = made }
  L.job = { name = name, rank = Work.SCREEN, step = Step, list = L }
  -- (An item that threw is passed over; those after it, and those asked for in the step that cleared the list, are wanted.)
  L.job.done = function()
    if L.item then
      L.asked[L.item] = nil
      L.item = nil
    end
    if L.at <= L.n then
      Work.Add(L.job)
    end
  end
  return L
end

function Later.Ask(L, item)
  if L.asked[item] then
    return
  end
  L.asked[item], L.n = true, L.n + 1
  L.items[L.n] = item
  if not L.job.life or L.job.life.ended then
    Work.Add(L.job)
  end
end

function Later.Wants(L)
  return L.n > 0
end

function Later.Clear(L)
  for i = L.at, L.n do
    L.asked[L.items[i]] = nil
  end
  if L.item then
    L.asked[L.item] = nil
    L.item = nil
  end
  L.at, L.n = 1, 0
  Work.Cancel(L.job)
end

GM.Later = Later
