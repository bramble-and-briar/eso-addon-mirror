local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
local C, Color = MasterWritsCompanion.COLOR, MasterWritsCompanion.Colorize
local GOLD = MasterWritsCompanion.UI.Common.GOLD
MasterWritsCompanion.TurnInPanel = {}

-- The Turn in panel: writs and quests by craft, the next step, the bank and quest buttons.
local panel

local TURN_IN_CRAFTS = { "blacksmithing", "clothier", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning" }
local TURN_IN_COLUMNS = { { key = "craft", title = L.TI_CRAFT, x = 0, width = 120 },
  { key = "quest", title = L.TI_QUEST, x = 125, width = 90 },
  { key = "bag", title = L.TI_BAG, x = 220, width = 60 }, { key = "bank", title = L.TI_BANK, x = 285, width = 60 },
  { key = "notReady", title = L.TI_NOT_READY, x = 350, width = 75 } }
local TURN_IN_ROW_HEIGHT = 22
local turnInCells = {}

local function TurnInCell(parent, row, column)
  local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
  label:SetFont(row == 0 and "ZoFontGameSmall" or "ZoFontGame")
  label:SetDimensions(column.width, TURN_IN_ROW_HEIGHT)
  label.mwcFit = true
  label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  local left = column.key == "craft" or column.key == "quest"
  label:SetHorizontalAlignment(left and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
  label:SetAnchor(TOPLEFT, parent, TOPLEFT, column.x, row * TURN_IN_ROW_HEIGHT)
  return label
end

-- Set on every Turn in refresh: Autodelivery has nothing to do (its box is disabled).
local autodeliveryIdle = false

function MasterWritsCompanion.TurnInPanel.Init(mainPanel)
  panel = mainPanel
  local section = panel:GetNamedChild("TurnIn")
  local tableControl = section:GetNamedChild("Table")
  tableControl:SetWidth(430)
  for _, column in ipairs(TURN_IN_COLUMNS) do
    local header = TurnInCell(tableControl, 0, column)
    header:SetColor(unpack(GOLD))
    header:SetText(column.title)
  end
  for row, craft in ipairs(TURN_IN_CRAFTS) do
    turnInCells[craft] = {}
    for _, column in ipairs(TURN_IN_COLUMNS) do
      turnInCells[craft][column.key] = TurnInCell(tableControl, row, column)
    end
    turnInCells[craft].craft:SetText(L.CRAFT[craft])
  end
  -- Holiday writs (Event checkbox on) get a row of their own under the crafts.
  turnInCells.event = {}
  for _, column in ipairs(TURN_IN_COLUMNS) do
    turnInCells.event[column.key] = TurnInCell(tableControl, #TURN_IN_CRAFTS + 1, column)
  end
  turnInCells.event.craft:SetText(L.TI_HOLIDAY)
  section:GetNamedChild("NextTitle"):SetColor(unpack(GOLD))
  local auto = section:GetNamedChild("AutoHandIn")
  ZO_CheckButton_SetLabelText(auto, L.AUTODELIVERY)
  auto:SetHandler("OnMouseEnter", function(self)
    ZO_Tooltips_ShowTextTooltip(self, LEFT, L.AUTODELIVERY_TOOLTIP
      .. (autodeliveryIdle and "\n\n" .. MasterWritsCompanion.Colorize(C.ORANGE, L.AUTODELIVERY_NOTHING) or ""))
  end)
  auto:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
  ZO_CheckButton_SetCheckState(auto, false)
  ZO_CheckButton_SetToggleFunction(auto, function(_, checked) MasterWritsCompanion.TurnIn.SetAutoHandIn(checked) end)
  local open = section:GetNamedChild("OpenRewards")
  ZO_CheckButton_SetLabelText(open, L.OPEN_REWARDS)
  open:SetHandler("OnMouseEnter", function(self) ZO_Tooltips_ShowTextTooltip(self, LEFT, L.OPEN_REWARDS_TOOLTIP) end)
  open:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
  ZO_CheckButton_SetToggleFunction(open, function(_, checked) MasterWritsCompanion.Rewards.SetOn(checked) end)
end

-- The advice and its color: yellow = wait (something is running), green = go hand in at the mediator,
-- blue = bank work, orange = press a button here, grey = nothing to do.
local STEP_COLOR = { wait = C.YELLOW, mediator = C.GREEN, bank = C.BLUE, button = C.ORANGE, idle = C.GREY }

local function NextTurnInStep(totals, event)
  local activity = MasterWritsCompanion.Activity.Current()
  if activity then return activity.detail, "wait" end
  local quests = MasterWritsCompanion.TurnIn.ActiveCraftingQuests()
  local startable = MasterWritsCompanion.TurnIn.MasterStartable(MasterWritsCompanion.UI.AllGroups())
  local bank = totals.bank + event.bank
  if MasterWritsCompanion.Bank.IsPlayerBankOpen() then
    local auto = MasterWritsCompanion.TurnIn.IsAutoHandIn()
    if bank > 0 then
      return auto and string.format(L.STEP_TAKING, bank)
        or string.format(L.STEP_PRESS_WITHDRAW, bank), "bank"
    end
    if totals.bag > 0 or event.bag > 0 then
      return auto and L.STEP_CLOSE_BANK_AUTO or L.STEP_CLOSE_BANK, "bank"
    end
    return L.STEP_NOTHING_IN_BANK, "idle"
  end
  if startable > 0 and not MasterWritsCompanion.TurnIn.IsAutoHandIn() then
    return string.format(L.STEP_START_MORE, startable), "button"
  end
  if quests > 0 then
    return string.format(L.STEP_MEDIATOR, quests), "mediator"
  end
  if startable > 0 then return string.format(L.STEP_START, startable), "button" end
  if totals.bank > 0 then
    return string.format(L.STEP_OPEN_BANK, totals.bank,
      MasterWritsCompanion.TurnIn.IsAutoHandIn() and L.STEP_TAKEN_AT_ONCE or ""), "bank"
  end
  -- Holiday writs in the bank: only once the holiday quest in hand (if any) is dealt with, see EventTurnInStep.
  if event.bank > 0 and not MasterWritsCompanion.TurnIn.EventState() then
    return string.format(L.STEP_OPEN_BANK_HOLIDAY, event.bank,
      MasterWritsCompanion.TurnIn.IsAutoHandIn() and L.STEP_TAKEN_AT_ONCE or ""), "bank"
  end
  if totals.notReady > 0 then return L.STEP_CRAFT_FIRST, "idle" end
  return L.STEP_ALL_DONE, "idle"
end

-- The holiday quest's line in the Turn in panel (Event checkbox on), or nil.
-- Imperial charity writs go to one NPC (named as the client last showed it, else as the language file has it).
local function ImperialNpc()
  return MasterWritsCompanion.sv.imperialNpc or L.IMPERIAL_NPC
end

local function EventTurnInStep()
  local state, name, kind = MasterWritsCompanion.TurnIn.EventState()
  if state == "starting" then
    return string.format(L.STEP_EVENT_STARTING, name)
  elseif state == "deliver" and kind == "imperial" then
    return string.format(L.STEP_EVENT_DELIVER_IMPERIAL, name, ImperialNpc())
  elseif state == "deliver" then
    return string.format(L.STEP_EVENT_DELIVER, name)
  elseif state == "craft" then
    return string.format(L.STEP_EVENT_CRAFT, name)
  elseif state == "ready" then
    return MasterWritsCompanion.TurnIn.IsAutoHandIn() and string.format(L.STEP_EVENT_READY_AUTO, name)
      or string.format(L.STEP_EVENT_READY, name)
  end
end

local EVENT_SHORT_STEP = { starting = L.SHORT_EVENT_STARTING, deliver = L.SHORT_EVENT_DELIVER,
  craft = L.SHORT_EVENT_CRAFT, ready = L.SHORT_EVENT_READY }

-- The same advice in two words, for the progress bar: what to do now in the turn-in loop.
local function ShortTurnInStep(totals, event)
  local startable = MasterWritsCompanion.TurnIn.MasterStartable(MasterWritsCompanion.UI.AllGroups())
  if MasterWritsCompanion.Bank.IsPlayerBankOpen() then
    if totals.bank + event.bank > 0 then return L.SHORT_WITHDRAW end
    return startable > 0 and L.SHORT_CLOSE_BANK or L.SHORT_NOTHING_IN_BANK
  end
  if startable > 0 and not MasterWritsCompanion.TurnIn.IsAutoHandIn() then return L.SHORT_START end
  if MasterWritsCompanion.TurnIn.ActiveCraftingQuests() > 0 then return L.SHORT_MEDIATOR end
  if startable > 0 then return L.SHORT_START end
  if totals.bank > 0 then return L.SHORT_OPEN_BANK end
  local state, _, kind = MasterWritsCompanion.TurnIn.EventState()
  local eventStep = state == "deliver" and kind == "imperial" and ImperialNpc() or EVENT_SHORT_STEP[state or ""]
  if eventStep then return eventStep end
  if event.bank > 0 then return L.SHORT_OPEN_BANK end
  return totals.notReady > 0 and L.SHORT_CRAFT_REST or L.SHORT_ALL_TURNED_IN
end

-- While the Turn in panel is open, the bar follows the session's hand-ins: turned in / turned in + ready left.
function MasterWritsCompanion.UI.TurnInProgress()
  if MasterWritsCompanion.sv.panel ~= "TurnIn" or MasterWritsCompanion.sv.tab == "sealed" then return nil end
  local _, totals, event = MasterWritsCompanion.TurnIn.Counts(MasterWritsCompanion.UI.AllGroups())
  local turned = (MasterWritsCompanion.Journal.Completed())
  local active = 0
  for _, group in ipairs(MasterWritsCompanion.UI.AllGroups()) do
    active = active + group.activeCount
  end
  local all = turned + active + totals.bag + totals.bank
  return turned, math.max(all, 1), string.format("%s  ·  %d / %d", ShortTurnInStep(totals, event), turned, all)
end

function MasterWritsCompanion.UI.ImportQuests()
  local imported, unmatched = MasterWritsCompanion.Journal.ImportQuests(MasterWritsCompanion.UI.AllGroups())
  MasterWritsCompanion.Print(L.IMPORTED, imported)
  for _, text in ipairs(unmatched) do
    MasterWritsCompanion.Print(L.NOT_IMPORTED, text)
  end
  MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.UI.Refresh()
end

local function SetButtonEnabled(button, enabled)
  button:SetEnabled(enabled)
  button:SetAlpha(enabled and 1 or 0.45)
end

-- While the panel warns about another addon handing in, its setting is looked at every second (one table read):
-- turned off there, the warning goes at once. Nothing runs while there is no warning.
local CONFLICT_WATCH_MS = 1000
local function WatchConflicts(shown)
  local name = MasterWritsCompanion.name .. "ConflictWatch"
  EVENT_MANAGER:UnregisterForUpdate(name)
  if not shown then return end
  EVENT_MANAGER:RegisterForUpdate(name, CONFLICT_WATCH_MS, function()
    if not MasterWritsCompanion.UI.IsShown() or MasterWritsCompanion.sv.panel ~= "TurnIn" then
      EVENT_MANAGER:UnregisterForUpdate(name)
    elseif not MasterWritsCompanion.TurnIn.IsAutoHandIn() or #MasterWritsCompanion.TurnIn.ConflictingAddons() == 0 then
      EVENT_MANAGER:UnregisterForUpdate(name)
      MasterWritsCompanion.UI.Refresh("view")
    end
  end)
end

function MasterWritsCompanion.TurnInPanel.Refresh(groups)
  local section = panel:GetNamedChild("TurnIn")
  local byCraft, totals, event = MasterWritsCompanion.TurnIn.Counts(groups)
  local active = MasterWritsCompanion.TurnIn.ActiveCrafts()
  local progress = MasterWritsCompanion.TurnIn.Progress()
  for _, craft in ipairs(TURN_IN_CRAFTS) do
    local counts = byCraft[craft] or { bag = 0, bank = 0, notReady = 0 }
    local cells = turnInCells[craft]
    if progress and progress.craft == craft and not active[craft] then
      cells.quest:SetText(Color(C.YELLOW, L.TI_STARTING))
    elseif active[craft] then
      cells.quest:SetText(Color(C.ORANGE, L.TI_ACTIVE))
    else
      cells.quest:SetText(Color(C.GREY, "—"))
    end
    cells.bag:SetText(counts.bag > 0 and Color(C.GREEN, counts.bag) or Color(C.GREY, "0"))
    cells.bank:SetText(counts.bank > 0 and Color(C.BLUE, counts.bank) or Color(C.GREY, "0"))
    cells.notReady:SetText(Color(C.GREY, counts.notReady))
  end
  local eventCells = turnInCells.event
  for _, cell in pairs(eventCells) do
    cell:SetHidden(not MasterWritsCompanion.sv.showEvent)
  end
  if MasterWritsCompanion.sv.showEvent then
    local state = MasterWritsCompanion.TurnIn.EventState()
    eventCells.quest:SetText(state == "starting" and Color(C.YELLOW, L.TI_STARTING)
      or (state == "deliver" or state == "craft") and Color(C.ORANGE, L.TI_ACTIVE) or Color(C.GREY, "—"))
    eventCells.bag:SetText(event.bag > 0 and Color(C.GREEN, event.bag) or Color(C.GREY, "0"))
    eventCells.bank:SetText(event.bank > 0 and Color(C.BLUE, event.bank) or Color(C.GREY, "0"))
    eventCells.notReady:SetText(Color(C.GREY, event.notReady))
  end
  local _, questCount, unknown = MasterWritsCompanion.TurnIn.ActiveCrafts()
  section:GetNamedChild("Info"):SetText(string.format(L.TURNIN_INFO,
    questCount, unknown > 0 and string.format(L.TURNIN_UNKNOWN_CRAFT, unknown) or "", (MasterWritsCompanion.Journal.Completed())))
  MasterWritsCompanion.TurnIn.CheckFinished(totals, event)
  local autoBox = section:GetNamedChild("AutoHandIn")
  ZO_CheckButton_SetCheckState(autoBox, MasterWritsCompanion.TurnIn.IsAutoHandIn())
  -- Nothing to deliver: it can't be switched on (it would go off at once), the tooltip says why.
  autodeliveryIdle = not MasterWritsCompanion.TurnIn.IsAutoHandIn() and not MasterWritsCompanion.TurnIn.HasWork(totals, event)
  ZO_CheckButton_SetEnableState(autoBox, not autodeliveryIdle)
  ZO_CheckButton_SetCheckState(section:GetNamedChild("OpenRewards"), MasterWritsCompanion.Rewards.IsOn())
  local step, kind = NextTurnInStep(totals, event)
  -- The holiday quest's step: replaces an idle master writ step, else its own line (not for a merely ready writ).
  local eventStep = EventTurnInStep()
  if eventStep and kind == "idle" then
    step, kind = eventStep, "mediator"
  elseif eventStep and MasterWritsCompanion.TurnIn.EventState() ~= "ready" then
    step = step .. "\n" .. Color(C.PURPLE, eventStep)
  end
  local conflicts = MasterWritsCompanion.TurnIn.IsAutoHandIn() and MasterWritsCompanion.TurnIn.ConflictingAddons() or {}
  if #conflicts > 0 then
    step = step .. "\n" .. Color(C.RED, string.format(L.CONFLICT_PANEL, table.concat(conflicts, ", "))) .. " "
      .. Color(C.BLUE, L.OPEN_ITS_SETTINGS)
  end
  -- With a warning the text is a link to that addon's setting.
  local nextLabel = section:GetNamedChild("Next")
  nextLabel:SetText(Color(STEP_COLOR[kind], step))
  nextLabel:SetMouseEnabled(#conflicts > 0)
  if not nextLabel.linkSet then
    nextLabel.linkSet = true
    nextLabel:SetHandler("OnMouseUp", function(_, button, upInside)
      if upInside and button == MOUSE_BUTTON_INDEX_LEFT then MasterWritsCompanion.TurnIn.OpenDolgubonSettings() end
    end)
  end
  WatchConflicts(#conflicts > 0)
  local bankOpen, busy = MasterWritsCompanion.Bank.IsPlayerBankOpen(), MasterWritsCompanion.Activity.Current() ~= nil
  SetButtonEnabled(section:GetNamedChild("Withdraw"), bankOpen and not busy and totals.bank > 0)
  SetButtonEnabled(section:GetNamedChild("Deposit"), bankOpen and not busy)
  local untracked = #MasterWritsCompanion.Journal.UntrackedQuests()
  SetButtonEnabled(section:GetNamedChild("Import"), not busy and untracked > 0)
  local import = section:GetNamedChild("Import")
  import:SetText(untracked > 0 and string.format(L.BUTTON_IMPORT_COUNT, untracked) or L.BUTTON_IMPORT)
  -- Quests outside the session don't reserve their items: make that hard to miss.
  if untracked > 0 then
    import:SetNormalFontColor(ZO_ColorDef:New(C.ORANGE):UnpackRGBA())
  else
    import:SetNormalFontColor(unpack(GOLD))
  end
  local startable = MasterWritsCompanion.TurnIn.StartableCrafts(groups)
  SetButtonEnabled(section:GetNamedChild("Start"), not bankOpen and not busy and startable > 0)
  section:GetNamedChild("Start"):SetText(startable > 0 and string.format(L.BUTTON_START_COUNT, startable) or L.BUTTON_START)
  MasterWritsCompanion.XpWindow.Refresh()
end
