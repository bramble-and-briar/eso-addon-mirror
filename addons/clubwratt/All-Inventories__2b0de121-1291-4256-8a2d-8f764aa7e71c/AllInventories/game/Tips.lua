-- Tips: the game's gamepad tooltips beside the tab's list, and the counts All Inventories adds to every item tooltip.
--
-- The counts. Every item tooltip draws its counts in ZO_Tooltip:AddTopLinesToTopSection (itemtooltips.lua:168-228):
-- one row of the top section, holding bag, bank, Craft Bag and, inside an owned house, storage and the vault, from
-- the game's own live count. A SecurePostHook on that method adds the places the game does not count to that same
-- row, after the game's own, so the tooltip keeps its one row of counts; the game's method and what it drew are
-- untouched. The row is found as the one subsection the game has acquired of the top section by then
-- (itemtooltips.lua:142 calls the method before any other subsection is acquired), told by its style.
-- By then the game has placed the row in the top section at the height it had. Lines added after may run past
-- the row's width and open a second line of it (zo_tooltip.lua:715-732), or give an empty row its first line, so
-- the row's growth is handed on to the top section as the game's own AddControl would have counted it: its
-- primary dimension by AddToPrimaryDimension, and its cursor, the one field of the game's written here. Where no
-- such row is found the counts go in a row of their own under it.
-- A gamepad tooltip copies the class's methods at its first use (zo_tooltip.lua:1199-1205), so the hook, placed at
-- the add-on's load, reaches every tooltip first used after it; one used before keeps the game's method and gets
-- no counts (a line at the load names any such).
--
--   Tips.Item(link, count)       the left tooltip: the item as the game lays it out from a link, with a count
--   Tips.Text(title, a, b)       the right tooltip: a title and one or two blocks of text
--   Tips.NoItem(); Tips.NoText() the left, the right tooltip emptied
--   Tips.Row(counts)             the counts on: counts(link, into) -> n fills into[2k-1], into[2k] = an icon
--                                and a number for k = 1..n; nothing is drawn for n == 0. An icon is
--                                { icon = path, size = its box in pixels (the game's 24 unless given), tint = true
--                                for white art that is to take the colour of the game's own tooltip icons }
--   Tips.Stacks(link) -> storage, vault   the game's own count of the item in storage and in the vault
--                                (GetItemLinkStacks), so the row leaves out what the game's row shows
local AI = AllInventories
local Events = AI.Events

local Tips = {}

function Tips.Item(link, count)
  local NOT_EQUIPPED, NO_CREATOR, AS_IT_IS, NO_PREVIEW = false, nil, false, nil
  GAMEPAD_TOOLTIPS:LayoutItemWithStackCount(GAMEPAD_LEFT_TOOLTIP, link, NOT_EQUIPPED, NO_CREATOR, AS_IT_IS, NO_PREVIEW,
    count, EQUIP_SLOT_NONE)
end

function Tips.Text(title, a, b)
  if b then
    GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, title, a, b)
  else
    GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, title, a)
  end
end

function Tips.NoItem()
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
end

function Tips.NoText()
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
end

function Tips.Stacks(link)
  local _, _, _, storage, vault = GetItemLinkStacks(link)
  return storage, vault
end

-- The game draws its counts' icons in a box of 24 (itemtooltips.lua:164). Its tooltip art is drawn in one
-- gold-beige whose lightest is 200, 196-208, 160 (icon_bag, icon_bank, icon_house_bank and icon_furniture_vault,
-- read from the art): the game's own normal text colour, C5C29E. White art takes it by the text's own colour code.
local ICON_PX, ICON_COLOUR = 24, "C5C29E"

local function Count(icon, count)
  local px = icon.size or ICON_PX
  if icon.tint then
    return string.format("|c%s%s|r %s", ICON_COLOUR, zo_iconFormatInheritColor(icon.icon, px, px), tostring(count))
  end
  return zo_iconTextFormat(icon.icon, px, px, count)
end

local counts, pairsOut = nil, {}
local asked, drawn = false, false  -- the first tooltip asked and the first drawn into are written once a UI load

-- The game's row of counts in a top section: its one subsection in the counts' style.
local function GameRow(tooltip, topSection)
  local style = tooltip:GetStyle("topSubsectionItemDetails")
  for _, section in pairs(topSection.sectionPool:GetActiveObjects()) do
    if section:GetStyles()[1] == style then
      return section
    end
  end
end

-- The texts are composed before anything of the tooltip is touched, so an error leaves it as the game drew it.
local function OnTopLines(tooltip, topSection, link)
  if not asked then
    asked = true
    AI.Log("tooltip counts: the first item tooltip of this UI load is asked about")
  end
  local n = counts(link, pairsOut)
  if n == 0 then
    return
  end
  local first = not drawn
  if first then
    drawn = true
    AI.Log("tooltip counts: the first with counts to add (%d) is being drawn", n)
  end
  for k = 1, n do
    pairsOut[2 * k - 1] = Count(pairsOut[2 * k - 1], pairsOut[2 * k])
  end
  local row = GameRow(tooltip, topSection)
  if not row then
    row = topSection:AcquireSection(tooltip:GetStyle("topSubsectionItemDetails"))
    for k = 1, n do
      row:AddLine(pairsOut[2 * k - 1])
    end
    topSection:AddSection(row)
    if first then
      AI.Log("tooltip counts: the first is drawn, in a row of its own (the game's row was not found)")
    end
    return
  end
  local height = row:GetSecondaryDimension()
  for k = 1, n do
    row:AddLine(pairsOut[2 * k - 1])
  end
  local grown = row:GetSecondaryDimension() - height
  if grown > 0 then
    topSection:AddToPrimaryDimension(grown)
    topSection.primaryCursor = topSection.primaryCursor + grown
  end
  if first then
    AI.Log("tooltip counts: the first is drawn; the game's row grew by %s", tostring(grown))
  end
end

-- The gamepad tooltips already made when the row is switched on, by name: those get no row, and one line says so.
local function MadeBefore()
  local made = {}
  for kind, info in pairs(GAMEPAD_TOOLTIPS.tooltips) do
    local tip = info.control and info.control.container and info.control.container.tip
    if tip and tip.initialized then
      made[#made + 1] = tostring(kind)
    end
  end
  table.sort(made)
  return made
end

function Tips.Row(fn)
  counts = fn
  local made = MadeBefore()
  if #made > 0 then
    AI.Log("tooltip row: gamepad tooltips made before the add-on loaded, which get no row: %s", table.concat(made, ", "))
  end
  Events.Hook(ZO_Tooltip, "AddTopLinesToTopSection", "tooltip row", OnTopLines)
end

AI.Tips = Tips
