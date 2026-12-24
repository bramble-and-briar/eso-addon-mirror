local MasterWritsCompanion = MasterWritsCompanion
local L, C = MasterWritsCompanion.L, MasterWritsCompanion.COLOR
MasterWritsCompanion.WritTooltip = {}

-- What a writ takes, in its tooltip wherever the game shows one: the materials (needed/owned), their cost and the
-- gold per voucher. An alchemy writ whose cheapest reagents are missing or kept also gets the cheapest recipe the
-- player can make now.
local ICON_SIZE = 22

-- On unless the player switched it off, whatever other addons are there.
function MasterWritsCompanion.WritTooltip.IsOn()
  return MasterWritsCompanion.sv.writTooltip ~= false
end

function MasterWritsCompanion.WritTooltip.SetOn(enabled)
  MasterWritsCompanion.sv.writTooltip = enabled == true
end

-- 950, 1.2k, 924k, 3.5M: rounded down, so it never promises more than there is.
local function Short(value)
  for _, unit in ipairs({ { 1000000, "M" }, { 1000, "k" } }) do
    if value >= unit[1] then
      local scaled = value / unit[1]
      local text = scaled < 100 and string.format("%.1f", math.floor(scaled * 10) / 10):gsub("%.0$", "")
        or tostring(math.floor(scaled))
      return text .. unit[2]
    end
  end
  return tostring(value)
end

-- Well under what the narrowest tooltip (a link's, from chat) holds: past that the game breaks the line itself, even
-- inside "2.2k/4".
local MATERIALS_FONT, GAP, MAX_LINE_WIDTH = "ZoFontGame", "   ", 340
local ruler

local function TextWidth(text)
  if not ruler then
    ruler = WINDOW_MANAGER:CreateControl(nil, GuiRoot, CT_LABEL)
    ruler:SetFont(MATERIALS_FONT)
    ruler:SetHidden(true)
  end
  return ruler:GetStringWidth(text) / GetUIGlobalScale()
end

-- The entries ({ text, width }) as lines no wider than that (an entry wider than it has a line of its own).
local function Lines(entries, limit)
  local lines, width = {}, 0
  for _, entry in ipairs(entries) do
    local widened = width + TextWidth(GAP) + entry.width
    if #lines == 0 or widened > limit then
      table.insert(lines, entry.text)
      width = entry.width
    else
      lines[#lines] = lines[#lines] .. GAP .. entry.text
      width = widened
    end
  end
  return lines
end

-- Each material's icon and "310/4": how many there are, how many the writ takes, in the colour of its quality; red
-- when there are too few, orange when kept. In as few lines as fit, about equally long.
local function MaterialsText(recipe)
  local entries = {}
  for _, material in ipairs(recipe.materials) do
    local count = Short(material.have) .. "/" .. Short(material.need)
    table.insert(entries, {
      width = ICON_SIZE + TextWidth(count),
      text = zo_iconFormat(GetItemLinkIcon(material.link), ICON_SIZE, ICON_SIZE)
        .. (material.have < material.need and MasterWritsCompanion.Colorize(C.RED, count)
          or material.kept and MasterWritsCompanion.Colorize(C.ORANGE, count)
          or GetItemQualityColor(material.quality):Colorize(count)),
    })
  end
  local lines = Lines(entries, MAX_LINE_WIDTH)
  -- The narrowest limit that takes no more lines: 3 + 3 rather than 5 + 1.
  for limit = MAX_LINE_WIDTH - 10, 10, -10 do
    local narrower = Lines(entries, limit)
    if #narrower > #lines then break end
    lines = narrower
  end
  return table.concat(lines, "\n")
end

-- "3,921 g · 3,921 g/v", the gold per voucher in its colour (see VoucherColor) unless plain or only "at least".
local function GoldText(cost, vouchers, partial, plain)
  local text = string.format(L.WRIT_TOOLTIP_COST, ZO_CommaDelimitNumber(zo_round(cost)))
  if vouchers <= 0 then return text end
  local perVoucher = string.format(L.WRIT_TOOLTIP_PER_VOUCHER, ZO_CommaDelimitNumber(zo_round(cost / vouchers)))
  if not (plain or partial) then
    perVoucher = MasterWritsCompanion.VoucherColor.Paint(perVoucher, cost / vouchers)
  end
  return text .. " · " .. perVoucher
end

-- Nil when no material has a price; "at least" when only some have.
local function CostText(recipe, vouchers, plain)
  if not recipe.cost then return nil end
  local text = GoldText(recipe.cost, vouchers, recipe.partial, plain)
  return recipe.partial and string.format(L.WRIT_TOOLTIP_AT_LEAST, text) or text
end

-- "Corn flower 4/9": owned / needed, as in the tooltip.
local function ShortText(short)
  local names = {}
  for _, entry in ipairs(short.one or short.all) do
    table.insert(names, string.format("%s %d/%d", MasterWritsCompanion.ItemName(entry.link), entry.have, entry.need))
  end
  return string.format(short.one and L.SHORT_FOR_ONE or L.SHORT_FOR_ALL, table.concat(names, ", "))
end

-- The mark on a writ's icon in the list: its kind (the colour) and why. Nil when all is well. bags: the row of the
-- writs still in the bags.
function MasterWritsCompanion.WritTooltip.Mark(group, bags)
  if group.problem then return "problem", group.problem end
  if not bags then return nil end
  local replaced = group.replaced and MasterWritsCompanion.WritTooltip.ReplacedText(group.replaced)
  if group.short then
    return group.short.one and "problem" or "warning", ShortText(group.short) .. (replaced and "\n" .. replaced or "")
  end
  if replaced then return "replaced", replaced end
end

-- Alchemy made with other reagents than the cheapest: which, why, and what it adds.
function MasterWritsCompanion.WritTooltip.ReplacedText(replaced)
  local function Names(links)
    local names = {}
    for _, link in ipairs(links) do table.insert(names, MasterWritsCompanion.ItemName(link)) end
    return table.concat(names, ", ")
  end
  local lines = { string.format(L.REPLACED_REAGENTS, Names(replaced.used), Names(replaced.out)) }
  if #replaced.kept > 0 then table.insert(lines, string.format(L.REPLACED_KEPT, Names(replaced.kept))) end
  if #replaced.short > 0 then table.insert(lines, string.format(L.REPLACED_SHORT, Names(replaced.short))) end
  if replaced.extra and replaced.extra >= 1 then
    table.insert(lines, string.format(L.REPLACED_EXTRA, ZO_CommaDelimitNumber(zo_round(replaced.extra))))
  end
  return table.concat(lines, "\n")
end

local function AddLine(tooltip, text, font, color)
  local r, g, b = ZO_ColorDef:New(color):UnpackRGB()
  tooltip:AddLine(text, font, r, g, b, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
end

local TEXT, VALUE = "C5C29E", "FFFFFF"

-- listing: what the seller asks for this writ, in a guild store.
local function AddTo(tooltip, link, listing)
  if not link or link == "" or not MasterWritsCompanion.WritTooltip.IsOn() then return end
  local writ = MasterWritsCompanion.Writs.Describe(link)
  if not writ then return end
  local recipe, other = MasterWritsCompanion.Plan.WritRecipe(writ)
  local learned = writ.foodItemId and MasterWritsCompanion.Recipes.Of(writ.foodItemId)
  local unknown = writ.foodItemId and not (learned and learned.known)
  -- What stops this character from crafting it: said before anything is bought or started.
  local problem = MasterWritsCompanion.Plan.WritProblem(writ)
  if not recipe and not unknown and not problem then return end
  ZO_Tooltip_AddDivider(tooltip)
  if unknown then AddLine(tooltip, L.WRIT_TOOLTIP_UNKNOWN, "ZoFontGame", C.RED) end
  if problem then AddLine(tooltip, MasterWritsCompanion.CapitalFirst(problem), "ZoFontGame", C.RED) end
  if not recipe then return end
  AddLine(tooltip, MaterialsText(recipe), MATERIALS_FONT, TEXT)
  local withListing = listing and recipe.cost and not recipe.partial and writ.vouchers > 0
  local cost = CostText(recipe, writ.vouchers)
  if cost then
    AddLine(tooltip, other and string.format(L.WRIT_TOOLTIP_CHEAPEST, cost) or cost, "ZoFontGame", VALUE)
  end
  if withListing then
    AddLine(tooltip, string.format(L.WRIT_TOOLTIP_WITH_LISTING, GoldText(listing + recipe.cost, writ.vouchers)),
      "ZoFontGame", VALUE)
  end
  if other then
    AddLine(tooltip, MaterialsText(other), MATERIALS_FONT, TEXT)
    AddLine(tooltip, string.format(L.WRIT_TOOLTIP_FROM_STOCK, CostText(other, writ.vouchers, true) or ""), "ZoFontGame", C.GREEN)
  end
end

function MasterWritsCompanion.WritTooltip.Init()
  local function Hook(tooltip, method, linkOf)
    ZO_PostHook(tooltip, method, function(control, ...) AddTo(control, linkOf(...)) end)
  end
  local function Self(link) return link end
  Hook(ItemTooltip, "SetBagItem", GetItemLink)
  Hook(ItemTooltip, "SetLink", Self)
  Hook(ItemTooltip, "SetLootItem", GetLootItemLink)
  Hook(PopupTooltip, "SetLink", Self)
  -- AwesomeGuildStore puts its own version in once it has started: hooked after that.
  -- A store's result: its price for one writ too. AwesomeGuildStore answers both for its own item ids.
  local function HookGuildStore()
    ZO_PostHook(ItemTooltip, "SetTradingHouseItem", function(control, index)
      local _, _, _, stackCount, _, _, purchasePrice = GetTradingHouseSearchResultItemInfo(index)
      AddTo(control, GetTradingHouseSearchResultItemLink(index), purchasePrice and purchasePrice / math.max(stackCount, 1))
    end)
    Hook(ItemTooltip, "SetTradingHouseListing", GetTradingHouseListingItemLink)
  end
  if AwesomeGuildStore and AwesomeGuildStore.RegisterCallback and AwesomeGuildStore.callback then
    AwesomeGuildStore:RegisterCallback(AwesomeGuildStore.callback.AFTER_INITIAL_SETUP, HookGuildStore)
  else
    HookGuildStore()
  end
end
