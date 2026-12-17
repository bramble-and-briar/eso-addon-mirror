-- Kinds: what a reader sums or filters places by (design section 7), and each place's stable key (section 5).
-- A character's bag and worn gear are kind bag and worn while that character is played and kind character
-- otherwise; the Craft Bag is a kind answered live and holds no place.
--
--   Kinds.BAG, WORN, BANK, STORAGE, VAULT, CHARACTER, HOUSE, LISTED, CRAFT_BAG    the kinds, as numbers
--   Kinds.NAME[kind] -> its name
--   Kinds.Key(kind, owner) -> the place's key: `c:<characterId>:bag`, `c:<characterId>:worn`, `bank:<bagId>`,
--                             `store:<bagId>`, `vault:<bagId>`, `house:<houseId>`, `guild:<guildId>`
--   Kinds.Seen(kind, owner, characterId) -> the kind a reader sees, given the character played
local AI = AllInventories

local Kinds = {}

Kinds.BAG, Kinds.WORN, Kinds.BANK, Kinds.STORAGE, Kinds.VAULT, Kinds.CHARACTER, Kinds.HOUSE, Kinds.LISTED,
  Kinds.CRAFT_BAG = 1, 2, 3, 4, 5, 6, 7, 8, 9

Kinds.NAME = { "bag", "worn", "bank", "storage", "vault", "character", "house", "listed", "craftbag" }

local PREFIX = { "c:", "c:", "bank:", "store:", "vault:", nil, "house:", "guild:" }
local SUFFIX = { ":bag", ":worn" }

function Kinds.Key(kind, owner)
  return PREFIX[kind] .. owner .. (SUFFIX[kind] or "")
end

function Kinds.Seen(kind, owner, characterId)
  if (kind == Kinds.BAG or kind == Kinds.WORN) and owner ~= characterId then
    return Kinds.CHARACTER
  end
  return kind
end

AI.Kinds = Kinds
