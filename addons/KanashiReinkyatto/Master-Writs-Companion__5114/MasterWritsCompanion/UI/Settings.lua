local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Settings = {}

-- Settings (the gear next to the main window's title): the price source and feedback.
local GOLD = { 0.77, 0.76, 0.62, 1 }
local window

-- Feedback: an in-game mail to the author on their megaserver (only there: mail can't reach another server), or
-- the comments on the addon's ESOUI page.
local FEEDBACK_TO, FEEDBACK_SERVER = "@KanashiReinkyatto", "EU Megaserver"
local FEEDBACK_URL = "https://www.esoui.com/downloads/info5114-MasterWritsCompanion.html#comments"

local function CanMail()
  return GetWorldName() == FEEDBACK_SERVER
end

-- The drop-down shows Auto (and the addon it uses) or the addon picked; without any price addon it is greyed and
-- the hint names the supported ones. Under it: what Auto means, the order the addons are tried in.
function MasterWritsCompanion.Settings.Refresh()
  if not window then return end
  local Price = MasterWritsCompanion.Price
  local source = Price.Current()
  local box = window:GetNamedChild("PriceSource")
  local text = box:GetNamedChild("Text")
  if not source then
    text:SetText(L.SETTINGS_PRICE_NONE)
    text:SetColor(0.6, 0.6, 0.6, 1)
    window:GetNamedChild("PriceHint"):SetText(string.format(L.SETTINGS_PRICE_SUPPORTED, Price.KnownNames()))
  else
    text:SetText(Price.IsAuto() and string.format(L.SETTINGS_PRICE_AUTO_OF, source.name) or source.name)
    text:SetColor(1, 1, 1, 1)
    window:GetNamedChild("PriceHint"):SetText(L.SETTINGS_PRICE_HINT)
  end
  box:GetNamedChild("Arrow"):SetHidden(source == nil)
  window:GetNamedChild("PriceAuto"):SetText(string.format(L.SETTINGS_PRICE_AUTO_HINT, Price.KnownNames(true, " > ")))
  local mail = window:GetNamedChild("FeedbackMail")
  mail:SetEnabled(CanMail())
end

function MasterWritsCompanion.Settings.IsShown()
  return window ~= nil and not window:IsHidden()
end

function MasterWritsCompanion.Settings.Hide()
  if window and not window:IsHidden() then
    window:SetHidden(true)
    ClearMenu()
  end
end

function MasterWritsCompanion.Settings.Toggle()
  ZO_Tooltips_HideTextTooltip()
  if window:IsHidden() then
    MasterWritsCompanion.Settings.Refresh()
    window:SetHidden(false)
    window:BringWindowToTop()
    MasterWritsCompanion.UI.FitTexts(window)
  else
    MasterWritsCompanion.Settings.Hide()
  end
end

function MasterWritsCompanion.Settings.SavePosition()
  MasterWritsCompanion.sv.settingsLeft = window:GetLeft()
  MasterWritsCompanion.sv.settingsTop = window:GetTop()
end

local function Pick(key)
  MasterWritsCompanion.Price.SetSource(key)
  MasterWritsCompanion.Settings.Refresh()
  MasterWritsCompanion.UI.OnPriceSourceChanged()
end

-- Auto, then the installed price addons, most popular first; the current choice in yellow.
function MasterWritsCompanion.Settings.ShowPriceSourceMenu(control)
  local Price = MasterWritsCompanion.Price
  local sources = Price.Sources()
  if #sources == 0 then return end
  local current = not Price.IsAuto() and Price.Current() or nil
  local function Label(text, chosen)
    return chosen and MasterWritsCompanion.Colorize(MasterWritsCompanion.COLOR.YELLOW, text) or text
  end
  ClearMenu()
  AddMenuItem(Label(L.SETTINGS_PRICE_AUTO, current == nil), function() Pick(nil) end)
  for _, source in ipairs(sources) do
    AddMenuItem(Label(source.name, source == current), function() Pick(source.key) end)
  end
  ShowMenu(control)
end

function MasterWritsCompanion.Settings.OnPriceSourceEnter(control)
  local highlight = control:GetNamedChild("Highlight")
  highlight:SetColor(GOLD[1], GOLD[2], GOLD[3], 0.15)
  highlight:SetHidden(MasterWritsCompanion.Price.Current() == nil)
  ZO_Tooltips_ShowTextTooltip(control, BOTTOM,
    string.format(L.SETTINGS_PRICE_SUPPORTED, MasterWritsCompanion.Price.KnownNames()))
end

function MasterWritsCompanion.Settings.OnPriceSourceExit(control)
  control:GetNamedChild("Highlight"):SetHidden(true)
  ZO_Tooltips_HideTextTooltip()
end

function MasterWritsCompanion.Settings.MailAuthors()
  if not CanMail() then return end
  -- The mail window is a game window: ours would cover it.
  MasterWritsCompanion.UI.StepAside()
  local subject = "MasterWrits Companion " .. MasterWritsCompanion.VERSION
  if MAIL_SEND and MAIL_SEND.ComposeMailTo then
    MAIL_SEND:ComposeMailTo(FEEDBACK_TO, subject)
  else
    SCENE_MANAGER:Show("mailSend")
  end
end

function MasterWritsCompanion.Settings.OnMailEnter(control)
  if not CanMail() then
    ZO_Tooltips_ShowTextTooltip(control, TOP, L.FEEDBACK_MAIL_EU_ONLY)
  end
end

function MasterWritsCompanion.Settings.OpenESOUI()
  -- The game's link prompt can't be lifted reliably: our windows step aside for it.
  MasterWritsCompanion.UI.StepAside()
  RequestOpenUnsafeURL(FEEDBACK_URL)
end

function MasterWritsCompanion.Settings.Init()
  window = MasterWritsCompanion_SettingsWindow
  window:GetNamedChild("Solid"):SetColor(0, 0, 0, 0.85)
  window:GetNamedChild("Version"):SetText("v" .. MasterWritsCompanion.VERSION)
  local sv = MasterWritsCompanion.sv
  if sv.settingsLeft then
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.settingsLeft, sv.settingsTop)
  end
end
