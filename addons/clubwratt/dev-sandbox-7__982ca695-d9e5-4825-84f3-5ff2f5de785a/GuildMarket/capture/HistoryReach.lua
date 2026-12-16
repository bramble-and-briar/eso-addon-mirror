-- HistoryReach: the days of a guild's sales below the oldest sale the game holds, asked for by their two times. The
-- fill's way past a short far end (capture/HistoryFill, which begins one and steps it).
--
-- Why. The game's page refresh, which the fill has the game run (game/HistoryLane), asks in three cases only
-- (guildhistory_shared.lua:270-286): the game holds nothing up to date, there is a hole below what it holds up to
-- date, or its own request for the guild does not read complete. Where the game holds a guild's sales from the
-- present down to an oldest sale with no hole, and its request reads complete, nothing goes out, though the server
-- has older sales: Dawnstar Dealers stood at 7 days three times, "the game has no more of it"
-- (console.log:71929-71931, 72048, 72302), and came whole only as its store was emptied (72399-72420). James,
-- 2026-12-13: "we should be able to fill all the gaps", "it would be best if you can directly query the range we
-- care about", and "If we made a robust scan for a certain range, that range should be considered scanned."
--
-- What it asks, each a request of the game's own made and asked by the game's frame (HistoryLane.Make, Ask):
--   the far days   days 28 to 30 back, once. A sale there is held below a hole, and the lane's page refresh fills the
--                  hole down to it by itself, answer after answer (HistoryLane.Aim's first case: console.log:59991
--                  to 60632, a guild from 2 days to its month). REACHED
--   the gap        where the far days hold no sale: every sale from the oldest held down to 28 days back, the
--                  request asked again after each answer that brought sales, until the game calls its window
--                  complete. DOWN, with the time it reached down to: the game was asked for all of it, so what is
--                  held then is all there is (the fill has HistoryHeld keep that, HistoryHeld.Floor)
-- A window counts as asked only where an ask of it was seen out or answered: a window the game calls complete
-- with no ask seen is not taken for empty (FAILED; whether a console ever says so is not known, and the line says).
-- A request the game counts an add-on's is let go at once (it would wait 240 s an ask): FAILED.
--
--   HistoryReach.Begin(guildId, now) -> true where one began: the game has what it needs, it holds sales of the
--                           guild up to date with no hole, and their oldest is newer than 28 days
--   HistoryReach.Running()  one is under way
--   HistoryReach.Asked()    the asks the reach begun last has had the game make
--   HistoryReach.Step(now) -> nil while it is under way; else REACHED; DOWN, the time (seconds); or FAILED, why
--   HistoryReach.Stop()     the one under way is given up, its request let go
--
-- In the log, "capture:" lines, one a window:
--   history reach: Dawnstar Dealers: no ask went out with its store short (4069 held, none missing 7.0 days back);
--       the game's requests: id 3: complete; id 5: complete
--   history reach: Dawnstar Dealers: days 28.0 to 30.0 back: 1 answer(s) in 2.1 s, +312 from the game; its request
--       (id 21): complete; a sale lies there: the lane fills down to it
--   history reach: Young Guild: days 7.0 to 28.0 back: 1 answer(s) in 1.9 s, +0 from the game; its request (id 22):
--       complete; asked down to 28.0 days back
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local GuildHistory = GM.GuildHistory
local HistoryLane = GM.HistoryLane

local HistoryReach = {}

HistoryReach.REACHED, HistoryReach.DOWN, HistoryReach.FAILED = "reached", "down", "failed"

local DAY = 86400
local DAYS, FAR_DAYS = 28, 30
local CALL_MS = 1500        -- the game's frame runs a call within this, or it is taken back
local GRACE_MS = 1000       -- an ask just made shows on its request within this
local ANSWER_MS = 15000     -- the game's own asks are answered 2 to 2.5 s apart: this long with an ask out, it is not
local TRIES_MOST = 3        -- asked this often with neither a sale nor the game's word that the window is whole
local ASKS_MOST = 120       -- the gap's request is asked this often at the most: 60,000 sales at 500 an answer

local format = string.format

local r = nil               -- the reach under way
local asked = 0             -- the asks of the reach begun last

local function Back(now, time)
  return (now - time) / DAY
end

-- The window's line, and the reach let go: its request, and the game's caller.
local function Close(now, how)
  local _, _, _, _, words = HistoryLane.State(r.request)
  Log.Add("capture C03", "history reach: %s: days %.1f to %.1f back: %s answer(s) in %.1f s, +%s from the game; its "
    .. "request (id %s): %s; %s", GuildHistory.Name(r.guild), Back(r.at, r.newest), Back(r.at, r.oldest), r.answered,
    (now - r.beganMs) / 1000, GuildHistory.Count(r.guild) - r.held, tostring(r.request.requestId), words or "none",
    how)
  HistoryLane.Withdraw(r.request)
  HistoryLane.Uncall()
end

local function Fail(now, why)
  Close(now, why)
  r = nil
  return HistoryReach.FAILED, why
end

-- A window's request is made by the game's next frame.
local function Make(now, gap)
  local count = GuildHistory.Count(r.guild)
  r.gap = gap
  r.newest = gap and GuildHistory.Time(r.guild, count) or r.at - DAYS * DAY
  r.oldest = r.at - (gap and DAYS or FAR_DAYS) * DAY
  r.held, r.answered, r.answers, r.asks, r.tries, r.seen, r.beganMs = count, 0, 0, 0, 0, false, now
  r.request = HistoryLane.Make(r.guild, r.newest, r.oldest)
  r.stage, r.ms = "make", now
end

local function Ask(now)
  r.asks, r.heldAsk, r.answers, asked = r.asks + 1, GuildHistory.Count(r.guild), 0, asked + 1
  HistoryLane.Ask(r.request)
  r.stage, r.ms = "ask", now
end

-- The window as the game's answer left it: REACHED or DOWN, the next ask, or why it failed.
local function Read(now, complete)
  local gained = GuildHistory.Count(r.guild) - r.heldAsk
  if gained > 0 and not r.gap then
    Close(now, "a sale lies there: the lane fills down to it")
    r = nil
    return HistoryReach.REACHED
  elseif complete and not r.seen then
    return Fail(now, "the game calls the window complete with no ask of it seen: not taken for empty")
  elseif complete and not r.gap then
    Close(now, "no sale there: the days down to them are asked next")
    Make(now, true)
    return nil
  elseif complete then
    local down = r.oldest
    Close(now, format("asked down to %.1f days back", Back(r.at, down)))
    r = nil
    return HistoryReach.DOWN, down
  elseif gained > 0 and r.asks < ASKS_MOST then
    r.tries = 0
    Ask(now)
    return nil
  end
  r.tries = r.tries + 1
  if gained > 0 or r.tries >= TRIES_MOST then
    return Fail(now, gained > 0 and format("still not whole after %s asks", r.asks)
      or format("no sale came and the game does not call the window whole after %s asks", r.tries))
  end
  Ask(now)
  return nil
end

function HistoryReach.Step(now)
  if r.stage ~= "await" then
    if not HistoryLane.Called() then
      if now - r.ms < CALL_MS then
        return nil
      end
      return Fail(now, format("the game's frame did not %s (the [Errors] lines say)",
        r.stage == "make" and "make its request" or "ask"))
    end
    HistoryLane.Uncall()                       -- (the call is run: the caller out of the game's list until the next)
    if r.stage == "make" then
      local id, _, _, addOn = HistoryLane.State(r.request)
      if not id or addOn then
        return Fail(now, id and "the game counts its request an add-on's" or "the game made no request")
      end
      Ask(now)
      return nil
    end
    r.stage, r.ms = "await", now
  end
  local _, out, complete, addOn = HistoryLane.State(r.request)
  r.seen = r.seen or out or r.answers > 0
  if addOn then
    return Fail(now, "the game counts its ask an add-on's")
  elseif out then
    if now - r.ms < ANSWER_MS then
      return nil
    end
    return Fail(now, format("no answer in %.0f s", ANSWER_MS / 1000))
  elseif r.answers == 0 and not complete and now - r.ms < GRACE_MS then
    return nil
  end
  return Read(now, complete)
end

function HistoryReach.Running()
  return r ~= nil
end

function HistoryReach.Asked()
  return asked
end

function HistoryReach.Stop()
  if r then
    HistoryLane.Withdraw(r.request)
    HistoryLane.Uncall()
    r = nil
  end
end

function HistoryReach.Begin(guildId, now)
  local count = GuildHistory.Count(guildId)
  local time, gapless = GuildHistory.Gapless(guildId)
  local at = Clock.Seconds()
  if r or count == 0 or not gapless or gapless > GuildHistory.Id(guildId, count) or not GuildHistory.UpToDate(guildId)
      or time <= at - DAYS * DAY or not HistoryLane.CanCall() then
    return false
  end
  Log.Add("capture C03", "history reach: %s: no ask went out with its store short (%s held, none missing %.1f days "
    .. "back); the game's requests: %s", GuildHistory.Name(guildId), count, Back(at, time),
    HistoryLane.Flags() or "none with a flag set")
  r, asked = { guild = guildId, at = at }, 0
  Make(now, false)
  return true
end

Signal.On(GuildHistory.CHANGED, function(guildId, answered)
  if r and answered and guildId == r.guild then
    r.answers, r.answered = r.answers + 1, r.answered + 1
  end
end)

GM.HistoryReach = HistoryReach
