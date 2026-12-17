local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
local C, Color = MasterWritsCompanion.COLOR, MasterWritsCompanion.Colorize
local Common = MasterWritsCompanion.UI.Common
local GOLD, ROW_TYPE, Number = Common.GOLD, Common.ROW_TYPE, Common.Number
MasterWritsCompanion.MaterialsPanel = {}

-- The Materials Used panel, and the Session totals window that lists the same materials.
local MATERIAL_ROW_HEIGHT = 26
local panel, materialsList, totalsWindow, totalsList

-- Tabs by material kind; every list is ordered by craft, kind, quality, then name.
local MATERIAL_TABS = { "All", "Base", "Upgrade", "Trait", "Style", "Reagent", "Rune", "Ingredient" }
local KIND_ORDER = { Base = 1, Upgrade = 2, Trait = 3, Style = 4, Reagent = 5, Rune = 6, Ingredient = 7 }
local materialTabControls = {}

-- Clicking a column header sorts both material lists by it (again: reverses); the corner button restores
-- the default order: craft, kind, best quality first, name. In the totals window Need and Have hold
-- "used / total" and "left", so they sort by those.
local MATERIAL_SORT_VALUES = {
  Craft = function(m) return m.craftOrder end,
  Name = function(m) return m.sortName end,
  Need = function(m, totals) return totals and m.used or m.need end,
  Have = function(m, totals) return totals and (m.total - m.used) or m.have end,
  Price = function(m) return m.price or -1 end,
  Cost = function(m, totals) return totals and m.totalCost or m.cost end,
}
local MATERIAL_TEXT_COLUMNS = { Craft = true, Name = true }
local MATERIAL_SORT_ARROW = { [true] = "|t14:14:EsoUI/Art/Miscellaneous/list_sortdown.dds|t", [false] = "|t14:14:EsoUI/Art/Miscellaneous/list_sortup.dds|t" }
local materialHeaders = {}

local function DefaultMaterialOrder(a, b)
  if a.craftOrder ~= b.craftOrder then return a.craftOrder < b.craftOrder end
  local ka, kb = KIND_ORDER[a.kind] or 9, KIND_ORDER[b.kind] or 9
  if ka ~= kb then return ka < kb end
  if a.quality ~= b.quality then return a.quality > b.quality end
  return a.sortName < b.sortName
end

local function SortMaterials(materials, totals)
  for _, material in ipairs(materials) do
    material.quality = material.quality or GetItemLinkFunctionalQuality(material.link)
    material.sortName = material.sortName or zo_strlower(MasterWritsCompanion.ItemName(material.link))
  end
  local sort = MasterWritsCompanion.sv.materialsSort
  local value = sort and MATERIAL_SORT_VALUES[sort.column]
  table.sort(materials, function(a, b)
    if value then
      local va, vb = value(a, totals), value(b, totals)
      if va ~= vb then
        if sort.desc then return va > vb end
        return va < vb
      end
    end
    return DefaultMaterialOrder(a, b)
  end)
  return materials
end

function MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
  local sort = MasterWritsCompanion.sv.materialsSort
  for _, header in ipairs(materialHeaders) do
    for column, title in pairs(header.titles) do
      -- The price column is named after the price source chosen in Settings.
      if column == "Price" then title = MasterWritsCompanion.Price.ColumnTitle() end
      local active = sort and sort.column == column
      header.control:GetNamedChild(column):SetText(active and (title .. " " .. MATERIAL_SORT_ARROW[sort.desc]) or title)
    end
  end
end

function MasterWritsCompanion.UI.SortMaterialsBy(column)
  local sort = MasterWritsCompanion.sv.materialsSort
  if sort and sort.column == column then
    sort.desc = not sort.desc
  else
    MasterWritsCompanion.sv.materialsSort = { column = column, desc = not MATERIAL_TEXT_COLUMNS[column] }
  end
  MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
  MasterWritsCompanion.UI.Refresh("view")
end

function MasterWritsCompanion.UI.ResetMaterialsSort()
  MasterWritsCompanion.sv.materialsSort = nil
  MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
  MasterWritsCompanion.UI.Refresh("view")
end

-- Shared by the panel and the totals window: craft, quality bar, icon, colored name, orange tint when kept.
local function SetupMaterialCells(row, data)
  local material = data.material
  row.material = material
  Common.SetRowBackground(row, data.odd, material.key and "orange" or nil)
  row:GetNamedChild("Craft"):SetText(L.CRAFT[material.craft] or "")
  Common.SetQuality(row:GetNamedChild("Quality"), GetItemLinkFunctionalQuality(material.link))
  row:GetNamedChild("Icon"):SetTexture((GetItemLinkInfo(material.link)))
  row:GetNamedChild("Name"):SetText(GetItemQualityColor(GetItemLinkFunctionalQuality(material.link))
    :Colorize("[" .. MasterWritsCompanion.ItemName(material.link) .. "]"))
end

local function SetupMaterialRow(row, data)
  local material = data.material
  SetupMaterialCells(row, data)
  row:GetNamedChild("Need"):SetText(Number(material.need))
  local have = Number(material.have)
  row:GetNamedChild("Have"):SetText(material.short and Color(C.RED, have) or have)
  row:GetNamedChild("Price"):SetText(material.price and Number(material.price) or "—")
  row:GetNamedChild("Cost"):SetText(material.price and Number(material.cost) or "—")
end

function MasterWritsCompanion.UI.OnMaterialEnter(row)
  if not row.material then return end
  row:GetNamedChild("Highlight"):SetHidden(false)
  MasterWritsCompanion.UI.ShowItemTooltip(row, row.material.link)
end

function MasterWritsCompanion.UI.OnMaterialClicked(row, button)
  if not row.material then return end
  if button == MOUSE_BUTTON_INDEX_RIGHT then
    MasterWritsCompanion.UI.ShowMaterialMenu(row)
  else
    ZO_PopupTooltip_SetLink(row.material.link)
  end
end

function MasterWritsCompanion.UI.OnMaterialExit(row)
  row:GetNamedChild("Highlight"):SetHidden(true)
  ClearTooltip(ItemTooltip)
end

function MasterWritsCompanion.UI.ShowMaterialMenu(row)
  local material = row.material
  if not material then return end
  ClearMenu()
  AddMenuItem(string.format(L.MENU_SKIP_USING, #material.groups),
    function() MasterWritsCompanion.Session.ExcludeGroups(material.groups) end)
  AddMenuItem(L.MENU_LINK, function() MasterWritsCompanion.LinkInChat(material.link) end)
  ShowMenu(row)
end

local function RefreshMaterialTabs(counts)
  local current = MasterWritsCompanion.sv.materialsTab or "All"
  for _, control in ipairs(materialTabControls) do
    local active = control.tabKey == current
    control:SetText(string.format("%s (%d)", L.KIND[control.tabKey] or control.tabKey, counts[control.tabKey] or 0))
    control:SetColor(unpack(active and { 1, 1, 1, 1 } or GOLD))
    control:GetNamedChild("Underline"):SetHidden(not active)
  end
end

-- When the chosen kind has nothing for these writs (say Reagent after switching to a gear tab), the first
-- kind that has something is shown instead, and stays chosen.
local function EffectiveMaterialsTab(materials)
  local tab = MasterWritsCompanion.sv.materialsTab or "All"
  if tab == "All" or #materials == 0 then return tab end
  local present = {}
  for _, material in ipairs(materials) do
    present[material.kind] = true
  end
  if present[tab] then return tab end
  for _, key in ipairs(MATERIAL_TABS) do
    if present[key] then
      MasterWritsCompanion.sv.materialsTab = key
      return key
    end
  end
  return tab
end

function MasterWritsCompanion.MaterialsPanel.Refresh(groups)
  -- The price column is named after the price source, which may change (Settings, an addon turned on or off).
  MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
  local materials = SortMaterials(MasterWritsCompanion.Plan.Materials(groups))
  local shortages = MasterWritsCompanion.Plan.Shortages(materials)
  local tab = EffectiveMaterialsTab(materials)
  ZO_ScrollList_Clear(materialsList)
  local dataList = ZO_ScrollList_GetDataList(materialsList)
  local counts = { All = #materials }
  local keyCost, totalCost = 0, 0
  for _, material in ipairs(materials) do
    counts[material.kind] = (counts[material.kind] or 0) + 1
    totalCost = totalCost + material.cost
    if material.key then
      keyCost = keyCost + material.cost
    end
    if tab == "All" or material.kind == tab then
      table.insert(dataList, ZO_ScrollList_CreateDataEntry(ROW_TYPE, { material = material, odd = #dataList % 2 == 0 }))
    end
  end
  ZO_ScrollList_Commit(materialsList)
  RefreshMaterialTabs(counts)

  local text
  if not MasterWritsCompanion.Price.Available() then
    text = Color(C.YELLOW, string.format(L.PRICE_MISSING, MasterWritsCompanion.Price.KnownNames(true)))
  else
    text = string.format(L.MATERIALS_COST, Color(C.ORANGE, L.KEPT), Number(keyCost), Number(totalCost))
  end
  if #shortages > 0 then
    text = text .. Color(C.RED, string.format(L.MATERIALS_MISSING, #shortages))
  end
  panel:GetNamedChild("MaterialsCost"):SetText(text)
end

function MasterWritsCompanion.UI.SelectMaterialsTab(key)
  MasterWritsCompanion.sv.materialsTab = key
  MasterWritsCompanion.UI.Refresh("view")
end

-- Session totals window
-- Every material the queued writs of the current tab take: spent on what is already crafted, and what is left.

local function SetupTotalsRow(row, data)
  local material = data.material
  SetupMaterialCells(row, data)
  local usedText = string.format("%s/%s", Number(material.used), Number(material.total))
  row:GetNamedChild("Need"):SetText(material.used >= material.total and Color(C.GREEN, usedText) or usedText)
  row:GetNamedChild("Have"):SetText(Number(material.total - material.used))
  row:GetNamedChild("Price"):SetText(material.price and Number(material.price) or "—")
  row:GetNamedChild("Cost"):SetText(material.price and Number(material.totalCost) or "—")
end

function MasterWritsCompanion.UI.RefreshTotals()
  if not totalsWindow or totalsWindow:IsHidden() then return end
  local tab = MasterWritsCompanion.sv.tab
  local crafts = tab ~= "all" and { [tab] = true } or nil
  local materials = SortMaterials(MasterWritsCompanion.Plan.AddSpent(MasterWritsCompanion.Plan.Materials(MasterWritsCompanion.UI.VisibleGroups(), true), crafts), true)
  ZO_ScrollList_Clear(totalsList)
  local dataList = ZO_ScrollList_GetDataList(totalsList)
  local usedCost, leftCost = 0, 0
  for i, material in ipairs(materials) do
    usedCost = usedCost + (material.price or 0) * material.used
    leftCost = leftCost + (material.price or 0) * (material.total - material.used)
    table.insert(dataList, ZO_ScrollList_CreateDataEntry(ROW_TYPE, { material = material, odd = i % 2 == 1 }))
  end
  ZO_ScrollList_Commit(totalsList)
  totalsWindow:GetNamedChild("Summary"):SetText(string.format(L.TOTALS_SUMMARY,
    Number(usedCost), Number(leftCost), Number(usedCost + leftCost)))
end

function MasterWritsCompanion.UI.ToggleTotals()
  if totalsWindow:IsHidden() then
    totalsWindow:SetHidden(false)
    totalsWindow:BringWindowToTop()
    MasterWritsCompanion.UI.RefreshTotals()
  else
    totalsWindow:SetHidden(true)
    ClearTooltip(ItemTooltip)
  end
end

function MasterWritsCompanion.UI.SaveTotalsPosition()
  MasterWritsCompanion.sv.totalsLeft = totalsWindow:GetLeft()
  MasterWritsCompanion.sv.totalsTop = totalsWindow:GetTop()
end

-- Clickable column titles plus a reset button in the left corner, where the quality bar sits in rows.
local function InitMaterialHeader(header, titles)
  Common.StyleHeader(header, titles, { "BG", "Quality", "Icon" })
  for column in pairs(titles) do
    local label = header:GetNamedChild(column)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseUp", function(_, button, upInside)
      if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
        MasterWritsCompanion.UI.SortMaterialsBy(column)
      end
    end)
  end
  local reset = WINDOW_MANAGER:CreateControl(header:GetName() .. "SortReset", header, CT_BUTTON)
  reset:SetDimensions(20, 20)
  reset:SetAnchor(LEFT, header, LEFT, 0, 0)
  reset:SetNormalTexture("EsoUI/Art/Miscellaneous/list_sortheader_icon_neutral.dds")
  reset:SetHandler("OnClicked", MasterWritsCompanion.UI.ResetMaterialsSort)
  reset:SetHandler("OnMouseEnter", function(self) ZO_Tooltips_ShowTextTooltip(self, TOP, L.MATERIALS_DEFAULT_ORDER) end)
  reset:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
  table.insert(materialHeaders, { control = header, titles = titles })
  MasterWritsCompanion.MaterialsPanel.ApplyHeaderTitles()
end

local function InitMaterials()
  materialsList = panel:GetNamedChild("MaterialsList")
  ZO_ScrollList_AddDataType(materialsList, ROW_TYPE, "MasterWritsCompanion_MaterialRow", MATERIAL_ROW_HEIGHT, function(row, data)
    if not row.initialized then
      row:GetNamedChild("BG"):SetColor(1, 1, 1, 0.04)
      row:GetNamedChild("Highlight"):SetColor(GOLD[1], GOLD[2], GOLD[3], 0.15)
      row.initialized = true
    end
    SetupMaterialRow(row, data)
  end)
  InitMaterialHeader(panel:GetNamedChild("MaterialsHeader"),
    { Craft = L.COLUMN_CRAFT, Name = L.COLUMN_MATERIAL, Need = L.COLUMN_NEED, Have = L.COLUMN_HAVE,
      Price = L.COLUMN_PRICE, Cost = L.COLUMN_TOTAL })
  local container = panel:GetNamedChild("MaterialsTabs")
  local previous
  for i, key in ipairs(MATERIAL_TABS) do
    local control = CreateControlFromVirtual("$(parent)Tab", container, "MasterWritsCompanion_TextTab", i)
    control.tabKey = key
    control:SetWidth(118)
    control.mwcFit = true
    control:GetNamedChild("Underline"):SetColor(unpack(GOLD))
    if previous then
      control:SetAnchor(LEFT, previous, RIGHT, 0, 0)
    else
      control:SetAnchor(LEFT, container, LEFT, 0, 0)
    end
    materialTabControls[i] = control
    previous = control
  end
end

local function InitTotals()
  totalsWindow = MasterWritsCompanion_TotalsWindow
  totalsWindow:GetNamedChild("Solid"):SetColor(0, 0, 0, 0.85)
  totalsList = totalsWindow:GetNamedChild("List")
  ZO_ScrollList_AddDataType(totalsList, ROW_TYPE, "MasterWritsCompanion_MaterialRow", MATERIAL_ROW_HEIGHT, function(row, data)
    if not row.initialized then
      row:GetNamedChild("BG"):SetColor(1, 1, 1, 0.04)
      row:GetNamedChild("Highlight"):SetColor(GOLD[1], GOLD[2], GOLD[3], 0.15)
      row.initialized = true
    end
    SetupTotalsRow(row, data)
  end)
  InitMaterialHeader(totalsWindow:GetNamedChild("Header"),
    { Craft = L.COLUMN_CRAFT, Name = L.COLUMN_MATERIAL, Need = L.COLUMN_USED_TOTAL, Have = L.COLUMN_LEFT,
      Price = L.COLUMN_PRICE, Cost = L.COLUMN_TOTAL_COST })
  if MasterWritsCompanion.sv.totalsLeft then
    totalsWindow:ClearAnchors()
    totalsWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, MasterWritsCompanion.sv.totalsLeft, MasterWritsCompanion.sv.totalsTop)
  end
end

-- mainPanel: the main window's panel that holds the materials.
function MasterWritsCompanion.MaterialsPanel.Init(mainPanel)
  panel = mainPanel
  InitMaterials()
  InitTotals()
end
