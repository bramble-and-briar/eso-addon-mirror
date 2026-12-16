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
-- Backpack result-item ownership for the Ct column.
-- Counts stacks crafted by this character and claims them across writs
-- so duplicate writs share one pool (holiday writ claim pattern).

local WritWorthy = _G["WritWorthy"] -- defined in WritWorthy_Define.lua

WritWorthy.ResultOwned = {}
local ResultOwned = WritWorthy.ResultOwned

-- Same robe-vs-jerkin probe used by queueNextWrit.
local LIGHT_ROBE_ICON = "/esoui/art/icons/gear_breton_light_robe_d.dds"

function ResultOwned.IsLightRobe(item_link)
  local item_id = GetItemLinkItemId(item_link)
  if not item_id or item_id == 0 then
    return false
  end
  local base_item_link =
    string.format("|H1:item:%d:%d:50:0:0:0:0:0:0:0:0:0:0:0:0:%d:%d:0:0:%d:0|h|h", item_id, 0, 0, 0, 10000)
  return GetItemLinkIcon(base_item_link) == LIGHT_ROBE_ICON
end

-- IsItemLinkCrafted + GetItemCreatorName match the logged-in character.
function ResultOwned.IsResultCraftedByPlayer(bag_id, slot_index, item_link)
  if not IsItemLinkCrafted(item_link) then
    return false
  end
  local creator_name = zo_strformat(SI_UNIT_NAME, GetItemCreatorName(bag_id, slot_index))
  if creator_name == "" then
    return false
  end
  return creator_name == zo_strformat(SI_UNIT_NAME, GetUnitName("player"))
end

-- One pass over BAG_BACKPACK. Each slot keeps a mutable remaining count
-- so later writs cannot reclaim the same stacks.
function ResultOwned.CollectPlayerCraftedBackpackSlots()
  local slot_list = {}
  for slot_index = 0, GetBagSize(BAG_BACKPACK) do
    local item_link = GetItemLink(BAG_BACKPACK, slot_index, LINK_STYLE_DEFAULT)
    if item_link ~= "" and ResultOwned.IsResultCraftedByPlayer(BAG_BACKPACK, slot_index, item_link) then
      local stack_count = GetSlotStackSize(BAG_BACKPACK, slot_index)
      if 0 < stack_count then
        table.insert(
          slot_list,
          {
            bag_id = BAG_BACKPACK,
            slot_index = slot_index,
            item_link = item_link,
            stack_count = stack_count,
            remaining = stack_count
          }
        )
      end
    end
  end
  return slot_list
end

-- Should this writ's result be counted from the backpack?
-- Food, drink, potions and poisons are consumables the player may be holding
-- for their own use, so they count only when the user turns the setting on.
function ResultOwned.ShouldCountBackpack(parser)
  if not parser.result_is_consumable then
    return true
  end
  return WritWorthy.savedVariables.enable_count_backpack_consumables == true
end

-- Claim up to parser.needed_count matching stacks. Returns owned_count.
function ResultOwned.ClaimMatchingSlots(slot_list, parser)
  if not (parser and parser.needed_count and parser.DoesResultItemMatch) then
    return 0
  end
  local still_to_claim = parser.needed_count
  local owned_count = 0
  for _, slot_row in ipairs(slot_list) do
    if still_to_claim < 1 then
      break
    end
    if 0 < slot_row.remaining and parser:DoesResultItemMatch(slot_row.item_link) then
      local claimed_count = zo_min(slot_row.remaining, still_to_claim)
      slot_row.remaining = slot_row.remaining - claimed_count
      owned_count = owned_count + claimed_count
      still_to_claim = still_to_claim - claimed_count
      -- Remember one claimed item so the user can be told what was used.
      if not parser.backpack_claimed_link then
        parser.backpack_claimed_link = slot_row.item_link
      end
    end
  end
  return owned_count
end

-- Potion/poison effect ids are packed into item-link field 24.
-- Same unpack as queueNextWrit:ReadPotionEffectIds.
function ResultOwned.ReadPotionEffectIds(item_link)
  local encoded_effects = tonumber(select(24, ZO_LinkHandler_ParseLink(item_link)))
  if not encoded_effects then
    return nil
  end
  return BitAnd(BitRShift(encoded_effects, 16), 0x7F), BitAnd(BitRShift(encoded_effects, 8), 0x7F), BitAnd(encoded_effects, 0x7F)
end

function ResultOwned.DoPotionEffectsMatch(item_link, writ_effect_id_1, writ_effect_id_2, writ_effect_id_3)
  if not (writ_effect_id_1 and writ_effect_id_2 and writ_effect_id_3) then
    return false
  end
  local item_effect_id_1, item_effect_id_2, item_effect_id_3 = ResultOwned.ReadPotionEffectIds(item_link)
  if not item_effect_id_1 then
    return false
  end
  local item_effect_ids = {
    [item_effect_id_1] = true,
    [item_effect_id_2] = true,
    [item_effect_id_3] = true
  }
  return item_effect_ids[writ_effect_id_1] and item_effect_ids[writ_effect_id_2] and item_effect_ids[writ_effect_id_3]
end
