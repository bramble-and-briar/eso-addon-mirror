-- MANA Deals by Beardborn
-- Highlights guild trader search results that are cheaper than the Tamriel Trade Centre price
-- by a percent or a gold threshold (OR), with optional per-item rules.
-- UI texts are English; translations live in lang/<language>.lua (see MANADeals.T).
-- AI disclosure: written with the help of an AI assistant (Claude by Anthropic) from the author's design;
-- tested in game and maintained by the author.

-- The single global MANADeals is shared with the language files in lang/.
MANADeals = MANADeals or {}
local MD = MANADeals
local T = MD.T

MD.name = "MANADeals"
MD.displayName = "MANA Deals"
MD.version = "1.1.1"
MD.author = "Beardborn"

local SV_VERSION = 1

local SOURCE_SUGGESTED = "suggested"   -- TTC suggested price (lower bound of "Suggested: X ~ Y")
local SOURCE_AVERAGE   = "average"     -- TTC average listing price
local SOURCE_SALES     = "sales"       -- TTC average sale price

local NODATA_NONE = "none"
local NODATA_MARK = "mark"

local DEFAULTS = {
    enabled = true,
    source = SOURCE_SUGGESTED,
    minEntries = 5,           -- minimum TTC entries for a price to be trusted
    percentOn = true,
    percent = 20,             -- deal if at least this much cheaper (percent)
    goldOn = false,
    gold = 50000,             -- deal if the whole listing saves at least this much gold
    noData = NODATA_NONE,
    color = { r = 0.2, g = 0.8, b = 0.2, a = 0.25 },
    chatSummary = true,
    markInventory = false,    -- eye mark + rule tooltip for watched items in inventory and bank
    dealColumn = true,        -- own "Deal" column at the right of the trader results (else a label under the price)

    -- [itemId] = { name, link, never, percentOn, percent, goldOn, gold, targetOn, target }
    itemRules = {},
}

local sv
local panel
local ui = { item = nil }
local hooked = false

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local PREFIX = "|c40C0E0[MANA Deals]|r "
local function Say(text) d(PREFIX .. text) end

local GOLD_ICON = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"
local EYE_TEXTURE = "MANADeals/eye.dds"
local EYE_ICON = "|t20:20:" .. EYE_TEXTURE .. "|t"
local EYE_PREFIX = EYE_ICON .. " "

local function Num(n) return ZO_CommaDelimitNumber(zo_round(n)) end

-- An item is "watched" if it has a rule that is not "never mark".
local function WatchedRule(link)
    if not link or link == "" then return nil end
    local rule = sv.itemRules[GetItemLinkItemId(link)]
    if rule and not rule.never then return rule end
    return nil
end

-- Puts the eye before the item name (the game rewrites the name on every row setup).
local function MarkName(row, watched)
    local name = row:GetNamedChild("Name")
    if not name then return end
    local text = name:GetText() or ""
    local marked = text:sub(1, #EYE_PREFIX) == EYE_PREFIX
    if watched and not marked then
        name:SetText(EYE_PREFIX .. text)
    elseif not watched and marked then
        name:SetText(text:sub(#EYE_PREFIX + 1))
    end
end

local function ItemName(link) return zo_strformat("<<t:1>>", GetItemLinkName(link)) end

local function ColoredName(link)
    local quality = GetItemLinkDisplayQuality(link)
    return GetItemQualityColor(quality):Colorize(ItemName(link))
end

---------------------------------------------------------------------------
-- Prices
---------------------------------------------------------------------------

-- Reference unit price from Tamriel Trade Centre, or nil if there is no trusted price.
local function GetReferencePrice(link)
    local info = TamrielTradeCentrePrice:GetPriceInfo(link)
    if not info then return nil end
    local price, entries
    if sv.source == SOURCE_AVERAGE then
        price, entries = info.Avg, info.EntryCount
    elseif sv.source == SOURCE_SALES then
        price, entries = info.SaleAvg, info.SaleEntryCount
    else
        price, entries = info.SuggestedPrice, info.EntryCount
    end
    if not price or price <= 0 then return nil end
    if (entries or 0) < sv.minEntries then return nil end
    return price
end

-- Evaluates one listing. Returns nil (nothing to show) or a table:
-- { deal = bool, noData = bool, percent = n, saving = n, target = bool }
function MD.Evaluate(link, stackCount, totalPrice)
    if not link or link == "" or not stackCount or stackCount <= 0 or not totalPrice then return nil end
    local itemId = GetItemLinkItemId(link)
    local rule = sv.itemRules[itemId]
    if rule and rule.never then return nil end

    local percentOn, percent, goldOn, gold = sv.percentOn, sv.percent, sv.goldOn, sv.gold
    if rule then
        percentOn, percent, goldOn, gold = rule.percentOn, rule.percent, rule.goldOn, rule.gold
    end

    local unitPrice = totalPrice / stackCount
    local result = { deal = false, noData = false }

    if rule and rule.targetOn and (rule.target or 0) > 0 and unitPrice <= rule.target then
        result.deal = true
        result.target = true
    end

    local reference = GetReferencePrice(link)
    if reference then
        local unitSaving = reference - unitPrice
        if unitSaving > 0 then
            result.percent = unitSaving / reference * 100
            result.saving = unitSaving * stackCount   -- saving for the whole listing
            if percentOn and result.percent >= percent then result.deal = true end
            if goldOn and result.saving >= gold then result.deal = true end
        end
    elseif not result.deal then
        result.noData = true
    end
    return result
end

local function DealText(result)
    local parts = {}
    if result.percent then parts[#parts + 1] = "−" .. zo_floor(result.percent) .. "%" end
    if result.saving then parts[#parts + 1] = "−" .. Num(result.saving) .. GOLD_ICON end
    if result.target then parts[#parts + 1] = T"target" end
    return table.concat(parts, " · ")
end

-- Short text of a rule's conditions, e.g. "−20% or target 5 gold".
local function RuleSummary(rule)
    if rule.never then return T"never mark" end
    local parts = {}
    if rule.percentOn then parts[#parts + 1] = "−" .. rule.percent .. "%" end
    if rule.goldOn then parts[#parts + 1] = "−" .. Num(rule.gold) .. GOLD_ICON end
    if rule.targetOn and (rule.target or 0) > 0 then
        parts[#parts + 1] = zo_strformat(T"target <<1>>", Num(rule.target) .. GOLD_ICON)
    end
    if #parts == 0 then return T"no conditions" end
    return table.concat(parts, T" or ")
end

-- Highest unit price that still passes the rule (conditions are OR), or nil.
-- Without a stack size the gold condition is skipped (it depends on the stack).
local function RuleThreshold(rule, reference, stackCount)
    local best
    local function consider(p) if p and p > 0 and (not best or p > best) then best = p end end
    if reference then
        if rule.percentOn then consider(reference * (1 - rule.percent / 100)) end
        if rule.goldOn and stackCount and stackCount > 0 then consider(reference - rule.gold / stackCount) end
    end
    if rule.targetOn and (rule.target or 0) > 0 then consider(rule.target) end
    return best
end

local function Price(n)
    if n >= 100 then return Num(n) .. GOLD_ICON end
    return string.format("%.2f", n):gsub("%.?0+$", "") .. GOLD_ICON
end

-- Adds the MANA Deals block to an item tooltip: the deal (trader listings) and/or the rule (watched items).
-- stackCount/totalPrice are given for trader listings.
local function AddRuleTooltip(tooltip, link, stackCount, totalPrice)
    local rule = WatchedRule(link)
    local result = (stackCount and totalPrice) and MD.Evaluate(link, stackCount, totalPrice) or nil
    local deal = result and result.deal
    if not rule and not deal then return end

    ZO_Tooltip_AddDivider(tooltip)
    if rule then
        tooltip:AddLine(EYE_ICON .. " " .. T"MANA Deals: watched item", "ZoFontGameBold", 0.38, 0.82, 0.94)
    else
        tooltip:AddLine("MANA Deals", "ZoFontGameBold", 0.38, 0.82, 0.94)
    end
    if deal then
        tooltip:AddLine(zo_strformat(T"Deal: <<1>>", DealText(result)), "ZoFontGameBold", 0.4, 1, 0.4)
    end
    if rule then
        tooltip:AddLine(zo_strformat(T"Rule: <<1>>", RuleSummary(rule)), "ZoFontGame", 0.85, 0.85, 0.85)
    end

    local reference = GetReferencePrice(link)
    -- The TTC price itself is already in the tooltip (added by Tamriel Trade Centre).
    if rule and not reference then
        tooltip:AddLine(T"no TTC data", "ZoFontGame", 0.6, 0.6, 0.6)
    end

    if not rule then return end
    local threshold = RuleThreshold(rule, reference, stackCount)
    if not threshold then return end
    if not (stackCount and stackCount > 0 and totalPrice) then
        tooltip:AddLine(zo_strformat(T"Deal at: <<1>> per unit or less", Price(threshold)), "ZoFontGame", 0.85, 0.85, 0.85)
        return
    end

    local unitPrice = totalPrice / stackCount
    if unitPrice <= threshold then
        tooltip:AddLine(zo_strformat(T"This listing passes the rule (<<1>> per unit, limit <<2>>)",
            Price(unitPrice), Price(threshold)), "ZoFontGame", 0.4, 1, 0.4)
    else
        local over = (unitPrice - threshold) / threshold * 100
        tooltip:AddLine(zo_strformat(T"<<1>> per unit, limit <<2>>: <<3>>% too expensive",
            Price(unitPrice), Price(threshold), zo_ceil(over)), "ZoFontGame", 0.95, 0.7, 0.3)
    end
end

---------------------------------------------------------------------------
-- Guild trader search results (keyboard UI)
---------------------------------------------------------------------------

-- Own "Deal" column at the right edge. Space is taken from the item name (−30 px)
-- and both price columns (−20 px each). Original values are read from the game's controls.
local COLUMN_WIDTH = 70
local NAME_CUT, PRICE_CUT = 30, 20
local original = {}

local function Resize(ctrl, key, cut, apply)
    if not ctrl then return end
    if not original[key] then original[key] = ctrl:GetWidth() end
    ctrl:SetWidth(apply and (original[key] - cut) or original[key])
end

local function LayoutHeader()
    local sortBy = ZO_TradingHouseBrowseItemsRightPaneSearchSortBy
    if not sortBy then return end
    local apply = sv.enabled and sv.dealColumn
    Resize(sortBy:GetNamedChild("Name"), "hName", NAME_CUT, apply)
    Resize(sortBy:GetNamedChild("PricePerUnit"), "hUnit", PRICE_CUT, apply)
    local price = sortBy:GetNamedChild("Price")
    Resize(price, "hPrice", PRICE_CUT, apply)

    if not ui.header and price then
        local template = price:GetNamedChild("Name")
        local header = WINDOW_MANAGER:CreateControl(nil, sortBy, CT_LABEL)
        header:SetAnchor(LEFT, price, RIGHT, 0, 0)
        header:SetDimensions(COLUMN_WIDTH, price:GetHeight())
        header:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        header:SetFont("ZoFontHeader")
        header:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE)
        if template then header:SetColor(template:GetColor()) end
        header:SetText(T"Deal")
        header:SetMouseEnabled(false)
        ui.header = header
    end
    if ui.header then ui.header:SetHidden(not apply) end
end

local function LayoutRow(row)
    local apply = sv.enabled and sv.dealColumn
    local name = row:GetNamedChild("Name")
    local time = row:GetNamedChild("TimeRemaining")
    if name and time then
        if not original.timeOffset then
            local ok, point, relTo, relPoint, ox, oy = time:GetAnchor(0)
            if ok and relTo == name then original.timeOffset = { point, relPoint, ox, oy } end
        end
        local a = original.timeOffset
        if a then
            time:ClearAnchors()
            time:SetAnchor(a[1], name, a[2], apply and (a[3] - NAME_CUT) or a[3], a[4])
        end
        Resize(name, "rName", NAME_CUT, apply)
    end
    Resize(row:GetNamedChild("SellPricePerUnit"), "rUnit", PRICE_CUT, apply)
    Resize(row:GetNamedChild("SellPrice"), "rPrice", PRICE_CUT, apply)
end

local function GetDecoration(row)
    if row.manaDeals then return row.manaDeals end
    local deco = {}
    local bg = WINDOW_MANAGER:CreateControl(nil, row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    bg:SetEdgeColor(0, 0, 0, 0)
    bg:SetDrawLayer(DL_BACKGROUND)
    bg:SetMouseEnabled(false)
    deco.bg = bg

    local label = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
    label:SetFont("ZoFontGameSmall")
    label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local price = row:GetNamedChild("SellPrice")
    if price then
        label:SetAnchor(TOPRIGHT, price, BOTTOMRIGHT, 0, -2)
    else
        label:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -8, -2)
    end
    label:SetMouseEnabled(false)
    deco.label = label

    local cell = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
    cell:SetFont("ZoFontGameSmall")
    cell:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    cell:SetDimensions(COLUMN_WIDTH, row:GetHeight())
    cell:SetAnchor(RIGHT, row, RIGHT, -2, 0)
    cell:SetMouseEnabled(false)
    deco.cell = cell

    row.manaDeals = deco
    return deco
end

local function HideDecoration(row)
    local deco = row.manaDeals
    if deco then
        deco.bg:SetHidden(true)
        deco.label:SetHidden(true)
        deco.cell:SetHidden(true)
    end
end

-- Shows the deal text either in the own column (two lines) or as the old label under the price.
local function ShowDealText(deco, result, r, g, b)
    if sv.dealColumn then
        deco.label:SetHidden(true)
        -- Only the percent here; the gold saving is in the item tooltip.
        local text
        if result.noData then
            text = T"no TTC"
            deco.cell:SetFont("ZoFontGameSmall")
        else
            text = result.percent and ("−" .. zo_floor(result.percent) .. "%") or (result.target and T"target") or ""
            deco.cell:SetFont("ZoFontGameLargeBold")
        end
        deco.cell:SetColor(r, g, b, 1)
        deco.cell:SetText(text)
        deco.cell:SetHidden(false)
    else
        deco.cell:SetHidden(true)
        deco.label:SetColor(r, g, b, 1)
        deco.label:SetText(result.noData and T"no TTC data" or DealText(result))
        deco.label:SetHidden(false)
    end
end

local function DecorateRow(row, data)
    LayoutRow(row)
    if not sv.enabled or not data or not data.slotIndex then
        HideDecoration(row)
        MarkName(row, false)
        return
    end
    local link = GetTradingHouseSearchResultItemLink(data.slotIndex)
    MarkName(row, WatchedRule(link) ~= nil)
    local _, _, _, stackCount, _, _, totalPrice = GetTradingHouseSearchResultItemInfo(data.slotIndex)
    local result = MD.Evaluate(link, stackCount, totalPrice)
    if not result then HideDecoration(row) return end

    local deco = GetDecoration(row)
    if result.deal then
        local c = sv.color
        deco.bg:SetCenterColor(c.r, c.g, c.b, c.a)
        deco.bg:SetHidden(false)
        ShowDealText(deco, result, 1, 1, 1)
    elseif result.noData and sv.noData == NODATA_MARK then
        deco.bg:SetHidden(true)
        ShowDealText(deco, result, 0.6, 0.6, 0.6)
    else
        HideDecoration(row)
    end
end

local function TryHook()
    LayoutHeader()
    if hooked then return end
    local list = TRADING_HOUSE.searchResultsList
    if not list or not list.dataTypes then return end
    for _, dataType in pairs(list.dataTypes) do
        if dataType.setupCallback then
            SecurePostHook(dataType, "setupCallback", DecorateRow)
        end
    end
    hooked = true
end

function MD.RefreshResults()
    LayoutHeader()
    local list = TRADING_HOUSE.searchResultsList
    if hooked and list and not list:IsHidden() then ZO_ScrollList_RefreshVisible(list) end
end

---------------------------------------------------------------------------
-- Inventory and bank marks (optional), tooltips
---------------------------------------------------------------------------

local function InventoryLists()
    local lists = {}
    for _, inventory in pairs(PLAYER_INVENTORY.inventories) do
        if inventory.listView then lists[#lists + 1] = inventory.listView end
    end
    return lists
end

local function DecorateInventoryRow(row, data)
    local watched = false
    if sv.enabled and sv.markInventory and data and data.bagId and data.slotIndex then
        watched = WatchedRule(GetItemLink(data.bagId, data.slotIndex)) ~= nil
    end
    MarkName(row, watched)
end

local function HookInventories()
    for _, list in ipairs(InventoryLists()) do
        -- Data type 1 is the item row; other types (headers added by category add-ons) are left alone.
        local itemType = list.dataTypes and list.dataTypes[1]
        if itemType and itemType.setupCallback then
            SecurePostHook(itemType, "setupCallback", DecorateInventoryRow)
        end
    end
end

function MD.RefreshInventories()
    for _, list in ipairs(InventoryLists()) do
        if not list:IsHidden() then ZO_ScrollList_RefreshVisible(list) end
    end
end

local function HookTooltips()
    ZO_PostHook(ItemTooltip, "SetTradingHouseItem", function(tooltip, index)
        if not sv.enabled or not index then return end
        local link = GetTradingHouseSearchResultItemLink(index)
        local _, _, _, stackCount, _, _, totalPrice = GetTradingHouseSearchResultItemInfo(index)
        AddRuleTooltip(tooltip, link, stackCount, totalPrice)
    end)
    ZO_PostHook(ItemTooltip, "SetBagItem", function(tooltip, bagId, slotIndex)
        if not sv.enabled or not sv.markInventory then return end
        AddRuleTooltip(tooltip, GetItemLink(bagId, slotIndex))
    end)
end

local function ChatSummary()
    if not sv.enabled or not sv.chatSummary then return end
    local numItems = GetTradingHouseSearchResultsInfo()
    local count, best, bestResult = 0, nil, nil
    for i = 1, numItems do
        local link = GetTradingHouseSearchResultItemLink(i)
        local _, _, _, stackCount, _, _, totalPrice = GetTradingHouseSearchResultItemInfo(i)
        local result = MD.Evaluate(link, stackCount, totalPrice)
        if result and result.deal then
            count = count + 1
            if not bestResult or (result.percent or 0) > (bestResult.percent or 0) then
                best, bestResult = link, result
            end
        end
    end
    if count == 0 then return end
    local text = zo_strformat(T"On this page: <<1>>.", MD.LOTS(count))
    local details = DealText(bestResult)
    if details ~= "" then
        text = text .. " " .. zo_strformat(T"Best: <<1>> (<<2>>)", best, details)
    else
        text = text .. " " .. zo_strformat(T"Best: <<1>>", best)
    end
    Say(text)
end

local function OnTradingHouseResponse(_, responseType, result)
    TryHook()
    if responseType == TRADING_HOUSE_RESULT_SEARCH_PENDING and result == TRADING_HOUSE_RESULT_SUCCESS then
        ChatSummary()
    end
end

---------------------------------------------------------------------------
-- Rules
---------------------------------------------------------------------------

function MD.CreateRule(link)
    local itemId = GetItemLinkItemId(link)
    if not itemId or itemId == 0 then return nil end
    if not sv.itemRules[itemId] then
        sv.itemRules[itemId] = {
            name = ColoredName(link),
            link = link,
            never = false,
            percentOn = sv.percentOn, percent = sv.percent,
            goldOn = sv.goldOn, gold = sv.gold,
            targetOn = false, target = 0,
        }
        Say(zo_strformat(T"Rule created: <<1>>. Adjust it in the settings.", link))
    end
    return itemId
end

function MD.RemoveRule(itemId)
    local rule = sv.itemRules[itemId]
    if not rule then return end
    sv.itemRules[itemId] = nil
    Say(zo_strformat(T"Rule removed: <<1>>", rule.link or rule.name or tostring(itemId)))
    if ui.item == itemId then ui.item = nil end
    MD.RefreshSettings()
    MD.RefreshResults()
    MD.RefreshInventories()
end

function MD.OpenRule(itemId)
    ui.item = itemId
    LibAddonMenu2:OpenToPanel(panel)
    MD.RefreshSettings()
end

---------------------------------------------------------------------------
-- Context menu (right-click on an item: inventory, bank, guild trader results)
---------------------------------------------------------------------------

local function GetSlotLink(inventorySlot)
    local slotType = inventorySlot.slotType
    if slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_RESULT and inventorySlot.slotIndex then
        return GetTradingHouseSearchResultItemLink(inventorySlot.slotIndex)
    elseif slotType == SLOT_TYPE_TRADING_HOUSE_ITEM_LISTING and inventorySlot.slotIndex then
        return GetTradingHouseListingItemLink(inventorySlot.slotIndex)
    end
    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if bagId and slotIndex then return GetItemLink(bagId, slotIndex) end
    return nil
end

local function AddContextMenu(inventorySlot)
    if not sv.enabled then return end
    local link = GetSlotLink(inventorySlot)
    if not link or link == "" then return end
    local itemId = GetItemLinkItemId(link)
    if not itemId or itemId == 0 then return end

    if sv.itemRules[itemId] then
        AddCustomMenuItem(T"Deals: edit rule", function() MD.OpenRule(itemId) end)
        AddCustomMenuItem(T"Deals: remove rule", function() MD.RemoveRule(itemId) end)
    else
        AddCustomMenuItem(T"Deals: rule for this item", function()
            local id = MD.CreateRule(link)
            if id then MD.OpenRule(id) end
            MD.RefreshResults()
            MD.RefreshInventories()
        end)
    end
end

---------------------------------------------------------------------------
-- Settings (LibAddonMenu)
---------------------------------------------------------------------------

local function RuleChoices()
    local ids = {}
    for id in pairs(sv.itemRules) do ids[#ids + 1] = id end
    local function plain(id)
        local rule = sv.itemRules[id]
        return rule.link and ItemName(rule.link) or tostring(id)
    end
    table.sort(ids, function(a, b) return plain(a) < plain(b) end)
    local names, values = {}, {}
    for _, id in ipairs(ids) do
        names[#names + 1] = sv.itemRules[id].name or plain(id)
        values[#values + 1] = id
    end
    if #names == 0 then
        names[1] = "—"
        values[1] = 0
    end
    return names, values
end

local function RulesText()
    local lines = {}
    for _, rule in pairs(sv.itemRules) do
        lines[#lines + 1] = (rule.name or "?") .. ": " .. RuleSummary(rule)
    end
    if #lines == 0 then return T"No item rules yet. Right-click an item → Deals: rule for this item." end
    table.sort(lines)
    return table.concat(lines, "\n")
end

local function SetDescription(refName, text)
    local ctrl = _G[refName]
    if not ctrl then return end
    if ctrl.data then ctrl.data.text = text end
    if ctrl.desc then ctrl.desc:SetText(text) end
end

function MD.RefreshSettings()
    if ui.item and not sv.itemRules[ui.item] then ui.item = nil end
    local dropdown = _G["MANADeals_RuleDropdown"]
    if dropdown and dropdown.UpdateChoices then
        dropdown:UpdateChoices(RuleChoices())
    end
    SetDescription("MANADeals_RuleList", RulesText())
    if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
end

-- Resets the general settings to their defaults; item rules are kept.
function MD.ResetSettings()
    for key, value in pairs(DEFAULTS) do
        if key ~= "itemRules" then
            sv[key] = (type(value) == "table") and ZO_ShallowTableCopy(value) or value
        end
    end
    Say(T"Settings reset to defaults. Item rules are kept.")
    MD.RefreshSettings()
    MD.RefreshResults()
    MD.RefreshInventories()
end

local function Rule() return ui.item and sv.itemRules[ui.item] end
local function NoRule() return Rule() == nil end
local function RuleOff() local r = Rule() return r == nil or r.never end

local function Changed()
    MD.RefreshResults()
    MD.RefreshInventories()
end

local function RuleChanged()
    SetDescription("MANADeals_RuleList", RulesText())
    MD.RefreshResults()
    MD.RefreshInventories()
end

local function CreateSettings()
    local LAM = LibAddonMenu2
    local ruleNames, ruleValues = RuleChoices()

    panel = LAM:RegisterAddonPanel("MANADeals_Panel", {
        type = "panel",
        name = MD.displayName,
        displayName = MD.displayName,
        author = MD.author,
        version = MD.version,
        slashCommand = "/manadealssettings",
        registerForRefresh = true,
    })

    local options = {
        { type = "description",
          text = T"Guild trader listings cheaper than the Tamriel Trade Centre price are highlighted. A listing is a deal if it is cheaper by the percent OR saves the gold amount (for the whole listing). Items with your rule are marked with an eye." },

        { type = "header", name = T"General" },
        { type = "checkbox", name = T"Highlight deals",
          getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v Changed() end },
        { type = "dropdown", name = T"Compare with",
          tooltip = T"Suggested: the lower bound of the TTC suggested price. Average: TTC average listing price. Sales: TTC average sale price.",
          choices = { T"TTC suggested price", T"TTC average price", T"TTC average sale price" },
          choicesValues = { SOURCE_SUGGESTED, SOURCE_AVERAGE, SOURCE_SALES },
          getFunc = function() return sv.source end,
          setFunc = function(v) sv.source = v Changed() end },
        { type = "slider", name = T"Minimum TTC entries",
          tooltip = T"Prices based on fewer entries are not trusted (no highlight).",
          min = 1, max = 50, step = 1,
          getFunc = function() return sv.minEntries end,
          setFunc = function(v) sv.minEntries = v Changed() end },
        { type = "checkbox", name = T"Percent threshold",
          getFunc = function() return sv.percentOn end,
          setFunc = function(v) sv.percentOn = v Changed() end },
        { type = "slider", name = T"Cheaper by at least, %",
          min = 1, max = 90, step = 1,
          disabled = function() return not sv.percentOn end,
          getFunc = function() return sv.percent end,
          setFunc = function(v) sv.percent = v Changed() end },
        { type = "checkbox", name = T"Gold threshold",
          tooltip = T"Saving for the whole listing (price difference × stack size).",
          getFunc = function() return sv.goldOn end,
          setFunc = function(v) sv.goldOn = v Changed() end },
        { type = "editbox", name = T"Saves at least, gold",
          textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
          disabled = function() return not sv.goldOn end,
          getFunc = function() return tostring(sv.gold) end,
          setFunc = function(v) sv.gold = tonumber(v) or 0 Changed() end },
        { type = "checkbox", name = T"Separate \"Deal\" column",
          tooltip = T"Show the discount in an own column at the right edge of the results. Off: a small label under the price.",
          getFunc = function() return sv.dealColumn end,
          setFunc = function(v) sv.dealColumn = v Changed() end },
        { type = "dropdown", name = T"Items without TTC data",
          choices = { T"Do not mark", T"Gray \"no TTC data\" label" },
          choicesValues = { NODATA_NONE, NODATA_MARK },
          getFunc = function() return sv.noData end,
          setFunc = function(v) sv.noData = v Changed() end },
        { type = "colorpicker", name = T"Highlight color",
          getFunc = function() local c = sv.color return c.r, c.g, c.b, c.a end,
          setFunc = function(r, g, b, a) sv.color = { r = r, g = g, b = b, a = a } Changed() end },
        { type = "checkbox", name = T"Chat summary after a search",
          getFunc = function() return sv.chatSummary end,
          setFunc = function(v) sv.chatSummary = v end },
        { type = "checkbox", name = T"Mark watched items in inventory and bank",
          tooltip = T"Items with your rule get an eye before the name and the rule in the tooltip. At the guild trader they are always marked.",
          getFunc = function() return sv.markInventory end,
          setFunc = function(v) sv.markInventory = v Changed() end },

        { type = "button", name = T"Reset to defaults",
          tooltip = T"Resets the general settings above to their default values. Item rules are kept.",
          isDangerous = true,
          warning = T"Item rules are kept.",
          func = function() MD.ResetSettings() end },

        { type = "header", name = T"Item rules" },
        { type = "description",
          text = T"Rules have priority over the general thresholds. Create one with right-click on an item (inventory, bank or guild trader) → Deals: rule for this item." },
        { type = "dropdown", name = T"Item", scrollable = true,
          choices = ruleNames, choicesValues = ruleValues,
          reference = "MANADeals_RuleDropdown",
          getFunc = function() return ui.item or 0 end,
          setFunc = function(v) ui.item = (v ~= 0 and sv.itemRules[v]) and v or nil end },
        { type = "checkbox", name = T"Never mark this item",
          disabled = NoRule,
          getFunc = function() local r = Rule() return r and r.never or false end,
          setFunc = function(v) local r = Rule() if r then r.never = v RuleChanged() end end },
        { type = "checkbox", name = T"Percent threshold",
          disabled = RuleOff,
          getFunc = function() local r = Rule() return r and r.percentOn or false end,
          setFunc = function(v) local r = Rule() if r then r.percentOn = v RuleChanged() end end },
        { type = "slider", name = T"Cheaper by at least, %",
          min = 1, max = 90, step = 1,
          disabled = function() local r = Rule() return RuleOff() or not r.percentOn end,
          getFunc = function() local r = Rule() return r and r.percent or sv.percent end,
          setFunc = function(v) local r = Rule() if r then r.percent = v RuleChanged() end end },
        { type = "checkbox", name = T"Gold threshold",
          tooltip = T"Saving for the whole listing (price difference × stack size).",
          disabled = RuleOff,
          getFunc = function() local r = Rule() return r and r.goldOn or false end,
          setFunc = function(v) local r = Rule() if r then r.goldOn = v RuleChanged() end end },
        { type = "editbox", name = T"Saves at least, gold",
          textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
          disabled = function() local r = Rule() return RuleOff() or not r.goldOn end,
          getFunc = function() local r = Rule() return tostring(r and r.gold or 0) end,
          setFunc = function(v) local r = Rule() if r then r.gold = tonumber(v) or 0 RuleChanged() end end },
        { type = "checkbox", name = T"Target price",
          tooltip = T"Highlight if the price per unit is not higher than this, whatever TTC says.",
          disabled = RuleOff,
          getFunc = function() local r = Rule() return r and r.targetOn or false end,
          setFunc = function(v) local r = Rule() if r then r.targetOn = v RuleChanged() end end },
        { type = "editbox", name = T"Target price per unit, gold",
          textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT,
          disabled = function() local r = Rule() return RuleOff() or not r.targetOn end,
          getFunc = function() local r = Rule() return tostring(r and r.target or 0) end,
          setFunc = function(v) local r = Rule() if r then r.target = tonumber(v) or 0 RuleChanged() end end },
        { type = "button", name = T"Delete rule",
          disabled = NoRule,
          func = function() if ui.item then MD.RemoveRule(ui.item) end end },
        { type = "description", title = T"All rules",
          text = RulesText(), reference = "MANADeals_RuleList" },
    }

    LAM:RegisterOptionControls("MANADeals_Panel", options)

    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(createdPanel)
        if createdPanel == panel then MD.RefreshSettings() end
    end)
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

local function OnAddOnLoaded(_, addonName)
    if addonName ~= MD.name then return end
    EVENT_MANAGER:UnregisterForEvent(MD.name, EVENT_ADD_ON_LOADED)

    -- Server dependent: EU and NA have different markets and TTC prices.
    sv = ZO_SavedVars:NewAccountWide("MANADeals_SV", SV_VERSION, nil, DEFAULTS, GetWorldName())
    sv.itemRules = sv.itemRules or {}
    sv.debugDump = nil

    EVENT_MANAGER:RegisterForEvent(MD.name, EVENT_OPEN_TRADING_HOUSE, TryHook)
    EVENT_MANAGER:RegisterForEvent(MD.name, EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, OnTradingHouseResponse)

    LibCustomMenu:RegisterContextMenu(AddContextMenu, LibCustomMenu.CATEGORY_LATE)
    HookInventories()
    HookTooltips()

    CreateSettings()

    SLASH_COMMANDS["/manadeals"] = function(args)
        sv.enabled = not sv.enabled
        Say(sv.enabled and T"Highlighting on." or T"Highlighting off.")
        MD.RefreshResults()
        MD.RefreshInventories()
    end
end

EVENT_MANAGER:RegisterForEvent(MD.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
