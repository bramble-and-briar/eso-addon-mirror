-- GuildHistory: the one adapter of the game's guild history, the trader's category only. It turns the game's event
-- into a signal and the game's values into plain numbers and text; it holds nothing. It reads what the game holds and
-- hears what the game tells by itself; it asks the game for nothing.
--
--   GuildHistory.CHANGED    "guild history changed" (guildId, answered, fresh, reset): the game's trader history of
--                           one of the player's guilds changed: a sale came, or a request's answer (answered true,
--                           whether or not it brought events: the update's RESPONSE_RECEIVED,
--                           guildhistory_shared.lua:153-157); fresh, the update brought events the client lacked
--                           (NEW_INFO: a pushed sale, or an answer's new events; an answer without it "had no new
--                           events", :153); reset, the game let go of what it held of the guild and reads it anew
--                           (REFRESHED: "a change on the level of permissions happened", :144-149)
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
--   GuildHistory.UpToDate(guildId)     the game says it holds the guild's sales up to date
--                                      (DoesGuildHistoryEventCategoryHaveUpToDateEvents: its own screen asks it each
--                                      time before it asks for more, guildhistory_shared.lua:270)
--   GuildHistory.Gapless(guildId) -> time, id or nil
--                                      the oldest sale of the stretch the game holds from the present down with no
--                                      sale missing: when it was and its id (the game screen's "oldest up to date
--                                      event", guildhistory_shared.lua:250-256); nil where it holds no stretch up to
--                                      date
-- Registered through Events alone: the game's EVENT_GUILD_HISTORY_CATEGORY_UPDATED, as the file loads.
local GM = GuildMarket
local Signal = GM.Signal
local Events = GM.Events

local GuildHistory = {}

GuildHistory.CHANGED = "guild history changed"
Signal.Declare(GuildHistory.CHANGED)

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

function GuildHistory.RangeCount(guildId)
  return GetNumGuildHistoryEventRanges(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) or 0
end

function GuildHistory.Span(guildId, k)
  return GetGuildHistoryEventRangeInfo(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, k)
end

function GuildHistory.UpToDate(guildId)
  return DoesGuildHistoryEventCategoryHaveUpToDateEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) == true
end

function GuildHistory.Gapless(guildId)
  local category = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  local index = GetOldestGuildHistoryEventIndexForUpToDateEventsWithoutGaps(guildId, category)
  if not index then
    return nil
  end
  return GetGuildHistoryEventTimestamp(guildId, category, index), GetGuildHistoryEventId(guildId, category, index)
end

Events.On(EVENT_GUILD_HISTORY_CATEGORY_UPDATED, "history", function(guildId, category, flags)
  if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
    Signal.Emit(GuildHistory.CHANGED, guildId, Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_RESPONSE_RECEIVED),
      Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_NEW_INFO), Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_REFRESHED))
  end
end)

GM.GuildHistory = GuildHistory
