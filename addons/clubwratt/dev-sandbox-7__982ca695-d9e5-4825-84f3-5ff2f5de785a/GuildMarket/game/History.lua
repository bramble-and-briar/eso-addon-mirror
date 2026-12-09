-- GuildHistory: the one adapter of the game's guild history, the trader's category only. It turns the game's event
-- into a signal and the game's values into plain numbers and text; it holds nothing.
--
--   GuildHistory.CHANGED    "guild history changed" (guildId): the game's trader history of one of the player's
--                           guilds changed: a sale came, an ask was answered, the player paged through it
--   GuildHistory.Guilds(out) -> n      fills out[1..n] with the ids of the player's guilds, in the game's order
--   GuildHistory.Name(guildId)         the guild's name
--   GuildHistory.Me()                  the player's account name, as the history names a seller or a buyer
--   GuildHistory.Count(guildId) -> n   how many sales the game holds; index 1 is the newest, ids fall as the
--                                      index rises
--   GuildHistory.Id(guildId, index)    the event id at an index
--   GuildHistory.Event(guildId, index) -> eventId, time, seller, buyer, link, quantity, price, redacted
--                                      a sale's own values: the price is for the whole quantity; time in seconds
--                                      since 1970
--   GuildHistory.Ranges(guildId, out) -> n
--                                      the stretches of ids the game holds with no hole: out[2k - 1] the newest id
--                                      of the k-th, out[2k] its oldest, in the game's order
--   GuildHistory.Ask(guildId, newestTime, oldestTime) -> request or nil
--                                      a request for the sales of that time window (nil where the game gave none)
--   GuildHistory.More(request) -> GuildHistory.SENT, READY or REFUSED
--                                      asks the game for more of the window, queued behind the game's cooldown.
--                                      SENT: an answer is on its way and comes as CHANGED; READY: nothing to wait
--                                      for; REFUSED: the game refused the request
--   GuildHistory.Complete(request)     the window is all held
--   GuildHistory.Drop(request)         lets the request go
--
-- Registered through Events alone: the game's EVENT_GUILD_HISTORY_CATEGORY_UPDATED, as the file loads.
local GM = GuildMarket
local Signal = GM.Signal
local Events = GM.Events

local GuildHistory = {}

GuildHistory.CHANGED = "guild history changed"
GuildHistory.SENT, GuildHistory.READY, GuildHistory.REFUSED = 1, 2, 3
Signal.Declare(GuildHistory.CHANGED)

local QUEUE_IF_ON_COOLDOWN = true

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

function GuildHistory.Me()
  return GetDisplayName()
end

function GuildHistory.Count(guildId)
  return GetNumGuildHistoryEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) or 0
end

function GuildHistory.Id(guildId, index)
  return GetGuildHistoryEventId(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, index)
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
  return request
end

function GuildHistory.More(request)
  local state = RequestMoreGuildHistoryEvents(request, QUEUE_IF_ON_COOLDOWN)
  if state == GUILD_HISTORY_DATA_READY_STATE_INVALID_REQUEST then
    return GuildHistory.REFUSED
  end
  if state == GUILD_HISTORY_DATA_READY_STATE_READY then
    return GuildHistory.READY
  end
  return GuildHistory.SENT
end

function GuildHistory.Complete(request)
  return IsGuildHistoryRequestComplete(request) == true
end

function GuildHistory.Drop(request)
  DestroyGuildHistoryRequest(request)
end

Events.On(EVENT_GUILD_HISTORY_CATEGORY_UPDATED, "history", function(guildId, category)
  if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
    Signal.Emit(GuildHistory.CHANGED, guildId)
  end
end)

GM.GuildHistory = GuildHistory
