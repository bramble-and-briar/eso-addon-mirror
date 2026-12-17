-- Reach: the days of a guild's sales below the oldest sale the game holds, asked for by their two times. The fill's
-- way past a short far end (Fill begins one and steps it).
--
-- Why. The game's page refresh, which the fill has the game run (Lane), asks in three cases only
-- (guildhistory_shared.lua:270-286): the game holds nothing up to date, there is a hole below what it holds up to
-- date, or its own request for the guild does not read complete. Where the game holds a guild's sales from the
-- present down to an oldest sale with no hole, and its request reads complete, nothing goes out, though the server
-- may have older sales (field: a guild stood at 7 days three times and came whole only as its store was emptied).
-- James, 2026-12-13: "we should be able to fill all the gaps", "it would be best if you can directly query the
-- range we care about", and "If we made a robust scan for a certain range, that range should be considered scanned."
--
-- What it asks, each a request of the game's own made and asked by the game's frame (Lane.Make, Ask), for a target
-- of `days`:
--   the far days   days `days` to `days` + FAR_MORE back, once. A sale there is held below a hole, and the lane's
--                  page refresh fills the hole down to it by itself, answer after answer (Lane.Aim's first case).
--                  REACHED
--   the gap        where the far days hold no sale: every sale from the oldest held down to `days` back, the request
--                  asked again after each answer that brought sales, until the game calls its window complete.
--                  DOWN, with the two times of the window asked (its oldest, then its newest: the time of the
--                  oldest sale held as it was made): the game was asked for all of it, so what is held then is
--                  all there is (the fill has Know keep that, Know.Floor)
-- A window counts as asked only where an ask of it was seen out or answered: a window the game calls complete with
-- no ask seen is not taken for empty (FAILED; whether a console ever says so is not known, and the line says).
-- A request the game counts an add-on's is let go at once (it would wait in the add-ons' queue): FAILED.
--
--   Reach.Begin(guildId, now, days) -> true where one began: the game has what it needs, it holds sales of the
--                           guild up to date with no hole, and their oldest is newer than `days` back
--   Reach.Running()         one is under way
--   Reach.Asked()           the asks the reach begun last has had the game make
--   Reach.Step(now) -> nil while it is under way; else REACHED; DOWN, from, to (seconds); or FAILED, why
--   Reach.Stop()            the one under way is given up, its request let go
--   Reach.Answered(guildId) the game answered an ask of the guild (Fill tells it from the game's event)
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Log = I.Log
local Lane = I.Lane

local Reach = {}

Reach.REACHED, Reach.DOWN, Reach.FAILED = "reached", "down", "failed"

local DAY = 86400
local FAR_MORE = 2          -- the far window is this many days deep: the server keeps 30 days, the most wanted is 28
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
  if Log.On() then
    local _, _, _, _, words = Lane.State(r.request)
    Log.Add("history reach: %s: days %.1f to %.1f back: %.0f answer(s) in %.1f s, +%.0f from the game; its "
      .. "request (id %s): %s; %s", Game.Name(r.guild), Back(r.at, r.newest), Back(r.at, r.oldest), r.answered,
      (now - r.beganMs) / 1000, Game.Count(r.guild) - r.held, tostring(r.request.requestId), words or "none", how)
  end
  Lane.Withdraw(r.request)
  Lane.Uncall()
end

local function Fail(now, why)
  Close(now, why)
  r = nil
  return Reach.FAILED, why
end

-- A window's request is made by the game's next frame.
local function Make(now, gap)
  local count = Game.Count(r.guild)
  r.gap = gap
  r.newest = gap and Game.Time(r.guild, count) or r.at - r.days * DAY
  r.oldest = r.at - (gap and r.days or r.days + FAR_MORE) * DAY
  r.held, r.answered, r.answers, r.asks, r.tries, r.seen, r.beganMs = count, 0, 0, 0, 0, false, now
  r.request = Lane.Make(r.guild, r.newest, r.oldest)
  r.stage, r.ms = "make", now
end

local function Ask(now)
  r.asks, r.heldAsk, r.answers, asked = r.asks + 1, Game.Count(r.guild), 0, asked + 1
  Lane.Ask(r.request)
  r.stage, r.ms = "ask", now
end

-- The window as the game's answer left it: REACHED or DOWN, the next ask, or why it failed.
local function Read(now, complete)
  local gained = Game.Count(r.guild) - r.heldAsk
  if gained > 0 and not r.gap then
    Close(now, "a sale lies there: the lane fills down to it")
    r = nil
    return Reach.REACHED
  elseif complete and not r.seen then
    return Fail(now, "the game calls the window complete with no ask of it seen: not taken for empty")
  elseif complete and not r.gap then
    Close(now, "no sale there: the days down to them are asked next")
    Make(now, true)
    return nil
  elseif complete then
    local down, top = r.oldest, r.newest
    Close(now, format("asked down to %.1f days back", Back(r.at, down)))
    r = nil
    return Reach.DOWN, down, top
  elseif gained > 0 and r.asks < ASKS_MOST then
    r.tries = 0
    Ask(now)
    return nil
  end
  r.tries = r.tries + 1
  if gained > 0 or r.tries >= TRIES_MOST then
    return Fail(now, gained > 0 and format("still not whole after %.0f asks", r.asks)
      or format("no sale came and the game does not call the window whole after %.0f asks", r.tries))
  end
  Ask(now)
  return nil
end

function Reach.Step(now)
  if r.stage ~= "await" then
    if not Lane.Called() then
      if now - r.ms < CALL_MS then
        return nil
      end
      return Fail(now, format("the game's frame did not %s (the [Errors] lines say)",
        r.stage == "make" and "make its request" or "ask"))
    end
    Lane.Uncall()                              -- (the call is run: the caller out of the game's list until the next)
    if r.stage == "make" then
      local id, _, _, addOn = Lane.State(r.request)
      if not id or addOn then
        return Fail(now, id and "the game counts its request an add-on's" or "the game made no request")
      end
      Ask(now)
      return nil
    end
    r.stage, r.ms = "await", now
  end
  local _, out, complete, addOn = Lane.State(r.request)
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

function Reach.Running()
  return r ~= nil
end

function Reach.Asked()
  return asked
end

function Reach.Stop()
  if r then
    Lane.Withdraw(r.request)
    Lane.Uncall()
    r = nil
  end
end

function Reach.Begin(guildId, now, days)
  local count = Game.Count(guildId)
  local time, gapless = Game.Gapless(guildId)
  local at = Game.Seconds()
  if r or count == 0 or not gapless or gapless > Game.Id(guildId, count) or not Game.UpToDate(guildId)
      or time <= at - days * DAY or not Lane.CanCall() then
    return false
  end
  if Log.On() then
    Log.Add("history reach: %s: no ask went out with its store short (%.0f held, none missing %.1f days back); the "
      .. "game's requests: %s", Game.Name(guildId), count, Back(at, time), Lane.Flags() or "none with a flag set")
  end
  r, asked = { guild = guildId, at = at, days = days }, 0
  Make(now, false)
  return true
end

function Reach.Answered(guildId)
  if r and guildId == r.guild then
    r.answers, r.answered = r.answers + 1, r.answered + 1
  end
end

I.Reach = Reach
