local hud = GeurtsESOBeast.hud
hud.modeLayout = {}

local editor = hud.modeLayout
local NAME = "GeurtsWoodlandModeLayout"
local SIDE_STRIP_WIDTH, SIDE_SLIDE_MS = 24, 300
-- Each pair lists the default Explore and Combat rows, counted from the bottom.
local gamePanels = {abilities = {1, 1}, attributes = {1, 2}, quickslots = {2, 3}, buffs = {3, 4}}

local function DefaultGameRow(combat, key)
    return gamePanels[key][combat and 2 or 1]
end

function editor:Initialize(root, settings, button, refresh, stripLabel, refreshSides)
    self.root, self.refresh, self.refreshSides = root, refresh, refreshSides
    self.settings = settings
    self:LoadLayout(settings.geurtsyLayout)
    self.handles, self.panels, self.sideSlides, self.details = {}, {}, {}, {}
    self.overlay = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    self.overlay:SetAnchorFill(root)
    self.overlay:SetDrawTier(DT_HIGH)
    self.overlay:SetDrawLevel(100)
    self.overlay:SetHidden(true)
    self.overlay:SetHandler("OnUpdate", function() self:Drag() end)
    self.overlay:SetHandler("OnEffectivelyHidden", function() self:FinishDrag() end)

    self.sideTabs = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    self.sideTabs:SetAnchorFill(root)
    self.sideTabs:SetDrawTier(DT_HIGH)
    self.sideTabs:SetDrawLevel(99)
    self.sideTabs:SetHidden(true)
    self.sideTabs:SetHandler("OnEffectivelyHidden", function() self:StopSideSlides() end)
    self.makeButton, self.makeStripLabel = button, stripLabel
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

function editor:LoadLayout(layout)
    self.saved = layout or {}
    -- Give both views the previous shared layout as their starting point.
    for _, name in ipairs({"exploration", "combat"}) do
        local profile = self.saved[name] or {}
        for key, size in pairs(self.saved.sizes or {}) do
            if profile[key] == nil then profile[key] = size end
        end
        for key, hidden in pairs(self.saved.hidden or {}) do
            local field = "hide_" .. key
            if profile[field] == nil then profile[field] = hidden end
        end
        self.saved[name] = profile
    end
    self.saved.sizes, self.saved.hidden = nil, nil
    self:Save()
end

function editor:LayoutCombat()
    if self.active then return self.preview end
    return self.combat == true
end

function editor:SetCombat(combat)
    if self.combat == combat then return end
    self:StopSideSlides()
    self.combat = combat
end

function editor:Get(key, horizontal, fallback)
    if not self.saved then return fallback end
    return self:ProfileDimension(self:LayoutCombat(), key, horizontal, fallback)
end

function editor:Set(key, horizontal, size)
    self:SetProfileDimension(self:LayoutCombat(), key, horizontal, math.max(0, size))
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

function editor:GameOption(combat, key, fallback)
    local value = self:Profile(combat)[key]
    if value == nil then return fallback end
    return value
end

function editor:GameRow(combat, key)
    local value = self:Profile(combat)[key .. "Row"]
    if type(value) ~= "number" then return DefaultGameRow(combat, key) end
    return math.max(1, math.min(self:LastGameRow(combat), math.floor(value)))
end

function editor:LastGameRow(combat)
    return DefaultGameRow(combat, "buffs") + 1
end

function editor:ExploreGameRowsSplit()
    return self:GameRow(false, "abilities") ~= self:GameRow(false, "attributes")
end

function editor:HasCustomGameRows()
    for key, defaults in pairs(gamePanels) do
        if self:GameRow(false, key) ~= defaults[1] or self:GameRow(true, key) ~= defaults[2] then return true end
    end
    return false
end

function editor:ArrangeGameRows(combat, frames, maxWidth, gapX, gapY, scale)
    local rows = {}
    for _, frame in ipairs(frames) do
        if not self:IsHidden(frame.key, combat) then
            local index = self:GameRow(combat, frame.key)
            local row = rows[index] or {width = 0, height = 0, frames = {}}
            row.frames[#row.frames + 1] = frame
            row.width = row.width + frame.width
            row.height = math.max(row.height, frame.height)
            rows[index] = row
        end
    end

    -- Leave a viewport margin even when all four panels occupy separate rows.
    local maxRowHeight = (self.root:GetHeight() * 0.9 / scale - 3 * gapY) / 4
    local positions, height, width = {}, 0, 0
    for index = 1, self:LastGameRow(combat) do
        local row = rows[index]
        if row then
            local gaps = (#row.frames - 1) * gapX
            local fit = math.min(1, math.max(1, maxWidth - gaps) / row.width)
            local rowWidth = row.width * fit + gaps
            local x = -rowWidth / 2
            local rowHeight = self:GameRowHeight(combat, index, row.height, maxRowHeight, scale)
            if height > 0 then height = height + gapY end
            for _, frame in ipairs(row.frames) do
                local frameWidth = frame.width * fit
                positions[frame.key] = {
                    x = x + frameWidth / 2, width = frameWidth, height = rowHeight, bottom = height,
                }
                x = x + frameWidth + gapX
            end
            height = height + rowHeight
            width = math.max(width, rowWidth)
        end
    end
    return positions, height, width
end

function editor:BlendGamePanelLayout(from, to, progress)
    local function Mix(a, b) return a + (b - a) * progress end
    local layout = {combat = to.combat, width = Mix(from.width, to.width), height = Mix(from.height, to.height), panels = {}}
    for key in pairs(gamePanels) do
        local old, new = from.panels[key], to.panels[key]
        if old or new then
            local a, b = old or new, new or old
            layout.panels[key] = {
                x = Mix(a.x, b.x), bottom = Mix(a.bottom, b.bottom),
                width = Mix(a.width, b.width), height = Mix(a.height, b.height),
                alpha = Mix(old and old.alpha or 0, new and new.alpha or 0),
            }
        end
    end
    return layout
end

function editor:GameRowHeight(combat, row, defaultHeight, maximumHeight, scale)
    local savedDefault = self:ProfileDimension(combat, "gameRowHeight", false, defaultHeight * scale)
    local height = self:ProfileDimension(combat, "gameRowHeight" .. row, false, savedDefault) / scale
    return math.max(math.min(maximumHeight, 20 / scale), math.min(maximumHeight, height))
end

function editor:SetGameRowHeight(combat, panel, size)
    local row = self:GameRow(combat, panel)
    self:SetProfileDimension(combat, "gameRowHeight" .. row, false, size)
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
    return self.saved and self:Profile(combat)["hide_" .. key] == true
end

function editor:SetHidden(key, combat, hidden)
    self:SetProfileValue(combat, "hide_" .. key, hidden or nil)
end

function editor:TogglePanel(key)
    local combat = self:LayoutCombat()
    self:SetHidden(key, combat, not self:IsHidden(key, combat))
    if gamePanels[key] and self.onGamePanelLayoutChanged then self.onGamePanelLayoutChanged(combat) end
    self.refresh()
    self:UpdateHandles()
end

function editor:CreateToolbar(done, preview)
    local style = {stretch = true}
    local toolbar = WINDOW_MANAGER:CreateControl(nil, self.overlay, CT_CONTROL)
    toolbar:SetDimensions(344, 30)
    toolbar:SetAnchor(TOP, self.root, CENTER, 0, -120)
    local data = {control = toolbar}
    local label
    data.combat, data.combatLabel = self.makeButton(toolbar, 76, 26, 0, 0, function() preview(true) end, style)
    data.combatLabel:SetText("Combat")
    data.explore, data.exploreLabel = self.makeButton(toolbar, 76, 26, 78, 0, function() preview(false) end, style)
    data.exploreLabel:SetText("Explore")
    data.done, label = self.makeButton(toolbar, 68, 26, 156, 0, done, style)
    label:SetText("Done")
    data.panels, label = self.makeButton(toolbar, 118, 26, 226, 0, function()
        self.detailKey = nil
        data.list:SetHidden(not data.list:IsHidden())
        self:UpdateHandles()
    end, style)
    label:SetText("Panel visibility")
    data.list = WINDOW_MANAGER:CreateControl(nil, toolbar, CT_CONTROL)
    data.list:SetDimensions(304, 1)
    data.list:SetAnchor(TOP, toolbar, BOTTOM, 0, 2)
    data.list:SetHidden(true)
    self.toolbar = data
end

function editor:MoveGamePanel(key, direction)
    if not self.active then return end
    local combat = self.preview
    local row = self:GameRow(combat, key) + direction
    if row < 1 or row > self:LastGameRow(combat) then return end
    local default = DefaultGameRow(combat, key)
    self:SetProfileValue(combat, key .. "Row", row ~= default and row or nil)
    if self.onGamePanelLayoutChanged then self.onGamePanelLayoutChanged(combat) end
    self.refresh()
    self:UpdateHandles()
end

function editor:RegisterDetails(key, title, target, surface, options)
    local style = {stretch = true}
    local data = {target = target, options = {}, control = surface}
    self.details[key] = data
    local label
    data.button, label = self.makeButton(self.overlay, 58, 17, 0, 0, function()
        self.detailKey = self.detailKey ~= key and key or nil
        self.toolbar.list:SetHidden(true)
        self:UpdateHandles()
    end, style)
    label:SetText("Details")
    label = self.makeStripLabel(surface, 210, 22, 13)
    label:ClearAnchors()
    label:SetAnchor(TOP, surface, TOP, 0, 3)
    label:SetText(title)
    data.rowLabel = self.makeStripLabel(surface, 120, 24, 11)
    data.rowLabel:ClearAnchors()
    data.rowLabel:SetAnchor(TOP, surface, TOP, 0, 28)
    local function RowArrow(parent, width, height, x, y, direction)
        local button, arrowLabel = self.makeButton(parent, width, height, x, y,
            function() self:MoveGamePanel(key, direction) end, style)
        local up = direction > 0
        arrowLabel:SetText(up and "↑" or "↓")
        button:SetHandler("OnMouseEnter", function(control)
            ZO_Tooltips_ShowTextTooltip(control, TOP, up and "Move up a row" or "Move down a row")
        end)
        button:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
        button:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip)
        return button, arrowLabel
    end
    data.down, data.downLabel = RowArrow(surface, 37, 23, 8, 28, -1)
    data.up, data.upLabel = RowArrow(surface, 37, 23, 179, 28, 1)

    local arrows = {control = WINDOW_MANAGER:CreateControl(nil, self.overlay, CT_CONTROL)}
    arrows.control:SetDimensions(38, 16)
    arrows.control:SetDrawLevel(101)
    arrows.control:SetHidden(true)
    arrows.up, arrows.upLabel = RowArrow(arrows.control, 18, 16, 0, 0, 1)
    arrows.down, arrows.downLabel = RowArrow(arrows.control, 18, 16, 20, 0, -1)
    data.arrows = arrows
    for index, option in ipairs(options) do
        local setting, caption, default = unpack(option)
        local _, text = self.makeButton(surface, 208, 22, 8, 56 + (index - 1) * 24, function()
            local fallback = default(self.preview)
            local value = not self:GameOption(self.preview, setting, fallback)
            self:SetProfileValue(self.preview, setting, value)
            self.refresh()
            self:UpdateHandles()
        end, style)
        data.options[index] = {key = setting, caption = caption, default = default, label = text}
    end
    surface:SetHeight(62 + #options * 24)
    surface:SetAnchor(TOP, self.toolbar.control, BOTTOM, 0, 2)
    surface:SetHidden(true)
end

function editor:RegisterPanel(key, title, target, side, slot, move)
    local function Toggle() self:TogglePanel(key) end
    local index = #self.panels
    local panel = {key = key, title = title, target = target}
    panel.menu, panel.menuLabel = self.makeButton(self.toolbar.list, 151, 22,
        (index % 2) * 153, math.floor(index / 2) * 24, Toggle, {stretch = true})
    self.toolbar.list:SetHeight(math.floor(index / 2) * 24 + 22)
    panel.hide, panel.hideLabel = self.makeButton(self.overlay, 34, 17, 0, 0, Toggle, {stretch = true})
    panel.hideLabel:SetText("Hide")
    panel.hide:SetHidden(true)
    if side then
        panel.side, panel.slot, panel.move = side, slot or target, move
        local tab, unusedLabel = self.makeButton(self.sideTabs, SIDE_STRIP_WIDTH, 22, 0, 0,
            function() self:ToggleSidePanel(panel) end, {stretch = true})
        unusedLabel:SetHidden(true)
        panel.tab = tab
        -- The title needs horizontal space for layout before it rotates into the narrow strip.
        local label = self.makeStripLabel(self.sideTabs, 192, SIDE_STRIP_WIDTH, 11)
        panel.tabLabel = label
        label:SetText(title)
        panel.titleWidth = math.max(1, math.ceil(label:GetStringWidth(title)) + 4)
        label:SetWidth(math.max(192, panel.titleWidth))
        label:ClearAnchors()
        label:SetAnchor(CENTER, tab, CENTER, 0, 0)
        label:SetTransformNormalizedOriginPoint(0.5, 0.5)
        label:SetTransformRotationZ(math.pi / 2)
        label:SetHidden(true)
        local topArrow = self.makeStripLabel(tab, SIDE_STRIP_WIDTH, 17, 15)
        local bottomArrow = self.makeStripLabel(tab, SIDE_STRIP_WIDTH, 17, 15)
        topArrow:ClearAnchors()
        topArrow:SetAnchor(TOP, tab, TOP, 0, 2)
        bottomArrow:ClearAnchors()
        bottomArrow:SetAnchor(BOTTOM, tab, BOTTOM, 0, -2)
        panel.stripArrows = {topArrow, bottomArrow}
        panel.tab:SetHidden(true)
        panel.tab:SetHandler("OnMouseEnter", function(control)
            local action = self:IsHidden(key, self:LayoutCombat()) and "Show " or "Hide "
            ZO_Tooltips_ShowTextTooltip(control, BOTTOM, action .. title)
        end)
        panel.tab:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
        panel.tab:SetHandler("OnEffectivelyHidden", ZO_Tooltips_HideTextTooltip)
    end
    self.panels[index + 1] = panel
end

function editor:SetActive(active, combat)
    self:FinishDrag()
    self:StopSideSlides()
    self.active, self.preview = active, combat == true
    self.detailKey = nil
    self.toolbar.list:SetHidden(true)
    self.overlay:SetHidden(not active or not IsGameCameraUIModeActive())
end

function editor:SetPreview(combat)
    self:FinishDrag()
    self.preview = combat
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

local function ShowAt(item, button, target, point, x, y, sourcePoint)
    local visible = target and not target:IsControlHidden() and target:GetAlpha() > 0
        and target:GetWidth() > 0 and target:GetHeight() > 0
    if visible and item.anchor ~= target then
        button:ClearAnchors()
        button:SetAnchor(sourcePoint or (point == TOPLEFT and TOPLEFT or CENTER), target, point, x, y)
        item.anchor = target
    end
    button:SetHidden(not visible)
end

function editor:SideGutter(inset)
    return SIDE_STRIP_WIDTH + inset
end

function editor:HiddenForRendering(key)
    return not (self.sideSlides and self.sideSlides[key]) and self:IsHidden(key, self:LayoutCombat())
end

function editor.OffsetControl(slide, control, offset)
    local anchored, point, relativeTo, relativePoint, x, y, constraints = control:GetAnchor(0)
    if not anchored then return end
    local home = slide.anchors[control]
    if not home then
        home = {clamped = control:GetClampedToScreen()}
        slide.anchors[control] = home
        if home.clamped then control:SetClampedToScreen(false) end
    end
    -- Re-read the dock position if the regular HUD refresh re-anchored this control.
    if home.point ~= point or home.relativeTo ~= relativeTo or home.relativePoint ~= relativePoint
        or home.y ~= y or not home.appliedX or math.abs(x - home.appliedX) > 0.01 then
        home.point, home.relativeTo, home.relativePoint, home.x, home.y = point, relativeTo, relativePoint, x, y
    end
    local movedX = home.x + offset
    if math.abs(x - movedX) > 0.01 then
        control:ClearAnchors()
        control:SetAnchor(point, relativeTo, relativePoint, movedX, y, constraints)
    end
    home.appliedX = movedX
end

local function MoveSidePanel(slide, offset)
    slide.offset = offset
    if slide.panel.move then
        slide.panel.move(slide, offset)
    else
        editor.OffsetControl(slide, slide.control, offset)
    end
end

local function ReturnSidePanelToDock(slide)
    for control, home in pairs(slide.anchors) do
        editor.OffsetControl(slide, control, 0)
        if home.clamped then control:SetClampedToScreen(true) end
    end
end

function editor:ReapplySideSlides()
    for _, slide in pairs(self.sideSlides) do MoveSidePanel(slide, slide.offset) end
end

function editor:StopSideSlides()
    local refresh = false
    for key, slide in pairs(self.sideSlides) do
        ReturnSidePanelToDock(slide)
        self.sideSlides[key] = nil
        refresh = refresh or slide.hiding
    end
    self.sideTabs:SetHandler("OnUpdate", nil)
    return refresh
end

function editor:AdvanceSideSlides()
    local now = GetFrameTimeMilliseconds()
    local refresh = false
    for key, slide in pairs(self.sideSlides) do
        slide.started = slide.started or now
        local progress = math.min(1, (now - slide.started) / slide.duration)
        if progress == 1 then
            ReturnSidePanelToDock(slide)
            self.sideSlides[key] = nil
            refresh = refresh or slide.hiding
        else
            local eased = progress * progress * (3 - 2 * progress)
            MoveSidePanel(slide, slide.from + (slide.to - slide.from) * eased)
        end
    end
    if next(self.sideSlides) == nil then self.sideTabs:SetHandler("OnUpdate", nil) end
    if refresh then self.refreshSides() end
end

function editor:ToggleSidePanel(panel)
    local control = panel.slot()
    if not control then return end
    local width = self:PanelExtent(control, true)
    if width <= 0 then width = control:GetWidth() * control:GetScale() end
    local inset = self.sideInset
    local distance = width + self:SideGutter(inset) + inset + 4
    local previous = self.sideSlides[panel.key]
    local outside = previous and previous.outside or (panel.side == LEFT and -distance or distance)
    local combat = self:LayoutCombat()
    local hiding = not self:IsHidden(panel.key, combat)
    local from = previous and previous.offset or (hiding and 0 or outside)
    local to = hiding and outside or 0
    local slide = {
        panel = panel, control = control, hiding = hiding, from = from, to = to, outside = outside, offset = from,
        anchors = previous and previous.anchors or {},
        duration = math.max(1, SIDE_SLIDE_MS * math.min(1, math.abs(to - from) / math.abs(outside))),
    }
    self.sideSlides[panel.key] = slide
    self:SetHidden(panel.key, combat, hiding)
    self.refreshSides()
    if self.sideSlides[panel.key] == slide then
        MoveSidePanel(slide, from)
        self.sideTabs:SetHandler("OnUpdate", function() self:AdvanceSideSlides() end)
    end
end

local function AnchorFullHeightTab(root, panel, target, collapsed, inset)
    local left = panel.side == LEFT
    local top = target:GetTop() - root:GetTop()
    if panel.tabTop ~= top or panel.tabInset ~= inset then
        local point = left and TOPLEFT or TOPRIGHT
        panel.tab:ClearAnchors()
        panel.tab:SetAnchor(point, root, point, left and inset or -inset, top)
        panel.tabTop, panel.tabInset = top, inset
    end
    if panel.tabCollapsed ~= collapsed then
        local pointsRight = left == collapsed
        for _, arrow in ipairs(panel.stripArrows) do arrow:SetText(pointsRight and ">" or "<") end
        panel.tabCollapsed = collapsed
    end
end

local function FitStripText(panel, height)
    if panel.stripHeight == height then return end
    panel.stripHeight = height
    panel.tab:SetHeight(height)
    local arrowHeight = math.min(17, height / 5)
    panel.tabLabel:SetTransformScale(math.min(1, math.max(1, height - 2 * arrowHeight - 6) / panel.titleWidth))
    for _, arrow in ipairs(panel.stripArrows) do
        arrow:SetHeight(arrowHeight)
        arrow:SetTransformScale(arrowHeight / 17)
    end
end

function editor:UpdateSideTabs(enabled, freeCursor, combat, combatChat, inset)
    local visible = enabled and not self.active
    self.sideInset = inset
    local refresh = not visible and self:StopSideSlides()
    self.sideTabs:SetHidden(not visible)
    if not visible then
        if refresh then self.refreshSides() end
        return
    end

    self:ReapplySideSlides()
    local layoutCombat = self:LayoutCombat()
    for _, panel in ipairs(self.panels) do
        if panel.tab then
            local left = panel.side == LEFT
            local allowed = freeCursor and (not combat or (left and (panel.key ~= "chat" or not combatChat)))
            local collapsed = allowed and self:IsHidden(panel.key, layoutCombat)
            local target = allowed and panel.slot()
            local shown = target and (collapsed or not target:IsControlHidden() and target:GetAlpha() > 0)
                and target:GetWidth() > 0 and target:GetHeight() > 0
            if shown then
                local height = self:PanelExtent(target, false)
                if height <= 0 then height = target:GetHeight() * target:GetScale() end
                AnchorFullHeightTab(self.root, panel, target, collapsed, inset)
                FitStripText(panel, height)
            end
            panel.tabLabel:SetHidden(not (shown and collapsed))
            panel.tab:SetHidden(not shown)
        end
    end
end

local function SetRowArrowLimits(arrows, row, last)
    arrows.down:SetEnabled(row > 1)
    arrows.up:SetEnabled(row < last)
    arrows.downLabel:SetAlpha(row > 1 and 1 or 0.45)
    arrows.upLabel:SetAlpha(row < last and 1 or 0.45)
end

function editor:UpdateHandles()
    if not self.active then return end
    local cursorVisible = IsGameCameraUIModeActive()
    self.overlay:SetHidden(not cursorVisible)
    if not cursorVisible then return end
    self.toolbar.combat:SetEnabled(not self.preview)
    self.toolbar.explore:SetEnabled(self.preview)
    self.toolbar.combatLabel:SetAlpha(self.preview and 1 or 0.55)
    self.toolbar.exploreLabel:SetAlpha(self.preview and 0.55 or 1)
    for key, data in pairs(self.details) do
        local target = data.target()
        local row, last = self:GameRow(self.preview, key), self:LastGameRow(self.preview)
        ShowAt(data, data.button, target, TOPLEFT, 40, 2)
        ShowAt(data.arrows, data.arrows.control, target, BOTTOM, 0, -2, BOTTOM)
        SetRowArrowLimits(data.arrows, row, last)
        local selected = key == self.detailKey
        data.control:SetHidden(not selected)
        if selected then
            data.rowLabel:SetText(string.format("Row %d of %d", row, last))
            SetRowArrowLimits(data, row, last)
            for _, option in ipairs(data.options) do
                local checked = self:GameOption(self.preview, option.key, option.default(self.preview))
                option.label:SetText((checked and "[x] " or "[ ] ") .. option.caption)
            end
        end
    end
    for _, panel in ipairs(self.panels) do
        local hidden = self:IsHidden(panel.key, self.preview)
        ShowAt(panel, panel.hide, not hidden and panel.target(), TOPLEFT, 2, 2)
        panel.menuLabel:SetText((hidden and "Show " or "Hide ") .. panel.title)
    end
    for _, handle in ipairs(self.handles) do
        ShowAt(handle, handle.button, handle.target(), handle.point, handle.x, handle.y)
    end
end
