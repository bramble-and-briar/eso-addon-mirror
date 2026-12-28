local AFC = AriesFurnitureCatalog
local GUI = AFC.GUI
local Advanced = GUI.AdvancedFilters
local Basic = {}
GUI.BasicFilters = Basic

local wm = WINDOW_MANAGER
local selection, excluded, ranges = {}, {}, {}
local categories = {}
local typeFilter, popup, activeRange
local buttons, titles = {}, {}
local icons = { "/esoui/art/currency/currency_gold.dds", "/esoui/art/tooltips/icon_bag.dds" }
local eventName = "AriesFurnitureCatalogBasicRange"

-- Compile only the active conditions once per list refresh.
function Basic.BuildMatcher()
    local price = AFC.Data.IsTTCAvailable() and ranges[1]
    local owned = AFC.Inventory.IsEnabled() and ranges[2]
    local quality = next(excluded) ~= nil
    local appearance = Advanced.BuildStylesAndTagsMatcher(selection)
    local hasCategories = next(categories) ~= nil
    if not (hasCategories or typeFilter or quality or appearance or price or owned) then return end

    return function(item)
        if hasCategories then
            local allowed = categories[item.categoryId]
            if not allowed or (allowed ~= true and not allowed[item.subcategoryId]) then return false end
        end
        if typeFilter and not typeFilter(item) then return false end
        if appearance and not appearance(item) then return false end
        if quality then
            item.quality = item.quality or GetItemLinkQuality(item.link)
            if excluded[item.quality] then return false end
        end
        if price then
            local value = item.ttcPrice
            if value == nil then
                value = AFC.Data.GetTTCPrice(item.link) or -1
                item.ttcPrice = value
            end
            if value < 0 then value = 0 end
            if not Advanced.IsWithinAdvancedRange(value, price.min, price.max) then return false end
        end
        if owned then
            local count = AFC.Inventory.GetItemInfo(item.id, item.link)
            if not Advanced.IsWithinAdvancedRange(count, owned.min, owned.max) then return false end
        end
        return true
    end
end

local function Refresh()
    GUI.List.Slider:SetValue(0)
    GUI.RefreshMainWindow()
end

function Basic.SetSelection(key, values)
    selection[key] = values
    Refresh()
end

local function CategoryNodes(tree, parentIcon)
    local nodes = {}
    for id, category in pairs(tree) do
        local node = { key = id, name = category.name }
        if parentIcon then
            node.icon = function()
                local icons = AFC.Data.vars.SubcategoryIcons
                return (icons and icons[id]) or parentIcon
            end
        else
            node.icon = GUI.CatalogAppearance.CategoryIcon(id)
            if category.subcategories and next(category.subcategories) then
                node.children = CategoryNodes(category.subcategories, node.icon)
            end
        end
        nodes[#nodes + 1] = node
    end
    table.sort(nodes, function(a, b) return a.name < b.name end)
    return nodes
end

local function CreateCategoryPicker(box, tree, onChange)
    return GUI.CreateTreePicker(
        box,
        CategoryNodes(tree),
        GetString(SI_NAME__AFC__BASIC_ALL_CATEGORIES),
        GetString(SI_NAME__AFC__BASIC_CATEGORY_COUNT),
        onChange,
        { minDropdownWidth = 200, visibleRows = 15, flatHeight = 660 }
    )
end

local restoreBasicCategories, restoreCategories, basicType, advancedType
local qualityPainters = {}

function Basic.InitCategories(tree)
    restoreBasicCategories = CreateCategoryPicker(AFCBasicFiltersCategoriesBox, tree, function(selected)
        categories = selected
        Refresh()
    end)
    restoreCategories = CreateCategoryPicker(AFCAdvancedHeaderCategories, tree, Advanced.SetCategories)
end

local function CreateQualityButton(index, quality)
    local button = wm:CreateControl(nil, AFCBasicFiltersQuality, CT_BUTTON)
    -- Five 20 px diamonds separated by 3 px, aligned with the type selector.
    button:SetDimensions(20, 26)
    button:SetAnchor(LEFT, AFCBasicFiltersQuality, LEFT, (index - 1) * 23, 0)
    button:SetMouseEnabled(true)
    -- Plain ESO texture controls keep the quality hue independent of source artwork.
    local cut = wm:CreateControl(nil, button, CT_CONTROL)
    cut:SetMouseEnabled(false)
    cut:SetDimensions(18, 18)
    cut:SetAnchor(CENTER, button, CENTER, 0, 0)
    cut:SetTransformNormalizedOriginPoint(0.5, 0.5)
    cut:SetTransformRotationZ(math.pi / 4)
    local function Face(level, w, h, x, y)
        local t = wm:CreateControl(nil, cut, CT_TEXTURE)
        t:SetMouseEnabled(false)
        t:SetDrawLayer(DL_CONTROLS)
        t:SetDrawLevel(level)
        t:SetDimensions(w, h)
        t:SetAnchor(CENTER, cut, CENTER, x, y)
        return t
    end
    local rim = Face(1, 18, 18, 0, 0)
    local socket = Face(2, 16, 16, 0, 0)
    socket:SetColor(0.065, 0.055, 0.04, 1)
    local top = Face(3, 7, 7, -3.5, -3.5)
    local right = Face(3, 7, 7, 3.5, -3.5)
    local bottom = Face(3, 7, 7, 3.5, 3.5)
    local left = Face(3, 7, 7, -3.5, 3.5)
    local center = Face(4, 9, 9, 0, 0)
    center:SetTransformNormalizedOriginPoint(0.5, 0.5)
    center:SetTransformRotationZ(-math.pi / 4)
    local shine = Face(5, 2, 2, -5, 0)
    local r, g, b = GetItemQualityColor(quality):UnpackRGBA()
    local function Paint(hover)
        local on = not excluded[quality]
        local state = Advanced.GetActiveState()
        if state and state.controls then
            on = state.controls["basic:check:" .. index] ~= false
        end
        local function Shade(channel, k)
            if not on then channel = 0.23 end
            if k <= 1 then return channel * k end
            return channel + (1 - channel) * (k - 1) * (on and 1 or 0.18)
        end
        local function Gradient(t, a, z)
            t:SetGradientColors(
                ORIENTATION_VERTICAL,
                Shade(r, a),
                Shade(g, a),
                Shade(b, a),
                1,
                Shade(r, z),
                Shade(g, z),
                Shade(b, z),
                1
            )
        end
        local light = hover and 1 or (on and 0.78 or 0.38)
        rim:SetGradientColors(ORIENTATION_VERTICAL, light, light * 0.94, light * 0.78, 1, 0.28, 0.24, 0.17, 1)
        Gradient(top, 1.68, 0.78)
        Gradient(right, 0.76, 0.27)
        Gradient(bottom, 0.28, 1.25)
        Gradient(left, 0.95, 0.46)
        Gradient(center, 0.57, 1.32)
        shine:SetColor(1, 1, 1, hover and 1 or 0.8)
        shine:SetHidden(not on)
        cut:SetScale(hover and 0.87 or 0.78)
    end
    button:SetHandler("OnMouseEnter", function()
        Paint(true)
        GUI.Tooltip.ShowUITooltip(button, GetString(Advanced.CheckLabels.basic[index]))
    end)
    button:SetHandler("OnMouseExit", function()
        Paint(false)
        GUI.Tooltip.HideUITooltip()
    end)
    button:SetHandler("OnClicked", function()
        if Advanced.GetActiveState() then
            Advanced.ToggleCheckbox("basic", index)
            Paint(true)
            return
        end
        if excluded[quality] then
            excluded[quality] = nil
        else
            excluded[quality] = true
        end
        Paint(true)
        Refresh()
    end)
    qualityPainters[index] = Paint
    Paint(false)
end

local function InitTypes(box, advanced)
    local combo = ZO_ComboBox_ObjectFromContainer(box)
    combo:SetSortsItems(false)
    local function AddChoice(id, predicate)
        combo:AddItem(combo:CreateItemEntry(GetString(id), function()
            if advanced then
                local controls = Advanced.saved.controls
                controls["basic:check:6"] = predicate ~= Advanced.IsSpecialFurniture
                controls["basic:check:7"] = predicate ~= Advanced.IsOrdinaryFurniture
                return
            end
            typeFilter = predicate
            Refresh()
        end))
    end
    AddChoice(SI_NAME__AFC__BASIC_ALL_TYPES)
    AddChoice(SI_NAME__AFC__BASIC_ORDINARY, Advanced.IsOrdinaryFurniture)
    AddChoice(SI_NAME__AFC__BASIC_SPECIAL, Advanced.IsSpecialFurniture)
    combo:SetSelectedItem(GetString(SI_NAME__AFC__BASIC_ALL_TYPES))
    return combo
end

function Basic.SyncHeader()
    for _, paint in ipairs(qualityPainters) do
        paint(false)
    end
    if not Advanced.GetActiveState() then return end
    local controls = Advanced.saved.controls
    local ordinary = controls["basic:check:6"] ~= false
    local special = controls["basic:check:7"] ~= false
    local typeId = SI_NAME__AFC__BASIC_ALL_TYPES
    if ordinary ~= special then
        typeId = ordinary and SI_NAME__AFC__BASIC_ORDINARY or SI_NAME__AFC__BASIC_SPECIAL
    end
    advancedType:SetSelectedItem(GetString(typeId))
    restoreCategories(Advanced.GetSelectedCategories(controls))
end

local function Compact(value)
    if value >= 1000000 then return string.format("%.1fM", value / 1000000) end
    if value >= 1000 then return string.format("%.1fk", value / 1000) end
    return tostring(value)
end

-- Separate labels keep the native button highlight and allow optical alignment of each icon.
local function PaintRangeButton(button)
    local enabled = button.rangeEnabled
    local bright = button.rangeHover or activeRange == button.rangeIndex
    local function Paint(label)
        if not enabled then
            label:SetColor(0.79, 0.75, 0.59, 0.37)
        elseif bright then
            label:SetColor(1, 1, 1, 1)
        else
            label:SetColor(0.79, 0.75, 0.59, 1)
        end
    end
    Paint(button.rangeText)
    Paint(button.rangeIcon)
end

function Basic.CloseRange()
    if not activeRange then return end
    local button = buttons[activeRange]
    activeRange = nil
    PaintRangeButton(button)
    EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_GLOBAL_MOUSE_DOWN)
    popup.min:LoseFocus()
    popup.max:LoseFocus()
    popup:SetHidden(true)
end

local function RangeLabel(button, width)
    local label = wm:CreateControl(nil, button, CT_LABEL)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDimensions(width, 28)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    return label
end

local function UpdateRangeButton(index)
    local button, range = buttons[index], ranges[index]
    local text = titles[index]
    if range then
        local def = Advanced.RangeDefinitions[index]
        if range.min == range.max then
            text = tostring(range.min)
        elseif range.max == def.maximum then
            text = range.min .. "+"
        elseif #tostring(range.min) + #tostring(range.max) > 11 then
            local low, high = Compact(range.min), Compact(range.max)
            text = low == high and ("~" .. low) or (low .. "–" .. high)
        else
            text = range.min .. " – " .. range.max
        end
        text = "|cE6C685" .. text .. "|r"
    end
    local font = range and "ZoFontGameSmall" or "ZoFontGameBold"
    button.rangeText:SetFont(font)
    button.rangeText:SetText(" " .. text)
    button.rangeIcon:SetFont(font)
    button.rangeIcon:ClearAnchors()
    button.rangeIcon:SetAnchor(CENTER, button, CENTER, -button.rangeText:GetTextWidth() / 2, index == 1 and -1 or -2)
end

local function ApplyRange(reset)
    local index = activeRange
    local def = Advanced.RangeDefinitions[index]
    local low, high = def.minimum, def.maximum
    if not reset then
        low = Advanced.ClampRangeValue(popup.min:GetText(), def.minimum, def.maximum, def.minimum)
        high = Advanced.ClampRangeValue(popup.max:GetText(), def.minimum, def.maximum, def.maximum)
        if low > high then
            low, high = high, low
        end
    end
    ranges[index] = nil
    if low ~= def.minimum or high ~= def.maximum then
        ranges[index] = { min = low, max = high }
    end
    UpdateRangeButton(index)
    Basic.CloseRange()
    Refresh()
end

local function CreateRangePopup()
    local name = "AFCBasicRange"
    popup = wm:CreateTopLevelWindow(name)
    popup:SetHidden(true)
    popup:SetDimensions(304, 156)
    popup:SetDrawTier(DT_HIGH)
    popup:SetClampedToScreen(true)
    popup:SetMouseEnabled(true)
    local bg = wm:CreateControlFromVirtual(name .. "Backdrop", popup, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(popup)
    local function Label(x, y, font)
        local label = wm:CreateControl(nil, popup, CT_LABEL)
        label:SetFont(font)
        label:SetAnchor(TOPLEFT, popup, TOPLEFT, x, y)
        label:SetColor(0.9, 0.79, 0.56, 1)
        return label
    end
    popup.title = Label(16, 10, "ZoFontHeader3")
    local function Field(suffix, x, caption)
        Label(x, 39, "ZoFontGameSmall"):SetText(GetString(caption))
        local box = wm:CreateControlFromVirtual(name .. suffix .. "Box", popup, "ZO_EditBackdrop")
        box:SetDimensions(130, 30)
        box:SetAnchor(TOPLEFT, popup, TOPLEFT, x, 60)
        local edit = wm:CreateControlFromVirtual(name .. suffix, box, "ZO_DefaultEditForBackdrop")
        edit:SetAnchor(TOPLEFT, box, TOPLEFT, 5, 2)
        edit:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -5, -2)
        edit:SetTextType(TEXT_TYPE_NUMERIC)
        edit:SetFont("ZoFontGame")
        edit:SetHandler("OnEnter", function() ApplyRange(false) end)
        edit:SetHandler("OnEscape", Basic.CloseRange)
        return edit
    end
    popup.min = Field("Min", 16, SI_NAME__AFC__BASIC_FROM)
    popup.max = Field("Max", 158, SI_NAME__AFC__BASIC_TO)
    local function Action(suffix, x, caption, reset)
        local btn = wm:CreateControlFromVirtual(name .. suffix, popup, "ZO_DefaultButton")
        btn:SetDimensions(130, 28)
        btn:SetAnchor(TOPLEFT, popup, TOPLEFT, x, 110)
        btn:SetText(GetString(caption))
        btn:SetHandler("OnClicked", function() ApplyRange(reset) end)
    end
    Action("Reset", 16, SI_NAME__AFC__ADVANCED_FILTER__BUTTON__RESET, true)
    Action("Apply", 158, SI_NAME__AFC__ADVANCED_FILTER__BUTTON__APPLY, false)
end

local function ToggleRange(index)
    local closing = activeRange == index
    Basic.CloseRange()
    if closing then return end
    if not popup then CreateRangePopup() end
    activeRange = index
    local def, range = Advanced.RangeDefinitions[index], ranges[index]
    popup.title:SetText(titles[index])
    popup.min:SetMaxInputChars(#tostring(def.maximum))
    popup.max:SetMaxInputChars(#tostring(def.maximum))
    popup.min:SetText(tostring(range and range.min or def.minimum))
    popup.max:SetText(tostring(range and range.max or def.maximum))
    popup:ClearAnchors()
    popup:SetAnchor(TOPRIGHT, buttons[index], BOTTOMRIGHT, 0, 4)
    popup:SetHidden(false)
    popup:BringWindowToTop()
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_GLOBAL_MOUSE_DOWN, function()
        local target = wm:GetMouseOverControl()
        while target do
            if target == popup or target == buttons[index] then return end
            target = target:GetParent()
        end
        Basic.CloseRange()
    end)
end

function Basic.UpdateAvailability()
    local enabled = AFC.Inventory.IsEnabled()
    buttons[1].rangeEnabled = AFC.Data.IsTTCAvailable()
    buttons[2].rangeEnabled = enabled
    for _, button in ipairs(buttons) do
        button:SetEnabled(button.rangeEnabled)
        PaintRangeButton(button)
    end
    if not enabled and activeRange == 2 then Basic.CloseRange() end
end

function Basic.Reset()
    if Advanced.GetActiveState() then return end
    Basic.CloseRange()
    selection, excluded, ranges, categories = {}, {}, {}, {}
    typeFilter = nil
    GUI.SourceFilters.Reset()
    restoreBasicCategories(categories)
    basicType:SetSelectedItem(GetString(SI_NAME__AFC__BASIC_ALL_TYPES))
    Advanced.ClearBasicMultiSelects()
    Basic.SyncHeader()
    for i = 1, #buttons do
        UpdateRangeButton(i)
    end
    -- Clear the filter first so OnTextChanged does not refresh the list twice.
    GUI.CurrentFilters.Search = nil
    GUI.Header.SearchBox:SetText("")
    Refresh()
end

function Basic.SetVisible(visible)
    AFCBasicRangeClip:SetHidden(not visible)
    AFCBasicFiltersReset:SetHidden(not visible)
    AFCAdvancedHeader:SetHidden(visible)
    Basic.SyncHeader()
    AriesFurnitureCatalogGuiMainWindow_Header_Bar3:SetHeight(visible and 57 or 10)
    AFCBasicFilters:SetHidden(not visible)
    if visible then
        Basic.UpdateAvailability()
    else
        Basic.CloseRange()
    end
end

function Basic.Initialize()
    local qualities =
        { ITEM_QUALITY_NORMAL, ITEM_QUALITY_MAGIC, ITEM_QUALITY_ARCANE, ITEM_QUALITY_ARTIFACT, ITEM_QUALITY_LEGENDARY }
    for i, quality in ipairs(qualities) do
        CreateQualityButton(i, quality)
    end
    basicType = InitTypes(AFCBasicFiltersType, false)
    advancedType = InitTypes(AFCAdvancedHeaderType, true)
    buttons = { AFCBasicFiltersPrice, AFCBasicFiltersOwned }
    titles = {
        GetString(SI_NAME__AFC__ADVANCED_FILTER__BASIC__TTC_PRICE_RANGE),
        GetString(SI_NAME__AFC__ADVANCED_FILTER__BASIC__OWNED_COUNT_RANGE),
    }
    for i, button in ipairs(buttons) do
        local index = i
        button.rangeIndex = index
        button.rangeText = RangeLabel(button, button:GetWidth() - 28)
        button.rangeText:SetAnchor(CENTER, button, CENTER, 9, 0)
        button.rangeIcon = RangeLabel(button, 18)
        button.rangeIcon:SetText(zo_iconFormat(icons[index], 18, 18))
        UpdateRangeButton(index)
        ZO_PostHookHandler(button, "OnMouseEnter", function(control)
            control.rangeHover = true
            PaintRangeButton(control)
        end)
        ZO_PostHookHandler(button, "OnMouseExit", function(control)
            control.rangeHover = false
            PaintRangeButton(control)
        end)
        button:SetHandler("OnClicked", function() ToggleRange(index) end)
    end
    Basic.UpdateAvailability()
end
