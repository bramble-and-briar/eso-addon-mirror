local MasterWritsCompanion = MasterWritsCompanion

-- Drawing order
-- Our windows draw on the highest tier and layer, above the game's UI: main window 1 < Keep materials,
-- Session totals, Settings 2. Tooltips and menus go above them (10). Game windows are otherwise never changed for good:
-- only while one the addon opened itself is up (see WithDialogOnTop), and put back exactly afterwards.
local LEVEL_MAIN, LEVEL_SMALL, LEVEL_OWN_DIALOG, LEVEL_POPUP = 1, 2, 9, 10

local function SetLevel(control, level)
  control:SetDrawTier(DT_HIGH)
  control:SetDrawLayer(DL_OVERLAY)
  control:SetDrawLevel(level)
end

function MasterWritsCompanion.UI.RaisePopups()
  for _, name in ipairs({ "ItemTooltip", "InformationTooltip", "ComparativeTooltip1", "ComparativeTooltip2",
      "PopupTooltip", "ZO_Menu", "ZO_ComboBoxDropdown_Singleton_Keyboard" }) do
    local control = _G[name]
    local owner = control and control.GetOwningWindow and control:GetOwningWindow()
    if owner then
      SetLevel(owner, LEVEL_POPUP)
    end
  end
end

function MasterWritsCompanion.UI.ApplyLayers()
  SetLevel(MasterWritsCompanion_Window, LEVEL_MAIN)
  SetLevel(MasterWritsCompanion_KeyWindow, LEVEL_SMALL)
  SetLevel(MasterWritsCompanion_TotalsWindow, LEVEL_SMALL)
  SetLevel(MasterWritsCompanion_SettingsWindow, LEVEL_SMALL)
end

-- RULE: every game dialog the addon opens itself (a confirmation...) is shown through MasterWritsCompanion.UI.WithDialogOnTop,
-- so it is never under our windows. While it is up, the game's dialog windows and whatever top-level window
-- became visible after `show` are lifted above ours; once all of them are closed, each gets back exactly the
-- tier, layer and level it had. Game windows that aren't dialogs (mail, the browser link prompt) are opened
-- with our window hidden instead.
local SETTLE_CHECKS_MS = { 0, 100, 300, 700, 1500 }
local WATCH_MS, WATCH_LIMIT_MS = 300, 600000
local raised = {}

local function VisibleTopLevels()
  local visible = {}
  for i = 1, GuiRoot:GetNumChildren() do
    local child = GuiRoot:GetChild(i)
    -- Another addon may put a field of its own named IsHidden on its window (a boolean, say): such a window is
    -- skipped, never called.
    local isHidden = child and child.IsHidden
    if type(isHidden) == "function" and not isHidden(child) then
      visible[child] = true
    end
  end
  return visible
end

local function Raise(control)
  local name = control:GetName() or ""
  if raised[control] or name:find("^MasterWritsCompanion_") then return end
  raised[control] = { control:GetDrawTier(), control:GetDrawLayer(), control:GetDrawLevel() }
  MasterWritsCompanion.Log("Dialog on top: %s", name)
  SetLevel(control, LEVEL_OWN_DIALOG)
end

local function RestoreRaised()
  for control, was in pairs(raised) do
    control:SetDrawTier(was[1])
    control:SetDrawLayer(was[2])
    control:SetDrawLevel(was[3])
  end
  raised = {}
end

local function IsDialogWindow(control)
  local name = control:GetName() or ""
  return name:find("Dialog", 1, true) and not name:find("Gamepad", 1, true)
end

function MasterWritsCompanion.UI.WithDialogOnTop(show)
  local before = VisibleTopLevels()
  show()
  local function RaiseNew()
    for control in pairs(VisibleTopLevels()) do
      if not before[control] or IsDialogWindow(control) then Raise(control) end
    end
  end
  for _, delay in ipairs(SETTLE_CHECKS_MS) do
    zo_callLater(RaiseNew, delay)
  end
  -- Levels go back only after the last check, and only once everything raised is closed again.
  local waited = 0
  local name = MasterWritsCompanion.name .. "DialogWatch"
  EVENT_MANAGER:UnregisterForUpdate(name)
  EVENT_MANAGER:RegisterForUpdate(name, WATCH_MS, function()
    waited = waited + WATCH_MS
    if waited < WATCH_LIMIT_MS then
      if waited <= SETTLE_CHECKS_MS[#SETTLE_CHECKS_MS] then return end
      for control in pairs(raised) do
        if not control:IsHidden() then return end
      end
    end
    EVENT_MANAGER:UnregisterForUpdate(name)
    RestoreRaised()
  end)
end
