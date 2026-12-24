local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Settings = {}

-- Settings (the gear next to the main window's title): the price source, writ options and feedback.
local GOLD = { 0.77, 0.76, 0.62, 1 }
-- The authors as in the manifest, each in their colour.
local AUTHORS = "|cFF77CC@KanashiReinkyatto|r & |cFFD700@KuraidamaSetsuro|r"
-- The price addons under the drop-down: in use, installed, missing.
local USED, INSTALLED, MISSING = MasterWritsCompanion.COLOR.GREEN, "D0D0D0", "6B6B6B"
local MARGIN, HEADING_GAP = 18, 8
-- The boxes of the voucher price colours, as wide as in UI.xml.
local SWATCH_HEIGHT, SWATCH_GAP = 14, 4
local STOP_WIDTH = 52
local window, sourceBox, iconBox

-- Feedback: an in-game mail to the author on their megaserver (only there: mail can't reach another server), or
-- the comments on the addon's ESOUI page.
local FEEDBACK_TO, FEEDBACK_SERVER = "@KanashiReinkyatto", "EU Megaserver"
local FEEDBACK_URL = "https://www.esoui.com/downloads/info5114-MasterWritsCompanion.html#comments"

local function CanMail()
  return GetWorldName() == FEEDBACK_SERVER
end

-- "TTC > ESO-Hub > MM > ATT": the order Auto tries them in, each coloured by what it is now.
local function PriceChain(current)
  local installed = {}
  for _, source in ipairs(MasterWritsCompanion.Price.Sources()) do installed[source] = true end
  local parts = {}
  for _, source in ipairs(MasterWritsCompanion.Price.Known()) do
    local color = source == current and USED or installed[source] and INSTALLED or MISSING
    table.insert(parts, MasterWritsCompanion.Colorize(color, source.short))
  end
  return table.concat(parts, " > ")
end

-- An icon as text: the button's drop-down shows pictures only.
local function IconText(path) return zo_iconFormat(path, 24, 24) end

-- The drop-down shows Auto (and the addon it uses) or the addon picked, over the chain of price addons; without
-- any it is greyed and the supported ones are named instead.
function MasterWritsCompanion.Settings.Refresh()
  if not window then return end
  local Price = MasterWritsCompanion.Price
  local source = Price.Current()
  sourceBox:SetEnabled(source ~= nil)
  if not source then
    sourceBox:SetSelectedItemText(L.SETTINGS_PRICE_NONE)
    window:GetNamedChild("PriceChain"):SetText(string.format(L.SETTINGS_PRICE_SUPPORTED, Price.KnownNames()))
  else
    sourceBox:SetSelectedItemText(Price.IsAuto() and string.format(L.SETTINGS_PRICE_AUTO_OF, source.name) or source.name)
    window:GetNamedChild("PriceChain"):SetText(string.format(L.SETTINGS_PRICE_AUTO_HINT, PriceChain(source)))
  end
  ZO_CheckButton_SetCheckState(window:GetNamedChild("Replace"), MasterWritsCompanion.sv.replaceReagents == true)
  ZO_CheckButton_SetCheckState(window:GetNamedChild("WritTooltip"), MasterWritsCompanion.WritTooltip.IsOn())
  ZO_CheckButton_SetCheckState(window:GetNamedChild("VoucherColor"), MasterWritsCompanion.VoucherColor.IsOn())
  ZO_CheckButton_SetCheckState(window:GetNamedChild("VoucherWindow"), MasterWritsCompanion.VoucherColor.InWindow())
  ZO_CheckButton_SetCheckState(window:GetNamedChild("StoreVoucher"), MasterWritsCompanion.GuildStore.IsOn())
  for index, stop in ipairs(MasterWritsCompanion.VoucherColor.Stops()) do
    local edit = window:GetNamedChild("VoucherStops" .. index .. "Edit")
    edit:SetText(tostring(stop))
    local color = ZO_ColorDef:New(MasterWritsCompanion.VoucherColor.StopColor(index))
    edit:SetColor(color:UnpackRGBA())
    window:GetNamedChild("VoucherStops" .. index .. "Swatch").color:SetColor(color:UnpackRGBA())
  end
  ZO_CheckButton_SetCheckState(window:GetNamedChild("ShowButton"), MasterWritsCompanion.OpenButton.IsOn())
  ZO_CheckButton_SetCheckState(window:GetNamedChild("LockButton"), MasterWritsCompanion.OpenButton.IsLocked())
  iconBox:SetSelectedItemText(IconText(MasterWritsCompanion.OpenButton.Icon()))
  window:GetNamedChild("FeedbackMail"):SetEnabled(CanMail())
end

-- The lines at a heading's sides reach from the window's margins to it.
local function FitHeading(name)
  local title = window:GetNamedChild(name)
  local width = (window:GetWidth() - MARGIN * 2 - title:GetTextWidth()) / 2 - HEADING_GAP
  for _, side in ipairs({ "Left", "Right" }) do
    window:GetNamedChild(name .. side):SetWidth(math.max(0, width))
  end
end

-- As tall as its content. Measured once laid out; nothing is anchored to the window's bottom.
local function FitWindow()
  FitHeading("PriceTitle")
  FitHeading("WritsTitle")
  FitHeading("VoucherTitle")
  FitHeading("ButtonTitle")
  FitHeading("FeedbackTitle")
  local top, bottom = window:GetTop(), window:GetNamedChild("FeedbackMail"):GetBottom()
  if top and bottom and bottom > top then
    window:SetHeight(bottom - top + MARGIN)
  end
end

function MasterWritsCompanion.Settings.Hide()
  if window and not window:IsHidden() then
    window:SetHidden(true)
  end
end

function MasterWritsCompanion.Settings.Toggle()
  ZO_Tooltips_HideTextTooltip()
  if window:IsHidden() then
    MasterWritsCompanion.Settings.Refresh()
    window:SetHidden(false)
    window:BringWindowToTop()
    MasterWritsCompanion.UI.FitTexts(window)
    FitWindow()
  else
    MasterWritsCompanion.Settings.Hide()
  end
end

function MasterWritsCompanion.Settings.SavePosition()
  MasterWritsCompanion.sv.settingsLeft = window:GetLeft()
  MasterWritsCompanion.sv.settingsTop = window:GetTop()
end

-- A colour's gold per voucher typed in: kept if it is between its neighbours, else the box shows the old one again.
-- The voucher colours changed: the guild store list and the window's G/V column show them again.
local function VoucherColorsChanged()
  MasterWritsCompanion.GuildStore.Refresh()
  MasterWritsCompanion.UI.Refresh("view")
end

function MasterWritsCompanion.Settings.OnStopChanged(edit)
  MasterWritsCompanion.VoucherColor.SetStop(edit:GetParent().stopIndex, edit:GetText())
  MasterWritsCompanion.Settings.Refresh()
  VoucherColorsChanged()
end

function MasterWritsCompanion.Settings.OnSwatchEnter(swatch)
  ZO_Tooltips_ShowTextTooltip(swatch, BOTTOM, L.VOUCHER_COLOR_PICK)
end

-- With no menu open, the game takes the cursor away as soon as its dialog closes: given back, since the player is
-- still in the settings.
local function KeepCursor()
  zo_callLater(function()
    if not window:IsHidden() and not SCENE_MANAGER:IsInUIMode() then
      SCENE_MANAGER:SetInUIMode(true)
    end
  end, 0)
end

-- Click: the game's colour picker for this stop's colour (it answers when closed). Right-click: the default.
function MasterWritsCompanion.Settings.OnSwatchClicked(swatch, button)
  local index = swatch.stopIndex
  MasterWritsCompanion.Log("Voucher colour %d: mouse button %s", index, tostring(button))
  local function SetColor(hex)
    MasterWritsCompanion.VoucherColor.SetStopColor(index, hex)
    MasterWritsCompanion.Settings.Refresh()
    VoucherColorsChanged()
  end
  if button == MOUSE_BUTTON_INDEX_RIGHT then
    SetColor(nil)
  elseif button == MOUSE_BUTTON_INDEX_LEFT then
    local r, g, b = ZO_ColorDef:New(MasterWritsCompanion.VoucherColor.StopColor(index)):UnpackRGB()
    MasterWritsCompanion.UI.WithDialogOnTop(function()
      -- No alpha given: no transparency slider.
      COLOR_PICKER:Show(function(newR, newG, newB)
        SetColor(ZO_ColorDef:New(newR, newG, newB):ToHex())
        KeepCursor()
      end, r, g, b)
    end)
  end
end

local function Pick(key)
  MasterWritsCompanion.Price.SetSource(key)
  MasterWritsCompanion.Settings.Refresh()
  FitWindow()
  MasterWritsCompanion.UI.OnPriceSourceChanged()
end

-- The drop-down's items, made as it opens: Auto, then the installed price addons, most popular first; the current
-- choice in yellow.
local function FillSources()
  local Price = MasterWritsCompanion.Price
  local current = not Price.IsAuto() and Price.Current() or nil
  local function Add(text, key, chosen)
    local name = chosen and MasterWritsCompanion.Colorize(MasterWritsCompanion.COLOR.YELLOW, text) or text
    sourceBox:AddItem(sourceBox:CreateItemEntry(name, function() Pick(key) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
  end
  ZO_Tooltips_HideTextTooltip()
  sourceBox:ClearItems()
  Add(L.SETTINGS_PRICE_AUTO, nil, current == nil)
  for _, source in ipairs(Price.Sources()) do
    Add(source.name, source.key, source == current)
  end
  -- ClearItems empties the box's text too.
  MasterWritsCompanion.Settings.Refresh()
end

local function FillIcons()
  iconBox:ClearItems()
  for _, path in ipairs(MasterWritsCompanion.OpenButton.Icons()) do
    iconBox:AddItem(iconBox:CreateItemEntry(IconText(path), function() MasterWritsCompanion.OpenButton.SetIcon(path) end),
      ZO_COMBOBOX_SUPPRESS_UPDATE)
  end
  MasterWritsCompanion.Settings.Refresh()
end

local function OnPriceSourceEnter(control)
  ZO_Tooltips_ShowTextTooltip(control, TOP, string.format(L.SETTINGS_PRICE_SUPPORTED, MasterWritsCompanion.Price.KnownNames()))
end

function MasterWritsCompanion.Settings.MailAuthors()
  if not CanMail() then return end
  -- The mail window is a game window: ours would cover it.
  MasterWritsCompanion.UI.StepAside()
  local subject = "MasterWrits Companion " .. MasterWritsCompanion.VERSION
  MAIL_SEND:ComposeMailTo(FEEDBACK_TO, subject)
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
  sourceBox = ZO_ComboBox_ObjectFromContainer(window:GetNamedChild("PriceSource"))
  sourceBox:SetSortsItems(false)
  sourceBox:SetPreshowDropdownCallback(FillSources)
  sourceBox:SetMouseOverCallbacks(OnPriceSourceEnter, ZO_Tooltips_HideTextTooltip)
  window:GetNamedChild("Addon"):SetText("MasterWrits Companion |c999999v" .. MasterWritsCompanion.VERSION .. "|r")
  window:GetNamedChild("Authors"):SetText(AUTHORS)
  local replace, writTooltip = window:GetNamedChild("Replace"), window:GetNamedChild("WritTooltip")
  ZO_CheckButton_SetLabelText(replace, L.REPLACE_REAGENTS)
  ZO_CheckButton_SetToggleFunction(replace, function(_, checked)
    MasterWritsCompanion.sv.replaceReagents = checked == true
    MasterWritsCompanion.UI.Refresh()
    MasterWritsCompanion.UI.RefreshTotals()
  end)
  ZO_CheckButton_SetLabelText(writTooltip, L.WRIT_TOOLTIP)
  ZO_CheckButton_SetToggleFunction(writTooltip, function(_, checked) MasterWritsCompanion.WritTooltip.SetOn(checked) end)
  local function Check(name, label, toggle)
    local box = window:GetNamedChild(name)
    ZO_CheckButton_SetLabelText(box, label)
    ZO_CheckButton_SetToggleFunction(box, function(_, checked)
      toggle(checked)
      VoucherColorsChanged()
    end)
  end
  Check("VoucherColor", L.VOUCHER_COLOR, MasterWritsCompanion.VoucherColor.SetOn)
  Check("VoucherWindow", L.VOUCHER_WINDOW, MasterWritsCompanion.VoucherColor.SetInWindow)
  Check("StoreVoucher", L.VOUCHER_STORE, MasterWritsCompanion.GuildStore.SetOn)
  local stops = window:GetNamedChild("VoucherStops")
  local count = #MasterWritsCompanion.VoucherColor.Stops()
  local gap = (stops:GetWidth() - count * STOP_WIDTH) / (count - 1)
  for index = 1, count do
    local box = CreateControlFromVirtual("$(parent)", stops, "MasterWritsCompanion_VoucherStop", index)
    box.stopIndex = index
    box:SetAnchor(TOPLEFT, stops, TOPLEFT, (index - 1) * (STOP_WIDTH + gap), 0)
    -- The stop's colour under its box: click to pick another, right-click for the default. A button, since a
    -- press on a plain texture drags the window instead.
    local swatch = WINDOW_MANAGER:CreateControl(stops:GetName() .. index .. "Swatch", stops, CT_BUTTON)
    swatch.stopIndex = index
    swatch:SetDimensions(STOP_WIDTH, SWATCH_HEIGHT)
    swatch:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, SWATCH_GAP)
    swatch:SetMouseEnabled(true)
    swatch:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
    swatch.color = WINDOW_MANAGER:CreateControl(swatch:GetName() .. "Color", swatch, CT_TEXTURE)
    swatch.color:SetAnchorFill(swatch)
    swatch:SetHandler("OnMouseEnter", MasterWritsCompanion.Settings.OnSwatchEnter)
    swatch:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    swatch:SetHandler("OnClicked", MasterWritsCompanion.Settings.OnSwatchClicked)
  end
  iconBox = ZO_ComboBox_ObjectFromContainer(window:GetNamedChild("ButtonIcon"))
  iconBox:SetSortsItems(false)
  iconBox:SetPreshowDropdownCallback(FillIcons)
  local show, lock = window:GetNamedChild("ShowButton"), window:GetNamedChild("LockButton")
  ZO_CheckButton_SetLabelText(show, L.OPEN_BUTTON_SHOW)
  ZO_CheckButton_SetToggleFunction(show, function(_, checked) MasterWritsCompanion.OpenButton.SetOn(checked) end)
  ZO_CheckButton_SetLabelText(lock, L.OPEN_BUTTON_LOCK)
  ZO_CheckButton_SetToggleFunction(lock, function(_, checked) MasterWritsCompanion.OpenButton.SetLocked(checked) end)
  for _, name in ipairs({ "PriceTitle", "WritsTitle", "VoucherTitle", "ButtonTitle", "FeedbackTitle" }) do
    local title = window:GetNamedChild(name)
    for side, points in pairs({ Left = { RIGHT, LEFT, -HEADING_GAP }, Right = { LEFT, RIGHT, HEADING_GAP } }) do
      local line = WINDOW_MANAGER:CreateControl(title:GetName() .. side, window, CT_TEXTURE)
      -- Over the window's dark fill, which would dim it.
      line:SetDrawLayer(DL_OVERLAY)
      line:SetColor(GOLD[1], GOLD[2], GOLD[3], 0.5)
      line:SetDimensions(1, 1)
      line:SetAnchor(points[1], title, points[2], points[3], 0)
    end
  end
  local sv = MasterWritsCompanion.sv
  if sv.settingsLeft then
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.settingsLeft, sv.settingsTop)
  end
end
