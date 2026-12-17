-- Api: what a host calls, on the global LibSalesHistory, each with a colon. Every call answers in numbers, booleans
-- or the constants below; none makes a table or a string. The library holds no sale: a host reads sales with the
-- game's own functions (GetNumGuildHistoryEvents, GetGuildHistoryTraderEventInfo,
-- GetGuildHistoryEventIndicesForTimeRange, with GUILD_HISTORY_EVENT_CATEGORY_TRADER).
--
-- Installed, the library fills every guild the player is in by itself, with no host and no call: each guild to
-- LibSalesHistory.SPAN_DAYS (28) in one turn, newest sales first, guild after guild. A host reads; the one thing it
-- may ask of the library is a hold. What the library promises a host: GUARANTEES.md.
--
--   LibSalesHistory:WholeSince(guildId) -> time or nil
--       From that time (seconds since 1970) to now the game's store holds every sale of the guild, none missing; a
--       stretch the library asked for and the server answered empty counts as held, and 0 says every sale there is.
--       nil: the store is not known to reach the present, or the guild is not one of the player's.
--   LibSalesHistory:IsWhole(guildId, sinceS) -> boolean
--       WholeSince reaches sinceS: every sale of the guild from sinceS to now is in the game's store. A host that
--       needs a week asks IsWhole(guildId, GetTimeStamp() - 7 * 86400): true as soon as that week is in.
--   LibSalesHistory:GuildState(guildId) -> state, time, why
--       What the library does with the guild. WHOLE (the full span, SPAN_DAYS); FILLING; QUEUED (the fill has
--       something to ask of it, its newest sales alone included; it may be whole for fewer days already: IsWhole
--       says); RESTING (nothing is asked of it until `time`, 0: the next UI load) and why: SHORT (the game has no more
--       of it), SILENT (the game did not answer for it: it backs off), TRIED (its newest sales were asked for once
--       this UI load), LIBRARY (the library itself rests: State says until when and why); NONE (not the player's
--       guild, or it has no guild store).
--   LibSalesHistory:Progress() -> daysHeld, daysAll, guildsDone, guilds
--       One continuous measure of the work, for a bar that does not begin again at each guild: each guild of
--       his with a guild store counts SPAN_DAYS; a guild WHOLE or RESTING counts them all, one QUEUED or FILLING the
--       days it is whole for. daysHeld / daysAll is the fraction; guildsDone of guilds (WHOLE or RESTING) the words.
--   LibSalesHistory:LastFill() -> why, turns, sales, seconds, endedAt
--       The last fill of this UI load (why nil before one ends): why it ended, one of END_FILLED (every guild done),
--       END_LOADING, END_COMBAT, END_HOST, END_SPENT (the day's asks), END_LEFT (he left the guild under way),
--       END_REFUSED (the game counted its ask an add-on's: it backs off), END_NOT_RUN (the game's frame did not run
--       it), END_MEMORY, END_FAILED (a step threw); END_FILLED says every guild's turn was taken, and GuildState says
--       how each stands (a guild the game did not answer for rests SILENT); the guilds' turns it closed, the sales the game's store gained,
--       the seconds it ran and when it ended (seconds since 1970).
--   LibSalesHistory:Asks() -> today, most
--       The asks the library has had the game make today (calendar day), and the most it makes in a day (360).
--   LibSalesHistory:State() -> state, detail, why
--       IDLE; FILLING, the guild under way; PAUSED, why: LOADING, COMBAT, HOST (with the name of a host that holds it,
--       the one that has held longest), MEMORY, OTHER (a Guild Market that carries this fill itself), ASKING (another
--       add-on's own ask of the game for history is out: the library waits for it, 10 minutes at the most); RESTING,
--       the time it asks again (0: not before the next UI load) and why, the END_* that set it: END_REFUSED (the game
--       counted its ask an add-on's: it backs off 5 minutes doubling to a day; a back-off saved by an earlier UI load
--       reads END_REFUSED whichever end set it), END_SPENT (the day's asks: the next day), END_NOT_RUN, END_FAILED
--       (a step threw, a host's reading call's included), END_MEMORY (each 0: none again this UI load); UNAVAILABLE,
--       in words what this version of the game lacks: none is begun until the game changes. A host tells that the
--       library cannot fill from RESTING with END_REFUSED, END_NOT_RUN or END_FAILED, or UNAVAILABLE; what WholeSince
--       says stays true throughout, and STATE_CHANGED is told as any of these moves.
--   The reading calls never throw on a call made right: a throw inside one is written to the log and holds the
--   library as END_FAILED, and the call answers as for nothing known (WholeSince nil, IsWhole false, GuildState
--   RESTING 0 LIBRARY, Progress 0 0 0 0, LastFill nil, Asks 0 360, State RESTING 0 END_FAILED). A copy whose files
--   loaded only in part may lack a method: a host tests `type(LibSalesHistory.State) == "function"` before it calls.
--   LibSalesHistory:RegisterCallback(name, fn), LibSalesHistory:UnregisterCallback(name, fn)
--       GUILD_CHANGED: fn(guildId) as a guild's WholeSince or state may have moved (each answer moves it, so a
--       progress bar follows it; a guild he joins or leaves is told too). STATE_CHANGED: fn() as the library's state
--       moved. Polling reads the same values. Each is told once the library's own step is over, never in the middle
--       of one. A callback that throws is skipped and written to the log; it stops nothing.
--   LibSalesHistory:Hold(hostName, on)
--       A host holds the library off while it does heavy work of its own, and lets it go again. While any host holds,
--       nothing is asked; holds keep it off 15 minutes in all at the most, then count for nothing until it has run
--       free 5 minutes (so no host keeps the others waiting for ever). Not saved: every hold is let go by a UI load.
--   LibSalesHistory.SPAN_DAYS     28: the full span, in days: what every guild is filled to
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Log = I.Log
local Guard = I.Guard
local Know = I.Know
local Fill = I.Fill

L.SPAN_DAYS = Fill.SPAN_DAYS
L.IDLE, L.FILLING, L.PAUSED, L.RESTING, L.UNAVAILABLE = Fill.IDLE, Fill.FILLING, Fill.PAUSED, Fill.RESTING, Fill.UNAVAILABLE
L.WHOLE, L.QUEUED, L.NONE = Fill.WHOLE, Fill.QUEUED, Fill.NONE
L.LOADING, L.COMBAT, L.HOST, L.MEMORY, L.OTHER, L.ASKING = Fill.LOADING, Fill.COMBAT, Fill.HOST, Fill.MEMORY,
  Fill.OTHER, Fill.ASKING
L.SHORT, L.SILENT, L.TRIED, L.LIBRARY = Fill.SHORT, Fill.SILENT, Fill.TRIED, Fill.LIBRARY
L.END_FILLED, L.END_LOADING, L.END_SPENT, L.END_COMBAT = Fill.END_FILLED, Fill.END_LOADING, Fill.END_SPENT,
  Fill.END_COMBAT
L.END_HOST, L.END_LEFT, L.END_REFUSED, L.END_NOT_RUN = Fill.END_HOST, Fill.END_LEFT, Fill.END_REFUSED, Fill.END_NOT_RUN
L.END_MEMORY, L.END_FAILED = Fill.END_MEMORY, Fill.END_FAILED
L.GUILD_CHANGED, L.STATE_CHANGED = "guild changed", "state changed"

local holds = {}              -- the names of the hosts holding the library off, the earliest first
local listeners = { [L.GUILD_CHANGED] = {}, [L.STATE_CHANGED] = {} }
local firing = 0
local toldState, toldDetail, toldHolder = nil, nil, nil
local complained, complaints = {}, 0     -- by the text of a callback's throw: written once
local COMPLAINTS_MOST = 20    -- kinds of throw written; later kinds are skipped, so texts that differ cannot pile up

-- A call made with a dot hands its first argument over as `self`: said at once, where the host wrote it.
local function Colon(self, call)
  if self ~= L then
    error("LibSalesHistory:" .. call .. " is called with a colon", 3)
  end
end

local function Host(hostName, call)
  if type(hostName) ~= "string" or hostName == "" then
    error("LibSalesHistory:" .. call .. " takes the host add-on's name first", 3)
  end
end

-- A reading call that threw answers as for nothing known (the header); Guard writes it and holds the library.
function L:WholeSince(guildId)
  Colon(self, "WholeSince")
  local ran, since = Guard.Call("a host's WholeSince", Know.WholeSince, guildId)
  if not ran then
    Fill.Failed()
    return nil
  end
  return since
end

function L:IsWhole(guildId, sinceS)
  Colon(self, "IsWhole")
  if type(sinceS) ~= "number" then
    error("LibSalesHistory:IsWhole takes a guild id and a time in seconds", 2)
  end
  local ran, since = Guard.Call("a host's IsWhole", Know.WholeSince, guildId)
  if not ran then
    Fill.Failed()
    return false
  end
  return since ~= nil and since <= sinceS
end

local function GuildStateOr(ran, ...)
  if ran then
    return ...
  end
  Fill.Failed()
  return Fill.RESTING, 0, Fill.LIBRARY
end

function L:GuildState(guildId)
  Colon(self, "GuildState")
  return GuildStateOr(Guard.Call("a host's GuildState", Fill.GuildState, guildId))
end

local function ProgressOr(ran, ...)
  if ran then
    return ...
  end
  Fill.Failed()
  return 0, 0, 0, 0
end

function L:Progress()
  Colon(self, "Progress")
  return ProgressOr(Guard.Call("a host's Progress", Fill.Progress))
end

local function LastFillOr(ran, ...)
  if ran then
    return ...
  end
  Fill.Failed()
end

function L:LastFill()
  Colon(self, "LastFill")
  return LastFillOr(Guard.Call("a host's LastFill", Fill.LastFill))
end

local function AsksOr(ran, ...)
  if ran then
    return ...
  end
  Fill.Failed()
  return 0, Fill.ASKS_DAY
end

function L:Asks()
  Colon(self, "Asks")
  return AsksOr(Guard.Call("a host's Asks", Fill.Asks))
end

local function StateOr(ran, ...)
  if ran then
    return ...
  end
  Fill.Failed()
  return Fill.RESTING, 0, Fill.END_FAILED
end

function L:State()
  Colon(self, "State")
  return StateOr(Guard.Call("a host's State", Fill.State))
end

function L:Hold(hostName, on)
  Colon(self, "Hold")
  Host(hostName, "Hold")
  local at = nil
  for i = 1, #holds do
    if holds[i] == hostName then
      at = i
    end
  end
  if on and not at then
    holds[#holds + 1] = hostName
  elseif not on and at then
    table.remove(holds, at)
  end
  Fill.Hold(holds[1] ~= nil, holds[1])
end

function L:RegisterCallback(name, fn)
  Colon(self, "RegisterCallback")
  local list = listeners[name]
  if not list or type(fn) ~= "function" then
    error("LibSalesHistory:RegisterCallback takes LibSalesHistory.GUILD_CHANGED or STATE_CHANGED and a function", 2)
  end
  for i = 1, #list do
    if list[i] == fn then
      return
    end
  end
  list[#list + 1] = fn
end

function L:UnregisterCallback(name, fn)
  Colon(self, "UnregisterCallback")
  local list = listeners[name]
  if not list then
    return
  end
  for i = #list, 1, -1 do
    if list[i] == fn then
      if firing > 0 then
        list[i] = false          -- (taken out once the calls under way are over: Fire)
      else
        table.remove(list, i)
      end
    end
  end
end

-- Every listener of a name is called, each apart: one that throws is written once and the rest still hear.
local function Fire(name, guildId)
  local list = listeners[name]
  local n = #list
  if n == 0 then
    return
  end
  firing = firing + 1
  for i = 1, n do
    local fn = list[i]
    if fn then
      local ran, err = pcall(fn, guildId)
      if not ran then
        local text = tostring(err)
        if not complained[text] and complaints < COMPLAINTS_MOST then
          complained[text], complaints = true, complaints + 1
          Log.Add("error: a host's callback of \"%s\" threw: %s", name, text)
        end
      end
    end
  end
  firing = firing - 1
  if firing == 0 then
    for i = #list, 1, -1 do
      if list[i] == false then
        table.remove(list, i)
      end
    end
  end
end

Fill.Told(function(guildId)
  Fire(L.GUILD_CHANGED, guildId)
end, function()
  local state, detail, holder = Fill.State()
  if state ~= toldState or detail ~= toldDetail or holder ~= toldHolder then
    toldState, toldDetail, toldHolder = state, detail, holder
    Fire(L.STATE_CHANGED)
  end
end)

I.Api = L
