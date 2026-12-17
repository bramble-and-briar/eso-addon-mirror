-- Fill: the driver. Installed and enabled, the library fills the game's own store of every guild the player is in to
-- the full span (SPAN_DAYS) by itself, with no host and no call (James, 2026-12-16: "if the library is installed, it
-- automatically will sync data. It will automatically sync the full 28 days of data ... It's like a driver to fill
-- the game's cache with the data"). The game's own code does the asking (Lane, which says why and how), and the fill
-- aims it: which guild, and when it is asked again. Lifted from Guild Market's fill (its capture/HistoryFill.lua,
-- 1.0.27), whose rules and figures these are; what differs is named where it does.
--
-- The order. One turn a guild, each to the full span, guild after guild, newest sales first within a guild (James,
-- 2026-12-16: "Always 28 days, as long as that cache persists through logins and it doesnt need to be filled. This
-- is a library that syncs their data to the local cache": the game's store outlasts a login, so a guild is filled
-- once and then only kept up to date). The guilds in the game's order, those the game holds no sale of last (an ask
-- of one may never be answered). A guild joined while a fill runs joins the run under way: the turn under way goes
-- on to its end, and the joined guild is taken in its place in that order, each guild still taken once a run.
--
-- What it asks for. Only what is missing (Lane.Aim): where the game holds older sales below a hole, the gap between
-- the sales it holds up to date and the oldest it holds, of which the game sends what it lacks; where it holds none
-- older, the next older sales, as the game's "Show More" gives them; where the game does not say it holds the
-- guild's sales up to date (after a restart of the game), the newest first, as the game's own first ask does.
--
-- When a guild is done. By the game's own store and the library's record alone (Know.Covered): the game says the
-- guild's sales are up to date and holds them with none missing SPAN_DAYS back, the blank stretch
-- the library asked for and found empty counted as held. (Guild Market's fill ended a guild's turn by its own record
-- of what it had read; a library's hosts read the game's store, so the store is what is filled.)
--
-- One turn a guild: the lane is aimed at it and kicked; the game's next frame asks for what the game lacks of it next,
-- and each answer asks again by itself (the game's own history update runs the lane). Then:
--   the guild done           the lane is aimed at the next guild of the run and kicked
--   no answer for IDLE_MS    kicked again, KICKS_MOST times at most; then, with no ask out, the game's page refresh
--       has nothing to ask for though its store of the guild is short: its older days are asked for by their times
--       (Reach, which says why the refresh asks nothing): a sale found at the far end, the lane fills down to it;
--       asked down to its days with all of it held, the guild is whole (Know.Floor); the reach failed, or the guild
--       was asked for its newest alone: it is left short, and rests. A guild that had no sale when the game last
--       answered for it, and that the game holds none of, says is up to date, and asks nothing for, has none now
--       (Know.NoneAsked: the game's own word, its request complete), with no wait. Or (an ask of the game's own
--       still out STALL_MS after the last answer) the game does not answer for it: the next guild, and this one
--       backs off (BACKOFF_FIRST_S, doubling, BACKOFF_MOST_S at the most; saved)
--   the guild left           he left it: the fill ends at once, nothing more asked for it, and begins again at the
--                            next tick with the guilds he is still in (Guilds)
--   no guild left            it ends: every guild filled
-- It ends within a tick where the game counts an ask of the lane's an add-on's (the log says, once), where the
-- game's frame did not run a kick (the log says, once) and with the pool near its limit; at once as a loading screen
-- begins, as combat begins, and as a host holds it. However it ends, everything taken is given back: the lane.
--
-- What holds it. It never asks where asking brings nothing:
--   only what lacks       nothing begins while every guild is done
--   a guild left short    a guild the fill ended for with the game having no more of it rests REST_S, across UI
--                         loads (saved). The rest is from its older days alone: where the game no longer holds its
--                         sales up to date down to where it held them (a start of the game) the fill asks for its
--                         newest sales, once a UI load, and ends its turn as they join. A guild the game did not
--                         answer for rests whole by the back-off (saved: quiet), its newest neither asked
--   the lane refused      where the game counted the lane's ask an add-on's, its frame did not run the lane, or a
--                         step of the fill threw (the game's code changed under it), no fill begins until the
--                         back-off ends (saved); the first ask the game counts its own sets it back to its start.
--                         James, 2026-12-16: "an exponential backoff ... start in pretty low increments and cap out
--                         at about a day". Only the library's own refusal or silence counts
--   a day's asks          the fill has the game ask ASKS_DAY times a calendar day at the most (saved): it ends
--                         there, and begins again the next day
--   an end that holds     after a step threw, the game's frame did not run the lane, or the pool came to its limit,
--                         none begins again this UI load (AGAIN names the ends that do not hold)
--   beside the player     not from a loading screen's start until the UI has settled after it, not in combat (a
--                         fill under way ends as combat begins; the next look begins it again where the store
--                         stands), not while a host holds it (HOLD_MOST_MS at the most, below), not with the pool
--                         tight, not beside a Guild Market that carries this fill itself, and not while another
--                         add-on's own ask of the game for history is out (YIELD_MOST_MS at the most, below)
-- Hosts' holds. Any number of hosts may hold; while one does, nothing is asked. So that no host keeps the others
-- waiting for ever, holds keep the library off HOLD_MOST_MS in all at the most, then count for nothing until it has
-- run free HOLD_FREE_MS (a bucket: it drains while a hold is honoured and fills again, at HOLD_MOST_MS / HOLD_FREE_MS
-- the rate, while none is). Every hold is let go at a UI load.
-- Another add-on's asks. Whose an ask is is told by the census of every request the game numbers (Lane), the witness
-- the console has shown right; it cannot tell the library's own ask counted an add-on's from another add-on's request
-- made in the same moment. So no fill begins while another add-on's ask is out (it waits, PAUSED ASKING, for
-- YIELD_MOST_MS at the most: longer than the add-ons' queue holds an ask, ADDON_MS), and a fill whose lane ran
-- beside a new add-on's request ends and backs off from 5 minutes, never a day at once. The closing line logs the
-- lane's own request's witness beside the census; acting on it waits for a console log (the report says which).
-- It shows and tells the player nothing. The log's "history fill:" lines, once an event, are worded as Guild
-- Market's were, so the two read side by side.
--
--   Fill.SPAN_DAYS          the full span, in days: what every guild is filled to
--   Fill.Hold(on, holder)   a host holds the library off (holder: the name of one that does), or none does
--   Fill.Guilds(left)       the game said his guilds changed (left: he left one): read his list again (Main)
--   Fill.State() -> state, detail, holder or why     Fill.IDLE; FILLING, the guild; PAUSED, why (LOADING, COMBAT,
--                           HOST with the name of a host holding, MEMORY, OTHER, ASKING); RESTING, the time it asks
--                           again (0: not before the next UI load) and why (the END_* that set it: an end that holds,
--                           a step that threw, the lane's back-off, the day's asks); UNAVAILABLE, why in words
--   Fill.GuildState(guildId) -> state, time, why     Fill.WHOLE (the full span); FILLING; QUEUED (the fill has
--                           something to ask of it); RESTING, the time it is asked again (0: at the next UI load) and
--                           why (SHORT, SILENT, TRIED, LIBRARY); NONE (not the player's, or no guild store)
--   Fill.Progress() -> days held, days in all, guilds done, guilds     one continuous measure of the work
--   Fill.LastFill() -> why (END_*), turns, sales, seconds, ended at    the last fill of this UI load
--   Fill.Asks() -> today, most     the asks of today, and the day's ceiling (Fill.ASKS_DAY)
--   Fill.Failed()           a host's reading call threw (Api): held as a fill that failed, this UI load
--   Fill.Told(guildFn, stateFn)   guildFn(guildId) as a guild's sales or state may have moved; stateFn() as the
--                           library's state may have (Api tells its hosts; Tell holds them until a step is over)
--   Fill.Heard(guildId, answered, reset)   the game's trader history of a guild changed: by an answer, or the
--                           game let go of what it held of it (Main, from the game's event)
--   Fill.Arrived(), Fill.Goes()     a loading screen ended, or begins (Main)
--   Fill.Combat(on)         combat began or ended (Main)
--   Fill.Tick()             every POLL_MS (Main)
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Log = I.Log
local Guard = I.Guard
local Record = I.Record
local Know = I.Know
local Lane = I.Lane
local Reach = I.Reach
local Tell = I.Tell

local Fill = {}

local TellGuild, TellState, Entry = Tell.Guild, Tell.State, Tell.Entry
Fill.Told = Tell.To

Fill.IDLE, Fill.FILLING, Fill.PAUSED, Fill.RESTING, Fill.UNAVAILABLE = "idle", "filling", "paused", "resting", "unavailable"
Fill.WHOLE, Fill.QUEUED, Fill.NONE = "whole", "queued", "none"
Fill.LOADING, Fill.COMBAT, Fill.HOST, Fill.MEMORY = "loading", "combat", "host", "memory"
Fill.OTHER, Fill.ASKING = "other", "asking"
Fill.SHORT, Fill.SILENT, Fill.TRIED, Fill.LIBRARY = "short", "silent", "tried", "library"   -- why a guild rests

local DAY = 86400
Fill.SPAN_DAYS = 28         -- the full span (James: "the full 28 days"). What bounds it in the game: the server keeps
                            -- 30 days of a guild's trader history (his console at a UI load: every whole guild held
                            -- 30.0 days back, console.log:103,344), and Reach's far window reaches FAR_MORE (2) days
                            -- past the span, so 28 + 2 stays within what the server has
Fill.POLL_MS = 500          -- the fill's own look at a turn under way
local KICK_MS = 1500        -- the game's frame runs a kick within this, or the kick is taken back
local IDLE_MS = 4000        -- no answer this long (the game's own answers come 2 to 2.5 s apart): kicked again
local KICKS_MOST = 3        -- kicked this often with no answer between: nothing goes out for the guild (NoAsk)
local REACHES_MOST = 2      -- a guild's older days are reached for this often in a turn (Reach)
local STALL_MS = 60000      -- an ask of the game's own out this long after the last answer: it is not answering
local ADDON_MS = 240000     -- an add-on's ask waits this long in the game's queue (field, 2026-12-10)
local ASKS_DAY = 86400000 / ADDON_MS      -- 360: what that queue lets through in a day, the most the fill asks
Fill.ASKS_DAY = ASKS_DAY
local REST_S = DAY          -- a guild left short (the game had no more of it) rests a day
local BACKOFF_FIRST_S = 300 -- a refusal or a silence backs off 5 minutes first (James, 2026-12-16: "start in pretty
                            -- low increments"), doubling at each one in a row
local BACKOFF_MOST_S = DAY  -- and a day at the most ("cap out at about a day")
local SETTLE_MS = 20000     -- the first 20 s after the UI's first arrival belong to every add-on at once
local LOOK_MS = 30000       -- with no fill under way, how often the library looks whether one is due (a rest ended,
                            -- the pool has room again): a look reads a few values a guild and makes nothing
local POOL_MB = 100         -- the pool every add-on shares; the game warns at 70 and reloads the UI at 90
local TIGHT_MB, LIMIT_MB = POOL_MB * 0.80, POOL_MB * 0.85    -- none begins from the first; one under way ends at the second
local HOLD_MOST_MS = 900000 -- hosts' holds keep it off 15 minutes in all at the most: a trader's scan, the heaviest
                            -- work a host is known to hold it for, takes about 2 (130 s, console.log:103,558)
local HOLD_FREE_MS = 300000 -- then it runs free 5 minutes before a hold counts again: about 130 answers
local YIELD_MOST_MS = 600000      -- waits for another add-on's ask this long at the most: past ADDON_MS, so an ask
                                  -- in the add-ons' queue has gone out and been answered by then

local FILLED, GOES, SPENT = "every guild filled", "the UI goes", "the day's asks are spent"
local FIGHT, HELD_OFF = "combat began", "a host holds the library off"
local GONE = "he left the guild under way"
local REFUSED = "the game counts the lane's ask an add-on's"
local NOT_RUN = "the game's frame did not run the lane"
local NO_ROOM = "the pool is near its limit"
local FAILED = "failed"
-- Why a fill ended, as a host reads it (LastFill): the same words the log writes.
Fill.END_FILLED, Fill.END_LOADING, Fill.END_SPENT, Fill.END_COMBAT = FILLED, GOES, SPENT, FIGHT
Fill.END_HOST, Fill.END_LEFT, Fill.END_REFUSED, Fill.END_NOT_RUN = HELD_OFF, GONE, REFUSED, NOT_RUN
Fill.END_MEMORY, Fill.END_FAILED = NO_ROOM, FAILED
-- The ends after which the next look may begin a fill again this UI load. After any other (the game's frame did not
-- run the lane, the pool at its limit, a step that threw, an end no one foresaw) none begins until the next UI load.
local AGAIN = { [FILLED] = true, [GOES] = true, [SPENT] = true, [FIGHT] = true, [HELD_OFF] = true, [GONE] = true,
  [REFUSED] = true }
-- The ends that are the library's own refusal: each backs the lane off.
local BACKS_OFF = { [REFUSED] = true, [NOT_RUN] = true, [FAILED] = true }
-- A guild that rests is asked for its newest sales alone: what Due answers, and the words its turn ends by.
local NEWEST = "up to date, the sales made while he was away read (it rests from its older days)"
local NONE_HELD = "the game answered holding no sale of it"
local NONE_ASKED = "the game holds none of it, says it is up to date and asks for none: its request is complete"
local DOWN = "asked down to its days: the game has none older"
local PAIRS = { "none", "own", "add-on" }      -- the two witnesses' answers, in the order they are counted by

local format = string.format

local run = nil             -- the fill under way
local held = false          -- a fill ended by an end that holds (not in AGAIN): none again this UI load
local failed = false        -- a host's reading call threw (Fill.Failed): none again this UI load
local spent = {}            -- by guild: the game had no more of it, this UI load
local tried = {}            -- by guild: taken for its newest sales alone, this UI load (once: Due)
local guilds = {}           -- scratch: the guild list as the game gives it now
local mine, mineCount = {}, 0     -- the player's guilds as the library last read them, in the game's order
local names = {}            -- by guild: its name as last read (for the line as he leaves it)
local listed = false        -- the game has listed a guild of his this UI load
local leftHeard = false     -- the game said he left a guild: a list with none in it is then taken as it is
local emptySinceMs = nil    -- the game's clock since the game has listed none of his guilds (after it listed some)
local EMPTY_MS = 5000       -- a list with none in it, after the game listed some this UI load, is taken once it has
                            -- stood this long with no leave heard (he left his last guild and the event did not come)
local away = true           -- from a loading screen's start until the UI has settled after it
local arrivals = 0          -- the arrivals of this UI load
local arrivedMs = nil       -- the game's clock at the first arrival, until it has settled
local combat = false
local holding, holder = false, nil
local budgetMs, budgetAtMs, lapsed = HOLD_MOST_MS, nil, false
local asking, yieldSinceMs = false, nil
local lookDue, lookedMs = false, 0
local missing = nil         -- what the game lacks for the lane, in words (false: nothing; nil: not yet asked)
local lastWhy, lastTurns, lastSales, lastSeconds, lastAt = nil, 0, 0, 0, 0     -- the last fill's end (LastFill)
local NO_GUILDS = {}

local function BackoffS(step)
  return math.min(BACKOFF_FIRST_S * 2 ^ (math.max(step, 1) - 1), BACKOFF_MOST_S)
end

-- The asks the fill has had the game make today: the count begins anew with the calendar's day (a clock set back
-- opens no second day: the count stands until the clock is past its day).
local function AsksToday()
  local world = Record.World()
  local today = math.floor(Game.Seconds() / DAY)
  if today > world.day then
    world.day, world.asks = today, 0
  end
  return world.asks
end

local function Rests(guildId)
  local at = Record.Peek(guildId).rest
  return at > 0 and Game.Seconds() < at + REST_S
end

-- When the guild's silence ends: the game did not answer for it, and the back-off since has not run out. Nothing of
-- it is asked for, its newest sales neither: an ask the game does not answer is not sent again at every UI load.
local function QuietUntil(guildId)
  local record = Record.Peek(guildId)
  return record.quiet > 0 and record.quiet + BackoffS(record.quietStep) or 0
end

local function Quiet(guildId)
  return Game.Seconds() < QuietUntil(guildId)
end

-- The guild was left short by the fill (the game had no more of it, or did not answer), or came whole.
-- Silent (quiet): the game did not answer for it, or asked nothing for its newest: it backs off, and is taken again
-- as the back-off ends, this UI load too. Short: the game has no more of it: it rests a day, from its older days.
local function Left(guildId, short, quiet)
  spent[guildId] = short and not quiet or nil
  if quiet then
    local record = Record.Of(guildId)
    record.quiet, record.quietStep = Game.Seconds(), math.min(record.quietStep + 1, Record.STEPS_MOST)
  elseif short then
    local record = Record.Of(guildId)
    record.rest = Game.Seconds()
    record.restReach = Game.UpToDate(guildId) and (Game.Gapless(guildId)) or 0
  elseif Know.Covered(guildId, Fill.SPAN_DAYS) then
    local record = Record.Peek(guildId)
    if record.rest ~= 0 or record.quiet ~= 0 then      -- (so the record is the guild's own, not the one of all zeros)
      record.rest, record.restReach, record.quiet = 0, 0, 0
    end
  end
end

-- When the lane's back-off ends (0: none).
local function LaneUntil()
  local world = Record.World()
  return world.lane > 0 and world.lane + BackoffS(world.laneStep) or 0
end

-- The lane was refused (the game counted its ask an add-on's, its frame did not run it, or a step threw), or works.
local function LaneRefused(refused)
  local world = Record.World()
  if refused then
    world.lane, world.laneStep = Game.Seconds(), math.min(world.laneStep + 1, Record.STEPS_MOST)
  elseif world.lane ~= 0 or world.laneStep ~= 0 then
    world.lane, world.laneStep = 0, 0
  end
end

-- Whether the game's store of the guild holds the full span: up to date, none missing SPAN_DAYS back (Know.Covered).
local function Done(guildId)
  return Know.Covered(guildId, Fill.SPAN_DAYS)
end

local function UpTo()
  return format("%.0f days up to date", Fill.SPAN_DAYS)
end

-- Whether the game's own store of the guild's sales is short of the span, and the game not yet found to have no more.
local function Short(guildId)
  return Game.HasStore(guildId) and not Done(guildId) and not spent[guildId]
end

local function Stands(guildId)
  return format("%s %.0f held, up to date %s, none missing %.1f days back", Game.Name(guildId), Game.Count(guildId),
    Game.UpToDate(guildId) and "yes" or "no", Know.Reach(guildId))
end

local function Pool()
  local pool = Game.Pool()
  return pool and format("%.1f", pool) or "?"
end

-- The guild under way is asked for: the lane aimed at it, and the game's next frame asks.
local function Kick(c, now)
  local g = c.g
  g.idleMs, g.kicks, g.kickedMs = now, g.kicks + 1, now
  Lane.Aim(g.id)
  Lane.Kick()
end

-- A guild is taken up.
local function Take(c, guildId)
  local now = Game.Ms()
  c.g = { id = guildId, answers = 0, longestMs = 0, beganMs = now, kicks = 0, held = Game.Count(guildId),
    reach = Know.Reach(guildId), newest = c.newest[guildId], reaches = 0, ranNone = 0, unread = 0, asks = 0,
    complete = false,
    pairs = { 0, 0, 0, 0, 0, 0, 0, 0, 0 } }
  Kick(c, now)
  TellGuild(guildId)
end

-- What the two witnesses of whose an ask was said through the guild's turn: the census of every request against
-- the lane's own request, counted by pair ("own/own 47, none/own 1"). The census is the one acted on; the other is
-- read beside it until a console has shown it right.
local function Witnesses(g)
  local words = nil
  for k = 1, 9 do
    if g.pairs[k] > 0 then
      words = (words and words .. ", " or "") .. PAIRS[math.floor((k - 1) / 3) + 1] .. "/" .. PAIRS[(k - 1) % 3 + 1]
        .. " " .. g.pairs[k]
    end
  end
  return (words or "the lane never ran") .. (g.unread > 0 and "; its own request unread " .. g.unread .. " time(s)" or "")
end

-- The guild under way is done with: its line. A guild he has left is not read (its store is no longer his).
local function Close(c, why)
  local g = c.g
  Reach.Stop()
  local id = g.id
  local his = Game.Mine(id)
  local gained = his and Game.Count(id) - g.held or 0
  if Log.On() then
    local apart = g.answers > 1 and (g.lastMs - g.firstMs) / (g.answers - 1) or 0
    if his then
      Log.Add("history fill: %s: %.0f answer(s) in %.0f s (a mean of %.0f ms apart, the longest %.0f), +%.0f from "
        .. "the game: %.0f -> %.0f held, up to date %.1f -> %.1f days back; ended: %s; whose "
        .. "(all requests/its own): %s; the game's own request for it read %s at the lane's last run",
        Game.Name(id), g.answers, (Game.Ms() - g.beganMs) / 1000, apart, g.longestMs, gained, g.held, Game.Count(id),
        g.reach, Know.Reach(id), why, Witnesses(g), g.complete and "complete" or "not complete")
    else
      Log.Add("history fill: %s: %.0f answer(s) in %.0f s; ended: %s; whose (all requests/its own): %s",
        tostring(names[id]), g.answers, (Game.Ms() - g.beganMs) / 1000, why, Witnesses(g))
    end
  end
  c.done, c.gained, c.walked[id], c.g = c.done + 1, c.gained + gained, true, nil
  TellGuild(id)
end

-- Due: what the fill has to do for a guild: nothing (nil), where it is whole to the span, has no guild store, or
-- rests with nothing newer to ask; fill it (true), where the game's store of it is short and it does not rest; or,
-- where it rests, or the game was found to have no more of it, or it had no sale when the game last answered for it,
-- ask for its NEWEST sales alone, once a UI load, while the game does not hold its sales up to date down to where it
-- did (Know.Joined) and it does not rest whole (Quiet). A guild that had no sale is so asked at each UI load, since
-- what an earlier UI load found is not taken for now (Know.WholeSince); where the game has nothing to ask for it,
-- that costs one frame and no ask (Poll). A game that has started again holds none of the guilds up to date, and
-- the sales made while the player was away are an ask or two each: a rest is from asking again for older days the
-- game does not have, never from those (James, 2026-12-11: "if you log in, we should fill in the data from when we
-- were offline").
local function Due(guildId)
  if not Game.HasStore(guildId) or Done(guildId) then
    return nil
  end
  local known = Game.Count(guildId) == 0 and Know.HadNone(guildId)     -- (it had no sale at its last answer)
  if not known and Short(guildId) and not Rests(guildId) and not Quiet(guildId) then
    return true
  elseif (known or not Know.Joined(guildId)) and not tried[guildId] and not Quiet(guildId) then
    return NEWEST
  end
  return nil
end

-- The run's list: the guilds of his that are Due, in the game's order, those the game holds no sale of last. Built
-- at the start, and again at the next turn after a guild is joined; the guilds already walked stay walked (Next).
local function Build(c)
  local list, newest = {}, nil
  for pass = 1, 2 do
    for k = 1, mineCount do
      local id = mine[k]
      local want = (Game.Count(id) == 0) == (pass == 2) and Due(id)
      if want then
        list[#list + 1] = id
        if want == NEWEST then
          newest = newest or {}
          newest[id] = true
        end
      end
    end
  end
  c.list, c.newest = list, newest or NO_GUILDS
end

-- The next guild of the run's list not yet walked whose store is still short, or nil: the run is done. A guild joined
-- meanwhile joins the list here, at the turn after the one under way (Added).
local function Next(c)
  if c.rebuild then
    c.rebuild = false
    Build(c)
  end
  for k = 1, #c.list do
    local id = c.list[k]
    if not c.walked[id] and Game.Mine(id) and (Short(id) or c.newest[id] and not Know.Joined(id)) then
      return id
    end
  end
  return nil
end

-- The guild under way is done with: the next guild is taken up, or with none left the fill ends (its why returned).
local function Turn(c, why)
  if c.g.newest then
    tried[c.g.id] = true        -- (once a UI load; a turn cut short by the fill's end is taken again)
  end
  Close(c, why)
  local nextId = Next(c)
  if not nextId then
    return FILLED
  end
  if Log.On() then
    Log.Add("history fill: turned to %s", Stands(nextId))
  end
  Take(c, nextId)
  return nil
end

-- A guild asked for its newest sales alone has caught up: the game holds its sales up to date down to where it did.
-- (A guild the game holds none of is done only once found to have none: Done, by Know.Empty.)
local function Caught(g)
  return g.newest and Game.Count(g.id) > 0 and Know.Joined(g.id)
end

-- An answer for the guild under way: done, the next guild; a guild that rests with its newest sales joined, the
-- next guild (its rest stands: older days are not asked again). An answer ends a silence's back-off.
local function Answered(c, now)
  local g = c.g
  local since = now - (g.lastMs or g.beganMs)
  g.answers, g.firstMs, g.lastMs, g.idleMs, g.kicks = g.answers + 1, g.firstMs or now, now, now, 0
  if g.answers > 1 and since > g.longestMs then
    g.longestMs = since
  end
  if Record.Peek(g.id).quietStep ~= 0 then
    Record.Of(g.id).quietStep = 0
  end
  if g.asks > 0 and not Reach.Running() then
    Know.FoundEmpty(g.id)       -- (the lane's ask is for all of the guild's time: none held after its answer, none there)
  end
  if Done(g.id) then
    Left(g.id, false)
    return Turn(c, Know.Empty(g.id) and NONE_HELD or UpTo())
  elseif Caught(g) then
    return Turn(c, NEWEST)
  end
  TellGuild(g.id)
  return nil
end

-- The game ran the lane (Lane.OnRan: inside the game's own call, so this notes and decides nothing there; the tick
-- ends the fill where it must). An ask the game counts an add-on's ends the fill: it would wait in the add-ons'
-- queue, and the request it was made on is an add-on's until the UI reloads.
local function Ran(byKick, whose, mine_, read, complete)
  local c = run
  local g = c and c.g
  if not g then
    return
  end
  if byKick then
    g.kickedMs = nil
  end
  if not read then
    g.unread = g.unread + 1
  else
    local at = (whose == Lane.OWN and 1 or whose == Lane.ADDON and 2 or 0) * 3
      + (mine_ == Lane.OWN and 1 or mine_ == Lane.ADDON and 2 or 0) + 1
    g.pairs[at] = g.pairs[at] + 1
  end
  g.complete = complete
  if whose == Lane.OWN then
    LaneRefused(false)
    g.asks = g.asks + 1
    local world = Record.World()
    world.asks = AsksToday() + 1
    if world.asks >= ASKS_DAY then
      c.ending = c.ending or SPENT
    end
  elseif whose == Lane.ADDON then
    c.ending, c.refusedBy = REFUSED, byKick and "frame" or "history update"
  else
    g.ranNone = g.ranNone + 1
  end
  if c.ending then
    Lane.Arm(false)             -- (until the tick lets the lane go, no answer has the stand ask again)
  end
end

-- Nothing goes out for the guild under way, though the game's store of it is short: the game's page refresh has
-- nothing to ask for (Reach says when). Its older days are reached for by their times, REACHES_MOST times a turn at
-- the most; a guild asked down to its days holds all there is (Know.Floor); else it is left short, and rests. A
-- guild asked for its newest alone that is still not up to date rests whole.
local function NoAsk(c, now)
  local g = c.g
  if g.floor then
    local whole = Know.Floor(g.id, g.floor, g.floorTop)
    Left(g.id, not whole)
    return Turn(c, whole and DOWN or "asked down to its days, yet the game does not hold them as one stretch")
  elseif g.ranNone > 0 and Know.NoneAsked(g.id) then
    Left(g.id, false)
    return Turn(c, NONE_ASKED)
  elseif not g.newest and g.reaches < REACHES_MOST and Reach.Begin(g.id, now, Fill.SPAN_DAYS) then
    -- (the reach looks at the span, as the turn does. A sale found there, the lane fills down to it newest first and
    -- the turn ends as the span is in; a gap window, once begun, pages to its end)
    g.reaches, g.reachCounted = g.reaches + 1, 0
    return nil
  end
  Left(g.id, true, g.newest)
  return Turn(c, "the game has no more of it")
end

-- The reach under way for the guild: a sale found in its far days, the lane fills down to it; asked down to its
-- days, what is held is all there is, kept so; failed, the guild is left short.
local function Reaching(c, now)
  local g = c.g
  local outcome, what, top = Reach.Step(now)
  local world = Record.World()
  world.asks = AsksToday() + Reach.Asked() - g.reachCounted     -- (each ask of the reach counted as it is made)
  g.reachCounted = Reach.Asked()
  if not outcome then
    return world.asks >= ASKS_DAY and SPENT or nil
  end
  if outcome == Reach.FAILED then
    Left(g.id, true)
    return Turn(c, "its older days were asked for: " .. what)
  elseif outcome == Reach.DOWN then
    g.floor, g.floorTop = what, top
    if Know.Floor(g.id, what, top) then
      Left(g.id, false)
      return Turn(c, DOWN)
    end
  end
  g.kicks = 0
  Kick(c, now)
  return nil
end

-- Every POLL_MS: what the lane's run left to end by, the pool, a reach under way, a
-- kick the game's frame never ran, and a guild whose answers have stopped. Returns why the fill ends, or nil.
local function Poll(c, now)
  local g = c.g
  local pool = Game.Pool()
  if c.ending then
    if c.ending == REFUSED and Log.On() then
      Log.Add("history fill: %s: asked by the game's %s: the game counts the ask an add-on's; asks out: %s",
        Game.Name(g.id), c.refusedBy, Lane.Out() or "none")
    end
    return c.ending
  elseif pool and pool >= LIMIT_MB then
    return NO_ROOM
  elseif Reach.Running() then
    return Reaching(c, now)
  elseif g.kickedMs and now - g.kickedMs >= KICK_MS then
    Lane.Unkick()
    Log.Add("history fill: %s: the game's frame did not run the lane in %.1f s (thrown within it: the [Errors] lines "
      .. "say): taken back", Game.Name(g.id), KICK_MS / 1000)
    return NOT_RUN
  elseif g.ranNone > 0 and Game.Count(g.id) == 0 and Know.HadNone(g.id) and Game.UpToDate(g.id)
      and Lane.Asks() == 0 then
    return NoAsk(c, now)        -- (the game ran the lane and asked nothing for a guild that had none: no wait)
  elseif now - g.idleMs < IDLE_MS then
    return nil
  elseif Done(g.id) then
    Left(g.id, false)
    return Turn(c, UpTo())
  elseif Caught(g) then
    return Turn(c, NEWEST)
  elseif g.kicks < KICKS_MOST then
    Kick(c, now)
    return nil
  elseif Lane.Asks() == 0 then
    return NoAsk(c, now)
  elseif now - (g.lastMs or g.beganMs) < STALL_MS then
    return nil
  end
  Left(g.id, true, true)
  return Turn(c, format("the game did not answer for %.0f s (asks out: %s)", STALL_MS / 1000, Lane.Out() or "none"))
end

-- The fill ends: the guild under way gets its line, everything taken is given back, the library's own refusal backs
-- the lane off, and an end that holds holds the library for the rest of the UI load.
local function End(why)
  local c = run
  if not c then
    return
  end
  run = nil
  Lane.Release()              -- (first: whatever follows, nothing of the library's stays in the game's lists)
  Guard.Call("the reach's end", Reach.Stop)
  if c.g then
    Guard.Call("the fill's closing line", Close, c, why)       -- (apart: the end holds whatever its line does)
  end
  if BACKS_OFF[why] then
    LaneRefused(true)
  end
  held = held or not AGAIN[why]
  lastWhy, lastTurns, lastSales, lastSeconds, lastAt = why, c.done, c.gained, (Game.Ms() - c.beganMs) / 1000,
    Game.Seconds()
  Log.Add("history fill: ended: %s; %.0f guild(s), +%.0f sales in %.0f s; the pool %s -> %s MB; %.0f of %.0f asks today",
    why, c.done, c.gained, (Game.Ms() - c.beganMs) / 1000, c.pool, Pool(), AsksToday(), ASKS_DAY)
  if not held then
    lookDue = why ~= FILLED and why ~= SPENT and why ~= GOES     -- (a guild left, a refusal backing off: look again)
  end
  TellState()
end

-- A Guild Market that carries this fill itself (its own lane, game/HistoryLane, in Guild Market 1.0.45 and before,
-- which fills by itself where this library lacks the first version's host call): the library leaves the filling to it, so the technique
-- never runs twice beside itself. A Guild Market that requires this library carries no lane.
local function OldGuildMarket()
  local gm = rawget(_G, "GuildMarket")
  return type(gm) == "table" and gm.HistoryLane ~= nil
end

-- Whether a host's hold keeps the library off now: one stands and the bucket is not spent.
local function Held()
  return holding and not lapsed
end

-- Why no fill begins now, or nil: Blocked, the pauses the library sees by itself; Paused, with another add-on's ask
-- found out at the last start (Start).
local function Blocked()
  local pool = Game.Pool()
  return away and Fill.LOADING or combat and Fill.COMBAT or Held() and Fill.HOST
    or pool and pool >= TIGHT_MB and Fill.MEMORY or OldGuildMarket() and Fill.OTHER or nil
end

local function Paused()
  return Blocked() or asking and Fill.ASKING or nil
end

local function Missing()
  if missing == nil then
    missing = Lane.Missing() or false
    if missing then
      Log.Add("history fill: not begun: %s", missing)
    end
  end
  return missing
end

-- Another add-on's ask of the game for history is out (by the census): no fill begins beside it, for YIELD_MOST_MS
-- at the most.
local function Yields(now)
  local _, addOn = Lane.Asks()
  if addOn == 0 then
    yieldSinceMs = nil
    return false
  end
  yieldSinceMs = yieldSinceMs or now
  if now - yieldSinceMs < YIELD_MOST_MS then
    return true
  end
  return false
end

-- The fill begins, where there is something to fill: a guild of his short of the span.
local function Start(now)
  Record.Keep()
  local c = { done = 0, gained = 0, beganMs = now, pool = Pool(), walked = {} }
  Build(c)
  if #c.list == 0 then
    asking, yieldSinceMs = false, nil
    return
  end
  local was = asking
  asking = Yields(now)
  if asking then
    if not was and Log.On() then
      Log.Add("history fill: waits: another add-on's ask of the game is out (%s)", Lane.Out() or "none")
    end
    TellState()
    return
  end
  yieldSinceMs = nil
  run = c
  Lane.Hold()
  if Log.On() then
    local words = ""
    for k = 1, #c.list do
      words = words .. (k > 1 and "; " or "") .. Stands(c.list[k])
        .. (c.newest[c.list[k]] and " (it rests: asked for its newest sales alone)" or "")
    end
    Log.Add("history fill: begun by itself: %.0f guild(s) lacking days of %.0f: %s", #c.list, Fill.SPAN_DAYS, words)
  end
  Take(c, c.list[1])
  TellState()
end

-- His guilds read again (at every tick, and as the game says they changed). A guild that appears is filled like any
-- other (one line, and its hosts told), in its turn, to the full span (Next); a guild that is gone is dropped at
-- once: a fill of it under way ends, its record goes, what this UI load found of it goes, and its hosts are told
-- (they then read NONE).
-- A list with no guild in it is taken at once after the game said he left one, or once it has stood EMPTY_MS after
-- the game listed some this UI load; before the game lists his guilds at a login it lists none, and nothing is let go
-- on that silence (Record.Keep keeps the same rule). A fill whose guild is no longer his ends at the tick whatever
-- the list (Tick).
local function In(list, n, id)
  for k = 1, n do
    if list[k] == id then
      return true
    end
  end
  return false
end

local function Dropped(id)
  if run and run.g and run.g.id == id then
    End(GONE)
  end                               -- (a guild of the run's list not under way: Next passes over it)
  Record.Drop(id)
  Know.Forget(id)
  spent[id], tried[id] = nil, nil
  Log.Add("history: %s: he left it: dropped (its record, and what this UI load found of it)", tostring(names[id]))
  names[id] = nil
  TellGuild(id)
end

local function Added(id)
  names[id] = Game.Name(id)
  if listed then
    if Log.On() then
      Log.Add("history: %s: he joined it: queued for %.0f days: %s", names[id], Fill.SPAN_DAYS, Stands(id))
    end
    if run then
      run.rebuild = true
    end
    lookDue = true
  end
  TellGuild(id)
end

local function Reconcile()
  local n = Game.Guilds(guilds)
  if n == 0 and not leftHeard then
    local now = Game.Ms()
    emptySinceMs = emptySinceMs or now
    if not listed or now - emptySinceMs < EMPTY_MS then
      return
    end
  end
  emptySinceMs = nil
  for k = mineCount, 1, -1 do
    local id = mine[k]
    if not In(guilds, n, id) then
      leftHeard = false
      Dropped(id)
    end
  end
  for k = 1, n do
    if not In(mine, mineCount, guilds[k]) then
      Added(guilds[k])
    end
  end
  for k = 1, n do
    mine[k] = guilds[k]
  end
  for k = n + 1, mineCount do
    mine[k] = nil
  end
  mineCount = n
  listed = listed or n > 0
end

-- One line a UI load, at the first look after it has settled: how each guild stands in the game's store and in the
-- library's record, before anything is asked. What the game says of a guild at login is read from these lines.
local stood = false

local function Since(time)
  return time > 0 and format("%.1f d ago", (Game.Seconds() - time) / DAY) or "never"
end

local function Stood(world)
  if not Log.On() then
    return
  end
  local words = ""
  for k = 1, mineCount do
    local id = mine[k]
    local since, record = Know.WholeSince(id), Record.Peek(id)
    words = words .. (k > 1 and "; " or "") .. Stands(id) .. (Game.HasStore(id) and "" or ", no guild store")
      .. ", whole " .. (since == nil and "not known" or since == 0 and "(no sale)" or format("%.1f days back",
        (Game.Seconds() - since) / DAY))
      .. format(" [had none %s, blank stretch %s, rested %s, quiet %s]", Since(record.none),
        record.floorTo > 0 and format("%.1f to %.1f days back", (Game.Seconds() - record.floorTo) / DAY,
          (Game.Seconds() - record.floorFrom) / DAY) or "none", Since(record.rest), Since(record.quiet))
  end
  Log.Add("history: the UI loaded: version %.0f, by itself: every guild to %.0f days, guild after guild; %.0f of %.0f "
    .. "asks today, the lane refused %s (step %.0f): %s", L.version, Fill.SPAN_DAYS, AsksToday(), ASKS_DAY,
    Since(world.lane), world.laneStep, mineCount > 0 and words or "no guild")
end

-- The look: whether a fill is due, and its start where it is.
local function Look(now)
  lookDue, lookedMs = false, now
  local world = Record.World()
  if world and not away and not stood then
    stood = true
    Stood(world)
  end
  TellState()                 -- (a state moved by time alone, a rest ended or the day gone on, is told by the look)
  if not world or run or held or failed or Blocked() or Missing() then
    return
  end
  if Game.Seconds() < LaneUntil() or AsksToday() >= ASKS_DAY then
    return
  end
  Start(now)
end

-- The hosts' bucket brought up to date: it drains while a hold is honoured and fills while none is.
local function Budget(now)
  local since = budgetAtMs and now - budgetAtMs or 0
  budgetAtMs = now
  if Held() then
    budgetMs = budgetMs - since
    if budgetMs <= 0 then
      budgetMs, lapsed, lookDue = 0, true, true
      Log.Add("history fill: hosts have held the library off %.0f min: their holds count for nothing until it has "
        .. "run free %.0f min (%s holds)", HOLD_MOST_MS / 60000, HOLD_FREE_MS / 60000, tostring(holder))
      TellState()
    end
  else
    budgetMs = math.min(HOLD_MOST_MS, budgetMs + since * HOLD_MOST_MS / HOLD_FREE_MS)
    if lapsed and budgetMs >= HOLD_MOST_MS then
      lapsed = false
      if holding then
        Budget(now)
        if run then
          End(HELD_OFF)
        end
      end
      TellState()
    end
  end
end

local function Tick()
  local now = Game.Ms()
  Reconcile()
  if run and run.g and not Game.Mine(run.g.id) then
    End(GONE)                       -- (the guild under way is his no more, whatever the list read above said)
  end
  Budget(now)
  local c = run
  if c then
    local why = Poll(c, now)
    if why then
      End(why)
    end
    return
  end
  if away and arrivedMs and now - arrivedMs >= SETTLE_MS then
    away, arrivedMs, lookDue = false, nil, true
    TellState()
  end
  if lookDue or now - lookedMs >= LOOK_MS then
    Look(now)
  end
end

-- The game's trader history of a guild changed. A guild he is not in is not read: nothing of it is believed. A fill
-- that is to end (c.ending) takes no further step here: the tick ends it, and nothing is turned to or kicked
-- meanwhile.
local function Heard(guildId, answered, reset)
  if not Game.Mine(guildId) then
    return
  end
  Know.Heard(guildId, reset)
  if reset and Log.On() then
    Log.Add("history: %s: the game let go of what it held of it: %s", Game.Name(guildId), Stands(guildId))
  end
  if answered then
    Reach.Answered(guildId)
  end
  TellGuild(guildId)
  local c = run
  if not c then
    lookDue = true
  elseif not c.ending and c.g and answered and guildId == c.g.id then
    local why = Answered(c, Game.Ms())
    if why then
      End(why)
    end
  end
end

local function Arrived()
  arrivals = arrivals + 1
  combat = Game.InCombat()
  Reconcile()
  if arrivals == 1 then
    arrivedMs = Game.Ms()           -- (the first arrival of a UI load: away until it has settled, Tick)
  else
    away, lookDue = false, true
  end
  TellState()
end

local function Goes()
  away = true
  if arrivals > 0 then
    arrivedMs = nil                 -- (a later loading screen: back at once as it ends, Arrived)
  end
  End(GOES)
  Record.Keep()                     -- (before the game saves: nothing of a guild he left is written)
  TellState()
end

local function Combat(on)
  combat = on == true
  if combat then
    End(FIGHT)
  else
    lookDue = true
  end
  TellState()
end

local function Hold(on, name)
  local now = Game.Ms()
  Budget(now)
  holding, holder = on == true, on and name or nil
  Budget(now)
  if Held() then
    End(HELD_OFF)
  else
    lookDue = true
  end
  TellState()
end

local function Guilds(left)
  if left then
    leftHeard = true
  end
  Reconcile()
end

Fill.Tick, Fill.Heard, Fill.Arrived, Fill.Goes = Entry(Tick), Entry(Heard), Entry(Arrived), Entry(Goes)
Fill.Combat, Fill.Hold, Fill.Guilds = Entry(Combat), Entry(Hold), Entry(Guilds)

function Fill.State()
  local world = Record.World()
  if missing then
    return Fill.UNAVAILABLE, missing
  elseif run then
    return Fill.FILLING, run.g and run.g.id or nil
  end
  local why = Paused()
  if why then
    return Fill.PAUSED, why, why == Fill.HOST and holder or nil
  elseif held or failed then
    return Fill.RESTING, 0, held and lastWhy or FAILED     -- (an end that holds: not before the next UI load)
  elseif world and Game.Seconds() < LaneUntil() then
    return Fill.RESTING, LaneUntil(), BACKS_OFF[lastWhy] and lastWhy or REFUSED   -- (a back-off saved: REFUSED)
  elseif world and AsksToday() >= ASKS_DAY then
    return Fill.RESTING, (world.day + 1) * DAY, SPENT
  end
  return Fill.IDLE
end

-- A guild's state says what the fill does with it: QUEUED where the fill has something to ask of it (Due: its newest
-- sales alone included, a guild that rests from its older days then reads QUEUED until that turn is over), RESTING
-- where it has not, with when it is asked again and why.
function Fill.GuildState(guildId)
  if not Game.Mine(guildId) or not Game.HasStore(guildId) then
    return Fill.NONE
  elseif Done(guildId) then
    return Fill.WHOLE
  elseif run and run.g and run.g.id == guildId then
    return Fill.FILLING
  end
  local until_ = missing and 0 or held and 0 or Record.World() and (Game.Seconds() < LaneUntil() and LaneUntil()
    or AsksToday() >= ASKS_DAY and (Record.World().day + 1) * DAY) or nil
  if until_ and Due(guildId) then
    return Fill.RESTING, until_, Fill.LIBRARY     -- (the library itself rests: State says why)
  elseif Due(guildId) then
    return Fill.QUEUED
  elseif Quiet(guildId) then
    return Fill.RESTING, QuietUntil(guildId), Fill.SILENT
  elseif Rests(guildId) or spent[guildId] then
    return Fill.RESTING, Rests(guildId) and Record.Peek(guildId).rest + REST_S or 0, Fill.SHORT
  end
  return Fill.RESTING, 0, Fill.TRIED     -- (its newest sales asked for once this UI load: again at the next)
end

-- How far the whole of the work stands, for one continuous bar: each guild of his with a guild store counts
-- SPAN_DAYS; a guild WHOLE or RESTING counts them all (nothing more is asked of it for now), one QUEUED or FILLING
-- the days it is whole for. Returns those days, all the days, the guilds done (WHOLE or RESTING) and the guilds.
function Fill.Progress()
  local held, guildsDone, count = 0, 0, 0
  local now = Game.Seconds()
  for k = 1, mineCount do
    local id = mine[k]
    local state = Fill.GuildState(id)
    if state ~= Fill.NONE then
      count = count + 1
      if state == Fill.WHOLE or state == Fill.RESTING then
        guildsDone, held = guildsDone + 1, held + Fill.SPAN_DAYS
      else
        local since = Know.WholeSince(id)
        held = held + (since and math.min(Fill.SPAN_DAYS, math.max(0, (now - since) / DAY)) or 0)
      end
    end
  end
  return held, count * Fill.SPAN_DAYS, guildsDone, count
end

-- The last fill of this UI load: why it ended (one of Fill.END_*), the guilds' turns it closed, the sales the game's
-- store gained, how long it ran (s) and when it ended (seconds since 1970). Nothing before the first ends.
function Fill.LastFill()
  return lastWhy, lastTurns, lastSales, lastSeconds, lastAt
end

-- The asks the library has had the game make today, and the most it makes in a day.
function Fill.Asks()
  return Record.World() and AsksToday() or 0, ASKS_DAY
end

Lane.OnRan(Ran)

-- A throw caught anywhere in the library while a fill is under way ends that fill, as a step that failed: at the
-- fill's next tick, since the throw may have been caught inside the game's own call. An end already noted stands.
Guard.OnThrow(function()
  if run then
    run.ending = run.ending or FAILED
    Lane.Arm(false)
  end
end)

-- A host's reading call threw (Api): the library's own code is wrong on this game, so it holds as a fill that failed
-- would: none begins this UI load, and State says so (RESTING, 0, END_FAILED), told at the next step's end.
function Fill.Failed()
  if not failed then
    failed = true
    TellState()
  end
end

I.Fill = Fill
