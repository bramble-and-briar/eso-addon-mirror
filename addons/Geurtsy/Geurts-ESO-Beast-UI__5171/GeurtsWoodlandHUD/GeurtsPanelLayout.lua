local hud = GeurtsWoodlandHUD
local trace = GeurtsESOBeastLog.For("HUD", "Layout")
hud.panelLayout = {}
-- Older separately installed Minimap releases still read this export.
GeurtsWoodlandPanelLayout = hud.panelLayout
local layout = hud.panelLayout
local NAME = "GeurtsWoodlandPanelLayout"

function layout:Bind(control, target)
    control:SetMouseEnabled(true)
    if not self.targets[control] then self.surfaces[#self.surfaces + 1] = control end
    self.targets[control] = target
end

function layout:IsLocked()
    return self.settings and (self.settings.lockHudLayout or self.settings.enabled and self.settings.geurtsyMode)
end

function layout:PanelGap()
    local settings = self.settings
    return settings and (settings.enabled and settings.geurtsyMode and 2 or settings.playerSectionGap) or 12
end

function layout:ModeScale()
    local settings = self.settings
    return settings and settings.enabled and settings.geurtsyMode and settings.geurtsyScale / 100 or 1
end

function layout:Scale(key)
    local scales = self.settings and self.settings.panelScales
    return scales and scales[key] or 1
end

function layout:EnableResize(target, key, redraw)
    target.sizeKey = key
    target.resize = function(scale)
        self.settings.panelScales[key] = scale
        redraw()
    end
    return target
end

function layout:AddCorners(control)
    for _, corner in ipairs({
        {TOPLEFT, -1, -1}, {TOPRIGHT, 1, -1}, {BOTTOMLEFT, -1, 1}, {BOTTOMRIGHT, 1, 1},
    }) do
        local point, x, y = unpack(corner)
        local grip = WINDOW_MANAGER:CreateControl(nil, control, CT_CONTROL)
        grip:SetDimensions(13, 13)
        grip:SetAnchor(point, control, point)
        grip:SetDrawLayer(DL_OVERLAY)
        grip:SetMouseEnabled(true)
        self.corners[grip] = {x = x, y = y}
        local cursor = x == y and MOUSE_CURSOR_RESIZE_NWSE or MOUSE_CURSOR_RESIZE_NESW
        grip:SetHandler("OnMouseEnter", function()
            if not self:IsLocked() then WINDOW_MANAGER:SetMouseCursor(cursor) end
        end)
        local function RestoreCursor()
            if not self.drag then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
        end
        grip:SetHandler("OnMouseExit", RestoreCursor)
        grip:SetHandler("OnEffectivelyHidden", RestoreCursor)
    end
end

local function Bounds(control)
    return {left = control:GetLeft(), top = control:GetTop(), right = control:GetRight(), bottom = control:GetBottom()}
end

local function Merge(a, b)
    if not a then return b end
    return {left = math.min(a.left, b.left), top = math.min(a.top, b.top),
        right = math.max(a.right, b.right), bottom = math.max(a.bottom, b.bottom)}
end

local function IsValid(left, top, width, height, occupied, gap)
    local right, bottom = left + width, top + height
    for _, box in ipairs(occupied) do
        if left < box.right + gap and right + gap > box.left
            and top < box.bottom + gap and bottom + gap > box.top then return false end
    end
    return true
end

local function AddCandidate(candidates, seen, value)
    if seen[value] then return end
    seen[value] = true
    candidates[#candidates + 1] = value
end

function layout.FindSpace(rect, viewport, occupied, gap)
    local width, height = rect.right - rect.left, rect.bottom - rect.top
    local limitX, limitY = viewport.right - width, viewport.bottom - height
    if limitX < viewport.left or limitY < viewport.top then return end
    local function Clamp(x, low, high) return math.max(low, math.min(high, x)) end
    local x = Clamp(rect.left, viewport.left, limitX)
    local y = Clamp(rect.top, viewport.top, limitY)
    if IsValid(x, y, width, height, occupied, gap) then return x, y end

    local xs, ys = {x}, {y}
    local seenX, seenY = {[x] = true}, {[y] = true}
    AddCandidate(xs, seenX, viewport.left)
    AddCandidate(xs, seenX, limitX)
    AddCandidate(ys, seenY, viewport.top)
    AddCandidate(ys, seenY, limitY)
    for _, box in ipairs(occupied) do
        AddCandidate(xs, seenX, Clamp(box.left - gap - width, viewport.left, limitX))
        AddCandidate(xs, seenX, Clamp(box.right + gap, viewport.left, limitX))
        AddCandidate(ys, seenY, Clamp(box.top - gap - height, viewport.top, limitY))
        AddCandidate(ys, seenY, Clamp(box.bottom + gap, viewport.top, limitY))
    end

    local bestX, bestY, distance
    for column, left in ipairs(xs) do
        local horizontalDistance = (left - x)^2
        -- The first pair is the preferred position, checked above.
        for row = column == 1 and 2 or 1, #ys do
            local top = ys[row]
            local candidateDistance = horizontalDistance + (top - y)^2
            if (not distance or candidateDistance < distance) and IsValid(left, top, width, height, occupied, gap) then
                bestX, bestY, distance = left, top, candidateDistance
            end
        end
    end
    return bestX, bestY
end

function layout:VisibleTargets()
    local targets, surfaces = {}, {}
    for _, control in ipairs(self.surfaces) do
        if not control:IsControlHidden() then
            local target = self.targets[control]
            if type(target) == "function" then target = target() end
            if target then
                if not surfaces[target] then
                    surfaces[target] = {}
                    targets[#targets + 1] = target
                end
                surfaces[target][#surfaces[target] + 1] = control
            end
        end
    end
    return targets, surfaces
end

function layout.MeasureControls(surfaces)
    local rect
    for _, control in ipairs(surfaces) do
        if not control:IsControlHidden() then rect = Merge(rect, Bounds(control)) end
    end
    return rect
end

function layout:Measure(target, surfaces)
    if target.measure then return target.measure() end
    return self.MeasureControls(surfaces)
end

function layout:MinimapBounds()
    local minimap = _G.GeurtsESOBeastMinimapWindow
    if minimap and not minimap:IsControlHidden() then return Bounds(minimap) end
end

function layout:PlaceDrag(target, surface, dx, dy)
    local targets, surfaces = self:VisibleTargets()
    local rect = self:Measure(target, surfaces[target] or {surface}) or Bounds(surface)
    local occupied = {}
    if self.settings.autoArrangeHud then
        occupied[1] = self:MinimapBounds()
        for _, other in ipairs(targets) do
            if other ~= target and other ~= target.related and other.related ~= target then
                local box = self:Measure(other, surfaces[other])
                if box then occupied[#occupied + 1] = box end
            end
        end
    end
    local candidate = {left = rect.left + dx, top = rect.top + dy, right = rect.right + dx, bottom = rect.bottom + dy}
    local x, y = self.FindSpace(candidate, Bounds(self.root), occupied, self:PanelGap())
    if not x then return false end
    if math.abs(x - rect.left) > 0.1 or math.abs(y - rect.top) > 0.1 then
        target.move(x - rect.left, y - rect.top)
    end
    return true
end

function layout:Arrange(lastTarget)
    if self.settings.enabled and self.settings.geurtsyMode or not self.settings.autoArrangeHud
        or self.arranging or self.root:IsControlHidden() then return end
    self.arranging = true
    local targets, surfaces = self:VisibleTargets()
    local viewport, occupied = Bounds(self.root), {self:MinimapBounds()}

    local function Place(target)
        local rect = self:Measure(target, surfaces[target])
        if not rect or rect.right <= rect.left or rect.bottom <= rect.top then return end
        local x, y = self.FindSpace(rect, viewport, occupied, self:PanelGap())
        if x and (math.abs(x - rect.left) > 0.1 or math.abs(y - rect.top) > 0.1) then
            target.move(x - rect.left, y - rect.top)
            rect = self:Measure(target, surfaces[target])
        end
        if rect then occupied[#occupied + 1] = rect end
    end

    local preferred = self.resetPriority
    if preferred and preferred ~= lastTarget and surfaces[preferred] then Place(preferred) end
    for _, target in ipairs(targets) do
        if target ~= lastTarget and target ~= preferred then Place(target) end
    end
    if lastTarget and surfaces[lastTarget] then Place(lastTarget) end
    self.arranging = false
end

function layout:PositionTarget(control, key, redraw, moveTo)
    moveTo = moveTo or function(position)
        self.settings[key] = position
        redraw()
    end
    return {
        control = control,
        move = function(dx, dy)
            moveTo({
                x = control:GetLeft() - self.root:GetLeft() + dx,
                y = control:GetTop() - self.root:GetTop() + dy,
            })
        end,
        reset = function()
            local position = self.defaults[key]
            self.settings[key] = position and {x = position.x, y = position.y} or nil
            redraw()
        end,
    }
end

function layout:OffsetTarget(control, keys, redraw, parent, parentLayout)
    return {
        control = control,
        move = function(dx, dy)
            local scale = parent and parent:GetScale() or 1
            local widthRatio = parentLayout and parentLayout.widthRatio or 1
            local settings = self.settings
            settings[keys.x] = settings[keys.x] + dx / (scale * widthRatio)
            settings[keys.y] = settings[keys.y] + dy / scale
            redraw()
        end,
        reset = function()
            self.settings[keys.x] = keys.defaultX or self.defaults[keys.x] or 0
            self.settings[keys.y] = keys.defaultY or self.defaults[keys.y] or 0
            redraw()
        end,
    }
end

function layout:FindTarget(control, rightClick)
    local blocked = false
    local corner = self.corners[control]
    while control do
        if rightClick and control.geurtsHandlesRightClick then return end
        local target = self.targets[control]
        if target then
            if type(target) == "function" then target = target() end
            return target, control, blocked, corner
        end
        local kind = control:GetType()
        blocked = blocked or kind == CT_BUTTON or kind == CT_SLIDER or kind == CT_EDITBOX
            or control:IsHandlerSet("OnMouseDown") or control:IsHandlerSet("OnMouseUp") or control:IsHandlerSet("OnClicked")
        control = control:GetParent()
    end
end

function layout:CloseMenu()
    self.menu:SetHidden(true)
    self.resetTarget = nil
    self.menuPressed = false
end

function layout:ShowMenu(target)
    trace.Event("panel-menu", target.key)
    local x, y = GetUIMousePosition()
    local left, top, right, bottom = self.root:GetScreenRect()
    x = (x - left) * self.root:GetWidth() / (right - left)
    y = (y - top) * self.root:GetHeight() / (bottom - top)
    self.resetTarget = target
    self.menuPressed = false
    self.menu:ClearAnchors()
    self.menu:SetAnchor(TOPLEFT, self.root, TOPLEFT, x, y)
    self.menu:SetHidden(false)
end

function layout:ResetTarget(target, positionOnly)
    trace.Event("reset-panel", target.key, "position-only", positionOnly)
    self.resetPriority = target
    if not positionOnly then
        if target.resize then target.resize(self.defaults.panelScales and self.defaults.panelScales[target.sizeKey] or 1) end
        if target.resetSize then target.resetSize() end
    end
    target.reset()
    self:Arrange()
end

local function IsPointerInside(control)
    local x, y = GetUIMousePosition()
    local left, top, right, bottom = control:GetScreenRect()
    return x >= left and x <= right and y >= top and y <= bottom
end

function layout:Move()
    local drag = self.drag
    if drag.bounds:IsControlHidden() then self:FinishDrag(false) return end
    local mouseX, mouseY = GetUIMousePosition()
    local dx, dy = (mouseX - drag.x) / drag.scaleX, (mouseY - drag.y) / drag.scaleY
    if not drag.moved and math.abs(dx) < 3 and math.abs(dy) < 3 then return end
    drag.moved = true
    if self.resetPriority == drag.target then self.resetPriority = nil end
    drag.x, drag.y = mouseX, mouseY

    local root, bounds = self.root, drag.bounds
    local width, height = bounds:GetRight() - bounds:GetLeft(), bounds:GetBottom() - bounds:GetTop()
    if not drag.corner then
        if width < root:GetWidth() then dx = math.max(root:GetLeft() - bounds:GetLeft(), math.min(dx, root:GetRight() - bounds:GetRight())) end
        if height < root:GetHeight() then dy = math.max(root:GetTop() - bounds:GetTop(), math.min(dy, root:GetBottom() - bounds:GetBottom())) end
    end
    if dx ~= 0 or dy ~= 0 then
        if drag.corner then
            local before = Bounds(bounds)
            local restore
            if drag.target.resizeHeight and math.abs(dy) >= math.abs(dx) then
                restore = drag.target.resizeHeight(dy * drag.corner.y)
                if not restore then return end
            else
                local size = math.abs(dx) / math.max(1, width) > math.abs(dy) / math.max(1, height)
                    and dx * drag.corner.x / math.max(1, width) or dy * drag.corner.y / math.max(1, height)
                local current = self:Scale(drag.target.sizeKey)
                local nextScale = math.max(0.65, math.min(1.75, current * (1 + size)))
                if nextScale == current then return end
                drag.target.resize(nextScale)
                restore = function() drag.target.resize(current) end
            end
            local after = Bounds(bounds)
            local x = drag.corner.x < 0 and before.right - after.right or before.left - after.left
            local y = drag.corner.y < 0 and before.bottom - after.bottom or before.top - after.top
            if not self:PlaceDrag(drag.target, bounds, x, y) then restore() end
        else
            self:PlaceDrag(drag.target, bounds, dx, dy)
        end
        self:Arrange(drag.target)
    end
end

function layout:FinishDrag(commit)
    if self.drag then trace.Event("drag-finished", "commit", commit) end
    if not self.drag then return end
    if commit then self:Move() end
    self.drag = nil
    WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
end

function layout:StartDrag(target, surface, corner)
    if self:IsLocked() then return end
    trace.Event("drag-started", target.key, "resize", corner ~= nil)
    self:FinishDrag(false)
    local left, top, right, bottom = self.root:GetScreenRect()
    local scaleX, scaleY = (right - left) / self.root:GetWidth(), (bottom - top) / self.root:GetHeight()
    if not (scaleX > 0 and scaleY > 0) then return end
    local x, y = GetUIMousePosition()
    local bounds = corner and surface or (target.control:IsControlHidden() and surface or target.control)
    self.drag = {target = target, bounds = bounds, x = x, y = y, scaleX = scaleX, scaleY = scaleY, corner = corner}
    EVENT_MANAGER:RegisterForUpdate(NAME, 16, function() self:Move() end)
end

function layout:Initialize(root, settings, style, defaults)
    self.root, self.settings, self.targets, self.surfaces, self.corners = root, settings, {}, {}, {}
    self.defaults = defaults or {}
    self.settings.panelScales = self.settings.panelScales or {}
    local colors = style.colors
    local menu = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "ResetMenu")
    self.menu = menu
    menu:SetDimensions(154, 34)
    menu:SetDrawTier(DT_HIGH)
    menu:SetDrawLayer(DL_OVERLAY)
    menu:SetClampedToScreen(true)
    menu:SetMouseEnabled(true)
    menu:SetHidden(true)
    local backdrop = style.Backdrop(menu, 154, 34, 0, 0, colors.panel, colors.border)
    style.RoundPanel(backdrop, 5, false)
    local function ResetSelectedTarget()
        local target = self.resetTarget
        self:CloseMenu()
        if target then self:ResetTarget(target) end
    end
    local reset, label = style.Button(menu, 142, 24, 6, 5, ResetSelectedTarget, {rounded = true, stretch = true})
    label:SetText("Reset layout")

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GLOBAL_MOUSE_DOWN, function(_, button)
        if self.resetTarget and IsPointerInside(menu) then
            self.menuPressed = button == MOUSE_BUTTON_INDEX_LEFT and IsPointerInside(reset)
            return
        end
        self:CloseMenu()
        if self:IsLocked() or root:IsControlHidden() or (IsGameCameraActive() and not IsGameCameraUIModeActive()) then return end
        if button == MOUSE_BUTTON_INDEX_LEFT then
            local target, surface, blocked, corner = self:FindTarget(WINDOW_MANAGER:GetMouseOverControl())
            if target and corner and target.resize then
                self:StartDrag(target, surface, corner)
            elseif target and not blocked then
                self:StartDrag(target, surface)
            end
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GLOBAL_MOUSE_UP, function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self:FinishDrag(true)
            if self.menuPressed and IsPointerInside(reset) then ResetSelectedTarget() end
            self.menuPressed = false
        end
        if self:IsLocked() or button ~= MOUSE_BUTTON_INDEX_RIGHT or root:IsControlHidden()
            or (IsGameCameraActive() and not IsGameCameraUIModeActive())
            or (self.resetTarget and IsPointerInside(menu)) then return end
        local target = self:FindTarget(WINDOW_MANAGER:GetMouseOverControl(), true)
        if target then self:ShowMenu(target) end
    end)
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastMinimapLayoutChanged", function()
        self:Arrange(self.drag and self.drag.target)
    end)
    root:SetHandler("OnEffectivelyHidden", function()
        self:FinishDrag(false)
        self:CloseMenu()
    end, NAME)
end
