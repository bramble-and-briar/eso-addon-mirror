local hud = GeurtsWoodlandHUD
hud.modeLayout = {}

local editor = hud.modeLayout
local NAME = "GeurtsWoodlandModeLayout"
local gamePanels = {buffs = true, quickslots = true, abilities = true, attributes = true}

function editor:Initialize(root, settings, button, refresh)
    self.root, self.refresh = root, refresh
    self.settings = settings
    self.saved = settings.geurtsyLayout or {}
    for _, key in ipairs({"sizes", "exploration", "combat", "hidden"}) do self.saved[key] = self.saved[key] or {} end
    self:Save()
    self.handles, self.panels = {}, {}
    self.overlay = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    self.overlay:SetAnchorFill(root)
    self.overlay:SetDrawTier(DT_HIGH)
    self.overlay:SetDrawLevel(100)
    self.overlay:SetHidden(true)
    self.overlay:SetHandler("OnUpdate", function() self:Drag() end)
    self.overlay:SetHandler("OnEffectivelyHidden", function() self:FinishDrag() end)
    self.makeButton = button
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GLOBAL_MOUSE_UP, function(_, mouseButton)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and self.drag then
            self:Drag(true)
            self:FinishDrag()
        end
    end)
end

function editor:Save()
    self.settings.geurtsyLayout = self.saved
end

function editor:Get(key, horizontal, fallback)
    local value = self.saved and self.saved.sizes[key]
    if not value then return fallback end
    return value * (horizontal and self.root:GetWidth() or self.root:GetHeight())
end

function editor:Set(key, horizontal, size)
    local viewport = horizontal and self.root:GetWidth() or self.root:GetHeight()
    if viewport > 0 then
        self.saved.sizes[key] = math.max(0, size) / viewport
        self:Save()
    end
end

function editor:Profile(combat)
    return combat and self.saved.combat or self.saved.exploration
end

function editor:ProfileValue(combat, key, fallback)
    local values = self:Profile(combat)
    local value = values[key] or self.settings[key]
    if value == nil and fallback then return values[fallback] or self.settings[fallback] end
    return value
end

function editor:SetProfileValue(combat, key, value)
    self:Profile(combat)[key] = value
    self:Save()
end

function editor:ProfileDimension(combat, key, horizontal, fallback)
    local fraction = self:Profile(combat)[key]
    if not fraction then return fallback end
    return fraction * (horizontal and self.root:GetWidth() or self.root:GetHeight())
end

function editor:SetProfileDimension(combat, key, horizontal, size)
    local viewport = horizontal and self.root:GetWidth() or self.root:GetHeight()
    if viewport > 0 then self:SetProfileValue(combat, key, size / viewport) end
end

function editor:IsHidden(key, combat)
    if not self.saved then return false end
    if gamePanels[key] then return self:Profile(combat)["hide_" .. key] == true end
    return self.saved.hidden[key] == true
end

function editor:TogglePanel(key)
    local hidden = not self:IsHidden(key, self.preview) or nil
    if gamePanels[key] then
        self:Profile(self.preview)["hide_" .. key] = hidden
    else
        self.saved.hidden[key] = hidden
    end
    self:Save()
    self.refresh()
    self:UpdateHandles()
end

function editor:CreateToolbar(toggle, preview)
    local style = {stretch = true}
    local toolbar = WINDOW_MANAGER:CreateControl(nil, self.overlay, CT_CONTROL)
    toolbar:SetDimensions(304, 30)
    toolbar:SetAnchor(TOP, self.root, CENTER, 0, -120)
    local data = {}
    data.done, data.doneLabel = self.makeButton(toolbar, 70, 26, 0, 0, toggle, style)
    data.doneLabel:SetText("Done")
    data.preview, data.previewLabel = self.makeButton(toolbar, 120, 26, 72, 0, preview, style)
    data.panels, data.panelsLabel = self.makeButton(toolbar, 110, 26, 194, 0, function()
        data.list:SetHidden(not data.list:IsHidden())
    end, style)
    data.panelsLabel:SetText("Panel visibility")
    data.list = WINDOW_MANAGER:CreateControl(nil, toolbar, CT_CONTROL)
    data.list:SetDimensions(304, 1)
    data.list:SetAnchor(TOPLEFT, toolbar, BOTTOMLEFT, 0, 0)
    data.list:SetHidden(true)
    self.toolbar = data
end

function editor:RegisterPanel(key, title, target)
    local function Toggle() self:TogglePanel(key) end
    local index = #self.panels
    local panel = {key = key, title = title, target = target}
    panel.menu, panel.menuLabel = self.makeButton(self.toolbar.list, 151, 22,
        (index % 2) * 153, math.floor(index / 2) * 24, Toggle, {stretch = true})
    self.toolbar.list:SetHeight(math.floor(index / 2) * 24 + 22)
    panel.hide, panel.hideLabel = self.makeButton(self.overlay, 34, 17, 0, 0, Toggle, {stretch = true})
    panel.hideLabel:SetText("Hide")
    panel.hide:SetHidden(true)
    self.panels[index + 1] = panel
end

function editor:SetActive(active, combat)
    self:FinishDrag()
    self.active, self.preview = active, combat == true
    self.toolbar.list:SetHidden(true)
    self.overlay:SetHidden(not active)
end

function editor:SwitchPreview()
    self:FinishDrag()
    self.preview = not self.preview
end

function editor:RightHeights(height, defaultMap, expanded)
    local minimum = math.min(90, height / 3)
    local map = math.max(minimum, math.min(height - 2 * minimum, self:Get("minimapHeight", false, defaultMap)))
    local logDefault = (height - map) * (expanded == "journal" and 0.25 or 0.75)
    local log = math.max(minimum, math.min(height - map - minimum, self:Get("lootHeight", false, logDefault)))
    return log, height - log - map, map
end

function editor:PanelExtent(panel, horizontal)
    local left, top, right, bottom = self.root:GetScreenRect()
    local span = horizontal and right - left or bottom - top
    if span <= 0 then return 0, 0 end
    local unitsPerPixel = (horizontal and self.root:GetWidth() or self.root:GetHeight()) / span
    left, top, right, bottom = panel:GetScreenRect()
    return (horizontal and right - left or bottom - top) * unitsPerPixel, unitsPerPixel
end

function editor:Bind(target, point, horizontal, direction, title, read, write, centered, offset)
    local button, label = self.makeButton(self.overlay, 22, 18, 0, 0, function() end, {stretch = true})
    label:SetText(horizontal and "W" or "H")
    button:SetHidden(true)
    button:SetHandler("OnMouseEnter", function(control) ZO_Tooltips_ShowTextTooltip(control, BOTTOM, title) end)
    button:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    button:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip)
    button:SetHandler("OnMouseDown", function(_, mouseButton)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not self.active then return end
        local panel = target()
        if not panel then return end
        local x, y = GetUIMousePosition()
        local size, unitsPerPixel = self:PanelExtent(panel, horizontal)
        if size <= 0 then return end
        local symmetric = centered == true or type(centered) == "function" and centered()
        local position = horizontal and x or y
        self.drag = {horizontal = horizontal, start = position, position = position, size = size,
            direction = direction * unitsPerPixel * (symmetric and 2 or 1), value = read and read(size) or size, write = write}
        self.nextDrag = 0
    end)
    local x = offset or (point == RIGHT and -12 or point == LEFT and 12 or 0)
    local y = point == TOP and 9 or (point == BOTTOM or point == BOTTOMRIGHT) and -9 or 0
    self.handles[#self.handles + 1] = {button = button, target = target, point = point, x = x, y = y}
end

function editor:FinishDrag()
    if not self.drag then return end
    self.drag = nil
    self:Save()
end

function editor:Drag(force)
    if not self.drag or not self.active then return end
    local now = GetFrameTimeMilliseconds()
    if not force and now < self.nextDrag then return end
    local drag = self.drag
    local x, y = GetUIMousePosition()
    local position = drag.horizontal and x or y
    if position ~= drag.position then
        drag.position = position
        self.nextDrag = now + 25
        local size = drag.size + (position - drag.start) * drag.direction
        drag.write(math.max(1, size), drag.value, drag.size)
        self.refresh()
        self:UpdateHandles()
    end
end

local function ShowAt(item, button, target, point, x, y)
    local visible = target and not target:IsControlHidden() and target:GetAlpha() > 0
        and target:GetWidth() > 0 and target:GetHeight() > 0
    if visible and item.anchor ~= target then
        button:ClearAnchors()
        button:SetAnchor(point == TOPLEFT and TOPLEFT or CENTER, target, point, x, y)
        item.anchor = target
    end
    button:SetHidden(not visible)
end

function editor:UpdateHandles()
    if not self.active then return end
    self.toolbar.previewLabel:SetText(self.preview and "Edit Explore" or "Edit Combat")
    for _, panel in ipairs(self.panels) do
        local hidden = self:IsHidden(panel.key, self.preview)
        ShowAt(panel, panel.hide, not hidden and panel.target(), TOPLEFT, 2, 2)
        panel.menuLabel:SetText((hidden and "Show " or "Hide ") .. panel.title)
    end
    for _, handle in ipairs(self.handles) do
        ShowAt(handle, handle.button, handle.target(), handle.point, handle.x, handle.y)
    end
end
