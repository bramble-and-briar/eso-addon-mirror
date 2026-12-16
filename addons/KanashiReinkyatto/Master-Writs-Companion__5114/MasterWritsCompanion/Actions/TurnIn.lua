local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
-- Turning writs in: starting one master writ quest per craft (the game allows one each) for writs whose items
-- are ready in the bag, and, with Autodelivery on, handing them in while the player talks to the Mastercraft
-- Mediator, then starting the next batch when the conversation ends. Talking and walking stay manual.
MasterWritsCompanion.TurnIn = {}

local EVENT_NS = MasterWritsCompanion.name .. "TurnIn"
-- Starting quests waits only for the writ item's own cooldown, checked every POLL_MS.
local POLL_MS = 20
local OFFER_TIMEOUT_MS = 1500
-- An accepted quest counts once in the journal (EVENT_QUEST_ADDED, 50-110 ms later). Otherwise the writ is
-- used again (acceptances get lost), then the craft is skipped for this batch.
local CONFIRM_TIMEOUT_MS, MAX_RETRIES = 600, 2
local NEXT_QUEST_DELAY_MS = 100
local COOLDOWN_WAIT_LIMIT_MS = 5000
-- Like Dolgubon's Lazy Writ Crafter: options are picked as soon as shown, the conversation closes when
-- nothing is left, nothing heavy runs during it.
local FREE_SLOT_RESERVE = MasterWritsCompanion.BAG_RESERVE

-- Too full for a writ's rewards: said once until there is room again.
local roomSaid = false

-- Stopped for want of room: as soon as something leaving the bag makes the room, the red message goes and, with
-- Autodelivery on, quests start again. No polling: the bag's own updates wake it.
local ROOM_NS = EVENT_NS .. "Room"
local function WaitForRoom()
  EVENT_MANAGER:UnregisterForEvent(ROOM_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
  EVENT_MANAGER:RegisterForEvent(ROOM_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, _, _, _, _, _, change)
    if (change or 0) >= 0 or GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOT_RESERVE then return end
    EVENT_MANAGER:UnregisterForEvent(ROOM_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    roomSaid = false
    MasterWritsCompanion.Activity.DismissIf(L.ACTIVITY_STARTING_QUESTS)
    zo_callLater(MasterWritsCompanion.TurnIn.AutoStart, 0)
  end)
  EVENT_MANAGER:AddFilterForEvent(ROOM_NS, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
end
local function HasRoom()
  if GetNumBagFreeSlots(BAG_BACKPACK) >= FREE_SLOT_RESERVE then
    roomSaid = false
    return true
  end
  if not roomSaid then
    roomSaid = true
    MasterWritsCompanion.Print(L.KEEP_SLOTS_FREE, FREE_SLOT_RESERVE)
  end
  return false
end
-- Hand-ins only at mediators: names from MasterWritsCompanion.L.MEDIATORS plus any NPC a writ was handed in to. Options are
-- told by type, not text.
local function IsMediator(npc)
  if npc == "" then return false end
  for _, name in ipairs(MasterWritsCompanion.L.MEDIATORS or {}) do
    if name == npc then return true end
  end
  return MasterWritsCompanion.sv.mediators ~= nil and MasterWritsCompanion.sv.mediators[npc] == true
end
local TURN_IN_OPTION_TYPES = {}
for _, name in ipairs({ "CHATTER_START_COMPLETE_QUEST", "CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS",
    "CHATTER_COMPLETE_QUEST" }) do
  if _G[name] then
    TURN_IN_OPTION_TYPES[_G[name]] = true
  end
end

-- Starting quests: only exists while it runs.
local run = nil
-- The current conversation with a mediator: how many writs were handed in during it.
local conversation = nil

local function CanUseItems()
  return not IsUnitInCombat("player") and not IsLooting() and GetInteractionType() == INTERACTION_NONE
end

-- Other addons handing in at the mediator conflict with ours (Dolgubon's with auto accept on).
function MasterWritsCompanion.TurnIn.ConflictingAddons()
  local found = {}
  local settings = WritCreater and type(WritCreater.GetSettings) == "function" and WritCreater:GetSettings()
  if type(settings) == "table" and settings.autoAccept then
    table.insert(found, L.DOLGUBON_CONFLICT)
  end
  return found
end

-- Opens Dolgubon's Timesavers submenu from a chat link (built on first show). Without LibAddonMenu the path
-- is printed instead.
local SETTINGS_LINK_TYPE = "masterwritscompanion"

function MasterWritsCompanion.TurnIn.OpenDolgubonSettings()
  local LAM, panel = LibAddonMenu2, _G["DolgubonsWritCrafter"]
  if not (LAM and LAM.OpenToPanel and panel) then
    MasterWritsCompanion.Print(L.TURN_OFF, L.DOLGUBON_PATH)
    return
  end
  LAM:OpenToPanel(panel)
  local waited = 0
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS .. "Dolgubon", 100, function()
    waited = waited + 100
    local submenu = _G["WritCreaterTimesaverSubmenu"]
    if submenu and not panel:IsHidden() then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Dolgubon")
      -- As a click on its title would: only when the title has its click handler.
      local handler = not submenu.open and submenu.label and submenu.label.GetHandler
        and submenu.label:GetHandler("OnMouseUp")
      if type(handler) == "function" then handler(submenu.label) end
    elseif waited >= 5000 then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Dolgubon")
    end
  end)
end

local function DolgubonLink()
  return MasterWritsCompanion.Colorize(MasterWritsCompanion.COLOR.BLUE, string.format("|H0:%s:dolgubon|h%s|h", SETTINGS_LINK_TYPE, L.OPEN_ITS_SETTINGS))
end

LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, function(_, button, _, _, linkType)
  if linkType ~= SETTINGS_LINK_TYPE then return end
  if button == MOUSE_BUTTON_INDEX_LEFT then
    MasterWritsCompanion.TurnIn.OpenDolgubonSettings()
  end
  return true
end)

-- Another addon handing in too: said in chat with the way to its setting.
local function WarnAboutConflicts()
  local conflicts = MasterWritsCompanion.TurnIn.ConflictingAddons()
  if #conflicts == 0 then return false end
  MasterWritsCompanion.Print("%s", MasterWritsCompanion.Colorize(MasterWritsCompanion.COLOR.RED, string.format(L.CONFLICT_CHAT, table.concat(conflicts, ", "))) .. " " .. DolgubonLink())
  return true
end

-- Autodelivery is never saved: off after every login or reload.
local autodelivery = false

function MasterWritsCompanion.TurnIn.IsAutoHandIn()
  return autodelivery
end

-- Holiday writs: one quest at a time; started from a ready writ, handed in at a writ crate, then the next.
local eventStart = nil

local function ActiveEventQuest()
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    if IsValidQuestIndex(questIndex) and MasterWritsCompanion.Journal.IsEventQuest(questIndex) then return true end
  end
  return false
end

-- Holiday writs go by holiday, craft, name, continuing the last holiday and craft first, so one crate takes
-- them in a row. Imperial charity writs come last: they go to one NPC (MasterWritsCompanion.L.IMPERIAL_NPC).
local lastEvent, lastEventCraft = nil, nil
local EVENT_ORDER = { witches = 1, newlife = 2, deepwinter = 3, imperial = 4 }

local GroupCounts

-- The next holiday writ whose quest can start. Holiday quests take a holiday writ slot, not a craft's, so they
-- don't wait for master writs.
local function ReadyEventWrit()
  if not MasterWritsCompanion.sv.showEvent then return nil end
  local candidates = {}
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    if group.event and group.queued > 0 and not group.problem and (group.readyBag or 0) > 0 then
      for _, writ in ipairs(group.writs) do
        if not writ.state and writ.bag == BAG_BACKPACK and not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
          table.insert(candidates, { writ = writ, group = group })
          break
        end
      end
    end
  end
  local others = false
  for _, candidate in ipairs(candidates) do
    if candidate.group.event ~= "imperial" then others = true end
  end
  if others then
    for i = #candidates, 1, -1 do
      if candidates[i].group.event == "imperial" then table.remove(candidates, i) end
    end
  end
  table.sort(candidates, function(a, b)
    if a.group.event ~= b.group.event then
      return (EVENT_ORDER[a.group.event] or 9) < (EVENT_ORDER[b.group.event] or 9)
    end
    if a.group.typeOrder ~= b.group.typeOrder then return (a.group.typeOrder or 0) < (b.group.typeOrder or 0) end
    return (a.group.name or "") < (b.group.name or "")
  end)
  local pick, sameEvent
  for _, candidate in ipairs(candidates) do
    if candidate.group.event == lastEvent then
      if candidate.group.type == lastEventCraft then
        pick = candidate
        break
      end
      sameEvent = sameEvent or candidate
    end
  end
  pick = pick or sameEvent or candidates[1]
  if pick then return pick.writ, pick.group end
end

-- The Turn in panel shows the holiday quest's state; redrawn after the current refresh, never inside it.
local function ShowEventState()
  zo_callLater(function() MasterWritsCompanion.UI.Refresh("view") end, 0)
end

local function StopEventStart(why)
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Event")
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS .. "Event", EVENT_QUEST_OFFERED)
  if eventStart and why then
    MasterWritsCompanion.Log("Event: quest start stopped, %s", why)
  end
  if eventStart then
    ShowEventState()
  end
  eventStart = nil
end

local EVENT_START_TRIES = 3
-- The holiday quest just accepted, until it is in the journal: its name is learned then (see OnQuestAdded).
local startedEvent
local STARTED_EVENT_MS = 10000
-- A holiday quest being started: its writ used and the offer awaited, or accepted and not yet in the journal (its
-- offer window still closing). Open rewards waits.
function MasterWritsCompanion.TurnIn.StartingEventQuest()
  return (eventStart ~= nil and eventStart.usedAt ~= nil)
    or (startedEvent ~= nil and GetGameTimeMilliseconds() - startedEvent.at < OFFER_TIMEOUT_MS)
end

-- manual: by the Start button, without Autodelivery.
local function StartEventQuest(manual)
  if not (autodelivery or manual) or eventStart or run or ActiveEventQuest() then return end
  local writ, group = ReadyEventWrit()
  if not writ then return end
  eventStart = { slot = writ.slot, uid = writ.uid, name = group.name, event = group.event, craft = group.type,
    group = group, since = GetGameTimeMilliseconds() }
  ShowEventState()
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Event", EVENT_QUEST_OFFERED, function()
    if not (eventStart and eventStart.usedAt) then return end
    MasterWritsCompanion.Log("Event: quest of %s accepted", eventStart.name)
    lastEvent, lastEventCraft = eventStart.event, eventStart.craft
    MasterWritsCompanion.Journal.EventAccepted(eventStart.group)
    startedEvent = { kind = eventStart.event, at = GetGameTimeMilliseconds() }
    StopEventStart()
    AcceptOfferedQuest()
  end)
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS .. "Event", POLL_MS, function()
    if not eventStart then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Event")
      return
    end
    local now = GetGameTimeMilliseconds()
    if eventStart.usedAt then
      -- No offer (the use was ignored, e.g. still on cooldown): tried again, a few times.
      if now - eventStart.usedAt > OFFER_TIMEOUT_MS then
        eventStart.tries = (eventStart.tries or 0) + 1
        if eventStart.tries >= EVENT_START_TRIES then
          StopEventStart("no quest was offered")
        else
          eventStart.usedAt = nil
        end
      end
      return
    end
    -- The last hand-in's reward containers are opened first.
    if run or not CanUseItems() or MasterWritsCompanion.Rewards.Busy() then return end
    -- The slot came from the plan: other writs used meanwhile (master quests started) can move it. Found again by
    -- its unique id; gone only when it left the bag.
    if Id64ToString(GetItemUniqueId(BAG_BACKPACK, eventStart.slot)) ~= eventStart.uid then
      eventStart.slot = nil
      for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot)) == eventStart.uid then
          eventStart.slot = slot
          break
        end
      end
      if not eventStart.slot then
        StopEventStart("the writ left the bag")
        return
      end
    end
    -- Waits, without a time limit, for conversations, the bank, combat and the item cooldown.
    if (GetItemCooldownInfo(BAG_BACKPACK, eventStart.slot) or 0) > 0 then return end
    -- Too full for its rewards: not started (said in chat); the next start tries again.
    if not HasRoom() then
      StopEventStart("the bag is too full")
      WaitForRoom()
      return
    end
    eventStart.usedAt = now
    MasterWritsCompanion.Log("Event: starting the quest of %s", eventStart.name)
    if IsProtectedFunction("UseItem") then
      CallSecureProtected("UseItem", BAG_BACKPACK, eventStart.slot)
    else
      UseItem(BAG_BACKPACK, eventStart.slot)
    end
  end)
end

-- Crafts with an active master writ quest, the number of active crafting quests, and how many of those
-- belong to no known craft (see Journal.ActiveCrafts).
function MasterWritsCompanion.TurnIn.ActiveCrafts()
  return MasterWritsCompanion.Journal.ActiveCrafts()
end

function MasterWritsCompanion.TurnIn.ActiveCraftingQuests()
  local _, count = MasterWritsCompanion.TurnIn.ActiveCrafts()
  return count
end

-- While quests are being started: the craft tried now, how many are started and planned.
function MasterWritsCompanion.TurnIn.Progress()
  return run and { craft = run.current, started = run.started, planned = run.planned } or nil
end

-- One group's queued bag writs: ready here, ready with something in the bank, not crafted. Crafted items go
-- to active quests first. Holiday writs are counted apart (see Counts).
GroupCounts = function(group)
  if group.queued == 0 or group.problem then return 0, 0, 0 end
  local queuedInBag = 0
  for _, writ in ipairs(group.writs) do
    if not writ.state and writ.bag == BAG_BACKPACK and not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
      queuedInBag = queuedInBag + 1
    end
  end
  local ready = math.max(0, math.min(group.queued, (group.ready or 0) - group.activeCount))
  local bagItems = math.max(0, (group.readyBag or 0) - group.activeCount)
  local bag = math.min(ready, bagItems, queuedInBag)
  return bag, ready - bag, group.queued - ready
end

-- Per craft and total (master writs), plus holiday writs apart; skipped writs don't count.
function MasterWritsCompanion.TurnIn.Counts(groups)
  local byCraft, totals = {}, { bag = 0, bank = 0, notReady = 0 }
  local event = { bag = 0, bank = 0, notReady = 0 }
  for _, group in ipairs(groups) do
    local bag, bank, notReady = GroupCounts(group)
    if group.event then
      if MasterWritsCompanion.sv.showEvent then
        event.bag, event.bank, event.notReady = event.bag + bag, event.bank + bank, event.notReady + notReady
      end
    elseif bag + bank + notReady > 0 then
      local counts = byCraft[group.type] or { bag = 0, bank = 0, notReady = 0 }
      byCraft[group.type] = counts
      counts.bag, counts.bank, counts.notReady = counts.bag + bag, counts.bank + bank, counts.notReady + notReady
    end
  end
  for _, counts in pairs(byCraft) do
    totals.bag, totals.bank = totals.bag + counts.bag, totals.bank + counts.bank
    totals.notReady = totals.notReady + counts.notReady
  end
  return byCraft, totals, event
end

local function Finish(fmt, ...)
  if not run then return end
  local manual = run.manual
  run = nil
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Confirm")
  EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_QUEST_OFFERED)
  local message = string.format(fmt, ...)
  -- Ending the activity refreshes the list and the bag marks once.
  MasterWritsCompanion.Activity.End(message)
  MasterWritsCompanion.Activity.Notify(message)
  -- With the master writ quests started, a holiday one follows (one at a time).
  zo_callLater(function() StartEventQuest(manual) end, 200)
end

-- One queued writ in the bag per craft whose items are ready in the bag too and that has no active quest:
-- worked out once when starting (the plan isn't rebuilt between two quests).
local function Candidates()
  local candidates, taken = {}, {}
  local active = MasterWritsCompanion.TurnIn.ActiveCrafts()
  for _, group in ipairs(MasterWritsCompanion.Plan.Build().groups) do
    -- Never holiday writs: their quests start one at a time after master writs (StartEventQuest).
    if not group.event and not taken[group.type] and not active[group.type] and (GroupCounts(group)) > 0 then
      for _, writ in ipairs(group.writs) do
        if not writ.state and writ.bag == BAG_BACKPACK and not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
          taken[group.type] = true
          table.insert(candidates, { group = group, writ = writ })
          break
        end
      end
    end
  end
  return candidates
end

-- The next candidate for a craft not tried in this batch.
local function NextCandidate()
  for _, candidate in ipairs(run.candidates) do
    if not run.tried[candidate.group.type] then
      return candidate.group, candidate.writ
    end
  end
end

-- Uses the writ once its cooldown allows; an offer arrives as EVENT_QUEST_OFFERED. No offer in time means the
-- craft already has an active master writ quest, so it is skipped for this batch.
local function AcceptNext()
  if not run then return end
  local group, writ = NextCandidate()
  if not group then
    local failed = {}
    for craft in pairs(run.failed) do
      table.insert(failed, L.CRAFT[craft] or craft)
    end
    local skipped = #failed > 0 and string.format(L.QUESTS_SKIPPED,
      table.concat(failed, ", ")) or ""
    MasterWritsCompanion.Activity.Succeed(#failed > 0)
    if run.started > 0 then
      Finish(L.QUESTS_STARTED, run.started, skipped)
    else
      Finish(L.NO_NEW_QUESTS, skipped)
    end
    return
  end
  if GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOT_RESERVE then
    Finish(L.KEEP_SLOTS_FREE, FREE_SLOT_RESERVE)
    WaitForRoom()
    return
  end
  if GetNumJournalQuests() >= MAX_JOURNAL_QUESTS then
    Finish(L.JOURNAL_FULL, MAX_JOURNAL_QUESTS)
    return
  end
  run.tried[group.type] = true
  run.pending = true
  run.current = group.type
  run.currentGroup, run.currentWrit = group, writ
  MasterWritsCompanion.Activity.Progress(run.started, string.format(L.STARTING_QUESTS_PROGRESS,
    run.started + 1, run.planned, group.name))

  local slot, waitStarted, usedAt = writ.slot, GetGameTimeMilliseconds(), nil
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS, POLL_MS, function()
    if not run or not run.pending then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
      return
    end
    local now = GetGameTimeMilliseconds()
    if usedAt then
      if now - usedAt > OFFER_TIMEOUT_MS then
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
        run.pending = false
        AcceptNext()
      end
      return
    end
    -- Waits for the item cooldown and for the last quest offer to close (items can't be used during it).
    if not CanUseItems() then
      if now - waitStarted > COOLDOWN_WAIT_LIMIT_MS then
        Finish("%s", L.CANT_START_QUESTS)
      end
      return
    end
    if (GetItemCooldownInfo(BAG_BACKPACK, slot) or 0) > 0 then
      if now - waitStarted > COOLDOWN_WAIT_LIMIT_MS then
        Finish("%s", L.COOLDOWN_STOPPED)
      end
      return
    end
    usedAt = now
    if IsProtectedFunction("UseItem") then
      CallSecureProtected("UseItem", BAG_BACKPACK, slot)
    else
      UseItem(BAG_BACKPACK, slot)
    end
  end)
end

local function NextOrFinish()
  if run.started >= run.planned then
    MasterWritsCompanion.Activity.Succeed()
    Finish(L.QUESTS_STARTED, run.started, "")
  else
    AcceptNext()
  end
end

-- The offer is accepted at once, as Dolgubon's Lazy Writ Crafter does it, but the quest counts only when the
-- journal has it.
local function OnQuestOffered()
  if not run or not run.pending then return end
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
  run.pending = false
  MasterWritsCompanion.Journal.RecordAccepted(run.currentWrit, run.currentGroup)
  local craft = run.current
  run.awaiting = { craft = craft, since = GetGameTimeMilliseconds() }
  AcceptOfferedQuest()
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS .. "Confirm", POLL_MS, function()
    if not run or not run.awaiting then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Confirm")
      return
    end
    if GetGameTimeMilliseconds() - run.awaiting.since < CONFIRM_TIMEOUT_MS then return end
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Confirm")
    run.awaiting = nil
    run.retries[craft] = (run.retries[craft] or 0) + 1
    if run.retries[craft] <= MAX_RETRIES then
      MasterWritsCompanion.Log("Turn-in: %s quest not in the journal after accepting, using the writ again", craft)
      run.tried[craft] = nil
    else
      MasterWritsCompanion.Log("Turn-in: %s quest still not in the journal, skipped for this batch", craft)
      run.failed[craft] = true
    end
    AcceptNext()
  end)
end

-- The journal got the accepted quest: now it counts, and the next writ is used.
local function ConfirmQuest(questIndex)
  if not run then return end
  local info = MasterWritsCompanion.Journal.MasterWritInfo(questIndex)
  if not info then return end
  if run.awaiting and info.craft == run.awaiting.craft then
  elseif not run.awaiting and run.pending and run.current == info.craft and run.retries[info.craft] then
    -- The first acceptance went through after all: its retry is called off.
    EVENT_MANAGER:UnregisterForUpdate(EVENT_NS)
    run.pending = false
    MasterWritsCompanion.Log("Turn-in: %s quest confirmed late, retry called off", info.craft)
  else
    return
  end
  EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "Confirm")
  run.tried[info.craft] = true
  run.awaiting = nil
  run.started = run.started + 1
  MasterWritsCompanion.Activity.Progress(run.started)
  -- The offer window closes only once the quest is in: closing it right away could cancel the acceptance.
  if GetInteractionType() ~= INTERACTION_NONE then
    ResetChatter()
  end
  -- The next writ is used a moment after the window closes (used at once, acceptances were sometimes lost).
  zo_callLater(function()
    if run then NextOrFinish() end
  end, NEXT_QUEST_DELAY_MS)
end

-- Crafts that have a ready writ in the bag and no active quest: what one batch can start.
function MasterWritsCompanion.TurnIn.MasterStartable(groups)
  local byCraft = MasterWritsCompanion.TurnIn.Counts(groups)
  local active = MasterWritsCompanion.TurnIn.ActiveCrafts()
  local startable = 0
  for craft, counts in pairs(byCraft) do
    if counts.bag > 0 and not active[craft] then
      startable = startable + 1
    end
  end
  return startable
end

-- A holiday quest can start: none active or starting, a ready holiday writ in the bag.
local function EventStartable()
  return MasterWritsCompanion.sv.showEvent and not eventStart and not run and not ActiveEventQuest() and ReadyEventWrit() ~= nil
end

-- Quests the Start button would start: one per craft with a ready master writ, and one holiday quest.
function MasterWritsCompanion.TurnIn.StartableCrafts(groups)
  return MasterWritsCompanion.TurnIn.MasterStartable(groups) + (EventStartable() and 1 or 0)
end

-- manual: by the Start button (the holiday quest follows the master ones without Autodelivery too).
function MasterWritsCompanion.TurnIn.StartQuests(manual)
  if run then return end
  -- A holiday writ just used: its quest comes first, the master ones right after it is in (or the offer is gone).
  if eventStart and eventStart.usedAt then
    zo_callLater(function() MasterWritsCompanion.TurnIn.StartQuests(manual) end, POLL_MS * 5)
    return
  end
  -- A holiday quest still waiting to start goes after the master ones (they use items one at a time).
  StopEventStart()
  local planned = MasterWritsCompanion.TurnIn.MasterStartable(MasterWritsCompanion.Plan.Build().groups)
  if planned == 0 then
    if EventStartable() then
      StartEventQuest(true)
    else
      MasterWritsCompanion.Print("%s", L.NOTHING_TO_START)
    end
    return
  end
  -- Like crafting, nothing heavy runs between two quests: the list is rebuilt once at the end.
  if not MasterWritsCompanion.Activity.Begin(L.ACTIVITY_STARTING_QUESTS, planned, function() Finish("%s", L.STOPPED) end, true) then return end
  run = { tried = {}, retries = {}, failed = {}, started = 0, planned = planned, candidates = Candidates(),
    manual = manual }
  EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_QUEST_OFFERED, OnQuestOffered)
  AcceptNext()
end

-- With Auto on, starts quests as soon as nothing blocks using items (a closing conversation or bank, a fight,
-- the bank's withdrawal still running), however long that takes; given up only when Auto goes off or the bank
-- opens again (it starts them when closed).
local AUTO_START_POLL_MS = 50
function MasterWritsCompanion.TurnIn.AutoStart()
  if not MasterWritsCompanion.TurnIn.IsAutoHandIn() then return end
  EVENT_MANAGER:RegisterForUpdate(EVENT_NS .. "AutoStart", AUTO_START_POLL_MS, function()
    if not MasterWritsCompanion.TurnIn.IsAutoHandIn() or MasterWritsCompanion.Bank.IsPlayerBankOpen() then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "AutoStart")
    elseif CanUseItems() and not MasterWritsCompanion.Activity.Current() then
      EVENT_MANAGER:UnregisterForUpdate(EVENT_NS .. "AutoStart")
      if MasterWritsCompanion.TurnIn.MasterStartable(MasterWritsCompanion.Plan.Build().groups) > 0 then
        MasterWritsCompanion.TurnIn.StartQuests()
      else
        MasterWritsCompanion.UI.Refresh("view")
        StartEventQuest()
      end
    end
  end)
end

-- Autodelivery

-- Master writ quests in the journal that can be handed in now: every condition of their step done (the
-- crafted item is in the bag). Quests are only started for ready writs, so normally all of them.
local function StepDone(questIndex)
  local step = QUEST_MAIN_STEP_INDEX or 1
  for condition = 1, GetJournalQuestNumConditions(questIndex, step) do
    local _, current, max, isFail, isComplete, _, isVisible = GetJournalQuestConditionInfo(questIndex, step, condition)
    if isVisible ~= false and not isFail and not isComplete and (current or 0) < (max or 1) then
      return false
    end
  end
  return true
end

local function HandableQuests()
  local count = 0
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    if IsValidQuestIndex(questIndex) and MasterWritsCompanion.Journal.MasterWritInfo(questIndex) and StepDone(questIndex) then
      count = count + 1
    end
  end
  return count
end

-- Holiday quests are handed in at the writ crates, like Dolgubon's does daily writs: options by type, the
-- completion window confirmed. Only with Event on, never at a mediator.
local eventChat = nil

-- A holiday quest is ready for the crate when its crafting conditions (those with writ data) are met; its
-- "Deliver the Item" condition is only met at the crate itself. On the last step (sign) nothing is left.
local function EventStepDone(questIndex)
  local step = QUEST_MAIN_STEP_INDEX or 1
  for condition = 1, GetJournalQuestNumConditions(questIndex, step) do
    local _, current, max, isFail, isComplete = GetJournalQuestConditionInfo(questIndex, step, condition)
    if GetQuestConditionMasterWritInfo(questIndex, step, condition) ~= nil and not isFail and not isComplete
        and (current or 0) < (max or 1) then
      return false
    end
  end
  return true
end

local function DoneEventQuests()
  local count = 0
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    if IsValidQuestIndex(questIndex) and MasterWritsCompanion.Journal.IsEventQuest(questIndex) and EventStepDone(questIndex) then
      count = count + 1
    end
  end
  return count
end

-- Where the holiday writs stand (Event checkbox on), for the Turn in panel: "starting" (its quest is being
-- started), "deliver" (a quest ready for a writ crate), "craft" (a quest whose item isn't made yet) or "ready" (a
-- ready holiday writ in the bag, no quest yet), with a name and, for a quest, its holiday; nil when there is nothing.
function MasterWritsCompanion.TurnIn.EventState()
  if not MasterWritsCompanion.sv.showEvent then return nil end
  if eventStart then return "starting", eventStart.name end
  for questIndex = 1, MAX_JOURNAL_QUESTS do
    local kind = IsValidQuestIndex(questIndex) and MasterWritsCompanion.Journal.EventKindOfQuest(questIndex)
    if kind then
      return EventStepDone(questIndex) and "deliver" or "craft", GetJournalQuestName(questIndex), kind
    end
  end
  local writ, group = ReadyEventWrit()
  if writ then return "ready", group.name, group.event end
end

-- True when this conversation is a holiday hand-in (handled here, not by the master writ hand-in).
local function OnEventChatter()
  if not MasterWritsCompanion.sv.showEvent or conversation then return false end
  local npc = zo_strformat("<<1>>", GetUnitName("interact"))
  if IsMediator(npc) then return false end
  local done = DoneEventQuests()
  if done == 0 and not eventChat then return false end
  eventChat = eventChat or { picks = 0 }
  -- A quest takes up to two picks (place the goods, then sign); more means these options aren't for it.
  if eventChat.picks >= done * 2 + 2 then return true end
  local frame = GetFrameTimeMilliseconds()
  if eventChat.choseAt == frame then return true end
  for i = 1, GetChatterOptionCount() do
    local text, optionType = GetChatterOption(i)
    if TURN_IN_OPTION_TYPES[optionType] then
      -- Too full for the rewards: left to the player (said in chat).
      if not HasRoom() then return true end
      eventChat.choseAt, eventChat.picks = frame, eventChat.picks + 1
      MasterWritsCompanion.Log("Event: at %s picked %s [%s], %d holiday quests done", npc, tostring(text), tostring(optionType), done)
      SelectChatterOption(i)
      return true
    end
  end
  return true
end

-- After a hand-in the next option can show up a moment later: options are rechecked every RECHECK_MS, up to
-- RECHECK_LIMIT_MS, and the conversation closes when nothing is left.
local RECHECK_MS, RECHECK_LIMIT_MS = 50, 3000
local ChooseOption

-- A recheck is dropped if an option was picked meanwhile, so none is picked twice.
local function Recheck()
  if not conversation or conversation.pending then return end
  local current = conversation
  current.pending = true
  local picks = current.picks or 0
  zo_callLater(function()
    if conversation ~= current then return end
    current.pending = false
    if (current.picks or 0) == picks then
      ChooseOption()
    end
  end, RECHECK_MS)
end

ChooseOption = function()
  if not conversation then return end
  local choice
  local seen = {}
  for i = 1, GetChatterOptionCount() do
    local text, optionType = GetChatterOption(i)
    if MasterWritsCompanion.DEV then
      table.insert(seen, string.format("%s [%s]", tostring(text), tostring(optionType)))
    end
    if not choice and TURN_IN_OPTION_TYPES[optionType] then
      choice = i
    end
  end
  if not choice then
    MasterWritsCompanion.Log("Turn-in: no hand-in option among %s", #seen > 0 and table.concat(seen, "; ") or "none")
  end
  if choice then
    conversation.waitedSince = nil
    -- The game may report one update by two events in the same frame: pick only once per frame.
    local frame = GetFrameTimeMilliseconds()
    if conversation.choseAt == frame then return end
    conversation.choseAt = frame
    conversation.picks = (conversation.picks or 0) + 1
    SelectChatterOption(choice)
  elseif conversation.handedIn > 0 then
    local left = HandableQuests()
    local now = GetGameTimeMilliseconds()
    conversation.waitedSince = conversation.waitedSince or now
    if left > 0 and now - conversation.waitedSince < RECHECK_LIMIT_MS then
      Recheck()
      return
    end
    MasterWritsCompanion.Log("Turn-in: %d handed in, %d still handable, closing the conversation after %d ms", conversation.handedIn,
      left, now - conversation.waitedSince)
    EndInteraction(INTERACTION_CONVERSATION)
  elseif not conversation.hinted and MasterWritsCompanion.TurnIn.ActiveCraftingQuests() > 0 and not run then
    conversation.hinted = true
    MasterWritsCompanion.Print("%s", L.NO_HANDIN_OPTION)
  end
end

local warnedAboutConflict = false

-- An NPC with a hand-in option while master writs are ready, not known as a mediator (a client language whose
-- mediator names aren't in the language file): said once per login how the addon learns it.
local hintedUnknownMediator = false

local function HintUnknownMediator()
  if hintedUnknownMediator or HandableQuests() == 0 then return end
  for i = 1, GetChatterOptionCount() do
    local _, optionType = GetChatterOption(i)
    if TURN_IN_OPTION_TYPES[optionType] then
      hintedUnknownMediator = true
      MasterWritsCompanion.Print("%s", MasterWritsCompanion.L.UNKNOWN_MEDIATOR)
      return
    end
  end
end

local function OnChatter()
  if OnEventChatter() then return end
  if not MasterWritsCompanion.TurnIn.IsAutoHandIn() then return end
  if not conversation then
    local npc = zo_strformat("<<1>>", GetUnitName("interact"))
    if not IsMediator(npc) then
      HintUnknownMediator()
      return
    end
    -- Too full for the rewards: nothing handed in (said in chat).
    if HandableQuests() > 0 and not HasRoom() then return end
    conversation = { handedIn = 0 }
    if not warnedAboutConflict then
      warnedAboutConflict = WarnAboutConflicts()
    end
  end
  ChooseOption()
end

function MasterWritsCompanion.TurnIn.InConversation()
  return conversation ~= nil
end

-- Confirms the Complete Quest window of a crafting quest, only while talking to a mediator (the last step
-- has no writ data, so that can't be the check).
local function OnQuestCompleteDialog(_, questIndex)
  if eventChat and MasterWritsCompanion.Journal.IsEventQuest(questIndex) then
    MasterWritsCompanion.Log("Event: complete dialog for %s", GetJournalQuestName(questIndex))
    CompleteQuest()
    return
  end
  if not conversation then return end
  local isWrit = MasterWritsCompanion.Journal.MasterWritInfo(questIndex) ~= nil or GetJournalQuestType(questIndex) == QUEST_TYPE_CRAFTING
  if not isWrit then
    MasterWritsCompanion.Log("Turn-in: complete dialog for %s left to the player (not a writ)", tostring(GetJournalQuestName(questIndex)))
  end
  if isWrit then
    CompleteQuest()
  end
end

-- Every removed quest goes to the journal (handed in or abandoned, also outside a conversation).
local function OnQuestRemoved(_, isCompleted, questIndex, questName)
  local eventKind = MasterWritsCompanion.Journal.EventKindOfName(questName)
  -- A holiday quest handed in: the next holiday writ's quest is started (one at a time). (Without Autodelivery
  -- StartEventQuest does nothing.)
  if isCompleted and eventKind then
    zo_callLater(StartEventQuest, 300)
  end
  local wasWrit = MasterWritsCompanion.Journal.OnQuestRemoved(isCompleted, questIndex, questName)
  -- A writ handed in during a conversation names the mediator, in whatever language: remembered for next time.
  local npc = zo_strformat("<<1>>", GetUnitName("interact") or "")
  if isCompleted and wasWrit and npc ~= "" and GetInteractionType() == INTERACTION_CONVERSATION then
    MasterWritsCompanion.sv.mediators = MasterWritsCompanion.sv.mediators or {}
    MasterWritsCompanion.sv.mediators[npc] = true
  end
  -- The NPC Imperial charity writs go to, as this client names it: the Next step names it from then on.
  if isCompleted and npc ~= "" and eventKind == "imperial" then
    MasterWritsCompanion.sv.imperialNpc = npc
  end
  if conversation then
    if isCompleted then
      conversation.handedIn = conversation.handedIn + 1
    end
    return
  end
  -- Any other quest of normal play costs nothing here.
  -- The writ's state is in its craft's signature, the rewards' slots are marked by the bags: no fresh plan.
  if wasWrit then
    MasterWritsCompanion.Marks.Refresh()
    MasterWritsCompanion.UI.Refresh(true)
  end
end

local function OnQuestAdded(_, questIndex, questName)
  -- The holiday quest the addon just accepted: its name, in the client's language, tells it from now on (its
  -- hand-in step has no data to tell it by).
  if startedEvent and GetGameTimeMilliseconds() - startedEvent.at < STARTED_EVENT_MS and not run then
    MasterWritsCompanion.Journal.LearnEventQuestName(questName, startedEvent.kind)
  end
  startedEvent = nil
  -- Known from its data now (its name learned), so it is still known when handed in.
  local isEvent = MasterWritsCompanion.Journal.IsEventQuest(questIndex)
  -- A holiday quest the addon accepted: its offer window is closed once the quest is in (as for master writs).
  if autodelivery and not eventChat and isEvent
      and GetInteractionType() ~= INTERACTION_NONE then
    ResetChatter()
  end
  MasterWritsCompanion.Journal.OnQuestAdded(questIndex, questName)
  ConfirmQuest(questIndex)
  if not conversation and not MasterWritsCompanion.Activity.IsCrafting() then
    MasterWritsCompanion.UI.Refresh(true)
  end
end

-- After handing in (and after leaving the bank, see Init), the next batch starts by itself when Auto is on.
local function OnChatterEnd()
  eventChat = nil
  if not conversation then return end
  local handedIn = conversation.handedIn
  conversation = nil
  -- What the conversation changed is shown now, in one go.
  MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.UI.Refresh(true)
  if handedIn == 0 then return end
  MasterWritsCompanion.TurnIn.AutoStart()
end

-- Switching Autodelivery on acts at once: at the bank it takes the ready writs (their quests start when it is
-- closed), elsewhere it starts the quests for what is ready in the bag.
function MasterWritsCompanion.TurnIn.SetAutoHandIn(enabled)
  autodelivery = enabled and true or false
  if autodelivery then
    -- Once a session in chat: the panel keeps saying it while both are on.
    if not warnedAboutConflict then warnedAboutConflict = WarnAboutConflicts() end
  else
    StopEventStart()
  end
  if autodelivery and MasterWritsCompanion.Bank.IsPlayerBankOpen() then
    MasterWritsCompanion.Bank.WithdrawReady(true)
  elseif autodelivery then
    -- Master quests first, the holiday one after them (see Finish), or alone when no master one can start.
    MasterWritsCompanion.TurnIn.AutoStart()
  end
  MasterWritsCompanion.UI.Refresh("view")
end

-- Autodelivery switches itself off when turning in clearly isn't what is going on: a crafting station opened
-- (crafting, and maybe a bank trip for materials next), a zone change (away from the mediator and the bank),
-- or nothing left to deliver.
local function SwitchOff()
  if autodelivery then
    autodelivery = false
    StopEventStart()
    MasterWritsCompanion.UI.Refresh("view")
  end
end

-- Holiday work left for Autodelivery (with the Event checkbox): a quest being started, one in the journal, or a
-- ready holiday writ in the bag.
local function EventWorkLeft()
  return MasterWritsCompanion.sv.showEvent and (eventStart ~= nil or ActiveEventQuest() or ReadyEventWrit() ~= nil)
end

-- Something for Autodelivery to do: ready writs in the bag or bank, writ quests, or holiday work.
function MasterWritsCompanion.TurnIn.HasWork(totals, event)
  return totals.bag + totals.bank > 0 or MasterWritsCompanion.Journal.OpenCount() > 0 or run ~= nil
      or EventWorkLeft() or (event ~= nil and event.bank > 0)
end

function MasterWritsCompanion.TurnIn.CheckFinished(totals, event)
  if autodelivery and not MasterWritsCompanion.TurnIn.HasWork(totals, event) then
    SwitchOff()
  end
end

function MasterWritsCompanion.TurnIn.Init()
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Off", EVENT_CRAFTING_STATION_INTERACT, SwitchOff)
  -- Fires after the first login too, when it is off anyway.
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Off", EVENT_PLAYER_ACTIVATED, SwitchOff)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_CHATTER_BEGIN, OnChatter)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_CONVERSATION_UPDATED, OnChatter)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_CHATTER_END, OnChatterEnd)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_QUEST_COMPLETE_DIALOG, OnQuestCompleteDialog)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_QUEST_REMOVED, OnQuestRemoved)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_QUEST_ADDED, OnQuestAdded)
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_CLOSE_BANK, MasterWritsCompanion.TurnIn.AutoStart)
  -- Autodelivery: opening the bank takes the ready writs at once (what Withdraw ready does), so the loop is
  -- just talking to the mediator and, when the bag runs out, to the banker.
  EVENT_MANAGER:RegisterForEvent(EVENT_NS .. "Chat", EVENT_OPEN_BANK, function()
    if MasterWritsCompanion.TurnIn.IsAutoHandIn() then
      -- The bank module learns about the open bank from the same event; let it go first.
      zo_callLater(function() MasterWritsCompanion.Bank.WithdrawReady(true) end, 400)
    end
  end)
end
