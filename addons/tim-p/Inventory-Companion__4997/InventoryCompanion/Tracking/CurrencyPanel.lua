InventoryCompanion = InventoryCompanion or {}
local this = InventoryCompanion
local choices = this.CurrencyChoices
local CAPACITIES = choices.CAPACITIES
local IsCurrencySettingsRowVisible = choices.IsCurrencySettingsRowVisible
local GetSummaryEntries = choices.GetSummaryEntries
local InitializeCurrencyPanelPreferences = choices.InitializeCurrencyPanelPreferences

local CELL_HEIGHT = 24
local CELL_GAP_X = 8
local CELL_GAP_Y = 4
local GRID_PADDING_X = 10
local GRID_PADDING_Y = 8

local currencyCells = {}
local hasVisibleCurrencies = false
local hasCurrencyResourcesToTrack = false
local hasVisibleCapacities = false
local hasVisibleSummaryGroups = false
local hasVisibleCappedCurrencies = false

local currencyGridColumnLimit
local currencyGridSliderData

local function OnCurrencyMoveStop(control)
    this.PanelLayout.OnMoveStop("Currency")
end

local function OnCurrencyPanelMouseUp(_, button)
    if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end

    ClearMenu()
    local showEmptyCurrencies = this.GetPanelSettings("Currency").showEmptyCurrencies ~= false
    AddCustomMenuItem(
        showEmptyCurrencies and "Hide Empty Entries" or "Show Empty Entries",
        function()
            this.GetPanelSettings("Currency").showEmptyCurrencies = not showEmptyCurrencies
            this.RefreshCurrencyPanel()
            this.UpdateEventRegistry()
        end,
        MENU_ADD_OPTION_LABEL
    )
    ShowMenu()
end

local function FormatResourceValue(amount, cap)
    local formattedAmount = LibTimsUtilities.Text.FormatBigNumber(amount)
    if type(cap) == "number" and cap > 0 then
        local percent = math.floor(amount / cap * 100 + 0.5)
        return string.format("%s (%d%%)", formattedAmount, percent)
    end
    return formattedAmount
end

local function GetCurrencyLocationName(location)
    if location == CURRENCY_LOCATION_CHARACTER then return GetString("SI_CURRENCYLOCATION", CURRENCY_LOCATION_CHARACTER) end
    if location == CURRENCY_LOCATION_BANK then return GetString("SI_CURRENCYLOCATION", CURRENCY_LOCATION_BANK) end
    if location == CURRENCY_LOCATION_ACCOUNT then return GetString("SI_CURRENCYLOCATION", CURRENCY_LOCATION_ACCOUNT) end
    error("Unsupported currency location in compact panel tooltip: " .. tostring(location))
end

local function FormatLocationValue(kind, amount, cap)
    return string.format("|t16:16:%s|t %s", CAPACITIES[kind].texture, FormatResourceValue(amount, cap))
end

local function GetEntryText(entry)
    if entry.kind == "group" then
        local values = {}
        if entry.summaryShow ~= "bag" then
            values[#values + 1] = FormatLocationValue("bank", entry.bankCount)
        end
        if entry.summaryShow ~= "bank" then
            values[#values + 1] = FormatLocationValue("bag", entry.bagCount)
        end
        return table.concat(values, "  ")
    elseif entry.kind == "capacity" then
        return FormatResourceValue(entry.amount, entry.cap)
    end

    local values = {}
    for _, locationEntry in ipairs(entry.currencyLocations) do
        local location = locationEntry.location
        if location == CURRENCY_LOCATION_ACCOUNT then
            values[#values + 1] = FormatResourceValue(locationEntry.amount, locationEntry.cap)
        else
            assert(location == CURRENCY_LOCATION_BANK or location == CURRENCY_LOCATION_CHARACTER,
                "Unsupported currency location in compact panel")
            local kind = location == CURRENCY_LOCATION_BANK and "bank" or "bag"
            values[#values + 1] = FormatLocationValue(kind, locationEntry.amount, locationEntry.cap)
        end
    end
    return table.concat(values, " · ")
end

local function GetFullResourceAmount(amount)
    return FormatIntegerWithDigitGrouping(amount, ",", 3)
end

local function FormatTooltipAmount(amount, cap)
    local amountText = GetFullResourceAmount(amount)
    if type(cap) == "number" and cap > 0 then
        local percent = math.floor(amount / cap * 100 + 0.5)
        amountText = string.format("%s / %s (%d%%)", amountText, GetFullResourceAmount(cap), percent)
    end
    return amountText
end

local function AddCurrencyLocationTooltipLine(locationEntry)
    local amountText = FormatTooltipAmount(locationEntry.amount, locationEntry.cap)
    local locationName = GetCurrencyLocationName(locationEntry.location)
    InformationTooltip:AddLine(string.format("%s: %s", locationName, amountText), "ZoFontGame", 1, 1, 1, 1)
end

local function ShowCellTooltip(cell)
    local entry = cell.resourceEntry
    if not entry then return end

    InitializeTooltip(InformationTooltip, cell, TOP, 0, -5)
    InformationTooltip:AddLine(entry.name, "ZoFontGame", 1, 1, 1, 1)
    if entry.kind == "currency" then
        for _, locationEntry in ipairs(entry.currencyLocations) do
            AddCurrencyLocationTooltipLine(locationEntry)
        end
    elseif entry.kind == "capacity" then
        local amountText = FormatTooltipAmount(entry.amount, entry.cap)
        InformationTooltip:AddLine(string.format("Used: %s", amountText), "ZoFontGame", 1, 1, 1, 1)
    else
        InformationTooltip:AddLine(GetFullResourceAmount(entry.amount), "ZoFontGame", 1, 1, 1, 1)
    end
end

local function HideCellTooltip()
    ClearTooltip(InformationTooltip)
end

local function GetVisibleGridEntries(resourceEntries)
    local currencyEntriesByType = {}
    for _, entry in ipairs(resourceEntries) do
        if entry.kind == "currency" then
            currencyEntriesByType[entry.currencyType] = currencyEntriesByType[entry.currencyType] or {}
            currencyEntriesByType[entry.currencyType][entry.location] = entry
        end
    end

    local gridEntries = {}
    local addedCurrencies = {}
    local snapshot, snapshotRead
    local function HasPositiveBalance(currencyLocations)
        if this.GetPanelSettings("Currency").showEmptyCurrencies ~= false then return true end
        for _, locationEntry in ipairs(currencyLocations) do
            if locationEntry.amount > 0 then return true end
        end
        return false
    end

    for _, entry in ipairs(resourceEntries) do
        if entry.kind == "group" then
            if entry.isVisible then
                if not snapshotRead then
                    snapshot = this.TrackingSnapshot.GetSnapshot()
                    snapshotRead = true
                end
                if snapshot then
                    local group = assert(snapshot.groups[entry.groupKey],
                        "Current snapshot is missing Summary group: " .. entry.groupKey)
                    local amount = entry.summaryShow == "bag" and group.bagCount
                        or entry.summaryShow == "bank" and group.bankCount - group.bagCount
                        or group.bankCount
                    if amount > 0 or this.GetPanelSettings("Currency").showEmptyCurrencies ~= false then
                        entry.amount = amount
                        entry.bagCount = group.bagCount
                        entry.bankCount = group.bankCount - group.bagCount
                        local manualIcon = not entry.rule.iconAutomatic and entry.rule.icon
                        entry.texture = manualIcon or this.TrackingSnapshot.GetGroupIcon(
                            group, entry.groupKey, entry.summaryShow)
                        entry.iconColor = not entry.rule.iconAutomatic and entry.rule.iconColor or nil
                        gridEntries[#gridEntries + 1] = entry
                    end
                end
            end
        elseif entry.kind == "capacity" then
            if entry.isVisible then table.insert(gridEntries, entry) end
        elseif entry.location == CURRENCY_LOCATION_ACCOUNT then
            if IsCurrencySettingsRowVisible(entry.currencyType) then
                local currencyLocations = { entry }
                if HasPositiveBalance(currencyLocations) then
                    table.insert(gridEntries, {
                        kind = "currency",
                        name = entry.name,
                        texture = entry.texture,
                        currencyLocations = currencyLocations,
                    })
                end
            end
        elseif not addedCurrencies[entry.currencyType] then
            addedCurrencies[entry.currencyType] = true
            local currencyLocations = currencyEntriesByType[entry.currencyType]
            local visibleLocations = {}
            if IsCurrencySettingsRowVisible(entry.currencyType) then
                for _, location in ipairs({ CURRENCY_LOCATION_BANK, CURRENCY_LOCATION_CHARACTER }) do
                    local locationEntry = currencyLocations[location]
                    if locationEntry and locationEntry.isVisible then
                        table.insert(visibleLocations, locationEntry)
                    end
                end
                if #visibleLocations > 0 and HasPositiveBalance(visibleLocations) then
                    table.insert(gridEntries, {
                        kind = "currency",
                        name = entry.name,
                        texture = entry.texture,
                        currencyLocations = visibleLocations,
                    })
                end
            end
        end
    end
    return gridEntries
end

local function GetOrCreateCell(index)
    local cell = currencyCells[index]
    if cell then return cell end

    local container = InventoryCompanion_CurrencyFloatContainer
    cell = WINDOW_MANAGER:CreateControl("InventoryCompanion_CurrencyFloatCell" .. index, container, CT_CONTROL)
    cell:SetDimensions(0, CELL_HEIGHT)
    cell:SetMouseEnabled(true)
    cell:SetHandler("OnMouseEnter", ShowCellTooltip)
    cell:SetHandler("OnMouseExit", HideCellTooltip)
    cell:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            this.PanelLayout.OnMoveStart("Currency")
            InventoryCompanion_CurrencyFloat:StartMoving()
        end
    end)

    local icon = WINDOW_MANAGER:CreateControl("InventoryCompanion_CurrencyFloatCell" .. index .. "Icon", cell, CT_TEXTURE)
    icon:SetDimensions(20, 20)
    icon:SetAnchor(TOPLEFT, cell, TOPLEFT, 0, 2)
    icon:SetDrawLayer(DL_CONTROLS)
    icon:SetDrawLevel(2)
    icon:SetMouseEnabled(false)

    local label = WINDOW_MANAGER:CreateControl("InventoryCompanion_CurrencyFloatCell" .. index .. "Label", cell, CT_LABEL)
    label:SetFont("ZoFontGameMedium")
    label:SetColor(1, 1, 1, 1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDimensions(0, 20)
    label:SetAnchor(TOPLEFT, icon, TOPRIGHT, 6, 0)
    label:SetMouseEnabled(false)

    cell.icon = icon
    cell.label = label
    currencyCells[index] = cell
    return cell
end

function this.HasVisibleCurrencyResources()
    return this.GetPanelSettings("Currency").showCurrencyPanel ~= false and hasVisibleCurrencies
end

function this.HasCurrencyResourcesToTrack()
    return this.GetPanelSettings("Currency").showCurrencyPanel ~= false and hasCurrencyResourcesToTrack
end

function this.HasVisibleCapacityResources()
    return this.GetPanelSettings("Currency").showCurrencyPanel ~= false and hasVisibleCapacities
end

function this.HasVisibleCappedCurrencyResources()
    return this.GetPanelSettings("Currency").showCurrencyPanel ~= false and hasVisibleCappedCurrencies
end

function this.HasVisibleSummaryGroups()
    return this.GetPanelSettings("Currency").showCurrencyPanel ~= false and hasVisibleSummaryGroups
end

function this.SetCurrencyPanelEnabled(enabled)
    assert(type(enabled) == "boolean", "Currency panel visibility must be boolean")
    this.GetPanelSettings("Currency").showCurrencyPanel = enabled
    this.RefreshCurrencyPanel()
    this.TrackingSnapshot.UpdateConsumers()
    this.UpdateEventRegistry()
end

function this.GetCurrencyPanelSettingsControls()
    local controls = {
        {
            type = "checkbox",
            name = "Show Summary Panel",
            tooltip = "Show or hide the Summary Panel without changing its entries or notifications.",
            getFunc = function() return this.GetPanelSettings("Currency").showCurrencyPanel ~= false end,
            setFunc = this.SetCurrencyPanelEnabled,
            default = true,
        },
        {
            type = "checkbox",
            name = "Show Empty Entries",
            tooltip = "Keep zero-balance currencies and empty groups in the Summary Panel.",
            getFunc = function() return this.GetPanelSettings("Currency").showEmptyCurrencies ~= false end,
            setFunc = function(value)
                this.GetPanelSettings("Currency").showEmptyCurrencies = value
                this.RefreshCurrencyPanel()
                this.UpdateEventRegistry()
            end,
            default = this.defaultsAccount.PanelSettings.Currency.showEmptyCurrencies,
        },
        {
            type = "slider",
            name = "Grid Columns",
            reference = "InventoryCompanion_CurrencyGridColumnsSlider",
            tooltip = "Choose the number of columns in the Summary Panel. Entries retain their order.",
            min = 1,
            max = this.GetCurrencyGridColumnLimit(),
            step = 1,
            default = 3,
            getFunc = this.GetEffectiveCurrencyGridColumns,
            setFunc = function(value)
                assert(type(value) == "number" and value % 1 == 0
                    and value >= 1 and value <= this.GetCurrencyGridColumnLimit(),
                    "Grid columns must be an integer within the slider range")
                this.GetPanelSettings("Currency").currencyGridColumns = value
                this.RefreshCurrencyPanel()
            end,
        },
    }

    currencyGridSliderData = controls[3]
    return controls
end

function this.InitCurrencyPanel()
    InitializeCurrencyPanelPreferences()
    this.SeedCurrencyNotificationBaselines()
    this.PanelLayout.RegisterPanel("Currency", InventoryCompanion_CurrencyFloat)
    InventoryCompanion_CurrencyFloat:SetHandler("OnMoveStop", OnCurrencyMoveStop)
    InventoryCompanion_CurrencyFloat:SetHandler("OnMouseUp", OnCurrencyPanelMouseUp)

    this.RefreshCurrencyPanel()
    InventoryCompanion_CurrencyFloatContainer:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            this.PanelLayout.OnMoveStart("Currency")
            InventoryCompanion_CurrencyFloat:StartMoving()
        end
    end)
    InventoryCompanion_CurrencyFloatContainer:SetHandler("OnMouseUp", OnCurrencyPanelMouseUp)
end

local function UpdateCurrencyGridColumnLimit(entries)
    local currencies, count = {}, 0
    for _, entry in ipairs(entries) do
        if entry.kind == "capacity" or entry.kind == "group" and entry.isVisible then
            count = count + 1
        elseif entry.kind == "currency" and not currencies[entry.currencyType] then
            currencies[entry.currencyType] = true
            count = count + 1
        end
    end
    local limit = math.max(3, count)
    if limit ~= currencyGridColumnLimit then
        currencyGridColumnLimit = limit
        if currencyGridSliderData then
            currencyGridSliderData.max = limit
            local slider = _G.InventoryCompanion_CurrencyGridColumnsSlider
            if slider then
                slider.slider:SetMinMax(currencyGridSliderData.min, limit)
                slider.maxText:SetText(limit)
                slider:UpdateValue(false)
            end
        end
    end
end

function this.InitializeCurrencyGridColumns()
    UpdateCurrencyGridColumnLimit(GetSummaryEntries())
end
this.Changes.SignUp("SummaryEntries", function() this.InitializeCurrencyGridColumns() end)

function this.GetCurrencyGridColumnLimit()
    assert(currencyGridColumnLimit, "Currency grid discovery must precede settings/rendering")
    return currencyGridColumnLimit
end

function this.GetEffectiveCurrencyGridColumns()
    return math.min(this.GetPanelSettings("Currency").currencyGridColumns, this.GetCurrencyGridColumnLimit())
end

function this.RefreshCurrencyPanel()
    local panel = InventoryCompanion_CurrencyFloat
    local container = InventoryCompanion_CurrencyFloatContainer

    local resourceEntries = GetSummaryEntries()
    UpdateCurrencyGridColumnLimit(resourceEntries)
    hasVisibleCurrencies = false
    hasCurrencyResourcesToTrack = false
    hasVisibleCapacities = false
    hasVisibleSummaryGroups = false
    hasVisibleCappedCurrencies = false
    for _, entry in ipairs(resourceEntries) do
        if entry.kind == "currency"
            and (entry.location == CURRENCY_LOCATION_ACCOUNT or entry.isVisible)
            and IsCurrencySettingsRowVisible(entry.currencyType) then
            hasCurrencyResourcesToTrack = true
            break
        end
    end
    local entries = GetVisibleGridEntries(resourceEntries)
    for _, entry in ipairs(entries) do
        if entry.kind == "currency" then
            hasVisibleCurrencies = true
            for _, locationEntry in ipairs(entry.currencyLocations) do
                if locationEntry.cap ~= nil then
                    hasVisibleCappedCurrencies = true
                end
            end
        elseif entry.kind == "capacity" then
            hasVisibleCapacities = true
        elseif entry.kind == "group" then
            hasVisibleSummaryGroups = true
        end
    end

    local columns = math.max(1, math.min(this.GetEffectiveCurrencyGridColumns(), #entries))
    local columnWidths = {}
    for column = 1, columns do columnWidths[column] = 0 end
    for index, entry in ipairs(entries) do
        local cell = GetOrCreateCell(index)
        cell.label:SetWidth(0)
        cell.label:SetText(GetEntryText(entry))
        local column = (index - 1) % columns + 1
        columnWidths[column] = math.max(columnWidths[column], math.ceil(cell.label:GetTextWidth()) + 26)
    end

    local columnCount = math.min(columns, #entries)
    local rowCount = math.ceil(#entries / columns)
    local gridHeight = rowCount > 0 and (rowCount * CELL_HEIGHT + (rowCount - 1) * CELL_GAP_Y) or 0
    local gridWidth = 0
    for column = 1, columnCount do
        gridWidth = gridWidth + columnWidths[column]
    end
    gridWidth = gridWidth + math.max(0, columnCount - 1) * CELL_GAP_X
    container:SetDimensions(gridWidth, gridHeight)
    panel:SetDimensions(gridWidth + GRID_PADDING_X * 2, gridHeight + GRID_PADDING_Y * 2)

    for index, entry in ipairs(entries) do
        local cell = GetOrCreateCell(index)
        local zeroBasedIndex = index - 1
        local column = zeroBasedIndex % columns
        local row = math.floor(zeroBasedIndex / columns)
        local columnOffset = 0
        for previousColumn = 1, column do
            columnOffset = columnOffset + columnWidths[previousColumn] + CELL_GAP_X
        end
        cell:ClearAnchors()
        cell:SetDimensions(columnWidths[column + 1], CELL_HEIGHT)
        cell:SetAnchor(TOPLEFT, container, TOPLEFT, columnOffset, row * (CELL_HEIGHT + CELL_GAP_Y))
        if entry.kind == "capacity" then
            cell.icon:SetTexture(entry.texture or "")
            cell.icon:SetTextureCoords(0, 1, 0, 1)
        else
            LibTimsUtilities.IconPicker.SetSummaryTexture(cell.icon, entry.texture or "")
        end
        if entry.iconColor then cell.icon:SetColor(unpack(entry.iconColor))
        else cell.icon:SetColor(1, 1, 1, 1) end
        cell.label:SetDimensions(columnWidths[column + 1] - 26, 20)
        cell.label:SetText(GetEntryText(entry))
        cell.resourceEntry = entry
        cell:SetHidden(false)
    end
    for index = #entries + 1, #currencyCells do
        currencyCells[index]:SetHidden(true)
    end

    panel:SetHidden(#entries == 0)
    this.PanelLayout.UpdateVisibility()
end
this.Changes.SignUp("ProfileSettings", function() this.RefreshCurrencyPanel() end)
this.Changes.SignUp("Summary", function() this.RefreshCurrencyPanel() end)
