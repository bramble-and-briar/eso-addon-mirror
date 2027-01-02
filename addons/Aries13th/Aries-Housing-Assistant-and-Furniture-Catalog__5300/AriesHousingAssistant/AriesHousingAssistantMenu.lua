local AHA = AriesHousingAssistant
local GUI, Data = AHA.GUI, AHA.Data
local Menu = {}
AHA.Menu = Menu

local SOURCE_TYPES = {
    { id = "antiquity", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__ANTIQUITY) },
    { id = "traders", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__TRADERS) },
    { id = "craft", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__CRAFT) },
    { id = "drop", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__DROP) },
    { id = "drop_bundles", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__DROP_BUNDLES) },
    {
        id = "trade_bars_tomes_crates",
        name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__TRADE_BARS_TOMES_CRATES),
    },
    { id = "crowns", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__CROWNS) },
    { id = "houses", name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__HOUSES) },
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
    local orderedItems = AHA.settings.sources.OrderedItems
    local parentWidth = parent:GetWidth()

    for idx, sourceId in ipairs(orderedItems) do
        if parent.elems[idx] == nil then
            parent.elems[idx] = {}

            -- Number label
            local numLabel = WINDOW_MANAGER:CreateControl("AHA_OrderList_NumLabel_" .. idx, parent, CT_LABEL)
            numLabel:SetFont("ZoFontGame")
            numLabel:SetDimensions(30, 30)
            numLabel:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, (idx - 1) * 35)
            numLabel:SetText(tostring(idx) .. ".")
            parent.elems[idx].numLabel = numLabel

            -- Name label
            local nameLabel = WINDOW_MANAGER:CreateControl("AHA_OrderList_NameLabel_" .. idx, parent, CT_LABEL)
            nameLabel:SetFont("ZoFontGame")
            nameLabel:SetDimensions(250, 30)
            nameLabel:SetAnchor(LEFT, numLabel, RIGHT, 10, 0)
            nameLabel:SetText(GetSourceName(sourceId))
            parent.elems[idx].nameLabel = nameLabel

            -- Move Up button
            local btnUp =
                WINDOW_MANAGER:CreateControlFromVirtual("AHA_OrderList_BtnUp_" .. idx, parent, "ZO_DefaultButton")
            btnUp:SetDimensions(30, 30)
            btnUp:SetAnchor(LEFT, nameLabel, RIGHT, 10, 0)
            btnUp:SetText("↑")
            btnUp:SetHandler("OnClicked", function()
                if idx > 1 then
                    local items = AHA.settings.sources.OrderedItems
                    items[idx], items[idx - 1] = items[idx - 1], items[idx]
                    Menu.RefreshOrderList(parent)
                end
            end)
            parent.elems[idx].btnUp = btnUp

            -- Move Down button
            local btnDown =
                WINDOW_MANAGER:CreateControlFromVirtual("AHA_OrderList_BtnDown_" .. idx, parent, "ZO_DefaultButton")
            btnDown:SetDimensions(30, 30)
            btnDown:SetAnchor(LEFT, btnUp, RIGHT, 5, 0)
            btnDown:SetText("↓")
            btnDown:SetHandler("OnClicked", function()
                if idx < #orderedItems then
                    local items = AHA.settings.sources.OrderedItems
                    items[idx], items[idx + 1] = items[idx + 1], items[idx]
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
                    local items = AHA.settings.sources.OrderedItems
                    items[idx], items[idx - 1] = items[idx - 1], items[idx]
                    Menu.RefreshOrderList(parent)
                end
            end)

            parent.elems[idx].btnDown:SetHandler("OnClicked", function()
                if idx < #orderedItems then
                    local items = AHA.settings.sources.OrderedItems
                    items[idx], items[idx + 1] = items[idx + 1], items[idx]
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
    if Data.IsLeadListAvailable() then
        -- Place the option after the two source limit sliders.
        table.insert(rules, 3, {
            type = "checkbox",
            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_LEAD_LOCATIONS),
            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_LEAD_LOCATIONS_TOOLTIP),
            default = AHA.defaults.settings.sources.DisplayLeadLocations,
            getFunc = function() return AHA.settings.sources.DisplayLeadLocations end,
            setFunc = function(value)
                AHA.settings.sources.DisplayLeadLocations = value
                GUI.ItemCard.Refresh()
                GUI.HousingInfo.Refresh()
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
    if not AriesHousingAssistantGuiMainWindow:IsHidden() and Data.IsDataReady() then
        GUI.RefreshMainWindow()
        GUI.ItemCard.Refresh()
    end
    GUI.HousingInfo.Refresh()
end

local function SetExcludedHouses(ids)
    AHA.serverSettings.excludedHouses = ids
    AHA.Inventory.RefreshHouseExclusions()
    RefreshInventoryViews()
end

local function SetInventorySource(source)
    AHA.Inventory.SetSource(source)
    GUI.List.UpdateInventoryLayout()
    GUI.BasicFilters.UpdateAvailability()
    GUI.AdvancedFilters.UpdateInventoryLayout()
    GUI.AdvancedFilters.LayoutGroups()
    RefreshInventoryViews()
end

local function CreateHousePicker(control)
    local wm = WINDOW_MANAGER
    local eventName = AHA.Name .. "HousePicker"
    local title = wm:CreateControl(nil, control, CT_LABEL)
    title:SetFont("ZoFontGame")
    title:SetAnchor(LEFT, control, LEFT)
    title:SetText(GetString(SI_NAME__AHA__MENU__EXCLUDED_HOUSES))

    local button = wm:CreateControlFromVirtual("AHA_HousePickerButton", control, "ZO_DefaultButton")
    button:SetDimensions(control:GetWidth() * 0.48, 30)
    button:SetAnchor(RIGHT, control, RIGHT)
    button:SetHandler("OnMouseEnter", function()
        GUI.Tooltip.ShowUITooltip(button, GetString(SI_NAME__AHA__MENU__EXCLUDED_HOUSES_TOOLTIP))
    end)
    button:SetHandler("OnMouseExit", GUI.Tooltip.HideUITooltip)

    local popup = wm:CreateTopLevelWindow("AHA_HousePickerPopup")
    popup:SetHidden(true)
    popup:SetDrawTier(DT_HIGH)
    popup:SetClampedToScreen(true)
    popup:SetMouseEnabled(true)
    local backdrop = wm:CreateControlFromVirtual("AHA_HousePickerPopupBackdrop", popup, "ZO_DefaultBackdrop")
    backdrop:SetAnchorFill(popup)
    local scroll = wm:CreateControlFromVirtual("AHA_HousePickerScroll", popup, "ZO_ScrollContainer")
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
        local ids = AHA.serverSettings.excludedHouses
        for _, id in ipairs(ids) do
            selected[id] = true
        end
        button:SetText(
            #ids == 0 and GetString(SI_NAME__AHA__MENU__NO_EXCLUDED_HOUSES)
                or zo_strformat(GetString(SI_NAME__AHA__MENU__EXCLUDED_HOUSE_COUNT), #ids)
        )
        local enabled = AHA.Inventory.IsEnabled()
        button:SetEnabled(enabled)
        if not enabled then Close() end
        for _, row in ipairs(rows) do
            ZO_CheckButton_SetCheckState(row.check, selected[row.houseId] == true)
        end
    end

    local function ToggleHouse(row)
        local ids, found = {}, false
        for _, id in ipairs(AHA.serverSettings.excludedHouses) do
            if id == row.houseId then
                found = true
            else
                ids[#ids + 1] = id
            end
        end
        if not found then ids[#ids + 1] = row.houseId end
        SetExcludedHouses(ids)
        Refresh()
    end

    local function CreateRow(index)
        local row = wm:CreateControl("AHA_HousePickerRow" .. index, child, CT_BUTTON)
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
        GUI.Tooltip.HideUITooltip()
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
        for i = #houses + 1, #rows do
            rows[i]:SetHidden(true)
        end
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

local function CreateSourceColorControls()
    local controls = {}
    local function AddColor(key, labelId, example, reference, onChanged)
        controls[#controls + 1] = {
            type = "colorpicker",
            width = "half",
            name = GetString(labelId),
            default = function() return AHA.defaults.settings.sources[key] end,
            getFunc = function() return AHA.settings.sources[key]:UnpackRGBA() end,
            setFunc = function(...)
                AHA.settings.sources[key] = ZO_ColorDef:New(...)
                _G[reference]:UpdateValue()
                if onChanged then onChanged() end
            end,
        }
        controls[#controls + 1] = {
            type = "description",
            width = "half",
            text = function()
                local text = type(example) == "function" and example() or GetString(example)
                return "|c" .. AHA.settings.sources[key]:ToHex() .. text .. "|r"
            end,
            reference = reference,
        }
    end

    AddColor(
        "DisplayedSourceRequirementColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_COLOR,
        function()
            return "["
                .. GetString(SI_NAME__AHA__SOURCES_TEXT__REQUIREMENT_ACHIEVEMENT)
                .. ": "
                .. GetAchievementLink(2026)
                .. " ]"
        end,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceRequirementDoneColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_DONE_COLOR,
        function()
            return "["
                .. GetString(SI_NAME__AHA__SOURCES_TEXT__REQUIREMENT_ACHIEVEMENT)
                .. ": "
                .. GetAchievementLink(2026)
                .. "] "
                .. GetString(SI_NAME__AHA__SOURCES_TEXT__REQUIREMENT_DONE)
        end,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__REQUIREMENT_DONE_COLOR_EXAMPLE",
        function()
            if GUI.RefreshMainWindow then
                GUI.RefreshMainWindow()
                GUI.ItemCard.Refresh()
            end
        end
    )
    AddColor(
        "DisplayedSourceTradersColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__TRADERS_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__TRADERS,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__TRADERS_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceAntiquityColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__ANTIQUITY_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__ANTIQUITY,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__ANTIQUITY_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceCraftColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__CRAFT_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__CRAFT,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__CRAFT_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceCraftUnknownColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__CRAFT_UNKNOWN_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__CRAFT_UNKNOWN,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__CRAFT_UNKNOWN_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceDropColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__DROP_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__DROP,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__DROP_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceTradeBarsColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__TRADE_BARS_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__BAZAR,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__TRADE_BARS_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceTomesColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__TOMES_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__BUNDLES,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__TOMES_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceCratesColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__CRATES_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__CRATES,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__CRATES_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceCrownsColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__CROWNS_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__CROWN_STORE,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__CROWNS_COLOR_EXAMPLE"
    )
    AddColor(
        "DisplayedSourceHousesColor",
        SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__HOUSES_COLOR,
        SI_NAME__AHA__SOURCES_TEXT__HOUSES,
        "AriesHousingAssistant__MENU__SOURCES_DISPLAY_RULES__HOUSES_COLOR_EXAMPLE"
    )
    return controls
end

function Menu.Init()
    local sources = AHA.settings.sources
    local sourceDefaults = AHA.defaults.settings.sources
    local inventory = AHA.Inventory
    local sourceNames, sourceValues, defaultSource = inventory.GetChoices()
    local menuOptions = {
        type = "panel",
        name = "Aries Housing Assistant",
        displayName = "|cFF4500Aries Housing Assistant|r",
        author = AHA.Author,
        version = AHA.Version,
        registerForRefresh = true,
        registerForDefaults = true,
    }
    local dataTable = {
        {
            type = "description",
            text = GetString(SI_NAME__AHA__MENU__DESCRIPTION),
        },
        {
            type = "header",
            name = GetString(SI_NAME__AHA__MENU__MAIN_SETTINGS),
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AHA__MENU__APPEARANCE__DESC),
        {
            type = "submenu",
            name = GetString(SI_NAME__AHA__MENU__APPEARANCE),
            controls = {
                {
                    type = "dropdown",
                    name = GetString(SI_NAME__AHA__MENU__LIST_TEMPLATE),
                    tooltip = GetString(SI_NAME__AHA__MENU__LIST_TEMPLATE__DESC),
                    choices = {
                        GetString(SI_NAME__AHA__MENU__LIST_TEMPLATE_STANDARD),
                        GetString(SI_NAME__AHA__MENU__LIST_TEMPLATE_LARGE),
                    },
                    choicesValues = { "standard", "large" },
                    default = AHA.defaults.settings.appearance.ListTemplate,
                    getFunc = function() return AHA.settings.appearance.ListTemplate end,
                    setFunc = function(value)
                        AHA.settings.appearance.ListTemplate = value
                        GUI.List.ApplyTemplate()
                    end,
                },
                {
                    type = "checkbox",
                    name = GetString(SI_NAME__AHA__MENU__SHOW_LIST_ITEM_TOOLTIP),
                    tooltip = GetString(SI_NAME__AHA__MENU__SHOW_LIST_ITEM_TOOLTIP__DESC),
                    default = AHA.defaults.settings.appearance.ShowListItemTooltip,
                    getFunc = function() return AHA.settings.appearance.ShowListItemTooltip ~= false end,
                    setFunc = function(value) AHA.settings.appearance.ShowListItemTooltip = value end,
                },
            },
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AHA__MENU__SOURCES_DISPLAY__DESC),
        {
            type = "submenu",
            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY),
            controls = {
                GroupDescription(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__DESC),
                {
                    type = "submenu",
                    name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES),
                    controls = AddLeadListOption({

                        -- SLIDERS

                        {
                            type = "slider",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_SHOWN_SOURCES),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_SHOWN_SOURCES),
                            min = 2,
                            max = 10,
                            default = function() return sourceDefaults.DisplayedSourcesCount end,
                            getFunc = function() return sources.DisplayedSourcesCount end,
                            setFunc = function(newValue) sources.DisplayedSourcesCount = newValue end,
                        },
                        {
                            type = "slider",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_HOUSES_SOURCES),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__COUNT_OF_HOUSES_SOURCES),
                            min = 1,
                            max = 50,
                            default = function() return sourceDefaults.DisplayedHousesSourcesMaxCount end,
                            getFunc = function() return sources.DisplayedHousesSourcesMaxCount end,
                            setFunc = function(newValue) sources.DisplayedHousesSourcesMaxCount = newValue end,
                        },

                        -- CHECKBOXES

                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ACHIEVEMENT_STATUS),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ACHIEVEMENT_STATUS),
                            default = function() return sourceDefaults.DisplayAchievementStatus end,
                            getFunc = function() return sources.DisplayAchievementStatus end,
                            setFunc = function(newValue)
                                sources.DisplayAchievementStatus = newValue
                                if GUI.RefreshMainWindow then
                                    GUI.RefreshMainWindow()
                                    GUI.ItemCard.Refresh()
                                end
                            end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_STATUS),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_STATUS),
                            default = function() return sourceDefaults.DisplayRecipeStatus end,
                            getFunc = function() return sources.DisplayRecipeStatus end,
                            setFunc = function(newValue)
                                sources.DisplayRecipeStatus = newValue
                                if GUI.RefreshMainWindow then
                                    GUI.RefreshMainWindow()
                                    GUI.ItemCard.Refresh()
                                end
                                GUI.HousingInfo.Refresh()
                            end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_CHARACTERS),
                            tooltip = GetString(
                                SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_RECIPE_CHARACTERS_TOOLTIP
                            ),
                            default = sourceDefaults.DisplayRecipeCharacters,
                            disabled = function() return not sources.DisplayRecipeStatus end,
                            getFunc = function() return sources.DisplayRecipeCharacters end,
                            setFunc = function(newValue)
                                sources.DisplayRecipeCharacters = newValue
                                GUI.ItemCard.Refresh()
                                GUI.HousingInfo.Refresh()
                            end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_TRADER),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_TRADER),
                            default = function() return sourceDefaults.DisplayOnlyFirstTrader end,
                            getFunc = function() return sources.DisplayOnlyFirstTrader end,
                            setFunc = function(newValue) sources.DisplayOnlyFirstTrader = newValue end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_DROP_SRC),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__ONLY_FIRST_DROP_SRC),
                            default = function() return sourceDefaults.DisplayOnlyFirstDropSrc end,
                            getFunc = function() return sources.DisplayOnlyFirstDropSrc end,
                            setFunc = function(newValue) sources.DisplayOnlyFirstDropSrc = newValue end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ONE_TIME_DROPS),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ONE_TIME_DROPS_TOOLTIP),
                            default = sourceDefaults.ShowOneTimeDrops,
                            getFunc = function() return sources.ShowOneTimeDrops ~= false end,
                            setFunc = function(newValue)
                                sources.ShowOneTimeDrops = newValue
                                GUI.SourceFilters.RefreshDropOptions()
                            end,
                        },
                        {
                            type = "checkbox",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ONLY_LABELS_IN_SRC),
                            tooltip = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_RULES__SHOW_ONLY_LABELS_IN_SRC),
                            default = function() return sourceDefaults.DisplayShortSrcInfo end,
                            getFunc = function() return sources.DisplayShortSrcInfo end,
                            setFunc = function(newValue) sources.DisplayShortSrcInfo = newValue end,
                        },
                    }),
                },
                GroupDescription(SI_NAME__AHA__MENU__SOURCES_DISPLAY_COLORS__DESC),
                {
                    type = "submenu",
                    name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_COLORS),
                    controls = CreateSourceColorControls(),
                },
                GroupDescription(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__DESC),
                {
                    type = "submenu",
                    name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER),
                    controls = {
                        {
                            type = "button",
                            name = GetString(SI_NAME__AHA__MENU__SOURCES_DISPLAY_ORDER__RESET),
                            func = function()
                                sources.OrderedItems = ZO_DeepTableCopy(sourceDefaults.OrderedItems)
                            end,
                            width = "half",
                        },
                        {
                            type = "custom",
                            minHeight = 26,
                            maxHeight = 1000,
                            createFunc = function(customControl) CreateOrderListControl(customControl) end,
                            refreshFunc = function(customControl) Menu.RefreshOrderList(customControl) end,
                        },
                    },
                },
            },
        },
        {
            type = "divider",
        },
        GroupDescription(SI_NAME__AHA__MENU__INVENTORY_SOURCE__DESC),
        {
            type = "dropdown",
            name = GetString(SI_NAME__AHA__MENU__INVENTORY_SOURCE),
            tooltip = GetString(SI_NAME__AHA__MENU__INVENTORY_SOURCE_TOOLTIP),
            choices = sourceNames,
            choicesValues = sourceValues,
            default = defaultSource,
            getFunc = inventory.GetSource,
            setFunc = SetInventorySource,
        },
        {
            type = "submenu",
            name = GetString(SI_NAME__AHA__MENU__INVENTORY),
            disabled = function() return not inventory.IsEnabled() end,
            controls = {
                {
                    type = "dropdown",
                    name = GetString(SI_NAME__AHA__MENU__CARD_BINDING),
                    tooltip = GetString(SI_NAME__AHA__MENU__CARD_BINDING__DESC),
                    choices = {
                        GetString(SI_NAME__AHA__MENU__CARD_BINDING_ALWAYS),
                        GetString(SI_NAME__AHA__MENU__CARD_BINDING_FILTERED),
                        GetString(SI_NAME__AHA__MENU__CARD_BINDING_NEVER),
                    },
                    choicesValues = { "always", "filtered", "never" },
                    default = AHA.defaults.settings.appearance.ItemCardBindingMode,
                    getFunc = function() return AHA.settings.appearance.ItemCardBindingMode end,
                    setFunc = function(value)
                        AHA.settings.appearance.ItemCardBindingMode = value
                        GUI.ItemCard.Refresh()
                    end,
                },
                {
                    type = "custom",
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
        GroupDescription(SI_NAME__AHA__MENU__HOUSING_EDITOR__DESC),
        {
            type = "submenu",
            name = GetString(SI_NAME__AHA__MENU__HOUSING_EDITOR),
            controls = {
                {
                    type = "checkbox",
                    name = GetString(SI_NAME__AHA__MENU__SHOW_HOUSING_INFO),
                    tooltip = GetString(SI_NAME__AHA__MENU__SHOW_HOUSING_INFO),
                    default = AHA.defaults.settings.housingEditor.ShowHousingInfo,
                    getFunc = function() return AHA.settings.housingEditor.ShowHousingInfo end,
                    setFunc = function(value)
                        AHA.settings.housingEditor.ShowHousingInfo = value
                        GUI.HousingInfo.Refresh()
                    end,
                },
            },
        },
    }

    local LAM = LibAddonMenu2
    local panel = LAM:RegisterAddonPanel(AHA.Name .. "Options", menuOptions)
    LAM:RegisterOptionControls(AHA.Name .. "Options", dataTable)

    Menu.panel = panel
end
