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
local WritWorthy = _G["WritWorthy"] -- defined in WritWorthy_Define.lua

WritWorthy.MatRow = {}
local MatRow = WritWorthy.MatRow
local Fail = WritWorthy.Util.Fail

-- requires WritWorthy.LINK[]
-- requires WritWorthy.MMPrice()
-- requires WritWorthy.Util.ToMoney()

-- MatRow ====================================================================
--
-- One row of a materials list.
--
function MatRow:New()
  local o = {
    name = nil, -- "rubedite"
    link = nil, -- "|H0:item:64489:30:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
    ct = nil, -- 13
    mm = nil -- 13.42315  Can be nil if MM not loaded, or lacks a price for this material.

    -- Intentionally NOT caching inventory count here.
    -- Inventory decreases as we craft, shop, trade, loot,
    -- and I don't want the cache invalidation complexity.
  }
  setmetatable(o, self)
  self.__index = self
  return o
end

function MatRow:FromName(mat_name, ct)
  local o = MatRow:New()
  o.name = mat_name
  o.link = WritWorthy.FindLink(mat_name)
  if not o.link then
    return Fail("link not found:" .. tostring(mat_name))
  end
  o.name_tr = o.name
  o.item_id = GetItemLinkItemId(o.link)
  o.name = WritWorthy.Mat(o.item_id)
  if ct then
    o.ct = tonumber(ct)
  else
    o.ct = 1
  end
  o.mm = WritWorthy.Util.MatPrice(o.link)
  return o
end

function MatRow:FromLink(mat_link, ct)
  local o = MatRow:New()
  o.name = GetItemLinkName(mat_link)
  o.link = mat_link
  if not o.link then
    return Fail("name not found:" .. tostring(mat_link))
  end
  o.name_tr = o.name
  o.item_id = GetItemLinkItemId(o.link)
  o.name = WritWorthy.Mat(o.item_id)
  if ct then
    o.ct = tonumber(ct)
  else
    o.ct = 1
  end
  o.mm = WritWorthy.Util.MatPrice(o.link)
  return o
end

-- Return number amount of gold or WritWorthy.GOLD_UNKNOWN (aka nil) if unknown.
function MatRow:Total()
  if not self.ct then
    return WritWorthy.GOLD_UNKNOWN
  end
  if not self.mm then
    return WritWorthy.GOLD_UNKNOWN
  end
  return self.ct * self.mm
end

function MatRow:HaveCt()
  return WritWorthy.Util.MatHaveCt(self.link)
end

-- list functions ------------------------------------------------------------

-- Replace each style material (can_mimic) with a Crown Mimic Stone of the same count.
-- Same swap as WritWorthy.MatUI:BuildMasterlist, which prices WritWorthy.LINK["mimic"].
function MatRow.SubstituteMimicStone(mat_list)
  if not mat_list then
    return
  end
  local mimic_link = WritWorthy.LINK["mimic"]
  local substituted = {}
  for _, mat_row in ipairs(mat_list) do
    if mat_row and mat_row.can_mimic then
      local mimic_row = MatRow:FromLink(mimic_link, mat_row.ct)
      table.insert(substituted, mimic_row or mat_row)
    else
      table.insert(substituted, mat_row)
    end
  end
  return substituted
end

-- Print one line per material, then the total.
--
-- use_mimic:  optional. If true, price a Crown Mimic Stone instead of each style mat.
-- voucher_ct: optional. If > 0, the total line includes gold per voucher.
function MatRow.ListDump(mat_list, use_mimic, voucher_ct)
  if not mat_list then
    return
  end
  local rows = mat_list
  if use_mimic then
    rows = MatRow.SubstituteMimicStone(mat_list) or mat_list
  end
  local ToMoney = WritWorthy.Util.ToMoney
  for _, row in ipairs(rows) do
    local row_total = row:Total()
    WritWorthy.AddSystemMessage("%sg = %sx %sg %s", ToMoney(row_total), tostring(row.ct), ToMoney(row.mm), tostring(row.link))
  end
  local total = MatRow.ListTotal(rows)
  local line = ToMoney(total) .. "g total"
  if total and voucher_ct and 0 < voucher_ct then
    line = line .. string.format(" · %sg/voucher (%d vouchers)", ToMoney(total / voucher_ct), voucher_ct)
  end
  WritWorthy.AddSystemMessage(line)
  return total
end

function MatRow.ListTotal(mat_list)
  if not mat_list then
    return
  end
  local total = 0
  for _, row in ipairs(mat_list) do
    local row_total = row:Total()
    if row_total and total then
      total = total + row_total
    else
      total = WritWorthy.GOLD_UNKNOWN
    end
  end
  return total
end
