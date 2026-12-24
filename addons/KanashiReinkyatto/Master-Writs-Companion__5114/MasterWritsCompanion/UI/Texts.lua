local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L

-- Texts of the windows' fixed controls (UI.xml carries none: they come from the language file).
local CONTROL_TEXTS = {
  MasterWritsCompanion_KeyWindowTitle = "KEEP_MATERIALS", MasterWritsCompanion_KeyWindowHint = "KEEP_HINT",
  MasterWritsCompanion_TotalsWindowTitle = "SESSION_TOTALS", MasterWritsCompanion_TotalsWindowHint = "SESSION_TOTALS_HINT",
  MasterWritsCompanion_SettingsWindowTitle = "SETTINGS", MasterWritsCompanion_SettingsWindowPriceTitle = "SETTINGS_PRICE",
  MasterWritsCompanion_SettingsWindowFeedbackTitle = "FEEDBACK", MasterWritsCompanion_SettingsWindowFeedbackHint = "SETTINGS_FEEDBACK_HINT",
  MasterWritsCompanion_SettingsWindowPriceHint = "SETTINGS_PRICE_HINT", MasterWritsCompanion_SettingsWindowWritsTitle = "SETTINGS_WRITS",
  MasterWritsCompanion_SettingsWindowReplaceHint = "REPLACE_REAGENTS_HINT", MasterWritsCompanion_SettingsWindowTooltipHint = "WRIT_TOOLTIP_HINT",
  MasterWritsCompanion_SettingsWindowVoucherTitle = "SETTINGS_VOUCHER", MasterWritsCompanion_SettingsWindowVoucherHint = "VOUCHER_HINT",
  MasterWritsCompanion_SettingsWindowButtonTitle = "OPEN_BUTTON", MasterWritsCompanion_SettingsWindowButtonHint = "OPEN_BUTTON_HINT",
  MasterWritsCompanion_SettingsWindowFeedbackMail = "BUTTON_FEEDBACK_MAIL", MasterWritsCompanion_SettingsWindowFeedbackESOUI = "BUTTON_FEEDBACK_ESOUI",
  MasterWritsCompanion_WindowKeyItems = "KEEP_MATERIALS", MasterWritsCompanion_WindowDeselectUnprofitable = "DESELECT_KEPT",
  MasterWritsCompanion_WindowPanelStatsReset = "RESET_SESSION", MasterWritsCompanion_WindowPanelStatsTotals = "BUTTON_SESSION_TOTALS",
  MasterWritsCompanion_WindowPanelTurnInWithdraw = "BUTTON_WITHDRAW_READY", MasterWritsCompanion_WindowPanelTurnInStart = "BUTTON_START",
  MasterWritsCompanion_WindowPanelTurnInDeposit = "BUTTON_DEPOSIT_LEFTOVERS", MasterWritsCompanion_WindowPanelTurnInImport = "BUTTON_IMPORT",
  MasterWritsCompanion_WindowPanelTurnInNextTitle = "NEXT_STEP",
  MasterWritsCompanion_WindowMaterialsToggle = "BUTTON_MATERIALS", MasterWritsCompanion_WindowStatsToggle = "BUTTON_STATS",
  MasterWritsCompanion_WindowTurnInToggle = "BUTTON_TURN_IN", MasterWritsCompanion_WindowCraft = "BUTTON_CRAFT", MasterWritsCompanion_WindowStop = "BUTTON_STOP",
  MasterWritsCompanion_WindowDepositAll = "BUTTON_DEPOSIT_ALL", MasterWritsCompanion_WindowWithdrawAll = "BUTTON_WITHDRAW_ALL",
  MasterWritsCompanion_WindowWithdrawMarked = "BUTTON_WITHDRAW_MARKED", MasterWritsCompanion_WindowOpenSealed = "BUTTON_OPEN_SEALED",
  MasterWritsCompanion_WindowDepositWrits = "BUTTON_DEPOSIT_WRITS", MasterWritsCompanion_WindowWithdrawSealed = "BUTTON_WITHDRAW_SEALED",
  MasterWritsCompanion_WindowStoreMarked = "BUTTON_STORE_MARKED",
}

function MasterWritsCompanion.UI.ApplyControlTexts()
  for name, key in pairs(CONTROL_TEXTS) do
    local control = _G[name]
    if control and L[key] then
      control:SetText(L[key])
    end
  end
end

-- Text that doesn't fit gets a smaller font step by step: buttons always, labels marked mwcFit.
local FIT_BUTTON_FONT = "$(BOLD_FONT)|%d|soft-shadow-thick"
local FIT_LABEL_FONT = "$(MEDIUM_FONT)|%d|soft-shadow-thin"
local FIT_SIZES = { 20, 19, 18, 17, 16, 15, 14, 13, 12 }
local FIT_BUTTON_PADDING = 14

-- The text's width on one line: a fixed-width label wraps or cuts it, so its rendered width can't tell.
local function OneLineWidth(label, text)
  local width = label:GetTextWidth()
  local full = label:GetStringWidth(text)
  if type(full) == "number" then
    width = math.max(width, full / GetUIGlobalScale())
  end
  return width
end

local function FitText(control, label, room, fontPattern)
  local text = label:GetText() or ""
  if text == "" or control.mwcFitText == text then return end
  control.mwcFitText = text
  if room <= 0 or OneLineWidth(label, text) <= room then return end
  local height = label:GetFontHeight()
  local current = type(height) == "number" and height or 99
  for _, size in ipairs(FIT_SIZES) do
    if size < current then
      control:SetFont(string.format(fontPattern, size))
      if OneLineWidth(label, text) <= room then return end
    end
  end
end

local function FitButton(button)
  local label = button.GetLabelControl and button:GetLabelControl()
  if label then
    FitText(button, label, button:GetWidth() - FIT_BUTTON_PADDING, FIT_BUTTON_FONT)
  end
end

-- Every text button and marked label of our windows, the list rows left out.
local function FitTextsIn(control)
  for i = 1, control:GetNumChildren() do
    local child = control:GetChild(i)
    if child and child:GetName() ~= "MasterWritsCompanion_WindowList" then
      local kind = child:GetType()
      if kind == CT_BUTTON then
        FitButton(child)
      elseif kind == CT_LABEL and child.mwcFit then
        FitText(child, child, child:GetWidth(), FIT_LABEL_FONT)
      else
        FitTextsIn(child)
      end
    end
  end
end

function MasterWritsCompanion.UI.FitAll()
  for _, name in ipairs({ "MasterWritsCompanion_Window", "MasterWritsCompanion_KeyWindow", "MasterWritsCompanion_TotalsWindow",
      "MasterWritsCompanion_SettingsWindow" }) do
    if _G[name] then FitTextsIn(_G[name]) end
  end
end

function MasterWritsCompanion.UI.FitTexts(control)
  FitTextsIn(control)
end
