local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
local Common = MasterWritsCompanion.UI.Common
local GOLD, ROW_TYPE, Number = Common.GOLD, Common.ROW_TYPE, Common.Number

-- The keybinding keeps its first name (MWB_TOGGLE): the game stores the key a player bound under it.
ZO_CreateStringId("SI_BINDING_NAME_MWB_TOGGLE", L.BINDING_TOGGLE)

local ROW_HEIGHT = 34
local FOOTER_HEIGHT = 56
-- Narrower would squeeze the name column to nothing once the Set/Style/Trait columns are shown.
local MIN_WIDTH, MIN_HEIGHT = 1100, 560
local PANEL_HEIGHTS = { Materials = 285, Stats = 160, TurnIn = 252 }
-- The Materials panel can be resized by dragging the splitter above it; the list keeps at least this much.
local RESIZABLE_PANELS = { Materials = true }
local MIN_PANEL_HEIGHT, MIN_LIST_HEIGHT = 140, 100
local LIST_TOP = 130
local PANEL_GAP = 6
-- Inventory events come in bursts; refresh once after they calm down.
local REFRESH_DELAY_MS = 400
-- Same order and icons as the game's craft bag tabs.
local TABS = {
  { type = "all", label = L.TAB_ALL, icon = "inventory_tabicon_all" },
  { type = "blacksmithing", label = L.CRAFT_TAB.blacksmithing, icon = "inventory_tabicon_craftbag_blacksmithing" },
  { type = "clothier", label = L.CRAFT_TAB.clothier, icon = "inventory_tabicon_craftbag_clothing" },
  { type = "woodworking", label = L.CRAFT_TAB.woodworking, icon = "inventory_tabicon_craftbag_woodworking" },
  { type = "jewelry", label = L.CRAFT_TAB.jewelry, icon = "inventory_tabicon_craftbag_jewelrycrafting" },
  { type = "alchemy", label = L.CRAFT_TAB.alchemy, icon = "inventory_tabicon_craftbag_alchemy" },
  { type = "enchanting", label = L.CRAFT_TAB.enchanting, icon = "inventory_tabicon_craftbag_enchanting" },
  { type = "provisioning", label = L.CRAFT_TAB.provisioning, icon = "inventory_tabicon_craftbag_provisioning" },
  { type = "sealed", label = L.TAB_SEALED, icon = "inventory_tabicon_quest" },
}
local TAB_ICON_PATH = "esoui/art/inventory/%s_%s.dds"
-- Tabs touch each other (no dead space between them); each has a little clickable padding instead.
local TAB_SPACING = 0
local TAB_ICON_WIDTH = 39
local TAB_PADDING = 10
-- Gap between a checkbox's label and the next control to its right in the toolbar.
local TOOLBAR_GAP = 20
local TOOLBAR_CHECKBOXES = { "IncludeBank", "IncludeBag", "ShowSkipped", "ShowCompleted", "ShowEvent" }
-- Footer action buttons by location and by what the tab lists.
local ALL_ACTIONS = { "Craft", "OpenSealed", "WithdrawMarked", "WithdrawAll", "DepositAll", "WithdrawSealed", "DepositWrits", "StoreMarked", "Stop" }
local ACTIONS = {
  field = { writs = { "Craft" }, sealed = { "OpenSealed" } },
  bank = { writs = { "WithdrawMarked", "WithdrawAll", "DepositAll" }, sealed = { "WithdrawSealed", "DepositWrits" } },
  chest = { writs = { "StoreMarked" }, sealed = { "StoreMarked" } },
}
local PANELS = { "Materials", "Stats", "TurnIn" }

local C = MasterWritsCompanion.COLOR
local Color = MasterWritsCompanion.Colorize

local window, list, panel
local tabControls = {}
local visibleGroups = {}
local visibleSealed = {}
local allGroups = {}
local refreshPending = false
local lastTotals, lastSummary = nil, ""
-- Sealed tab: how many are to be opened and how many more were wanted but don't fit in the bag.
local sealedLimit = nil
local headerTitles = {}
local ApplyHeaderTitles -- defined with the sorting code, used by the layout code above it
local RefreshDeselectButton -- defined next to Refresh

-- Every writ kind of the plan, and those the open tab shows (the panels' files ask for them).
function MasterWritsCompanion.UI.AllGroups() return allGroups end
function MasterWritsCompanion.UI.VisibleGroups() return visibleGroups end

-- Writs table

-- A recipe's writs are shown in up to four rows ("parts"): active quests (writ used, quest open), writs in
-- the bags, handed-in writs, and writs whose quest was abandoned or lost track of. Crafted items go to the
-- active quests first, as they are handed in with them.
local PART_ORDER = { "active", "inventory", "completed", "closed" }

local function ActiveReady(group)
  return group.ready and math.min(group.activeCount, group.ready) or nil
end

local function QueuedReady(group)
  return group.ready and math.max(0, math.min(group.queued, group.ready - group.activeCount)) or nil
end

-- Row tint. Bag writs: red when they can't be crafted, orange when they'd spend a kept material.
local function RowTint(group, part)
  if part == "active" then return "purple" end
  if part == "completed" then return "green" end
  if part == "closed" then return "grey" end
  -- A holiday writ with a problem (a recipe not known) keeps its own look, only dimmed; the red mark on its icon
  -- says why.
  if group.problem and group.event then return nil end
  if group.problem then return "red" end
  if group.kept then return "orange" end
end

local TINT_HEX = { red = C.RED, orange = C.ORANGE, purple = C.PURPLE, green = C.GREEN, grey = C.GREY }

local function NameWithCounters(group, part)
  local tint = RowTint(group, part)
  local text = tint and Color(TINT_HEX[tint], group.name) or group.name
  if part == "active" then
    return text .. " " .. Color(C.PURPLE, string.format(L.ROW_ACTIVE_QUEST, group.activeCount))
  elseif part == "completed" then
    return text .. " " .. Color(C.GREEN, string.format(L.ROW_TURNED_IN, group.completedCount))
  elseif part == "closed" then
    return text .. " " .. Color(C.GREY, string.format("(%d %s)", group.closedCount, group.closedState or "unknown"))
  end
  text = text .. " " .. Color(C.BLUE, "(" .. group.inBank .. ")") .. " " .. Color(C.YELLOW, "(" .. group.inBag .. ")")
  if group.readyBag then
    -- What the crafted items cover for these writs, after the active quests took theirs (bag items first).
    local bag = math.max(0, group.readyBag - group.activeCount)
    local bank = group.readyBank - math.max(0, group.activeCount - group.readyBag)
    text = text .. " " .. Color(C.GREEN, string.format("(%d/%d)", bag, math.max(0, bank)))
  end
  return text .. MasterWritsCompanion.Report.Warnings(group, true)
end

-- Gold per voucher of one writ of the group: its materials at the chosen price source over its vouchers
-- (their middle when its writs differ). nil without prices.
local function GoldPerVoucher(group)
  if not group.costPerWrit or not group.voucherMax then return nil end
  local vouchers = (group.voucherMin + group.voucherMax) / 2
  return vouchers > 0 and group.costPerWrit / vouchers or nil
end

-- The g/v column: a dash without prices.
local function GoldPerVoucherText(group)
  local value = GoldPerVoucher(group)
  return value and Number(value) or "—"
end

-- The same in its voucher colour when the player turned that on for the window (not when only "at least").
local function VoucherColorText(group)
  local value = GoldPerVoucher(group)
  if not value or group.costPartial or not MasterWritsCompanion.VoucherColor.InWindow() then
    return GoldPerVoucherText(group)
  end
  return MasterWritsCompanion.VoucherColor.Paint(Number(value), value)
end

-- Vouchers for one writ of the group ("40-47" when its writs differ), shown even for unqueued writs.
local function VoucherText(group)
  if not group.voucherMax then return "—" end
  if group.voucherMin == group.voucherMax then return tostring(group.voucherMax) end
  return string.format("%d-%d", group.voucherMin, group.voucherMax)
end

local function SetReady(row, ready, total)
  local label = row:GetNamedChild("Ready")
  local bar = row:GetNamedChild("ReadyBar")
  local fill = row:GetNamedChild("ReadyFill")
  if not ready then
    label:SetText("—")
    bar:SetHidden(true)
    fill:SetHidden(true)
    return
  end
  local text = string.format("%d/%d", ready, total)
  -- Green only when something is ready: 0/0 (a writ switched off, nothing queued) is grey.
  label:SetText(total == 0 and Color(C.GREY, text) or ready >= total and Color(C.GREEN, text) or text)
  bar:SetHidden(false)
  local width = total > 0 and bar:GetWidth() * ready / total or 0
  fill:SetWidth(width)
  fill:SetHidden(width <= 0)
end

-- A step that can't go further is hidden (hover handlers recolor labels, so dimming was unreliable).
local function SetStepEnabled(label, enabled)
  label:SetHidden(not enabled)
  label:SetMouseEnabled(enabled)
  label:SetColor(unpack(GOLD))
end

local function SetSteps(row, canDecrease, canIncrease)
  SetStepEnabled(row:GetNamedChild("Minus"), canDecrease)
  SetStepEnabled(row:GetNamedChild("Plus"), canIncrease)
end

-- A small mark over the icon, the reason in its tooltip: red for a problem, yellow when there are too few
-- reagents for every queued writ, blue for replaced reagents.
local PROBLEM_ICON = "EsoUI/Art/Inventory/newItem_icon.dds"
local PROBLEM_ICON_SIZE = 18
local MARK = { problem = { rgb = { 1, 0.1, 0.1 }, text = C.RED }, warning = { rgb = { 1, 0.87, 0.1 }, text = C.YELLOW },
  replaced = { rgb = { 0.25, 0.65, 1 }, text = C.BLUE } }

local function SetTypeIcon(row, icon, label, kind, why)
  local texture = row:GetNamedChild("TypeIcon")
  texture:SetTexture(icon)
  texture:SetHidden(not icon)
  texture.tooltipText = kind and string.format("%s\n%s", label or "", Color(MARK[kind].text, why)) or label
  local mark = row.problemMark
  if not mark then
    if not kind then return end
    mark = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
    mark:SetDimensions(PROBLEM_ICON_SIZE, PROBLEM_ICON_SIZE)
    mark:SetAnchor(BOTTOMRIGHT, texture, BOTTOMRIGHT, 6, 4)
    mark:SetTexture(PROBLEM_ICON)
    mark:SetDrawLayer(DL_OVERLAY)
    row.problemMark = mark
  end
  if kind then mark:SetColor(unpack(MARK[kind].rgb)) end
  mark:SetHidden(not (icon and kind))
end

-- Set, Style and Trait columns exist only while gear writs are listed; otherwise the name takes their width.
local GEAR_COLUMNS = { "Set", "Style", "Trait" }
-- Set, Style, Trait and V (vouchers) can be resized by dragging their left border in the header (saved); the
-- recipe name takes what is left, never less than NAME_MIN_WIDTH. Right-click on a border restores the defaults.
local RESIZABLE_COLUMNS = { "Set", "Style", "Trait", "Vouchers", "GoldPerVoucher" }
local COLUMN_DEFAULT_WIDTH = { Set = 150, Style = 110, Trait = 96, Vouchers = 40, GoldPerVoucher = 55 }
local COLUMN_MIN_WIDTH = { Set = 50, Style = 50, Trait = 50, Vouchers = 24, GoldPerVoucher = 30 }
local NAME_MIN_WIDTH = 120

local function ColumnWidth(column)
  return MasterWritsCompanion.sv.columnWidths and MasterWritsCompanion.sv.columnWidths[column] or COLUMN_DEFAULT_WIDTH[column]
end

local function ApplyColumnWidths(row)
  for _, column in ipairs(RESIZABLE_COLUMNS) do
    row:GetNamedChild(column):SetWidth(ColumnWidth(column))
  end
end
local showGearColumns = false

local function LayoutGearColumns(row)
  if row.gearColumnsShown == showGearColumns then return end
  row.gearColumnsShown = showGearColumns
  for _, child in ipairs(GEAR_COLUMNS) do
    row:GetNamedChild(child):SetHidden(not showGearColumns)
  end
  local name = row:GetNamedChild("Name")
  name:ClearAnchors()
  name:SetAnchor(LEFT, row, LEFT, row.nameLeft or 76, 0)
  name:SetAnchor(RIGHT, row:GetNamedChild(showGearColumns and "Set" or "Minus"), LEFT, -10, 0)
end

-- Styled gear writs show a Crown Mimic Stone in the Style cell: bright when it replaces the style material,
-- dim otherwise. Clicking it switches (bag writs only).
local function MimicIcon()
  return (GetItemLinkInfo(MasterWritsCompanion.LinkFromItemId(MasterWritsCompanion.Gear.MIMIC_STONE_ID)))
end

local function SetGearCells(row, group, part)
  LayoutGearColumns(row)
  ApplyColumnWidths(row)
  row:GetNamedChild("Set"):SetText(group and group.setName or "")
  row:GetNamedChild("Trait"):SetText(group and group.traitName or "")
  local style = row:GetNamedChild("Style")
  local canSwitch = group and group.styled and part == "inventory"
  if group and group.styled and (part == "inventory" or part == "active") then
    style:SetText(string.format("|c%s|t20:20:%s:inheritColor|t|r %s", group.mimic and "FFFFFF" or "4A4A4A",
      MimicIcon(), group.styleName or ""))
  else
    style:SetText(group and group.styleName or "")
  end
  style:SetMouseEnabled(canSwitch and true or false)
end

function MasterWritsCompanion.UI.OnStyleClicked(row)
  if MasterWritsCompanion.Activity.Current() or not (row.group and row.group.styled and row.part == "inventory") then return end
  MasterWritsCompanion.Session.SetMimic(row.group, not row.group.mimic)
end

function MasterWritsCompanion.UI.OnStyleEnter(row, label)
  local group = row.group
  if not (group and group.styled) then return end
  local stone = MasterWritsCompanion.ItemName(MasterWritsCompanion.LinkFromItemId(MasterWritsCompanion.Gear.MIMIC_STONE_ID))
  ZO_Tooltips_ShowTextTooltip(label, TOP, group.mimic
    and string.format(L.MIMIC_ON, stone)
    or string.format(L.MIMIC_OFF, stone))
end

-- Some price addons (ESO-Hub) don't read the tooltip but the row under the mouse, as an inventory row: its
-- dataEntry.data with bagId and slotIndex, or with itemLink for an item not in a bag. The row says which item it is.
local function DescribeRow(control, bag, slot, link)
  if not control.dataEntry then control.dataEntry = { data = {} } end
  local data = control.dataEntry.data
  data.bagId, data.slotIndex = bag, slot
  data.itemLink = not bag and MasterWritsCompanion.Price.TooltipLink(link) or nil
end

-- Price addons (TTC...) add their lines to tooltips of real bag slots, so prefer an owned copy of the item.
function MasterWritsCompanion.UI.ShowItemTooltip(control, link)
  -- A wider gap keeps the tooltip clear of the window border it would otherwise overlap.
  InitializeTooltip(ItemTooltip, control, LEFT, 32, 0, RIGHT)
  local itemId = GetItemLinkItemId(link)
  if GetSlotStackSize(BAG_VIRTUAL, itemId) > 0 then
    DescribeRow(control, BAG_VIRTUAL, itemId)
    ItemTooltip:SetBagItem(BAG_VIRTUAL, itemId)
    return
  end
  for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
    for slot = 0, GetBagSize(bag) - 1 do
      if GetItemId(bag, slot) == itemId then
        DescribeRow(control, bag, slot)
        ItemTooltip:SetBagItem(bag, slot)
        return
      end
    end
  end
  DescribeRow(control, nil, nil, link)
  ItemTooltip:SetLink(link)
end

-- Holiday writ rows: their color on the left (violet: Witches Festival, ice blue: New Life), fading out towards
-- the middle of the row.
local EVENT_GLOW_RGB = {
  witches = { 0.72, 0.45, 1 }, newlife = { 0.45, 0.75, 1 }, deepwinter = { 0.45, 0.75, 1 }, imperial = { 0.45, 0.75, 1 },
}
local EVENT_GLOW_WIDTH, EVENT_GLOW_ALPHA, EVENT_GLOW_DIM_ALPHA = 320, 0.45, 0.4

-- The row's layers are fixed once it has a glow, so it never comes over the icons or the text, whatever order
-- the list draws in: background, then the glow, then the icons (the problem mark is above them).
local function FixRowLayers(row)
  local bg = row:GetNamedChild("BG")
  bg:SetDrawLayer(DL_BACKGROUND)
  bg:SetDrawLevel(0)
  row:GetNamedChild("Quality"):SetDrawLayer(DL_CONTROLS)
end

-- dim: writs taken out of the queue (a touch darker; the row's own alpha dims it too). Applied last when a row is
-- set up, after its alpha.
local function SetEventGlow(row, kind, dim)
  local rgb = kind and EVENT_GLOW_RGB[kind]
  local glow = row.eventGlow
  if not glow then
    if not rgb then return end
    FixRowLayers(row)
    glow = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
    glow:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
    glow:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
    glow:SetWidth(EVENT_GLOW_WIDTH)
    glow:SetDrawLayer(DL_BACKGROUND)
    glow:SetDrawLevel(1)
    glow:SetColor(1, 1, 1, 1)
    row.eventGlow = glow
  end
  glow:SetHidden(not rgb)
  if rgb then
    glow:SetVertexColors(VERTEX_POINTS_TOPLEFT + VERTEX_POINTS_BOTTOMLEFT, rgb[1], rgb[2], rgb[3],
      dim and EVENT_GLOW_DIM_ALPHA or EVENT_GLOW_ALPHA)
    glow:SetVertexColors(VERTEX_POINTS_TOPRIGHT + VERTEX_POINTS_BOTTOMRIGHT, rgb[1], rgb[2], rgb[3], 0)
  end
end

local function SetupSealedRow(row, data)
  local sealed = data.sealed
  row.group, row.sealed = nil, sealed
  SetEventGlow(row, nil)
  row:SetAlpha(sealed.enabled and 1 or 0.55)
  Common.SetRowBackground(row, data.odd, nil)
  ZO_CheckButton_SetCheckState(row:GetNamedChild("Check"), sealed.enabled)
  Common.SetQuality(row:GetNamedChild("Quality"), GetItemLinkFunctionalQuality(sealed.link))
  row:GetNamedChild("Name"):SetText(sealed.name
    .. " " .. Color(C.BLUE, "(" .. sealed.inBank .. ")")
    .. " " .. Color(C.YELLOW, "(" .. sealed.inBag .. ")"))
  SetTypeIcon(row, (GetItemLinkInfo(sealed.link)), L.SEALED_WRIT)
  SetGearCells(row, nil, nil)
  -- At the bank: of the bag's and the bank's together.
  local count = string.format("%d/%d", sealed.planned, sealed.available)
  row:GetNamedChild("Count"):SetText(sealed.overflow > 0 and Color(C.RED, count) or count)
  SetSteps(row, sealed.planned > 0, sealed.canIncrease)
  SetReady(row, MasterWritsCompanion.Sealed.RunProgress(sealed.itemId))
  row:GetNamedChild("Vouchers"):SetText("—")
  row:GetNamedChild("GoldPerVoucher"):SetText("—")
end

local SetupRowContent

local function SetupRow(row, data)
  SetupRowContent(row, data)
  if data.group then
    SetEventGlow(row, data.group.event, data.part == "inventory" and data.group.queued == 0)
  end
end

SetupRowContent = function(row, data)
  row:GetNamedChild("Check"):SetHidden(false)
  if data.sealed then
    SetupSealedRow(row, data)
    return
  end
  local group, part = data.group, data.part
  row.group, row.part, row.sealed = group, part, nil
  Common.SetRowBackground(row, data.odd, RowTint(group, part))
  Common.SetQuality(row:GetNamedChild("Quality"), group.quality)
  row:GetNamedChild("Name"):SetText(NameWithCounters(group, part))
  SetTypeIcon(row, group.typeIcon, group.typeLabel, MasterWritsCompanion.WritTooltip.Mark(group, part == "inventory"))
  SetGearCells(row, group, part)
  if part == "inventory" then
    row:SetAlpha(group.queued > 0 and 1 or 0.55)
    ZO_CheckButton_SetCheckState(row:GetNamedChild("Check"), group.queued > 0)
    row:GetNamedChild("Count"):SetText(group.inventoryCount == 1 and tostring(group.queued)
      or string.format("%d/%d", group.queued, group.inventoryCount))
    SetSteps(row, group.queued > 0, group.queued < group.inventoryCount)
    SetReady(row, QueuedReady(group), group.queued)
    row:GetNamedChild("Vouchers"):SetText(VoucherText(group))
    row:GetNamedChild("GoldPerVoucher"):SetText(VoucherColorText(group))
    return
  end
  -- Past the bag: nothing to queue or skip any more.
  row:SetAlpha(1)
  row:GetNamedChild("Check"):SetHidden(true)
  SetSteps(row, false, false)
  if part == "active" then
    row:GetNamedChild("Count"):SetText(Color(C.PURPLE, group.activeCount))
    SetReady(row, ActiveReady(group), group.activeCount)
    row:GetNamedChild("Vouchers"):SetText(Color(C.PURPLE, VoucherText(group)))
    row:GetNamedChild("GoldPerVoucher"):SetText(Color(C.PURPLE, GoldPerVoucherText(group)))
  elseif part == "completed" then
    row:GetNamedChild("Count"):SetText(Color(C.GREEN, group.completedCount))
    SetReady(row, group.completedCount, group.completedCount)
    row:GetNamedChild("Vouchers"):SetText(Color(C.GREEN, VoucherText(group)))
    row:GetNamedChild("GoldPerVoucher"):SetText(Color(C.GREEN, GoldPerVoucherText(group)))
  else
    row:GetNamedChild("Count"):SetText(Color(C.GREY, group.closedCount))
    SetReady(row, nil)
    row:GetNamedChild("Vouchers"):SetText(Color(C.GREY, VoucherText(group)))
    row:GetNamedChild("GoldPerVoucher"):SetText(Color(C.GREY, GoldPerVoucherText(group)))
  end
end

function MasterWritsCompanion.UI.Step(row, delta)
  -- The plan must not change under a running operation.
  if MasterWritsCompanion.Activity.Current() then return end
  if row.sealed then
    MasterWritsCompanion.Sealed.SetCount(row.sealed, row.sealed.planned + delta)
    return
  end
  if row.part ~= "inventory" then return end
  local group = row.group
  local count = zo_clamp(group.queued + delta, 0, group.inventoryCount)
  if count ~= group.queued then
    MasterWritsCompanion.Session.SetSelectedCount(group, count)
  end
end

function MasterWritsCompanion.UI.ShowRowMenu(row)
  local group = row.group
  if not group then return end
  ClearMenu()
  if row.part ~= "inventory" then
    AddMenuItem(L.MENU_LINK_WRIT, function() MasterWritsCompanion.LinkInChat(group.link) end)
    ShowMenu(row)
    return
  end
  if group.queued < group.inventoryCount then
    AddMenuItem(string.format(L.MENU_QUEUE_ALL, group.inventoryCount),
      function() MasterWritsCompanion.Session.SetSelectedCount(group, group.inventoryCount) end)
  end
  if group.recipe then
    local affordable = MasterWritsCompanion.Plan.MaxAffordable(group)
    AddMenuItem(string.format(L.MENU_QUEUE_AFFORDABLE, affordable),
      function() MasterWritsCompanion.Session.SetSelectedCount(group, affordable) end)
  end
  AddMenuItem(L.MENU_WITHDRAW, function() MasterWritsCompanion.Bank.Withdraw({ group }) end)
  AddMenuItem(L.MENU_DEPOSIT, function() MasterWritsCompanion.Bank.Deposit({ group }) end)
  AddMenuItem(L.MENU_LINK_WRIT, function() MasterWritsCompanion.LinkInChat(group.link) end)
  ShowMenu(row)
end

function MasterWritsCompanion.UI.OnRowEnter(row)
  if not (row.group or row.sealed) then return end
  row:GetNamedChild("Highlight"):SetHidden(false)
  InitializeTooltip(ItemTooltip, row, LEFT, 8, 0, RIGHT)
  if row.sealed then
    ItemTooltip:SetLink(row.sealed.link)
  elseif row.part ~= "inventory" then
    -- The writ item is gone: show it from its saved link, with where it stands.
    local states = { active = { active = true }, completed = { completed = true },
      closed = { abandoned = true, unknown = true } }
    for _, writ in ipairs(row.group.writs) do
      if writ.state and states[row.part][writ.state] then
        ItemTooltip:SetLink(writ.link)
        break
      end
    end
    local lines = {
      active = L.STATE_ACTIVE,
      completed = L.STATE_COMPLETED,
      closed = row.group.closedState == "abandoned" and L.STATE_ABANDONED
        or L.STATE_UNKNOWN,
    }
    ItemTooltip:AddLine(L.TOOLTIP_PREFIX .. lines[row.part], "ZoFontGame", ZO_ColorDef:New(TINT_HEX[RowTint(row.group, row.part)]):UnpackRGB())
  else
    -- A queued one of them, so its tooltip says "skip" only when all are skipped.
    local writ
    for _, candidate in ipairs(row.group.writs) do
      if not candidate.state then
        writ = writ or candidate
        if not MasterWritsCompanion.Session.IsExcluded(candidate.uid) then
          writ = candidate
          break
        end
      end
    end
    ItemTooltip:SetBagItem(writ.bag, writ.slot)
    if row.group.queued > 0 and row.group.queued < row.group.inventoryCount then
      ItemTooltip:AddLine(L.TOOLTIP_PREFIX .. string.format(L.MARK_QUEUED, row.group.queued, row.group.inventoryCount),
        "ZoFontGameBold", ZO_ColorDef:New(C.ORANGE):UnpackRGB())
    end
    local kind, why = MasterWritsCompanion.WritTooltip.Mark(row.group, true)
    -- The writ's own tooltip says that already.
    local said = MasterWritsCompanion.WritTooltip.IsOn()
      and (why == L.PROBLEM_RECIPE_UNKNOWN or why == MasterWritsCompanion.Plan.WritProblem(writ))
    if kind and not said then
      ItemTooltip:AddLine((kind == "problem" and row.group.problem and L.TOOLTIP_PREFIX or "") .. why, "ZoFontGame",
        ZO_ColorDef:New(MARK[kind].text):UnpackRGB())
    end
    if row.group.kept then
      local names = {}
      for _, link in ipairs(row.group.kept) do
        table.insert(names, "[" .. MasterWritsCompanion.ItemName(link) .. "]")
      end
      ItemTooltip:AddLine(L.TOOLTIP_PREFIX .. L.TOOLTIP_SPENDS_KEPT .. table.concat(names, ", "), "ZoFontGame",
        ZO_ColorDef:New(C.ORANGE):UnpackRGB())
    end
  end
end

function MasterWritsCompanion.UI.OnRowExit(row)
  row:GetNamedChild("Highlight"):SetHidden(true)
  ClearTooltip(ItemTooltip)
end

-- Layout

-- The summary fills the space between the panel toggles and whichever action buttons are visible.
local function LayoutFooter()
  local leftmost
  for _, name in ipairs(ALL_ACTIONS) do
    local button = window:GetNamedChild(name)
    if not button:IsHidden() and (not leftmost or button:GetLeft() < leftmost:GetLeft()) then
      leftmost = button
    end
  end
  local summary = window:GetNamedChild("Summary")
  summary:ClearAnchors()
  if MasterWritsCompanion.sv.tab == "sealed" then
    summary:SetAnchor(LEFT, window:GetNamedChild("MaterialsToggle"), LEFT, 4, 0)
  else
    summary:SetAnchor(LEFT, window:GetNamedChild("TurnInToggle"), RIGHT, 16, 0)
  end
  if leftmost then
    summary:SetAnchor(RIGHT, leftmost, LEFT, -12, 0)
  end
end

-- Sealed writs have no materials or stats, so that tab has neither the panels nor their toggles.
-- The saved height of a resizable panel, kept within what the window leaves after the list's minimum.
local function PanelHeight(name)
  local height = RESIZABLE_PANELS[name] and MasterWritsCompanion.sv.panelHeights and MasterWritsCompanion.sv.panelHeights[name] or PANEL_HEIGHTS[name]
  local maxHeight = window:GetHeight() - LIST_TOP - MIN_LIST_HEIGHT - FOOTER_HEIGHT - PANEL_GAP
  return zo_clamp(height, math.min(MIN_PANEL_HEIGHT, maxHeight), math.max(maxHeight, MIN_PANEL_HEIGHT))
end

local function LayoutPanel()
  local sealedTab = MasterWritsCompanion.sv.tab == "sealed"
  local open = not sealedTab and MasterWritsCompanion.sv.panel or nil
  panel:SetHidden(not open)
  for _, name in ipairs(PANELS) do
    panel:GetNamedChild(name):SetHidden(open ~= name)
    local toggle = window:GetNamedChild(name .. "Toggle")
    toggle:SetHidden(sealedTab)
    if open == name then
      toggle:SetNormalFontColor(1, 1, 1, 1)
    else
      toggle:SetNormalFontColor(unpack(GOLD))
    end
  end
  local height = open and PanelHeight(open) or 0
  if open then
    panel:SetHeight(height)
  end
  window:GetNamedChild("Splitter"):SetHidden(not (open and RESIZABLE_PANELS[open]))
  local bottom = FOOTER_HEIGHT + (open and (height + PANEL_GAP) or 0)
  list:ClearAnchors()
  list:SetAnchor(TOPLEFT, window:GetNamedChild("Header"), BOTTOMLEFT, 0, 0)
  list:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -8, -bottom)
  LayoutFooter()
end

-- Splitter drag: the panel follows the cursor until the button is released, then the height is saved.
local dragStartY, dragStartHeight

function MasterWritsCompanion.UI.OnSplitterDown(splitter)
  local open = MasterWritsCompanion.sv.panel
  if not RESIZABLE_PANELS[open] then return end
  local _, y = GetUIMousePosition()
  dragStartY, dragStartHeight = y, PanelHeight(open)
  splitter:SetHandler("OnUpdate", function()
    local _, currentY = GetUIMousePosition()
    MasterWritsCompanion.sv.panelHeights = MasterWritsCompanion.sv.panelHeights or {}
    MasterWritsCompanion.sv.panelHeights[open] = dragStartHeight + (dragStartY - currentY)
    MasterWritsCompanion.sv.panelHeights[open] = PanelHeight(open)
    LayoutPanel()
  end)
end

function MasterWritsCompanion.UI.OnSplitterUp(splitter)
  splitter:SetHandler("OnUpdate", nil)
  if dragStartY then
    dragStartY = nil
    MasterWritsCompanion.UI.Refresh("view")
  end
end

function MasterWritsCompanion.UI.TogglePanel(name)
  MasterWritsCompanion.sv.panel = MasterWritsCompanion.sv.panel ~= name and name or nil
  MasterWritsCompanion.XpWindow.Hide()
  LayoutPanel()
  MasterWritsCompanion.UI.Refresh("view")
end

-- While an operation runs only Stop is offered; otherwise the buttons depend on the location and the tab.
local function LayoutActions()
  local sealedTab = MasterWritsCompanion.sv.tab == "sealed"
  local visible = {}
  if MasterWritsCompanion.Activity.Current() then
    visible.Stop = true
  else
    local place = MasterWritsCompanion.Bank.IsPlayerBankOpen() and "bank" or MasterWritsCompanion.Bank.IsHouseChestOpen() and "chest" or "field"
    for _, name in ipairs(ACTIONS[place][sealedTab and "sealed" or "writs"]) do
      visible[name] = true
    end
  end
  for _, name in ipairs(ALL_ACTIONS) do
    window:GetNamedChild(name):SetHidden(not visible[name])
  end
  ApplyHeaderTitles()
  MasterWritsCompanion.UI.FitAll()
  LayoutFooter()
end

function MasterWritsCompanion.UI.OnBankStateChanged()
  LayoutActions()
  MasterWritsCompanion.UI.Refresh("view")
end

-- Refresh

-- The title bar shows the running operation's progress, or otherwise the crafting progress of the tab.
local PROGRESS_GREEN = { ZO_ColorDef:New(0.2, 0.55, 0.2, 1), ZO_ColorDef:New(0.4, 0.85, 0.4, 1) }
local PROGRESS_RED = { ZO_ColorDef:New(0.6, 0.12, 0.12, 1), ZO_ColorDef:New(0.9, 0.25, 0.25, 1) }

-- A stopped operation's problem stays on the bar in red until the next one starts or the bar is clicked.
local function RefreshProgress(totals)
  lastTotals = totals or lastTotals
  local activity = MasterWritsCompanion.Activity.Current()
  local outcome = not activity and MasterWritsCompanion.Activity.Outcome()
  if outcome and outcome.warning then outcome = nil end
  local done, total, text
  if outcome then
    done, total, text = 1, 1, L.BAR_STOPPED .. outcome.short
  elseif not activity and MasterWritsCompanion.UI.TurnInProgress() then
    done, total, text = MasterWritsCompanion.UI.TurnInProgress()
  elseif activity then
    done, total = activity.done, math.max(activity.total, 1)
    text = string.format("%s %d / %d", activity.label, activity.done, activity.total)
  elseif MasterWritsCompanion.sv.tab == "sealed" then
    if sealedLimit then
      done, total = sealedLimit.planned, sealedLimit.wanted
      text = string.format(L.BAR_INVENTORY_LIMIT, done, total)
    end
  elseif lastTotals and lastTotals.trackedWrits + lastTotals.completed > 0 then
    -- Handed-in writs of the session count as done, so the bar doesn't go back as writs are turned in.
    done = lastTotals.ready + lastTotals.completed
    total = lastTotals.trackedWrits + lastTotals.completed
    if lastTotals.completed > 0 then
      text = string.format(L.BAR_READY_TURNED, lastTotals.ready, lastTotals.completed, total)
    else
      text = string.format(L.BAR_READY, done, total, zo_round(100 * done / total))
    end
  end
  local bar, label = window:GetNamedChild("Progress"), window:GetNamedChild("ProgressText")
  local limited = not activity and not outcome and MasterWritsCompanion.sv.tab == "sealed" and sealedLimit ~= nil
  ZO_StatusBar_SetGradientColor(bar, (outcome or limited) and PROGRESS_RED or PROGRESS_GREEN)
  bar:SetHidden(not text)
  label:SetHidden(not text)
  if text then
    bar:SetMinMax(0, total)
    bar:SetValue(math.min(done, total))
    label:SetText(text)
  end
end

local function ShowSummary(text)
  lastSummary = text or lastSummary
  local activity = MasterWritsCompanion.Activity.Current()
  local outcome = not activity and MasterWritsCompanion.Activity.Outcome()
  window:GetNamedChild("Summary"):SetText(activity and activity.detail
    or outcome and Color(outcome.warning and C.ORANGE or C.RED, outcome.message) or lastSummary)
end

-- The footer line: a note or problem left by the last operation (cut to one line there) is shown whole on hover
-- and goes away on a click.
function MasterWritsCompanion.UI.OnSummaryEnter(label)
  local outcome = not MasterWritsCompanion.Activity.Current() and MasterWritsCompanion.Activity.Outcome()
  if outcome then
    ZO_Tooltips_ShowTextTooltip(label, TOP, outcome.message .. L.BAR_CLICK_DISMISS)
  end
end

function MasterWritsCompanion.UI.OnSummaryClicked()
  if MasterWritsCompanion.Activity.Outcome() and not MasterWritsCompanion.Activity.Current() then
    ZO_Tooltips_HideTextTooltip()
    MasterWritsCompanion.Activity.Dismiss()
  end
end

function MasterWritsCompanion.UI.OnProgressEnter(bar)
  local outcome = not MasterWritsCompanion.Activity.Current() and MasterWritsCompanion.Activity.Outcome()
  if outcome and not outcome.warning then
    ZO_Tooltips_ShowTextTooltip(bar, BOTTOM, outcome.message .. L.BAR_CLICK_DISMISS)
  end
end

local function UpdateTabs(groups, sealedRows)
  local counts = { all = 0, sealed = 0 }
  for _, group in ipairs(groups) do
    -- As the list shows them: active quests, and bag writs without the skipped ones while Skipped is off.
    local shown = group.activeCount + (MasterWritsCompanion.sv.showSkipped and group.inventoryCount or group.queued)
    counts[group.type] = (counts[group.type] or 0) + shown
    counts.all = counts.all + shown
  end
  for _, row in ipairs(sealedRows) do
    counts.sealed = counts.sealed + row.inBag + row.inBank
  end
  for i, tab in ipairs(TABS) do
    local control = tabControls[i]
    local selected = tab.type == MasterWritsCompanion.sv.tab
    local count = control:GetNamedChild("Count")
    count:SetText(tostring(counts[tab.type] or 0))
    count:SetColor(1, 1, 1, selected and 1 or 0.6)
    control:GetNamedChild("Icon"):SetTexture(string.format(TAB_ICON_PATH, tab.icon, selected and "down" or "up"))
    control:GetNamedChild("Underline"):SetHidden(not selected)
    control:SetWidth(TAB_ICON_WIDTH + count:GetTextWidth() + TAB_PADDING)
  end
end

function MasterWritsCompanion.UI.OnTabEnter(control)
  ZO_Tooltips_ShowTextTooltip(control, BOTTOM, control.tabLabel)
end

function MasterWritsCompanion.UI.OnTabExit()
  ZO_Tooltips_HideTextTooltip()
end

-- Header column -> its value for a writ group or a sealed row. Left-click sorts, right-click resets.
local SORT_VALUES = {
  Type = function(item) return string.format("%02d %s", item.typeOrder or 99, item.typeLabel or "") end,
  Name = function(item) return zo_strlower(item.name) end,
  Set = function(item) return zo_strlower(item.setName or "") end,
  Style = function(item) return zo_strlower(item.styleName or "") end,
  Trait = function(item) return zo_strlower(item.traitName or "") end,
  -- Queued: enabled writs first (descending), then by how many are queued.
  Count = function(item)
    if item.queued then return (item.queued > 0 and 1000000 or 0) + item.queued end
    return item.planned or 0
  end,
  Ready = function(item) return item.ready or -1 end,
  Vouchers = function(item) return item.voucherMax or 0 end,
  -- Writs without a price last when the best come first.
  GoldPerVoucher = function(item) return GoldPerVoucher(item) or -1 end,
  QualitySort = function(item) return item.quality or 0 end,
}
local TEXT_COLUMNS = { Type = true, Name = true, Set = true, Style = true, Trait = true }
local SORT_ARROW = { [true] = "|t14:14:EsoUI/Art/Miscellaneous/list_sortdown.dds|t", [false] = "|t14:14:EsoUI/Art/Miscellaneous/list_sortup.dds|t" }
-- The narrow Type column shows only an icon: "sortable" when idle, a centered arrow when sorted by it.
local TYPE_SORT_IDLE = "|t20:20:EsoUI/Art/Miscellaneous/list_sortheader_icon_neutral.dds|t"
local TYPE_SORT_ARROW = { [true] = "|t20:20:EsoUI/Art/Miscellaneous/list_sortdown.dds|t", [false] = "|t20:20:EsoUI/Art/Miscellaneous/list_sortup.dds|t" }

local function SortItems(items)
  local sort = MasterWritsCompanion.sv.sort
  local value = sort and SORT_VALUES[sort.column]
  -- No column chosen: by craft (only the All tab has several), then A-Z as Craft goes (MasterWritsCompanion.WritOrder).
  if not value then
    sort, value = { desc = false }, function(item) return item.typeOrder or 99 end
  end
  table.sort(items, function(a, b)
    local va, vb = value(a), value(b)
    if va == vb then
      -- Ties: item name, set, style, trait (the same order Craft goes in), then the key, so equal rows never swap.
      local before = MasterWritsCompanion.WritOrder(a, b)
      if before ~= nil then return before end
      return tostring(a.key or a.itemId or "") < tostring(b.key or b.itemId or "")
    end
    if sort.desc then return va > vb end
    return va < vb
  end)
  return items
end

ApplyHeaderTitles = function()
  local header = window:GetNamedChild("Header")
  local sort = MasterWritsCompanion.sv.sort
  for child, text in pairs(headerTitles[MasterWritsCompanion.sv.tab == "sealed" and "sealed" or "writs"]) do
    local active = sort and sort.column == child
    if child == "Type" and text ~= "" then
      text = active and TYPE_SORT_ARROW[sort.desc] or TYPE_SORT_IDLE
    elseif active and text ~= "" then
      text = text .. " " .. SORT_ARROW[sort.desc]
    end
    header:GetNamedChild(child):SetText(text)
  end
end

-- A column again reverses its order.
function MasterWritsCompanion.UI.SortBy(column)
  local sort = MasterWritsCompanion.sv.sort
  if sort and sort.column == column then
    sort.desc = not sort.desc
  else
    MasterWritsCompanion.sv.sort = { column = column, desc = not TEXT_COLUMNS[column] }
  end
  ApplyHeaderTitles()
  MasterWritsCompanion.UI.Refresh("view")
end

function MasterWritsCompanion.UI.ResetSort()
  MasterWritsCompanion.sv.sort = nil
  ApplyHeaderTitles()
  MasterWritsCompanion.UI.Refresh("view")
end

-- Which of a group's rows are shown: bag writs (hidden when all are skipped and Skipped is off), active
-- quests (always), and the history (with Completed on).
local function VisibleParts(group)
  local show = {
    active = group.activeCount > 0,
    inventory = group.inventoryCount > 0 and (MasterWritsCompanion.sv.showSkipped or group.queued > 0),
    completed = group.completedCount > 0 and MasterWritsCompanion.sv.showCompleted,
    closed = group.closedCount > 0 and MasterWritsCompanion.sv.showCompleted,
  }
  local parts = {}
  for _, part in ipairs(PART_ORDER) do
    if show[part] then
      table.insert(parts, part)
    end
  end
  return parts
end

local function VisibleGroups(groups)
  local visible = {}
  for _, group in ipairs(groups) do
    local inTab = MasterWritsCompanion.sv.tab == "all" or group.type == MasterWritsCompanion.sv.tab
    if inTab and #VisibleParts(group) > 0 then
      table.insert(visible, group)
    end
  end
  return SortItems(visible)
end

local function SummaryText(totals, hasGroups)
  if not (MasterWritsCompanion.sv.includeBag or MasterWritsCompanion.sv.includeBank) then
    return L.SELECT_BAG_OR_BANK
  end
  if not hasGroups then
    return L.NO_WRITS
  end
  return MasterWritsCompanion.Report.BagLine(totals)
end

-- Queued writs on any tab that would spend a material from Keep materials.
local function UnprofitableGroups()
  local groups = {}
  for _, group in ipairs(allGroups) do
    if group.kept and group.queued > 0 then
      table.insert(groups, group)
    end
  end
  return groups
end

-- Shown only while some queued writ would spend a kept material, with the number of writs it dequeues.
RefreshDeselectButton = function()
  local count = 0
  for _, group in ipairs(UnprofitableGroups()) do
    count = count + group.queued
  end
  local button = window:GetNamedChild("DeselectUnprofitable")
  button:SetHidden(count == 0)
  button:SetText(string.format(L.DESELECT_KEPT_COUNT, count))
end

function MasterWritsCompanion.UI.DeselectUnprofitable()
  if MasterWritsCompanion.Activity.Current() then return end
  local groups = UnprofitableGroups()
  if #groups > 0 then
    MasterWritsCompanion.Session.SetGroupsSelected(groups, false)
  end
end

-- Turned-in writs count in the progress only while Completed is shown, and then for every recipe of the tab,
-- whether its row is visible or not (rows whose writs are all turned in disappear with Completed off).
local function CompletedInTab()
  if not MasterWritsCompanion.sv.showCompleted then return 0 end
  local count = 0
  for _, group in ipairs(allGroups) do
    if MasterWritsCompanion.sv.tab == "all" or group.type == MasterWritsCompanion.sv.tab then
      count = count + group.completedCount
    end
  end
  return count
end

-- What changed decides how much of the plan is worked out again:
--   true      bag changes, which already marked the crafts they concern (or writs queued/skipped: their craft's
--             part sees it in its signature);
--   {crafts}  only these crafts changed;
--   "view"    only how the list is shown (sort, tab, filters, layout): the plan is kept as it is;
--   nil       anything may have changed (opening the window, settings, the end of an operation): a fresh plan.
-- Anything else (zo_callLater passes its id) counts as nil, so a refresh can be too thorough, never too lax.
function MasterWritsCompanion.UI.Refresh(what)
  refreshPending = false
  if what == true then
    MasterWritsCompanion.Plan.Touch()
  elseif type(what) == "table" then
    MasterWritsCompanion.Plan.MarkDirty(what)
  elseif what ~= "view" then
    MasterWritsCompanion.Plan.Invalidate()
  end
  if window:IsHidden() then return end
  MasterWritsCompanion.Timed("list refresh", MasterWritsCompanion.UI.RefreshNow)
  MasterWritsCompanion.UI.FitAll()
end

-- Same rows in the same order: data swapped in place, visible rows redrawn, scroll kept. Otherwise rebuilt.
local shownRowKeys, shownWidth, shownHeight = {}, 0, 0

local function ShowRows(rows)
  local keys = {}
  for i, row in ipairs(rows) do
    keys[i] = row.key
  end
  local same = #keys == #shownRowKeys
  for i = 1, #keys do
    if not same then break end
    same = keys[i] == shownRowKeys[i]
  end
  local dataList = ZO_ScrollList_GetDataList(list)
  local width, height = list:GetDimensions()
  if same and #dataList == #rows and width == shownWidth and height == shownHeight then
    for i, row in ipairs(rows) do
      dataList[i].data = row.data
    end
    ZO_ScrollList_RefreshVisible(list)
    return
  end
  ZO_ScrollList_Clear(list)
  for _, row in ipairs(rows) do
    table.insert(dataList, ZO_ScrollList_CreateDataEntry(ROW_TYPE, row.data))
  end
  ZO_ScrollList_Commit(list)
  shownRowKeys, shownWidth, shownHeight = keys, width, height
end

function MasterWritsCompanion.UI.RefreshNow()

  local plan = MasterWritsCompanion.Plan.Build()
  allGroups = plan.groups
  local sealedRows = MasterWritsCompanion.Sealed.Scan()
  UpdateTabs(plan.groups, sealedRows)
  allGroups = plan.groups
  RefreshDeselectButton()

  if MasterWritsCompanion.sv.tab == "sealed" then
    showGearColumns = false
    LayoutGearColumns(window:GetNamedChild("Header"))
    visibleGroups, visibleSealed = {}, SortItems(sealedRows)
    local inBag, inBank, planned, overflow, allEnabled, withdraw = 0, 0, 0, 0, #sealedRows > 0, 0
    local rows = {}
    for i, row in ipairs(sealedRows) do
      inBag, inBank, planned = inBag + row.inBag, inBank + row.inBank, planned + row.planned
      overflow = overflow + row.overflow
      withdraw = withdraw + row.withdraw
      allEnabled = allEnabled and row.enabled
      table.insert(rows, { key = "sealed:" .. row.itemId, data = { sealed = row, odd = i % 2 == 1 } })
    end
    ShowRows(rows)
    ZO_CheckButton_SetCheckState(window:GetNamedChild("HeaderCheck"), allEnabled)
    window:GetNamedChild("OpenSealed"):SetText(string.format(L.BUTTON_OPEN_COUNT, planned))
    window:GetNamedChild("WithdrawSealed"):SetText(string.format(L.BUTTON_WITHDRAW_COUNT, withdraw))
    local bagSize = GetBagSize(BAG_BACKPACK)
    local used = bagSize - GetNumBagFreeSlots(BAG_BACKPACK)
    ShowSummary(string.format(L.SEALED_SUMMARY, planned, inBag, inBank,
      MasterWritsCompanion.Report.BagLine({ used = used, usedAfter = used + planned, bagSize = bagSize, overflow = overflow })))
    sealedLimit = overflow > 0 and { planned = planned, wanted = planned + overflow } or nil
    RefreshProgress(MasterWritsCompanion.Plan.Totals({}))
    return
  end

  local groups = VisibleGroups(plan.groups)
  visibleGroups = groups
  showGearColumns = false
  for _, group in ipairs(groups) do
    if group.setName or group.styleName or group.traitName then
      showGearColumns = true
      break
    end
  end
  LayoutGearColumns(window:GetNamedChild("Header"))
  local rows = {}
  for _, group in ipairs(groups) do
    for _, part in ipairs(VisibleParts(group)) do
      table.insert(rows, { key = group.key .. "|" .. part, data = { group = group, part = part, odd = #rows % 2 == 0 } })
    end
  end
  ShowRows(rows)

  local allSelected, anyInBags = true, false
  for _, group in ipairs(groups) do
    if group.inventoryCount > 0 then
      anyInBags = true
      if group.queued < group.inventoryCount then
        allSelected = false
        break
      end
    end
  end
  allSelected = allSelected and anyInBags
  ZO_CheckButton_SetCheckState(window:GetNamedChild("HeaderCheck"), allSelected)

  local totals = MasterWritsCompanion.Plan.Totals(groups)
  totals.completed = CompletedInTab()
  ShowSummary(SummaryText(totals, #groups > 0))
  RefreshProgress(totals)
  if MasterWritsCompanion.sv.panel == "Materials" then
    MasterWritsCompanion.MaterialsPanel.Refresh(groups)
  elseif MasterWritsCompanion.sv.panel == "Stats" then
    MasterWritsCompanion.StatsPanel.Refresh(plan.groups)
  elseif MasterWritsCompanion.sv.panel == "TurnIn" then
    MasterWritsCompanion.TurnInPanel.Refresh(plan.groups)
  end
  MasterWritsCompanion.UI.RefreshTotals()
end

-- Light update for frequent progress ticks; the full Refresh follows inventory changes anyway.
function MasterWritsCompanion.UI.OnActivityChanged()
  if not window then return end
  LayoutActions()
  RefreshProgress()
  ShowSummary()
  if MasterWritsCompanion.sv.panel == "TurnIn" and MasterWritsCompanion.sv.tab ~= "sealed" then
    MasterWritsCompanion.TurnInPanel.Refresh(allGroups)
  end
  if MasterWritsCompanion.sv.tab == "sealed" then
    ZO_ScrollList_RefreshVisible(list)
  end
end

-- While crafting: only items just made are counted and visible rows redrawn; the full rebuild waits.
function MasterWritsCompanion.UI.CountMade(groupKey, amount)
  for _, group in ipairs(allGroups) do
    if group.key == groupKey and group.ready then
      group.have = (group.have or 0) + amount
      group.readyBag = (group.readyBag or 0) + amount
      group.ready = math.min(group.selectedCount, group.have)
      ZO_ScrollList_RefreshVisible(list)
      return
    end
  end
end

-- Bag changes come in floods: rebuilt after REFRESH_DELAY_MS of quiet, at most REFRESH_MAX_WAIT_MS late.
local REFRESH_MAX_WAIT_MS, REFRESH_POLL_MS = 3000, 100
local firstChangeAt, lastChangeAt

local function QueueRefresh()
  if window:IsHidden() or MasterWritsCompanion.Activity.IsCrafting() or MasterWritsCompanion.TurnIn.InConversation() then return end
  local now = GetGameTimeMilliseconds()
  lastChangeAt = now
  if refreshPending then return end
  refreshPending, firstChangeAt = true, now
  EVENT_MANAGER:RegisterForUpdate(MasterWritsCompanion.name .. "UIRefresh", REFRESH_POLL_MS, function()
    local current = GetGameTimeMilliseconds()
    if not refreshPending then
      EVENT_MANAGER:UnregisterForUpdate(MasterWritsCompanion.name .. "UIRefresh")
    elseif current - lastChangeAt >= REFRESH_DELAY_MS or current - firstChangeAt >= REFRESH_MAX_WAIT_MS then
      EVENT_MANAGER:UnregisterForUpdate(MasterWritsCompanion.name .. "UIRefresh")
      MasterWritsCompanion.UI.Refresh(true)
    end
  end)
end

function MasterWritsCompanion.UI.WithdrawAll()
  MasterWritsCompanion.Bank.Withdraw(visibleGroups)
end

function MasterWritsCompanion.UI.DepositAll()
  MasterWritsCompanion.Bank.Deposit(visibleGroups)
end

function MasterWritsCompanion.UI.SelectTab(tabType)
  MasterWritsCompanion.sv.tab = tabType
  LayoutPanel()
  LayoutActions()
  MasterWritsCompanion.UI.Refresh("view")
end

-- Like WritWorthy: the window only shows and hides; the cursor is left to the player.
function MasterWritsCompanion.UI.Show()
  window:SetHidden(false)
  -- Showing the window refreshes it (OnWindowShown).
end

function MasterWritsCompanion.UI.Hide()
  window:SetHidden(true)
  ClearTooltip(ItemTooltip)
end

-- Whether the addon is open is followed from the window itself.
function MasterWritsCompanion.UI.IsShown()
  return window ~= nil and not window:IsHidden()
end

function MasterWritsCompanion.UI.OnWindowShown()
  MasterWritsCompanion.sv.windowOpen = true
  MasterWritsCompanion.Marks.Refresh()
  MasterWritsCompanion.UI.Refresh()
end

function MasterWritsCompanion.UI.OnWindowHidden()
  MasterWritsCompanion.sv.windowOpen = false
  MasterWritsCompanion.XpWindow.Hide()
  ClearTooltip(ItemTooltip)
end

function MasterWritsCompanion.UI.Toggle()
  if window:IsHidden() then
    MasterWritsCompanion.UI.Show()
  else
    MasterWritsCompanion.UI.Hide()
  end
end

function MasterWritsCompanion.UI.SavePosition()
  MasterWritsCompanion.sv.left = window:GetLeft()
  MasterWritsCompanion.sv.top = window:GetTop()
  MasterWritsCompanion.sv.width = window:GetWidth()
  MasterWritsCompanion.sv.height = window:GetHeight()
end

function MasterWritsCompanion.UI.OnResized()
  MasterWritsCompanion.UI.SavePosition()
  LayoutPanel()
  MasterWritsCompanion.UI.Refresh("view")
end

-- Opening a crafting station shows that craft's writs.
local TAB_BY_STATION = {
  [CRAFTING_TYPE_BLACKSMITHING] = "blacksmithing", [CRAFTING_TYPE_CLOTHIER] = "clothier",
  [CRAFTING_TYPE_WOODWORKING] = "woodworking", [CRAFTING_TYPE_JEWELRYCRAFTING] = "jewelry",
  [CRAFTING_TYPE_ALCHEMY] = "alchemy", [CRAFTING_TYPE_ENCHANTING] = "enchanting",
  [CRAFTING_TYPE_PROVISIONING] = "provisioning",
}

local function OnStationOpened(_, craftSkill)
  local tab = TAB_BY_STATION[craftSkill]
  if tab and tab ~= MasterWritsCompanion.sv.tab and not MasterWritsCompanion.Activity.Current() then
    MasterWritsCompanion.UI.SelectTab(tab)
  end
end

-- Init

-- Column border drag: the column's left edge follows the cursor (the columns are laid out from the right).
local function StartColumnDrag(grip, header, column)
  local startX = GetUIMousePosition()
  local startWidth = ColumnWidth(column)
  local maxWidth = startWidth + math.max(0, header:GetNamedChild("Name"):GetWidth() - NAME_MIN_WIDTH)
  grip:SetHandler("OnUpdate", function()
    local x = GetUIMousePosition()
    MasterWritsCompanion.sv.columnWidths = MasterWritsCompanion.sv.columnWidths or {}
    MasterWritsCompanion.sv.columnWidths[column] = zo_clamp(zo_round(startWidth + startX - x), COLUMN_MIN_WIDTH[column], maxWidth)
    ApplyColumnWidths(header)
    ZO_ScrollList_RefreshVisible(list)
  end)
end

local function InitColumnGrips(header)
  for _, column in ipairs(RESIZABLE_COLUMNS) do
    local label = header:GetNamedChild(column)
    local grip = WINDOW_MANAGER:CreateControl(header:GetName() .. column .. "Grip", label, CT_CONTROL)
    grip:SetDimensions(10, ROW_HEIGHT - 8)
    grip:SetAnchor(CENTER, label, LEFT, -4, 0)
    grip:SetMouseEnabled(true)
    local line = WINDOW_MANAGER:CreateControl(nil, grip, CT_TEXTURE)
    line:SetDimensions(2, ROW_HEIGHT - 14)
    line:SetAnchor(CENTER, grip, CENTER, 0, 0)
    line:SetColor(0.85, 0.83, 0.71, 0.35)
    line:SetDrawLayer(DL_OVERLAY)
    grip:SetHandler("OnMouseEnter", function()
      line:SetAlpha(1)
      ZO_Tooltips_ShowTextTooltip(grip, TOP, L.COLUMN_RESIZE_TOOLTIP)
    end)
    grip:SetHandler("OnMouseExit", function()
      line:SetAlpha(0.35)
      ZO_Tooltips_HideTextTooltip()
    end)
    grip:SetHandler("OnMouseDown", function(_, button)
      if button == MOUSE_BUTTON_INDEX_LEFT then StartColumnDrag(grip, header, column) end
    end)
    grip:SetHandler("OnMouseUp", function(_, button, upInside)
      grip:SetHandler("OnUpdate", nil)
      if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
        MasterWritsCompanion.sv.columnWidths = nil
        ApplyColumnWidths(header)
        ZO_ScrollList_RefreshVisible(list)
      end
    end)
  end
end

local function InitTabs()
  local container = window:GetNamedChild("Tabs")
  local previous
  for i, tab in ipairs(TABS) do
    local control = CreateControlFromVirtual("$(parent)Tab", container, "MasterWritsCompanion_IconTab", i)
    control.tabType = tab.type
    control.tabLabel = tab.label
    control:GetNamedChild("Underline"):SetColor(unpack(GOLD))
    if previous then
      control:SetAnchor(LEFT, previous, RIGHT, TAB_SPACING, 0)
    else
      control:SetAnchor(LEFT, container, LEFT, 0, 0)
    end
    tabControls[i] = control
    previous = control
  end
end

local function InitCheckbox(name, label, settingKey, viewOnly)
  local control = window:GetNamedChild(name)
  ZO_CheckButton_SetLabelText(control, label)
  ZO_CheckButton_SetCheckState(control, MasterWritsCompanion.sv[settingKey])
  ZO_CheckButton_SetToggleFunction(control, function(_, checked)
    MasterWritsCompanion.sv[settingKey] = checked
    -- Showing holiday writs or not changes which bag writs get marks too.
    if settingKey == "showEvent" then
      MasterWritsCompanion.Marks.Refresh()
    end
    MasterWritsCompanion.UI.Refresh(viewOnly and "view" or nil)
  end)
end

-- Right to left from the Refresh button, with the same gap after every checkbox label.
local function LayoutToolbar()
  local previous = window:GetNamedChild("Refresh")
  for _, name in ipairs(TOOLBAR_CHECKBOXES) do
    local box = window:GetNamedChild(name)
    box:ClearAnchors()
    box:SetAnchor(RIGHT, previous, LEFT, 0, 0)
    local label = box.label or box:GetNamedChild("Label")
    local labelExtent = label and (label:GetRight() - box:GetRight()) or 0
    box:ClearAnchors()
    box:SetAnchor(RIGHT, previous, LEFT, -(TOOLBAR_GAP + labelExtent), 0)
    previous = box
  end
end

local function InitList()
  ZO_ScrollList_AddDataType(list, ROW_TYPE, "MasterWritsCompanion_Row", ROW_HEIGHT, function(row, data)
    if not row.initialized then
      row:GetNamedChild("BG"):SetColor(1, 1, 1, 0.04)
      row:GetNamedChild("Highlight"):SetColor(GOLD[1], GOLD[2], GOLD[3], 0.15)
      row:GetNamedChild("ReadyBar"):SetColor(0.32, 0.32, 0.32, 0.9)
      row:GetNamedChild("ReadyFill"):SetColor(0.33, 0.8, 0.33, 1)
      local style = row:GetNamedChild("Style")
      style:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then MasterWritsCompanion.UI.OnStyleClicked(row) end
      end)
      style:SetHandler("OnMouseEnter", function(label) MasterWritsCompanion.UI.OnStyleEnter(row, label) end)
      style:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
      ZO_CheckButton_SetToggleFunction(row:GetNamedChild("Check"), function(_, checked)
        if MasterWritsCompanion.Activity.Current() then
          MasterWritsCompanion.UI.Refresh("view")
        elseif row.sealed then
          MasterWritsCompanion.Sealed.SetEnabled(row.sealed.itemId, checked)
        else
          MasterWritsCompanion.Session.SetSelectedCount(row.group, checked and row.group.inventoryCount or 0)
        end
      end)
      row.initialized = true
    end
    SetupRow(row, data)
  end)

  headerTitles.writs = {
    Name = string.format(L.HEADER_RECIPE, Color(C.BLUE, L.HEADER_BANK), Color(C.YELLOW, L.HEADER_BAG),
      Color(C.GREEN, L.HEADER_BAG_BANK)),
    Type = "sortable", QualitySort = L.HEADER_QUALITY, Set = L.HEADER_SET, Style = L.HEADER_STYLE,
    Trait = L.HEADER_TRAIT, Count = L.HEADER_QUEUED, Ready = L.HEADER_READY, Vouchers = L.HEADER_VOUCHERS,
    GoldPerVoucher = L.HEADER_GOLD_PER_VOUCHER,
  }
  headerTitles.sealed = {
    Name = string.format(L.HEADER_SEALED, Color(C.BLUE, L.HEADER_BANK), Color(C.YELLOW, L.HEADER_BAG)),
    Type = "", QualitySort = "", Set = "", Style = "", Trait = "", Count = L.HEADER_TO_OPEN, Ready = L.HEADER_OPENED,
    Vouchers = "", GoldPerVoucher = "",
  }
  local header = window:GetNamedChild("Header")
  -- The quality strip has no header of its own: a small "Q" label sorts by it, the recipe title moves aside.
  local qualitySort = WINDOW_MANAGER:CreateControl(header:GetName() .. "QualitySort", header, CT_LABEL)
  qualitySort:SetDimensions(34, ROW_HEIGHT)
  qualitySort:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  qualitySort:SetAnchor(LEFT, header, LEFT, 62, 0)
  header.nameLeft = 98
  header.gearColumnsShown = nil
  LayoutGearColumns(header)
  ApplyColumnWidths(header)
  InitColumnGrips(header)
  Common.StyleHeader(header, headerTitles.writs, { "BG", "Quality", "TypeIcon", "Minus", "Plus", "ReadyBar", "ReadyFill" })
  local goldPerVoucher = header:GetNamedChild("GoldPerVoucher")
  goldPerVoucher:SetHandler("OnMouseEnter", function(self)
    if MasterWritsCompanion.sv.tab ~= "sealed" then ZO_Tooltips_ShowTextTooltip(self, TOP, L.GOLD_PER_VOUCHER_TOOLTIP) end
  end)
  goldPerVoucher:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
  -- Sorting by gold per voucher used to live on the Vouchers column (before 0.5.3b).
  local sort = MasterWritsCompanion.sv.sort
  if sort and sort.goldPerVoucher then
    sort.column, sort.goldPerVoucher = "GoldPerVoucher", nil
  end
  for column in pairs(SORT_VALUES) do
    local label = header:GetNamedChild(column)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseUp", function(_, button, upInside)
      if not upInside then return end
      if button == MOUSE_BUTTON_INDEX_RIGHT then
        MasterWritsCompanion.UI.ResetSort()
      else
        MasterWritsCompanion.UI.SortBy(column)
      end
    end)
  end
  -- In rows the Ready label sits above its progress bar; the header has no bar, so center it like the others.
  local ready = header:GetNamedChild("Ready")
  ready:ClearAnchors()
  ready:SetAnchor(LEFT, header:GetNamedChild("Plus"), RIGHT, 20, 0)
  ready:SetHeight(ROW_HEIGHT)
  ZO_CheckButton_SetToggleFunction(window:GetNamedChild("HeaderCheck"), function(_, checked)
    if MasterWritsCompanion.Activity.Current() then
      MasterWritsCompanion.UI.Refresh("view")
    elseif MasterWritsCompanion.sv.tab == "sealed" then
      MasterWritsCompanion.Sealed.SetAllEnabled(visibleSealed, checked)
    else
      MasterWritsCompanion.Session.SetGroupsSelected(visibleGroups, checked)
    end
  end)
end

-- The price source changed (Settings): everything priced follows it: the price columns' titles, the plan (alchemy
-- picks the cheapest reagents), the panels and the small windows.
function MasterWritsCompanion.UI.OnPriceSourceChanged()
  MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
  MasterWritsCompanion.UI.Refresh()
  MasterWritsCompanion.KeyWindow.Refresh()
  MasterWritsCompanion.UI.RefreshTotals()
end

-- Game windows (mail, the link prompt) would be covered by ours: the main window and Settings step aside.
function MasterWritsCompanion.UI.StepAside()
  MasterWritsCompanion.UI.Hide()
  MasterWritsCompanion.Settings.Hide()
end

function MasterWritsCompanion.UI.Init()
  MasterWritsCompanion.UI.ApplyControlTexts()
  MasterWritsCompanion.UI.RaisePopups()
  MasterWritsCompanion.UI.ApplyLayers()
  window = MasterWritsCompanion_Window
  list = window:GetNamedChild("List")
  panel = window:GetNamedChild("Panel")
  panel:GetNamedChild("BG"):SetColor(0, 0, 0, 0.25)
  window:GetNamedChild("Solid"):SetColor(0, 0, 0, 0.85)
  window:GetNamedChild("Stop"):SetNormalFontColor(1, 0.35, 0.35, 1)

  InitTabs()
  InitList()
  MasterWritsCompanion.MaterialsPanel.Init(panel)
  MasterWritsCompanion.Settings.Init()
  MasterWritsCompanion.TurnInPanel.Init(panel)
  MasterWritsCompanion.StatsPanel.Init(panel)
  InitCheckbox("IncludeBag", L.CHECK_BAG, "includeBag")
  InitCheckbox("IncludeBank", L.CHECK_BANK, "includeBank")
  InitCheckbox("ShowSkipped", L.CHECK_SKIPPED, "showSkipped", true)
  InitCheckbox("ShowCompleted", L.CHECK_COMPLETED, "showCompleted", true)
  -- Holiday writs come into the plan itself (the bags are read again).
  InitCheckbox("ShowEvent", L.CHECK_EVENT, "showEvent")
  LayoutToolbar()
  LayoutPanel()
  LayoutActions()

  window:SetDimensionConstraints(MIN_WIDTH, MIN_HEIGHT, GuiRoot:GetWidth(), GuiRoot:GetHeight())
  if MasterWritsCompanion.sv.width then
    window:SetDimensions(math.max(MasterWritsCompanion.sv.width, MIN_WIDTH), math.max(MasterWritsCompanion.sv.height, MIN_HEIGHT))
  end
  if MasterWritsCompanion.sv.left then
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, MasterWritsCompanion.sv.left, MasterWritsCompanion.sv.top)
  end
  local title = string.format("MasterWrits Companion |c999999v%s|r", MasterWritsCompanion.VERSION)
  window:GetNamedChild("Title"):SetText(title)

  EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "UI", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, QueueRefresh)
  -- Only items coming, going or changing count: durability, charges and dyes don't change the list.
  EVENT_MANAGER:AddFilterForEvent(MasterWritsCompanion.name .. "UI", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
    REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
  EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "UI", EVENT_CRAFTING_STATION_INTERACT, OnStationOpened)
end
