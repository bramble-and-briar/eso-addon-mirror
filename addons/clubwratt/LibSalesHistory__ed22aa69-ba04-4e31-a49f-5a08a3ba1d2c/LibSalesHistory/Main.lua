-- Main: the start. As the add-on's own saved data is loaded: the log decided, the saved data opened, the game's
-- events heard (history, arrival, leaving, combat, his guilds joined and left) and the fill's tick begun. Each entry from the game runs through Guard.
local L = LibSalesHistory
local I = L.internal
if I.loaded then
  return
end
local Game = I.Game
local Log = I.Log
local Guard = I.Guard
local Record = I.Record
local Fill = I.Fill

local NAME = L.name

local OnHistory = Guard.Wrap("the game's history event", function(_, guildId, category, flags)
  if category == GUILD_HISTORY_EVENT_CATEGORY_TRADER then
    Fill.Heard(guildId, Game.Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_RESPONSE_RECEIVED),
      Game.Has(flags, GUILD_HISTORY_CATEGORY_UPDATE_FLAG_REFRESHED))
  end
end)

local OnArrived = Guard.Wrap("the arrival", Fill.Arrived)
local OnGoes = Guard.Wrap("the UI goes", Fill.Goes)
local OnCombat = Guard.Wrap("combat", function(_, inCombat)
  Fill.Combat(inCombat)
end)
local OnTick = Guard.Wrap("the fill's tick", Fill.Tick)
-- His guilds: the game's events of his joining and leaving a guild, and of its guild data loading (the list at a
-- login). Their arguments are not read (the documentation gives guildServerId, characterName, guildId,
-- ESOUIDocumentation.txt:27978-27979, where the game's own handlers read guildId first, alerthandlers.lua:313, 533):
-- each has the library read his list again, which the tick also does (Fill.Guilds).
local OnJoined = Guard.Wrap("a guild joined", function()
  Fill.Guilds(false)
end)
local OnLeft = Guard.Wrap("a guild left", function()
  Fill.Guilds(true)
end)

local OnLoaded = Guard.Wrap("the add-on's load", function(_, name)
  if name ~= NAME then
    return
  end
  EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
  Log.Decide()
  Record.Open()
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_HISTORY_CATEGORY_UPDATED, OnHistory)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnArrived)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, OnGoes)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombat)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_SELF_JOINED_GUILD, OnJoined)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_SELF_LEFT_GUILD, OnLeft)
  EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_DATA_LOADED, OnJoined)
  EVENT_MANAGER:RegisterForUpdate(NAME, Fill.POLL_MS, OnTick)
end)

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)

I.loaded = true
