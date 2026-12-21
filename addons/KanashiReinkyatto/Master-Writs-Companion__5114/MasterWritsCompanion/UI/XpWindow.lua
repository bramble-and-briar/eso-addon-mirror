local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.XpWindow = {}

-- On the Turn in panel: the experience icon, the experience bonuses on now added up ("+23%") and a round (?).
-- Hovering the (?) shows the checklist of bonuses; a click on it pins the list open, with a close button on top.
-- Each bonus has a (?) of its own: hovering it tells what the bonus is and where it comes from.

local XP_ICON = "/esoui/art/icons/icon_experience.dds"
-- The game's round help icon that tells more on hover (its Golden Pursuits and Skills Advisor use it).
local INFO_ICON = "/esoui/art/miscellaneous/help_icon.dds"
local ON_ICON, OFF_ICON = "/esoui/art/buttons/accept_up.dds", "/esoui/art/buttons/decline_up.dds"
local GOLD = { 0.77, 0.76, 0.62, 1 }
local GREEN, GREY, WHITE = { 0.33, 1, 0.33, 1 }, { 0.6, 0.6, 0.6, 1 }, { 1, 1, 1, 1 }
local YELLOW, RED = { 1, 0.82, 0.2, 1 }, { 1, 0.33, 0.33, 1 }
-- What a hand-in showed: blue, measured and not seen now (see XpBonus.Measured).
local BLUE = { 0.35, 0.68, 1, 1 }
-- The scroll's or ambrosia's timer turns yellow, then red, with this many seconds left.
local TIMER_YELLOW, TIMER_RED = 600, 120
local POPUP_WIDTH, PADDING, ROW_GAP = 330, 14, 8
local STATUS_SIZE, INFO_SIZE, PERCENT_WIDTH, BAR_PADDING = 22, 24, 70, 7
-- The frame on the Turn in panel: its inner margin, the gap before the (?) and the timer line's height.
local FRAME_PADDING, INFO_GAP, TIMER_HEIGHT = 8, 8, 24
-- The experience icon, and under it the scroll's or ambrosia's: the same size, in one column.
local XP_ICON_SIZE = 22
local NAME_WIDTH = POPUP_WIDTH - PADDING * 2 - STATUS_SIZE - 8 - PERCENT_WIDTH - 8 - INFO_SIZE - 6

local block, popup, pinned
local HOVER_NS = MasterWritsCompanion.name .. "XpHover"
local TIMER_NS = MasterWritsCompanion.name .. "XpTimer"
local rows = {}

local function Label(parent, font, color, name)
  local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
  label:SetFont(font)
  label:SetColor(unpack(color))
  return label
end

local function Texture(parent, path, size, name)
  local texture = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
  texture:SetTexture(path)
  texture:SetDimensions(size, size)
  return texture
end

-- A round (?). A button: a texture doesn't get the mouse here.
local function InfoButton(parent, name)
  local icon = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
  icon:SetDimensions(INFO_SIZE, INFO_SIZE)
  icon:SetNormalTexture(INFO_ICON)
  icon:SetMouseOverTexture(INFO_ICON)
  icon:SetPressedTexture(INFO_ICON)
  icon:SetDrawLayer(DL_OVERLAY)
  return icon
end

-- A (?) showing text on hover.
local function InfoIcon(parent, name, side, text)
  local icon = InfoButton(parent, name)
  icon:SetHandler("OnMouseEnter", function(self)
    ZO_Tooltips_ShowTextTooltip(self, side, text(self))
    -- The game's text tooltip, drawn above the list whatever level the game gave it.
    local tooltip = InformationTooltip:GetOwningWindow()
    if tooltip and popup then
      tooltip:SetDrawTier(DT_HIGH)
      tooltip:SetDrawLayer(DL_OVERLAY)
      tooltip:SetDrawLevel(math.max(tooltip:GetDrawLevel(), popup:GetDrawLevel() + 1))
    end
  end)
  icon:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
  return icon
end

-- 0:42, 12:05, 1:12:05.
local function TimeLeft(ending)
  local seconds = math.max(0, math.floor(ending - GetFrameTimeSeconds()))
  local hours, minutes = math.floor(seconds / 3600), math.floor(seconds / 60) % 60
  if hours > 0 then return string.format("%d:%02d:%02d", hours, minutes, seconds % 60) end
  return string.format("%d:%02d", minutes, seconds % 60)
end

local function TotalText(total)
  return total > 0 and ("+" .. MasterWritsCompanion.XpBonus.Percent(total)) or "0%"
end

-- A plain coloured rectangle.
local function Rectangle(parent, name, color, alpha)
  local texture = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
  texture:SetColor(color[1], color[2], color[3], alpha)
  return texture
end

-- A row: the status mark, the name (wraps when long) with an optional grey line under it (time left, Divines),
-- the percent and the (?). Rows are chained top to bottom, each under the one above (or under a heading, whose
-- left edge is the window's); heights come from the texts.
local function CreateRow(index, above, heading)
  local prefix = popup:GetName() .. "Row" .. index
  local row = {}
  row.name = Label(popup, "ZoFontGame", WHITE, prefix .. "Name")
  row.name:SetWidth(NAME_WIDTH)
  if above then
    row.name:SetAnchor(TOPLEFT, above.detail, BOTTOMLEFT, 0, ROW_GAP)
  else
    row.name:SetAnchor(TOPLEFT, heading, BOTTOMLEFT, STATUS_SIZE + 8, 10)
  end
  row.detail = Label(popup, "ZoFontGameSmall", GREY, prefix .. "Detail")
  row.detail:SetWidth(NAME_WIDTH)
  row.detail:SetAnchor(TOPLEFT, row.name, BOTTOMLEFT, 0, 0)
  row.status = Texture(popup, ON_ICON, STATUS_SIZE, prefix .. "Status")
  row.status:SetAnchor(TOPRIGHT, row.name, TOPLEFT, -8, 0)
  -- In place of the mark where the addon can't tell on from off.
  row.dash = Rectangle(popup, prefix .. "Dash", GREY, 1)
  row.dash:SetDimensions(10, 2)
  row.dash:SetAnchor(CENTER, row.status, CENTER, 0, 0)
  row.percent = Label(popup, "ZoFontGameBold", GREY, prefix .. "Percent")
  row.percent:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
  row.percent:SetWidth(PERCENT_WIDTH)
  row.percent:SetAnchor(TOPLEFT, row.name, TOPRIGHT, 8, 0)
  row.info = InfoIcon(popup, prefix .. "Info", RIGHT, function() return row.infoText end)
  row.info:SetAnchor(TOPLEFT, row.percent, TOPRIGHT, 6, -1)
  return row
end

local function CreatePopup()
  popup = WINDOW_MANAGER:CreateTopLevelWindow("MasterWritsCompanion_XpBonuses")
  popup:SetHidden(true)
  popup:SetMouseEnabled(true)
  popup:SetClampedToScreen(true)
  -- Above the main window (tier HIGH, layer OVERLAY, level 1) at level 2, as the addon's other windows; the (?)
  -- hints raise the game's tooltip above it (never BringWindowToTop: that put the list over the tooltip).
  popup:SetDrawTier(DT_HIGH)
  popup:SetDrawLayer(DL_OVERLAY)
  popup:SetDrawLevel(2)
  -- Fixed width; the height follows the content (see FitHeight).
  popup:SetDimensions(POPUP_WIDTH, 200)
  local backdrop = WINDOW_MANAGER:CreateControlFromVirtual(popup:GetName() .. "BG", popup, "ZO_DefaultBackdrop")
  backdrop:SetAnchorFill(popup)
  -- The game's backdrop lets the window under it show through: a dark fill keeps the list readable.
  local fill = WINDOW_MANAGER:CreateControl(popup:GetName() .. "Fill", popup, CT_TEXTURE)
  fill:SetColor(0, 0, 0, 0.95)
  fill:SetAnchor(TOPLEFT, popup, TOPLEFT, 4, 4)
  fill:SetAnchor(BOTTOMRIGHT, popup, BOTTOMRIGHT, -4, -4)
  fill:SetDrawLayer(DL_BACKGROUND)
  popup.title = Label(popup, "ZoFontWinH4", GOLD, popup:GetName() .. "Title")
  popup.title:SetText(L.XP_TITLE)
  popup.title:SetWidth(POPUP_WIDTH - PADDING * 2)
  popup.title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  popup.title:SetAnchor(TOPLEFT, popup, TOPLEFT, PADDING, 10)
  popup.close = WINDOW_MANAGER:CreateControlFromVirtual(popup:GetName() .. "Close", popup, "ZO_CloseButton")
  popup.close:SetAnchor(TOPRIGHT, popup, TOPRIGHT, -8, 8)
  popup.close:SetHandler("OnClicked", function() MasterWritsCompanion.XpWindow.Hide() end)
  -- What the addon sees (counted), then what it can't see, then the total.
  local lines = MasterWritsCompanion.XpBonus.Lines()
  local seen = 0
  for i, line in ipairs(lines) do
    if not line.unseen then
      rows[i] = CreateRow(i, rows[i - 1], popup.title)
      seen = i
    end
  end
  -- What the addon can't see, under a small caption between two lines (their length: RefreshPopup).
  popup.unseenNote = Label(popup, "ZoFontGameSmall", GREY, popup:GetName() .. "UnseenNote")
  popup.unseenNote:SetWidth(POPUP_WIDTH - PADDING * 2)
  popup.unseenNote:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  popup.unseenNote:SetText(L.XP_UNSEEN_NOTE)
  popup.unseenNote:SetAnchor(TOPLEFT, rows[seen].detail, BOTTOMLEFT, -(STATUS_SIZE + 8), 12)
  popup.noteLines = {}
  for i, side in ipairs({ LEFT, RIGHT }) do
    popup.noteLines[i] = Rectangle(popup, popup.unseenNote:GetName() .. "Line" .. i, GOLD, 0.35)
    popup.noteLines[i]:SetHeight(1)
    popup.noteLines[i]:SetAnchor(side, popup.unseenNote, side, 0, 0)
  end
  local last
  for i = seen + 1, #lines do
    rows[i] = CreateRow(i, i > seen + 1 and rows[i - 1] or nil, popup.unseenNote)
    last = rows[i]
  end
  -- What the last hand-in gave beyond the bonuses above, with the time it holds, under a caption of its own.
  popup.measureNote = Label(popup, "ZoFontGameSmall", GREY, popup:GetName() .. "MeasureNote")
  popup.measureNote:SetWidth(POPUP_WIDTH - PADDING * 2)
  popup.measureNote:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  popup.measureNote:SetText(L.XP_MEASURE_NOTE)
  popup.measureNote:SetAnchor(TOPLEFT, last.detail, BOTTOMLEFT, -(STATUS_SIZE + 8), 12)
  for i, side in ipairs({ LEFT, RIGHT }) do
    popup.noteLines[2 + i] = Rectangle(popup, popup.measureNote:GetName() .. "Line" .. i, GOLD, 0.35)
    popup.noteLines[2 + i]:SetHeight(1)
    popup.noteLines[2 + i]:SetAnchor(side, popup.measureNote, side, 0, 0)
  end
  -- Short, with a (?) at the right, as the rows: what it is and when it resets.
  popup.measure = Label(popup, "ZoFontGame", BLUE, popup:GetName() .. "Measure")
  popup.measure:SetWidth(POPUP_WIDTH - PADDING * 2 - INFO_SIZE - 6)
  popup.measure:SetAnchor(TOPLEFT, popup.measureNote, BOTTOMLEFT, 0, 6)
  popup.measureInfo = InfoIcon(popup, popup:GetName() .. "MeasureInfo", RIGHT, function()
    -- Who it works for first, in blue, as the measure itself.
    return MasterWritsCompanion.Colorize(MasterWritsCompanion.COLOR.BLUE, L.XP_MEASURE_CP) .. "\n" .. L.XP_MEASURE_INFO
  end)
  popup.measureInfo:SetAnchor(TOPRIGHT, popup.measureNote, BOTTOMRIGHT, 0, 5)
  popup.measureLeft = Label(popup, "ZoFontGameSmall", GREY, popup:GetName() .. "MeasureLeft")
  popup.measureLeft:SetWidth(POPUP_WIDTH - PADDING * 2)
  popup.measureLeft:SetAnchor(TOPLEFT, popup.measure, BOTTOMLEFT, 0, 0)
  -- The total, in a bar across the foot of the window; its percent stays in the bonuses' column.
  local totalWidth = NAME_WIDTH + STATUS_SIZE + 8
  popup.totalName = Label(popup, "ZoFontGameBold", GOLD, popup:GetName() .. "TotalName")
  popup.totalName:SetText(L.XP_TOTAL)
  popup.totalName:SetWidth(totalWidth)
  -- Under the measure, which starts at the window's left margin (rows start after their mark).
  popup.totalName:SetAnchor(TOPLEFT, popup.measureLeft, BOTTOMLEFT, 0, 12 + BAR_PADDING)
  popup.total = Label(popup, "ZoFontGameBold", GREEN, popup:GetName() .. "Total")
  popup.total:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
  popup.total:SetWidth(PERCENT_WIDTH)
  popup.total:SetAnchor(LEFT, popup.totalName, RIGHT, 8, 0)
  local bar = Rectangle(popup, popup:GetName() .. "Bar", GOLD, 0.14)
  popup.bar = bar
  bar:SetAnchor(TOPLEFT, popup.totalName, TOPLEFT, -(PADDING - 4), -BAR_PADDING)
  bar:SetAnchor(BOTTOMRIGHT, popup.totalName, BOTTOMRIGHT, POPUP_WIDTH - PADDING - 4 - totalWidth, BAR_PADDING)
  local line = Rectangle(popup, bar:GetName() .. "Top", GOLD, 0.5)
  line:SetHeight(1)
  line:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
  line:SetAnchor(TOPRIGHT, bar, TOPRIGHT, 0, 0)
end

-- As tall as its content, whatever the texts wrap to: the bar at its foot, inside the border. Measured
-- from the laid-out controls; nothing is anchored to the window's bottom, so this never loops.
local function FitHeight()
  local top, bottom = popup:GetTop(), popup.bar:GetBottom()
  if top and bottom and bottom > top then
    popup:SetHeight(bottom - top + 4)
  end
end

local function RefreshPopup(lines, total)
  for i, line in ipairs(lines) do
    local row = rows[i]
    -- A row only for when there is something (other experience buffs): empty texts take no height.
    for _, part in ipairs({ row.status, row.percent, row.info }) do part:SetHidden(line.hidden == true) end
    -- What the addon can't see has a dash for a mark: neither on nor off.
    -- Measured at the last hand-in: a blue mark and percent instead (it seems to be on).
    row.dash:SetHidden(line.unseen ~= true or line.measured == true)
    row.status:SetHidden(line.hidden == true or (line.unseen == true and not line.measured))
    row.status:SetTexture((line.on or line.measured) and ON_ICON or OFF_ICON)
    row.status:SetAlpha((line.on or line.measured) and 1 or 0.5)
    row.status:SetColor(unpack(line.measured and BLUE or WHITE))
    local extra = {}
    if line.on and line.ending then table.insert(extra, string.format(L.XP_LEFT, TimeLeft(line.ending))) end
    if line.detail then table.insert(extra, line.detail) end
    row.name:SetText(line.hidden and "" or line.name)
    row.name:SetColor(unpack((line.on or line.measured) and WHITE or GREY))
    -- No grey line: an empty label takes no height.
    row.detail:SetText(line.hidden and "" or table.concat(extra, ", "))
    -- Off or unseen: the usual bonus, signed as the others (its grey says it isn't counted).
    row.percent:SetText(line.on and TotalText(line.percent) or (line.usual ~= "" and "+" .. line.usual or ""))
    -- Yellow: on, but it could be stronger.
    row.percent:SetColor(unpack(line.measured and BLUE or line.partial and YELLOW or line.on and GREEN or GREY))
    row.infoText = line.info
  end
  local hidden, left = MasterWritsCompanion.XpBonus.Measured()
  popup.measure:SetText(not hidden and L.XP_MEASURE_NONE or hidden > 0 and string.format(L.XP_MEASURE_FOUND,
    TotalText(hidden)) or L.XP_MEASURE_ZERO)
  popup.measure:SetColor(unpack(hidden and hidden > 0 and BLUE or GREY))
  popup.measureLeft:SetText(hidden and string.format(L.XP_MEASURE_LEFT, TimeLeft(GetFrameTimeSeconds() + left)) or "")
  for i, note in ipairs({ popup.unseenNote, popup.measureNote }) do
    local lineWidth = (POPUP_WIDTH - PADDING * 2 - note:GetTextWidth()) / 2 - 8
    for k = 1, 2 do popup.noteLines[(i - 1) * 2 + k]:SetWidth(math.max(0, lineWidth)) end
  end
  popup.total:SetText(TotalText(total))
  popup.total:SetColor(unpack(total > 0 and GREEN or GREY))
  -- Only while pinned: it says the list stays and how to close it.
  popup.close:SetHidden(not pinned)
  FitHeight()
end

local function ShowPopup()
  if not popup then CreatePopup() end
  popup:ClearAnchors()
  popup:SetAnchor(BOTTOMRIGHT, block.frame, TOPRIGHT, 0, -6)
  popup:SetHidden(false)
  MasterWritsCompanion.XpWindow.Refresh()
end

-- The list goes with the panel: closing the window or switching panels closes it.
function MasterWritsCompanion.XpWindow.Hide()
  pinned = false
  ZO_Tooltips_HideTextTooltip()
  EVENT_MANAGER:UnregisterForUpdate(HOVER_NS)
  if popup then popup:SetHidden(true) end
end

function MasterWritsCompanion.XpWindow.IsShown()
  return popup ~= nil and not popup:IsHidden()
end

function MasterWritsCompanion.XpWindow.Refresh()
  if not block then return end
  EVENT_MANAGER:UnregisterForUpdate(TIMER_NS)
  if block:IsHidden() then return end
  local lines = MasterWritsCompanion.XpBonus.Lines()
  local total = MasterWritsCompanion.XpBonus.Total(lines)
  block.bonus:SetText(TotalText(total))
  block.bonus:SetColor(unpack(total > 0 and GREEN or GREY))
  block.icon:SetDesaturation(total > 0 and 0 or 1)
  -- In blue next to it, while it holds: what the last hand-in gave beyond that.
  local hidden = MasterWritsCompanion.XpBonus.Measured()
  block.measure:SetText(hidden and hidden > 0 and TotalText(hidden) or "")
  -- The scroll's or ambrosia's time left.
  -- Its own icon, as on the buff bar: which scroll or ambrosia it is, in any language. Its name without one.
  local ending, kind, icon = MasterWritsCompanion.XpBonus.ScrollEnding()
  local hasIcon = ending ~= nil and icon ~= nil and icon ~= ""
  block.timerIcon:SetTexture(hasIcon and icon or "")
  block.timerIcon:SetHidden(not hasIcon)
  -- Next to its icon as the percent is next to the experience icon; its name in front when there is no icon.
  block.timer:ClearAnchors()
  if hasIcon then
    block.timer:SetAnchor(LEFT, block.timerIcon, RIGHT, 4, 0)
  else
    block.timer:SetAnchor(TOPLEFT, block.frame, TOPLEFT, FRAME_PADDING, FRAME_PADDING + INFO_SIZE)
  end
  local format = hasIcon and "%s" or kind == "ambrosia" and L.XP_TIMER_AMBROSIA or L.XP_TIMER_SCROLL
  block.timer:SetText(ending and string.format(format, TimeLeft(ending)) or "")
  local left = ending and ending - GetFrameTimeSeconds() or 0
  block.timer:SetColor(unpack(left < TIMER_RED and RED or left < TIMER_YELLOW and YELLOW or WHITE))
  local width = 26 + block.bonus:GetTextWidth() + (block.measure:GetText() ~= "" and 6 + block.measure:GetTextWidth() or 0)
  block:SetWidth(width)
  -- The frame holds the line (icon and percent at the left, (?) at the right) and the timer under it, and
  -- is as wide as they need. The widest timer of as many characters counts: no twitching as its digits change.
  local line = width + INFO_GAP + INFO_SIZE
  local length = #block.timer:GetText()
  if length ~= block.timerLength then block.timerLength, block.timerWidth = length, 0 end
  block.timerWidth = ending and math.max(block.timerWidth, block.timer:GetTextWidth() + (hasIcon and XP_ICON_SIZE + 4 or 0)) or 0
  block.frame:SetDimensions(math.max(line, block.timerWidth) + FRAME_PADDING,
    INFO_SIZE + FRAME_PADDING * 2 + (ending and (hasIcon and XP_ICON_SIZE + 2 or TIMER_HEIGHT) or 0))
  local listShown = MasterWritsCompanion.XpWindow.IsShown()
  if listShown then RefreshPopup(lines, total) end
  -- Times left tick (the measure's too, so it goes when it ends); with the panel closed the next tick stops here above.
  if ending or listShown or hidden then EVENT_MANAGER:RegisterForUpdate(TIMER_NS, 1000, MasterWritsCompanion.XpWindow.Refresh) end
end

local function OnEnter()
  if not MasterWritsCompanion.XpWindow.IsShown() then ShowPopup() end
end

-- Unpinned, the list stays while the mouse is on the (?) or on the list itself (its own (?) hints included),
-- so the mouse can go from one to the other; it closes once the mouse is on neither.
local function StillHovered()
  -- The list's own margin below it covers the gap between it and the (?).
  return MouseIsOver(block.frame) or MouseIsOver(block.info) or (popup ~= nil and MouseIsOver(popup, 0, 0, 0, 10))
end

local function OnExit()
  if pinned then return end
  EVENT_MANAGER:UnregisterForUpdate(HOVER_NS)
  EVENT_MANAGER:RegisterForUpdate(HOVER_NS, 150, function()
    if pinned or not MasterWritsCompanion.XpWindow.IsShown() then
      EVENT_MANAGER:UnregisterForUpdate(HOVER_NS)
    elseif not StillHovered() then
      MasterWritsCompanion.XpWindow.Hide()
    end
  end)
end

-- The (?) pins the list (with a close button on top), or unpins and closes it.
local function TogglePinned()
  if pinned then
    MasterWritsCompanion.XpWindow.Hide()
  else
    pinned = true
    ShowPopup()
  end
end

function MasterWritsCompanion.XpWindow.Init()
  local section = WINDOW_MANAGER:GetControlByName("MasterWritsCompanion_WindowPanelTurnIn")
  block = WINDOW_MANAGER:CreateControl("MasterWritsCompanion_WindowPanelTurnInXp", section, CT_CONTROL)
  block:SetHeight(INFO_SIZE)
  block:SetHandler("OnEffectivelyShown", MasterWritsCompanion.XpWindow.Refresh)
  -- What holds the block above the Craft button (no lines drawn).
  block.frame = WINDOW_MANAGER:CreateControl(block:GetName() .. "Frame", section, CT_CONTROL)
  block.frame:SetAnchor(BOTTOMRIGHT, section, BOTTOMRIGHT, -8, 18)
  block.icon = Texture(block, XP_ICON, XP_ICON_SIZE, block:GetName() .. "Icon")
  block.icon:SetAnchor(LEFT, block, LEFT, 0, 0)
  block.bonus = Label(block, "ZoFontGameBold", GREY, block:GetName() .. "Bonus")
  block.bonus:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  block.bonus:SetAnchor(LEFT, block.icon, RIGHT, 4, 0)
  block.measure = Label(block, "ZoFontGameBold", BLUE, block:GetName() .. "Measure")
  block.measure:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  block.measure:SetAnchor(LEFT, block.bonus, RIGHT, 6, 0)
  -- Under the line, as big as the percent above it.
  block.timer = Label(block, "ZoFontGameBold", WHITE, block:GetName() .. "Timer")
  -- The (?) is a button: it alone opens the list (hover) and pins it (click).
  block.info = InfoButton(section, block:GetName() .. "Info")
  block:SetAnchor(TOPLEFT, block.frame, TOPLEFT, FRAME_PADDING, FRAME_PADDING)
  block.info:SetAnchor(TOPRIGHT, block.frame, TOPRIGHT, 0, FRAME_PADDING)
  block.timer:SetAnchor(TOPLEFT, block.frame, TOPLEFT, FRAME_PADDING, FRAME_PADDING + INFO_SIZE)
  -- The scroll's or ambrosia's icon, right under the experience icon.
  block.timerIcon = Texture(block, "", XP_ICON_SIZE, block:GetName() .. "TimerIcon")
  block.timerIcon:SetAnchor(TOPLEFT, block.icon, BOTTOMLEFT, 0, 2)
  block.timerIcon:SetHidden(true)
  block.info:SetHandler("OnMouseEnter", OnEnter)
  block.info:SetHandler("OnMouseExit", OnExit)
  block.info:SetHandler("OnClicked", TogglePinned)
end
