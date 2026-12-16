-- Where: where an item is, in words for the screen and in counts for the row on every item tooltip. Both read the
-- same places of the same item through the interface, so they cannot disagree.
--
--   Where.Name(place) -> text       the place as a player names it: Bank, a character (with "worn" for worn gear),
--                                    a storage chest, the Furnishing Vault, a house, a guild's trader
--   Where.Lines(item) -> text       one line a place, `name  xN`: the bank first, then the character played, then
--                                    the most copies; places of one name are summed (the bank's two bags)
--   Where.Row(link, into) -> n      the tooltip row: into[2k-1], into[2k] = icon (an entry of ROW), count for each group of places
--                                    the game's own row does not show; n == 0 for an item held in none of them.
--                                    An item not held costs one lookup, makes nothing and asks the game nothing
local AI = AllInventories
local Names, Tips = AI.Names, AI.Tips

local Where = {}

local KIND = AI.KIND

-- The row's groups, in the order drawn. Storage and the vault are drawn only where the game's own row shows none
-- (outside an owned house the game counts 0 there).
-- The first two icons are the game's own tooltip art, drawn as the game draws it. The other three are white art
-- made for menus, with a wide empty margin: `tint` gives them the colour of the game's tooltip icons, and `size`
-- the box in which what is drawn stands about as tall as the game's bag and bank icons do in their 24 (the art,
-- measured: the game's two fill 88 to 100% of their height; these fill 66%, 91% and 78% of theirs).
local ROW = {
  { icon = "EsoUI/Art/Tooltips/icon_house_bank.dds", kind = KIND.STORAGE },
  { icon = "EsoUI/Art/Tooltips/icon_furniture_vault.dds", kind = KIND.VAULT },
  { icon = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_social.dds", kind = KIND.CHARACTER, tint = true, size = 32 },
  { icon = "EsoUI/Art/Icons/mapKey/mapKey_housing.dds", kind = KIND.HOUSE, tint = true },
  { icon = "EsoUI/Art/Guild/Gamepad/gp_ownership_icon_guildTrader.dds", kind = KIND.LISTED, tint = true, size = 28 },
}

function Where.Name(place)
  local kind, owner, worn = AI.PlaceInfo(place)
  if kind == KIND.BANK then
    return "Bank"
  elseif kind == KIND.BAG or kind == KIND.WORN or kind == KIND.CHARACTER then
    local name = Names.Character(owner) or "Another character"
    return worn and (name .. " (worn)") or name
  elseif kind == KIND.STORAGE or kind == KIND.VAULT then
    return Names.Storage(owner)
  elseif kind == KIND.HOUSE then
    return Names.House(owner)
  end
  return Names.Guild(owner) .. " (listed)"
end

-- A place's rank in the lines: the bank, then the character played, then the rest.
local function Rank(kind)
  return kind == KIND.BANK and 1 or (kind == KIND.BAG or kind == KIND.WORN) and 2 or 3
end

local names, counts, ranks, lines = {}, {}, {}, {}

local function Add(n, name, count, rank)
  for i = 1, n do
    if names[i] == name then
      counts[i] = counts[i] + count
      return n
    end
  end
  n = n + 1
  names[n], counts[n], ranks[n] = name, count, rank
  return n
end

local function Before(i, j)
  if ranks[i] ~= ranks[j] then
    return ranks[i] < ranks[j]
  elseif counts[i] ~= counts[j] then
    return counts[i] > counts[j]
  end
  return names[i] < names[j]
end

function Where.Lines(item)
  local n = 0
  for place, count in AI.Places(item) do
    n = Add(n, Where.Name(place), count, Rank((AI.PlaceInfo(place))))
  end
  -- An item is in a handful of places: an insertion sort of the three arrays in place.
  for i = 2, n do
    local j = i
    while j > 1 and Before(j, j - 1) do
      names[j], names[j - 1] = names[j - 1], names[j]
      counts[j], counts[j - 1] = counts[j - 1], counts[j]
      ranks[j], ranks[j - 1] = ranks[j - 1], ranks[j]
      j = j - 1
    end
  end
  for i = 1, n do
    lines[i] = names[i] .. "  x" .. counts[i]
  end
  return table.concat(lines, "\n", 1, n)
end

local sums = {}

function Where.Row(link, into)
  local item = AI.Find(link)
  if not item then
    return 0
  end
  for i = 1, #ROW do
    sums[i] = 0
  end
  local any = false
  for place, count in AI.Places(item) do
    local kind = AI.PlaceInfo(place)
    for i = 1, #ROW do
      if ROW[i].kind == kind then
        sums[i], any = sums[i] + count, true
      end
    end
  end
  if not any then
    return 0
  end
  if sums[1] > 0 or sums[2] > 0 then
    local storage, vault = Tips.Stacks(link)
    sums[1], sums[2] = storage == 0 and sums[1] or 0, vault == 0 and sums[2] or 0
  end
  local n = 0
  for i = 1, #ROW do
    if sums[i] > 0 then
      n = n + 1
      into[2 * n - 1], into[2 * n] = ROW[i], sums[i]
    end
  end
  return n
end

AI.Where = Where
