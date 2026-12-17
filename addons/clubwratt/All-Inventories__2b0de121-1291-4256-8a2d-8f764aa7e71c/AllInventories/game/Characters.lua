-- Characters: the account's characters, the one played, its megaserver, and its arrivals in and departures from
-- the world (each load screen: a zone change, a UI reload, a logout).
--
--   Characters.Current() -> id         GetCurrentCharacterId (a string)
--   Characters.World() -> name         GetWorldName: the megaserver, the saved root's key
--   Characters.Count(); Characters.IdAt(i) -> id   GetNumCharacters; GetCharacterInfo's seventh return
--   Characters.OnArrived(fn, label)    EVENT_PLAYER_ACTIVATED; one handler a label ("arrived" unless named)
--   Characters.OnLeaving(fn)           EVENT_PLAYER_DEACTIVATED: the game writes the saved data after it
local AI = AllInventories
local Events = AI.Events

local Characters = {}

function Characters.Current()
  return GetCurrentCharacterId()
end

function Characters.World()
  return GetWorldName()
end

function Characters.Count()
  return GetNumCharacters()
end

function Characters.IdAt(i)
  return (select(7, GetCharacterInfo(i)))
end

function Characters.OnArrived(fn, label)
  Events.On(label or "arrived", EVENT_PLAYER_ACTIVATED, fn)
end

function Characters.OnLeaving(fn)
  Events.On("leaving", EVENT_PLAYER_DEACTIVATED, fn)
end

AI.Characters = Characters
