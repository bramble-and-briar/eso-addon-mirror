local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
-- Session journal: writs whose quest the addon started, from use until hand-in (a used writ leaves the bags).
-- States: accepting, active, completed, abandoned, unknown (left the journal while the addon couldn't see it).
MasterWritsCompanion.Journal = {}

local ACCEPT_TIMEOUT_S = 60

local function Entries()
  local session = MasterWritsCompanion.sv.session
  session.journal = session.journal or {}
  return session.journal
end

local function CharacterId()
  return GetCurrentCharacterId()
end

-- Master writ quest names are learned from the quests this addon starts (kept per account); a name seen for
-- several crafts counts for all of them.
local function LearnQuestName(name, craft)
  MasterWritsCompanion.sv.questCrafts = MasterWritsCompanion.sv.questCrafts or {}
  local crafts = MasterWritsCompanion.sv.questCrafts[name] or {}
  crafts[craft] = true
  MasterWritsCompanion.sv.questCrafts[name] = crafts
end

-- The game describes a master writ quest in numbers: craft, item, material, quality, set, trait, style and the
-- alchemy traits. Daily writs and other quests have none of it.
local CRAFT_BY_TYPE = {
  [CRAFTING_TYPE_BLACKSMITHING] = "blacksmithing", [CRAFTING_TYPE_CLOTHIER] = "clothier",
  [CRAFTING_TYPE_WOODWORKING] = "woodworking", [CRAFTING_TYPE_JEWELRYCRAFTING] = "jewelry",
  [CRAFTING_TYPE_ALCHEMY] = "alchemy", [CRAFTING_TYPE_ENCHANTING] = "enchanting",
  [CRAFTING_TYPE_PROVISIONING] = "provisioning",
}

local function QuestVouchers(questIndex)
  for reward = 1, GetJournalQuestNumRewards(questIndex) do
    local rewardType, _, amount = GetJournalQuestRewardInfo(questIndex, reward)
    if rewardType == REWARD_TYPE_WRIT_VOUCHERS then
      return amount or 0
    end
  end
  return 0
end

-- Holiday writ quests carry master writ data like master writs (what to make), so they are told apart, in any
-- client language, by:
--   * their names: the Witches Festival quests are named like their writ items (the game's names, in the
--     client's language), and a holiday quest's name is learned when the addon starts it or sees its data;
--   * their data: master writ data without a voucher reward, or a task only holiday writs ask for. Only while
--     the crafting step lasts: the hand-in step has no data, there the name tells.
local eventQuestNames
-- Names of quests seen with master writ data and vouchers: master writs, not looked at again (this session).
local masterQuestNames = {}

local function EventQuestNames()
  if not eventQuestNames then
    eventQuestNames = {}
    for _, itemId in ipairs(MasterWritsCompanion.Writs.EVENT_ITEM_IDS) do
      local itemName = GetItemLinkName(MasterWritsCompanion.LinkFromItemId(itemId))
      if itemName ~= "" then
        eventQuestNames[zo_strformat("<<1>>", itemName)] = MasterWritsCompanion.Writs.EventKindOfItem(itemId)
      end
    end
  end
  return eventQuestNames
end

function MasterWritsCompanion.Journal.EventKindOfName(name)
  name = zo_strformat("<<1>>", name or "")
  if name == "" then return nil end
  return EventQuestNames()[name] or (MasterWritsCompanion.sv.eventQuestNames and MasterWritsCompanion.sv.eventQuestNames[name])
end

-- The addon started this holiday quest from a writ of this kind: its name tells it from now on.
function MasterWritsCompanion.Journal.LearnEventQuestName(name, kind)
  name = zo_strformat("<<1>>", name or "")
  if name == "" or not kind then return end
  MasterWritsCompanion.sv.eventQuestNames = MasterWritsCompanion.sv.eventQuestNames or {}
  if MasterWritsCompanion.sv.eventQuestNames[name] ~= kind then
    MasterWritsCompanion.sv.eventQuestNames[name] = kind
    MasterWritsCompanion.Log("Event: quest name learned at the start, %s = %s", name, kind)
  end
  masterQuestNames[name] = nil
end

-- A holiday writ quest by its data (see above): its kind, "unknown" when the writ was never seen, or nil.
local function EventKindOfData(questIndex, name)
  if masterQuestNames[name] then return nil end
  local step = QUEST_MAIN_STEP_INDEX or 1
  for condition = 1, GetJournalQuestNumConditions(questIndex, step) do
    local itemId, solvent, craftType = GetQuestConditionMasterWritInfo(questIndex, step, condition)
    if itemId then
      -- A task only holiday writs ask for decides alone (some holiday quests give vouchers); alchemy shares
      -- solvents with master writs, so there the vouchers decide.
      local taskKind = craftType ~= CRAFTING_TYPE_ALCHEMY and MasterWritsCompanion.Writs.EventKindOfTask(craftType, itemId, solvent)
      if not taskKind and QuestVouchers(questIndex) > 0 then
        masterQuestNames[name] = true
        return nil
      end
      local kind = taskKind or MasterWritsCompanion.Writs.EventKindOfTask(craftType, itemId, solvent) or "unknown"
      if kind ~= "unknown" and name ~= "" then
        MasterWritsCompanion.sv.eventQuestNames = MasterWritsCompanion.sv.eventQuestNames or {}
        if MasterWritsCompanion.sv.eventQuestNames[name] ~= kind then
          MasterWritsCompanion.sv.eventQuestNames[name] = kind
          MasterWritsCompanion.Log("Event: quest name learned, %s = %s", name, kind)
        end
      end
      return kind
    end
  end
  return nil
end

function MasterWritsCompanion.Journal.EventKindOfQuest(questIndex)
  local name = zo_strformat("<<1>>", GetJournalQuestName(questIndex))
  return MasterWritsCompanion.Journal.EventKindOfName(name) or EventKindOfData(questIndex, name)
end

function MasterWritsCompanion.Journal.IsEventQuest(questIndex)
  return MasterWritsCompanion.Journal.EventKindOfQuest(questIndex) ~= nil
end

-- Holiday writ quests in the journal as active writs, read from their crafting condition.
function MasterWritsCompanion.Journal.EventQuestWrits()
  local writs = {}
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    local kind = IsValidQuestIndex(questIndex) and MasterWritsCompanion.Journal.EventKindOfQuest(questIndex)
    if kind and kind ~= "unknown" then
      local step = QUEST_MAIN_STEP_INDEX or 1
      for condition = 1, GetJournalQuestNumConditions(questIndex, step) do
        local itemId, solvent, craftType = GetQuestConditionMasterWritInfo(questIndex, step, condition)
        if itemId then
          local writ = MasterWritsCompanion.Writs.EventQuestWrit(kind, craftType, itemId, solvent)
          if writ then
            table.insert(writs, writ)
          end
          break
        end
      end
    end
  end
  return writs
end

-- A master writ quest's data, or nil for any other quest (holiday writ quests included).
function MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
  if not IsValidQuestIndex(questIndex) or MasterWritsCompanion.Journal.IsEventQuest(questIndex) then return nil end
  local itemId, materialItemId, craftType, quality, templateId, setId, traitType, styleId, alchemyTraits =
    GetQuestConditionMasterWritInfo(questIndex, QUEST_MAIN_STEP_INDEX or 1, 1)
  if itemId == nil then return nil end
  return {
    itemId = itemId, materialItemId = materialItemId, craft = CRAFT_BY_TYPE[craftType], quality = quality,
    templateId = templateId, setId = setId, traitType = traitType, styleId = styleId, alchemyTraits = alchemyTraits,
  }
end

local function IsCraftingQuest(questIndex, name)
  return MasterWritsCompanion.Journal.MasterWritInfo(questIndex) ~= nil
    and (not name or GetJournalQuestName(questIndex) == name)
end

-- Material links are saved only when they hold more than the item id.
local function SavedLink(link, itemId)
  if link and link:match("^|H%d:item:(%d+)[:0]*|h|h$") == tostring(itemId) then return nil end
  return link
end

local function MaterialLink(material, itemId)
  return material.link or MasterWritsCompanion.LinkFromItemId(itemId)
end

-- Older sessions saved every link: the plain ones are dropped once, at load.
-- Hand-ins of followed master writ quests were once counted twice (a "handin:" entry next to the quest's own, in
-- the same seconds, with the same vouchers): the extra ones are dropped, once per session.
local function DropDoubleHandIns()
  local session = MasterWritsCompanion.sv.session
  if session.doubleHandInsDropped then return end
  session.doubleHandInsDropped = true
  local entries = Entries()
  local followed = {}
  for _, entry in pairs(entries) do
    if entry.state == "completed" and not tostring(entry.uid):find("^handin:") and entry.finishedAt then
      table.insert(followed, entry)
    end
  end
  for uid, entry in pairs(entries) do
    if tostring(uid):find("^handin:") and entry.craft then
      for index, other in ipairs(followed) do
        if other.character == entry.character and other.craft == entry.craft and other.vouchers == entry.vouchers
            and math.abs(other.finishedAt - (entry.finishedAt or 0)) <= 2 then
          entries[uid] = nil
          table.remove(followed, index)
          break
        end
      end
    end
  end
end

function MasterWritsCompanion.Journal.Compact()
  DropDoubleHandIns()
  for _, entry in pairs(MasterWritsCompanion.sv.session.journal or {}) do
    for id, material in pairs(entry.materials or {}) do
      material.link = SavedLink(material.link, id)
    end
  end
end

-- Writ used and quest accepted: it lives here now, with its share of the group's materials.
-- One writ's share of its group's materials.
local function MaterialsOf(group)
  local materials = {}
  local pending = math.max(group.selectedCount, 1)
  for _, ingredient in ipairs(group.ingredients) do
    if (ingredient.total or 0) > 0 then
      local itemId = GetItemLinkItemId(ingredient.link)
      materials[itemId] = {
        link = SavedLink(ingredient.link, itemId), kind = ingredient.kind or "Base", amount = ingredient.total / pending,
      }
    end
  end
  return materials
end

function MasterWritsCompanion.Journal.RecordAccepted(writ, group)
  -- Holiday quests: see EventAccepted.
  if group.event then return end
  local materials = MaterialsOf(group)
  Entries()[writ.uid] = {
    uid = writ.uid, link = writ.link, craft = writ.type, vouchers = writ.vouchers, character = CharacterId(),
    state = "accepting", acceptedAt = GetTimeStamp(), materials = materials,
  }
end

-- A holiday quest this addon started (one at a time): its craft and materials wait for its hand-in.
function MasterWritsCompanion.Journal.EventAccepted(group)
  MasterWritsCompanion.sv.session.eventStarted = {
    craft = group.type, kind = group.event, materials = MaterialsOf(group), character = CharacterId(),
  }
end

local handIns = 0
-- A followed quest marked completed this many seconds before the game says so is the same hand-in.
local HAND_IN_MATCH_S = 10
local function HandInEntry(craft, vouchers, materials)
  handIns = handIns + 1
  local uid = string.format("handin:%s:%d:%d", CharacterId(), GetTimeStamp(), handIns)
  local now = GetTimeStamp()
  Entries()[uid] = {
    uid = uid, craft = craft, vouchers = vouchers, character = CharacterId(), state = "completed",
    acceptedAt = now, finishedAt = now, materials = materials or {},
  }
end

-- Every writ handed in counts in the session, whoever started or handed it in: a holiday writ (with what this
-- addon knows of it when it started the quest), or a master writ quest the journal doesn't follow (no materials
-- known; one it follows is marked when its quest leaves the journal). Returns a holiday writ's kind when the addon
-- started its quest: the quest's name can't tell it (the charity quests share one).
function MasterWritsCompanion.Journal.RecordHandIn(questName, vouchers, isEvent)
  if isEvent then
    local session = MasterWritsCompanion.sv.session
    local started = session.eventStarted
    session.eventStarted = nil
    if started and started.character ~= CharacterId() then started = nil end
    HandInEntry(started and started.craft, vouchers, started and started.materials)
    return started and started.kind
  end
  -- One the journal follows: still active, or just marked completed (the game takes the quest out of the journal
  -- before it says it is complete, seen in game). Each such entry answers for one hand-in.
  local now = GetTimeStamp()
  for _, entry in pairs(Entries()) do
    if entry.character == CharacterId() and entry.questName == questName and not entry.handInSeen
        and (entry.state == "active"
          or (entry.state == "completed" and now - (entry.finishedAt or 0) <= HAND_IN_MATCH_S)) then
      entry.handInSeen = true
      return
    end
  end
  local crafts = MasterWritsCompanion.sv.questCrafts and MasterWritsCompanion.sv.questCrafts[questName] or {}
  local craft, count = nil, 0
  for name in pairs(crafts) do craft, count = name, count + 1 end
  HandInEntry(count == 1 and craft or nil, vouchers)
end

-- The quest that the most recent "accepting" writ of the same craft produced.
function MasterWritsCompanion.Journal.OnQuestAdded(questIndex, questName)
  local info = MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
  if not info then return end
  local newest
  for _, entry in pairs(Entries()) do
    if entry.state == "accepting" and entry.character == CharacterId() and (not info.craft or entry.craft == info.craft)
        and (not newest or entry.acceptedAt >= newest.acceptedAt) then
      newest = entry
    end
  end
  if not newest then return end
  newest.state, newest.questIndex, newest.questName = "active", questIndex, questName
  LearnQuestName(questName, newest.craft)
end

-- Matched by journal slot and name; failing that (slots can move) by name and craft, since a craft can only
-- have one active master writ quest.
function MasterWritsCompanion.Journal.OnQuestRemoved(isCompleted, questIndex, questName)
  local match, byCraft
  local crafts = MasterWritsCompanion.sv.questCrafts and MasterWritsCompanion.sv.questCrafts[questName] or {}
  for _, entry in pairs(Entries()) do
    if entry.state == "active" and entry.character == CharacterId() and entry.questName == questName then
      if entry.questIndex == questIndex then
        match = entry
      elseif crafts[entry.craft] then
        byCraft = entry
      end
    end
  end
  match = match or byCraft
  if not match then return false end
  match.state = isCompleted and "completed" or "abandoned"
  match.finishedAt = GetTimeStamp()
  return true
end

-- After a reload or login: active entries whose quest is gone, and acceptances that never produced a quest,
-- can't be told apart between handed in and abandoned, so they become "unknown" instead of a guess.
function MasterWritsCompanion.Journal.Reconcile()
  local now = GetTimeStamp()
  for _, entry in pairs(Entries()) do
    if entry.character == CharacterId() then
      if entry.state == "active" and not IsCraftingQuest(entry.questIndex, entry.questName) then
        -- The slot may have moved: find the same name; after a language switch, the quest of the same craft.
        local found
        for questIndex = 1, MAX_JOURNAL_QUESTS do
          if IsCraftingQuest(questIndex, entry.questName) then
            found = questIndex
          end
        end
        if not found then
          local claimed = {}
          for _, other in pairs(Entries()) do
            if other ~= entry and other.state == "active" and other.character == CharacterId() and other.questIndex then
              claimed[other.questIndex] = true
            end
          end
          local function SameCraft(questIndex)
            local info = not claimed[questIndex] and MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
            return info and info.craft == entry.craft
          end
          if entry.questIndex and SameCraft(entry.questIndex) then
            found = entry.questIndex
          else
            for questIndex = 1, MAX_JOURNAL_QUESTS do
              if not found and SameCraft(questIndex) then
                found = questIndex
              end
            end
          end
        end
        if found then
          entry.questIndex, entry.questName = found, GetJournalQuestName(found)
        else
          entry.state = "unknown"
        end
      elseif entry.state == "accepting" then
        -- The quest may have arrived while the addon was reloading: bind it if one of this craft is open.
        local claimed = {}
        for _, other in pairs(Entries()) do
          if other.state == "active" and other.character == CharacterId() and other.questIndex then
            claimed[other.questIndex] = true
          end
        end
        for questIndex = 1, MAX_JOURNAL_QUESTS do
          local name = IsCraftingQuest(questIndex) and GetJournalQuestName(questIndex)
          local crafts = name and MasterWritsCompanion.sv.questCrafts and MasterWritsCompanion.sv.questCrafts[name]
          if entry.state == "accepting" and crafts and crafts[entry.craft] and not claimed[questIndex] then
            entry.state, entry.questIndex, entry.questName = "active", questIndex, name
          end
        end
        if entry.state == "accepting" and now - entry.acceptedAt > ACCEPT_TIMEOUT_S then
          entry.state = "unknown"
        end
      end
    end
  end
end

-- A writ still in the bags wasn't used: drop its pending or unknown acceptance (after a short grace period).
local SETTLE_S = 10

function MasterWritsCompanion.Journal.ForgetUnused(uidsInBags)
  local entries, now = Entries(), GetTimeStamp()
  for uid, entry in pairs(entries) do
    local stale = entry.state == "unknown" or (entry.state == "accepting" and now - entry.acceptedAt > SETTLE_S)
    if uidsInBags[uid] and entry.character == CharacterId() and stale then
      entries[uid] = nil
    end
  end
end

-- Writ records (like Writs.Scan's, without a bag) for this character's entries, with their state.
function MasterWritsCompanion.Journal.Writs()
  local writs = {}
  for _, entry in pairs(Entries()) do
    if entry.character == CharacterId() then
      local writ = entry.link and MasterWritsCompanion.Writs.FromLink(entry.link, entry.uid)
      if writ then
        writ.state = entry.state == "accepting" and "active" or entry.state
        table.insert(writs, writ)
      end
    end
  end
  return writs
end

-- Crafts with an active master writ quest (journal entries plus quests with a learned name), the number of
-- active crafting quests, and how many belong to no known craft.
function MasterWritsCompanion.Journal.ActiveCrafts()
  local crafts, claimed = {}, {}
  for _, entry in pairs(Entries()) do
    if (entry.state == "active" or entry.state == "accepting") and entry.character == CharacterId() then
      crafts[entry.craft] = true
      if entry.questIndex then
        claimed[entry.questIndex] = true
      end
    end
  end
  local count, unknown = 0, 0
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    if IsCraftingQuest(questIndex) then
      count = count + 1
      local info = not claimed[questIndex] and MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
      if info and info.craft then
        crafts[info.craft] = true
      elseif not claimed[questIndex] then
        local known = MasterWritsCompanion.sv.questCrafts and MasterWritsCompanion.sv.questCrafts[GetJournalQuestName(questIndex)]
        if known then
          for craft in pairs(known) do
            crafts[craft] = true
          end
        else
          unknown = unknown + 1
        end
      end
    end
  end
  return crafts, count, unknown
end

-- Importing quests the addon didn't start: by the quest's own data (GetQuestConditionMasterWritInfo), in any
-- language.
-- Active crafting quests of this character with no journal entry.
function MasterWritsCompanion.Journal.UntrackedQuests()
  local claimed = {}
  for _, entry in pairs(Entries()) do
    if (entry.state == "active" or entry.state == "accepting") and entry.character == CharacterId() and entry.questIndex then
      claimed[entry.questIndex] = true
    end
  end
  local quests = {}
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    if IsCraftingQuest(questIndex) and not claimed[questIndex] then
      table.insert(quests, questIndex)
    end
  end
  return quests
end

-- Every writ the addon has seen, one link per task (kept per account): a quest whose writ was used by hand
-- is matched against these exactly, even when no writ of its kind is left.
function MasterWritsCompanion.Journal.RememberWrit(writ)
  MasterWritsCompanion.sv.seenWrits = MasterWritsCompanion.sv.seenWrits or {}
  MasterWritsCompanion.sv.seenWrits[writ.key] = writ.link
end

-- Writ candidates built from the quest's own data (exact numbers; alchemy: every trait order).
local QUEST_WRIT_ITEM = {
  blacksmithing = 119563, clothier = 119694, woodworking = 119681, jewelry = 153737,
  alchemy = 119818, enchanting = 119564, provisioning = 119693,
}
local SOLVENT_CODE = { [64501] = 199, [75365] = 239 } -- Lorkhan's Tears, Alkahest
local POTION_SOLVENT, POISON_SOLVENT = 199, 239

local function WritLink(itemId, fields, reward)
  return string.format("|H0:item:%d:5:1:0:0:0:%d:%d:%d:%d:%d:%d:0:0:0:0:0:0:0:0:%d|h|h", itemId,
    fields[1] or 0, fields[2] or 0, fields[3] or 0, fields[4] or 0, fields[5] or 0, fields[6] or 0, reward or 0)
end

local function QuestDataCandidates(questIndex)
  local info = MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
  local itemId = info and QUEST_WRIT_ITEM[info.craft]
  if not itemId then return {} end
  local reward = QuestVouchers(questIndex) * 10000
  if info.craft == "provisioning" then
    return { WritLink(itemId, { info.itemId }, reward) }
  elseif info.craft == "enchanting" then
    return { WritLink(itemId, { info.itemId, info.materialItemId, info.quality }, reward) }
  elseif info.craft == "alchemy" then
    -- The quest gives the solvent as the writ's code (199, 239); an item id is accepted too.
    local material = info.materialItemId
    local solvent = SOLVENT_CODE[material] or ((material == POTION_SOLVENT or material == POISON_SOLVENT) and material)
    local traits = tonumber(info.alchemyTraits) or 0
    if not solvent or traits == 0 then return {} end
    local effects = {}
    for _, effect in ipairs({ traits % 256, math.floor(traits / 256) % 256, math.floor(traits / 65536) % 256 }) do
      if effect > 0 then table.insert(effects, effect) end
    end
    local links = {}
    for _, order in ipairs(MasterWritsCompanion.Alchemy.Permutations(effects)) do
      table.insert(links, WritLink(itemId, { solvent, order[1], order[2], order[3] }, reward))
    end
    return links
  end
  -- The quest gives the material as the writ's code (188, 192...); an item id is accepted too.
  local code = info.materialItemId
  local material = MasterWritsCompanion.Gear.IsMaterialCode(code) and code or MasterWritsCompanion.Gear.MaterialCodeOf(code)
  if not material then return {} end
  return { WritLink(itemId, { info.templateId, material, info.quality, info.setId, info.traitType, info.styleId }, reward) }
end

-- Imports untracked quests from their data: the writ kind at hand or seen before with that key, else the writ
-- the data describes. Returns count, unmatched (quests without such data).
function MasterWritsCompanion.Journal.ImportQuests(groups)
  local imported, unmatched = 0, {}
  local groupByKey = {}
  for _, group in ipairs(groups) do
    groupByKey[group.key] = group
  end
  for _, questIndex in ipairs(MasterWritsCompanion.Journal.UntrackedQuests()) do
    -- Alchemy gives every trait order: one at hand or seen before decides, else the first.
    local fromData = QuestDataCandidates(questIndex)
    local link
    for _, candidate in ipairs(fromData) do
      local writ = MasterWritsCompanion.Writs.FromLink(candidate, "")
      if writ and (groupByKey[writ.key] or (not link and MasterWritsCompanion.sv.seenWrits and MasterWritsCompanion.sv.seenWrits[writ.key])) then
        link = candidate
      end
    end
    link = link or fromData[1]
    local writ = link and MasterWritsCompanion.Writs.FromLink(link, string.format("quest:%s:%d:%d", CharacterId(), questIndex, GetTimeStamp()))
    local questName = GetJournalQuestName(questIndex)
    if writ then
      local group = groupByKey[writ.key]
      if group then
        MasterWritsCompanion.Journal.RecordAccepted(writ, group)
      else
        Entries()[writ.uid] = {
          uid = writ.uid, link = writ.link, craft = writ.type, vouchers = writ.vouchers, character = CharacterId(),
          acceptedAt = GetTimeStamp(), materials = {},
        }
      end
      local entry = Entries()[writ.uid]
      entry.state, entry.questIndex, entry.questName, entry.imported = "active", questIndex, questName, true
      LearnQuestName(questName, writ.type)
      imported = imported + 1
    else
      table.insert(unmatched, questName)
    end
  end
  return imported, unmatched
end

-- This character's writ quests the addon knows are open (started, not handed in yet).
function MasterWritsCompanion.Journal.OpenCount()
  local count = 0
  for _, entry in pairs(Entries()) do
    if (entry.state == "active" or entry.state == "accepting") and entry.character == CharacterId() then
      count = count + 1
    end
  end
  return count
end

-- Session figures from handed-in writs: count, vouchers, and materials per item id.
-- crafts (optional): only writs of these crafts.
function MasterWritsCompanion.Journal.Completed(crafts)
  local count, vouchers, materials = 0, 0, {}
  for _, entry in pairs(Entries()) do
    if entry.state == "completed" and entry.character == CharacterId() and (not crafts or crafts[entry.craft]) then
      count = count + 1
      vouchers = vouchers + (entry.vouchers or 0)
      for id, material in pairs(entry.materials or {}) do
        local total = materials[id]
          or { link = MaterialLink(material, id), kind = material.kind, craft = entry.craft, amount = 0 }
        total.amount = total.amount + material.amount
        materials[id] = total
      end
    end
  end
  return count, vouchers, materials
end
