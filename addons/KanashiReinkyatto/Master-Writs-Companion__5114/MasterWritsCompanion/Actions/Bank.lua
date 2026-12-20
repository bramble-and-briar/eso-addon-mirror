local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Bank = {}

local EVENT_NS = MasterWritsCompanion.name .. "Bank"
local POLL_MS = 50
local MOVE_TIMEOUT_MS = 3000
-- A completely full backpack blocks quest turn-in, so withdrawals always leave this many slots free.
local FREE_SLOT_RESERVE = MasterWritsCompanion.BAG_RESERVE
local BANK_BAGS = { BAG_BANK, BAG_SUBSCRIBER_BANK }
local ALL_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }

-- The bag of the currently open bank UI: BAG_BANK for the player's bank, a house bank bag for a storage chest.
local openBag = nil
local queue, stats = nil, nil

local function IsPlayerBankOpen()
  return openBag == BAG_BANK
end

local function IsHouseChestOpen()
  return openBag ~= nil and IsHouseBankBag(openBag)
end

local function RequestMove(sourceBag, sourceSlot, destBag, destSlot, count)
  if IsProtectedFunction("RequestMoveItem") then
    CallSecureProtected("RequestMoveItem", sourceBag, sourceSlot, destBag, destSlot, count)
  else
    RequestMoveItem(sourceBag, sourceSlot, destBag, destSlot, count)
  end
end

local function DestBags(toBank)
  if not toBank then return { BAG_BACKPACK } end
  if IsHouseChestOpen() then return { openBag } end
  if IsESOPlusSubscriber() then return BANK_BAGS end
  return { BAG_BANK }
end

local function Stacks(spec, bags)
  local stacks = {}
  for _, bag in ipairs(bags) do
    for slot = 0, GetBagSize(bag) - 1 do
      if spec.matches(bag, slot) then
        table.insert(stacks, { bag = bag, slot = slot, count = GetSlotStackSize(bag, slot) })
      end
    end
  end
  return stacks
end

local function Total(stacks)
  local total = 0
  for _, stack in ipairs(stacks) do
    total = total + stack.count
  end
  return total
end

-- Only fully stack-compatible items (same instance id) are merged; otherwise an empty slot is used.
local function FindDestination(instanceId, destBags)
  for _, bag in ipairs(destBags) do
    for slot = 0, GetBagSize(bag) - 1 do
      if GetItemInstanceId(bag, slot) == instanceId then
        local stack, maxStack = GetSlotStackSize(bag, slot)
        if stack < maxStack then
          return bag, slot, maxStack - stack
        end
      end
    end
  end
  for _, bag in ipairs(destBags) do
    local slot = FindFirstEmptySlotInBag(bag)
    if slot then
      return bag, slot, math.huge
    end
  end
end

local function AddMove(moves, bag, slot, count, isWrit, toBank)
  table.insert(moves, {
    bag = bag, slot = slot, count = count, isWrit = isWrit, toBank = toBank,
    instanceId = GetItemInstanceId(bag, slot), destBags = DestBags(toBank),
  })
end

local function Finish(message)
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
  queue, stats = nil, nil
  MasterWritsCompanion.Activity.End(message)
  MasterWritsCompanion.Activity.Notify(message)
  MasterWritsCompanion.UI.Refresh("view")
end

-- What was moved (writs, item stacks) and the bag's free slots before and after.
local function Summary()
  local text = string.format(L.MOVED_WRITS, stats.writs)
  if stats.items > 0 then
    text = text .. string.format(L.MOVED_ITEMS, stats.items, stats.stacks)
  end
  return string.format(L.MOVED_SUMMARY, text, stats.freeBefore, GetNumBagFreeSlots(BAG_BACKPACK))
end

local function Step()
  local move = queue[1]
  if not move then
    MasterWritsCompanion.Activity.Succeed()
    Finish(Summary())
    return
  end
  if not openBag then
    Finish(L.BANK_CLOSED_STOPPED .. Summary())
    return
  end

  local sourceCount = GetSlotStackSize(move.bag, move.slot)
  if sourceCount == 0 or GetItemInstanceId(move.bag, move.slot) ~= move.instanceId then
    table.remove(queue, 1)
    Step()
    return
  end

  local destBag, destSlot, room = FindDestination(move.instanceId, move.destBags)
  if not destBag then
    Finish((move.toBank and L.STORAGE_FULL_STOPPED or L.BAG_FULL_STOPPED)
      .. Summary())
    return
  end

  local count = math.min(move.count, sourceCount, room)
  move.count = move.count - count
  if move.count <= 0 then
    table.remove(queue, 1)
  end

  local expected = sourceCount - count
  local started = GetGameTimeMilliseconds()
  RequestMove(move.bag, move.slot, destBag, destSlot, count)
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS, POLL_MS, function()
    if GetSlotStackSize(move.bag, move.slot) <= expected then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
      if move.isWrit then
        stats.writs = stats.writs + 1
      else
        stats.items = stats.items + count
        -- One stack per source slot, however many moves it took.
        if not move.counted then
          move.counted = true
          stats.stacks = stats.stacks + 1
        end
      end
      MasterWritsCompanion.Activity.Progress(stats.total - #queue,
        string.format(L.MOVING_PROGRESS, stats.writs, stats.items))
      Step()
    elseif not openBag then
      -- Bank closed mid-move: reported at once.
      Finish(L.BANK_CLOSED_STOPPED .. Summary())
    elseif GetGameTimeMilliseconds() - started > MOVE_TIMEOUT_MS then
      Finish(L.MOVE_NOT_CONFIRMED)
    end
  end)
end

-- emptyMessage: printed when there is nothing to move (nil for a quiet automatic run).
local function Start(moves, emptyMessage)
  if #moves == 0 then
    if emptyMessage then MasterWritsCompanion.Print("%s", emptyMessage) end
    return
  end
  if not MasterWritsCompanion.Activity.Begin(L.ACTIVITY_MOVING, #moves, function() Finish(L.MOVING_STOPPED .. Summary()) end) then return end
  queue, stats = moves, { writs = 0, items = 0, stacks = 0, total = #moves,
    freeBefore = GetNumBagFreeSlots(BAG_BACKPACK) }
  Step()
end

local function CanMove(needHouseChest)
  if queue then
    MasterWritsCompanion.Print(L.ALREADY_MOVING)
    return false
  end
  if needHouseChest and not IsHouseChestOpen() then
    MasterWritsCompanion.Print(L.OPEN_HOUSE_CHEST)
    return false
  end
  if not needHouseChest and not IsPlayerBankOpen() then
    MasterWritsCompanion.Print(L.OPEN_BANK_FIRST)
    return false
  end
  return true
end

local function ExcludedWrits(bags)
  local writs = {}
  for _, writ in ipairs(MasterWritsCompanion.Writs.Scan(bags)) do
    if MasterWritsCompanion.Session.IsExcluded(writ.uid) then
      table.insert(writs, writ)
    end
  end
  return writs
end

function MasterWritsCompanion.Bank.WithdrawExcluded()
  if not CanMove(false) then return end
  local free = GetNumBagFreeSlots(BAG_BACKPACK) - FREE_SLOT_RESERVE
  local moves = {}
  for _, writ in ipairs(ExcludedWrits(BANK_BAGS)) do
    if #moves >= free then break end
    AddMove(moves, writ.bag, writ.slot, 1, true, false)
  end
  Start(moves, string.format(L.NOTHING_WITHDRAW_MARKED, FREE_SLOT_RESERVE))
end

-- The sealed writs chosen on the Sealed tab that the bag lacks, split off the bank's stacks: what can be opened
-- afterwards (Sealed.Scan works it out). The choice stays, so Open opens them once the bank is closed.
function MasterWritsCompanion.Bank.WithdrawSealed()
  if not CanMove(false) then return end
  local left = {}
  for _, row in ipairs(MasterWritsCompanion.Sealed.Scan()) do
    if row.withdraw > 0 then left[row.itemId] = row.withdraw end
  end
  local moves = {}
  for _, bag in ipairs(BANK_BAGS) do
    for slot = 0, GetBagSize(bag) - 1 do
      local id = GetItemId(bag, slot)
      if (left[id] or 0) > 0 and MasterWritsCompanion.Sealed.IsSealedSlot(bag, slot) then
        local take = math.min(left[id], GetSlotStackSize(bag, slot))
        left[id] = left[id] - take
        AddMove(moves, bag, slot, take, false, false)
      end
    end
  end
  Start(moves, L.NOTHING_WITHDRAW_SEALED)
end

-- Every master writ in the backpack, of any craft: opened ones and sealed ones (whole stacks).
function MasterWritsCompanion.Bank.DepositWrits()
  if not CanMove(false) then return end
  local moves = {}
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if GetItemType(BAG_BACKPACK, slot) == ITEMTYPE_MASTER_WRIT then
      AddMove(moves, BAG_BACKPACK, slot, 1, true, true)
    elseif MasterWritsCompanion.Sealed.IsSealedSlot(BAG_BACKPACK, slot) then
      AddMove(moves, BAG_BACKPACK, slot, GetSlotStackSize(BAG_BACKPACK, slot), false, true)
    end
  end
  Start(moves, L.NO_MASTER_WRITS_IN_BAG)
end

function MasterWritsCompanion.Bank.StoreExcludedInChest()
  if not CanMove(true) then return end
  local moves = {}
  for _, writ in ipairs(ExcludedWrits({ BAG_BACKPACK })) do
    AddMove(moves, writ.bag, writ.slot, 1, true, true)
  end
  Start(moves, L.NO_MARKED_IN_BAG)
end

-- How to recognise a group's crafted items, how many one writ takes, and the item id when stacks merge by id.
local function ResultSpec(group)
  -- Food and holiday writs' food or furnishings: the item by id, as many as the writ wants.
  if group.type == "provisioning" or (group.event and group.type ~= "alchemy") then
    local writ = group.writs[1]
    local itemId = writ and writ.foodItemId
    if not itemId then return nil end
    return {
      key = "food:" .. itemId,
      matches = function(bag, slot) return GetItemId(bag, slot) == itemId and MasterWritsCompanion.IsMine(bag, slot) end,
      perWrit = writ.eventCount or MasterWritsCompanion.Plan.ITEMS_PER_PROVISIONING_WRIT,
      itemId = itemId,
    }
  elseif group.type == "alchemy" then
    local key = MasterWritsCompanion.Alchemy.IndexKey(group.isPoison, group.effectKey)
    return {
      key = key,
      matches = function(bag, slot) return MasterWritsCompanion.Alchemy.SlotIndexKey(bag, slot) == key end,
      perWrit = MasterWritsCompanion.Alchemy.ITEMS_PER_WRIT,
    }
  elseif group.type == "enchanting" and group.indexKey then
    local key = group.indexKey
    return {
      key = key,
      matches = function(bag, slot) return MasterWritsCompanion.Enchanting.SlotIndexKey(bag, slot) == key end,
      perWrit = MasterWritsCompanion.Enchanting.ITEMS_PER_WRIT,
      stackSize = MasterWritsCompanion.Enchanting.STACK_SIZE,
    }
  elseif group.indexKey then
    local key = group.indexKey
    return {
      key = key,
      matches = function(bag, slot) return MasterWritsCompanion.Gear.SlotIndexKey(bag, slot) == key end,
      perWrit = MasterWritsCompanion.Gear.ITEMS_PER_WRIT,
      stackSize = MasterWritsCompanion.Gear.STACK_SIZE,
    }
  end
end

-- Groups handing in the same item share its stacks, so bank moves are per item. Unrecognised items stay
-- per group.
local function Families(groups)
  local byKey, families = {}, {}
  for _, group in ipairs(groups) do
    local spec = ResultSpec(group)
    local key = spec and spec.key or ("writ:" .. group.key)
    local family = byKey[key]
    if not family then
      family = { spec = spec, keys = {}, active = 0, type = group.type, typeOrder = group.typeOrder, event = group.event }
      byKey[key] = family
      table.insert(families, family)
    end
    family.keys[group.key] = true
    family.active = family.active + (group.activeCount or 0)
  end
  return families
end

-- Queued writs of these group keys: how many are in the bag, and the ones in the bank.
local function QueuedWrits(writs, keys)
  local inBag, inBank = 0, {}
  for _, writ in ipairs(writs) do
    if keys[writ.key] and not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
      if writ.bag == BAG_BACKPACK then
        inBag = inBag + 1
      else
        table.insert(inBank, writ)
      end
    end
  end
  return inBag, inBank
end

local function KeySet(groups)
  local keys = {}
  for _, group in ipairs(groups) do
    keys[group.key] = true
  end
  return keys
end

-- Moves crafted items out of the bag, except the given number kept back (from the smallest stacks first,
-- so the kept items stay together).
local function DepositItems(moves, spec, keep)
  local stacks = Stacks(spec, { BAG_BACKPACK })
  table.sort(stacks, function(a, b) return a.count < b.count end)
  local extra = Total(stacks) - keep
  for _, stack in ipairs(stacks) do
    if extra <= 0 then break end
    local take = math.min(stack.count, extra)
    AddMove(moves, stack.bag, stack.slot, take, false, true)
    extra = extra - take
  end
end

-- Moves every writ of these groups from the backpack to the bank, plus their crafted items, except the items
-- their active quests still need for handing in.
function MasterWritsCompanion.Bank.Deposit(groups)
  if not CanMove(false) then return end
  local moves, keys = {}, KeySet(groups)
  local bagWrits = MasterWritsCompanion.Writs.Scan({ BAG_BACKPACK })
  for _, writ in ipairs(bagWrits) do
    if keys[writ.key] then
      AddMove(moves, writ.bag, writ.slot, 1, true, true)
    end
  end
  -- Items stay for active quests and for queued writs of the same item that stay in the bag.
  local deposited = {}
  for _, family in ipairs(Families(groups)) do
    if family.spec then deposited[family.spec.key] = true end
  end
  for _, family in ipairs(Families(MasterWritsCompanion.Plan.Build().groups)) do
    if family.spec and deposited[family.spec.key] then
      local staying = {}
      for key in pairs(family.keys) do
        if not keys[key] then staying[key] = true end
      end
      local stayingInBag = QueuedWrits(bagWrits, staying)
      DepositItems(moves, family.spec, (family.active + stayingInBag) * family.spec.perWrit)
    end
  end
  Start(moves, L.NO_RECIPE_ITEMS_IN_BAG)
end

-- Takes as many selected writs as fit, reserving backpack room for all items needed to turn them in
-- (whether already crafted or not) and bringing along the crafted items that are in the bank.
local function PlanWithdrawFamily(moves, family, writs, free)
  local inBag, inBank = QueuedWrits(writs, family.keys)
  -- Active quests are handed in from the bag as well: their items count as needed there.
  inBag = inBag + family.active
  local spec = family.spec
  local takeWrits, takeItems = 0, 0
  if spec then
    local bankStacks = Stacks(spec, BANK_BAGS)
    local haveBag, haveBank = Total(Stacks(spec, { BAG_BACKPACK })), Total(bankStacks)
    local reservedSlots = 0
    for count = #inBank, 0, -1 do
      local missingInBag = math.max(0, (inBag + count) * spec.perWrit - haveBag)
      local slots = count + MasterWritsCompanion.Plan.SlotsFor(spec.itemId, missingInBag, spec.stackSize)
      if slots <= free then
        takeWrits, takeItems, reservedSlots = count, math.min(missingInBag, haveBank), slots
        break
      end
    end
    local remaining = takeItems
    for _, stack in ipairs(bankStacks) do
      if remaining <= 0 then break end
      local take = math.min(stack.count, remaining)
      AddMove(moves, stack.bag, stack.slot, take, false, false)
      remaining = remaining - take
    end
    free = free - reservedSlots
  else
    takeWrits = math.max(0, math.min(#inBank, free))
    free = free - takeWrits
  end

  for i = 1, takeWrits do
    AddMove(moves, inBank[i].bag, inBank[i].slot, 1, true, false)
  end
  return free
end

function MasterWritsCompanion.Bank.Withdraw(groups)
  if not CanMove(false) then return end
  local writs = MasterWritsCompanion.Writs.Scan(ALL_BAGS)
  local free = GetNumBagFreeSlots(BAG_BACKPACK) - FREE_SLOT_RESERVE
  local moves = {}
  for _, family in ipairs(Families(groups)) do
    free = PlanWithdrawFamily(moves, family, writs, free)
  end
  Start(moves, string.format(L.NOTHING_WITHDRAW_SELECTED, FREE_SLOT_RESERVE))
end

-- For turning in: only writs whose crafted items exist (in the bag or bank), with those items, as many as fit.
-- Taken round-robin by craft, so every turn-in batch can start one quest for each craft.
-- quiet: an automatic run (Autodelivery on opening the bank) says nothing when there is nothing to take.
function MasterWritsCompanion.Bank.WithdrawReady(quiet)
  if quiet and (queue or not IsPlayerBankOpen() or MasterWritsCompanion.Activity.Current()) then return end
  if not CanMove(false) then return end
  local writs = MasterWritsCompanion.Writs.Scan(ALL_BAGS)
  local free = GetNumBagFreeSlots(BAG_BACKPACK) - FREE_SLOT_RESERVE
  local plans = {}
  local candidates = {}
  -- Holiday writs (Event checkbox on) come too, but only with the bag space master writs leave: their quests
  -- start one at a time, so master writs go first.
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    if group.selectedCount > 0 and not group.problem and (not group.event or MasterWritsCompanion.sv.showEvent) then
      table.insert(candidates, group)
    end
  end
  for _, family in ipairs(Families(candidates)) do
    local spec = family.spec
    if spec then
      local inBag, inBank = QueuedWrits(writs, family.keys)
      inBag = inBag + family.active
      local bankStacks = Stacks(spec, BANK_BAGS)
      local haveBag, haveBank = Total(Stacks(spec, { BAG_BACKPACK })), Total(bankStacks)
      local ready = math.min(inBag + #inBank, math.floor((haveBag + haveBank) / spec.perWrit))
      local maxTake = math.max(0, math.min(#inBank, ready - inBag))
      -- Items that bag writs and active quests lack come back even when no writ is taken.
      local bagMissing = inBag * spec.perWrit - haveBag
      if maxTake > 0 or (bagMissing > 0 and haveBank > 0) then
        table.insert(plans, {
          type = family.type, typeOrder = family.typeOrder, spec = spec, inBag = inBag, inBank = inBank,
          -- Master writs first, then holiday writs, Imperial charity writs last (handed in elsewhere, see TurnIn).
          tier = not family.event and 0 or family.event == "imperial" and 2 or 1,
          bankStacks = bankStacks, haveBag = haveBag, haveBank = haveBank, maxTake = maxTake, take = 0, slots = 0,
          missing = 0,
        })
      end
    end
  end

  local function Cost(plan, count)
    local missing = math.max(0, (plan.inBag + count) * plan.spec.perWrit - plan.haveBag)
    return count + MasterWritsCompanion.Plan.SlotsFor(plan.spec.itemId, missing, plan.spec.stackSize), missing
  end
  table.sort(plans, function(a, b) return a.typeOrder < b.typeOrder end)
  -- First what the writs already in the bag (and active quests) lack, then new writs round-robin.
  for _, plan in ipairs(plans) do
    local slots, missing = Cost(plan, 0)
    if slots <= free then
      free = free - slots
      plan.slots, plan.missing = slots, missing
    end
  end
  -- One writ per craft per round; within a craft the one needing the fewest bag slots first. Master writs
  -- first, then holiday writs, Imperial charity writs last.
  local types = {}
  for _, plan in ipairs(plans) do
    if not types[plan.type] then
      types[plan.type] = true
      table.insert(types, plan.type)
    end
  end
  for tier = 0, 2 do
    local progress = true
    while progress do
      progress = false
      for _, craft in ipairs(types) do
        local best, bestSlots, bestMissing, bestExtra
        for _, plan in ipairs(plans) do
          if plan.type == craft and plan.tier == tier and plan.take < plan.maxTake then
            local slots, missing = Cost(plan, plan.take + 1)
            local extra = slots - plan.slots
            if extra <= free and (not best or extra < bestExtra) then
              best, bestSlots, bestMissing, bestExtra = plan, slots, missing, extra
            end
          end
        end
        if best then
          free = free - bestExtra
          best.take, best.slots, best.missing = best.take + 1, bestSlots, bestMissing
          progress = true
        end
      end
    end
  end

  local moves = {}
  for _, plan in ipairs(plans) do
    local remaining = math.min(plan.missing, plan.haveBank)
    for _, stack in ipairs(plan.bankStacks) do
      if remaining <= 0 then break end
      local take = math.min(stack.count, remaining)
      AddMove(moves, stack.bag, stack.slot, take, false, false)
      remaining = remaining - take
    end
    for i = 1, plan.take do
      AddMove(moves, plan.inBank[i].bag, plan.inBank[i].slot, 1, true, false)
    end
  end
  Start(moves, not quiet and string.format(L.NOTHING_WITHDRAW_READY, FREE_SLOT_RESERVE) or nil)
end

-- Crafted items in the bag beyond what the queued writs in the bag need (say, spare potions after turning in).
function MasterWritsCompanion.Bank.DepositLeftovers()
  if not CanMove(false) then return end
  local writs = MasterWritsCompanion.Writs.Scan({ BAG_BACKPACK })
  local moves = {}
  for _, family in ipairs(Families(MasterWritsCompanion.Plan.Build().groups)) do
    if family.spec then
      local inBag = QueuedWrits(writs, family.keys)
      DepositItems(moves, family.spec, (family.active + inBag) * family.spec.perWrit)
    end
  end
  Start(moves, L.NO_LEFTOVERS)
end

MasterWritsCompanion.Bank.IsPlayerBankOpen = IsPlayerBankOpen
MasterWritsCompanion.Bank.IsHouseChestOpen = IsHouseChestOpen

function MasterWritsCompanion.Bank.Init()
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_OPEN_BANK, function(_, bankBag)
    openBag = bankBag
    MasterWritsCompanion.UI.OnBankStateChanged()
  end)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CLOSE_BANK, function()
    openBag = nil
    MasterWritsCompanion.UI.OnBankStateChanged()
    -- A bank problem (bank or bag full...) shown in red is over once the bank is left; a moment later, so an
    -- operation stopped by the closing has ended first.
    zo_callLater(function() MasterWritsCompanion.Activity.DismissIf(L.ACTIVITY_MOVING) end, 200)
  end)
end
