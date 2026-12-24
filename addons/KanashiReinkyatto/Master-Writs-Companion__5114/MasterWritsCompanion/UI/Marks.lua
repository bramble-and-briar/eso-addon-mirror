local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Marks = {}

local SKIP_MARK = "MasterWritsCompanion_SkipMark"
local READY_MARK = "MasterWritsCompanion_ReadyMark"
local SKIP_TEXTURE = "EsoUI/Art/Buttons/decline_up.dds"
local READY_TEXTURE = "EsoUI/Art/Buttons/accept_up.dds"
local MARK_SIZE = 36
-- A writ this character can't craft: a small red mark in the icon's top right corner, as on the addon's own rows.
local PROBLEM_MARK = "MasterWritsCompanion_ProblemMark"
local PROBLEM_TEXTURE, PROBLEM_SIZE = "EsoUI/Art/Inventory/newItem_icon.dds", 18
local ALL_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
-- Inventory events come in bursts; recompute readiness once after they calm down.
-- Item lists that use the standard inventory slot row (/esoui/ingame/inventory/inventoryslot.xml).
local HOOKED_LISTS = {
  "ZO_PlayerInventoryList",
  "ZO_PlayerBankBackpack",
  "ZO_GuildBankBackpack",
  "ZO_HouseBankBackpack",
  "ZO_SmithingTopLevelImprovementPanelInventoryBackpack",
  "ZO_SmithingTopLevelDeconstructionPanelInventoryBackpack",
  "ZO_UniversalDeconstructionTopLevel_KeyboardPanelInventoryBackpack",
}

local hookedLists = {}
local readyUids = {}
local problemUids = {}

local function WritUid(bag, slot)
  if not bag or not slot then return nil end
  local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
  if link == "" then return nil end
  -- Holiday writs only while the Event checkbox shows them.
  if not MasterWritsCompanion.Writs.TypeOf(link) and not (MasterWritsCompanion.sv.showEvent and MasterWritsCompanion.Writs.EventOf(link)) then return nil end
  return Id64ToString(GetItemUniqueId(bag, slot))
end

function MasterWritsCompanion.Marks.IsExcludedSlot(bag, slot)
  local uid = WritUid(bag, slot)
  return uid ~= nil and MasterWritsCompanion.Session.IsExcluded(uid)
end

-- Why this character can't craft the writ in this slot, or nil (see Plan.CraftProblem).
-- A writ that came since the last recompute (bought, looted) is looked at the first time it is shown.
function MasterWritsCompanion.Marks.SlotProblem(bag, slot)
  local uid = WritUid(bag, slot)
  if not uid then return nil end
  if problemUids[uid] == nil then
    local writ = MasterWritsCompanion.Writs.Describe(GetItemLink(bag, slot, LINK_STYLE_DEFAULT))
    problemUids[uid] = writ and MasterWritsCompanion.Plan.CraftProblem(writ) or false
  end
  return problemUids[uid] or nil
end

local function IsReadySlot(bag, slot)
  local uid = WritUid(bag, slot)
  return uid ~= nil and readyUids[uid] == true
end

-- A writ is ready when enough crafted items exist for it. Active quests (session journal) claim their items
-- first, then backpack writs, then identical writs in the bank.
local function ComputeReady()
  local buckets = {}
  local potionIndex, glyphIndex, gearIndex
  local scanned, inBags, writs = MasterWritsCompanion.Writs.Scan(ALL_BAGS), {}, {}
  local problems = {}
  for _, writ in ipairs(scanned) do
    inBags[writ.uid] = true
    problems[writ.uid] = MasterWritsCompanion.Plan.CraftProblem(writ) or false
  end
  problemUids = problems
  for _, writ in ipairs(MasterWritsCompanion.Journal.Writs()) do
    if writ.state == "active" and not inBags[writ.uid] then
      table.insert(writs, writ)
    end
  end
  -- A holiday quest claims its items first too.
  if MasterWritsCompanion.sv.showEvent then
    for _, writ in ipairs(MasterWritsCompanion.Journal.EventQuestWrits()) do
      table.insert(writs, writ)
    end
  end
  for _, writ in ipairs(scanned) do
    table.insert(writs, writ)
  end
  for _, writ in ipairs(writs) do
    if not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
      local key, count, perWrit
      if writ.foodItemId then
        key = "food:" .. writ.foodItemId
        count = function() return (MasterWritsCompanion.Plan.CountItem(writ.foodItemId)) end
        perWrit = writ.eventCount or MasterWritsCompanion.Plan.ITEMS_PER_PROVISIONING_WRIT
      elseif writ.type == "alchemy" then
        potionIndex = potionIndex or MasterWritsCompanion.Alchemy.PotionIndex()
        local indexKey = MasterWritsCompanion.Alchemy.IndexKey(MasterWritsCompanion.Alchemy.IsPoison(writ.fields[1]), MasterWritsCompanion.Alchemy.EffectKeyOf(writ))
        key = "alchemy:" .. indexKey
        count = function()
          potionIndex = potionIndex or MasterWritsCompanion.Alchemy.PotionIndex()
          local entry = potionIndex[indexKey]
          return entry and (entry.bag + entry.bank) or 0
        end
        perWrit = MasterWritsCompanion.Alchemy.ITEMS_PER_WRIT
      elseif writ.type == "enchanting" then
        local spec = MasterWritsCompanion.Enchanting.Recipe(writ)
        if spec then
          key = "enchanting:" .. spec.indexKey
          count = function()
            glyphIndex = glyphIndex or MasterWritsCompanion.Enchanting.GlyphIndex()
            local entry = glyphIndex[spec.indexKey]
            return entry and (entry.bag + entry.bank) or 0
          end
          perWrit = MasterWritsCompanion.Enchanting.ITEMS_PER_WRIT
        end
      else
        local indexKey = MasterWritsCompanion.Gear.WritKey(writ)
        key = indexKey
        count = function()
          gearIndex = gearIndex or MasterWritsCompanion.Gear.Index()
          local entry = gearIndex[indexKey]
          return entry and (entry.bag + entry.bank) or 0
        end
        perWrit = MasterWritsCompanion.Gear.ITEMS_PER_WRIT
      end
      if key then
        local bucket = buckets[key] or { writs = {}, count = count, perWrit = perWrit }
        buckets[key] = bucket
        table.insert(bucket.writs, writ)
      end
    end
  end
  local ready = {}
  for _, bucket in pairs(buckets) do
    local covered = math.floor(bucket.count() / bucket.perWrit)
    for i = 1, math.min(#bucket.writs, covered) do
      ready[bucket.writs[i].uid] = true
    end
  end
  readyUids = ready
end

local function GetMark(button, name, texture, size, point, r, g, b)
  local mark = button:GetNamedChild(name)
  if not mark then
    mark = WINDOW_MANAGER:CreateControl(button:GetName() .. name, button, CT_TEXTURE)
    mark:SetTexture(texture)
    mark:SetColor(r, g, b, 1)
    mark:SetDimensions(size, size)
    mark:SetInheritScale(false)
    mark:SetAnchor(point, button, point, 0, 0)
    mark:SetDrawTier(DT_HIGH)
  end
  return mark
end

local function SetMark(button, name, visible, texture, size, point, r, g, b)
  local mark = button:GetNamedChild(name)
  if visible then
    GetMark(button, name, texture, size, point, r, g, b):SetHidden(false)
  elseif mark then
    mark:SetHidden(true)
  end
end

-- The mark of a writ this character can't craft, on an item row's icon.
function MasterWritsCompanion.Marks.SetProblem(button, visible)
  SetMark(button, PROBLEM_MARK, visible, PROBLEM_TEXTURE, PROBLEM_SIZE, TOPRIGHT, 1, 0.1, 0.1)
end

local function UpdateRowMarks(control, data)
  local button = control:GetNamedChild("Button")
  if not button then return end
  local bag, slot = data and data.bagId, data and data.slotIndex
  local skip = MasterWritsCompanion.Marks.IsExcludedSlot(bag, slot)
  local ready = not skip and IsReadySlot(bag, slot)
  SetMark(button, SKIP_MARK, skip, SKIP_TEXTURE, MARK_SIZE, CENTER, 1, 0.15, 0.15)
  SetMark(button, READY_MARK, ready, READY_TEXTURE, MARK_SIZE, CENTER, 0.3, 1, 0.3)
  MasterWritsCompanion.Marks.SetProblem(button, MasterWritsCompanion.Marks.SlotProblem(bag, slot) ~= nil)
end

function MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.Timed("bag marks", ComputeReady)
  for _, list in ipairs(hookedLists) do
    ZO_ScrollList_RefreshVisible(list)
  end
end


function MasterWritsCompanion.Marks.Init()
  for _, name in ipairs(HOOKED_LISTS) do
    local list = _G[name]
    local dataType = list and ZO_ScrollList_GetDataTypeTable(list, 1)
    if dataType then
      SecurePostHook(dataType, "setupCallback", UpdateRowMarks)
      table.insert(hookedLists, list)
    end
  end

  ZO_PostHook(ItemTooltip, "SetBagItem", function(tooltip, bag, slot)
    if MasterWritsCompanion.Marks.IsExcludedSlot(bag, slot) then
      tooltip:AddLine(L.TOOLTIP_PREFIX .. L.MARK_SKIP, "ZoFontGameBold", 1, 0.3, 0.3)
    elseif IsReadySlot(bag, slot) then
      tooltip:AddLine(L.TOOLTIP_PREFIX .. L.MARK_READY, "ZoFontGameBold", 0.3, 1, 0.3)
    end
  end)

  -- A style, trait, recipe or skill learned: what the character can't craft is looked at again as rows are shown.
  for _, event in ipairs({ EVENT_STYLE_LEARNED, EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED, EVENT_RECIPE_LEARNED,
      EVENT_MULTIPLE_RECIPES_LEARNED, EVENT_SKILL_RANK_UPDATE, EVENT_SKILL_POINTS_CHANGED }) do
    EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "MarksLearned" .. event, event, function()
      problemUids = {}
      for _, list in ipairs(hookedLists) do ZO_ScrollList_RefreshVisible(list) end
    end)
  end

  -- Recomputed only at load, when the window opens, and after the addon changed something (not on every bag
  -- change). Marks follow the writ, not the slot.
  MasterWritsCompanion.Timed("bag marks", ComputeReady)
end
