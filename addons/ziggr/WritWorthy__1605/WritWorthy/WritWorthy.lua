--[[
-------------------------------------------------------------------------------
-- WritWorthy
-------------------------------------------------------------------------------
-- Original author: ziggr (project started 2017-02-12)
--
-- Current maintainer: Sharlikran (contributions since 2022-11-12)
-- Contributor: jogietze (formerly otac0n) — GitHub PR contributions
--
-- ----------------------------------------------------------------------------
-- Unless otherwise stated, portions of this software are © ziggr and may
-- be subject to “All Rights Reserved” status due to the absence of a public
-- open-source license declaration.
--
-- ----------------------------------------------------------------------------
-- Contributions by Sharlikran are licensed under the BSD 3-Clause License:
--
-- Redistribution and use in source and binary forms, with or without
-- modification, are permitted provided that the following conditions are met:
--
-- 1. Redistributions of source code must retain the above copyright notice,
--    this list of conditions and the following disclaimer.
--
-- 2. Redistributions in binary form must reproduce the above copyright notice,
--    this list of conditions and the following disclaimer in the documentation
--    and/or other materials provided with the distribution.
--
-- 3. Neither the name of the author "Sharlikran" nor the names of previous
--    contributors may be used to endorse or promote products derived from this
--    software without specific prior written permission.
--
-- THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
-- AND ANY EXPRESS OR IMPLIED WARRANTIES ARE DISCLAIMED. IN NO EVENT SHALL THE
-- COPYRIGHT HOLDERS OR CONTRIBUTORS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING IN
-- ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY
-- OF SUCH DAMAGE.
--
-- Maintainer Notice:
-- Redistribution of this software outside of ESOUI.com (including Bethesda.net
-- or other platforms) is discouraged unless authorized by the current
-- maintainer. Please do not redistribute or fork without attribution,
-- permission, and license compliance.
-------------------------------------------------------------------------------
]]
-- WritWorthy: Is this Master Writ worth doing?
--
-- In a master writ's tooltip, include the material cost for that writ
-- as both a gold total, and a gold per writ voucher reward.

local WritWorthy = _G["WritWorthy"] -- defined in WritWorthy_Define.lua
local WW = WritWorthy
local LAM2 = LibAddonMenu2

WritWorthy.name = "WritWorthy"
WritWorthy.version = "7.6.8"
WritWorthy.savedVarVersion = 1

WritWorthy.default = {
  -- UI topleft, used by WritWorthyInventoryList.
  position = { 50, 50 },
  -- Right-click "print materials to chat". On until the user clears the box.
  enable_mat_list_context = true,
  -- Food, drink, potions and poisons already in the backpack count toward
  -- writs only when the user opts in. Off: always craft the full amount.
  enable_count_backpack_consumables = false,
  -- Ct column (items still to craft) in the window. Hidden until the user opts in.
  enable_show_ct_column = false,
  -- Tooltip names the recipe or plan item to learn. Off until the user opts in.
  enable_tooltip_recipe_item = false,
  -- Tooltip material rows show the material icon. Off until the user opts in.
  enable_tooltip_ingredient_icons = false
}
-- Default savedChariables: per-character saved data.
-- Initially just data about that character's inventory.
WritWorthy.defaultChar = {
  -- key = Id64ToString() of a writ that the user has
  -- asked to enquque for later crafting.
  -- val = "queued" or "completed"
  -- Yes we keep the "completed" rows around to
  -- provide some UI feedback.
  writ_unique_id = {},
  enable_mat_price_tooltip = true,
  enable_mat_list_chat = WW.Str("lam_mat_list_off"),
  enable_mm_price = true,
  enable_att_price = true,
  enable_ttc_price = true,
  enable_average_price = false,
  enable_station_colors = false,
  enable_banked_vouchers = false,
  lang = false,
  enable_mat_list_tooltip = WW.Str("lam_mat_tooltip_off")
}

local Util = WritWorthy.Util
local Fail = WritWorthy.Util.Fail
local Log = WritWorthy.Log

WritWorthy.ICON_TO_PARSER = {
  ["/esoui/art/icons/master_writ_blacksmithing.dds"] = WritWorthy.Smithing.Parser,
  ["/esoui/art/icons/master_writ_clothier.dds"] = WritWorthy.Smithing.Parser,
  ["/esoui/art/icons/master_writ_woodworking.dds"] = WritWorthy.Smithing.Parser,
  ["/esoui/art/icons/master_writ_jewelry.dds"] = WritWorthy.Smithing.Parser,
  ["/esoui/art/icons/master_writ_alchemy.dds"] = WritWorthy.Alchemy.Parser,
  ["/esoui/art/icons/master_writ_enchanting.dds"] = WritWorthy.Enchanting.Parser,
  ["/esoui/art/icons/master_writ_provisioning.dds"] = WritWorthy.Provisioning.Parser
}

-- Factory to return a parser who knows how to read this particular
-- master writ type.
--
-- Returns one
--  Smithing.Parser (BS/CL/WW)
--  Enchanting.Parser
--  Provisioning.Parser
--  Alchemy.Parser
--
function WritWorthy.CreateParser(item_link)
  local item_id = GetItemLinkItemId(item_link)
  if WritWorthy.Holiday.WRIT_ITEM_ID[item_id] then
    local fields = Util.ToWritFields(item_link)
    if WritWorthy.Provisioning.GetRecipeLinkFromResultItemId(fields.writ1) then
      return WritWorthy.Holiday.Parser:New()
    end
    if WritWorthy.Alchemy.Effects[fields.writ2]
      and WritWorthy.Alchemy.Effects[fields.writ3]
      and WritWorthy.Alchemy.Effects[fields.writ4] then
      return WritWorthy.Alchemy.Parser:New()
    end
    return nil
  end
  local icon, _, _, _, item_style = GetItemLinkInfo(item_link)
  local parser_class = WritWorthy.ICON_TO_PARSER[icon]
  if not parser_class then
    return nil
  end
  -- Log.Debug("CreateParser: %s\n%s"
  --          , item_link
  --          , GenerateMasterWritBaseText(item_link)
  --          )
  return parser_class:New()
end

-- Convert a Master Writ item_link into the list of materials that
-- writ consumes, and the list of required trait or recipe knowledge
-- necessary to craft the item.
function WritWorthy.ToMatKnowList(item_link)
  local parser = WritWorthy.CreateParser(item_link)
  -- Log.Debug("ToMatKnowList: class:%s item_link:%s"
  --          , (parser and parser.class) or "nil"
  --          , item_link
  --          )
  if not parser then
    return nil
  end
  if not parser:ParseItemLink(item_link) then
    return Fail("WritWorthy: " .. WW.Str("err_could_not_parse")), nil, parser
  end
  local mat_list = parser:ToMatList()
  local know_list = nil
  if parser.ToKnowList then
    know_list = parser:ToKnowList()
  end
  return mat_list, know_list, parser
end

-- Convert a Master Writ item_link into an integer gold cost
-- for required materials.
----
function WritWorthy.ToMatCost(item_link)
  -- Temporarily suspend all "dump matlist to chat"
  -- to avoid scroll blindness
  local save_mat_list_chat = WritWorthy.savedVariables.enable_mat_list_chat
  WritWorthy.savedVariables.enable_mat_list_chat = nil

  local mat_list = WritWorthy.ToMatKnowList(item_link)
  local mat_total = WritWorthy.MatRow.ListTotal(mat_list)
  -- Restore mat list to chat setting now that we're
  -- done with chat-flooding scan.
  WritWorthy.savedVariables.enable_mat_list_chat = save_mat_list_chat
  return Util.round(mat_total)
end

-- Convert a Master Writ item_link into the integer number of
-- writ vouchers it returns.
function WritWorthy.ToVoucherCount(item_link)
  -- local reward_text = GenerateMasterWritRewardText(item_link)
  local fields = Util.ToWritFields(item_link)
  local quotient, remainder = math.modf(fields.writ_reward / 10000)
  local writcount = quotient + math.floor(0.5 + remainder)
  return writcount
end

-- Convert a writ link to a string with both the link and base text
-- that we can store and anyalyze later.
function WritWorthy.ToLinkBaseText(item_link)
  if not item_link then
    return nil
  end
  -- strip "Consume to start quest:\n" preamble
  local base_text = GenerateMasterWritBaseText(item_link)
  local writ_text = GenerateMasterWritRewardText(item_link)
  -- d("b:"..tostring(base_text))
  local req_text = base_text:gsub(".*\n", "")
  -- d("r:"..tostring(req_text))
  return item_link .. "\t" .. req_text .. "\t" .. writ_text
end

local function tt_money(label, count, suffix)
  return label .. ": " .. Util.ToMoney(count) .. (suffix or WW.Str("currency_suffix_gold"))
end

-- Return the text we should add to a tooltip.
function WritWorthy.MatTooltipText(mat_list, purchase_gold, voucher_ct, use_mimic)
  -- No vouchers? No per-voucher cost.
  if (not voucher_ct) or (voucher_ct < 1) then
    return nil
  end

  -- No cost? No per-voucher cost.
  if (not mat_list) and (not purchase_gold) then
    return nil
  end

  -- Accumulators for totals and text
  local tooltip_elements = {}
  local total_gold = 0
  local mat_gold = nil

  if mat_list then
    if use_mimic then
      mat_list = WritWorthy.MatRow.SubstituteMimicStone(mat_list) or mat_list
    end
    mat_gold = WritWorthy.MatRow.ListTotal(mat_list)
    if mat_gold then
      total_gold = total_gold + mat_gold
    end
    local s = tt_money(WW.Str("tooltip_mat_total"), mat_gold)
    if not mat_gold then
      s = "|c" .. WritWorthy.Util.COLOR_RED .. s .. "|r"
    end
    table.insert(tooltip_elements, s)
  end

  if purchase_gold then
    total_gold = total_gold + purchase_gold
    table.insert(tooltip_elements, tt_money(WW.Str("tooltip_purchase"), purchase_gold))
  end

  local per_voucher_gold = total_gold / voucher_ct
  table.insert(tooltip_elements, tt_money(WW.Str("tooltip_per_voucher"), per_voucher_gold))

  if WritWorthy.savedVariables.sell_per_voucher then
    local sell_total = WritWorthy.savedVariables.sell_per_voucher * voucher_ct
    local sell_net = sell_total - (mat_gold or sell_total)
    local msg = nil
    if 0 < sell_net then
      msg = string.format("|c%s" .. WW.Str("tooltip_sell_for"), WritWorthy.Util.COLOR_GREEN, Util.ToMoney(sell_net))
    else
      msg = string.format(
        "|c%s" .. WW.Str("tooltip_sell_for_cannot"),
        WritWorthy.Util.COLOR_ORANGE,
        Util.ToMoney(sell_net)
      )
    end
    table.insert(tooltip_elements, msg)
  end
  -- Avoid line breaks if we only have a couple elements.
  if 3 <= #tooltip_elements then
    tooltip_elements[1] = tooltip_elements[1] .. "  " .. tooltip_elements[2]
    table.remove(tooltip_elements, 2)
    return table.concat(tooltip_elements, "\n")
  else
    return table.concat(tooltip_elements, " ")
  end
end

-- Return big red indicators for any required knowledge that you lack.
function WritWorthy.KnowTooltipText(know_list)
  if not know_list then
    return nil
  end
  local elements = {}
  for i, know in ipairs(know_list) do
    -- Include lines that don't duplicate what
    -- Marify's Confirm Master Writ already report.
    if ((not (know.how and know.how.cmw)) or -- Or include duplicates if no CMW loaded, or if
      -- user intentionally requested duplicates.
      WritWorthy.CanShowCMWDuplicates()) then
      local s = know:TooltipText()
      if s then
        table.insert(elements, s)
      end
    end
  end
  return table.concat(elements, "\n")
end

local function can_tooltip_mat(enable, mat_row)
  if enable == WW.Str("lam_mat_tooltip_all") then
    return true
  end

  if (enable == nil) or (enable == WW.Str("lam_mat_tooltip_missing_only")) then
    return mat_row:HaveCt() < mat_row.ct
  end

  return false
end

-- Return list of materials. Names use the item's display quality color.
-- Have/need counts stay white, or red when the count is short.
function WritWorthy.MatHaveCtTooltipText(mat_list)
  if not WritWorthy.CanShowCMWDuplicates() then
    return nil
  end
  if not mat_list then
    return nil
  end
  local enable = WritWorthy.savedVariables.enable_mat_list_tooltip
  if enable == WW.Str("lam_mat_tooltip_off") then
    return nil
  end

  local elements = {}
  for _, mat_row in ipairs(mat_list) do
    if can_tooltip_mat(enable, mat_row) then
      local item_name = Util.decaret(GetItemLinkName(mat_row.link))
      local display_quality = GetItemLinkDisplayQuality(mat_row.link)
      local colored_name = GetItemQualityColor(display_quality):Colorize(item_name)
      if WritWorthy.IsTooltipIngredientIconsEnabled() then
        colored_name = zo_iconFormat(GetItemLinkIcon(mat_row.link), 20, 20) .. " " .. colored_name
      end
      local need_ct = mat_row.ct or 1
      local have_ct = mat_row:HaveCt() or 0
      local count_color = Util.COLOR_WHITE
      if have_ct < need_ct then
        count_color = Util.COLOR_RED
      end
      local material_line = string.format("%s  |c%s%d/%d|r", colored_name, count_color, need_ct, have_ct)
      table.insert(elements, material_line)
    end
  end
  return table.concat(elements, "\n")
end

-- Print one writ's material list and prices to chat, headed by the writ's link
--
-- unique_id (optional): for writs in bags, can carry a "use mimic stone" choice.
-- purchase_gold (optional): guild store price, added to the total.
function WritWorthy.DumpWritMats(item_link, unique_id, purchase_gold)
  if GetItemLinkItemType(item_link) ~= ITEMTYPE_MASTER_WRIT then
    return
  end
  local mat_list, _, parser = WritWorthy.ToMatKnowList(item_link)
  WritWorthy.AddSystemMessage("WritWorthy: %s", tostring(item_link))
  if not (parser and mat_list) then
    WritWorthy.AddSystemMessage("  %s", tostring((parser and parser.mat_list_fail_reason) or WW.Str("err_could_not_parse")))
    return
  end
  local use_mimic = false
  if unique_id and WritWorthyInventoryList then
    use_mimic = WritWorthyInventoryList:IsUseMimic({ unique_id = unique_id })
  end
  local voucher_ct = WritWorthy.ToVoucherCount(item_link)
  local mat_gold = WritWorthy.MatRow.ListDump(mat_list, use_mimic, voucher_ct)
  if purchase_gold and mat_gold then
    local total = mat_gold + purchase_gold
    local line = string.format("+ %sg purchase = %sg", Util.ToMoney(purchase_gold), Util.ToMoney(total))
    if voucher_ct and 0 < voucher_ct then
      line = line .. string.format(" · %sg/voucher", Util.ToMoney(total / voucher_ct))
    end
    WritWorthy.AddSystemMessage(line)
  end
end

-- Return item_link, unique_id, purchase_gold for the item under a right-clicked inventory slot.
-- Bag/bank slots have a unique_id; guild store slots have a purchase_gold instead.
local function context_menu_item(inventorySlot)
  local slot_type = ZO_InventorySlot_GetType(inventorySlot)
  if slot_type == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT then
    local index = ZO_Inventory_GetSlotIndex(inventorySlot)
    local _, _, _, _, _, _, purchase_gold = GetTradingHouseSearchResultItemInfo(index)
    return GetTradingHouseSearchResultItemLink(index), nil, purchase_gold
  elseif slot_type == SLOT_TYPE_TRADING_HOUSE_ITEM_LISTING then
    local index = ZO_Inventory_GetSlotIndex(inventorySlot)
    return GetTradingHouseListingItemLink(index)
  end
  local bag_id, slot_index = ZO_Inventory_GetBagAndIndex(inventorySlot)
  if bag_id and slot_index then
    return GetItemLink(bag_id, slot_index), WritWorthy.UniqueID(bag_id, slot_index)
  end
end

-- Right-click "Print materials to chat" on master writs in bags/bank and the guild store.
-- Requires LibCustomMenu. The settings checkbox can turn the entry off without a reload.
function WritWorthy.AddInventoryContextMenu()
  local menu = LibCustomMenu
  if not menu then
    return
  end
  menu:RegisterContextMenu(
    function(inventorySlot, slotActions)
      local item_link, unique_id, purchase_gold = context_menu_item(inventorySlot)
      if not (item_link and ITEMTYPE_MASTER_WRIT == GetItemLinkItemType(item_link)) then
        return
      end
      if not WritWorthy.IsMatListContextEnabled() then
        return
      end
      AddCustomMenuItem(
        WW.Str("menu_print_mats"),
        function()
          WritWorthy.DumpWritMats(item_link, unique_id, purchase_gold)
        end,
        MENU_ADD_OPTION_LABEL
      )
    end,
    menu.CATEGORY_LATE
  )
end

function WritWorthy.IsMatListContextEnabled()
  local saved_variables = WritWorthy.savedVariables
  if not saved_variables then
    return true
  end
  return saved_variables.enable_mat_list_context ~= false
end

function WritWorthy.IsTooltipRecipeItemEnabled()
  local saved_variables = WritWorthy.savedVariables
  if not saved_variables then
    return false
  end
  return saved_variables.enable_tooltip_recipe_item == true
end

function WritWorthy.IsTooltipIngredientIconsEnabled()
  local saved_variables = WritWorthy.savedVariables
  if not saved_variables then
    return false
  end
  return saved_variables.enable_tooltip_ingredient_icons == true
end

local function can_dump_matlist(enable, parser)
  if enable == WW.Str("lam_mat_list_all") then
    return true
  elseif enable == WW.Str("lam_mat_list_alchemy_only") and parser and parser.class == WritWorthy.Alchemy.Parser.class then
    return true
  end
  return false
end

-- Add text to a tooltip.
--
-- control:       the tooltip, responds to :AddLine(text)
-- link:          the item whose tip ZOScode is showing.
-- purchase_gold: if set, this is a tooltip for a guild store listing.
--                Include this cost in the gold-per-voucher calculation.
--                (optional, nil ok)
--
function WritWorthy.TooltipInsertOurText(control, item_link, purchase_gold, unique_id, style)
  -- Only fire for master writs.
  if ITEMTYPE_MASTER_WRIT ~= GetItemLinkItemType(item_link) then
    return
  end

  local mat_list, know_list, parser = WritWorthy.ToMatKnowList(item_link)
  if not parser then
    return
  end
  if not unique_id and control then
    unique_id = control.WritWorthy_UniqueId
  end
  local use_mimic = false
  if unique_id and WritWorthyInventoryList then
    use_mimic = WritWorthyInventoryList:IsUseMimic({ unique_id = unique_id })
  end
  local voucher_ct = WritWorthy.ToVoucherCount(item_link)
  local priced_mat_list = mat_list
  if use_mimic then
    priced_mat_list = WritWorthy.MatRow.SubstituteMimicStone(mat_list) or mat_list
  end
  local mat_text = WritWorthy.MatTooltipText(priced_mat_list, purchase_gold, voucher_ct, use_mimic)
  if not mat_text then
    return
  end
  if WritWorthy.savedVariables.enable_mat_price_tooltip ~= false then
    control:AddLine(mat_text, style)
  end

  if can_dump_matlist(WritWorthy.savedVariables.enable_mat_list_chat, parser) then
    WritWorthy.MatRow.ListDump(mat_list)
    --WritWorthy.KnowDump(know_list)
  end
  local mat_have_text = WritWorthy.MatHaveCtTooltipText(priced_mat_list)
  if mat_have_text then
    control:AddLine(mat_have_text, style)
  end
  local know_text = WritWorthy.KnowTooltipText(know_list)
  if know_text then
    control:AddLine(know_text, style)
  end
  local warning_text = parser.WarningText and parser:WarningText()
  if warning_text then
    control:AddLine(warning_text, style)
  end
  -- Can we append WritWorthy queued/completed status?
  -- We can if this writ is in our backpack and thus
  -- has a unique_id.
  --
  -- The unique_id for bag position usually comes in
  -- from ZOS inventory UI, but we can also inject it
  -- from the WritWorthyInventoryList UI
  if not unique_id then
    unique_id = control.WritWorthy_UniqueId
  end
  local singleton = WritWorthyInventoryList.singleton
  if unique_id and singleton then
    local inventory_data = singleton:UniqueIDToInventoryData(unique_id)
    if inventory_data then
      local text = nil
      local color = nil
      if inventory_data.ui_is_queued then
        text = "WritWorthy: " .. WW.Str("tooltip_queued")
        color = WritWorthyInventoryList.COLOR_TEXT_QUEUED
      elseif inventory_data.ui_is_completed then
        text = "WritWorthy: " .. WW.Str("tooltip_crafted")
        color = WritWorthyInventoryList.COLOR_TEXT_COMPLETED
      end
      if color and text then
        control:AddLine(Util.color(color, text), style)
      end
    end
  end
end

-- Write a list of required knowledge to chat.
function WritWorthy.KnowDump(know_list)
  if not know_list then
    -- d("know_list:"..tostring(know_list))
    return
  end
  local elements = {}
  for i, know in ipairs(know_list) do
    WritWorthy.AddSystemMessage(know:DebugText())
  end
  return table.concat(elements, "\n")
end

-- Scan inventory, return list of { link="xxx", parser=ParserXXX }
-- one element for each master writ found.
function WritWorthy:ScanInventoryForMasterWrits()
  local result_list = {}
  local bag_list = { BAG_BACKPACK }
  if self.savedVariables.enable_banked_vouchers then
    bag_list = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
  end
  -- Temporarily suspend all "dump matlist to chat"
  -- to avoid scroll blindness
  local save_mat_list_chat = self.savedVariables.enable_mat_list_chat
  self.savedVariables.enable_mat_list_chat = nil
  for _, bag_id in ipairs(bag_list) do
    local slot_ct = GetBagSize(bag_id)
    for slot_index = 0, slot_ct do
      local item_link = GetItemLink(bag_id, slot_index, LINK_STYLE_DEFAULT)
      local parser = WritWorthy.CreateParser(item_link)
      if not (parser and parser:ParseItemLink(item_link)) then
        parser = nil
      end
      if parser then
        local unique_id = WritWorthy.UniqueID(bag_id, slot_index)
        local inventory_data = {
          item_link = item_link,
          parser = parser,
          unique_id = unique_id
        }
        table.insert(result_list, inventory_data)
      end
    end
  end
  -- Claim crafted-by-this-character backpack results across writs,
  -- then build LLC requests from the remaining craft counts.
  local crafted_slot_list = WritWorthy.ResultOwned.CollectPlayerCraftedBackpackSlots()
  for _, inventory_data in ipairs(result_list) do
    local parser = inventory_data.parser
    parser.backpack_claimed_count = 0
    parser.backpack_claimed_link = nil
    if
    parser.SetOwnedCount and parser.DoesResultItemMatch and
      WritWorthy.ResultOwned.ShouldCountBackpack(parser)
    then
      local claimed_count = WritWorthy.ResultOwned.ClaimMatchingSlots(crafted_slot_list, parser)
      parser:SetOwnedCount(claimed_count)
      parser.backpack_claimed_count = claimed_count
    end
    local llc_req = {}
    if parser.ToDolRequest then
      llc_req = parser:ToDolRequest(inventory_data.unique_id) or {}
    end
    inventory_data.llc_func = llc_req["function"]
    inventory_data.llc_args = llc_req.args
  end
  -- Restore mat list to chat setting now that we're
  -- done with chat-flooding scan.
  self.savedVariables.enable_mat_list_chat = save_mat_list_chat
  return result_list
end

function WritWorthy.UniqueID(bag_id, slot_index)
  -- GetItemUniqueId(bag_id, slot_index) returns an id64
  -- that cannot be rendered directly in savedVariables
  -- or tostring(). Call ZOS function Id64ToString() to
  -- turn it into something usable and saveable and
  -- restorable. Do all our unique_id thinking in
  -- strings, not id64.
  local id64 = GetItemUniqueId(bag_id, slot_index)
  local unique_id = Id64ToString(id64)
  return unique_id
end

-- Inventory UI: Save/Restore UI Position --------------------------------------------------

-- Tooltip Intercept ---------------------------------------------------------

-- Monkey-patch ZOS' ItemTooltip with our own after-overrides. Lets ZOS code
-- create and show the original tooltip, and then we come in and insert our
-- own stuff.
--
-- Based on CraftStore's CS.TooltipHandler().
-- Updated 2019-05 by Sirinsidiator to work with AwesomeGuildStore 1.1.
--
function WritWorthy.TooltipInterceptInstall()
  local tt = ItemTooltip.SetBagItem
  ItemTooltip.SetBagItem = function(control, bagId, slotIndex, ...)
    tt(control, bagId, slotIndex, ...)
    WritWorthy.TooltipInsertOurText(
      control,
      GetItemLink(bagId, slotIndex),
      nil, -- purchase_gold
      WritWorthy.UniqueID(bagId, slotIndex)
    )
  end
  local tt = ItemTooltip.SetLootItem
  ItemTooltip.SetLootItem = function(control, lootId, ...)
    tt(control, lootId, ...)
    WritWorthy.TooltipInsertOurText(control, GetLootItemLink(lootId))
  end
  local tt = PopupTooltip.SetLink
  PopupTooltip.SetLink = function(control, link, ...)
    tt(control, link, ...)
    WritWorthy.TooltipInsertOurText(control, link)
  end

  local function SetupTradingHouseItemTooltipHook()
    local tt = ItemTooltip.SetTradingHouseItem
    ItemTooltip.SetTradingHouseItem = function(control, tradingHouseIndex, ...)
      tt(control, tradingHouseIndex, ...)
      local _, _, _, _, _, _, purchase_gold = GetTradingHouseSearchResultItemInfo(tradingHouseIndex)
      WritWorthy.TooltipInsertOurText(
        control,
        GetTradingHouseSearchResultItemLink(tradingHouseIndex),
        purchase_gold
      )
    end
  end
  if AwesomeGuildStore then
    AwesomeGuildStore:RegisterCallback(
      AwesomeGuildStore.callback.AFTER_INITIAL_SETUP,
      SetupTradingHouseItemTooltipHook
    )
  else
    SetupTradingHouseItemTooltipHook()
  end

  local gamepad_hooks_installed = false

  local function InstallGamepadTooltipHooks()
    if gamepad_hooks_installed then
      return
    end
    gamepad_hooks_installed = true

    local leftGamepadTooltip = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_LEFT_TOOLTIP)
    ZO_PostHook(
      leftGamepadTooltip,
      "LayoutMasterWritItem",
      function(self, itemLink)
        local section = self:AcquireSection(self:GetStyle("bodySection"))
        WritWorthy.TooltipInsertOurText(section, itemLink, nil, nil, self:GetStyle("bodyDescription"))
        self:AddSection(section)
      end
    )

    if GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS then
      ZO_PostHook(
        GAMEPAD_TRADING_HOUSE_BROWSE_RESULTS,
        "UpdateItemSelectedTooltip",
        function(self, itemData)
          if itemData and itemData.itemLink then
            local rightGamepadTooltip = GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_RIGHT_TOOLTIP)
            local section = rightGamepadTooltip:AcquireSection(rightGamepadTooltip:GetStyle("bodySection"))
            WritWorthy.TooltipInsertOurText(
              section,
              itemData.itemLink,
              itemData.purchasePrice,
              nil,
              rightGamepadTooltip:GetStyle("bodyDescription")
            )
            rightGamepadTooltip:AddSection(section)
          end
        end
      )
    end
  end

  if IsInGamepadPreferredMode() then
    InstallGamepadTooltipHooks()
  end
  EVENT_MANAGER:RegisterForEvent(
    WritWorthy.name .. "_GamepadTooltips",
    EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,
    function(_, gamepadPreferred)
      if gamepadPreferred then
        InstallGamepadTooltipHooks()
      end
    end
  )
end

-- UI ------------------------------------------------------------------------

function WritWorthy:CreateSettingsWindow()
  local lam_addon_id = "WritWorthy_LAM"
  local panelData = {
    type = "panel",
    name = self.name,
    displayName = self.name,
    author = "ziggr, Dolgubon, Friday-The13-rus, Sharlikran",
    version = self.version,
    website = "https://www.esoui.com/downloads/info1605-WritWorthy.html",
    feedback = "https://www.esoui.com/downloads/info1605-WritWorthy.html",
    --slashCommand        = "/gg",
    registerForRefresh = false,
    registerForDefaults = false
  }

  local optionsData = {}
  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_mat_price_tt_title"),
    tooltip = WW.Str("lam_mat_price_tt_desc"),
    getFunc = function()
      return self.savedVariables.enable_mat_price_tooltip ~= false
    end,
    setFunc = function(e)
      self.savedVariables.enable_mat_price_tooltip = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "dropdown",
    name = WW.Str("lam_mat_list_title"),
    tooltip = WW.Str("lam_mat_list_desc"),
    choices = {
      WW.Str("lam_mat_list_off"),
      WW.Str("lam_mat_list_all"),
      WW.Str("lam_mat_list_alchemy_only")
    },
    getFunc = function()
      return self.savedVariables.enable_mat_list_chat
    end,
    setFunc = function(e)
      self.savedVariables.enable_mat_list_chat = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_mat_context_title"),
    tooltip = WW.Str("lam_mat_context_desc"),
    getFunc = function()
      return self.savedVariables.enable_mat_list_context ~= false
    end,
    setFunc = function(e)
      self.savedVariables.enable_mat_list_context = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_mm_price_title"),
    tooltip = WW.Str("lam_mm_price_desc"),
    getFunc = function()
      return self.savedVariables.enable_mm_price
    end,
    setFunc = function(e)
      self.savedVariables.enable_mm_price = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_att_price_title"),
    tooltip = WW.Str("lam_att_price_desc"),
    getFunc = function()
      return self.savedVariables.enable_att_price
    end,
    setFunc = function(e)
      self.savedVariables.enable_att_price = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_ttc_price_title"),
    tooltip = WW.Str("lam_ttc_price_desc"),
    getFunc = function()
      return self.savedVariables.enable_ttc_price
    end,
    setFunc = function(e)
      self.savedVariables.enable_ttc_price = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_average_price_title"),
    tooltip = WW.Str("lam_average_price_desc"),
    getFunc = function()
      return self.savedVariables.enable_average_price
    end,
    setFunc = function(e)
      self.savedVariables.enable_average_price = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_station_colors_title"),
    tooltip = WW.Str("lam_station_colors_desc"),
    getFunc = function()
      return self.savedVariables.enable_station_colors
    end,
    setFunc = function(e)
      self.savedVariables.enable_station_colors = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_banked_vouchers_title"),
    tooltip = WW.Str("lam_banked_vouchers_desc"),
    getFunc = function()
      return self.savedVariables.enable_banked_vouchers
    end,
    setFunc = function(e)
      self.savedVariables.enable_banked_vouchers = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_count_backpack_consumables_title"),
    tooltip = WW.Str("lam_count_backpack_consumables_desc"),
    getFunc = function()
      return self.savedVariables.enable_count_backpack_consumables == true
    end,
    setFunc = function(e)
      self.savedVariables.enable_count_backpack_consumables = e
      if WritWorthyInventoryList.singleton then
        WritWorthyInventoryList.singleton:BuildMasterlist()
        WritWorthyInventoryList.singleton:Refresh()
      end
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_show_ct_column_title"),
    tooltip = WW.Str("lam_show_ct_column_desc"),
    getFunc = function()
      return self.savedVariables.enable_show_ct_column == true
    end,
    setFunc = function(e)
      self.savedVariables.enable_show_ct_column = e
      WritWorthyInventoryList.ApplyCraftCtColumn()
      if WritWorthyInventoryList.singleton then
        WritWorthyInventoryList.singleton:UpdateAllCellWidths()
        WritWorthyInventoryList.singleton:Refresh()
      end
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_tooltip_recipe_item_title"),
    tooltip = WW.Str("lam_tooltip_recipe_item_desc"),
    getFunc = function()
      return self.savedVariables.enable_tooltip_recipe_item == true
    end,
    setFunc = function(e)
      self.savedVariables.enable_tooltip_recipe_item = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_tooltip_ingredient_icons_title"),
    tooltip = WW.Str("lam_tooltip_ingredient_icons_desc"),
    getFunc = function()
      return self.savedVariables.enable_tooltip_ingredient_icons == true
    end,
    setFunc = function(e)
      self.savedVariables.enable_tooltip_ingredient_icons = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "checkbox",
    name = WW.Str("lam_force_en_title"),
    tooltip = WW.Str("lam_force_en_desc"),
    getFunc = function()
      return self.savedVariables.lang == "en"
    end,
    setFunc = function(e)
      self.savedVariables.lang = e and "en"
    end,
    requiresReload = true
  }

  optionsData[#optionsData + 1] = {
    type = "dropdown",
    name = WW.Str("lam_mat_tooltip_title"),
    tooltip = WW.Str("lam_mat_tooltip_desc"),
    choices = {
      WW.Str("lam_mat_tooltip_off"),
      WW.Str("lam_mat_tooltip_all"),
      WW.Str("lam_mat_tooltip_missing_only")
    },
    getFunc = function()
      return self.savedVariables.enable_mat_list_tooltip or WW.Str("lam_mat_tooltip_missing_only")
    end,
    setFunc = function(e)
      self.savedVariables.enable_mat_list_tooltip = e
    end
  }

  optionsData[#optionsData + 1] = {
    type = "header",
    name = WW.Str("header_reset_window_pos"),
    width = "full"
  }
  optionsData[#optionsData + 1] = {
    type = "button",
    name = WW.Str("name_reset_window_pos"),
    tooltip = WW.Str("tooltip_reset_window_pos"),
    func = function()
      WritWorthyUI:ClearAnchors()
      WritWorthyUI:SetHidden(true)
      WritWorthy.savedVariables["position"] = { [1] = 36, [2] = 73, [3] = 1161, [4] = 623 }
      WritWorthyUI_ToggleUI()
    end
  }

  -- Only show this checkbox if running Marify's
  -- Confirm Master Writ.
  if ConfirmMasterWrit then
    local o = {
      type = "checkbox",
      name = WW.Str("lam_cmw_title"),
      tooltip = WW.Str("lam_cmw_desc"),
      getFunc = function()
        return self.savedVariables.show_confirm_master_writ_duplicates
      end,
      setFunc = function(e)
        self.savedVariables.show_confirm_master_writ_duplicates = e and true
      end
    }
    table.insert(optionsData, o)
  end

  LAM2:RegisterAddonPanel(lam_addon_id, panelData)
  LAM2:RegisterOptionControls(lam_addon_id, optionsData)
end

-- Should we show the "Recipe not known" and other tooltip errors that
-- Marify's Confirm Master Writ also report?
function WritWorthy.CanShowCMWDuplicates()
  -- If Confirm Master Writ isn't running, then
  -- we're not duplicate/redundant. Definitely show.
  if not ConfirmMasterWrit then
    return true
  end

  -- If CMW is running, then honor the user's prefs.
  return WritWorthy.savedVariables.show_confirm_master_writ_duplicates
end

-- SlashCommand --------------------------------------------------------------

function WritWorthy.Forget()
  -- Forget everything this one character has already
  -- crafted.
  --
  -- Helpful when testing on PTS and you want to keep
  -- trying to craft the same few writs over and over.
  WritWorthy.savedChariables.writ_unique_id = {}
end

function WritWorthy.ServerName()
  local self = WritWorthy
  if not self.server_name then
    self.server_name = "NA"
    local plat = GetCVar("LastPlatform") -- ""
    if (plat == "Live-EU") then
      self.server_name = "EU"
    end
  end
  return self.server_name
end

function WritWorthy.Port()
  local owner = "@ziggr"
  local house_id = 46 -- Grand Psijic Villa
  if WritWorthy.ServerName() == "NA" then
  else
    owner = "@PhnxZ"
    house_id = 80 -- Stillwaters Retreat
  end

  -- Don't send the player in blind:
  -- tell them where they're goind.
  local house_collectible_id = GetCollectibleIdForHouse(house_id)
  local house_name = GetCollectibleName(house_collectible_id)
  local fmt = WW.Str("msg_port_house")
  -- local msg                   = string.format(msg, owner, house_id)
  Log.Info(fmt, owner, house_id)

  -- Must use different function for jumping to your own house
  -- vs. jumping to another player's house.
  if owner == GetDisplayName() then
    RequestJumpToHouse(house_id)
  else
    JumpToSpecificHouse(owner, house_id)
  end
end

function WritWorthy.SlashCommand(arg1)
  arg1 = arg1:lower() -- Normalize input to lowercase
  if arg1 == WW.Str("slash_discover"):lower() then
    WritWorthy.AddSystemMessage("|c999999WritWorthy: %s|r", WW.Str("status_discover"))
    WritWorthy.Smithing.Discover()
    WritWorthy.DiscoverI18N()
  elseif arg1 == WW.Str("slash_forget"):lower() then
    WritWorthy.AddSystemMessage("|c999999WritWorthy: %s|r", WW.Str("status_forget"))
    WritWorthy.Forget()
  elseif arg1 == WW.Str("slash_port"):lower() then
    WritWorthy.Port()
  elseif arg1 == WW.Str("slash_count"):lower() then
    local mwlist = WritWorthy:ScanInventoryForMasterWrits()
    local mw_ct = #mwlist
    local voucher_ct = 0
    for _, mw in ipairs(mwlist) do
      local vc = WritWorthy.ToVoucherCount(mw.item_link)
      voucher_ct = voucher_ct + vc
    end
    WritWorthy.AddSystemMessage(
      "|c999999WritWorthy: " .. WW.Str("count_writs_vouchers") .. "|r",
      mw_ct,
      Util.ToMoney(voucher_ct)
    )
  elseif arg1 == WW.Str("slash_auto"):lower() then
    if WritWorthy_AutoQuest then
      WritWorthy_AutoQuest()
    end
  elseif arg1 == "holiday" then
    WritWorthy.Holiday.DumpInventory()
  elseif arg1 == WW.Str("slash_mat"):lower() then
    if not WritWorthy.mat_ui_inited then
      WritWorthy.MatUI:LazyInit()
      WritWorthy.mat_ui_inited = true
      WritWorthy.MatUI.RestorePos()
    end
    if WritWorthy.MatUI then
      WritWorthy.MatUI.ToggleUI()
    end
  else
    WritWorthyUI_ToggleUI()
  end
end

function WritWorthy.RegisterSlashCommands()
  local lsc = LibSlashCommander
  if lsc then
    local cmd = lsc:Register(
      "/writworthy",
      function(arg)
        WritWorthy.SlashCommand(arg)
      end,
      WW.Str("slash_writworthy_desc")
    )

    local sub_forget = cmd:RegisterSubCommand()
    sub_forget:AddAlias(WW.Str("slash_forget"))
    sub_forget:SetCallback(
      function()
        WritWorthy.SlashCommand(WW.Str("slash_forget"))
      end
    )
    sub_forget:SetDescription(WW.Str("slash_forget_desc"))

    local sub_count = cmd:RegisterSubCommand()
    sub_count:AddAlias(WW.Str("slash_count"))
    sub_count:SetCallback(
      function()
        WritWorthy.SlashCommand(WW.Str("slash_count"))
      end
    )
    sub_count:SetDescription(WW.Str("slash_count_desc"))

    local sub_port = cmd:RegisterSubCommand()
    sub_port:AddAlias(WW.Str("slash_port"))
    sub_port:SetCallback(
      function()
        WritWorthy.SlashCommand(WW.Str("slash_port"))
      end
    )
    sub_port:SetDescription(WW.Str("slash_port_desc"))

    if (GetDisplayName() == "@ziggr") then
      local sub_discover = cmd:RegisterSubCommand()
      sub_discover:AddAlias(WW.Str("slash_discover"))
      sub_discover:SetCallback(
        function()
          WritWorthy.SlashCommand(WW.Str("slash_discover"))
        end
      )
      sub_discover:SetDescription(WW.Str("slash_discover_desc"))
    end

    if WritWorthy.AQAddKeyBind then
      local sub_auto = cmd:RegisterSubCommand()
      sub_auto:AddAlias(WW.Str("slash_auto"))
      sub_auto:SetCallback(
        function()
          WritWorthy.SlashCommand(WW.Str("slash_auto"))
        end
      )
      sub_auto:SetDescription(WW.Str("slash_auto_desc"))
    end

    if WritWorthy.MatUI then
      local sub_auto = cmd:RegisterSubCommand()
      sub_auto:AddAlias(WW.Str("slash_mat"))
      sub_auto:SetCallback(
        function()
          WritWorthy.SlashCommand(WW.Str("slash_mat"))
        end
      )
      sub_auto:SetDescription(WW.Str("slash_mat_desc"))
    end
  else
    SLASH_COMMANDS["/writworthy"] = WritWorthy.SlashCommand
  end
end

-- Init ----------------------------------------------------------------------

function WritWorthy.OnAddOnLoaded(event, addonName)
  if addonName == WritWorthy.name then
    if not WritWorthy.version then
      return
    end
    WritWorthy:Initialize()
    WritWorthy.RegisterAGSInitCallback()
    EVENT_MANAGER:UnregisterForEvent(WritWorthy.name, EVENT_ADD_ON_LOADED)
  end
end

function WritWorthy:Initialize()
  -- Account-wide for most things
  self.savedVariables = ZO_SavedVars:NewAccountWide("WritWorthyVars", self.savedVarVersion, nil, self.default)

  -- Old pre-LibDebugLogger log? No lonnger useful,
  -- remove it and save some SavedVariables space.
  if self.savedVariables.log then
    self.savedVariables.log = nil
  end

  -- Per-character for each character's inventory list.
  self.savedChariables = ZO_SavedVars:New("WritWorthyVars", self.savedVarVersion, nil, self.defaultChar)

  WritWorthy.RegisterSlashCommands()
  WritWorthy.Smithing.Init()

  -- Swap in a preferred-language version of the
  -- keybind string.
  ZO_CreateStringId("SI_BINDING_NAME_WritWorthyUI_ToggleUI", WW.Str("keybind_writworthy"))

  WritWorthy.TooltipInterceptInstall()
  WritWorthy.AddInventoryContextMenu()
  self:CreateSettingsWindow()

  WritWorthy.InventoryList = WritWorthyInventoryList:New()

  -- GetSourceItemIdFromResultItem returns 0 until EVENT_INITIALIZED, which
  -- LibCharacterKnowledge fires after the initial loadscreen. Both the queue
  -- restore and the inventory list scan call ScanInventoryForMasterWrits, so
  -- both wait for that callback. Queue restore still runs first so the list
  -- UI sees which rows were already queued.
  local function RestoreQueueAndBuildMasterlist()
    WritWorthyInventoryList.RestoreFromSavedChariables()
    WritWorthy.InventoryList:BuildMasterlist()
    WritWorthy.InventoryList:Refresh()
  end
  local LCK = LibCharacterKnowledge
  LCK.RegisterForCallback(WritWorthy.name, LCK.EVENT_INITIALIZED, RestoreQueueAndBuildMasterlist)
  WritWorthyUI_RestorePos()

  -- If WritWorthy_AutoQuest.lua is un-commented-out
  -- in WritWorthy.txt, install its button in the
  -- Inventory screen. If not, no auto-quest for you!
  if WritWorthy["AQAddKeyBind"] then
    WritWorthy:AQAddKeyBind()
  end

  -- Intentionally NOT initializing MatUI here. Only
  -- init it if the player actually summons it.
  -- You're doing too much in here at loading screen
  -- time!
end

-- Postamble -----------------------------------------------------------------

EVENT_MANAGER:RegisterForEvent(WritWorthy.name, EVENT_ADD_ON_LOADED, WritWorthy.OnAddOnLoaded)

-- Key binding strings must be defined earlier than
-- OnAddOnLoaded() time or the key binding will not
-- appear in Controls/Keybindings.
--
-- Category string is locked at file-load time and
-- cannot be changed. That's okay, we don't translate
-- our add-on name anyway.
--
-- Individual key binds can and should be replaced with
-- i18n strings later, once we've loaded savedVariables
-- and know which language the user prefers.
ZO_CreateStringId("SI_KEYBINDINGS_CATEGORY_WRIT_WORTHY", "WritWorthy")
ZO_CreateStringId("SI_BINDING_NAME_WritWorthyUI_ToggleUI", "Toggle window")
