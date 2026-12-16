-- ==================================================================================================
-- Local generation methods
local function CreateLabel(name, parent, text)
    local label = CreateControl(name, parent, CT_LABEL)
    label:SetFont("$(BOLD_FONT)|16|outline")
    label:SetColor(1, 1, 1, 1)

    if text ~= nil then
        label:SetText(text)
    end

    return label;
end

-- ==================================================================================================
-- Label stack
local LabelStack = {}
function LabelStack:New(name, parent, count)
    local control = CreateLabel(name, parent, " ") -- Empty space forces to render table text and calc its bottom position for anchors

    control.SetFontBase = control.SetFont
    control.SetColorBase = control.SetColor
    control.name = name
    control.count = count
    control.labels = {}

    local label = CreateLabel("$(parent)placeholder", control)
    label:SetAnchor(TOPLEFT, control, TOPRIGHT)

    -- Create list of label controls here and anchor them together
    for i = 1, count do
        local nextLabel = CreateLabel("$(parent)Label" .. i, control)
        nextLabel:SetAnchor(TOPLEFT, label, TOPRIGHT, 10)
        nextLabel:SetAnchor(BOTTOMLEFT, label, BOTTOMRIGHT, 10)
        control.labels[i] = nextLabel
        label = nextLabel
    end

    control.SetText = function(self, text)
        -- puch all label texts further 
        for i = self.count, 2, -1 do
            self.labels[i]:SetText(self.labels[i - 1]:GetText())
        end
        self.labels[1]:SetText(text)
    end

    control.SetFont = function(self, ...)
        self:SetFontBase(...)
        for i = 1, count do
            control.labels[i]:SetFont(...)
        end
    end

    control.SetColor = function(self, ...)
        self:SetColorBase(...)
        for i = 1, count do
            control.labels[i]:SetColor(...)
        end
    end

    return control
end

-- ==================================================================================================
-- Data form
local DataForm = {}
function DataForm:New(id, parent)
    local control = CreateControl("$(parent)DataAnchor" .. id, parent, CT_CONTROL)
    local lastTextLabel = {}

    control.labels = {}

    control.AddLabel = function(self, text, dataFunc)
        local index = table.maxn(self.labels) + 1

        local textLabel = CreateLabel("$(parent)TextLabel" .. index, self, text)
        local dataLabel = CreateLabel("$(parent)DataLabel" .. index, self)

        if (index == 1) then
            textLabel:SetAnchor(TOPRIGHT, self, TOPLEFT, -10)
            dataLabel:SetAnchor(TOPLEFT, self, TOPRIGHT, 10)
        else
            textLabel:SetAnchor(TOPRIGHT, lastTextLabel, BOTTOMRIGHT)
            dataLabel:SetAnchor(TOPLEFT, control.labels[index - 1].control, BOTTOMLEFT)
        end

        self.labels[index] = {
            control = dataLabel,
            fetch = dataFunc
         }

        local baseWidth, baseHeight = self:GetDimensions()
        local labelWidth, labelHeight = textLabel:GetDimensions()

        self:SetDimensions(baseWidth, baseHeight + labelHeight)

        lastTextLabel = textLabel
    end

    control.AddStack = function(self, text, dataFunc)
        -- TODO: Unify two methods

        local index = table.maxn(self.labels) + 1

        local textLabel = CreateLabel("$(parent)TextLabel" .. index, self, text)
        local dataLabel = MapRadarCommon.LabelStack:New("$(parent)DataLabel" .. index, self, 5)
        dataLabel:SetFont("$(BOLD_FONT)|16|outline")
        dataLabel:SetColor(1, 1, 1, 1)

        if (index == 1) then
            textLabel:SetAnchor(TOPRIGHT, self, TOPLEFT, -10)
            dataLabel:SetAnchor(TOPLEFT, self, TOPRIGHT, 10)
        else
            textLabel:SetAnchor(TOPRIGHT, lastTextLabel, BOTTOMRIGHT)
            dataLabel:SetAnchor(TOPLEFT, control.labels[index - 1].control, BOTTOMLEFT)
        end

        self.labels[index] = {
            control = dataLabel,
            fetch = dataFunc
         }

        local baseWidth, baseHeight = self:GetDimensions()
        local labelWidth, labelHeight = textLabel:GetDimensions()

        self:SetDimensions(baseWidth, baseHeight + labelHeight)

        lastTextLabel = textLabel
    end

    control.SetColor = function(self, ...)
        for key, label in pairs(self.labels) do
            label.control:SetColor(...)
        end
    end

    control.Update = function(self)
        for k, dataLabel in pairs(self.labels) do
            dataLabel.control:SetText(dataLabel.fetch() or " ")
        end
    end

    return control
end

-- ==================================================================================================
-- Debouncer
local Debouncer = {}
function Debouncer:New(callback, waitTimeMs)
    local instance = {
        callback = callback,
        debounce = false,
        timeout = 0,
        count = 0,
        waitTimeMs = waitTimeMs or 300
     }

    local function waitForTimeout(self)
        self.timeout = self.timeout - 100

        if self.timeout > 0 then
            zo_callLater(
                function()
                    waitForTimeout(self)
                end, 100)
        else
            self.callback(self.count)
            self.debounce = false
            self.count = 0
        end
    end

    instance.Invoke = function(self)
        self.timeout = self.waitTimeMs
        self.count = self.count + 1
        if self.debounce then
            return
        end
        self.debounce = true

        waitForTimeout(self)
    end

    return instance
end

-- ==================================================================================================
-- CheckBox
local function CreateCheckBox(id, parent, data, key, text, tooltip, w, h)
    local control = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)
    control:SetMouseEnabled(true)
    control:SetDimensions(w or 150, h or 35)

    control.checkbox = WINDOW_MANAGER:CreateControl("$(parent)_cbx", control, CT_TEXTURE)
    control.checkbox:SetDimensions(35, 35)
    control.checkbox:SetAnchor(TOPLEFT, control, TOPLEFT)

    control.label = MapRadarCommon.CreateLabel("$(parent)_label", control, text)
    control.label:SetAnchor(LEFT, control.checkbox, RIGHT, 0, 1)

    control.SetChecked = function(self, value)
        data[key] = value
        self.checkbox:SetTexture(value and "esoui/art/cadwell/checkboxicon_checked.dds" or "esoui/art/cadwell/checkboxicon_unchecked.dds")
    end

    control:SetHandler(
        "OnMouseEnter", function(self)
            if tooltip then
                ZO_Tooltips_ShowTextTooltip(self, BOTTOM, tooltip)
            end
        end)
    control:SetHandler(
        "OnMouseExit", function(self)
            if tooltip then
                ZO_Tooltips_HideTextTooltip()
            end
        end)
    control:SetHandler(
        "OnMouseDown", function(self, button, ctrl, alt, shift)
            self:SetChecked(not data[key])
            CALLBACK_MANAGER:FireCallbacks("MapRadar_Reset")
        end)

    -- Init state
    control:SetChecked(data[key])
    return control
end

-- ==================================================================================================
-- Toggle
local function CreateToggle(id, parent, data, key, text, tooltip, w, h)
    local control = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)
    control:SetMouseEnabled(true)
    control:SetDimensions(w or 150, h or 35)

    control.checkbox = WINDOW_MANAGER:CreateControl("$(parent)_tgl", control, CT_TEXTURE)
    control.checkbox:SetDimensions(35, 35)
    control.checkbox:SetAnchor(TOPLEFT, control, TOPLEFT)

    control.label = MapRadarCommon.CreateLabel("$(parent)_label", control, text)
    control.label:SetAnchor(LEFT, control.checkbox, RIGHT, 5, 1)

    control.SetChecked = function(self, value)
        data[key] = value
        self.checkbox:SetTexture(value and "MapRadar/textures/toggle-on.dds" or "MapRadar/textures/toggle-off.dds")
        self.checkbox:SetColor(.5, value and .9 or .5, .5, value and .8 or .8)
    end

    -- Re-reads the value, for when it was changed elsewhere (a slash command or a dialog)
    control.Refresh = function(self)
        self:SetChecked(data[key])
    end

    control:SetHandler(
        "OnMouseEnter", function(self)
            if tooltip then
                ZO_Tooltips_ShowTextTooltip(self, BOTTOM, tooltip)
            end
        end)
    control:SetHandler(
        "OnMouseExit", function(self)
            if tooltip then
                ZO_Tooltips_HideTextTooltip()
            end
        end)
    control:SetHandler(
        "OnMouseDown", function(self, button, ctrl, alt, shift)
            self:SetChecked(not data[key])
            CALLBACK_MANAGER:FireCallbacks("MapRadar_Reset")
        end)

    -- Init state
    control:SetChecked(data[key])
    return control
end

-- ==================================================================================================
-- Slider
local function CreateSlider(id, parent, data, key, text, tooltip, w, h)
    local control = WINDOW_MANAGER:CreateControl(id, parent, CT_CONTROL)
    control:SetMouseEnabled(true)
    control:SetDimensions(w or 500, h or 35)

    control.label = MapRadarCommon.CreateLabel("$(parent)_label", control, text)
    control.label:SetAnchor(TOPLEFT, control, TOPLEFT)
    control.label:SetDimensions(100, 30)

    control.slider = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)_slider", control, "ZO_Slider")
    control.slider:SetAnchor(TOPLEFT, control.label, TOPRIGHT, 5, 0)

    control.slider:SetBackgroundBottomTexture("MapRadar/textures/slider-bg-bottom.dds")
    control.slider:SetBackgroundTopTexture("MapRadar/textures/slider-bg-top.dds")
    control.slider:SetBackgroundMiddleTexture("MapRadar/textures/slider-bg-mid.dds")
    control.slider:SetThumbTexture(
        "MapRadar/textures/slider-thumb.dds", "MapRadar/textures/slider-thumb.dds", "MapRadar/textures/slider-thumb.dds", 20, 20)

    control.SetMinMaxStep = function(self, min, max, step)
        self.slider:SetValueStep(step)
        self.slider:SetMinMax(min, max)

        self.slider:SetValue(data[key])
        self.value:SetText(data[key])
    end

    control.SetLabelDimensions = function(self, w, h)
        self.label:SetDimensions(w, h)
    end

    -- Value label
    control.value = CreateLabel("$(parent)_valueLabel", control, text)
    control.value:SetAnchor(LEFT, control.slider, RIGHT, 10)

    control.slider:SetHandler(
        "OnValueChanged", function(self, value, eventReason)
            -- This gets fired on some internal creation or something else and provides minimum value. Need to ignore it then
            if eventReason == EVENT_REASON_SOFTWARE then
                return
            end
            control.value:SetText(value)
            data[key] = value
            CALLBACK_MANAGER:FireCallbacks("MapRadar_Reset")
        end)

    control.slider:SetHandler(
        "OnSliderReleased", function(self, value)

        end)

    -- Tooltip
    control:SetHandler(
        "OnMouseEnter", function(self)
            if tooltip then
                ZO_Tooltips_ShowTextTooltip(self, BOTTOM, tooltip)
            end
        end)
    control:SetHandler(
        "OnMouseExit", function(self)
            if tooltip then
                ZO_Tooltips_HideTextTooltip()
            end
        end)

    -- Init values
    control:SetMinMaxStep(0, 100, 1)

    return control
end

-- ==================================================================================================
-- Counter List
local CounterList = {}
function CounterList:New(id, parent)
    local control = CreateControl("$(parent)CounterList" .. id, parent, CT_CONTROL)

    control.lastTextLabel = {}
    control.lastCountLabel = {}
    control.records = {}
    control.labelPool = ZO_ControlPool:New("LabelTemplate", control, "ZoneName")
    control.labelCountPool = ZO_ControlPool:New("LabelTemplate", control, "Count")

    control.AddOrUpdateCounter = function(self, key, text, count)

        if (self.records[key] == nil) then
            local label, labelKey = self.labelPool:AcquireObject()
            local countLabel, countLabelKey = self.labelCountPool:AcquireObject()

            -- TODO: add option to expand upwards!

            if (table.maxn(self.records) == 0) then
                label:SetAnchor(TOPRIGHT, self, TOPLEFT, -10)
                countLabel:SetAnchor(TOPLEFT, self, TOPRIGHT, 10)
            else
                label:SetAnchor(TOPRIGHT, self.lastTextLabel, BOTTOMRIGHT)
                countLabel:SetAnchor(TOPLEFT, self.lastCountLabel, BOTTOMLEFT)
            end

            self.records[key] = {
                label = label,
                labelKey = labelKey,
                count = countLabel,
                countKey = countLabelKey
             }

            self.lastTextLabel = label
            self.lastCountLabel = countLabel
        end

        self.records[key].label:SetText(text)
        self.records[key].count:SetText(count)
    end

    control.RemoveCounter = function(self, key)
        local record = self.records[key]
        if (record == nil) then
            return
        end

        self.labelPool:ReleaseObject(record.labelKey)
        self.labelCountPool:ReleaseObject(record.countKey)
        self.records[key] = nil

        -- Rebuild the anchor chain so the removed row does not leave a gap
        -- and any rows that were anchored to it re-attach correctly.
        self.lastTextLabel = {}
        self.lastCountLabel = {}
        local first = true
        for _, v in pairs(self.records) do
            v.label:ClearAnchors()
            v.count:ClearAnchors()
            if (first) then
                v.label:SetAnchor(TOPRIGHT, self, TOPLEFT, -10)
                v.count:SetAnchor(TOPLEFT, self, TOPRIGHT, 10)
                first = false
            else
                v.label:SetAnchor(TOPRIGHT, self.lastTextLabel, BOTTOMRIGHT)
                v.count:SetAnchor(TOPLEFT, self.lastCountLabel, BOTTOMLEFT)
            end
            self.lastTextLabel = v.label
            self.lastCountLabel = v.count
        end
    end

    control.Clear = function(self)
        self.labelPool:ReleaseAllObjects()
        self.labelCountPool:ReleaseAllObjects()

        for i, v in pairs(self.records) do
            self.records[i] = nil
        end

        self.lastTextLabel = {}
        self.lastCountLabel = {}
    end

    return control
end

-- ==================================================================================================
-- Scrollable report list
-- columns: array of { title = "MapId", width = 60, sortValue = function(item) return item.mapId end }
-- sortValue (optional) makes the header clickable: first click sorts ascending, the next descending.
-- Rows whose sort value is nil always go last.
local ReportList = {}

local SORT_ICON_UP = zo_iconFormatInheritColor("EsoUI/Art/Miscellaneous/list_sortheader_icon_sortup.dds", 16, 16)
local SORT_ICON_DOWN = zo_iconFormatInheritColor("EsoUI/Art/Miscellaneous/list_sortheader_icon_sortdown.dds", 16, 16)

-- Returns a copy of rows ordered by the column's sort value; the given order breaks ties
local function sortRows(rows, col, ascending)
    local sorted, order = {}, {}
    for i, item in ipairs(rows) do
        sorted[i] = item
        order[item] = i
    end

    table.sort(
        sorted,
        function(a, b)
            local va, vb = col.sortValue(a), col.sortValue(b)
            if va ~= vb then
                if va == nil then
                    return false
                end
                if vb == nil then
                    return true
                end
                if ascending then
                    return va < vb
                end
                return va > vb
            end
            return order[a] < order[b]
        end
    )

    return sorted
end

-- rowAction (optional): { label = "X", width = 60, onClick = function(item) end }
-- adds a clickable button at the end of each populated row
function ReportList:New(id, parent, title, columns, visibleRows, rowAction)
    visibleRows = visibleRows or 18

    local ROW_HEIGHT = 28
    local ROW_GAP = 3          -- vertical gap between stacked rows (must match createCells offset)
    local PADDING = 12
    local TITLE_HEIGHT = 26
    local HEADER_GAP = 6       -- gap between the title and the header row
    local ACTION_GAP = 6
    local SCROLLBAR_WIDTH = 8
    local SCROLLBAR_GAP = 6

    local contentWidth = 0
    for _, col in ipairs(columns) do
        contentWidth = contentWidth + col.width
    end

    local actionWidth = rowAction and (ACTION_GAP + rowAction.width) or 0

    -- Vertical geometry of the scrolling area, derived from the real anchor chain so the
    -- window is tall enough to hold every visible row plus its inter-row gap.
    local rowsTop = PADDING + TITLE_HEIGHT + HEADER_GAP + ROW_HEIGHT + ROW_GAP
    local rowsSpan = visibleRows * ROW_HEIGHT + (visibleRows - 1) * ROW_GAP
    local windowHeight = rowsTop + rowsSpan + PADDING
    local windowWidth = PADDING * 2 + contentWidth + actionWidth + SCROLLBAR_GAP + SCROLLBAR_WIDTH

    -- Top-level window so it can be registered with SCENE_MANAGER (mouse mode + ESC handling)
    local control = WINDOW_MANAGER:CreateTopLevelWindow("MapRadarReportList" .. id)
    control:SetDimensions(windowWidth, windowHeight)
    control:SetMouseEnabled(true)
    control:SetMovable(true)
    control:SetClampedToScreen(true)
    control:SetHidden(true)

    local bg = CreateControlFromVirtual("$(parent)BG", control, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(control)

    control.columns = columns
    control.visibleRows = visibleRows
    control.offset = 0
    control.data = {}       -- rows in display order
    control.sourceData = {} -- rows in the order given to SetData
    control.sortColumn = nil
    control.sortAscending = true

    -- Title
    local titleLabel = CreateLabel("$(parent)Title", control, title)
    titleLabel:SetHeight(TITLE_HEIGHT)
    titleLabel:SetAnchor(TOPLEFT, control, TOPLEFT, PADDING, PADDING)
    control.titleLabel = titleLabel

    control.SetTitle = function(self, text)
        self.titleLabel:SetText(text)
    end

    -- Builds a horizontal row of fixed-width cell labels
    local function createCells(name, anchorTo, anchorOffsetY)
        local cells = {}
        local x = PADDING
        for i, col in ipairs(columns) do
            local cell = CreateLabel(name .. "Cell" .. i, control)
            cell:SetDimensions(col.width, ROW_HEIGHT)
            cell:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, x - PADDING, anchorOffsetY or 0)
            cells[i] = cell
            x = x + col.width
        end
        return cells
    end

    -- Header
    local headerCells = createCells("$(parent)Header", titleLabel, HEADER_GAP)
    for i, col in ipairs(columns) do
        headerCells[i]:SetText(col.title)
        headerCells[i]:SetColor(1, 0.85, 0.4, 1)

        if col.sortValue then
            headerCells[i]:SetMouseEnabled(true)
            headerCells[i]:SetHandler(
                "OnMouseUp",
                function(self, button, upInside)
                    if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                        control:SortBy(i)
                    end
                end
            )
        end
    end

    -- Shows the sort direction arrow on the sorted column's header
    control.UpdateHeader = function(self)
        for i, col in ipairs(self.columns) do
            local text = col.title
            if self.sortColumn == i then
                text = text .. " " .. (self.sortAscending and SORT_ICON_UP or SORT_ICON_DOWN)
            end
            headerCells[i]:SetText(text)
        end
    end

    -- Data rows
    control.rows = {}
    control.rowButtons = {}
    local anchorTo = headerCells[1]
    for r = 1, visibleRows do
        control.rows[r] = createCells("$(parent)Row" .. r, anchorTo, ROW_GAP)
        anchorTo = control.rows[r][1]

        if rowAction then
            local btn = CreateControlFromVirtual("$(parent)Row" .. r .. "Action", control, "ZO_DefaultButton")
            btn:SetDimensions(rowAction.width, ROW_HEIGHT)
            btn:SetAnchor(TOPLEFT, control.rows[r][#columns], TOPRIGHT, ACTION_GAP, 0)
            btn:SetText(rowAction.label or "X")
            btn:SetHidden(true)
            control.rowButtons[r] = btn
        end
    end

    -- Scrollbar (track + draggable-looking thumb) pinned to the right edge, spanning the rows
    local scrollTrack = CreateControl("MapRadarReportList" .. id .. "ScrollTrack", control, CT_TEXTURE)
    scrollTrack:SetColor(0, 0, 0, 0.4)
    scrollTrack:SetDimensions(SCROLLBAR_WIDTH, rowsSpan)
    scrollTrack:SetAnchor(TOPRIGHT, control, TOPRIGHT, -PADDING, rowsTop)
    control.scrollTrack = scrollTrack

    local scrollThumb = CreateControl("MapRadarReportList" .. id .. "ScrollThumb", control, CT_TEXTURE)
    scrollThumb:SetColor(0.85, 0.85, 0.85, 0.85)
    scrollThumb:SetWidth(SCROLLBAR_WIDTH)
    scrollThumb:SetAnchor(TOPRIGHT, scrollTrack, TOPRIGHT, 0, 0)
    control.scrollThumb = scrollThumb

    control.UpdateScrollbar = function(self)
        local total = #self.data
        if total <= self.visibleRows then
            self.scrollTrack:SetHidden(true)
            self.scrollThumb:SetHidden(true)
            return
        end

        self.scrollTrack:SetHidden(false)
        self.scrollThumb:SetHidden(false)

        local thumbHeight = math.max(20, rowsSpan * self.visibleRows / total)
        local maxOffset = total - self.visibleRows
        local frac = maxOffset > 0 and (self.offset / maxOffset) or 0

        self.scrollThumb:SetHeight(thumbHeight)
        self.scrollThumb:ClearAnchors()
        self.scrollThumb:SetAnchor(TOPRIGHT, self.scrollTrack, TOPRIGHT, 0, (rowsSpan - thumbHeight) * frac)
    end

    control.Render = function(self)
        local maxOffset = math.max(0, #self.data - self.visibleRows)
        self.offset = zo_clamp(self.offset, 0, maxOffset)

        for r = 1, self.visibleRows do
            local rowCells = self.rows[r]
            local item = self.data[self.offset + r]

            for i = 1, #self.columns do
                if item then
                    local color = item.color or {1, 1, 1}
                    rowCells[i]:SetText(item.values[i] or "")
                    rowCells[i]:SetColor(color[1], color[2], color[3], 1)
                else
                    rowCells[i]:SetText("")
                end
            end

            local btn = self.rowButtons[r]
            if btn then
                if item then
                    btn:SetHidden(false)
                    btn:SetHandler(
                        "OnClicked",
                        function()
                            rowAction.onClick(item)
                        end
                    )
                else
                    btn:SetHidden(true)
                    btn:SetHandler("OnClicked", nil)
                end
            end
        end

        self:UpdateScrollbar()
    end

    -- The chosen sort is kept, so refreshed data keeps the order picked in the header;
    -- keepOffset also keeps the scroll position (live updates)
    control.SetData = function(self, data, keepOffset)
        self.sourceData = data or {}
        if not keepOffset then
            self.offset = 0
        end
        self:ApplySort()
    end

    control.ApplySort = function(self)
        local col = self.columns[self.sortColumn]
        self.data = col and sortRows(self.sourceData, col, self.sortAscending) or self.sourceData
        self:UpdateHeader()
        self:Render()
    end

    -- Clicking the sorted column again flips the direction; another column starts ascending
    control.SortBy = function(self, index)
        if self.sortColumn == index then
            self.sortAscending = not self.sortAscending
        else
            self.sortColumn = index
            self.sortAscending = true
        end
        self.offset = 0
        self:ApplySort()
    end

    control.Clear = function(self)
        self:SetData({})
    end

    control:SetHandler("OnMouseWheel", function(self, delta)
        self.offset = self.offset - delta -- wheel up scrolls towards the top
        self:Render()
    end)

    return control
end

-- ==================================================================================================
-- namespace to export class to public
MapRadarCommon = {
    -- simple constructor methods
    CreateLabel = CreateLabel,
    CreateCheckBox = CreateCheckBox,
    CreateToggle = CreateToggle,
    CreateSlider = CreateSlider,

    -- components
    LabelStack = LabelStack,
    DataForm = DataForm,
    Debouncer = Debouncer,
    CounterList = CounterList,
    ReportList = ReportList
 }

-- Just event to load some test demo
--[[
EVENT_MANAGER:RegisterForEvent(
    "MapRadar", EVENT_PLAYER_ACTIVATED, function()

    end)
]]
