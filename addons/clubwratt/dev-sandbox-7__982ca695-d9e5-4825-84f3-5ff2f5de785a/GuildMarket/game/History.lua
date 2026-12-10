-- GuildHistory: the one adapter of the game's guild history, the trader's category only. It turns the game's event
-- into a signal and the game's values into plain numbers and text; it holds nothing.
--
--   GuildHistory.CHANGED    "guild history changed" (guildId, answered): the game's trader history of one of the
--                           player's guilds changed: a sale came, or a request's answer (answered true, whether or
--                           not it brought events: the update's RESPONSE_RECEIVED, guildhistory_shared.lua:153-157)
--   GuildHistory.Guilds(out) -> n      fills out[1..n] with the ids of the player's guilds, in the game's order
--   GuildHistory.Name(guildId)         the guild's name
--   GuildHistory.HasStore(guildId)     the guild has its guild store, the privilege a guild earns with enough
--                                      members (GUILD_PRIVILEGE_TRADING_HOUSE: "The Guild must have <<X:1>> members
--                                      to post to the Guild Store"); without it the guild has no trader history to
--                                      ask for, and LibHistoire sends no trader request for it
--                                      (GuildHistoryCacheCategory.lua:118-119)
--   GuildHistory.Me()                  the player's account name as the game gives it (with its "@": the history
--                                      names a seller or a buyer without)
--   GuildHistory.Count(guildId) -> n   how many sales the game holds; index 1 is the newest, ids fall as the
--                                      index rises
--   GuildHistory.Id(guildId, index)    the event id at an index
--   GuildHistory.Time(guildId, index)  the time of the event at an index (seconds since 1970)
--   GuildHistory.Event(guildId, index) -> eventId, time, seller, buyer, link, quantity, price, redacted
--                                      a sale's own values: the price is for the whole quantity; time in seconds
--                                      since 1970
--   GuildHistory.Ranges(guildId, out) -> n
--                                      the stretches of ids the game holds with no hole: out[2k - 1] the newest id
--                                      of the k-th, out[2k] its oldest, in the game's order
--   GuildHistory.RangeCount(guildId), GuildHistory.Span(guildId, k) -> newestTime, oldestTime, newestId, oldestId
--                                      how many stretches the game holds, and the k-th's ends
--   GuildHistory.Gapless(guildId) -> time, id or nil
--                                      the oldest sale of the stretch the game holds from the present down with no
--                                      sale missing: when it was and its id (the game screen's "oldest up to date
--                                      event", guildhistory_shared.lua:250-256); nil where it holds no stretch up to
--                                      date
--   GuildHistory.Ask(guildId, newestTime, oldestTime) -> request or nil
--                                      a request for the sales of that time window (newestTime nil: up to the
--                                      present, as the game's own request and LibHistoire's where nothing is held up
--                                      to date, guildhistory_data.lua:7-12, GuildHistoryServerRequest.lua:118-121),
--                                      nil where the game gave none. One is made a guild and kept: the game's own
--                                      screen keeps one request a guild and category for good and asks it again and
--                                      again (guildhistory_shared.lua:58-76), and destroys none (no call of
--                                      DestroyGuildHistoryRequest in its source)
--                                      TryCleanExistingGuildHistoryRequestParameters, which the game's screen calls as
--                                      it fetches its kept request (guildhistory_shared.lua:73-74), is not called: what
--                                      it does is in the engine (ESOUIDocumentation.txt:19762 gives its signature
--                                      alone), the screen calls it by guild and category with no times, which names
--                                      the screen's own request as much as ours, and LibHistoire never calls it; where
--                                      one request asked anew by ids misbehaves, the reader asks by time
--                                      (HistoryReader's ByTime)
--   GuildHistory.More(request, newestId, oldestId) -> GuildHistory.ASKED, READY or REFUSED
--                                      asks the game for more of the window, queued where a cooldown runs: with no
--                                      ids, the next of the window from its newest down (the game's first ask and
--                                      "show more", guildhistory_shared.lua:271-275, 281-286); with ids, the sales
--                                      between those two events, either end open where nil (the game's ask to fill
--                                      a gap on its one request, :276-280). ASKED: the ask is out (Waiting says
--                                      whether sent or queued); READY: what was asked is all held, nothing to wait
--                                      for; REFUSED: the game refused the request
--   GuildHistory.Waiting(request) -> GuildHistory.QUEUED, PENDING or nil
--                                      what the request's ask waits for, by its flags as the game's own screen
--                                      reads them (guildhistory_shared.lua:316, 336): QUEUED, not sent, in the
--                                      game's queue until a cooldown ends (an add-on's ask, the cooldown for add-ons,
--                                      which no call gives); PENDING, sent, its answer on the way; nil, no ask out
--   GuildHistory.Mine(request)         the request is one an add-on made that the game still holds (its flags
--                                      carry CREATED_FROM_ADDON): an id kept across a UI load names it still
--   GuildHistory.Complete(request)     the window is all held
--   GuildHistory.Said(request)         the flags the game holds on the request, in words, for the log
--   GuildHistory.Withdraw(request) -> true or false
--                                      lets the request go (DestroyGuildHistoryRequest), its ask taken back where
--                                      one is out, queued or sent; false where the game says it did not. For the
--                                      undo of the reader's request alone: as the guild is whole or set aside, as he
--                                      leaves the guild once its ask is over, when an ask has had its turn unanswered
--                                      (capture/HistoryReader: 10 minutes), and at the 85 MB halt; never at a loading
--                                      screen (the game's own screen destroys none of its requests)
--
-- Registered through Events alone: the game's EVENT_GUILD_HISTORY_CATEGORY_UPDATED, as the file loads.
local GM = GuildMarket
local Signal = GM.Signal
local Events = GM.Events

local GuildHistory = {}

GuildHistory.CHANGED, GuildHistory.REQUEST = "guild history changed", "history request"   -- REQUEST (made): a trail mark
GuildHistory.ASKED, GuildHistory.READY, GuildHistory.REFUSED = 1, 2, 3
GuildHistory.QUEUED, GuildHistory.PENDING = "queued", "pending"
Signal.Declare(GuildHistory.CHANGED) Signal.Declare(GuildHistory.REQUEST)

local QUEUE_IF_ON_COOLDOWN = true

-- Whether a mask of the game's flags holds one flag.
local function Has(flags, flag)
  return type(flags) == "number" and type(flag) == "number" and flag > 0 and math.floor(flags / flag) % 2 == 1
end

function GuildHistory.Guilds(out)
  local n = 0
  for index = 1, GetNumGuilds() do
    local id = GetGuildId(index)
    if id and id ~= 0 then
      n = n + 1
      out[n] = id
    end
  end
  return n
end

function GuildHistory.Name(guildId)
  return GetGuildName(guildId)
end

function GuildHistory.HasStore(guildId)
  return DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_TRADING_HOUSE) == true
end

function GuildHistory.Me()
  return GetDisplayName()
end

function GuildHistory.Count(guildId)
  return GetNumGuildHistoryEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) or 0
end

function GuildHistory.Id(guildId, index)
  return GetGuildHistoryEventId(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, index)
end

function GuildHistory.Time(guildId, index)
  return GetGuildHistoryEventTimestamp(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, index)
end

function GuildHistory.Event(guildId, index)
  local id, time, redacted, _, seller, buyer, link, quantity, price = GetGuildHistoryTraderEventInfo(guildId, index)
  return id, time, seller, buyer, link, quantity, price, redacted == true
end

function GuildHistory.Ranges(guildId, out)
  local category = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  local n = GetNumGuildHistoryEventRanges(guildId, category) or 0
  for k = 1, n do
    local _, _, newest, oldest = GetGuildHistoryEventRangeInfo(guildId, category, k)
    out[2 * k - 1], out[2 * k] = newest, oldest
  end
  return n
end

function GuildHistory.Ask(guildId, newestTime, oldestTime)
  local request = CreateGuildHistoryRequest(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, newestTime, oldestTime)
  if not request or request == 0 then
    return nil
  end
  Signal.Emit(GuildHistory.REQUEST, true)          -- (the trail's mark: a request made)
  return request
end

function GuildHistory.More(request, newestId, oldestId)
  local state = RequestMoreGuildHistoryEvents(request, QUEUE_IF_ON_COOLDOWN, newestId, oldestId)
  if state == GUILD_HISTORY_DATA_READY_STATE_INVALID_REQUEST then
    return GuildHistory.REFUSED
  end
  if state == GUILD_HISTORY_DATA_READY_STATE_READY then
    return GuildHistory.READY
  end
  return GuildHistory.ASKED
end

function GuildHistory.Waiting(request)
  local flags = GetGuildHistoryRequestFlags(request)
  if Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING)
      or Has(flags, GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON) then
    return GuildHistory.PENDING
  elseif Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED) or Has(flags, GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON) then
    return GuildHistory.QUEUED
  end
  return nil
end

function GuildHistory.RangeCount(guildId)
  return GetNumGuildHistoryEventRanges(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) or 0
end

function GuildHistory.Span(guildId, k)
  return GetGuildHistoryEventRangeInfo(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, k)
end

function GuildHistory.Gapless(guildId)
  local category = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  local index = GetOldestGuildHistoryEventIndexForUpToDateEventsWithoutGaps(guildId, category)
  if not index then
    return nil
  end
  return GetGuildHistoryEventTimestamp(guildId, category, index), GetGuildHistoryEventId(guildId, category, index)
end

function GuildHistory.Mine(request)
  return Has(GetGuildHistoryRequestFlags(request), GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON)
end

function GuildHistory.Complete(request)
  return IsGuildHistoryRequestComplete(request) == true
end

-- The flags the game sets on a request, by the documentation's names.
local FLAGS = {
  { "GUILD_HISTORY_REQUEST_FLAG_QUEUED", "queued" }, { "GUILD_HISTORY_REQUEST_FLAG_QUEUED_FROM_ADDON", "queued (add-on)" },
  { "GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING", "answer pending" },
  { "GUILD_HISTORY_REQUEST_FLAG_RESPONSE_PENDING_FROM_ADDON", "answer pending (add-on)" },
  { "GUILD_HISTORY_REQUEST_FLAG_COMPLETE", "complete" }, { "GUILD_HISTORY_REQUEST_FLAG_CREATED_FROM_ADDON", "made by an add-on" }, { "GUILD_HISTORY_REQUEST_FLAG_CHUNKS_DIRTY", "chunks dirty" },
}

function GuildHistory.Said(request)
  local flags = GetGuildHistoryRequestFlags(request)
  if type(flags) ~= "number" then
    return "no flags"
  end
  local said = nil
  for i = 1, #FLAGS do
    if Has(flags, rawget(_G, FLAGS[i][1])) then
      said = (said and said .. ", " or "") .. FLAGS[i][2]
    end
  end
  return said or "none of them"
end

function GuildHistory.Withdraw(request)
  Signal.Emit(GuildHistory.REQUEST, false) return DestroyGuildHistoryRequest(request) == true
end

Events.On(EVENT_GUILD_HISTORY_CATEGORY_UPDATED, "history", function(guildId, category, flags)
  if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
    Signal.Emit(GuildHistory.CHANGED, guildId, Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_RESPONSE_RECEIVED))
  end
end)

GM.GuildHistory = GuildHistory
