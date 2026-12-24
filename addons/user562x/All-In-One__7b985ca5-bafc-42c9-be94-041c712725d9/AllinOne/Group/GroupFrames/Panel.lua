local ME = AllinOne
local GF = ME.GroupFrames
local Shared = GF.share

--------------------------------------------------
-- Panel
--------------------------------------------------
local function PulseWave(now)
    local speed = zo_clamp(tonumber(Shared.SV().gfPulseSpeed) or Shared.DEFAULTS.gfPulseSpeed, 1, 10)
    return 0.5 + 0.5 * math.sin(now / (Shared.PULSE_BASE_MS / speed) * 2 * math.pi)
end

local function AnimateFrame(f, now)
    if f.effect == "pulse" then
        local bright = 0.75 + 0.7 * PulseWave(now)
        local c = f.effectColor
        f.health:SetCenterColor(zo_min(c[1] * bright, 1), zo_min(c[2] * bright, 1), zo_min(c[3] * bright, 1), 1)
    elseif f.effect == "rainbow" then
        local speed = zo_clamp(tonumber(Shared.SV().gfRainbowSpeed) or Shared.DEFAULTS.gfRainbowSpeed, 1, 10)
        local phase = now / (Shared.RAINBOW_BASE_MS / speed)
        local barW = f.barW
        local sliceW = f.healthW / Shared.RAINBOW_SLICES
        for i = 1, Shared.RAINBOW_SLICES do
            local slice = f.rainbow[i]
            local left = (i - 1) * sliceW / barW + phase
            local right = i * sliceW / barW + phase
            local lr, lg, lb = Shared.RainbowAt(left)
            local rr, rg, rb = Shared.RainbowAt(right)
            slice:SetVertexColors(VERTEX_POINTS_TOPLEFT + VERTEX_POINTS_BOTTOMLEFT, lr, lg, lb, 1)
            slice:SetVertexColors(VERTEX_POINTS_TOPRIGHT + VERTEX_POINTS_BOTTOMRIGHT, rr, rg, rb, 1)
        end
    end
    if f.pulseIcon1 or f.pulseIcon2 then
        local shade = 0.45 + 0.55 * PulseWave(now)
        if f.pulseIcon1 then f.icon1:SetColor(shade, shade, shade, 1) end
        if f.pulseIcon2 then f.icon2:SetColor(shade, shade, shade, 1) end
    end
end

function GF:AnimateEffect()
    if self.panel:IsHidden() or next(Shared.effectFrames) == nil then
        self:StopEffect()
        return
    end
    local now = GetGameTimeMilliseconds()
    for f in pairs(Shared.effectFrames) do
        if f.control:IsHidden() then
            Shared.effectFrames[f] = nil
        else
            AnimateFrame(f, now)
        end
    end
end

function GF:StopEffect()
    if not Shared.effecting then return end
    Shared.effecting = false
    EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Effect")
end

function GF:UpdateEffect()
    local want = next(Shared.effectFrames) ~= nil and not self.panel:IsHidden()
    if not want then
        self:StopEffect()
        return
    end
    if not Shared.effecting then
        Shared.effecting = true
        EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Effect", Shared.EFFECT_MS, function() GF:AnimateEffect() end)
    end
    self:AnimateEffect()
end

function GF:CreatePanel()
    local block = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_GroupFramesPanel")
    block:SetDrawLayer(DL_BACKGROUND)
    block:SetDrawTier(DT_LOW)
    block:SetDrawLevel(1)
    block:SetMouseEnabled(false)
    block:SetDimensions(10, 10)
    block:SetHidden(true)
    self.panel = block

    local arrowTop = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_GroupArrowPanel")
    arrowTop:SetDrawLayer(DL_BACKGROUND)
    arrowTop:SetDrawTier(DT_LOW)
    arrowTop:SetDrawLevel(0)
    arrowTop:SetMouseEnabled(false)
    local arrow = WINDOW_MANAGER:CreateControlFromVirtual("AllinOne_GroupArrow", arrowTop, "AllinOne_LeaderArrow")
    arrow.container = arrow:GetNamedChild("Div")
    arrow.chevron = arrow.container:GetNamedChild("Chevron")
    arrow.textDiv = arrow.container:GetNamedChild("Div")
    arrow.text = arrow.textDiv:GetNamedChild("Text")
    arrow:SetAnchor(CENTER, GuiRoot, CENTER)
    arrow:SetTransformNormalizedOriginPoint(0.5, 0.5)
    arrow:SetScale(1 / 100)
    arrow:SetTransformRotation(-math.pi / 2, 0, 0)
    arrow.container:SetTransformOffset(0, -1, 0)
    arrow.textDiv:SetTransformRotation(math.pi / 2, 0, 0)
    arrow.chevron:SetTransformOffset(0, 0, -0.25)
    arrow.chevron:SetTextureRotation(math.pi, 0.5, 0.5)
    arrow:SetHidden(true)
    self.arrow = arrow

    local markerTop = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_GroupMarkerPanel")
    markerTop:SetDrawLayer(DL_BACKGROUND)
    markerTop:SetDrawTier(DT_LOW)
    markerTop:SetDrawLevel(0)
    markerTop:SetMouseEnabled(false)
    markerTop:SetHidden(true)
    self.markerTop = markerTop
    local marker = Shared.Texture("AllinOne_GroupMarker", markerTop, 0)
    marker:SetDrawLayer(DL_BACKGROUND)
    marker:SetTexture(Shared.LEADER_ICON)
    marker:Create3DRenderSpace()
    marker:Set3DLocalDimensions(Shared.MARKER_SIZE, Shared.MARKER_SIZE)
    marker:Set3DRenderSpaceUsesDepthBuffer(false)
    marker:Set3DRenderSpaceOrigin(0, 0, 0)
    marker:SetHidden(true)
    self.marker = marker
end

function GF:EnsurePanel()
    if self.panel then return end
    self:CreatePanel()
    ME:RaiseNewPreview(self)
    Shared.layoutKey = nil
    self:ApplyPosition()
end

local function EdgeLimits()
    local scale = (tonumber(Shared.SV().gfStretch) or 100) / 100
    local minX = zo_ceil(Shared.edgeLeft * scale)
    return minX, zo_max(minX, zo_floor(GuiRoot:GetWidth() - Shared.edgeRight * scale))
end

local function MoveBounds()
    if not Shared.edgeLeft then return nil end
    local minX, maxX = EdgeLimits()
    return minX, maxX, 0, GuiRoot:GetHeight()
end

local function EnsureFrames(count)
    for i = #Shared.frames + 1, zo_min(count, Shared.MAX_MEMBERS) do
        Shared.frames[i] = Shared.CreateFrame(i, GF.panel)
        Shared.layoutKey = nil
    end
end

local function Columns()
    return zo_clamp(tonumber(Shared.SV().gfColumns) or Shared.DEFAULTS.gfColumns, 1, 2)
end

function GF:Layout(count, places)
    if not self.panel then return end
    local sv = Shared.SV()
    local size = sv.gfSize or Shared.DEFAULTS.gfSize
    local magStam = sv.gfMagStam == true
    local numbers = ME.Meter ~= nil and ME.Meter:UsesFrames()
    local placeKey = {}
    for i = 1, Shared.MAX_MEMBERS do
        local place = places and places[i]
        if not place then place = { 0, i - 1 } end
        placeKey[i] = place[1] .. "." .. place[2]
    end
    local key = table.concat({ size, tostring(magStam), tostring(numbers), count, sv.gfFont, table.concat(placeKey, ",") }, ":")
    if key == Shared.layoutKey then return end
    Shared.layoutKey = key

    local gap = zo_max(2, zo_floor(Shared.CARD_GAP * size / Shared.BASE_SIZE + 0.5))
    local width, height = 0, 0
    local maxColumn, maxRow = 0, 0
    for i = 1, count do
        local place = places and places[i] or { 0, i - 1 }
        maxColumn = zo_max(maxColumn, place[1])
        maxRow = zo_max(maxRow, place[2])
    end
    for i = 1, #Shared.frames do
        local f = Shared.frames[i]
        local place = places and places[i] or { 0, i - 1 }
        width, height = Shared.LayoutFrame(f, size, magStam, numbers, numbers and maxColumn > 0 and place[1] == 0)
        f.control:ClearAnchors()
        f.control:SetAnchor(TOPLEFT, self.panel, TOPLEFT, place[1] * (width + gap), place[2] * (height + gap))
    end
    local usedColumns, rows = maxColumn + 1, maxRow + 1
    self.panel:SetDimensions(usedColumns * width + (usedColumns - 1) * gap, rows * height + (rows - 1) * gap)

    if numbers then
        local extra = Shared.frames[1].fullExtra
        local two = Columns() == 2
        Shared.edgeLeft = two and extra or 0
        Shared.edgeRight = (two and width * 2 + gap or width) + extra
    else
        Shared.edgeLeft, Shared.edgeRight = nil, nil
    end
    self:ApplyPosition()
end

function GF:Arrange(list)
    local sv = Shared.SV()
    local order = sv.gfOrder or Shared.DEFAULTS.gfOrder
    local columns = Columns()
    if order == "game" and #list <= STANDARD_GROUP_SIZE_THRESHOLD then columns = 1 end

    local share = ME.GroupShare
    if order == "lead" and columns == 2 and share and share:HasLayout() and not (self.preview or self.moving) then
        local split = { {}, {} }
        local loose = {}
        for i = 1, #list do
            local entry = list[i]
            local column = share:LayoutColumn(entry.displayName)
            if column then
                split[column][#split[column] + 1] = entry
            else
                loose[#loose + 1] = entry
            end
        end
        table.sort(loose, Shared.ByRole)
        for i = 1, #loose do
            local target = (#split[1] <= #split[2]) and split[1] or split[2]
            target[#target + 1] = loose[i]
        end
        table.sort(split[1], Shared.ByRole)
        table.sort(split[2], Shared.ByRole)
        local ordered, places = {}, {}
        for column = 1, 2 do
            for row = 1, #split[column] do
                ordered[#ordered + 1] = split[column][row]
                places[#ordered] = { column - 1, row - 1 }
            end
        end
        return ordered, places
    end

    if order ~= "game" then table.sort(list, Shared.ByRole) end
    local places = {}
    for i = 1, #list do
        if columns == 1 then
            places[i] = { 0, i - 1 }
        else
            places[i] = { (i - 1) % 2, zo_floor((i - 1) / 2) }
        end
    end
    return list, places
end

function GF:OnLayoutChanged()
    Shared.layoutKey = nil
    self:Render()
end

function GF:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    local x = sv.gfPosX
    if Shared.edgeLeft then x = zo_clamp(x, EdgeLimits()) end
    self.panel:ClearAnchors()
    self.panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, sv.gfPosY)
    ME:ApplyStretch(self.panel, sv.gfStretch, 0, 0)
end

function GF:Render()
    if not self.panel then return end
    local preview = self.preview or self.moving
    local list = {}
    Shared.tagFrames = {}
    if preview then
        for i = 1, #Shared.PREVIEW do
            list[i] = Shared.PreviewData(Shared.PREVIEW[i])
            list[i].index = i
        end
    elseif IsUnitGrouped("player") then
        for i = 1, zo_min(GetGroupSize(), Shared.MAX_MEMBERS) do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) then
                list[#list + 1] = Shared.LiveData(tag, i)
            end
        end
    end
    self.watchSet = Shared.WatchSet()
    local places
    list, places = self:Arrange(list)
    EnsureFrames(zo_max(#list, 1))
    for i = 1, #list do
        local tag = list[i].tag
        Shared.frames[i].tag = tag
        if tag then Shared.tagFrames[tag] = Shared.frames[i] end
    end
    Shared.memberCount = #list
    self:Layout(zo_max(Shared.memberCount, 1), places)
    for i = 1, #Shared.frames do
        local f = Shared.frames[i]
        if list[i] then
            self:FillFrame(f, list[i])
        else
            f.control:SetHidden(true)
            f.tag = nil
            f.effect = nil
            Shared.HideRainbow(f)
            f.pulseIcon1, f.pulseIcon2 = false, false
            Shared.effectFrames[f] = nil
        end
    end
    self:UpdateEffect()
end

function GF:UpdateTag(tag)
    if self.preview or self.moving then return end
    local f = Shared.tagFrames[tag]
    if not f then
        for t, frame in pairs(Shared.tagFrames) do
            if AreUnitsEqual(t, tag) then f = frame tag = t break end
        end
    end
    if f and DoesUnitExist(tag) then self:FillFrame(f, Shared.LiveData(tag)) end
end

function GF:MarkAll()
    for tag in pairs(Shared.tagFrames) do Shared.dirty[tag] = true end
end

function GF:MarkDirty(tag)
    if type(tag) == "string" then Shared.dirty[tag] = true end
end

function GF:Flush()
    if self.preview or self.moving then return end
    Shared.flushCount = Shared.flushCount + 1
    if Shared.flushCount >= Shared.SAFETY_TICKS then
        Shared.flushCount = 0
        for tag in pairs(Shared.tagFrames) do Shared.dirty[tag] = true end
    elseif Shared.flushCount % Shared.DEAD_TICKS == 0 then
        for tag in pairs(Shared.tagFrames) do
            if IsUnitDead(tag) then Shared.dirty[tag] = true end
        end
    end
    if next(Shared.dirty) == nil then return end
    local changed = false
    for tag in pairs(Shared.dirty) do
        Shared.dirty[tag] = nil
        self:UpdateTag(tag)
        changed = true
    end
    if changed then self:UpdateEffect() end
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function GF:ShouldShow()
    if self.preview or self.moving then return true end
    local sv = Shared.SV()
    if not sv.gfShow then return false end
    if not (LibUser562:IsHudShowing() or ME.placing == true) then return false end
    if not IsUnitGrouped("player") then return false end
    return Shared.ZoneAllowed()
end

function GF:IsOn()
    return Shared.SV().gfShow == true
end

function GF:IsLive()
    return self:IsOn() and IsUnitGrouped("player") == true and Shared.ZoneAllowed()
end

function GF:NumbersShowing()
    if self.preview or self.moving then return true end
    return ME.Meter:NumbersShowing()
end

function GF:SetNumbersPreview(value)
    value = value == true
    if self.numbersPreview == value then return end
    self.numbersPreview = value
    self:SetPreview(value)
end

local function TellMeter()
    local live = GF:IsLive()
    if live == (Shared.toldLive == true) then return end
    Shared.toldLive = live
    ME.Meter:UpdateVisibility()
end

function GF:SetGameFramesHidden(hidden)
    local groups = rawget(_G, "ZO_UnitFramesGroups")
    if not groups then return end
    if hidden then
        Shared.hidingGame = true
        groups:SetHidden(true)
    elseif Shared.hidingGame then
        Shared.hidingGame = false
        groups:SetHidden(false)
    end
end

function GF:UpdateVisibility()
    TellMeter()
    if self.preview or self.moving or (Shared.SV().gfShow and IsUnitGrouped("player")) then self:EnsurePanel() end
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateEffect()
    self:SetGameFramesHidden(self:IsLive() and Shared.SV().gfHideGame == true)
    self:UpdateTicking(show)
    self:UpdatePointing()
end

function GF:UpdateTicking(show)
    local tick = show and not (self.preview or self.moving)
    if tick == Shared.ticking then return end
    Shared.ticking = tick
    if tick then
        Shared.flushCount = 0
        EVENT_MANAGER:RegisterForUpdate(Shared.EVENT_NAME .. "Tick", Shared.FLUSH_MS, function() GF:Flush() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(Shared.EVENT_NAME .. "Tick")
    end
end

--------------------------------------------------
-- Preview
--------------------------------------------------
function GF:OnPlacing()
    self:UpdateVisibility()
end

function GF:SetPreview(value)
    self.preview = value == true
    Shared.layoutKey = nil
    self:UpdateVisibility()
end

function GF:RegisterScenes()
    LibUser562:WatchHud(function() GF:UpdateVisibility() end)
end

function GF:Refresh()
    Shared.layoutKey = nil
    self:UpdateListening()
    self:ApplyPosition()
    self:UpdateVisibility()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function GF:StartMove()
    if self.moving then return end
    self.movePreview = self.preview
    self.moving = true
    self:EnsurePanel()
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        bounds      = MoveBounds,
        moveSpeed   = Shared.MOVE_SPEED,
        scaleSpeed  = Shared.SCALE_SPEED,
        sizeMin     = Shared.SIZE_MIN,
        sizeMax     = Shared.SIZE_MAX,
        defaults    = { x = Shared.DEFAULTS.gfPosX, y = Shared.DEFAULTS.gfPosY, size = Shared.DEFAULTS.gfSize },
        getPosition = function() return Shared.SV().gfPosX, Shared.SV().gfPosY end,
        setPosition = function(x, y)
            local sv = Shared.SV()
            sv.gfPosX, sv.gfPosY = x, y
            GF:ApplyPosition()
        end,
        getSize    = function() return Shared.SV().gfSize end,
        setSize    = function(size)
            Shared.SV().gfSize = size
            GF:Render()
        end,
        getStretch = function() return Shared.SV().gfStretch or 100 end,
        setStretch = function(percent)
            Shared.SV().gfStretch = percent
            GF:ApplyPosition()
        end,
        onShow = function()
            ME:SetPlacing(true)
            Shared.layoutKey = nil
            GF:UpdateVisibility()
        end,
        onHide = function()
            GF.moving = false
            ME:SetPlacing(false)
            if GF.movePreview then
                GF.movePreview = false
                GF:SetPreview(true)
            else
                Shared.layoutKey = nil
                GF:UpdateVisibility()
            end
        end,
    })
    if not started then self.moving = false end
end
