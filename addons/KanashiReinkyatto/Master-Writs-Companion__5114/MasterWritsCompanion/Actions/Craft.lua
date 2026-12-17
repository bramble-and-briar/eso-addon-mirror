local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Craft = {}

local EVENT_NS = MasterWritsCompanion.name .. "Craft"
-- Inventory counts lag the craft event: the result is polled every POLL_MS for up to SETTLE_LIMIT_MS.
local POLL_MS = 50
local SETTLE_LIMIT_MS = 4000
local WRIT_TYPE_BY_STATION = {
  [CRAFTING_TYPE_PROVISIONING] = "provisioning",
  [CRAFTING_TYPE_ALCHEMY] = "alchemy",
  [CRAFTING_TYPE_ENCHANTING] = "enchanting",
}

-- Only exists while crafting; nothing here is persisted.
local run = nil

local function StationWritType()
  return WRIT_TYPE_BY_STATION[GetCraftingInteractionType()]
end

-- The station's craft, gear stations included (they make holiday furnishings here).
local function StationCraft()
  return StationWritType() or MasterWritsCompanion.GearCraft.StationWritType()
end

-- Made from a recipe (CraftProvisionerItem): food, and holiday writs' food or furnishings at any station.
local function FromRecipe(group)
  return group.type == "provisioning" or (group.event ~= nil and group.type ~= "alchemy")
end

-- Crafted in a run for this craft; at a gear station only holiday furnishings are (gear itself is GearCraft's).
local function Craftable(group, writType, eventOnly)
  if group.type ~= writType then return false end
  return not eventOnly or group.event ~= nil
end

function MasterWritsCompanion.Craft.Stop(fmt, ...)
  if not run then return end
  run = nil
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_CRAFT_COMPLETED)
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_CRAFT_FAILED)
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_END_CRAFTING_STATION_INTERACT)
  local message = fmt and string.format(fmt, ...)
  MasterWritsCompanion.Activity.End(message)
  MasterWritsCompanion.Activity.Notify(message)
end

local function CountResult(group)
  if FromRecipe(group) then
    return (MasterWritsCompanion.Plan.CountItem(group.recipe.resultItemId))
  elseif group.type == "enchanting" then
    return MasterWritsCompanion.Enchanting.CountResults(group)
  end
  return MasterWritsCompanion.Alchemy.CountResults(group)
end

local function BackpackRoom(group)
  -- Crafting may fill the bag to the last slot; only withdrawing and opening containers keep slots free.
  local freeSlots = GetNumBagFreeSlots(BAG_BACKPACK)
  local room = freeSlots * (group.recipe.stackSize or MasterWritsCompanion.Plan.FOOD_STACK_SIZE)
  if FromRecipe(group) then
    room = room + MasterWritsCompanion.Plan.PartialStackRoom(group.recipe.resultItemId)
  end
  return room
end

local function MaxByIngredients(group)
  local max = math.huge
  for i, ingredient in ipairs(group.recipe.ingredients) do
    max = math.min(max, math.floor(group.ingredients[i].have / ingredient.quantity))
  end
  return max
end

-- Crafts cut down to what finishes whole writs: items that complete none would only use materials up (4 writs
-- wanting 12 each, materials for 8: nothing is crafted). Whatever the limit: materials, what is in the bag, its room.
local function WholeWritCrafts(group, crafts)
  local perWrit, yield = group.perWrit, group.recipe.yield
  if not perWrit or perWrit <= 0 or not yield or yield <= 0 then return crafts end
  local writs = math.min(group.selectedCount, math.floor((group.have + crafts * yield) / perWrit))
  return math.min(crafts, math.max(0, math.ceil((writs * perWrit - group.have) / yield)))
end

-- Crafting can only use materials from the craft bag or the backpack, never the bank.
local function CraftSlot(itemId)
  local craftBagCount = GetSlotStackSize(BAG_VIRTUAL, itemId)
  if craftBagCount > 0 then
    return BAG_VIRTUAL, itemId, craftBagCount
  end
  local bestSlot, bestCount
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if GetItemId(BAG_BACKPACK, slot) == itemId then
      local count = GetSlotStackSize(BAG_BACKPACK, slot)
      if not bestCount or count > bestCount then
        bestSlot, bestCount = slot, count
      end
    end
  end
  if bestSlot then
    return BAG_BACKPACK, bestSlot, bestCount
  end
end

-- The planned reagents; with replacing allowed (Plan.MayReplaceReagents) then the other combinations, cheapest
-- first, never with Keep materials: the first whose stacks in the bag or craft bag finish a whole writ. The
-- reagent table decides (no trait knowledge, no station preview). Returns slots (solvent first) and craft count,
-- or nil and why.
local function AlchemySlots(group, amount)
  local planned = {}
  for i = 2, #group.recipe.ingredients do
    table.insert(planned, group.recipe.ingredients[i].itemId)
  end
  local combos, leftOut = { planned }, false
  local mayReplace = MasterWritsCompanion.Plan.MayReplaceReagents()
  if mayReplace then
    for _, entry in ipairs(MasterWritsCompanion.Plan.RankCombos(MasterWritsCompanion.Alchemy.UsableCombos(group.effectKey), amount)) do
      if entry.kept then leftOut = true else table.insert(combos, entry.combo) end
    end
  end
  local function Missing(itemId)
    return string.format(L.IN_BAG_OR_CRAFT_BAG, MasterWritsCompanion.ItemName(MasterWritsCompanion.LinkFromItemId(itemId)))
  end
  local solventId = MasterWritsCompanion.Alchemy.SolventItemId(group.isPoison)
  local solventBag, solventSlot, solventCount = CraftSlot(solventId)
  if not solventBag or WholeWritCrafts(group, solventCount) == 0 then return nil, Missing(solventId) end
  local firstMissing
  for _, combo in ipairs(combos) do
    local slots, count = { { solventBag, solventSlot } }, solventCount
    for _, itemId in ipairs(combo) do
      local bag, slot, stack = CraftSlot(itemId)
      if not bag or WholeWritCrafts(group, stack) == 0 then
        firstMissing = firstMissing or itemId
        slots = nil
        break
      end
      table.insert(slots, { bag, slot })
      count = math.min(count, stack)
    end
    if slots then
      -- What is really crafted with: the session history follows it.
      MasterWritsCompanion.sv.alchemyCrafted = MasterWritsCompanion.sv.alchemyCrafted or {}
      MasterWritsCompanion.sv.alchemyCrafted[group.key] = combo
      return slots, math.min(amount, WholeWritCrafts(group, count))
    end
  end
  if not mayReplace then return nil, Missing(firstMissing) end
  -- Keep materials are named only when leaving their reagents out ruled something out.
  return nil, leftOut and string.format(L.PROBLEM_NO_REAGENTS_WITHOUT_KEPT, group.name) or L.PROBLEM_NO_EXACT_POTION
end

-- Returns how many crafts were requested, or 0 and why not; a third value true means only this writ is
-- ruled out (the station's preview disagrees) and the others can still be crafted.
local function StartCraft(group, amount)
  if FromRecipe(group) then
    -- Only the bag and the craft bag count at a station (the plan counts the bank too): as many crafts as those cover.
    for _, ingredient in ipairs(group.recipe.ingredients) do
      local backpack, _, craftBag = GetItemLinkStacks(ingredient.link)
      amount = WholeWritCrafts(group, math.min(amount, math.floor((backpack + craftBag) / ingredient.quantity)))
      if amount == 0 then
        return 0, MasterWritsCompanion.ItemName(ingredient.link)
      end
    end
    CraftProvisionerItem(group.recipe.listIndex, group.recipe.recipeIndex, amount)
    return amount
  end
  if group.type == "alchemy" then
    local ordered, allowed = AlchemySlots(group, amount)
    if not ordered then
      return 0, allowed, true
    end
    local solvent, r1, r2, r3 = ordered[1], ordered[2], ordered[3], ordered[4] or {}
    CraftAlchemyItem(solvent[1], solvent[2], r1[1], r1[2], r2[1], r2[2], r3[1], r3[2], allowed)
    return allowed
  end
  local slots = {}
  for _, ingredient in ipairs(group.recipe.ingredients) do
    local bag, slot, count = CraftSlot(ingredient.itemId)
    if not bag then
      return 0, MasterWritsCompanion.ItemName(ingredient.link)
    end
    amount = math.min(amount, count)
    table.insert(slots, { bag, slot })
  end
  local potency, essence, aspect = slots[1], slots[2], slots[3]
  -- The runes decide the glyph; the station's preview confirms it is the writ's (kind, quality, level).
  local preview = GetEnchantingResultingItemLink(potency[1], potency[2], essence[1], essence[2], aspect[1], aspect[2])
  if preview and preview ~= "" then
    local key = MasterWritsCompanion.Enchanting.IndexKey(GetItemLinkItemId(preview), GetItemLinkFunctionalQuality(preview),
      GetItemLinkRequiredChampionPoints(preview))
    if key ~= group.indexKey then
      return 0, string.format(L.PROBLEM_WRONG_GLYPH, MasterWritsCompanion.ItemName(preview)), true
    end
  end
  CraftEnchantingItem(potency[1], potency[2], essence[1], essence[2], aspect[1], aspect[2], amount)
  return amount
end

-- What an alchemy craft made instead of the writ's potion, saved (alchemyMismatch) to check reagent data.
function MasterWritsCompanion.Craft.RecordAlchemyMismatch(group, before)
  local reagents = {}
  for _, ingredient in ipairs(group.recipe.ingredients) do
    local effects = MasterWritsCompanion.Alchemy.ReagentEffects(ingredient.itemId)
    table.insert(reagents, string.format("%d %s {%s}", ingredient.itemId, MasterWritsCompanion.ItemName(ingredient.link),
      effects and table.concat(effects, ",") or "solvent"))
  end
  local gained = {}
  for key, entry in pairs(MasterWritsCompanion.Alchemy.PotionIndex()) do
    local was = before[key]
    local delta = entry.bag + entry.bank - (was and (was.bag + was.bank) or 0)
    if delta > 0 then
      table.insert(gained, string.format("%s +%d", key, delta))
    end
  end
  MasterWritsCompanion.Log("Alchemy mismatch: %s, expected %s, reagents %s, gained %s", group.link, tostring(group.effectKey),
    table.concat(reagents, "; "), #gained > 0 and table.concat(gained, "; ") or "nothing")
  MasterWritsCompanion.sv.alchemyMismatch = {
    writ = group.link, name = group.name, writFields = table.concat(group.writs[1].fields, ":"),
    expectedKey = group.effectKey, reagents = reagents, gained = gained,
  }
end

local function Finish()
  local names = {}
  for _, name in pairs(run.skipped) do
    table.insert(names, name)
  end
  -- The run's cap reached while the plan still wants crafts: said as it is, never "everything is crafted".
  local left = {}
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    if Craftable(group, run.writType, run.eventOnly) and group.recipe and group.recipe.known and group.crafts > 0
        and not run.skipped[group.key] then
      table.insert(left, string.format(L.MORE_CRAFTS, group.name, group.crafts))
      MasterWritsCompanion.Log("Craft: after the run %s still needs %d crafts, have %s of %s", group.name, group.crafts,
        tostring(group.have), tostring(group.required))
    end
  end
  if #left > 0 then
    MasterWritsCompanion.Craft.Stop(L.STOPPED_RUN_LIMIT, table.concat(left, "; "))
  elseif run.eventOnly and MasterWritsCompanion.GearCraft.HasWork() then
    -- Holiday furnishings at a gear station first; the station's gear follows in the same run.
    MasterWritsCompanion.Activity.Succeed()
    MasterWritsCompanion.Craft.Stop()
    zo_callLater(function() MasterWritsCompanion.GearCraft.Start(names) end, 200)
  elseif #names > 0 then
    MasterWritsCompanion.Activity.Succeed(true)
    MasterWritsCompanion.Craft.Stop(L.DONE_SKIPPED, table.concat(names, "; "))
  else
    MasterWritsCompanion.Activity.Succeed()
    MasterWritsCompanion.Craft.Stop(L.DONE_ALL_CRAFTED)
  end
end

local function NextStep()
  if not run then return end
  if StationCraft() ~= run.writType then
    MasterWritsCompanion.Craft.Stop(L.STATION_CLOSED)
    return
  end

  local groups = {}
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    table.insert(groups, group)
  end
  table.sort(groups, MasterWritsCompanion.CraftOrder)
  for _, group in ipairs(groups) do
    local recipe = group.recipe
    local allowed = run.total - run.done
    if Craftable(group, run.writType, run.eventOnly) and recipe and recipe.known and group.crafts > 0 and allowed > 0
        and not run.skipped[group.key] then
      -- Alchemy may switch to another reagent combination at the station, so its stacks limit it there.
      local byIngredients = group.type == "alchemy" and math.huge or MaxByIngredients(group)
      if FromRecipe(group) then byIngredients = WholeWritCrafts(group, byIngredients) end
      if group.kept then
        -- Keep materials is a veto: writs that would spend them are never crafted.
        run.skipped[group.key] = string.format(L.SKIP_SPENDS_KEPT, group.name)
      elseif byIngredients == 0 then
        run.skipped[group.key] = string.format(L.SKIP_MISSING_MATERIALS, group.name)
      else
        local fit = math.floor(BackpackRoom(group) / recipe.yield)
        if WholeWritCrafts(group, math.min(group.crafts, fit)) == 0 then
          MasterWritsCompanion.Craft.Stop(L.BAG_FULL_CRAFT)
          return
        end
        local before = CountResult(group)
        local potionsBefore = group.type == "alchemy" and MasterWritsCompanion.Alchemy.PotionIndex() or nil
        local amount = WholeWritCrafts(group, math.min(group.crafts, allowed, byIngredients, fit))
        -- The run's cap leaves less than a writ: told at the end.
        if amount == 0 then break end
        local crafted, missing, skipOnly = StartCraft(group, amount)
        if crafted == 0 and skipOnly then
          -- The station's preview rules this writ out: the other writs still get crafted.
          run.skipped[group.key] = string.format("%s (%s)", group.name, missing)
        elseif crafted == 0 then
          -- A material outside the bag and craft bag (bank items can't be used) sets only this writ aside.
          run.skipped[group.key] = string.format(L.SKIP_MUST_BE_IN_BAG, group.name, missing)
        else
          run.current = { group = group, amount = crafted, before = before, potionsBefore = potionsBefore }
          MasterWritsCompanion.Activity.Progress(run.done, string.format(L.CRAFTING_COUNT, group.itemName or group.name, crafted))
          -- The list catches up after the craft starts; only the station's crafts are recomputed.
          zo_callLater(function() MasterWritsCompanion.UI.Refresh(true) end, 100)
          return
        end
      end
    end
  end

  Finish()
end

local function Verify()
  if not run or not run.current then return end
  local current = run.current
  if IsPerformingCraftProcess() then
    zo_callLater(function() if run and run.current == current then Verify() end end, POLL_MS)
    return
  end
  local group = current.group
  local gained = CountResult(group) - current.before
  local expected = current.amount * group.recipe.yield
  current.waited = (current.waited or 0)
  if gained < expected and current.waited < SETTLE_LIMIT_MS then
    current.waited = current.waited + POLL_MS
    zo_callLater(function() if run and run.current == current then Verify() end end, POLL_MS)
    return
  end
  run.current = nil

  run.crafted[group.key] = (run.crafted[group.key] or 0) + current.amount
  run.done = run.done + current.amount
  MasterWritsCompanion.Activity.Progress(run.done)

  if gained ~= expected then
    -- Only this writ is set aside (its details are kept for checking); the others are still crafted.
    if current.potionsBefore then
      MasterWritsCompanion.Craft.RecordAlchemyMismatch(group, current.potionsBefore)
    end
    run.skipped[group.key] = string.format(L.SKIP_WRONG_COUNT, group.name,
      expected, gained)
  end
  NextStep()
end

local function OnCraftCompleted(_, craftSkill)
  if run and run.current and craftSkill == run.craftSkill then
    Verify()
  end
end

local function OnCraftFailed(_, result)
  MasterWritsCompanion.Craft.Stop(L.CRAFTING_FAILED, GetString("SI_TRADESKILLRESULT", result))
end

local function OnStationClosed()
  MasterWritsCompanion.Craft.Stop(L.STATION_CLOSED)
end

function MasterWritsCompanion.Craft.Start()
  if run then
    MasterWritsCompanion.Print(L.ALREADY_CRAFTING)
    return
  end
  -- At a gear station: holiday furnishings first when there are any to make, else gear.
  local writType, eventOnly = StationWritType(), false
  local gearType = MasterWritsCompanion.GearCraft.StationWritType()
  if gearType then
    local furnishings = false
    for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
      if Craftable(group, gearType, true) and group.recipe and group.recipe.known and group.crafts > 0 then
        furnishings = true
      end
    end
    if not furnishings then
      MasterWritsCompanion.GearCraft.Start()
      return
    end
    writType, eventOnly = gearType, true
  end
  if not writType then
    MasterWritsCompanion.Print(L.OPEN_STATION_FIRST)
    return
  end

  -- Hard cap for the whole run (the plan's count at the start) against endless crafting if counting goes wrong.
  local total = 0
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    if Craftable(group, writType, eventOnly) and group.recipe and group.recipe.known and group.crafts > 0 then
      total = total + group.crafts
    end
  end
  if total == 0 then
    MasterWritsCompanion.Print(L.NOTHING_TO_CRAFT)
    return
  end
  if not MasterWritsCompanion.Activity.Begin(L.ACTIVITY_CRAFTING, total, function() MasterWritsCompanion.Craft.Stop(L.CRAFTING_STOPPED) end, true) then return end
  run = { writType = writType, eventOnly = eventOnly, craftSkill = GetCraftingInteractionType(), crafted = {},
    total = total, skipped = {}, done = 0 }

  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_COMPLETED, OnCraftCompleted)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CRAFT_FAILED, OnCraftFailed)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_END_CRAFTING_STATION_INTERACT, OnStationClosed)
  NextStep()
end
