local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.GuildStore = {}

-- In AwesomeGuildStore's result list, left of the time: what a voucher of each master writ costs in all, in its
-- colour (VoucherColor), and under it crafting + the seller's price, per voucher. Only for writs with every
-- material priced. AwesomeGuildStore builds its list once a store is opened: its rows are hooked on the first
-- results. Plus a sort order by that voucher price, and the bags' red mark on the icon of a writ this character can't
-- craft (whether or not the voucher price is shown).
local SEARCH_RESULTS_DATA_TYPE = 1
-- AwesomeGuildStore puts the time left at x = 410 and gives the name 310; the column takes the end of the name.
local TIME_LEFT_X, NAME_WIDTH, COLUMN_WIDTH = 410, 310, 110
-- AwesomeGuildStore keeps 100 for another addon it knows; this one is free of it and of ones seen elsewhere.
local SORT_ORDER_ID = 130
local PARTS_COLOR = "888888"
local hooked

function MasterWritsCompanion.GuildStore.IsOn() return MasterWritsCompanion.sv.storeVoucher ~= false end

local function Refresh()
  if hooked then ZO_ScrollList_RefreshVisible(TRADING_HOUSE.searchResultsList) end
end
MasterWritsCompanion.GuildStore.Refresh = Refresh

function MasterWritsCompanion.GuildStore.SetOn(enabled)
  MasterWritsCompanion.sv.storeVoucher = enabled == true
  Refresh()
end

local function Gold(value) return ZO_CommaDelimitNumber(zo_round(value)) end

local function Label(row, offsetY)
  local label = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
  label:SetFont("ZoFontGame")
  label:SetDimensions(COLUMN_WIDTH, 20)
  label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
  label:SetAnchor(RIGHT, row, LEFT, TIME_LEFT_X - 14, offsetY)
  return label
end

-- A result's crafting and seller's price per voucher; nil unless it is a writ with every material priced.
local function Voucher(result)
  local info = result.itemLink and MasterWritsCompanion.API.WritCost(result.itemLink)
  if not (info and info.cost and not info.partial and info.vouchers > 0) then return nil end
  return info.cost / info.vouchers, result.purchasePrice / math.max(result.stackCount, 1) / info.vouchers
end

-- Rows are reused: what a row showed before is always overwritten. The name is given back its width only if it still
-- has the one set here (another addon may have set its own since).
local function UpdateRow(row, result)
  local button = row:GetNamedChild("Button")
  if button then
    local info = result.itemLink and MasterWritsCompanion.API.WritCost(result.itemLink)
    MasterWritsCompanion.Marks.SetProblem(button, info ~= nil and info.problem ~= nil)
  end
  local craft, seller
  if MasterWritsCompanion.GuildStore.IsOn() then craft, seller = Voucher(result) end
  local name = row:GetNamedChild("Name")
  if not craft then
    if row.mwcVoucher then
      row.mwcVoucher:SetText("")
      row.mwcParts:SetText("")
      if name:GetWidth() == NAME_WIDTH - COLUMN_WIDTH then name:SetWidth(NAME_WIDTH) end
    end
    return
  end
  if not row.mwcVoucher then
    row.mwcVoucher = Label(row, -10)
    row.mwcParts = Label(row, 10)
  end
  row.mwcVoucher:SetText(MasterWritsCompanion.VoucherColor.Paint(
    string.format(L.WRIT_TOOLTIP_PER_VOUCHER, Gold(craft + seller)), craft + seller))
  row.mwcParts:SetText(MasterWritsCompanion.Colorize(PARTS_COLOR, Gold(craft) .. " + " .. Gold(seller)))
  name:SetWidth(NAME_WIDTH - COLUMN_WIDTH)
end

local function HookRows()
  if hooked then return end
  local dataType = ZO_ScrollList_GetDataTypeTable(TRADING_HOUSE.searchResultsList, SEARCH_RESULTS_DATA_TYPE)
  if not dataType then return end
  local setup = dataType.setupCallback
  dataType.setupCallback = function(row, result, ...)
    setup(row, result, ...)
    UpdateRow(row, result)
  end
  hooked = true
  -- Drawn before this callback: once more with the column.
  Refresh()
end

-- AwesomeGuildStore's comparator: 1 when a goes first (the cheaper voucher, crafting included), -1 when b; anything
-- without a voucher price last.
local function CompareVoucher(a, b)
  local craftA, sellerA = Voucher(a)
  local craftB, sellerB = Voucher(b)
  local valueA, valueB = craftA and craftA + sellerA or math.huge, craftB and craftB + sellerB or math.huge
  if valueA == valueB then return 0 end
  return valueA < valueB and 1 or -1
end

local function RegisterSortOrder(AGS)
  local SortOrderBase = AGS.class and AGS.class.SortOrderBase
  if not SortOrderBase then return end
  local SortOrder = SortOrderBase:Subclass()
  function SortOrder:Initialize() SortOrderBase.Initialize(self, SORT_ORDER_ID, L.STORE_SORT_VOUCHER, CompareVoucher) end
  AGS:RegisterSortOrder(SortOrder:New())
end

function MasterWritsCompanion.GuildStore.Init()
  local AGS = AwesomeGuildStore
  if not (AGS and AGS.RegisterCallback and AGS.callback and AGS.callback.SEARCH_RESULT_UPDATE) then return end
  AGS:RegisterCallback(AGS.callback.SEARCH_RESULT_UPDATE, HookRows)
  if AGS.callback.AFTER_FILTER_SETUP then
    AGS:RegisterCallback(AGS.callback.AFTER_FILTER_SETUP, function() RegisterSortOrder(AGS) end)
  end
end
