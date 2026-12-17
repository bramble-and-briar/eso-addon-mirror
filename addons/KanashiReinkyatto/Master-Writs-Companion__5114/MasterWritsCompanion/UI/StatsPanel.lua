local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
local Common = MasterWritsCompanion.UI.Common
local GOLD, Number = Common.GOLD, Common.Number
MasterWritsCompanion.StatsPanel = {}

-- The Stats panel: writs queued, ready and turned in, and what the session's writs gave.
local panel

-- Rows: writs, vouchers, materials (gold at the chosen source's prices), gold per voucher.
-- Columns: queued, ready, turned in this session.
local STAT_ROWS = { L.STAT_WRITS, L.STAT_VOUCHERS, L.STAT_MATERIALS, L.STAT_GOLD_PER_VOUCHER }
local STAT_COLUMNS = { L.STAT_QUEUED, L.STAT_READY, L.STAT_TURNED_IN }
local STAT_ROW_HEIGHT, STAT_LABEL_WIDTH, STAT_COLUMN_WIDTH = 22, 150, 120
local statCells = {}

local function StatCell(grid, row, column)
  local label = WINDOW_MANAGER:CreateControl(nil, grid, CT_LABEL)
  label:SetFont(row == 0 and "ZoFontGameSmall" or "ZoFontGame")
  label:SetDimensions(column == 0 and STAT_LABEL_WIDTH or STAT_COLUMN_WIDTH, STAT_ROW_HEIGHT)
  label.mwcFit = true
  label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  label:SetHorizontalAlignment(column == 0 and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
  local x = column == 0 and 0 or STAT_LABEL_WIDTH + (column - 1) * STAT_COLUMN_WIDTH
  label:SetAnchor(TOPLEFT, grid, TOPLEFT, x, row * STAT_ROW_HEIGHT)
  return label
end

function MasterWritsCompanion.StatsPanel.Init(mainPanel)
  panel = mainPanel
  local grid = panel:GetNamedChild("StatsGrid")
  for column, title in ipairs(STAT_COLUMNS) do
    local header = StatCell(grid, 0, column)
    header:SetColor(unpack(GOLD))
    header:SetText(title)
  end
  for row, title in ipairs(STAT_ROWS) do
    local label = StatCell(grid, row, 0)
    label:SetColor(unpack(GOLD))
    label:SetText(title)
    statCells[row] = {}
    for column = 1, #STAT_COLUMNS do
      statCells[row][column] = StatCell(grid, row, column)
    end
  end
end

local function StatColumn(column, writs, vouchers, materials)
  local values = {
    Number(writs), Number(vouchers) .. " v", Number(materials) .. " g",
    vouchers > 0 and (Number(materials / vouchers) .. " g/v") or "—",
  }
  for row, value in ipairs(values) do
    statCells[row][column]:SetText(value)
  end
end

-- Every writ, whatever tab is open. Queued and ready: the plan's writs. Turned in: the session journal.
function MasterWritsCompanion.StatsPanel.Refresh(groups)
  local totals = MasterWritsCompanion.Plan.Totals(groups)
  StatColumn(1, totals.writs, totals.vouchers, totals.materials)
  StatColumn(2, totals.ready, totals.readyVouchers, totals.readyMaterials)
  local count, vouchers, materials = MasterWritsCompanion.Journal.Completed()
  local gold = 0
  for _, material in pairs(materials) do
    gold = gold + material.amount * (MasterWritsCompanion.Price.Of(material.link) or 0)
  end
  StatColumn(3, count, vouchers, gold)
  panel:GetNamedChild("StatsSession"):SetText(MasterWritsCompanion.Session.Summary())
  MasterWritsCompanion.UI.RefreshXpGained()
end

-- 3000636 -> "3,000,636", commas whatever the client's language.
local function WithCommas(value)
  local text, count = tostring(zo_round(value)), 0
  repeat text, count = text:gsub("^(%d+)(%d%d%d)", "%1,%2") until count == 0
  return text
end

-- Next to the session's start: the experience and gold writs gave since. Experience as the game shortens it,
-- gold in full.
function MasterWritsCompanion.UI.RefreshXpGained()
  if not panel then return end
  panel:GetNamedChild("StatsXp"):SetText(string.format("|t22:22:/esoui/art/icons/icon_experience.dds|t %s",
    ZO_AbbreviateAndLocalizeNumber(MasterWritsCompanion.XpBonus.Gained(), 1, true)))
  panel:GetNamedChild("StatsGold"):SetText(string.format("|t18:18:/esoui/art/currency/currency_gold.dds|t %s",
    WithCommas(MasterWritsCompanion.XpBonus.GoldGained())))
  panel:GetNamedChild("StatsVouchers"):SetText(string.format("|t18:18:/esoui/art/currency/currency_writvoucher.dds|t %s",
    WithCommas(MasterWritsCompanion.XpBonus.VouchersGained())))
end
