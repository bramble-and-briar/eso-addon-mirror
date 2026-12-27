AriesFurnitureCatalog = AriesFurnitureCatalog or {}
AriesFurnitureCatalog.Menu = {}
local Menu = AriesFurnitureCatalog.Menu

local SOURCE_TYPES = {
    { id = "antiquity", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__ANTIQUITY) },
    { id = "traders", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__TRADERS) },
    { id = "craft", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__CRAFT) },
    { id = "drop", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__DROP) },
    { id = "drop_bundles", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__DROP_BUNDLES) },
    { id = "trade_bars_tomes_crates", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__TRADE_BARS_TOMES_CRATES) },
    { id = "crowns", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__CROWNS) },
    { id = "houses", name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__HOUSES) },
}

local function GetSourceName(sourceId)
    for _, s in ipairs(SOURCE_TYPES) do
        if s.id == sourceId then
            return s.name
        end
    end
    return sourceId
end

local function CreateOrderListControl(parent)
    parent.elems = parent.elems or {}
    local orderedItems = AriesFurnitureCatalog.savedVariables.OrderedItems
    local parentWidth = parent:GetWidth()

    for idx, sourceId in ipairs(orderedItems) do
        if parent.elems[idx] == nil then
            parent.elems[idx] = {}

            -- Number label
            local numLabel = WINDOW_MANAGER:CreateControl(
                "AFC_OrderList_NumLabel_" .. idx,
                parent,
                CT_LABEL
            )
            numLabel:SetFont("ZoFontGame")
            numLabel:SetDimensions(30, 30)
            numLabel:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, (idx - 1) * 35)
            numLabel:SetText(tostring(idx) .. ".")
            parent.elems[idx].numLabel = numLabel

            -- Name label
            local nameLabel = WINDOW_MANAGER:CreateControl(
                "AFC_OrderList_NameLabel_" .. idx,
                parent,
                CT_LABEL
            )
            nameLabel:SetFont("ZoFontGame")
            nameLabel:SetDimensions(250, 30)
            nameLabel:SetAnchor(LEFT, numLabel, RIGHT, 10, 0)
            nameLabel:SetText(GetSourceName(sourceId))
            parent.elems[idx].nameLabel = nameLabel

            -- Move Up button
            local btnUp = WINDOW_MANAGER:CreateControlFromVirtual(
                "AFC_OrderList_BtnUp_" .. idx,
                parent,
                "ZO_DefaultButton"
            )
btnUp:SetDimensions(30, 30)
            btnUp:SetAnchor(LEFT, nameLabel, RIGHT, 10, 0)
            btnUp:SetText("↑")
            btnUp:SetHandler("OnClicked", function()
                if idx > 1 then
                    local items = AriesFurnitureCatalog.savedVariables.OrderedItems
                    items[idx], items[idx - 1] = items[idx - 1], items[idx]
                    AriesFurnitureCatalog.savedVariables.OrderedItems = items
                    Menu.RefreshOrderList(parent)
                end
            end)
            parent.elems[idx].btnUp = btnUp

            -- Move Down button
            local btnDown = WINDOW_MANAGER:CreateControlFromVirtual(
                "AFC_OrderList_BtnDown_" .. idx,
                parent,
                "ZO_DefaultButton"
            )
            btnDown:SetDimensions(30, 30)
            btnDown:SetAnchor(LEFT, btnUp, RIGHT, 5, 0)
            btnDown:SetText("↓")
            btnDown:SetHandler("OnClicked", function()
                if idx < #orderedItems then
                    local items = AriesFurnitureCatalog.savedVariables.OrderedItems
                    items[idx], items[idx + 1] = items[idx + 1], items[idx]
                    AriesFurnitureCatalog.savedVariables.OrderedItems = items
                    Menu.RefreshOrderList(parent)
                end
            end)
            parent.elems[idx].btnDown = btnDown
        else
            parent.elems[idx].numLabel:SetHidden(false)
            parent.elems[idx].nameLabel:SetHidden(false)
            parent.elems[idx].btnUp:SetHidden(false)
            parent.elems[idx].btnDown:SetHidden(false)

            parent.elems[idx].numLabel:SetText(tostring(idx) .. ".")
            parent.elems[idx].nameLabel:SetText(GetSourceName(sourceId))
            parent.elems[idx].numLabel:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, (idx - 1) * 35)

            parent.elems[idx].btnUp:SetHandler("OnClicked", function()
                if idx > 1 then
                    local items = AriesFurnitureCatalog.savedVariables.OrderedItems
                    items[idx], items[idx - 1] = items[idx - 1], items[idx]
                    AriesFurnitureCatalog.savedVariables.OrderedItems = items
                    Menu.RefreshOrderList(parent)
                end
            end)

            parent.elems[idx].btnDown:SetHandler("OnClicked", function()
                if idx < #orderedItems then
                    local items = AriesFurnitureCatalog.savedVariables.OrderedItems
                    items[idx], items[idx + 1] = items[idx + 1], items[idx]
                    AriesFurnitureCatalog.savedVariables.OrderedItems = items
                    Menu.RefreshOrderList(parent)
                end
            end)
        end
    end

    -- Hide extra elements
    for idx = #orderedItems + 1, #parent.elems do
        parent.elems[idx].numLabel:SetHidden(true)
        parent.elems[idx].nameLabel:SetHidden(true)
        parent.elems[idx].btnUp:SetHidden(true)
        parent.elems[idx].btnDown:SetHidden(true)
    end
end

function Menu.RefreshOrderList(parent)
    CreateOrderListControl(parent)
end

local function AddLeadListOption(rules)
    if AriesFurnitureCatalog.Data.IsLeadListAvailable() then
        -- Place the option after the two source limit sliders.
        table.insert(rules, 3, {
            type = "checkbox",
            name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_LEAD_LOCATIONS),
            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_LEAD_LOCATIONS_TOOLTIP),
            default = AriesFurnitureCatalog.defaults.DisplayLeadLocations,
            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayLeadLocations end,
            setFunc = function(value)
                AriesFurnitureCatalog.savedVariables.DisplayLeadLocations = value
                AriesFurnitureCatalog.GUI.UpdateRightPanelVisibility()
                AriesFurnitureCatalog.GUI.HousingInfo.Refresh()
            end,
        })
    end
    return rules
end

local function GetOwnedHouseChoices()
    local houses = {}
    for i = 1, GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) do
        local id = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
        if IsCollectibleUnlocked(id) then
            local name = zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(id))
            if name ~= "" then
                houses[#houses + 1] = { id = id, name = name }
            end
        end
    end
    table.sort(houses, function(a, b) return a.name < b.name end)
    return houses
end

local function RefreshInventoryViews()
    local addon = AriesFurnitureCatalog
    if not AriesFurnitureCatalogGuiMainWindow:IsHidden() and addon.Data.IsDataReady() then
        addon.GUI.RefreshMainWindow()
        addon.GUI.UpdateRightPanelVisibility()
    end
    addon.GUI.HousingInfo.Refresh()
end

local function SetExcludedHouses(ids)
    AriesFurnitureCatalog.savedVariables.ExcludedHouseIds = ids
    AriesFurnitureCatalog.Inventory.RefreshHouseExclusions()
    RefreshInventoryViews()
end

local function SetInventorySource(source)
    local gui = AriesFurnitureCatalog.GUI
    AriesFurnitureCatalog.Inventory.SetSource(source)
    gui.List.UpdateInventoryLayout()
    gui.BasicFilters.UpdateAvailability()
    gui.AdvancedFilters.UpdateInventoryLayout()
    gui.AdvancedFilters.LayoutGroups()
    RefreshInventoryViews()
end

local function CreateHousePicker(control)
    local wm = WINDOW_MANAGER
    local eventName = AriesFurnitureCatalog.Name .. "HousePicker"
    local title = wm:CreateControl(nil, control, CT_LABEL)
    title:SetFont("ZoFontGame")
    title:SetAnchor(LEFT, control, LEFT)
    title:SetText(GetString(SI_NAME__AFC__MENU__EXCLUDED_HOUSES))

    local button = wm:CreateControlFromVirtual("AFC_HousePickerButton", control, "ZO_DefaultButton")
    button:SetDimensions(control:GetWidth() * 0.48, 30)
    button:SetAnchor(RIGHT, control, RIGHT)
    button:SetHandler("OnMouseEnter", function()
        AriesFurnitureCatalog.GUI.Tooltip.ShowUITooltip(button, GetString(SI_NAME__AFC__MENU__EXCLUDED_HOUSES_TOOLTIP))
    end)
    button:SetHandler("OnMouseExit", AriesFurnitureCatalog.GUI.Tooltip.HideUITooltip)

    local popup = wm:CreateTopLevelWindow("AFC_HousePickerPopup")
    popup:SetHidden(true)
    popup:SetDrawTier(DT_HIGH)
    popup:SetClampedToScreen(true)
    popup:SetMouseEnabled(true)
    local backdrop = wm:CreateControlFromVirtual("AFC_HousePickerPopupBackdrop", popup, "ZO_DefaultBackdrop")
    backdrop:SetAnchorFill(popup)
    local scroll = wm:CreateControlFromVirtual("AFC_HousePickerScroll", popup, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, popup, TOPLEFT, 10, 10)
    scroll:SetAnchor(BOTTOMRIGHT, popup, BOTTOMRIGHT, -10, -10)
    local child = scroll:GetNamedChild("ScrollChild")
    local rows = {}
    local rowHeight = 30

    local function Close()
        popup:SetHidden(true)
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_GLOBAL_MOUSE_DOWN)
    end

    local function OnMouseDown()
        local target = wm:GetMouseOverControl()
        while target do
            if target == popup or target == button then return end
            target = target:GetParent()
        end
        Close()
    end

    local function Refresh()
        local selected = {}
        local ids = AriesFurnitureCatalog.savedVariables.ExcludedHouseIds
        for _, id in ipairs(ids) do selected[id] = true end
        button:SetText(#ids == 0 and GetString(SI_NAME__AFC__MENU__NO_EXCLUDED_HOUSES)
            or zo_strformat(GetString(SI_NAME__AFC__MENU__EXCLUDED_HOUSE_COUNT), #ids))
        local enabled = AriesFurnitureCatalog.Inventory.IsEnabled()
        button:SetEnabled(enabled)
        if not enabled then Close() end
        for _, row in ipairs(rows) do
            ZO_CheckButton_SetCheckState(row.check, selected[row.houseId] == true)
        end
    end

    local function ToggleHouse(row)
        local ids, found = {}, false
        for _, id in ipairs(AriesFurnitureCatalog.savedVariables.ExcludedHouseIds) do
            if id == row.houseId then found = true else ids[#ids + 1] = id end
        end
        if not found then ids[#ids + 1] = row.houseId end
        SetExcludedHouses(ids)
        Refresh()
    end

    local function CreateRow(index)
        local row = wm:CreateControl("AFC_HousePickerRow" .. index, child, CT_BUTTON)
        row:SetAnchor(TOPLEFT, child, TOPLEFT, 0, (index - 1) * rowHeight)
        row:SetDimensions(control:GetWidth() - 44, rowHeight)
        row:SetMouseEnabled(true)
        row:SetHandler("OnClicked", ToggleHouse)
        row.check = wm:CreateControlFromVirtual("$(parent)Check", row, "ZO_CheckButton")
        row.check:SetAnchor(LEFT, row, LEFT)
        row.check:SetMouseEnabled(false)
        local label = wm:CreateControl(nil, row, CT_LABEL)
        label:SetFont("ZoFontGame")
        label:SetAnchor(LEFT, row, LEFT, 32, 0)
        label:SetAnchor(RIGHT, row, RIGHT)
        label:SetMouseEnabled(false)
        row.label = label
        return row
    end

    button:SetHandler("OnClicked", function()
        if not popup:IsHidden() then return Close() end
        local houses = GetOwnedHouseChoices()
        if #houses == 0 then return end
        AriesFurnitureCatalog.GUI.Tooltip.HideUITooltip()
        local height = math.min(#houses, 10) * rowHeight + 20
        popup:SetDimensions(control:GetWidth(), height)
        popup:ClearAnchors()
        if button:GetBottom() + height > GuiRoot:GetHeight() then
            popup:SetAnchor(BOTTOMRIGHT, button, TOPRIGHT)
        else
            popup:SetAnchor(TOPRIGHT, button, BOTTOMRIGHT)
        end
        for i, house in ipairs(houses) do
            local row = rows[i] or CreateRow(i)
            rows[i] = row
            row.houseId = house.id
            row.label:SetText(house.name)
            row:SetHidden(false)
        end
        for i = #houses + 1, #rows do rows[i]:SetHidden(true) end
        Refresh()
        popup:SetHidden(false)
        popup:BringWindowToTop()
        ZO_Scroll_ResetToTop(scroll)
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_GLOBAL_MOUSE_DOWN, OnMouseDown)
    end)
    control:SetHandler("OnEffectivelyHidden", Close)
    control.RefreshHouses = Refresh
    Refresh()
end

local function GroupDescription(stringId)
    return { type = "description", text = GetString(stringId) }
end

function Menu.Init()
    local inventory = AriesFurnitureCatalog.Inventory
    local sourceNames, sourceValues, defaultSource = inventory.GetChoices()
    local menuOptions = {
        type         = "panel",
        name         = "Aries Furniture Catalog",
        displayName  = "|cFF4500Aries Furniture Catalog|r",
        author       = AriesFurnitureCatalog.author,
        version      = AriesFurnitureCatalog.version,
        registerForRefresh  = true,
        registerForDefaults = true,
    }
    local dataTable = {
        {
            type = "description",
            text = GetString(SI_NAME__AFC__MENU__DESCRIPTION),
        },
        {
            type = "header",
            name = GetString(SI_NAME__AFC__MENU__MAIN_SETTINGS),
            reference = "mainsettings"
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AFC__MENU__APPEARANCE__DESC),
        {
            type = "submenu",
            name = GetString(SI_NAME__AFC__MENU__APPEARANCE),
            controls = {
                {
                    type = "checkbox",
                    name = GetString(SI_NAME__AFC__MENU__SHOW_LIST_ITEM_TOOLTIP),
                    tooltip = GetString(SI_NAME__AFC__MENU__SHOW_LIST_ITEM_TOOLTIP__DESC),
                    default = AriesFurnitureCatalog.defaults.ShowListItemTooltip,
                    getFunc = function() return AriesFurnitureCatalog.savedVariables.ShowListItemTooltip ~= false end,
                    setFunc = function(value) AriesFurnitureCatalog.savedVariables.ShowListItemTooltip = value end,
                },
            },
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AFC__MENU__SOURCES_DISPLAY__DESC),
        {
            type      = "submenu",
            name      = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY),
            controls  = {
                GroupDescription(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__DESC),
                {
                    type      = "submenu",
                    name      = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES),
                    controls  = AddLeadListOption({

                        -- SLIDERS

                        {
                            type    = "slider",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_SHOWN_SOURCES),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_SHOWN_SOURCES),
                            min = 2,
                            max = 10,
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourcesCount end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourcesCount end,
                            setFunc = function(newValue) AriesFurnitureCatalog.savedVariables.DisplayedSourcesCount = newValue end,
                        },
                        {
                            type    = "slider",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_HOUSES_SOURCES),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_HOUSES_SOURCES),
                            min = 1,
                            max = 50,
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedHousesSourcesMaxCount end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedHousesSourcesMaxCount end,
                            setFunc = function(newValue) AriesFurnitureCatalog.savedVariables.DisplayedHousesSourcesMaxCount = newValue end,
                        },

                        -- CHECKBOXES

                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ACHIEVEMENT_STATUS),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ACHIEVEMENT_STATUS),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayAchievementStatus end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayAchievementStatus end,
                            setFunc = function(newValue)
                                AriesFurnitureCatalog.savedVariables.DisplayAchievementStatus = newValue
                                if AriesFurnitureCatalog.GUI.RefreshMainWindow then
                                    AriesFurnitureCatalog.GUI.RefreshMainWindow()
                                    AriesFurnitureCatalog.GUI.UpdateRightPanelVisibility()
                                end
                            end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_STATUS),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_STATUS),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayRecipeStatus end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayRecipeStatus end,
                            setFunc = function(newValue)
                                AriesFurnitureCatalog.savedVariables.DisplayRecipeStatus = newValue
                                if AriesFurnitureCatalog.GUI.RefreshMainWindow then
                                    AriesFurnitureCatalog.GUI.RefreshMainWindow()
                                    AriesFurnitureCatalog.GUI.UpdateRightPanelVisibility()
                                end
                                AriesFurnitureCatalog.GUI.HousingInfo.Refresh()
                            end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_CHARACTERS),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_CHARACTERS_TOOLTIP),
                            default = AriesFurnitureCatalog.defaults.DisplayRecipeCharacters,
                            disabled = function() return not AriesFurnitureCatalog.savedVariables.DisplayRecipeStatus end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayRecipeCharacters end,
                            setFunc = function(newValue)
                                AriesFurnitureCatalog.savedVariables.DisplayRecipeCharacters = newValue
                                AriesFurnitureCatalog.GUI.UpdateRightPanelVisibility()
                                AriesFurnitureCatalog.GUI.HousingInfo.Refresh()
                            end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_TRADER),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_TRADER),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayOnlyFirstTrader end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayOnlyFirstTrader end,
                            setFunc = function(newValue) AriesFurnitureCatalog.savedVariables.DisplayOnlyFirstTrader = newValue end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_DROP_SRC),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_DROP_SRC),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayOnlyFirstDropSrc end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayOnlyFirstDropSrc end,
                            setFunc = function(newValue) AriesFurnitureCatalog.savedVariables.DisplayOnlyFirstDropSrc = newValue end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ONE_TIME_DROPS),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ONE_TIME_DROPS_TOOLTIP),
                            default = AriesFurnitureCatalog.defaults.ShowOneTimeDrops,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.ShowOneTimeDrops ~= false end,
                            setFunc = function(newValue)
                                AriesFurnitureCatalog.savedVariables.ShowOneTimeDrops = newValue
                                AriesFurnitureCatalog.GUI.SourceFilters.RefreshDropOptions()
                            end,
                        },
                        {
                            type    = "checkbox",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ONLY_LABELS_IN_SRC),
                            tooltip = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__SHOW_ONLY_LABELS_IN_SRC),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayShortSrcInfo end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayShortSrcInfo end,
                            setFunc = function(newValue) AriesFurnitureCatalog.savedVariables.DisplayShortSrcInfo = newValue end,
                        },
                    })
                },
                GroupDescription(SI_NAME__AFC__MENU__SOURCES_DISPLAY_COLORS__DESC),
                {
                    type      = "submenu",
                    name      = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_COLORS),
                    controls  = {
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceRequirementColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementColor:ToHex() .. "[" .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_ACHIEVEMENT) .. ": " .. GetAchievementLink(2026) .. " ]|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_DONE_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceRequirementDoneColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementDoneColor:UnpackRGBA() end,
                            setFunc = function(...)
                                AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementDoneColor = ZO_ColorDef:New(...)
                                AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_DONE_COLOR_EXAMPLE:UpdateValue()
                                if AriesFurnitureCatalog.GUI.RefreshMainWindow then
                                    AriesFurnitureCatalog.GUI.RefreshMainWindow()
                                    AriesFurnitureCatalog.GUI.UpdateRightPanelVisibility()
                                end
                            end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceRequirementDoneColor:ToHex() .. "[" .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_ACHIEVEMENT) .. ": " .. GetAchievementLink(2026) .. "] " .. GetString(SI_NAME__AFC__SOURCES_TEXT__REQUIREMENT_DONE) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_DONE_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__TRADERS_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceTradersColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceTradersColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceTradersColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TRADERS_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceTradersColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__TRADERS) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TRADERS_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__ANTIQUITY_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceAntiquityColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceAntiquityColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceAntiquityColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__ANTIQUITY_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceAntiquityColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__ANTIQUITY) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__ANTIQUITY_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__CRAFT_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceCraftColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRAFT_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__CRAFT) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRAFT_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__CRAFT_UNKNOWN_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceCraftUnknownColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftUnknownColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftUnknownColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRAFT_UNKNOWN_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceCraftUnknownColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__CRAFT_UNKNOWN) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRAFT_UNKNOWN_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__DROP_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceDropColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceDropColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceDropColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__DROP_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceDropColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__DROP) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__DROP_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__TRADE_BARS_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceTradeBarsColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceTradeBarsColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceTradeBarsColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TRADE_BARS_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceTradeBarsColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__BAZAR) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TRADE_BARS_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__TOMES_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceTomesColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceTomesColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceTomesColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TOMES_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceTomesColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__BUNDLES) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__TOMES_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__CRATES_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceCratesColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceCratesColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceCratesColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRATES_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceCratesColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__CRATES) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CRATES_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__CROWNS_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceCrownsColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceCrownsColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceCrownsColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CROWNS_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceCrownsColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__CROWN_STORE) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__CROWNS_COLOR_EXAMPLE"
                        },
                        {
                            type    = "colorpicker",
                            width   = "half",
                            name    = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_RULES__HOUSES_COLOR),
                            default = function() return AriesFurnitureCatalog.defaults.DisplayedSourceHousesColor end,
                            getFunc = function() return AriesFurnitureCatalog.savedVariables.DisplayedSourceHousesColor:UnpackRGBA() end,
                            setFunc = function(...) AriesFurnitureCatalog.savedVariables.DisplayedSourceHousesColor = ZO_ColorDef:New(...); AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__HOUSES_COLOR_EXAMPLE:UpdateValue(); end,
                        },
                        {
                            type      = "description",
                            width     = "half",
                            text      = function() return "|c" .. AriesFurnitureCatalog.savedVariables.DisplayedSourceHousesColor:ToHex() .. GetString(SI_NAME__AFC__SOURCES_TEXT__HOUSES) .. "|r" end,
                            reference = "AriesFurnitureCatalog__MENU__SOURCES_DISPLAY_RULES__HOUSES_COLOR_EXAMPLE"
                        },
                    }
                },
                GroupDescription(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__DESC),
                {
                    type      = "submenu",
                    name      = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER),
                    controls  = {
                        {
                            type = "button",
                            name = GetString(SI_NAME__AFC__MENU__SOURCES_DISPLAY_ORDER__RESET),
                            func = function()
                                AriesFurnitureCatalog.savedVariables.OrderedItems = ZO_DeepTableCopy(AriesFurnitureCatalog.defaults.OrderedItems)
                                AriesFurnitureCatalog.savedVariables.OrderedItems = AriesFurnitureCatalog.savedVariables.OrderedItems
                            end,
                            width = "half",
                        },
                        {
                            type = "custom",
                            reference = "AFC_OrderList",
                            minHeight = 26,
                            maxHeight = 1000,
                            createFunc = function(customControl) CreateOrderListControl(customControl) end,
                            refreshFunc = function(customControl) Menu.RefreshOrderList(customControl) end,
                        },
                    }
                },
            }
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AFC__MENU__INVENTORY_SOURCE__DESC),
        {
            type = "dropdown",
            name = GetString(SI_NAME__AFC__MENU__INVENTORY_SOURCE),
            tooltip = GetString(SI_NAME__AFC__MENU__INVENTORY_SOURCE_TOOLTIP),
            choices = sourceNames,
            choicesValues = sourceValues,
            default = defaultSource,
            getFunc = inventory.GetSource,
            setFunc = SetInventorySource,
        },
        {
            type = "submenu",
            name = GetString(SI_NAME__AFC__MENU__INVENTORY),
            disabled = function() return not inventory.IsEnabled() end,
            controls = {
                {
                    type = "custom",
                    reference = "AFC_ExcludedHouses",
                    minHeight = 32,
                    createFunc = CreateHousePicker,
                    refreshFunc = function(control) control.RefreshHouses() end,
                    resetFunc = function(control)
                        SetExcludedHouses({})
                        control.RefreshHouses()
                    end,
                },
            },
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AFC__MENU__HOUSING_EDITOR__DESC),
        {
            type = "submenu",
            name = GetString(SI_NAME__AFC__MENU__HOUSING_EDITOR),
            controls = {
                {
                    type = "checkbox",
                    name = GetString(SI_NAME__AFC__MENU__SHOW_HOUSING_INFO),
                    tooltip = GetString(SI_NAME__AFC__MENU__SHOW_HOUSING_INFO),
                    default = AriesFurnitureCatalog.defaults.ShowHousingInfo,
                    getFunc = function() return AriesFurnitureCatalog.savedVariables.ShowHousingInfo end,
                    setFunc = function(value)
                        AriesFurnitureCatalog.savedVariables.ShowHousingInfo = value
                        AriesFurnitureCatalog.GUI.HousingInfo.Refresh()
                    end,
                },
            },
        },
    }

    LAM = LibAddonMenu2
    local panel = LAM:RegisterAddonPanel(AriesFurnitureCatalog.Name .. "Options", menuOptions)
    LAM:RegisterOptionControls(AriesFurnitureCatalog.Name .. "Options", dataTable)

    Menu.panel = panel
end
