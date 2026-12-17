-- GuildHistory: the game's own local store of a guild's trader sales, read only. Nothing here asks the game for
-- history (LibSalesHistory, where installed, does the asking: game/SalesHistory.lua); each call reads what the store
-- holds now, with the functions the game's own guild history screen reads it with (guildhistory_data.lua:271, :387,
-- :429). Index 1 is the newest sale; the index rises as the sales grow older.
--
--   GuildHistory.Me() -> name                the account's name as the game gives it (with its "@": the history
--                                            names a seller without it; guild-market src/capture/History.lua:89-94)
--   GuildHistory.Range(guildId, newestS, oldestS) -> newestIndex, oldestIndex | nil
--                                            the sales held from oldestS to newestS (seconds since 1970)
--   GuildHistory.Sale(guildId, index) -> eventId, time, seller, link, quantity, price, redacted
--                                            a sale's own values: the price is for the whole quantity
local AI = AllInventories

local GuildHistory = {}

function GuildHistory.Me()
  return GetDisplayName()
end

function GuildHistory.Range(guildId, newestS, oldestS)
  return GetGuildHistoryEventIndicesForTimeRange(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, newestS, oldestS)
end

function GuildHistory.Sale(guildId, index)
  local id, time, redacted, _, seller, _, link, quantity, price = GetGuildHistoryTraderEventInfo(guildId, index)
  return id, time, seller, link, quantity, price, redacted == true
end

AI.GuildHistory = GuildHistory
