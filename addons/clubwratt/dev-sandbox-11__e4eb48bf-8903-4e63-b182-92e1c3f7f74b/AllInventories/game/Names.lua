-- Names: the game's names for the places items are held in. Asked when shown.
--
--   Names.Character(id) -> name | nil   a character's name by its id (GetCharacterInfo's list, read once a UI load)
--   Names.Characters(into) -> n         into[1..n] = the account's character ids, in the game's order
--   Names.House(houseId) -> name        the house's own name (GetCollectibleIdForHouse, GetCollectibleName)
--   Names.Storage(bagId) -> name        a storage chest's nickname, else its name; the Furnishing Vault's
--                                       (GetCollectibleForBag, GetCollectibleNickname, GetCollectibleName)
--   Names.Guild(guildId) -> name        GetGuildName
local AI = AllInventories

local Names = {}

local characters = nil  -- id -> name

local function Characters()
  if not characters then
    characters = {}
    for i = 1, GetNumCharacters() do
      local name, _, _, _, _, _, id = GetCharacterInfo(i)
      characters[id] = zo_strformat(SI_UNIT_NAME, name)
      characters[i] = id
    end
  end
  return characters
end

function Names.Character(id)
  return Characters()[id]
end

function Names.Characters(into)
  local list = Characters()
  for i = 1, #list do
    into[i] = list[i]
  end
  return #list
end

local function Collectible(id)
  if id ~= 0 then
    local nickname = GetCollectibleNickname(id)
    if nickname ~= "" then
      return zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, nickname)
    end
    return zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
  end
  return ""
end

function Names.House(houseId)
  return zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(GetCollectibleIdForHouse(houseId)))
end

function Names.Storage(bagId)
  return Collectible(GetCollectibleForBag(bagId))
end

function Names.Guild(guildId)
  return GetGuildName(guildId)
end

AI.Names = Names
