-- Know: what is known of a guild's sales: from when on the game's store holds every one of them. It is derived each
-- time from what the game holds now (Game) and the few numbers saved (Record); of its own it keeps only which
-- guilds were found to have no sale in this UI load.
--
--   Know.WholeSince(guildId) -> time or nil
--                           from that time (seconds since 1970) to now the game's store holds every sale of the
--                           guild, none missing. nil: the store is not known to reach the present, or the guild is
--                           not one the game lists as his (nothing of a guild he left is believed).
--                             a guild with sales held    the game says it is up to date, and the time is that of
--                               the oldest sale of the stretch it holds from the present down with none missing;
--                               where that stretch reaches the blank stretch saved (Record: floorFrom, floorTo),
--                               the time is the blank stretch's start: the server was asked and has none between
--                               (saved, and believed only in the run of the game it was found in: Record)
--                             a guild with none held     the game says it is up to date and, in this UI load, it
--                               was found to have none (Empty, below): the time is 0, all there is. What was found
--                               in an earlier UI load is not taken for now: the game calls a guild up to date as
--                               the player logs in with the sales made while he was away still missing (field,
--                               2026-12-12), and a store that was emptied holds none too
--   Know.Covered(guildId, days)   WholeSince reaches `days` back from now
--   Know.Reach(guildId) -> days   how many days back from the present the game holds the guild's sales with none
--                           missing, by the game alone (0 where it holds no stretch up to date): for the log
--   Know.Joined(guildId)    the game holds the guild's sales up to date with no hole below them: down to where it
--                           held them as the fill left the guild short (Record: restReach), or down to the oldest
--                           sale it holds; or it is up to date and holds none (nothing newer is missing). What a
--                           guild that rests is asked up to
--   Know.Floor(guildId, from, to) -> true where kept
--                           the game was asked for every sale of the guild from `from` up to `to` (the time of the
--                           oldest sale it held as it was asked) and what it holds now is all there is: the
--                           stretch from `from` up to the oldest sale it holds now is blank, and is kept, only
--                           where what the game holds is one stretch from the present down to its oldest sale, up
--                           to date, and reaches down to `to` or below (a store emptied meanwhile does not; the
--                           window's own sales, where it brought some, lie below `to` and are held). James, 2026-12-13: "If we made a robust scan for a certain range,
--                           that range should be considered scanned."
--   Know.HadNone(guildId)   the game answered an ask of the guild holding no sale of it, at some time, and has held
--                           none since (Record: none)
--   Know.Empty(guildId)     the guild was found to have no sale, in this UI load, and the game holds none of it
--   Know.NoneAsked(guildId) the game's own refresh ran for the guild and asked for nothing, while the game holds
--                           none of it, says it is up to date, and answered so before (HadNone): its request is
--                           complete, so it has none now (Fill tells it). False, and nothing kept, where any of
--                           that does not hold
--   Know.FoundEmpty(guildId)
--                           the game answered the lane's own ask of the guild, which is for all of its time, and
--                           holds no sale of it: it has none (Record: none, and Empty for this UI load). Fill tells
--                           it; an answer to any other request (a window of time, another add-on's) says nothing
--                           of the guild's other days and is not taken
--   Know.Forget(guildId)    what this UI load found of the guild goes (he left it)
--   Know.Heard(guildId, reset)
--                           the game's history of the guild changed: a sale held, or the game letting go of what it
--                           held (reset), takes Empty away, and a sale held takes `none` away
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Record = I.Record

local Know = {}

local DAY = 86400

local empty = {}            -- by guild: found to have no sale, in this UI load

function Know.HadNone(guildId)
  return Record.Peek(guildId).none > 0
end

function Know.Empty(guildId)
  return empty[guildId] == true and Game.Count(guildId) == 0
end

function Know.WholeSince(guildId)
  if not Game.Mine(guildId) or not Game.HasStore(guildId) or not Game.UpToDate(guildId) then
    return nil
  end
  if Game.Count(guildId) == 0 then
    return empty[guildId] and 0 or nil
  end
  local time = Game.Gapless(guildId)
  if not time then
    return nil
  end
  local record = Record.Peek(guildId)
  if record.floorTo > 0 and time <= record.floorTo and record.floorFrom < time then
    return record.floorFrom
  end
  return time
end

function Know.Covered(guildId, days)
  local since = Know.WholeSince(guildId)
  return since ~= nil and since <= Game.Seconds() - days * DAY
end

function Know.Reach(guildId)
  local time = Game.Gapless(guildId)
  return time and (Game.Seconds() - time) / DAY or 0
end

function Know.Joined(guildId)
  if not Game.UpToDate(guildId) then
    return false
  end
  local count = Game.Count(guildId)
  local time, id = Game.Gapless(guildId)
  if not time then
    return count == 0
  end
  local reach = Record.Peek(guildId).restReach
  return reach > 0 and time <= reach or id <= Game.Id(guildId, count)
end

function Know.Floor(guildId, from, to)
  local count = Game.Count(guildId)
  local time, gaplessId = Game.Gapless(guildId)
  if count == 0 or not gaplessId or gaplessId > Game.Id(guildId, count) or not Game.UpToDate(guildId) or time > to then
    return false
  end
  local record = Record.Of(guildId)
  record.floorFrom, record.floorTo = from, time       -- (blank below the oldest sale held, which the window may have brought)
  return true
end

function Know.NoneAsked(guildId)
  if Game.Count(guildId) ~= 0 or not Game.UpToDate(guildId) or not Know.HadNone(guildId) then
    return false
  end
  empty[guildId] = true
  Record.Of(guildId).none = Game.Seconds()
  return true
end

function Know.FoundEmpty(guildId)
  if Game.Count(guildId) ~= 0 or not Record.World() or not Game.Mine(guildId) then
    return false
  end
  empty[guildId] = true
  Record.Of(guildId).none = Game.Seconds()
  return true
end

function Know.Forget(guildId)
  empty[guildId] = nil
end

function Know.Heard(guildId, reset)
  if Game.Count(guildId) > 0 then
    empty[guildId] = nil
    local record = Record.Peek(guildId)
    if record.none ~= 0 then
      record.none = 0             -- (none ~= 0 only on a record of the guild's own, never on the one of all zeros)
    end
  elseif reset then
    empty[guildId] = nil
  end
end

I.Know = Know
