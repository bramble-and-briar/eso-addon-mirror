-- HistoryReader: how far his guilds' sales history is, in a player's words. It asks the game for nothing: what a
-- guild's days hold comes from what the game holds and tells by itself (capture/History reads it, capture/HistoryHeld
-- keeps the days read; LibSalesHistory fills the game's store, capture/HistoryHost). James, 2026-12-11: "I think we
-- want to completely get rid of the 4-minute fetch. It should just be the fast version, or it fails, or those
-- listings are just populated while we're online."
--
--   HistoryReader.Status([guildId])   the words of how far his guilds' history is: with a guild, that guild's (Your
--                  Guilds' words beside its row: "Sales history: 21 of 28 days held.", and where LibSalesHistory asks
--                  nothing of it for now, why and when it asks again: REST_WORDS, or where it cannot fill,
--                  UNAVAILABLE_WORDS); without, all of them, the count ("Guild sales: 4 of 5 guilds fully scanned"),
--                  which the bar shows while sales are read (History.Say), and where the library cannot fill, once,
--                  that and what it means for him ("... scanned. Sales history is unavailable on this version of
--                  the game. Prices use the listings seen at traders."). Nothing for a guild not his, or where he is in none. James, 2026-12-12: "Just
--                  say how many are fully scanned"
--                  A guild counts as fully scanned where its days read are whole (HistoryHeld.Whole: a guild the
--                  game holds no sale of once asked is), or it has no guild store and so no sales to read
--
-- A look: once everything the game holds of his guilds is read (History.DONE: the reading job has nothing left), at
-- an arrival after a loading screen, and as room opens again. It joins what the game holds to the days read
-- (HistoryHeld.Grow). Nothing is looked at between a loading screen and the arrival, nor while the add-on's own work
-- rests (Work.Rests: for want of room, from 80 MB, or while he is away from the add-on where it is built to work only
-- while he is at it); a look comes as he is back.
--
-- In the log, "capture:" lines, once an event: at "settled" after a UI load, each guild's days and what the game
-- holds of it then with no request made (how many sales, whether it says they are up to date, how far back it holds
-- them with none missing); and as a guild's days come whole or are whole no more after that line (HistoryHeld.WHOLE),
-- the same of that guild. Nothing per event or per frame.
--
-- Saved: nothing. A tree an earlier build saved holds historyAsk and historySilent (the request it had asked and the
-- guilds the game sent nothing for), or historyFill (Guild Market's own fill's rests and asks a day, before
-- LibSalesHistory filled): they load, and are let go.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Loop = GM.Loop
local Saved = GM.Saved
local GuildHistory = GM.GuildHistory
local History = GM.History
local SalesHistory = GM.SalesHistory
local Work = GM.Work
local HistoryHeld = GM.HistoryHeld
local Days, Whole = HistoryHeld.Days, HistoryHeld.Whole

local HistoryReader = {}

local DAYS = 28
-- Why LibSalesHistory asks nothing of a guild for now (SalesHistory.Rests), in his words, each with when it goes on.
local REST_WORDS = {
  [SalesHistory.SHORT] = "The game gives no more of it for now; LibSalesHistory asks again %s.",
  [SalesHistory.SILENT] = "The game did not answer for it; LibSalesHistory asks again %s.",
  [SalesHistory.TRIED] = "Its newest sales were asked for; LibSalesHistory asks for more %s.",
  [SalesHistory.LIBRARY] = "LibSalesHistory is resting; it asks again %s.",
}
-- Where LibSalesHistory cannot fill (SalesHistory.Unavailable), in his words: beside a guild's row short of its days,
-- and once in the words over all his guilds, with what it means for him (MEANS).
local UNAVAILABLE_WORDS = {
  [SalesHistory.GAME] = "Sales history is unavailable on this version of the game.",
  [SalesHistory.REFUSED] = "Sales history is resting: the game refused its request; it asks again %s.",
  [SalesHistory.BROKEN] = "Sales history is unavailable: LibSalesHistory is not working.",
}
local MEANS = " Prices use the listings seen at traders."
local settled = false
local away = false            -- between Loop.GOES and the next arrival: nothing is looked at
local guilds = {}             -- scratch: the guild list
local was = {}                -- by guild: whole or not as the last line about it said (the UI load's, or a change's)

Saved.Part("history reader", function()
  return true
end, function(w)
  w.historyAsk, w.historySilent, w.historyFill = nil, nil, nil
end)

local function Mine(guildId)
  for k = 1, GuildHistory.Guilds(guilds) do
    if guilds[k] == guildId then
      return true
    end
  end
  return false
end

local function Name(guildId)
  return GuildHistory.Name(guildId) or ""
end

local function Held(guildId)
  return Text.Whole(math.floor(Days(guildId)))
end

-- How many of his guilds are fully scanned, of how many (the top comment).
local function Scanned()
  local n, scanned = GuildHistory.Guilds(guilds), 0
  for k = 1, n do
    if Whole(guilds[k]) or not GuildHistory.HasStore(guilds[k]) then
      scanned = scanned + 1
    end
  end
  return scanned, n
end

local function When(time)
  local left = time - Clock.Seconds()
  return time == 0 and "at your next reload or login" or left < 60 and "now" or "in " .. Text.Span(left)
end

-- Where the library cannot fill, in his words (UNAVAILABLE_WORDS), after a space; "" where it can.
local function Unavailable()
  local why, time = SalesHistory.Unavailable()
  return why and " " .. string.format(UNAVAILABLE_WORDS[why], When(time)) or ""
end

-- Why the library asks nothing of the guild for now and when it asks again, after a space; "" where it asks. Where
-- the library cannot fill, that instead.
local function Rest(guildId)
  local cannot = Unavailable()
  if cannot ~= "" then
    return cannot
  end
  local why, time = SalesHistory.Rests(guildId)
  if not why then
    return ""
  end
  return " " .. string.format(REST_WORDS[why], When(time))
end

local function Status(guildId)
  if guildId then
    if not Mine(guildId) then
      return nil
    elseif not GuildHistory.HasStore(guildId) then
      return "Sales history: none to read: the guild has no guild store (it needs more members)."
    elseif Whole(guildId) then
      return "Sales history: the last 28 days held."
    end
    return "Sales history: " .. Held(guildId) .. " of 28 days held." .. Rest(guildId)
  end
  local scanned, n = Scanned()
  if n == 0 then
    return nil
  end
  local cannot = Unavailable()
  return "Guild sales: " .. Text.Whole(scanned) .. " of " .. Text.Whole(n) .. " guilds fully scanned"
    .. (cannot ~= "" and "." .. cannot .. MEANS or "")
end
HistoryReader.Status = Status

-- What the game holds of a guild with no request made: "Scrub Team Six 27 (the game: 5274 sales, up to date no, none
-- missing 0.0 days back)".
local function Stands(guildId)
  if not GuildHistory.HasStore(guildId) then
    return Name(guildId) .. " no guild store"
  end
  local gapless = GuildHistory.Gapless(guildId)
  return string.format("%s %.0f (the game: %s sales, up to date %s, none missing %.1f days back)", Name(guildId),
    math.floor(Days(guildId)), GuildHistory.Count(guildId), GuildHistory.UpToDate(guildId) and "yes" or "no",
    gapless and (Clock.Seconds() - gapless) / 86400 or 0)
end

-- The look (the file's top comment).
local function Look()
  if not settled or away or not Saved.World() or History.Reading() or Work.Rests(Work.BACKGROUND) then
    return
  end
  for k = 1, GuildHistory.Guilds(guilds) do
    HistoryHeld.Grow(guilds[k])
  end
end

Loop.Settled("the history reader", function()
  settled = true
  if not Saved.World() then
    return
  end
  local n = GuildHistory.Guilds(guilds)
  if n > 0 then
    HistoryHeld.Keep(Mine)                          -- (a guild he is in no more: its days read go)
    local days = {}
    for k = 1, n do
      days[k], was[guilds[k]] = Stands(guilds[k]), Whole(guilds[k])
    end
    Log.Add("capture C04", "history: the UI loaded: days held of %s: %s", DAYS, table.concat(days, ", "))
  end
  Look()
end)

Signal.On(History.DONE, Look)

Signal.On("room changed", Look)

Signal.On(Work.AWAY, Look)      -- (back at the add-on, where it works only while he is at it: Work.Rests says so)

Signal.On(Loop.GOES, function()
  away = true
end)

Signal.On(Loop.ARRIVED, function(first)
  away = false
  if not first then
    Look()
  end
end)

Signal.On(HistoryHeld.WHOLE, function(guildId, whole)
  if settled and was[guildId] ~= nil and was[guildId] ~= whole then
    was[guildId] = whole
    Log.Add("capture C04", "history: %s: %s: %s", Name(guildId), whole and "28 days held" or "28 days held no more",
      Stands(guildId))
  end
end)

History.Say(function()
  return Status()
end)

GM.HistoryReader = HistoryReader
