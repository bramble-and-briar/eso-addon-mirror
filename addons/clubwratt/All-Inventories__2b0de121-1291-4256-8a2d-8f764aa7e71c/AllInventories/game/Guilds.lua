-- Guilds: the guilds the account is in.
--
--   Guilds.Count(); Guilds.IdAt(i) -> guildId     GetNumGuilds, GetGuildId
--   Guilds.OnLeft(fn)                             fn(guildId), EVENT_GUILD_SELF_LEFT_GUILD
local AI = AllInventories
local Events = AI.Events

local Guilds = {}

function Guilds.Count()
  return GetNumGuilds()
end

function Guilds.IdAt(i)
  return GetGuildId(i)
end

local handler = nil

local function OnLeft(_, _, guildId)
  handler(guildId)
end

function Guilds.OnLeft(fn)
  handler = fn
  Events.On("guildleft", EVENT_GUILD_SELF_LEFT_GUILD, OnLeft)
end

AI.Guilds = Guilds
