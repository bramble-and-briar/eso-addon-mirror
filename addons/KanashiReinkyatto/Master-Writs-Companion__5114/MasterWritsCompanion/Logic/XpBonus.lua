local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.XpBonus = {}

-- The experience bonuses that count for writ turn-ins, as a checklist: each one on or off right now, its percent
-- and how long it lasts. Plus the experience gained since the session started (reset with the session).

-- Which bonus a buff is: by its ability id. How much it gives: its own number, an advanced stat of type ALL_XP
-- (the Apprentice with 7 legendary Divines pieces: 13). Only ALL_XP counts: that is the experience writ turn-ins
-- give. Bonuses to kill experience only (MONSTER_KILL_XP, PLAYER_KILL_XP: Training, some sets) are never shown.
-- Experience scrolls and ambrosia (the list Kyzderp's Derps checks before master writs).
local SCROLLS = {
  [66776] = "scroll", -- Crown Experience Scroll
  [85501] = "scroll", -- Gold Coast Experience Scroll
  [85502] = "scroll", -- Major Gold Coast Experience Scroll
  [85503] = "scroll", -- Grand Gold Coast Experience Scroll
  [64210] = "ambrosia", -- Psijic Ambrosia
  [89683] = "ambrosia", -- Aetherial Ambrosia
  [88445] = "ambrosia", -- Mythic Aetherial Ambrosia
}
-- Event cakes and other experience buffs not in the list show as "other", by their name and own number.
-- The Apprentice's experience bonus before Divines, in percent (shown while it isn't taken, and used if its buff
-- ever gives no number): 7 legendary Divines pieces (+63.7%) make it 13% in game.
local APPRENTICE_PERCENT = 8
-- What one Divines piece adds to the mundus stone's effect, in percent, by item quality (legendary checked in game).
local DIVINES_BY_QUALITY = {
  [ITEM_FUNCTIONAL_QUALITY_NORMAL] = 5.1, [ITEM_FUNCTIONAL_QUALITY_MAGIC] = 6.1,
  [ITEM_FUNCTIONAL_QUALITY_ARCANE] = 7.1, [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = 8.1,
  [ITEM_FUNCTIONAL_QUALITY_LEGENDARY] = 9.1,
}

-- The High Elves' racial passive Highborn: +1% experience. The race is the game's own id (GetUnitRaceId).
local HIGH_ELF_RACE_ID = 7
local HIGHBORN_PERCENT = 1

-- Seven legendary Divines pieces, the most armor there is.
local BEST_DIVINES = 7 * DIVINES_BY_QUALITY[ITEM_FUNCTIONAL_QUALITY_LEGENDARY]

-- Whole percents, as the game shows them: 13.1 -> "13%".
function MasterWritsCompanion.XpBonus.Percent(value)
  return string.format("%d%%", math.floor(value + 0.5))
end

local function PlayerBuffs()
  local list = {}
  for i = 1, GetNumBuffs("player") do
    local _, started, ending, buffSlot, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
    table.insert(list, { index = i, buffSlot = buffSlot, abilityId = abilityId, ending = ending > started and ending or nil,
      name = (GetUnitBuffInfo("player", i)) })
  end
  return list
end

-- The experience bonus a buff gives, in percent, from its own numbers (nil: not an experience buff).
local function BuffXp(abilityId)
  if not GetAbilityNumAdvancedStats or not ADVANCED_STAT_DISPLAY_TYPE_ALL_XP then return nil end
  for i = 1, GetAbilityNumAdvancedStats(abilityId) or 0 do
    local statType, _, effect = GetAbilityAdvancedStatAndEffectByIndex(abilityId, i)
    if statType == ADVANCED_STAT_DISPLAY_TYPE_ALL_XP and effect and effect > 0 then return effect end
  end
  return nil
end

-- The strongest experience buff that is on among those `pick` accepts: its percent and when it ends.
local function Strongest(buffs, pick)
  local percent, ending
  for _, buff in ipairs(buffs) do
    local value = pick(buff) and BuffXp(buff.abilityId)
    if value and (not percent or value > percent) then
      percent, ending = value, buff.ending
    end
  end
  return percent, ending
end

-- The Apprentice's buff when it is the mundus stone taken (nil otherwise).
local function ApprenticeBuff(buffs)
  if not GetUnitActiveMundusStoneBuffIndices or not GetAbilityMundusStoneType then return nil end
  for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
    for _, buff in ipairs(buffs) do
      if buff.index == index and GetAbilityMundusStoneType(buff.abilityId) == MUNDUS_STONE_APPRENTICE then
        return buff
      end
    end
  end
  return nil
end

-- A character stat's percent (Advanced stats; nil: the client has no such stat, or it is zero).
local function StatPercent(statType)
  if not GetAdvancedStatValue or not statType then return nil end
  local _, _, percent = GetAdvancedStatValue(statType)
  return percent and percent > 0 and percent or nil
end

-- The game's own total of the bonuses to all experience: the mundus stone with Divines, ESO Plus, scrolls and
-- ambrosia (seen in game: 23, 18 without Divines, 73 with ambrosia). The Ring of Mara and the group aren't in it.
local function GameTotal()
  return StatPercent(ADVANCED_STAT_DISPLAY_TYPE_ALL_XP)
end

-- Divines armor worn: how many pieces, and how much they add to the mundus stone's effect in all (percent).
local function Divines()
  local pieces, boost = 0, 0
  for slot = 0, GetBagSize(BAG_WORN) - 1 do
    if GetItemTrait(BAG_WORN, slot) == ITEM_TRAIT_TYPE_ARMOR_DIVINES then
      pieces = pieces + 1
      boost = boost + (DIVINES_BY_QUALITY[GetItemFunctionalQuality(BAG_WORN, slot)] or 0)
    end
  end
  return pieces, boost
end

-- Highborn's bonus in percent while the character is a High Elf (nil otherwise).
local function HighbornPercent()
  if not GetUnitRaceId or GetUnitRaceId("player") ~= HIGH_ELF_RACE_ID then return nil end
  return HIGHBORN_PERCENT
end

-- The Apprentice with Divines, as the game counts it: whole percents, rounded down (UESP's table, checked in game:
-- 7 legendary pieces make 8% into 13%).
local function ApprenticePercent(boost)
  return math.floor(APPRENTICE_PERCENT * (1 + boost / 100) + 0.0001)
end

-- The game's own names, in the client's language: the mundus stone, the armor trait and the ring.
local RING_OF_MARA_ID = 44904

local function MundusName()
  local name = zo_strformat("<<C:1>>", GetString("SI_MUNDUSSTONE", MUNDUS_STONE_APPRENTICE))
  return name ~= "" and name or L.XP_MUNDUS
end

local function DivinesName()
  return zo_strformat("<<C:1>>", GetString("SI_ITEMTRAITTYPE", ITEM_TRAIT_TYPE_ARMOR_DIVINES))
end

local function MaraName()
  local name = MasterWritsCompanion.ItemName(MasterWritsCompanion.LinkFromItemId(RING_OF_MARA_ID))
  return name ~= "" and name or L.XP_MARA
end

-- The checklist, in the order shown: first what the addon sees in the game (counted when on), then
-- bonuses that work but that the game never tells addons about (unseen: listed, never counted).
-- Each line: key, name, info (what it is, where from), on, percent, usual (the percent shown while it is off),
-- ending (frame time it ends, nil: no end), detail, hidden (no row now), unseen, partial
-- (on, but not as strong as it can be).
function MasterWritsCompanion.XpBonus.Lines()
  local buffs = PlayerBuffs()
  local lines = {}
  local apprentice = ApprenticeBuff(buffs)
  local scroll, scrollEnding = Strongest(buffs, function(buff) return SCROLLS[buff.abilityId] end)
  table.insert(lines, { key = "scroll", name = L.XP_SCROLL, info = L.XP_SCROLL_INFO, on = scroll ~= nil,
    percent = scroll, usual = "50-150%", ending = scrollEnding })
  local pieces, boost = Divines()
  table.insert(lines, { key = "mundus", name = MundusName(),
    info = string.format(L.XP_MUNDUS_INFO, MundusName(), DivinesName()), on = apprentice ~= nil,
    -- The game's own number from the buff; worked out from the Divines worn only if the buff doesn't give one.
    percent = apprentice and BuffXp(apprentice.abilityId) or ApprenticePercent(boost),
    usual = MasterWritsCompanion.XpBonus.Percent(ApprenticePercent(boost)),
    -- Less than legendary Divines pieces all over give: there is more to get.
    partial = apprentice ~= nil and (BuffXp(apprentice.abilityId) or ApprenticePercent(boost)) < ApprenticePercent(BEST_DIVINES),
    detail = pieces > 0 and string.format("%s: %d", DivinesName(), pieces) or nil })
  table.insert(lines, { key = "esoplus", name = L.XP_ESOPLUS, info = L.XP_ESOPLUS_INFO, on = IsESOPlusSubscriber(),
    percent = StatPercent(ADVANCED_STAT_DISPLAY_TYPE_SUBSCRIBER_ALL_XP) or 10, usual = "10%" })
  local highborn = HighbornPercent()
  table.insert(lines, { key = "highborn", name = L.XP_HIGHBORN, info = L.XP_HIGHBORN_INFO, on = highborn ~= nil,
    percent = highborn, usual = MasterWritsCompanion.XpBonus.Percent(HIGHBORN_PERCENT) })
  local known = 0
  for _, line in ipairs(lines) do
    if line.on then known = known + (line.percent or 0) end
  end
  -- Experience buffs the list above doesn't know (an event cake, a new scroll): shown by their own name and number,
  -- counted, never taken for a scroll. The row is there only while there is one.
  local other, names, otherEnding = 0, {}, nil
  for _, buff in ipairs(buffs) do
    local value = buff ~= apprentice and not SCROLLS[buff.abilityId] and BuffXp(buff.abilityId)
    if value then
      other = other + value
      table.insert(names, zo_strformat("<<1>>", buff.name))
      otherEnding = otherEnding or buff.ending
    end
  end
  -- What the game's total has beyond the lines above is the other bonus, whether or not a buff explains it.
  local gameTotal = GameTotal()
  if gameTotal then other = math.max(0, math.floor(gameTotal - known + 0.5)) end
  table.insert(lines, { key = "other", name = L.XP_OTHER, info = L.XP_OTHER_INFO, on = other > 0, hidden = other == 0,
    percent = other, usual = "", ending = #names == 1 and otherEnding or nil,
    detail = #names > 0 and table.concat(names, ", ") or nil })
  -- Experience events give everyone their bonus with no buff.
  table.insert(lines, { key = "event", name = L.XP_EVENT, info = L.XP_EVENT_INFO, on = false, unseen = true,
    usual = "100%" })
  -- The Ring of Mara works, but shows nowhere: no buff, no stat (GetRingOfMaraExperienceBonus is 0.1 even without it).
  table.insert(lines, { key = "mara", name = MaraName(), info = L.XP_MARA_INFO, on = false, unseen = true,
    usual = "10%" })
  return lines
end

-- The scroll or ambrosia on now: when it ends (frame time; nil: none) and which it is ("scroll", "ambrosia"). With
-- several on, the strongest one, as the one counted; of equals (or with no percent from the game) the longest.
function MasterWritsCompanion.XpBonus.ScrollEnding()
  local ending, kind, percent
  for _, buff in ipairs(PlayerBuffs()) do
    if SCROLLS[buff.abilityId] and buff.ending then
      local value = BuffXp(buff.abilityId) or 0
      if not ending or value > percent or (value == percent and buff.ending > ending) then
        ending, kind, percent = buff.ending, SCROLLS[buff.abilityId], value
      end
    end
  end
  return ending, kind
end

-- The bonuses on now: the game's own total, or the lines added up if it gives none.
function MasterWritsCompanion.XpBonus.Total(lines)
  local gameTotal = GameTotal()
  if gameTotal then return gameTotal end
  local total = 0
  for _, line in ipairs(lines or MasterWritsCompanion.XpBonus.Lines()) do
    if line.on then
      total = total + (line.percent or 0)
    end
  end
  return total
end

-- This session's experience and gold from writs only (master and holiday writs), not from anything else.
function MasterWritsCompanion.XpBonus.Gained()
  return MasterWritsCompanion.sv.session.xp or 0
end

function MasterWritsCompanion.XpBonus.GoldGained()
  return MasterWritsCompanion.sv.session.gold or 0
end
function MasterWritsCompanion.XpBonus.VouchersGained()
  return MasterWritsCompanion.sv.session.vouchers or 0
end

-- Writ quests whose completion window opened: their gold reward, by quest name, until the game says they are done.
local writRewards = {}

local function QuestName(name) return zo_strformat("<<1>>", name or "") end

-- The quest's reward of the given type, 0 without one.
local function QuestReward(questIndex, wanted)
  for i = 1, GetJournalQuestNumRewards(questIndex) do
    local rewardType, _, amount = GetJournalQuestRewardInfo(questIndex, i)
    if rewardType == wanted then return amount or 0 end
  end
  return 0
end

-- Whoever hands the writ in (this addon, another one, the player): the game opens the completion window. By then
-- a master writ quest no longer gives its writ's data, but it still rewards vouchers (daily writs don't);
-- holiday writ quests are known by name.
local function OnQuestCompleteDialog(_, questIndex)
  local name = QuestName(GetJournalQuestName(questIndex))
  local vouchers = QuestReward(questIndex, REWARD_TYPE_WRIT_VOUCHERS)
  local isEvent = MasterWritsCompanion.Journal.IsEventQuest(questIndex)
  local isWrit = vouchers > 0 or isEvent
  local gold = QuestReward(questIndex, REWARD_TYPE_MONEY)
  MasterWritsCompanion.Log("Rewards: complete dialog %s [%s], writ %s, gold %d", name, tostring(questIndex),
    tostring(isWrit), gold)
  if isWrit then
    writRewards[name] = { gold = gold, vouchers = vouchers, event = isEvent }
    MasterWritsCompanion.Rewards.Expect(questIndex)
  end
end

-- The game names the quest done and the experience it gave: counted only for a writ whose window we saw.
local function OnQuestComplete(_, questName, _, previous, current)
  local name = QuestName(questName)
  local reward = writRewards[name]
  MasterWritsCompanion.Log("Rewards: quest complete %s, XP %s -> %s, ours %s", name, tostring(previous),
    tostring(current), tostring(reward ~= nil))
  if reward == nil then return end
  writRewards[name] = nil
  MasterWritsCompanion.Rewards.QuestDone()
  local gained = (current or 0) - (previous or 0)
  -- A new level (or champion point) started: the count went back to zero, so at least what is in it now.
  if gained < 0 then gained = current or 0 end
  local session = MasterWritsCompanion.sv.session
  session.xp = (session.xp or 0) + gained
  session.gold = (session.gold or 0) + reward.gold
  session.vouchers = (session.vouchers or 0) + reward.vouchers
  MasterWritsCompanion.Journal.RecordHandIn(name, reward.vouchers, reward.event)
  MasterWritsCompanion.Log("Writ done: %s, %d XP, %d gold, %d vouchers", name, gained, reward.gold, reward.vouchers)
  MasterWritsCompanion.UI.RefreshXpGained()
end

-- The game's total may follow the change a moment later.
local function OnWornChanged()
  MasterWritsCompanion.XpWindow.Refresh()
  zo_callLater(MasterWritsCompanion.XpWindow.Refresh, 500)
end

function MasterWritsCompanion.XpBonus.Init()
  local ns = MasterWritsCompanion.name .. "XpBonus"
  EVENT_MANAGER:RegisterForEvent(ns, EVENT_QUEST_COMPLETE_DIALOG, OnQuestCompleteDialog)
  EVENT_MANAGER:RegisterForEvent(ns, EVENT_QUEST_COMPLETE, OnQuestComplete)
  EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, MasterWritsCompanion.XpWindow.Refresh)
  EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
  -- Divines armor put on or taken off.
  EVENT_MANAGER:RegisterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornChanged)
  EVENT_MANAGER:AddFilterForEvent(ns, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
end
