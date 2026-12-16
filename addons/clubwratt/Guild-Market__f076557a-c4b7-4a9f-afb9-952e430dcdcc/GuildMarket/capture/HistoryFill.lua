-- HistoryFill: his guilds' sales history filled, the last 28 days of each guild he lacks days of, in a minute or
-- two a guild, with no screen opened and nothing of his to press: the game's own code does the asking
-- (game/HistoryLane, which says why and how), and the fill aims it: which guild, and when it is asked again. A flow,
-- "history fill", begun by itself, as the reader finds a guild of his lacking days ("By itself", below), and by his
-- press (HistoryFill.Begin; its button, Triangle on the Scans, "Scan Your Guilds", went on 2026-12-12 as the fill by
-- itself was seen to work: the entry point stays for it to come back): one flow, one lane and the same asks, begun
-- two ways. It is the one way the add-on asks the game for history: James,
-- 2026-12-11: "I think we want to completely get rid of the 4-minute fetch. It should just be the fast version, or it
-- fails, or those listings are just populated while we're online." A guild it cannot complete is shown as it stands
-- (HistoryReader.Status) and tried again by its own rule below, never handed to another way of asking.
--
-- James, 2026-12-10: "find the fastest way for a new user to fill their entire history without manually going to
-- guilds ... scrolling the pages, and clicking Show More", "I want this automated as much as possible", and "the
-- goal for this backward scan is to fill in holes ... a little bit intelligent about what we already know ... and
-- that it doesn't coincide, conflict, or collide with other processes". An add-on's own ask, one every 240 s in the
-- game's queue, could not do it: about half of each guild's month was missing (console.log:58150, 58234, 58257).
--
-- What it asks for. Only what is missing (HistoryLane.Aim): where the game holds older sales below a hole, the gap
-- between the sales it holds up to date and the oldest it holds, of which the game sends what it lacks (a guild
-- with one small hole took one answer, an emptied one 48: console.log:59893-59897); where it holds none older, the
-- next older sales, as the game's "Show More" gives them; where the game does not say it holds the guild's sales up
-- to date (after a restart of the game), the newest first, as the game's own first ask does. What arrives is read as
-- any history is (capture/History, a job of the one scheduler, work/Work).
--
-- It hears the reader's HistoryReader.LACKS, and exports his press (Begin). A fill is for every guild of his whose days read are
-- short of 28 (capture/HistoryHeld: what the add-on has read and kept, which is what "Guild sales: all 5 guilds hold
-- 28 days" tells him) and whose sales the game does not hold up to date 28 days back (Full: the game says they are
-- up to date, and holds them with none missing that far). The guilds the game holds no sale of come last (an ask of
-- one may never be answered: Sons Of Mer, console.log:39165), and a guild the game had no more of, or did not answer
-- for, earlier in this UI load is left alone.
--
-- The flow, one step, "fill: guild": the bar shows and the lane is held (HistoryLane.Hold). The lane is aimed at a
-- guild and kicked: the game's next frame asks for what the game lacks of it next, and each answer asks again by
-- itself (the game's own history update runs the lane). Then:
--   the guild Full          the lane is aimed at his next guild and kicked
--   no answer for IDLE_MS    kicked again, KICKS_MOST times at most; then, with no ask out, the game's page refresh
--       has nothing to ask for though its store of the guild is short: its older days are asked for by their times
--       (capture/HistoryReach, which says why the refresh asks nothing): a sale found 28 days back, the lane fills
--       down to it; asked down to its 28 days with all of it held, the guild is whole (HistoryHeld.Floor: James,
--       2026-12-13, "If we made a robust scan for a certain range, that range should be considered scanned"); the
--       reach failed, or the guild was asked for its newest alone: it is left short, and rests. Or (an ask of the
--       game's own still out STALL_MS after the last answer) the game does not answer for it: his next guild, and
--       this one is not taken up again this UI load
--   no guild left    it ends: every guild filled
-- It ends at once where the game counts an ask of the lane's an add-on's (240 s an ask; a game that tells them
-- otherwise than 0.1.53's console did: the log says, once), where the game's frame did not run a kick (the log says,
-- once), with the pool at Room's limit, and as the UI goes (the reader's next look after the arrival begins it
-- again). However it ends, everything taken is given back (Flow.Took): the lane and the bar.
--
-- By itself. James, 2026-12-11: "Is the fill sales history functionality something that can run without a button
-- press? ... it needs to be done intelligently, and we need to have a shit ton of tests to make sure that we never
-- overly spam those". The reader says "history lacks" (HistoryReader.LACKS) as its look finds a guild of his lacking
-- days, once everything the game holds is read; the fill then begins for every guild that lacks. What it asks of the game is what the guild lacks, at the pace of the game's own screen;
-- what holds it is that it never asks where asking brings nothing:
--   only what lacks       nothing begins while his days read are whole (HistoryHeld.Whole), nor before the reader's
--                         first look of a UI load has read what the game holds; a guild the game holds Full is
--                         read, never asked
--   only to his days      a guild's turn ends as the add-on holds its 28 days (HistoryHeld.Whole), whatever holes
--                         the game's own store of it has: what he holds is not asked for again; and as the game
--                         answers holding no sale of the guild: its last full scan, kept (HistoryHeld), after which
--                         it is asked for its newest alone, once a UI load, its turn ending at the answer
--   a guild left short    a guild the fill ended for with the game having no more of it, or not answering, rests
--                         REST_S, across UI loads (saved): the game will not have more sooner. The rest is from
--                         its older days alone: where his days read do not reach the present (a start of the game)
--                         the fill asks for its newest sales, once a UI load, and ends its turn as they do.
--                         A guild the game did not answer for rests whole (saved: quiet), its newest neither asked
--   the lane refused      where the game counted the lane's ask an add-on's, its frame did not run the lane, or a
--                         step of the fill threw (the game's code changed under it), no fill begins for
--                         LANE_REST_S (saved); after it an ask the game counts its own ends the rest
--   a day's asks          by itself the fill has the game ask ASKS_DAY times a calendar day at the most (saved), what
--                         the add-on's own queue would have let through in it: it ends there, "the day's asks are
--                         spent", and begins again the next day. The count begins anew only as the calendar moves
--                         on: with his clock set back it stands until the clock is past its day
--   an end not named      a fill goes on by itself only after an end named good: every guild filled, a loading
--                         screen, the day's asks spent. After any other end (its lane refused, a throw, the pool at
--                         its limit, one no one foresaw) none begins again this UI load
--   beside other work     not while a scan runs (it begins as the scan ends, where a look found a guild lacking);
--                         and since it begins only at the reader's look, not where the add-on's own work rests for
--                         want of room
-- It tells him nothing as it begins, runs or ends by itself, nor where the lane was refused (the log says): the bar says
-- what runs, "Filling sales history". At his press, one line as it ends, only where sales came: "Guild Sales Scanned:
-- (5/5) 2,012 Sales Found" (the guilds fully scanned, HistoryReader.Scanned, of his guilds); and with nothing to scan,
-- the Scans' words. James, 2026-12-12: "the alert text after the scan is too verbose and should fit on one line",
-- and "dont show superfluous alerts ... We're making a seamless experience not a debugging addon".
-- A loading screen ends it, and the reader's next look after the arrival begins it again.
-- Saved in the world, historyFill = { lane = when the lane was refused (0: never), day = the day (days since 1970)
-- the asks are of, asks = the asks that day, rest = { [guild id] = when the fill left it short } }. A tree saved by
-- 0.1.66 also holds off (1 where he stopped the fill with the button that is gone): it loads, and is ignored.
-- reach = 1: the rests are of a build that reaches for a guild's older days before it leaves it short; a tree
-- without it (0.1.110 and before) has its rests let go once, as it is opened.
--
-- In the log, "capture:" lines, once an event:
--   history fill: begun by itself: 2 guild(s) lacking days: Scrub Team Six 5274 held, up to date 3.5 days back; ...
--   history fill: Scrub Team Six: 16 answer(s) in 47 s (a mean of 2245 ms apart, the longest 2269), +3873 from the
--       game: 5274 -> 9147 held, up to date 3.5 -> 29.2 days back; ended: 28 days up to date
--   history fill: turned to Psijic Supreme Order 13985 held, up to date 0.0 days back
--   history fill: ended: every guild filled; 3 guild(s), +26073 sales in 290 s; the pool 43.4 -> 57.8 MB; by itself,
--       54 of 360 asks today
--   history fill: Scrub Team Six: asked by the game's frame: the game counts the ask an add-on's; asks out: ...
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local Room = GM.Room
local Loop = GM.Loop
local Saved = GM.Saved
local GuildHistory = GM.GuildHistory
local HistoryLane = GM.HistoryLane
local HistoryHeld = GM.HistoryHeld
local HistoryReach = GM.HistoryReach
local HistoryReader = GM.HistoryReader         -- (its LACKS, and its words of how many guilds are fully scanned)
local Text = GM.Text
local History = GM.History                     -- (its ASKED alone)

local HistoryFill = {}


local FILL = "history fill"
local DAYS = 28
local POLL_MS = 500
local KICK_MS = 1500        -- the game's frame runs a kick within this, or the kick is taken back
local IDLE_MS = 4000        -- no answer this long (the game's own answers come 2 to 2.5 s apart): kicked again
local KICKS_MOST = 3        -- kicked this often with no answer between: nothing goes out for the guild (NoAsk)
local REACHES_MOST = 2      -- a guild's older days are reached for this often in a turn (capture/HistoryReach)
local STALL_MS = 60000      -- an ask of the game's own out this long after the last answer: it is not answering
local STOPPED, GOES, SPENT = "he stopped it", "the UI goes", "the day's asks are spent"
-- By itself (the top comment). Each figure with its reason:
local ADDON_MS = 240000     -- an add-on's ask waits this long in the game's queue (the top comment)
local ASKS_DAY = 86400000 / ADDON_MS      -- 360: what that queue lets through in a day, the most the fill asks by itself
local REST_S = 86400        -- a guild left short rests a day: the game's day, as its asks are counted by the day
local LANE_REST_S = 86400   -- a day (James, 2026-12-14: "backing off for a full week is pretty insane ... only back off for like one day")
local SCAN = "scan"         -- the flow of a trader's scan (capture/Scan.lua's Scan.FLOW), by its name

local guilds = {}
local spent = {}            -- by guild: the game had no more of it, this UI load
local tried = {}            -- by guild: taken for its newest sales alone, this UI load (once: Wants)
local NONE = {}
local HELD = "his " .. DAYS .. " days held"   -- a guild's turn ends: the add-on holds its days (HistoryHeld.Whole)
local NONE_HELD = "the game answered holding no sale of it"    -- or there are none (HistoryHeld.Whole)
-- A guild that rests is asked for its newest sales alone: what Wants answers, and the words its turn ends by.
local NEWEST = "up to date, the sales made while he was away read (it rests from its older days)"
local DOWN = "asked down to its " .. DAYS .. " days: the game has none older"
local kept = nil            -- world.historyFill (the top comment); nil where no world is open
local lacking = false       -- that the game lacks what the lane needs was written, this UI load
local held = false          -- a fill by itself ended otherwise than by an end named good: none by itself this UI load
local lacked = false        -- the reader's look found a guild of his lacking days, this UI load
local AWAY = "he turned away from the add-on, which works only while he is at it"
local GOOD = { ["every guild filled"] = true, [GOES] = true, [SPENT] = true, [AWAY] = true }

Saved.Part("history fill", function(w)
  local k = w.historyFill
  if k == nil then
    return true
  elseif type(k) ~= "table" or type(k.rest) ~= "table" or k.off ~= nil and type(k.off) ~= "number"
      or k.quiet ~= nil and type(k.quiet) ~= "table" or type(k.lane) ~= "number"
      or k.reach ~= nil and type(k.reach) ~= "number"
      or type(k.day) ~= "number" or type(k.asks) ~= "number" then
    return false
  end
  for id, at in pairs(k.rest) do
    if type(id) ~= "number" or type(at) ~= "number" then
      return false
    end
  end
  return true
end, function(w)
  w.historyFill = w.historyFill or { lane = 0, day = 0, asks = 0, rest = {} }
  kept = w.historyFill
  if kept.reach ~= 1 then       -- (rests kept by a build that could not reach a guild's older days: asked anew)
    kept.rest, kept.reach = {}, 1
  end
end)

-- The asks the fill has had the game make by itself today: the count begins anew with the calendar's day.
local function AsksToday()
  local today = math.floor(Clock.Seconds() / 86400)
  if today > kept.day then          -- (a clock set back opens no second day: the count stands until it is past)
    kept.day, kept.asks = today, 0
  end
  return kept.asks
end

-- The guild was left short by the fill (the game had no more of it, or did not answer), or came whole.
local function Left(guildId, short, quiet)
  spent[guildId] = short or nil
  if kept then
    kept.rest[guildId] = short and Clock.Seconds() or nil
    if quiet or kept.quiet then
      kept.quiet = kept.quiet or {}
      kept.quiet[guildId] = short and quiet and Clock.Seconds() or nil
    end
  end
end

-- The lane was refused (the game counted its ask an add-on's, or its frame did not run it), or works.
local function Lane(refused)
  if kept then
    kept.lane = refused and Clock.Seconds() or 0
  end
end
local shown = { label = "Sales history", rank = Work.FRESH, progress = 0 }
local format = string.format

local WAIT = Flow.Wait(POLL_MS, GuildHistory.CHANGED, HistoryLane.RAN)

-- How many days back from the present the game holds the guild's sales with none missing.
local function Reach(guildId)
  local time = GuildHistory.Gapless(guildId)
  return time and (Clock.Seconds() - time) / 86400 or 0
end

-- Full: the game says it holds the guild's sales up to date, with none missing DAYS back.
local function Full(guildId)
  return GuildHistory.UpToDate(guildId) and Reach(guildId) >= DAYS
end

-- Whether the game's own store of the guild's sales is short (not Full), and the game not yet found to have no more
-- of it.
local function Short(guildId)
  return GuildHistory.HasStore(guildId) and not Full(guildId) and not spent[guildId]
end

local function Stands(guildId)
  return format("%s %s held, up to date %.1f days back", GuildHistory.Name(guildId), GuildHistory.Count(guildId),
    Reach(guildId))
end

local function Pool()
  local pool = Room.Pool()
  return pool and format("%.1f", pool) or "?"
end

-- The bar: the guild, its days, and which guild of how many. The fill never falls back.
local function Bar(c)
  local g = c.g
  local reach = math.min(DAYS, Reach(g.id))
  shown.label = format("Filling sales history: %s, day %.0f of %s (guild %s of %s)", GuildHistory.Name(g.id),
    math.floor(reach), DAYS, c.done + 1, #c.list)
  shown.progress = math.max(shown.progress, (c.done + reach / DAYS) / #c.list)
end

-- The guild under way is asked for: the lane aimed at it, and the game's next frame asks.
local function Kick(c, now)
  local g = c.g
  g.idleMs, g.kicks, g.kickedMs = now, g.kicks + 1, now
  HistoryLane.Aim(g.id)
  HistoryLane.Kick()
end

-- A guild is taken up.
local function Take(c, guildId)
  local now = Clock.Ms()
  c.g = { id = guildId, answers = 0, longestMs = 0, beganMs = now, kicks = 0, held = GuildHistory.Count(guildId),
    reach = Reach(guildId), newest = c.newest[guildId], reaches = 0 }
  Bar(c)
  Kick(c, now)
end

-- The guild under way is done: its line.
local function Done(c, why)
  local g = c.g
  HistoryReach.Stop()
  local id, apart = g.id, g.answers > 1 and (g.lastMs - g.firstMs) / (g.answers - 1) or 0
  local gained = GuildHistory.Count(id) - g.held
  Log.Add("capture C02", "history fill: %s: %s answer(s) in %.0f s (a mean of %.0f ms apart, the longest %.0f), +%s from "
    .. "the game: %s -> %s held, up to date %.1f -> %.1f days back; ended: %s", GuildHistory.Name(id), g.answers,
    (Clock.Ms() - g.beganMs) / 1000, apart, g.longestMs, gained, g.held, GuildHistory.Count(id), g.reach, Reach(id), why)
  c.done, c.gained, c.walked[id], c.g = c.done + 1, c.gained + gained, true, nil
end

-- The words a guild's turn ends by where the add-on holds what there is of it (HistoryHeld.Whole): its 28 days, or
-- none, the game having answered holding no sale of it.
local function Held(guildId)
  if GuildHistory.Count(guildId) > 0 then
    return HELD
  end
  return HistoryHeld.Joined(guildId) and NONE_HELD or format("no answer in %.0f s; none held at its last full scan",
    IDLE_MS / 1000)
end

-- His next guild of the list not yet walked whose store is still short.
local function Next(c)
  for k = 1, #c.list do
    local id = c.list[k]
    if not c.walked[id] and (Short(id) or c.newest[id] and not HistoryHeld.Joined(id)) then
      return id
    end
  end
  return nil
end

-- The guild under way is done: the next guild is taken up, or with none left the flow ends.
local function Turn(c, why)
  Done(c, why)
  local nextId = Next(c)
  if not nextId then
    return Flow.End("every guild filled")
  end
  Log.Add("capture C02", "history fill: turned to %s", Stands(nextId))
  Take(c, nextId)
  return nil
end

-- An answer for the guild under way: Full, the next guild; else the bar follows.
local function Answered(c, now)
  local g = c.g
  local since = now - (g.lastMs or g.beganMs)
  g.answers, g.firstMs, g.lastMs, g.idleMs, g.kicks = g.answers + 1, g.firstMs or now, now, now, 0
  if g.answers > 1 and since > g.longestMs then
    g.longestMs = since
  end
  if Full(g.id) then
    Left(g.id, false)
    return Turn(c, DAYS .. " days up to date")
  elseif g.newest and HistoryHeld.Joined(g.id) then
    return Turn(c, Held(g.id) == NONE_HELD and NONE_HELD or NEWEST)   -- (its rest stands: older days not asked again)
  elseif HistoryHeld.Whole(g.id) then        -- (the answer before this one is read by now: he holds his 28 days,
    Left(g.id, false)                        -- whatever holes the game's own store has: no more of it is asked;
    return Turn(c, Held(g.id))               -- or it answered holding no sale of the guild: none to read)
  end
  Bar(c)
  return nil
end

-- The game ran the lane. An ask it counts an add-on's ends the fill: it would wait 240 s an ask, and the request
-- it was made on is an add-on's until the UI reloads.
local function Ran(c, byKick, whose)
  local g = c.g
  if byKick then
    g.kickedMs = nil
  end
  if whose then
    Signal.Emit(History.ASKED)               -- (the trail's step: an ask is out)
  end
  if whose == GuildHistory.OWN then
    Lane(false)
    if c.auto and kept then                  -- (the day's asks bound what begins by itself; his press is his own)
      kept.asks = AsksToday() + 1
      if kept.asks >= ASKS_DAY then
        return Flow.End(SPENT)
      end
    end
    return nil
  elseif whose ~= GuildHistory.ADDON then
    return nil
  end
  Lane(true)
  Log.Add("capture C02", "history fill: %s: asked by the game's %s: the game counts the ask an add-on's; asks out: %s",
    GuildHistory.Name(g.id), byKick and "frame" or "history update", HistoryLane.Out() or "none")
  return Flow.End("the game counts the lane's ask an add-on's")
end

-- Nothing goes out for the guild under way, though the game's store of it is short: the game's page refresh has
-- nothing to ask for (capture/HistoryReach says when). Its older days are reached for by their times, REACHES_MOST
-- times a turn at the most; a guild asked down to its 28 days holds all there is (HistoryHeld.Floor); else it is left
-- short, and rests. A guild asked for its newest alone that is still not up to date rests whole.
local function NoAsk(c, now)
  local g = c.g
  if g.floor then
    local whole = HistoryHeld.Floor(g.id, g.floor)
    Left(g.id, not whole)
    return Turn(c, whole and DOWN or "asked down to its days, yet the game does not hold them as one stretch")
  elseif not g.newest and g.reaches < REACHES_MOST and HistoryReach.Begin(g.id, now) then
    g.reaches = g.reaches + 1
    return nil
  end
  Left(g.id, true, g.newest)
  return Turn(c, "the game has no more of it")
end

-- The reach under way for the guild: a sale found in its far days, the lane fills down to it; asked down to its 28
-- days, what is held is all there is, kept so once every sale that came is read; failed, the guild is left short.
local function Reaching(c, now)
  local g = c.g
  local outcome, what = HistoryReach.Step(now)
  if not outcome then
    return nil
  end
  if c.auto and kept then
    kept.asks = AsksToday() + HistoryReach.Asked()
  end
  if outcome == HistoryReach.FAILED then
    Left(g.id, true)
    return Turn(c, "its older days were asked for: " .. what)
  elseif outcome == HistoryReach.DOWN then
    g.floor = what
    if HistoryHeld.Floor(g.id, what) then
      Left(g.id, false)
      return Turn(c, DOWN)
    end
  end
  g.kicks = 0
  Kick(c, now)
  return nil
end

-- Every POLL_MS: the pool, a reach under way, a kick the game's frame never ran, and a guild whose answers have
-- stopped.
local function Poll(c, now)
  local g = c.g
  if not Room.For(0) then
    return Flow.End("the pool is near its limit")
  elseif HistoryReach.Running() then
    return Reaching(c, now)
  elseif g.kickedMs and now - g.kickedMs >= KICK_MS then
    HistoryLane.Unkick()
    Lane(true)
    Log.Add("capture C02", "history fill: %s: the game's frame did not run the lane in %.1f s (thrown within it: the "
      .. "[Errors] lines say): taken back", GuildHistory.Name(g.id), KICK_MS / 1000)
    return Flow.End("the game's frame did not run the lane")
  elseif now - g.idleMs < IDLE_MS then
    return nil
  elseif Full(g.id) then
    Left(g.id, false)
    return Turn(c, DAYS .. " days up to date")
  elseif HistoryHeld.Whole(g.id) then
    Left(g.id, false)
    return Turn(c, Held(g.id))
  elseif g.newest and HistoryHeld.Joined(g.id) then
    return Turn(c, NEWEST)
  elseif g.kicks < KICKS_MOST then
    Kick(c, now)
    return nil
  elseif HistoryLane.Asks() == 0 then
    return NoAsk(c, now)
  elseif now - (g.lastMs or g.beganMs) < STALL_MS then
    return nil
  end
  Left(g.id, true, true)
  return Turn(c, format("the game did not answer for %.0f s (asks out: %s)", STALL_MS / 1000, HistoryLane.Out() or "none"))
end

Flow.Step("fill: guild", function(flow, c, signal, a, b)
  if signal == nil then
    shown.label, shown.progress = "Sales history", 0
    Work.Show(shown)
    Flow.Took(flow, Work.Hide, shown)
    local words = ""
    HistoryLane.Hold()
    Flow.Took(flow, HistoryLane.Release)
    for k = 1, #c.list do
      words = words .. (k > 1 and "; " or "") .. Stands(c.list[k])
        .. (c.newest[c.list[k]] and " (it rests: asked for its newest sales alone)" or "")
    end
    Log.Add("capture C02", "history fill: begun %s: %s guild(s) lacking days: %s", c.auto and "by itself" or "at his press",
      #c.list, words)
    Take(c, c.list[1])
    return WAIT
  elseif signal == HistoryLane.RAN then
    return Ran(c, a, b) or WAIT
  elseif signal == GuildHistory.CHANGED then
    return b and a == c.g.id and Answered(c, Clock.Ms()) or WAIT
  end
  return Poll(c, Clock.Ms()) or WAIT
end)

Flow.Define(FILL, { "fill: guild" })

-- Whether the guild rests from the fill by itself: left short less than REST_S ago.
local function Rests(guildId)
  local at = kept and kept.rest[guildId]
  return at ~= nil and Clock.Seconds() < at + REST_S
end

-- Whether the guild rests whole: the game did not answer for it less than REST_S ago (or was asked for its newest
-- alone and did not bring it up to date). Nothing of it is asked for, its newest sales neither: an ask the game
-- does not answer is not sent again at every UI load.
local function Quiet(guildId)
  local at = kept and kept.quiet and kept.quiet[guildId]
  return at ~= nil and Clock.Seconds() < at + REST_S
end

-- What the fill by itself has to do for a guild of his: nothing (nil), where its days read are whole and joined to
-- the present; fill it (true), where the game's store of it is short, it does not rest and its days are not whole;
-- or, where it rests, the game was found to have no more of it, or its days are whole but not joined (a guild with
-- no sale at its last full scan, HistoryHeld's top comment: only what is newer is asked), ask for its
-- NEWEST sales alone, once a UI load, while his days read of it are not joined to the present (HistoryHeld.Joined) and
-- it does not rest whole (Quiet). A game that has started again holds none of his guilds up to date down to what he
-- holds, and the sales made while he was away are an ask or two each: a rest is from asking again for older days
-- the game does not have, never from those (James, 2026-12-11: "if you log in, we should fill in the data from when
-- we were offline"). The test is his days read, not the game's word alone: the game calls a guild up to date on
-- the few sales it was told as he logged in, with those made while he was away still missing below them
-- (console.log:70397: "Scrub Team Six 27 (the game: 6821 sales, up to date yes, none missing 0.0 days back)").
local function Wants(guildId, pressed)
  local whole = HistoryHeld.Whole(guildId)
  if not GuildHistory.HasStore(guildId) or whole and HistoryHeld.Joined(guildId) then
    return nil
  elseif pressed then
    spent[guildId] = nil                     -- (his press asks again what a fill of this UI load left short)
    return true
  elseif Short(guildId) and not Rests(guildId) and not whole then
    return true
  elseif not HistoryHeld.Joined(guildId) and not tried[guildId] and not Quiet(guildId) then
    return NEWEST
  end
  return nil
end

-- The fill begins, where there is something to fill. By itself: of a guild that rests, its newest sales alone. At
-- his press (HistoryFill.Begin): every guild of his whose days read are not whole, a rest or not, as he asks for it;
-- it is the same flow, the same lane and the same asks, begun another way, and he is told what it found (the top
-- comment).
local function Start(pressed)
  local missing = HistoryLane.Missing()
  if missing then
    if pressed or not lacking then
      Log.Add("capture C02", "history fill: not begun: %s", missing)
    end
    lacking = true
    return pressed and HistoryLane.Tell("this version of the game has no way to scan your guilds' sales") or nil
  end
  local n = GuildHistory.Guilds(guilds)
  for id in pairs(n > 0 and kept and kept.rest or guilds) do     -- (a guild he is in no more: its rest goes)
    local his = false
    for k = 1, n do
      his = his or guilds[k] == id
    end
    if n > 0 and not his then
      kept.rest[id] = nil
      if kept.quiet then
        kept.quiet[id] = nil
      end
    end
  end
  -- His guilds he lacks days of whose store in the game is short, the guilds the game holds no sale of last; no
  -- list is made where none is (a look comes at each sale the game tells).
  local list, newest = nil, nil
  for pass = 1, 2 do
    for k = 1, n do
      local id = guilds[k]
      local want = (GuildHistory.Count(id) == 0) == (pass == 2) and Wants(id, pressed)
      if want then
        list = list or {}
        list[#list + 1] = id
        if want == NEWEST then
          newest = newest or {}
          newest[id], tried[id] = true, true
        end
      end
    end
  end
  if list then
    Flow.Start(FILL, { list = list, newest = newest or NONE, done = 0, gained = 0, walked = {}, beganMs = Clock.Ms(),
      pool = Pool(), auto = not pressed })
  elseif pressed and HistoryReader.Status() then     -- (his press, with nothing to scan: "... 5 of 5 guilds fully scanned")
    HistoryLane.Tell(HistoryReader.Status())
  end
end

-- By itself (the top comment): heard as the reader's look finds a guild of his lacking days.
local function Auto()
  if not kept or held or Flow.Running(FILL) or Flow.Running(SCAN) or Work.Rests(Work.BACKGROUND)
      or Clock.Seconds() < kept.lane + LANE_REST_S or AsksToday() >= ASKS_DAY then
    return
  end
  Start()
end

Signal.On("flow ended", function(name, why, c)
  if name == SCAN and lacked then
    Auto()                                -- (held back beside the scan: the reader's look found a guild lacking)
    return
  elseif name ~= FILL then
    return
  end
  if c.g then
    Done(c, why)
  end
  if not GOOD[why] then
    held = true
    if why == "failed" then
      Lane(true)                          -- (a step threw: the game's code changed under the lane, or the fill's did)
    end
  end
  Log.Add("capture C02", "history fill: ended: %s; %s guild(s), +%s sales in %.0f s; the pool %s -> %s MB%s", why, c.done, c.gained, (Clock.Ms() - c.beganMs) / 1000, c.pool, Pool(),
    kept and format("; by itself, %s of %s asks today", AsksToday(), ASKS_DAY) or "")
  if not c.auto and why ~= GOES and c.gained > 0 then      -- (one line, and only where sales came: the top comment)
    local scanned, of = HistoryReader.Scanned()
    HistoryLane.Tell(format("Guild Sales Scanned: (%s/%s) %s Sales Found", Text.Whole(scanned), Text.Whole(of),
      Text.Count(c.gained)))
  end
end)

Signal.On(Loop.GOES, function()
  local flow = Flow.Running(FILL)
  if flow then
    Flow.Cancel(flow, GOES)
  end
end)

-- Away from the add-on, where it works only while he is at it (work/Work, AWAY), nothing is asked of the game: a
-- fill under way ends, his own too, and the reader's look as he is back begins one by itself where a guild lacks.
Signal.On(Work.AWAY, function(on)
  local flow = on and Flow.Running(FILL)
  if flow then
    Flow.Cancel(flow, AWAY)
  end
end)

Signal.On(HistoryReader.LACKS, function()
  lacked = true
  Auto()
end)

-- His press: begins the fill for every guild of his that lacks days; pressed while a fill runs, it stops that fill,
-- and none begins by itself again this UI load. No button calls it now (James, 2026-12-12: "remove that \"Triangle
-- Scan Your Guilds\" button now from the scans page because I think we fixed the auto scan. We can always put it
-- back later"): it is the entry point a button would call, kept with the press's words, and the tests' way to press.
function HistoryFill.Begin()
  local flow = Flow.Running(FILL)
  if flow then
    Flow.Cancel(flow, STOPPED)
    return
  end
  held = false
  Start(true)
end

GM.HistoryFill = HistoryFill
