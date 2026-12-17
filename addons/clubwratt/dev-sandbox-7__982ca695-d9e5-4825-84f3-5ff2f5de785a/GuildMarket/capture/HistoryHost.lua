-- HistoryHost: Guild Market as the host of LibSalesHistory (game/SalesHistory), the library it requires, which keeps
-- the game's own store of each of his guilds' sales whole by itself, every guild he is in, in the background, with the
-- game's own code making each ask. Guild Market asks the game for no history itself. James, 2026-12-16: "it should
-- have a hard dependency on our library, which does the robust cache filling of guild sales, and also has some
-- methods for subscribing or polling for data and getting statuses and stuff".
--
-- As the add-on loads (the library's files have run by then: ## DependsOn loads it first), Guild Market becomes its
-- host (SalesHistory.Host: its callbacks heard), before the library's first look. What the reader reads is the game's
-- store: capture/History reads the sales into Guild Market's own, HistoryHeld keeps the days read and HistoryReader
-- words them ("N of 5 guilds fully scanned"). Here, three things:
--   held off      the library is held (SalesHistory.Hold) while a trader's scan runs ("flow began", "flow ended" of
--                 the flow SCAN) and while the add-on's work by itself rests (Work.Rests of Work.BACKGROUND: away from
--                 the add-on where it works only while he is at it, Work.AWAY; the pool at Room.TIGHT or past, "room
--                 changed"). It is let go as each clears. Combat, a loading screen and the pool near its limit the
--                 library stops for by itself; the world map stops nothing. The library bounds how long holds keep
--                 it off in all, so a long rest of the add-on's own work holds it only for a while
--   the bar       while the library fills a guild, in 1.0.46's words (James, 2026-12-16: "The bar just needs to say
--                 that it's waiting, that it's loading data, like in the past"): "Filling sales history: Scrub Team
--                 Six, day 12 of 28 (guild 3 of 5)", the days the guild is whole for (SalesHistory.WholeSince) of the
--                 library's span (SalesHistory.Span), the guild's number from the guilds done (SalesHistory.Progress);
--                 its fill the guilds done and this one's days, of all. While the library waits to begin, the same
--                 bar says only that: "Filling sales history: waiting (guild 3 of 5)". Taken off as it does neither,
--                 and where the library is not working (SalesHistory.Span nil)
--   a young guild the library holds a guild whole from a time older than the oldest sale the game holds of it where
--                 it asked the server down there and found none; the days read are told so (HistoryHeld.Floor, which
--                 refuses unless every sale held is read and the game holds them as one stretch), as the library
--                 tells the guild and, for each of his guilds, as the reading job has read everything (History.DONE:
--                 the library's last answer may come while the guild's reading is still queued, and an empty answer
--                 reads nothing new, so no History.READ follows): a guild younger than 28 days reads whole
-- The game's save error (capture/SaveError) holds nothing here: the library's asks fill the game's own store, not Guild
-- Market's saved data, and what the reading takes from it while saving is off is read again from that store at the
-- next start, since its coverage (Sales.Cover) is saved in the same tree and is lost with it.
-- Where the library's global is not there (only a world that loads Guild Market without it: the game does not)
-- nothing here runs.
-- Held: a few flags and the bar's one activity. Each answer of the library's (one every 2 s or so while it fills) words the bar once; nothing runs each
-- frame.
-- Saved: nothing (the saved rests and asks of Guild Market's own fill, before the library, are let go by
-- capture/HistoryReader).
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local Loop = GM.Loop
local GuildHistory = GM.GuildHistory
local SalesHistory = GM.SalesHistory
local History = GM.History                     -- (its DONE alone)
local HistoryHeld = GM.HistoryHeld

local HistoryHost = {}

local SCAN = "scan"         -- the flow of a trader's scan (capture/Scan.lua's Scan.FLOW), by its name
local DAY_S = 86400

local hosted = false        -- Guild Market is the library's host this UI load
local holding = false       -- it holds the library off
local guilds = {}           -- scratch: his guilds
local shown = { label = "Sales history", rank = Work.FRESH, progress = 0 }
local format = string.format

-- The library held off while a scan runs or the add-on's work by itself rests (the top comment).
local function Holds()
  local on = Flow.Running(SCAN) ~= nil or Work.Rests(Work.BACKGROUND)
  if on ~= holding then
    holding = on
    SalesHistory.Hold(on)
  end
end

-- The bar while the library fills or waits to begin (the top comment); taken off as it does neither.
local function Bar()
  local id = SalesHistory.Filling()
  local waits = not id and SalesHistory.Waits()
  local span = SalesHistory.Span()
  if not id and not waits or not span then
    Work.Hide(shown)
    return
  end
  local _, _, done, count = SalesHistory.Progress()
  local guild = math.max(1, math.min(done + 1, count))
  if id then
    local since = SalesHistory.WholeSince(id)
    local day = since == nil and 0 or since == 0 and span
      or math.min(span, math.max(0, (Clock.Seconds() - since) / DAY_S))
    shown.label = format("Filling sales history: %s, day %.0f of %s (guild %s of %s)", GuildHistory.Name(id),
      math.floor(day), span, guild, count)
    shown.progress = count > 0 and math.min(1, (done + day / span) / count) or 0
  else
    shown.label = format("Filling sales history: waiting (guild %s of %s)", guild, count)
    shown.progress = count > 0 and done / count or 0
  end
  Work.Show(shown)
end

-- A guild the library holds whole from before the oldest sale the game holds of it: the days read told so.
local function Floor(guildId)
  local count = GuildHistory.Count(guildId)
  local since = count > 0 and SalesHistory.WholeSince(guildId)
  if since and since < GuildHistory.Time(guildId, count) and not HistoryHeld.Whole(guildId) then
    HistoryHeld.Floor(guildId, since)
  end
end

Signal.On(Loop.LOADED, function()
  hosted = SalesHistory.Present()
  if hosted then
    SalesHistory.Host()
    Holds()
  end
end)

Signal.On(SalesHistory.GUILD, function(guildId)
  Floor(guildId)
  Bar()
end)

Signal.On(SalesHistory.STATE, Bar)

Signal.On(History.DONE, function()
  if hosted then
    for k = 1, GuildHistory.Guilds(guilds) do
      Floor(guilds[k])
    end
  end
end)

local function Turned(name)
  if hosted and name == SCAN then
    Holds()
  end
end

Signal.On("flow began", Turned)
Signal.On("flow ended", Turned)

local function Rests()
  if hosted then
    Holds()
  end
end

Signal.On(Work.AWAY, Rests)
Signal.On("room changed", Rests)

GM.HistoryHost = HistoryHost
