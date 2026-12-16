local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
-- Open rewards: the containers a master or holiday writ gives when it is handed in (by this addon, another one
-- or the player) are opened right after, one at a time. Containers that were in the bag before are left alone:
-- only as many of a kind as the hand-in brought are opened.
MasterWritsCompanion.Rewards = {}

local EVENT_NS = MasterWritsCompanion.name .. "Rewards"
-- The game's events drive it (a container arrives, leaves the bag, a talk ends, a quest is added); the poll only
-- catches waits the game has no event for (combat, cooldown).
local POLL_MS = 250
-- After a writ's quest is done, its reward items may still be on their way.
local ARRIVAL_MS = 3000
-- A completion window left open (or closed without completing) stops counting new items after this.
local DIALOG_LIMIT_MS = 300000
-- One try: the container should be gone by then; then it is tried again, at most MAX_ATTEMPTS times.
local ATTEMPT_TIMEOUT_MS = 3000
local MAX_ATTEMPTS = 3

-- Item id -> how many of it are still to be opened.
local pending = {}
-- New items count as rewards until this time (0: not expecting any).
local expectUntil = 0
-- The quest's reward lists an item (seen in its completion window) that hasn't arrived yet.
local itemComing = false
-- When the last writ's quest was done, and when the containers now waiting were first waiting.
local questDoneAt, waitingSince = 0, 0
-- The next holiday quest waits for the rewards: for a listed item at most ITEM_WAIT_MS after the hand-in, for
-- containers that can't be opened yet at most HOLD_LIMIT_MS.
local ITEM_WAIT_MS = 1500
local HOLD_LIMIT_MS = 10000
-- The container being opened now: { itemId, before (count in the bag), usedAt, attempts }.
local opening = nil
local bagFullSaid = false

local function Now() return GetGameTimeMilliseconds() end

-- (Dolgubon's Lazy Writ Crafter's Loot container when received opens only daily writ boxes and a few event
-- ones: no clash. Should both try one container, whoever opens it first does; the other sees it gone.)
function MasterWritsCompanion.Rewards.IsOn()
  return MasterWritsCompanion.sv.openRewards == true
end

local function CountInBag(itemId)
  local count, slot = 0, nil
  for index = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if GetItemId(BAG_BACKPACK, index) == itemId then
      count = count + GetSlotStackSize(BAG_BACKPACK, index)
      slot = slot or index
    end
  end
  return count, slot
end

local function Stop()
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
  opening = nil
end

local function Drop(itemId)
  pending[itemId] = nil
  if opening and opening.itemId == itemId then opening = nil end
end

local function NextId()
  for itemId, count in pairs(pending) do
    if count > 0 then return itemId end
    pending[itemId] = nil
  end
end

-- The rewards of the writ just handed in go first: the next holiday quest waits (TurnIn). Not when they can't be
-- opened anyway (box off, bag full) or after waiting long enough.
function MasterWritsCompanion.Rewards.Busy()
  if not MasterWritsCompanion.Rewards.IsOn() then return false end
  local now = Now()
  if itemComing and expectUntil > 0 and now - questDoneAt < ITEM_WAIT_MS then return true end
  if not (opening or NextId()) then return false end
  return GetNumBagFreeSlots(BAG_BACKPACK) > 0 and now - waitingSince < HOLD_LIMIT_MS
end

-- Not while a holiday quest is being started (its offer window would come back), nor while a talk's window is
-- still on screen: after a hand-in at a holiday crate the game ends the interaction first, and a container used
-- then left the crate's window stuck (seen in game).
local function TalkWindowGone()
  local scene = SCENE_MANAGER:GetScene("interact")
  if scene and scene:GetState() ~= SCENE_HIDDEN then return false end
  return not IsInteractionUsingInteractCamera()
end

local function CanOpen()
  return not IsUnitInCombat("player") and not IsUnitSwimming("player") and not IsLooting()
    and GetInteractionType() == INTERACTION_NONE and TalkWindowGone()
    and not MasterWritsCompanion.Activity.Current()
    and not MasterWritsCompanion.TurnIn.StartingEventQuest()
end

local function Step()
  if not MasterWritsCompanion.Rewards.IsOn() then
    pending = {}
    Stop()
    return
  end
  if opening then
    local count = CountInBag(opening.itemId)
    if count < opening.before then
      MasterWritsCompanion.Log("Rewards: opened %d", opening.itemId)
      pending[opening.itemId] = (pending[opening.itemId] or 1) - 1
      opening = nil
    elseif Now() - opening.usedAt < ATTEMPT_TIMEOUT_MS then
      return
    elseif opening.attempts >= MAX_ATTEMPTS then
      MasterWritsCompanion.Log("Rewards: %d not opened after %d tries", opening.itemId, opening.attempts)
      Drop(opening.itemId)
    end
  end
  local itemId = opening and opening.itemId or NextId()
  if not itemId then
    Stop()
    return
  end
  if not CanOpen() then return end
  if GetNumBagFreeSlots(BAG_BACKPACK) == 0 then
    if not bagFullSaid then
      bagFullSaid = true
      MasterWritsCompanion.Print("%s", L.OPEN_REWARDS_BAG_FULL)
    end
    -- No polling meanwhile: a slot freed in the bag brings it back (OnSlotUpdate).
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
    return
  end
  bagFullSaid = false
  local count, slot = CountInBag(itemId)
  if not slot then
    Drop(itemId)
    return
  end
  local remain = GetItemCooldownInfo(BAG_BACKPACK, slot)
  if (remain or 0) > 0 or (GetSlotCooldownInfo(1) or 0) > 0 then return end
  opening = opening or { itemId = itemId, attempts = 0 }
  opening.before, opening.usedAt, opening.attempts = count, Now(), opening.attempts + 1
  -- What comes out of it is not a reward to open.
  expectUntil = 0
  local current = SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
  MasterWritsCompanion.Log("Rewards: using %d (try %d), scene %s", itemId, opening.attempts,
    tostring(current and current.name))
  if IsProtectedFunction("UseItem") then
    CallSecureProtected("UseItem", BAG_BACKPACK, slot)
  else
    UseItem(BAG_BACKPACK, slot)
  end
end

-- A step now (out of the event's own call) and the poll for waits without an event.
local function Kick()
  if not (opening or NextId()) then return end
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS, POLL_MS, Step)
  zo_callLater(Step, 0)
end

-- What the reward window lists besides gold and vouchers: an item is coming.
local function ListsItem(questIndex)
  local types = {}
  for i = 1, GetJournalQuestNumRewards(questIndex) do
    local rewardType = GetJournalQuestRewardInfo(questIndex, i)
    table.insert(types, tostring(rewardType))
    if rewardType ~= REWARD_TYPE_MONEY and rewardType ~= REWARD_TYPE_WRIT_VOUCHERS then
      MasterWritsCompanion.Log("Rewards: listed types %s", table.concat(types, ","))
      return true
    end
  end
  MasterWritsCompanion.Log("Rewards: listed types %s", table.concat(types, ","))
  return false
end

-- A writ's completion window opened (XpBonus knows it is one): what arrives from now on is its reward.
function MasterWritsCompanion.Rewards.Expect(questIndex)
  if not MasterWritsCompanion.Rewards.IsOn() then return end
  expectUntil = Now() + DIALOG_LIMIT_MS
  itemComing = questIndex ~= nil and ListsItem(questIndex)
end

-- Its quest is done: the reward comes now, or a moment later.
function MasterWritsCompanion.Rewards.QuestDone()
  if expectUntil == 0 then return end
  expectUntil = Now() + ARRIVAL_MS
  questDoneAt = Now()
end

local function IsContainer(bag, slot)
  local itemType, specialized = GetItemType(bag, slot)
  return itemType == ITEMTYPE_CONTAINER and specialized ~= SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE
end

local function OnSlotUpdate(_, bag, slot, _, _, reason, change)
  -- The container being opened left the bag: on to the next one (and the next holiday quest) at once.
  -- Something left the bag: the container being opened (on to the next one at once), or a slot freed for
  -- containers waiting on a full bag.
  if (change or 0) < 0 and (opening or NextId()) then Kick() end
  if expectUntil == 0 then return end
  if Now() > expectUntil then
    expectUntil = 0
    return
  end
  if reason ~= INVENTORY_UPDATE_REASON_DEFAULT or (change or 0) <= 0 then return end
  MasterWritsCompanion.Log("Rewards: got %s x%d, type %s", GetItemLink(bag, slot), change,
    tostring(GetItemType(bag, slot)))
  itemComing = false
  if not IsContainer(bag, slot) then return end
  local itemId = GetItemId(bag, slot)
  if not (opening or NextId()) then waitingSince = Now() end
  pending[itemId] = (pending[itemId] or 0) + change
  MasterWritsCompanion.Log("Rewards: %d x%d to open", itemId, change)
  Kick()
end

-- The container shows a loot window (auto loot off in the game's settings): everything is taken, unless the
-- transmutation crystals in it would go over the limit (they would be lost): then it is left closed.
local function OnLootUpdated()
  if not opening or Now() - opening.usedAt > ATTEMPT_TIMEOUT_MS then return end
  local crystals = GetLootCurrency(CURT_CHAOTIC_CREATIA) or 0
  if crystals > 0 then
    local have = GetCurrencyAmount(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT)
    if have + crystals > GetMaxPossibleCurrency(CURT_CHAOTIC_CREATIA, CURRENCY_LOCATION_ACCOUNT) then
      local _, slot = CountInBag(opening.itemId)
      local link = slot and GetItemLink(BAG_BACKPACK, slot) or ""
      Drop(opening.itemId)
      EndLooting()
      MasterWritsCompanion.Print(L.OPEN_REWARDS_CRYSTALS, link)
      return
    end
  end
  LootAll()
end

function MasterWritsCompanion.Rewards.SetOn(enabled)
  MasterWritsCompanion.sv.openRewards = enabled == true
  if not enabled then
    pending, expectUntil, itemComing = {}, 0, false
    Stop()
  end
end

function MasterWritsCompanion.Rewards.Init()
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
  EVENT_MANAGER:AddFilterForEvent(EVENT_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_LOOT_UPDATED, OnLootUpdated)
  -- Talks end, offered quests get into the journal: what waited for them goes on at once.
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_CHATTER_END, Kick)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_QUEST_ADDED, Kick)
  local talk = SCENE_MANAGER:GetScene("interact")
  if talk then
    talk:RegisterCallback("StateChange", function(_, state) if state == SCENE_HIDDEN then Kick() end end)
  end
end
