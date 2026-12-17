-- Game: the one adapter of the game. It turns the game's values into plain numbers and text and holds nothing. It
-- reads what the game holds of a guild's sales (the trader's category) and asks the game for nothing; the asking is
-- Lane's and Reach's.
--
--   Game.Has(flags, flag)          whether a mask of the game's flags holds one flag
--   Game.Guilds(out) -> n          fills out[1..n] with the ids of the player's guilds, in the game's order
--   Game.Mine(guildId)             the guild is one of the player's
--   Game.Name(guildId)             the guild's name
--   Game.HasStore(guildId)         the guild has its guild store (GUILD_PRIVILEGE_TRADING_HOUSE): without it the
--                                  guild has no trader history to ask for
--   Game.Count(guildId) -> n       how many sales the game holds; index 1 is the newest, ids fall as the index rises
--   Game.Id(guildId, index)        the event id at an index
--   Game.Time(guildId, index)      the time of the event at an index (seconds since 1970)
--   Game.UpToDate(guildId)         the game says it holds the guild's sales up to date
--                                  (DoesGuildHistoryEventCategoryHaveUpToDateEvents: its own screen asks it before
--                                  each of its requests, guildhistory_shared.lua:270)
--   Game.Gapless(guildId) -> time, id or nil
--                                  the oldest sale of the stretch the game holds from the present down with no sale
--                                  missing: when it was and its id; nil where it holds no stretch up to date
--   Game.Seconds()                 the calendar clock, seconds since 1970: for when a thing happened
--   Game.Ms()                      the game's clock in milliseconds: for deadlines and what a thing took
--   Game.RunStart()                the calendar time (seconds) this run of the game began: the same at every UI load
--                                  of one run, later after the game is closed and started again
--   Game.Pool() -> MB or nil       the memory pool every add-on shares
--   Game.InCombat()                the player is in combat
--   Game.World()                   the megaserver's name: guild ids are a megaserver's own
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end

local Game = {}

local floor = math.floor

function Game.Has(flags, flag)
  return type(flags) == "number" and type(flag) == "number" and flag > 0 and floor(flags / flag) % 2 == 1
end

function Game.Guilds(out)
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

function Game.Mine(guildId)
  for index = 1, GetNumGuilds() do
    if GetGuildId(index) == guildId then
      return true
    end
  end
  return false
end

function Game.Name(guildId)
  return GetGuildName(guildId)
end

function Game.HasStore(guildId)
  return DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_TRADING_HOUSE) == true
end

function Game.Count(guildId)
  return GetNumGuildHistoryEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) or 0
end

function Game.Id(guildId, index)
  return GetGuildHistoryEventId(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, index)
end

function Game.Time(guildId, index)
  return GetGuildHistoryEventTimestamp(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER, index)
end

function Game.UpToDate(guildId)
  return DoesGuildHistoryEventCategoryHaveUpToDateEvents(guildId, GUILD_HISTORY_EVENT_CATEGORY_TRADER) == true
end

function Game.Gapless(guildId)
  local category = GUILD_HISTORY_EVENT_CATEGORY_TRADER
  local index = GetOldestGuildHistoryEventIndexForUpToDateEventsWithoutGaps(guildId, category)
  if not index then
    return nil
  end
  return GetGuildHistoryEventTimestamp(guildId, category, index), GetGuildHistoryEventId(guildId, category, index)
end

function Game.Seconds()
  return GetTimeStamp()
end

function Game.Ms()
  return GetGameTimeMilliseconds()
end

-- The calendar time this run of the game began: the game's clock counts from the game's start and goes on across UI
-- loads (LibConsoleLogger's "UI loaded" lines: game clock 88.2 s at a start of the game, 2055 s and 2567 s at later
-- UI loads of the same run, console.log:102,357, 103,031, 103,314).
function Game.RunStart()
  return math.floor(GetTimeStamp() - GetGameTimeMilliseconds() / 1000)
end

function Game.Pool()
  local read = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")
  if type(read) ~= "function" then
    return nil
  end
  local pool = read()
  return type(pool) == "number" and pool or nil
end

function Game.InCombat()
  return IsUnitInCombat("player") == true
end

function Game.World()
  return GetWorldName()
end

I.Game = Game
