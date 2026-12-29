CombatCue = CombatCue or {}
local CombatCue = CombatCue
CombatCue.Display = {}
local Display = CombatCue.Display
local settings, panel, icon, title, detail, backdrop
local advanced, advancedText, advancedLast, advancedPosition
local overlays = {}
-- ESO controls cannot be destroyed by addons. Bound allocations if another
-- addon repeatedly replaces action-bar buttons.
local MAX_OVERLAYS, overlayCount, overlayIssue = 48, 0, nil
local shown = {}
local colors = {
    gold = { 1, 0.76, 0.24 }, green = { 0.28, 0.95, 0.48 },
    cyan = { 0.25, 0.83, 1 }, red = { 1, 0.30, 0.24 },
}

local function buttonParent(slot)
    local button = ZO_ActionBar_GetButton(slot)
    return button and button.slot
end

local function overlay(slot)
    if not slot then return nil end
    if not ZO_ActionBar_GetButton then overlayIssue = "action-bar helper unavailable"; return nil end
    local ok, parent = pcall(buttonParent, slot)
    if not ok then overlayIssue = "action-bar lookup failed"; return nil end
    if type(parent) ~= "table" and type(parent) ~= "userdata" then
        overlayIssue = "action-bar button unavailable"
        return nil
    end
    if overlays[parent] then return overlays[parent] end
    if overlayCount >= MAX_OVERLAYS then overlayIssue = "action-bar overlay limit reached"; return nil end
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    control:SetAnchorFill(parent)
    control:SetMouseEnabled(false)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLayer(DL_OVERLAY)
    local edges, glow = {}, {}
    local function glowEdge(a, b, x1, y1, x2, y2, horizontal)
        local line = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
        line:SetAnchor(a, control, a, x1, y1)
        line:SetAnchor(b, control, b, x2, y2)
        if horizontal then line:SetHeight(6) else line:SetWidth(6) end
        glow[#glow + 1] = line
    end
    glowEdge(TOPLEFT, TOPRIGHT, -2, -2, 2, -2, true)
    glowEdge(BOTTOMLEFT, BOTTOMRIGHT, -2, 2, 2, 2, true)
    glowEdge(TOPLEFT, BOTTOMLEFT, -2, -2, -2, 2, false)
    glowEdge(TOPRIGHT, BOTTOMRIGHT, 2, -2, 2, 2, false)
    local function edge(a, b, horizontal)
        local line = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
        line:SetAnchor(a, control, a, 0, 0)
        line:SetAnchor(b, control, b, 0, 0)
        if horizontal then line:SetHeight(3) else line:SetWidth(3) end
        edges[#edges + 1] = line
    end
    edge(TOPLEFT, TOPRIGHT, true)
    edge(BOTTOMLEFT, BOTTOMRIGHT, true)
    edge(TOPLEFT, BOTTOMLEFT, false)
    edge(TOPRIGHT, BOTTOMRIGHT, false)
    local arrow = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
    arrow:SetTexture("EsoUI/Art/Miscellaneous/Gamepad/arrow_down.dds")
    arrow:SetDimensions(22, 16)
    arrow:SetAnchor(BOTTOM, control, TOP, 0, -2)
    arrow:SetHidden(true)
    control:SetHidden(true)
    local result = { control = control, edges = edges, glow = glow, arrow = arrow }
    overlays[parent] = result
    overlayCount = overlayCount + 1
    return result
end

function Display.OverlayStatus()
    return overlayCount, MAX_OVERLAYS, overlayIssue
end

local function paint(item, red, green, blue, alpha, arrowOnly, softGlow)
    if not item then return end
    for _, line in ipairs(item.edges) do
        line:SetColor(red, green, blue, alpha)
        line:SetHidden(arrowOnly or false)
    end
    for _, line in ipairs(item.glow) do
        line:SetColor(red, green, blue, alpha * 0.25)
        line:SetHidden(not softGlow)
    end
    item.arrow:SetColor(red, green, blue, alpha)
    item.arrow:SetHidden(not arrowOnly)
    item.control:SetHidden(false)
end

local function createPanel()
    panel = WINDOW_MANAGER:CreateTopLevelWindow("CombatCueIndicator")
    panel:SetDrawTier(DT_HIGH)
    panel:SetClampedToScreen(true)
    backdrop = WINDOW_MANAGER:CreateControl(nil, panel, CT_TEXTURE)
    backdrop:SetAnchorFill(panel)
    backdrop:SetColor(0.045, 0.04, 0.035, 0.88)
    icon = WINDOW_MANAGER:CreateControl(nil, panel, CT_TEXTURE)
    icon:SetDimensions(36, 36)
    icon:SetAnchor(LEFT, panel, LEFT, 8, 0)
    title = WINDOW_MANAGER:CreateControl(nil, panel, CT_LABEL)
    title:SetFont("ZoFontGameBold")
    title:SetColor(1, 0.79, 0.32, 1)
    title:SetAnchor(TOPLEFT, icon, TOPRIGHT, 8, -1)
    detail = WINDOW_MANAGER:CreateControl(nil, panel, CT_LABEL)
    detail:SetFont("ZoFontGame")
    detail:SetColor(0.94, 0.92, 0.85, 1)
    detail:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 1)
    detail:SetDimensions(300, 32)
    panel:SetHandler("OnMoveStop", function(self)
        if settings.unlocked then
            settings.x, settings.y = self:GetLeft(), self:GetTop()
        end
    end)
end

function Display.Init(saved)
    settings = saved
    if not panel then createPanel() end
    panel:ClearAnchors()
    if settings.x and settings.y then
        panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, settings.x, settings.y)
    else
        panel:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -175)
    end
    panel:SetHidden(true)
    if advanced then advanced:SetHidden(true); advancedPosition = nil end
end

function Display.Hide()
    for _, item in ipairs(shown) do item.control:SetHidden(true) end
    shown = {}
    if panel then panel:SetHidden(true) end
    if advanced then advanced:SetHidden(true) end
end

-- Optional, read-only forecast summary. Both panels can be moved while unlocked.
function Display.Advanced(result, preview)
    if not settings or not settings.advanced or (not result and not preview) then
        if advanced then advanced:SetHidden(true) end
        return
    end
    if not advanced then
        advanced = WINDOW_MANAGER:CreateTopLevelWindow("CombatCueForecast")
        advanced:SetDrawTier(DT_HIGH)
        advanced:SetClampedToScreen(true)
        advanced:SetDimensions(420, 154)
        local background = WINDOW_MANAGER:CreateControl(nil, advanced, CT_TEXTURE)
        background:SetAnchorFill(advanced)
        background:SetColor(0.045, 0.04, 0.035, 0.9)
        advancedText = WINDOW_MANAGER:CreateControl(nil, advanced, CT_LABEL)
        advancedText:SetFont("ZoFontGame")
        advancedText:SetColor(0.94, 0.92, 0.85, 1)
        advancedText:SetAnchor(TOPLEFT, advanced, TOPLEFT, 10, 7)
        advancedText:SetDimensions(400, 140)
        advanced:SetHandler("OnMoveStop", function(self)
            if settings.unlocked then settings.advancedX, settings.advancedY = self:GetLeft(), self:GetTop() end
        end)
    end
    local position = tostring(settings.advancedX) .. "/" .. tostring(settings.advancedY)
    if position ~= advancedPosition then
        advanced:ClearAnchors()
        if settings.advancedX and settings.advancedY then
            advanced:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, settings.advancedX, settings.advancedY)
        else
            advanced:SetAnchor(CENTER, GuiRoot, CENTER, 0, -180)
        end
        advancedPosition = position
    end
    advanced:SetMouseEnabled(settings.unlocked == true)
    advanced:SetMovable(settings.unlocked == true)
    local text
    if preview then
        text = "Combat Cue forecast\nDrag this panel while unlocked."
    else
        local detail = result.alternatives and result.alternatives[result.first] or {}
        local sequence = {}
        for i, key in ipairs(result.sequence or {}) do
            if i > 3 then sequence[#sequence + 1] = "…"; break end
            local action = result.byKey and result.byKey[key]
            sequence[#sequence + 1] = action and action.name or tostring(key)
        end
        local confidence = CombatCue.Diagnostics.CueConfidence(result)
        local gear = result.buildCoverage or {}
        text = string.format("Combat Cue forecast · %.1fs · %s heuristic confidence\n%s\nDamage %.0f · Healing %.0f · Prevented %.0f\nModeled %d/%d slots · %s\nGear gaps · %d sets · %d passives · %d glyphs",
            result.horizon or 0, CombatCue.Confidence.Label(confidence), #sequence > 0 and table.concat(sequence, " → ") or "No sequence",
            detail.damage or 0, detail.healing or 0, detail.prevented or 0, result.coverage or 0,
            result.eligible or 0, result.truncated and "search limited" or "search finished",
            gear.unknownSetBonuses or 0, gear.unclassifiedPassives or 0, gear.unmodeledEnchants or 0)
    end
    if result and result.decision and not preview then
        text = text:gsub("Combat Cue forecast", result.decision == "forecast" and "Forecast" or "Estimate only")
    end
    if text ~= advancedLast then advancedText:SetText(text); advancedLast = text end
    advanced:SetHidden(false)
end

-- data contains only display information. All actions remain manual.
function Display.Render(nextSlot, refreshSlot, data, ms)
    if not panel then return end
    overlayIssue = nil
    for _, item in ipairs(shown) do item.control:SetHidden(true) end
    shown = {}
    -- The keyboard action-bar helper does not identify gamepad buttons reliably.
    local gamepad = IsInGamepadPreferredMode() == true
    local missingOverlay = false
    if not gamepad and settings.style ~= "float" and nextSlot then
        local item = overlay(nextSlot)
        missingOverlay = not item
        local alpha = 1
        if settings.style == "pulse" then alpha = 0.72 + 0.28 * math.sin(ms / 220) end
        local color = colors[settings.color] or colors.gold
        local opacity = (settings.opacity or 85) / 100
        if settings.style == "minimal" then alpha = 0.75 end
        paint(item, color[1], color[2], color[3], alpha * opacity, settings.style == "arrow",
            settings.style == "gold" or settings.style == "pulse")
        if item then
            local thickness = settings.style == "minimal" and 1 or 3
            for index, line in ipairs(item.edges) do
                if index <= 2 then line:SetHeight(thickness) else line:SetWidth(thickness) end
            end
        end
        if item then shown[#shown + 1] = item end
    end
    if not gamepad and refreshSlot and refreshSlot ~= nextSlot and settings.style ~= "float" then
        local item = overlay(refreshSlot)
        paint(item, 1, 0.70, 0.20, (settings.opacity or 85) / 100)
        if item then shown[#shown + 1] = item end
    end
    local visible = data and (gamepad or settings.unlocked or data.swap or settings.text or settings.style == "float" or missingOverlay)
    if not visible then panel:SetHidden(true); return end
    local showText = gamepad or settings.text or settings.unlocked or data.swap or missingOverlay
    local size = settings.indicatorSize or 36
    icon:SetDimensions(size, size)
    local height = math.max(showText and (gamepad and 78 or 62) or 0, size + 16)
    panel:SetDimensions(gamepad and 500 or (showText and 360 or size + 16), height)
    detail:SetDimensions(gamepad and 440 or 300, gamepad and 48 or 32)
    panel:SetAlpha((settings.opacity or 85) / 100)
    panel:SetMouseEnabled(settings.unlocked)
    panel:SetMovable(settings.unlocked)
    title:SetHidden(not showText)
    detail:SetHidden(not showText)
    if data.icon and data.icon ~= "" then
        icon:SetTexture(data.icon)
        icon:SetHidden(false)
    else
        icon:SetHidden(true)
    end
    local heading = data.title or "Combat Cue"
    if gamepad and data.abilityName and data.abilityName ~= "" then heading = heading .. " · " .. data.abilityName end
    title:SetText(heading)
    detail:SetText(data.reason or "")
    panel:SetHidden(false)
end
