local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
-- Crafting blacksmithing, clothing, woodworking and jewelry writ items at a set station or a consolidated
-- station: one item at a time, then improved step by step to the writ's quality with a sure (100%) chance.
-- Every item is checked against the writ before crafting (result preview) and after (the finished item).
MasterWritsCompanion.GearCraft = {}

local EVENT_NS = MasterWritsCompanion.name .. "GearCraft"
-- The next step starts as soon as the game is done (polled every POLL_MS), up to SETTLE_LIMIT_MS.
local POLL_MS, SETTLE_LIMIT_MS = 50, 4000
local MAX_BOOSTERS = 20
local WRIT_TYPE_BY_STATION = {
  [CRAFTING_TYPE_BLACKSMITHING] = "blacksmithing",
  [CRAFTING_TYPE_CLOTHIER] = "clothier",
  [CRAFTING_TYPE_WOODWORKING] = "woodworking",
  [CRAFTING_TYPE_JEWELRYCRAFTING] = "jewelry",
}

-- Only exists while crafting; nothing here is persisted.
local run = nil

function MasterWritsCompanion.GearCraft.StationWritType()
  return WRIT_TYPE_BY_STATION[GetCraftingInteractionType()]
end

function MasterWritsCompanion.GearCraft.Stop(fmt, ...)
  if not run then return end
  run = nil
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_CRAFT_COMPLETED)
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_CRAFT_FAILED)
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_END_CRAFTING_STATION_INTERACT)
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
  local message = fmt and string.format(fmt, ...)
  MasterWritsCompanion.Activity.End(message)
  MasterWritsCompanion.Activity.Notify(message)
end

local function IsConsolidatedStation()
  return ZO_Smithing_IsConsolidatedStationCraftingMode and ZO_Smithing_IsConsolidatedStationCraftingMode() or false
end

local function ConsolidatedIndex(setId)
  for i = 1, GetNumConsolidatedSmithingSets() do
    if GetConsolidatedSmithingItemSetIdByIndex(i) == setId then
      return i
    end
  end
end

local function Log(fmt, ...)
  MasterWritsCompanion.Log("Gear: " .. fmt, ...)
end

-- Makes the writ's set craftable here. Returns nil or the reason it can't be.
local function SelectSet(setId)
  if IsConsolidatedStation() then
    local index = ConsolidatedIndex(setId)
    if not index then return L.PROBLEM_SET_NOT_AVAILABLE end
    if not IsConsolidatedSmithingItemSetIdUnlocked(setId) then return L.PROBLEM_SET_LOCKED end
    if GetActiveConsolidatedSmithingItemSetId() ~= setId then
      SetActiveConsolidatedSmithingSetByIndex(index)
    end
    if GetActiveConsolidatedSmithingItemSetId() ~= setId then
      return string.format(L.PROBLEM_SET_NOT_SWITCHED, GetActiveConsolidatedSmithingItemSetId())
    end
  end
  if not CanSmithingSetPatternsBeCraftedHere(setId) then return L.PROBLEM_SET_STATION end
end

local function Owned(link)
  local backpack, _, craftBag = GetItemLinkStacks(link)
  return backpack + craftBag
end

-- Why the game refuses the craft: the first missing thing we can name.
local function MissingReason(group, fields, pattern, materialIndex, quantity)
  if fields[6] > 0 and MasterWritsCompanion.Gear.IsStyleKnown(fields[6], fields[1]) == false then return L.PROBLEM_STYLE_UNKNOWN_PIECE end
  if MasterWritsCompanion.Gear.TraitResearch(fields) == false then return L.PROBLEM_TRAIT_UNKNOWN end
  local materialLink = GetSmithingPatternMaterialItemLink(pattern, materialIndex, LINK_STYLE_BRACKETS)
  if materialLink and materialLink ~= "" and Owned(materialLink) < quantity then
    return string.format(L.PROBLEM_NOT_ENOUGH_IN_BAG, MasterWritsCompanion.ItemName(materialLink))
  end
  local traitStone = MasterWritsCompanion.KeyItems.TraitStone(fields[5])
  if traitStone and Owned(traitStone) < 1 then return string.format(L.PROBLEM_NONE_IN_BAG, MasterWritsCompanion.ItemName(traitStone)) end
  local styleMaterial = group.mimic and MasterWritsCompanion.LinkFromItemId(MasterWritsCompanion.Gear.MIMIC_STONE_ID) or MasterWritsCompanion.KeyItems.StyleMaterial(fields[6])
  if styleMaterial and Owned(styleMaterial) < 1 then return string.format(L.PROBLEM_NONE_IN_BAG, MasterWritsCompanion.ItemName(styleMaterial)) end
  return L.PROBLEM_GAME_REFUSES
end

-- What lacks to bring an item of this quality to the writ's, or nil: a piece that can't be finished isn't begun.
local function MissingBoosters(group, quality)
  for step = quality, group.writs[1].fields[3] - 1 do
    local name, _, owned = GetSmithingImprovementItemInfo(run.craftType, step)
    local need = MasterWritsCompanion.Gear.BoostersForStep(group.type, step)
    if (owned or 0) < need then
      return string.format(L.PROBLEM_NOT_ENOUGH, zo_strformat("<<1>>", name or "?"), need, owned or 0)
    end
  end
end

-- Everything needed to craft one item for the group, or nil and the reason it can't be crafted here.
local function Prepare(group)
  local fields = group.writs[1].fields
  local problem = SelectSet(fields[4])
  if problem then return nil, problem end
  local pattern, materialIndex, setItemId = GetSmithingPatternInfoForItemSet(fields[1], fields[4], fields[2])
  if not pattern or not materialIndex then return nil, L.PROBLEM_NO_PATTERN end
  MasterWritsCompanion.Gear.RememberItemKind(setItemId, MasterWritsCompanion.Gear.WritKind(fields))
  -- The set's trait requirement is known here only: remember it for planning, and stop at it.
  local _, _, _, _, traitsRequired, traitsKnown = GetSmithingPatternInfo(pattern)
  MasterWritsCompanion.Gear.RememberSetTraits(fields[4], traitsRequired)
  if traitsRequired and traitsKnown and traitsKnown < traitsRequired then
    return nil, string.format(L.PROBLEM_SET_TRAITS, traitsRequired, traitsKnown)
  end
  local quantity = select(3, GetSmithingPatternMaterialItemInfo(pattern, materialIndex))
  -- Sixth value: use the universal style item (Crown Mimic Stone) instead of the style material.
  local craft = { pattern, materialIndex, quantity, fields[6], fields[5] + 1, group.mimic == true, 1 }
  local iterations = GetMaxIterationsPossibleForSmithingItem(unpack(craft))
  if iterations < 1 then
    return nil, MissingReason(group, fields, pattern, materialIndex, quantity)
  end
  -- The preview must be exactly the writ's item at the crafted (lowest) quality.
  local preview = GetSmithingPatternResultLink(craft[1], craft[2], craft[3], craft[4], craft[5], LINK_STYLE_BRACKETS)
  local expected = MasterWritsCompanion.Gear.IndexKey(MasterWritsCompanion.Gear.WritKind(fields), fields[4], fields[5], fields[6], 0)
  if preview == "" or MasterWritsCompanion.Gear.LinkKey(preview, 0) ~= expected
      or GetItemLinkRequiredChampionPoints(preview) ~= MasterWritsCompanion.Gear.REQUIRED_CP then
    Log("Preview %s: key %s, CP %d; expected %s, CP %d", preview, preview ~= "" and MasterWritsCompanion.Gear.LinkKey(preview, 0) or "-",
      preview ~= "" and GetItemLinkRequiredChampionPoints(preview) or 0, expected, MasterWritsCompanion.Gear.REQUIRED_CP)
    return nil, string.format(L.PROBLEM_WRONG_ITEM, preview ~= "" and preview or L.PROBLEM_NOTHING), true
  end
  local missing = MissingBoosters(group, GetItemLinkFunctionalQuality(preview))
  if missing then return nil, missing end
  return { craft = craft, preview = preview }
end

-- Unique ids of the backpack items that could be this group's item, before crafting it.
local function MatchingIds(group)
  local ids = {}
  local wanted = MasterWritsCompanion.Gear.IndexKey(MasterWritsCompanion.Gear.WritKind(group.writs[1].fields), group.writs[1].fields[4],
    group.writs[1].fields[5], group.writs[1].fields[6], 0)
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
    if link ~= "" and MasterWritsCompanion.Gear.IsWritGrade(link) and MasterWritsCompanion.Gear.LinkKey(link, 0) == wanted then
      ids[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))] = slot
    end
  end
  return ids
end

local function FindById(id)
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot)) == id then
      return slot
    end
  end
end

-- An item of this group crafted earlier but not fully improved is finished instead of crafting a new one
-- (never another character's, a locked one, or another writ's finished item).
local function FindUnfinished(group, readyKeys)
  local fields = group.writs[1].fields
  local wanted = MasterWritsCompanion.Gear.IndexKey(MasterWritsCompanion.Gear.WritKind(fields), fields[4], fields[5], fields[6], 0)
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
    if link ~= "" and MasterWritsCompanion.Gear.IsWritGrade(link) and MasterWritsCompanion.Gear.LinkKey(link, 0) == wanted
        and GetItemFunctionalQuality(BAG_BACKPACK, slot) < fields[3]
        and not readyKeys[MasterWritsCompanion.Gear.LinkKey(link)]
        and not IsItemPlayerLocked(BAG_BACKPACK, slot)
        and MasterWritsCompanion.Gear.IsMine(BAG_BACKPACK, slot) then
      return Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot)), link
    end
  end
end

local NextStep

-- Sets the current writ aside with the reason and goes on with the others; the list is shown at the end.
local function SkipCurrent(reason)
  local group = run.current.group
  Log("Skip %s: %s", group.name, reason)
  run.skipped[group.key] = string.format(L.SKIP_REASON, group.name, reason)
  run.current = nil
  NextStep()
end

local function FinishItem()
  local current = run.current
  local slot = FindById(current.id)
  local link = slot and GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_BRACKETS)
  if not slot or MasterWritsCompanion.Gear.SlotIndexKey(BAG_BACKPACK, slot) ~= current.group.indexKey then
    Log("Finished %s: key %s, expected %s", link or "(not found)",
      slot and tostring(MasterWritsCompanion.Gear.SlotIndexKey(BAG_BACKPACK, slot)) or "-", current.group.indexKey)
    SkipCurrent(string.format(L.PROBLEM_FINISHED_MISMATCH, link or L.PROBLEM_NOT_FOUND))
    return
  end
  run.current = nil
  run.made[current.group.key] = (run.made[current.group.key] or 0) + 1
  run.done = run.done + 1
  MasterWritsCompanion.Activity.Progress(run.done)
  NextStep()
  -- After the next craft is sent: the row shows the item as made (visible rows only, cheap).
  MasterWritsCompanion.UI.CountMade(current.group.key, 1)
end

-- One quality step with as many boosters as a sure step takes, or the finish when the writ's quality is reached.
local function Improve()
  local current = run.current
  local slot = FindById(current.id)
  if not slot then
    SkipCurrent(L.PROBLEM_LOST_ITEM)
    return
  end
  local quality = GetItemFunctionalQuality(BAG_BACKPACK, slot)
  local target = current.group.writs[1].fields[3]
  if quality >= target then
    FinishItem()
    return
  end
  if CanItemBeSmithingImproved and not CanItemBeSmithingImproved(BAG_BACKPACK, slot, run.craftType) then
    SkipCurrent(string.format(L.PROBLEM_CANT_IMPROVE, quality))
    return
  end
  local boosters, chance = 0, 0
  while chance < 100 and boosters < MAX_BOOSTERS do
    boosters = boosters + 1
    chance = GetSmithingImprovementChance(BAG_BACKPACK, slot, boosters, run.craftType)
  end
  if chance < 100 then
    SkipCurrent(L.PROBLEM_NO_SURE_STEP)
    return
  end
  local name, _, owned = GetSmithingImprovementItemInfo(run.craftType, quality)
  if (owned or 0) < boosters then
    SkipCurrent(string.format(L.PROBLEM_NOT_ENOUGH, zo_strformat("<<1>>", name or "?"),
      boosters, owned or 0))
    return
  end
  current.phase = "improve"
  current.qualityBefore, current.waited = quality, 0
  MasterWritsCompanion.Activity.Progress(run.done, string.format(L.IMPROVING_ITEM, current.group.name, quality, quality + 1))
  ImproveSmithingItem(BAG_BACKPACK, slot, boosters)
end

local function AfterCraft()
  local current = run.current
  -- Usually already known from the bag's new-item event; otherwise looked for among the matching items.
  local id = current.newId
  if not id then
    for candidate in pairs(MatchingIds(current.group)) do
      if not current.before[candidate] then
        id = candidate
      end
    end
  end
  -- The new item can take a moment to show up in the bag.
  if not id and (current.waited or 0) < SETTLE_LIMIT_MS then
    current.waited = (current.waited or 0) + POLL_MS
    zo_callLater(function() if run and run.current == current then AfterCraft() end end, POLL_MS)
    return
  end
  if not id then
    SkipCurrent(L.PROBLEM_ITEM_NOT_IN_BAG)
    return
  end
  current.id = id
  local slot = FindById(id)
  Improve()
end

NextStep = function()
  if not run then return end
  if MasterWritsCompanion.GearCraft.StationWritType() ~= run.writType then
    MasterWritsCompanion.GearCraft.Stop(L.STATION_CLOSED)
    return
  end

  local readyKeys = run.readyKeys
  for _, group in ipairs(run.groups) do
    local left = (run.limit[group.key] or 0) - (run.made[group.key] or 0)
    if group.event then
      -- Holiday furnishings are made from a recipe (Craft.lua), not as gear.
    elseif group.type == run.writType and left > 0 and not run.skipped[group.key] and group.kept then
      -- Keep materials is a veto: writs that would spend them are never crafted.
      run.skipped[group.key] = string.format(L.SKIP_SPENDS_KEPT, group.name)
    elseif group.type == run.writType and left > 0 and not run.skipped[group.key] then
      local unfinishedId, unfinishedLink = FindUnfinished(group, readyKeys)
      local missing = unfinishedId and MissingBoosters(group, GetItemLinkFunctionalQuality(unfinishedLink))
      if unfinishedId and not missing then
        Log("Resume %s: improving %s crafted earlier", group.name, unfinishedLink)
        run.current = { group = group, phase = "improve", id = unfinishedId }
        Improve()
        return
      end
      if not missing and GetNumBagFreeSlots(BAG_BACKPACK) == 0 then
        MasterWritsCompanion.GearCraft.Stop(L.BAG_FULL_CRAFT)
        return
      end
      local job, reason = nil, missing
      if not missing then job, reason = Prepare(group) end
      if not job then
        run.skipped[group.key] = string.format(L.SKIP_REASON, group.name, reason)
      else
        local fields = group.writs[1].fields
        run.current = { group = group, phase = "craft", before = MatchingIds(group),
          wanted = MasterWritsCompanion.Gear.IndexKey(MasterWritsCompanion.Gear.WritKind(fields), fields[4], fields[5], fields[6], 0) }
        MasterWritsCompanion.Activity.Progress(run.done, string.format(L.CRAFTING_ITEM, group.name))
        CraftSmithingItem(unpack(job.craft))
        return
      end
    end
  end

  local skipped = {}
  for _, text in pairs(run.skipped) do
    table.insert(skipped, text)
  end
  if #skipped > 0 then
    MasterWritsCompanion.Activity.Succeed(true)
    MasterWritsCompanion.GearCraft.Stop(L.DONE_SKIPPED, table.concat(skipped, "; "))
  else
    MasterWritsCompanion.Activity.Succeed()
    MasterWritsCompanion.GearCraft.Stop(L.DONE_ALL_ITEMS_CRAFTED)
  end
end

local function AfterCraftEvent(current)
  if not run or run.current ~= current then return end
  -- The station may still be busy right after the event: look again shortly.
  if IsPerformingCraftProcess() then
    zo_callLater(function() AfterCraftEvent(current) end, POLL_MS)
    return
  end
  if current.phase == "craft" then
    AfterCraft()
    return
  end
  -- Improvement: go on once the item shows the new quality; never improve again on a stale reading.
  local slot = FindById(current.id)
  if slot and GetItemFunctionalQuality(BAG_BACKPACK, slot) == current.qualityBefore then
    if current.waited < SETTLE_LIMIT_MS then
      current.waited = current.waited + POLL_MS
      zo_callLater(function() AfterCraftEvent(current) end, POLL_MS)
    else
      SkipCurrent(L.PROBLEM_IMPROVEMENT_NOT_SHOWN)
    end
    return
  end
  Improve()
end

local function OnCraftCompleted(_, craftSkill)
  if run and run.current and craftSkill == run.craftType then
    AfterCraftEvent(run.current)
  end
end

-- The crafted item as it lands in the backpack (new items only, see Start).
local function OnSlotUpdate(_, _, slot)
  local current = run and run.current
  if not (current and current.phase == "craft") or current.newId then return end
  local link = GetItemLink(BAG_BACKPACK, slot, LINK_STYLE_DEFAULT)
  if MasterWritsCompanion.Gear.IsWritGrade(link) and MasterWritsCompanion.Gear.LinkKey(link, 0) == current.wanted then
    current.newId = Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))
  end
end

local function OnCraftFailed(_, result)
  Log("Craft failed: result %s, current %s, phase %s", tostring(result),
    run and run.current and run.current.group.name or "-", run and run.current and run.current.phase or "-")
  MasterWritsCompanion.GearCraft.Stop(L.CRAFTING_FAILED, GetString("SI_TRADESKILLRESULT", result))
end

local function OnStationClosed()
  MasterWritsCompanion.GearCraft.Stop(L.STATION_CLOSED)
end

-- Hard cap per writ group for a run: never more items than the queued writs still need.
local function Limits(writType)
  local limit, total, groups, readyKeys = {}, 0, {}, {}
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    table.insert(groups, group)
    if group.indexKey then readyKeys[group.indexKey] = true end
    if group.type == writType and not group.problem and not group.event then
      local left = math.max(0, group.selectedCount - (group.have or 0))
      limit[group.key] = left
      total = total + left
    end
  end
  return limit, total, groups, readyKeys
end

-- Whether this gear station has gear of queued writs to make (after its holiday furnishings, Craft.lua).
function MasterWritsCompanion.GearCraft.HasWork()
  local writType = MasterWritsCompanion.GearCraft.StationWritType()
  return writType ~= nil and select(2, Limits(writType)) > 0
end

-- carried: skipped notes of the holiday furnishings made just before at this station, reported with the gear's.
function MasterWritsCompanion.GearCraft.Start(carried)
  if run then
    MasterWritsCompanion.Print(L.ALREADY_CRAFTING)
    return
  end
  local writType = MasterWritsCompanion.GearCraft.StationWritType()
  if not writType then return end

  -- The plan is built once here: what is made is counted in run.made, so it isn't rebuilt before every item.
  local limit, total, groups, readyKeys = Limits(writType)
  if total == 0 then
    MasterWritsCompanion.Print(L.NOTHING_TO_CRAFT)
    return
  end
  Log("Start at %s: %d items, consolidated %s, active set %s, %d tempers for a sure gold step", writType, total,
    tostring(IsConsolidatedStation()),
    IsConsolidatedStation() and tostring(GetActiveConsolidatedSmithingItemSetId()) or "-",
    MasterWritsCompanion.Gear.BoostersForStep(writType, 4))
  if not MasterWritsCompanion.Activity.Begin(L.ACTIVITY_CRAFTING, total,
      function() MasterWritsCompanion.GearCraft.Stop(L.CRAFTING_STOPPED) end, true) then return end
  run = {
    writType = writType, craftType = GetCraftingInteractionType(), limit = limit, made = {}, skipped = {},
    done = 0, groups = groups, readyKeys = readyKeys,
  }
  for i, text in ipairs(carried or {}) do
    run.skipped["carried:" .. i] = text
  end
  table.sort(groups, MasterWritsCompanion.CraftOrder)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_FAILED, OnCraftFailed)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_END_CRAFTING_STATION_INTERACT, OnStationClosed)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
  EVENT_MANAGER:AddFilterForEvent(EVENT_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK,
    REGISTER_FILTER_IS_NEW_ITEM, true)
  NextStep()
end
