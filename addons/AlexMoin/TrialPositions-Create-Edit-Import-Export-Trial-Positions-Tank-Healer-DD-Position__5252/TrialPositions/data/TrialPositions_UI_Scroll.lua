-- Shared native scroll surface and viewport-only control pool.
-- The full layout contains data/anchor records, not ESO controls.
local TP = TrialPositions
local VirtualList = {}
VirtualList.__index = VirtualList
local OVERSCAN = 62

local function markPress(control)
    control.tpVirtualPressed = true
    control.tpVirtualCancelledPress = nil
end

local function finishPress(control, ...)
    local cancelled = control.tpVirtualCancelledPress
    control.tpVirtualPressed = nil
    control.tpVirtualCancelledPress = nil
    local action = control.tpVirtualMouseUp
    if not cancelled and action then action(control, ...) end
end

-- A scroll surface can be the root list or an embedded gallery in the same window.
function VirtualList.New(window, surface, onRelease, afterChange)
    surface = surface or window
    local list = setmetatable({window = window, surface = surface, rows = {}, active = {},
        pools = {}, onRelease = onRelease, afterChange = afterChange}, VirtualList)
    -- Preserve the native scroll container's own handler.
    ZO_PostHookHandler(surface.scrollArea, "OnScrollOffsetChanged", function()
        list:RefreshVisible()
    end)
    return list
end

function VirtualList:ObserveOuter(surface)
    self.outerSurface = surface
    if not surface.virtualChildren then
        surface.virtualChildren = {}
        ZO_PostHookHandler(surface.scrollArea, "OnScrollOffsetChanged", function()
            for _, child in ipairs(surface.virtualChildren) do child:RefreshVisible() end
        end)
    end
    surface.virtualChildren[#surface.virtualChildren + 1] = self
end

function VirtualList:AcquireListControl(parent, controlType, poolKey)
    if parent ~= self.surface.scrollChild then
        error("TrialPositions virtual control must belong to its own scroll surface")
    end
    local pool = self.pools[poolKey]
    if not pool then
        pool = {controlType = controlType, free = {}}
        self.pools[poolKey] = pool
    elseif pool.controlType ~= controlType then
        error("TrialPositions virtual list pool type mismatch: " .. tostring(poolKey))
    end
    local control = table.remove(pool.free) or WINDOW_MANAGER:CreateControl(nil, parent, controlType)
    TP.UI:PrepareListControlForReuse(control, controlType)
    -- Pooled controls may have cached layout coordinates from a prior binding.
    control.tpPositionParent = nil
    self.acquired[#self.acquired + 1] = {control = control, key = poolKey, controlType = controlType}
    return control
end

function VirtualList:ReleaseRow(index)
    local record = self.active[index]
    local row = self.rows[index]
    if self.onRelease then self.onRelease(row, record) end
    for _, item in ipairs(record) do
        local control = item.control
        control:SetHidden(true)
        if item.controlType == CT_BUTTON then
            -- A press that began on an old assignment must not act on a recycled row.
            if control.tpVirtualPressed then control.tpVirtualCancelledPress = true end
            control.tpVirtualPressed = nil
            control.tpDialogAction = nil
            control.tpAppearanceAction = nil
            if control.tpDialogHandlers or control.tpAppearanceHandlers then
                control:SetHandler("OnMouseUp", control.tpVirtualMouseUp)
            else
                control:SetHandler("OnMouseUp", nil)
                control:SetHandler("OnMouseEnter", nil)
                control:SetHandler("OnMouseExit", nil)
                control.tpBinding = nil
            end
            control.tpVirtualMouseUp = nil
        elseif control.tpBinding then
            -- Keep the existing position handlers, but not references to old data.
            control.tpBinding = {}
        end
        local free = self.pools[item.key].free
        free[#free + 1] = control
    end
    self.active[index] = nil
end

function VirtualList:ReleaseAll()
    TP.UI:HideThemedMenuForParent(self.window)
    for index in pairs(self.active) do self:ReleaseRow(index) end
    self.first, self.last = nil, nil
end

-- Find the first item intersecting the buffered viewport in O(log n).
local function firstVisible(rows, top)
    local left, right = 1, #rows + 1
    while left < right do
        local middle = math.floor((left + right) / 2)
        local row = rows[middle]
        if row.tpScrollAnchorY + row.tpScrollAnchorHeight <= top then
            left = middle + 1
        else
            right = middle
        end
    end
    return left
end

function VirtualList:RefreshVisible()
    if self.rebuilding or self.window:IsHidden() or not self.bind then return end
    local _, offset = self.surface.scrollArea:GetScrollOffsets()
    offset = math.max(0, tonumber(offset) or 0)
    -- A floating context menu cannot track a scrolling or recycled anchor.
    if offset ~= self.offset and TP.UI.themedMenuParent == self.window then
        TP.UI:HideThemedMenuForParent(self.window)
    end
    self.offset = offset
    local visibleTop, visibleBottom = 0, self.surface.scrollViewport:GetHeight()
    if self.outerSurface then
        local y = self.surface.outerY
        if not y then return end
        local _, outerOffset = self.outerSurface.scrollArea:GetScrollOffsets()
        outerOffset = math.max(0, tonumber(outerOffset) or 0)
        if outerOffset ~= self.outerOffset and TP.UI.themedMenuParent == self.window then
            TP.UI:HideThemedMenuForParent(self.window)
        end
        self.outerOffset = outerOffset
        visibleTop = math.max(0, outerOffset - y)
        visibleBottom = math.min(visibleBottom,
            outerOffset + self.outerSurface.scrollViewport:GetHeight() - y)
        if visibleBottom <= visibleTop then
            if self.first then self:ReleaseAll() end
            return
        end
    end
    local top = offset + visibleTop - OVERSCAN
    local bottom = offset + visibleBottom + OVERSCAN
    local first = firstVisible(self.rows, top)
    local last = first - 1
    while self.rows[last + 1] and self.rows[last + 1].tpScrollAnchorY < bottom do
        last = last + 1
    end
    if first == self.first and last == self.last then return end

    for index in pairs(self.active) do
        if index < first or index > last then self:ReleaseRow(index) end
    end

    for index = first, last do
        if not self.active[index] then
            local acquired = {}
            self.acquired = acquired
            self.bind(self.rows[index], self)
            self.acquired = nil
            for _, item in ipairs(acquired) do
                if item.controlType == CT_BUTTON then
                    local control = item.control
                    control.tpVirtualMouseUp = control:GetHandler("OnMouseUp")
                    control:SetHandler("OnMouseDown", markPress)
                    control:SetHandler("OnMouseUp", finishPress)
                end
            end
            self.active[index] = acquired
        end
    end
    self.first, self.last = first, last
    if self.afterChange then self.afterChange(self) end
end

function VirtualList.AddRow(rows, row, key, y, height)
    row.tpScrollAnchorKey, row.tpScrollAnchorY, row.tpScrollAnchorHeight = key, y, height
    rows[#rows + 1] = row
    return row
end

function VirtualList:Capture()
    return TP.UI:CaptureSemanticScrollState(self.surface.scrollArea, self.rows)
end

-- SetRows also supports a virtual subset embedded among stable interactive rows.
function VirtualList:SetRows(rows, bind)
    self:ReleaseAll()
    self.rows, self.bind = rows, bind
end

function VirtualList:SetLayout(rows, contentWidth, contentHeight, state, bind)
    self.rebuilding = true
    state = state or self:Capture()
    self:SetRows(rows, bind)
    local surface = self.surface
    surface.contentHeight = contentHeight
    if surface.scrollChild:GetWidth() ~= contentWidth or surface.scrollChild:GetHeight() ~= contentHeight then
        surface.scrollChild:SetDimensions(contentWidth, contentHeight)
    end
    TP.UI:RestoreSemanticScrollState(surface.scrollViewport, surface.scrollArea, rows, state)
    TP.UI:HideScrollDecorationsFor(surface.scrollViewport, surface.scrollArea)
    self.rebuilding = false
    self:RefreshVisible()
end

-- Single native construction path. Keep each root and logical owner unchanged.
function TP.UI:EnsureScrollSurface(surface, name, parent, x, y, width, height)
    if not surface.scrollViewport then
        local viewport = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_ScrollContainer")
        if not viewport then return false end
        ZO_Scroll_Initialize(viewport)
        local area = viewport:GetNamedChild("Scroll")
        local child = area and (area:GetNamedChild("ScrollChild") or area:GetNamedChild("Child"))
            or viewport:GetNamedChild("ScrollChild")
        if not area and child then area = child:GetParent() end
        if not area or not child then viewport:SetHidden(true); return false end
        if child:GetParent() ~= area then child:SetParent(area) end
        child:ClearAnchors()
        child:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 0)
        surface.scrollViewport, surface.scrollArea, surface.scrollChild = viewport, area, child
    end
    local viewport = surface.scrollViewport
    viewport:ClearAnchors()
    viewport:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    viewport:SetDimensions(width, height)
    viewport:SetHidden(false)
    self:ExpandScrollArea(viewport, surface.scrollArea)
    surface.scrollChild:SetDimensions(width, height)
    return true
end

TP.VirtualList = VirtualList
