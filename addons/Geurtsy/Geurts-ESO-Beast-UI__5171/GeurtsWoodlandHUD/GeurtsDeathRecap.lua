local hud = GeurtsESOBeast.hud
hud.deathRecap = {}
local recap = hud.deathRecap
local trace = GeurtsESOBeast.log.For("HUD", "DeathRecap")

local NAME = "GeurtsWoodlandDeathRecap"
local MIN_LOOKBACK, MAX_LOOKBACK = 1, 60
local MAX_EVENTS = 8192
local EVENT_ROWS = 6
local EVENT_LIST_TOP, EVENT_ROW_HEIGHT, EVENT_ROW_STEP = 31, 41, 43
local EVENT_LIST_HEIGHT = EVENT_ROW_HEIGHT + (EVENT_ROWS - 1) * EVENT_ROW_STEP
local FADE_IN_MS, FADE_OUT_MS = 2000, 800
local BUTTON_HOVER_ALPHA = 0.22
local BUTTON_HOVER_IN_MS, BUTTON_HOVER_OUT_MS = 130, 180
local PANEL_WIDTH, PANEL_HEIGHT = 912, 792
local RESPAWN_BUTTON_TOP, RESPAWN_BUTTON_HEIGHT = 114, 46
local RESPAWN_TOP = (PANEL_HEIGHT - RESPAWN_BUTTON_HEIGHT) / 2 - RESPAWN_BUTTON_TOP
local EVENTS_TOP = RESPAWN_TOP + 168
local MAX_WIDTH_RATIO = 2
local SLIDER_THUMB = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
local PLAYER = "player"
local SOUL_GEMS = {
    {id = 33271, name = "Soul Gems", choice = DEFAULT_SOUL_GEM_CHOICE_GOLD, x = 335, width = 249},
    {id = 61080, name = "Crown Soul Gems", choice = DEFAULT_SOUL_GEM_CHOICE_CROWN, x = 598, width = 286},
}
local EVENT_COLUMNS = {
    {key = "time", title = "Before death", x = 385, width = 106, color = "muted"},
    {key = "amount", title = "Amount", x = 501, width = 76, bold = true},
    {key = "health", title = "Current Health", x = 587, width = 122, bold = true, setting = "deathRecapShowHealth"},
    {key = "shield", title = "Current Shield", x = 722, width = 122, color = "shield", bold = true, setting = "deathRecapShowShield"},
}

recap.defaultLookbackSeconds = 10
recap.minimumLookbackSeconds, recap.maximumLookbackSeconds = MIN_LOOKBACK, MAX_LOOKBACK

local resultKinds = {
    [ACTION_RESULT_DAMAGE] = "damage",
    [ACTION_RESULT_CRITICAL_DAMAGE] = "damage",
    [ACTION_RESULT_BLOCKED_DAMAGE] = "damage",
    [ACTION_RESULT_DOT_TICK] = "damage",
    [ACTION_RESULT_DOT_TICK_CRITICAL] = "damage",
    [ACTION_RESULT_FALL_DAMAGE] = "damage",
    [ACTION_RESULT_PRECISE_DAMAGE] = "damage",
    [ACTION_RESULT_WRECKING_DAMAGE] = "damage",
    [ACTION_RESULT_HEAL] = "healing",
    [ACTION_RESULT_CRITICAL_HEAL] = "healing",
    [ACTION_RESULT_HOT_TICK] = "healing",
    [ACTION_RESULT_HOT_TICK_CRITICAL] = "healing",
    [ACTION_RESULT_DAMAGE_SHIELDED] = "absorbed",
}
local statKeys = {"damage", "healing", "absorbed"}
local statTitles = {"Damage taken", "Effective healing", "Damage absorbed"}
local eventColors = {damage = "red", healing = "green", absorbed = "shield"}
local eventLabels = {damage = "Damage", healing = "Healing", absorbed = "Absorbed"}

local function Amount(value)
    return ZO_CommaDelimitNumber(value)
end

local function GetSoulGemPreference()
    return GetSetting(SETTING_TYPE_IN_WORLD, IN_WORLD_UI_SETTING_DEFAULT_SOUL_GEM)
end

local function SetSoulGemPreference(choice)
    SetSetting(SETTING_TYPE_IN_WORLD, IN_WORLD_UI_SETTING_DEFAULT_SOUL_GEM, choice)
end

local function IsWorldReady(self)
    return self.isHudActive() and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

function recap:RecordCombat(result, hitValue, ability, source, abilityId)
    local kind = resultKinds[result]
    if not kind or hitValue <= 0 then return end
    if not IsWorldReady(self) then
        trace.Sample("combat-event-skipped", "reason", "world-transition")
        return
    end

    -- Bound memory independently of fight length and reuse entries when the history wraps.
    local index = self.eventHead % MAX_EVENTS + 1
    local entry = self.events[index]
    if entry then
        if not self.overwrittenAt then trace.Event("combat-history-wrapped", "capacity", MAX_EVENTS) end
        self.overwrittenAt = entry.time
    else
        entry = {}
        self.events[index] = entry
    end
    entry.time = GetFrameTimeMilliseconds()
    entry.kind, entry.amount = kind, hitValue
    entry.name, entry.source, entry.abilityId = ability, source, abilityId
    entry.health = GetUnitPower(PLAYER, COMBAT_MECHANIC_FLAGS_HEALTH)
    entry.shield = self.readShield(PLAYER)
    self.eventHead, self.eventCount = index, math.min(self.eventCount + 1, MAX_EVENTS)
    trace.Sample("combat-history-sample", "kind", kind, "amount", hitValue,
        "health", entry.health, "shield", entry.shield, "combat-events", self.eventCount)
    if self.deathTime then self.needsRender = true end
end

function recap:Summarize()
    local earliest = self.deathTime - 1000 * self.lookbackSeconds
    local totals, events = {damage = 0, healing = 0, absorbed = 0}, {}
    for offset = 0, self.eventCount - 1 do
        local entry = self.events[(self.eventHead - offset - 1) % MAX_EVENTS + 1]
        if entry.time < earliest then break end
        totals[entry.kind] = totals[entry.kind] + entry.amount
        events[#events + 1] = entry
    end
    return totals, events, self.overwrittenAt and self.overwrittenAt >= earliest
end

function recap:SetLookback(seconds)
    seconds = tonumber(seconds) or self.defaultLookbackSeconds
    if seconds ~= seconds then seconds = self.defaultLookbackSeconds end
    seconds = math.max(MIN_LOOKBACK, math.min(MAX_LOOKBACK, math.floor(seconds + 0.5)))
    if self.lookbackSeconds == seconds then return end
    self.lookbackSeconds, self.eventOffset, self.needsRender = seconds, 0, true
    if self.lookbackSlider and self.lookbackSlider:GetValue() ~= seconds then
        self.syncingLookback = true
        self.lookbackSlider:SetValue(seconds)
        self.syncingLookback = false
    end
end

local function ReadAttacks()
    local attacks = {}
    for index = 1, GetNumKillingAttacks() do
        local name, damage, icon, killingBlow, castAge, duration, hits = GetKillingAttackInfo(index)
        local source
        if DoesKillingAttackHaveAttacker(index) then
            local attacker, _, _, _, _, _, _, minion, displayName = GetKillingAttackerInfo(index)
            source = attacker ~= "" and zo_strformat(SI_UNIT_NAME, attacker) or displayName
            if minion and minion ~= "" then
                minion = zo_strformat(SI_UNIT_NAME, minion)
                source = source and source ~= "" and minion .. " (" .. source .. ")" or minion
            end
        end
        attacks[index] = {
            name = name ~= "" and zo_strformat(SI_UNIT_NAME, name) or "Unknown attack",
            amount = damage, icon = icon, killingBlow = killingBlow, kind = "damage",
            ago = math.max(0, castAge - duration), hits = hits,
            source = source and source ~= "" and source or "Unknown source",
        }
    end
    table.sort(attacks, function(left, right)
        if left.ago ~= right.ago then return left.ago < right.ago end
        return left.killingBlow and not right.killingBlow
    end)
    return attacks
end

function recap:ApplyTheme()
    if not self.shade then return end
    local color = self.style.ThemeColor(self.style.colors.counterBackground)
    self.shade:SetCenterColor(color[1], color[2], color[3], self.settings.deathRecapBackdropOpacity / 100)
end

local function ClearButtonHover(animation)
    animation:Stop()
    animation:GetControl():SetAlpha(0)
end

function recap:SetButtonEnabled(button, enabled)
    button:SetEnabled(enabled)
    if not enabled then ClearButtonHover(self.buttonHover[button]) end
end

function recap:CreateView()
    local style = self.style
    local colors = style.colors
    self.horizontalLayout, self.buttonHover = {}, {}
    self.widthRatio = 1
    self.viewportWidth, self.viewportHeight = nil, nil
    local function TrackWidth(control, parent, width, x, y)
        self.horizontalLayout[#self.horizontalLayout + 1] = {
            control = control, parent = parent, width = width, x = x, y = y,
        }
        return control
    end
    local function Backdrop(parent, width, height, x, y, fill, edgeColor)
        return TrackWidth(style.Backdrop(parent, width, height, x, y, fill, edgeColor), parent, width, x, y)
    end
    local function Label(parent, text, x, y, width, height, size, color, align, bold)
        local label = style.Label(parent, width, height, x, y, size, color or colors.text, align, bold, true)
        label:SetDrawLayer(DL_TEXT)
        label:SetText(text)
        return TrackWidth(label, parent, width, x, y)
    end
    local function Button(parent, width, height, x, y, onClick, color)
        local button, label = style.Button(parent, width, height, x, y, onClick,
            {rounded = true, stretch = true, text = color, customHover = true})
        local highlight = style.Backdrop(button, width - 6, height - 6, 3, 3, colors.gold, colors.gold)
        highlight:ClearAnchors()
        highlight:SetAnchor(TOPLEFT, button, TOPLEFT, 3, 3)
        highlight:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -3, -3)
        highlight:SetDrawLayer(DL_CONTROLS)
        highlight:SetMouseEnabled(false)
        highlight:SetInheritAlpha(true)
        highlight:SetAlpha(0)
        local animation = ZO_AlphaAnimation:New(highlight)
        animation:SetMinMaxAlpha(0, BUTTON_HOVER_ALPHA)
        self.buttonHover[button] = animation

        button:SetHandler("OnMouseEnter", function()
            local state = button:GetState()
            if self.open and not button:IsControlHidden() and state ~= BSTATE_DISABLED and state ~= BSTATE_DISABLED_PRESSED then
                animation:FadeIn(0, BUTTON_HOVER_IN_MS)
            end
        end)
        button:SetHandler("OnMouseExit", function()
            if highlight:GetAlpha() > 0 then
                -- ESO scales the fade-out duration by the current alpha.
                animation:FadeOut(0, BUTTON_HOVER_OUT_MS / BUTTON_HOVER_ALPHA)
            else
                ClearButtonHover(animation)
            end
        end)
        button:SetHandler("OnEffectivelyHidden", function() ClearButtonHover(animation) end)
        return button, label
    end

    local root = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    root:SetHidden(true)
    root:SetAnchorFill(GuiRoot)
    root:SetDrawTier(DT_HIGH)
    root:SetDrawLayer(DL_OVERLAY)
    self.fade = ZO_AlphaAnimation:New(root)
    self.shade = WINDOW_MANAGER:CreateControl(nil, root, CT_BACKDROP)
    self.shade:SetDrawLayer(DL_BACKGROUND)
    self.shade:SetEdgeColor(0, 0, 0, 0)
    self.shade:SetAnchorFill(root)
    self:ApplyTheme()

    local panel = style.Backdrop(root, PANEL_WIDTH, PANEL_HEIGHT, 0, 0, colors.panel, colors.border)
    panel:ClearAnchors()
    panel:SetAnchor(CENTER, root, CENTER)
    style.RoundPanel(panel)

    local title = Label(panel, "You died", 28, 18, 410, 50, 34, colors.gold, nil, true)
    style.Caption(title, "You died")
    local toggle, toggleLabel = Button(panel, 270, 35, 614, 28, function() self:SetOpen(false) end, colors.gold)
    TrackWidth(toggle, panel, 270, 614, 28)
    style.SetLabelSize(toggleLabel, 16)
    self.toggleLabel = toggleLabel
    self.shade:SetMouseEnabled(true)

    local stats = style.Control(panel, CT_CONTROL, PANEL_WIDTH, 146, 0, 70)
    self.statsPanel = stats
    Backdrop(stats, 856, 2, 28, 0, colors.border, colors.border):SetDrawLayer(DL_CONTROLS)
    self.lookbackLabel = Label(stats, "", 28, 8, 290, 24, 17, colors.gold, nil, true)
    Label(stats, MIN_LOOKBACK .. "s", 328, 8, 30, 24, 14, colors.muted, TEXT_ALIGN_RIGHT)
    Label(stats, MAX_LOOKBACK .. "s", 848, 8, 36, 24, 14, colors.muted)
    Backdrop(stats, 470, 2, 368, 19, colors.border, colors.border):SetDrawLayer(DL_CONTROLS)
    local slider = style.Control(stats, CT_SLIDER, 470, 26, 368, 7)
    TrackWidth(slider, stats, 470, 368, 7)
    slider:SetOrientation(ORIENTATION_HORIZONTAL)
    slider:SetThumbFlushWithExtents(true)
    slider:SetThumbTexture(SLIDER_THUMB, SLIDER_THUMB, SLIDER_THUMB, 12, 18, 0, 0, 1, 1)
    style.Color(slider:GetThumbTextureControl(), colors.green)
    slider:SetDrawLayer(DL_CONTROLS)
    slider:SetMouseEnabled(true)
    slider:SetMinMax(MIN_LOOKBACK, MAX_LOOKBACK)
    slider:SetValueStep(1)
    slider:SetValue(self.lookbackSeconds)
    slider:SetHandler("OnValueChanged", function(_, value)
        if not self.open or self.syncingLookback then return end
        self:SetLookback(value)
        if self.settings.deathRecapRememberLookback then
            self.settings.deathRecapLookbackSeconds = self.lookbackSeconds
            self.configuredLookback = self.lookbackSeconds
        end
        if self:OwnsRespawnPrompt() and self.needsRender then self:Render() end
    end)
    slider:SetHandler("OnMouseWheel", function(control, delta)
        control:SetValue(math.max(MIN_LOOKBACK, math.min(MAX_LOOKBACK, self.lookbackSeconds + delta)))
    end)
    self.lookbackSlider = slider

    self.statLabels = {}
    for index, title in ipairs(statTitles) do
        local x = 28 + (index - 1) * 290
        local card = Backdrop(stats, 276, 68, x, 42, colors.counterBackground, colors.border)
        style.RoundPanel(card, 5, false)
        Label(card, title, 12, 5, 252, 23, 16, colors.muted)
        self.statLabels[index] = Label(card, "", 12, 27, 252, 36, 28, colors[eventColors[statKeys[index]]], nil, true)
    end

    self.killingBlow = Label(stats, "", 28, 117, 856, 28, 16, colors.gold, nil, true)
    local events = style.Control(panel, CT_CONTROL, PANEL_WIDTH, PANEL_HEIGHT - EVENTS_TOP, 0, EVENTS_TOP)
    self.eventsPanel = events
    self.eventHeading = Label(events, "Combat events", 28, 0, 371, 29, 18, colors.gold, nil, true)
    self.eventHeaders = {}
    for _, column in ipairs(EVENT_COLUMNS) do
        self.eventHeaders[column.key] = Label(events, column.title, 28 + column.x, 0, column.width, 29, 14,
            colors.muted, TEXT_ALIGN_RIGHT)
    end
    local function ScrollWheel(_, delta) self:ScrollTo(self.eventOffset - 3 * delta) end
    local list = style.Control(events, CT_CONTROL, 856, EVENT_LIST_HEIGHT, 28, EVENT_LIST_TOP)
    TrackWidth(list, events, 856, 28, EVENT_LIST_TOP)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", ScrollWheel)
    self.eventList = list
    self.emptyMessage = Label(list, "No events in this time range.", 12, 15, 820, 29, 16, colors.muted)
    self.rows = {}
    for index = 1, EVENT_ROWS do
        local fill = index % 2 == 0 and colors.panel or colors.counterBackground
        local row = Backdrop(list, 856, EVENT_ROW_HEIGHT, 0, (index - 1) * EVENT_ROW_STEP, fill, fill)
        row:SetDrawLayer(DL_CONTROLS)
        local icon = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
        icon:SetAnchor(LEFT, row, LEFT, 7, 0)
        icon:SetDimensions(27, 27)
        icon:SetDrawLayer(DL_TEXT)
        local view = {
            control = row, icon = icon,
            name = Label(row, "", 44, 1, 327, 21, 16, colors.text, nil, true),
            source = Label(row, "", 44, 21, 327, 18, 14, colors.muted),
        }
        for _, column in ipairs(EVENT_COLUMNS) do
            view[column.key] = Label(row, "", column.x, 0, column.width, EVENT_ROW_HEIGHT, 16,
                colors[column.color], TEXT_ALIGN_RIGHT, column.bold)
        end
        self.rows[index] = view
    end

    self.scrollTrack = Backdrop(events, 2, EVENT_LIST_HEIGHT, 893, EVENT_LIST_TOP, colors.border, colors.border)
    self.scrollTrack:SetDrawLayer(DL_CONTROLS)
    local scrollbar = style.Control(events, CT_SLIDER, 12, EVENT_LIST_HEIGHT, 888, EVENT_LIST_TOP)
    TrackWidth(scrollbar, events, 12, 888, EVENT_LIST_TOP)
    scrollbar:SetOrientation(ORIENTATION_VERTICAL)
    scrollbar:SetThumbFlushWithExtents(true)
    scrollbar:SetThumbTexture(SLIDER_THUMB, SLIDER_THUMB, SLIDER_THUMB, 10, 22, 0, 0, 1, 1)
    style.Color(scrollbar:GetThumbTextureControl(), colors.green)
    scrollbar:SetDrawLayer(DL_CONTROLS)
    scrollbar:SetMouseEnabled(true)
    scrollbar:SetMinMax(0, 1)
    scrollbar:SetValueStep(1)
    scrollbar:SetValue(0)
    scrollbar:SetHandler("OnValueChanged", function(_, value)
        if not self.syncingScrollbar then self:ScrollTo(value) end
    end)
    scrollbar:SetHandler("OnMouseWheel", ScrollWheel)
    self.scrollbar = scrollbar

    self.pageLabel = Label(events, "", 28, 291, 330, 25, 15, colors.muted)
    self.equipmentSummary = Label(events, "", 370, 291, 259, 25, 15, colors.text, nil, true)
    self.loss = Label(events, "", 638, 291, 246, 25, 15, colors.muted, TEXT_ALIGN_RIGHT)
    self.equipmentPieces = Label(events, "", 28, 318, 856, 35, 13, colors.muted)
    self.equipmentPieces:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    self.equipmentPieces:SetMaxLineCount(2)

    local respawn = style.Control(panel, CT_CONTROL, PANEL_WIDTH, 162, 0, RESPAWN_TOP)
    Backdrop(respawn, 856, 2, 28, 0, colors.border, colors.border):SetDrawLayer(DL_CONTROLS)
    self.respawnTitle = Label(respawn, "", 28, 6, 856, 28, 18, colors.gold, TEXT_ALIGN_CENTER, true)
    self.respawnDetail = Label(respawn, "", 28, 34, 856, 32, 15, colors.muted, TEXT_ALIGN_CENTER)
    self.soulGemLabel = Label(respawn, "Soul Gem preference", 28, 69, 295, 32, 16, colors.muted)
    self.soulGemButtons = {}
    for _, gem in ipairs(SOUL_GEMS) do
        local button, label = Button(respawn, gem.width, 32, gem.x, 69, function() self:PreferSoulGem(gem) end)
        style.SetLabelSize(label, 15)
        TrackWidth(button, respawn, gem.width, gem.x, 69)
        self.soulGemButtons[gem.id] = {control = button, label = label}
    end
    self.respawnButtons = {}
    for index = 1, 3 do
        local button, label = Button(respawn, 276, RESPAWN_BUTTON_HEIGHT, 28 + (index - 1) * 290, RESPAWN_BUTTON_TOP,
            function() self:ActivateRespawn(index) end)
        style.SetLabelSize(label, 17)
        button:SetHidden(true)
        self.respawnButtons[index] = {control = button, label = label}
    end
    self.respawnPanel = respawn
    self.control, self.panel = root, panel
end

function recap:ResizeToViewport()
    local width, height = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    if width <= 0 or height <= 0 or (width == self.viewportWidth and height == self.viewportHeight) then return end
    self.viewportWidth, self.viewportHeight = width, height

    -- Scale text and height together, then lay out the columns across the available width.
    local fraction = self.settings.deathRecapViewportPercent / 100
    local scale = fraction * math.min(width / PANEL_WIDTH, height / PANEL_HEIGHT)
    self.panel:SetScale(scale)
    local widthRatio = math.max(1, math.min(MAX_WIDTH_RATIO, fraction * width / (PANEL_WIDTH * scale)))
    if widthRatio == self.widthRatio then return end
    self.widthRatio, self.respawnButtonCount = widthRatio, nil

    local panelWidth = PANEL_WIDTH * widthRatio
    self.panel:SetWidth(panelWidth)
    self.statsPanel:SetWidth(panelWidth)
    self.respawnPanel:SetWidth(panelWidth)
    self.eventsPanel:SetWidth(panelWidth)
    for _, item in ipairs(self.horizontalLayout) do
        item.control:SetWidth(item.width * widthRatio)
        self.style.Anchor(item.control, TOPLEFT, item.parent, item.x * widthRatio, item.y)
    end
    self:LayoutEventColumns()
end

function recap:LayoutEventColumns()
    local style, settings, ratio = self.style, self.settings, self.widthRatio
    local reclaimedWidth = (settings.deathRecapShowHealth and 0 or 135) + (settings.deathRecapShowShield and 0 or 122)
    local iconInset = settings.deathRecapShowIcons and 44 or 12
    local x = EVENT_COLUMNS[1].x + reclaimedWidth
    self.eventHeading:SetWidth((371 + reclaimedWidth) * ratio)
    for _, column in ipairs(EVENT_COLUMNS) do
        local shown = not column.setting or settings[column.setting]
        local heading = self.eventHeaders[column.key]
        heading:SetHidden(not shown)
        if shown then style.Anchor(heading, TOPLEFT, self.eventsPanel, (28 + x) * ratio, 0) end
        for _, row in ipairs(self.rows) do
            row[column.key]:SetHidden(not shown)
            if shown then style.Anchor(row[column.key], TOPLEFT, row.control, x * ratio, 0) end
        end
        if shown then x = x + column.width + (column.key == "health" and 13 or 10) end
    end
    for _, row in ipairs(self.rows) do
        local width = (371 + reclaimedWidth - iconInset) * ratio
        row.name:SetWidth(width)
        row.source:SetWidth(width)
        style.Anchor(row.name, TOPLEFT, row.control, iconInset * ratio, 1)
        style.Anchor(row.source, TOPLEFT, row.control, iconInset * ratio, 21)
    end
end

function recap:Render()
    local totals, events, clipped = self:Summarize()
    local recorded = #events > 0
    local seconds = self.lookbackSeconds
    self.lookbackLabel:SetText(("Look back %d %s"):format(seconds, seconds == 1 and "second" or "seconds"))
    for index, key in ipairs(statKeys) do
        self.statLabels[index]:SetText(recorded and Amount(totals[key]) or "–")
    end

    local windowMs = 1000 * seconds
    local killingBlow = ""
    for _, attack in ipairs(self.attacks or {}) do
        if attack.ago <= windowMs then
            if attack.killingBlow then
                local source = self.settings.deathRecapShowSource and ("  ·  " .. attack.source) or ""
                killingBlow = "Killing blow  ·  " .. attack.name .. source
            end
            if not recorded then events[#events + 1] = attack end
        end
    end
    self.killingBlow:SetText(killingBlow)
    self.eventHeading:SetText(not recorded and #events > 0 and "Attacks reported by ESO" or "Combat events")
    local filter, order = self.settings.deathRecapEventFilter, self.settings.deathRecapEventOrder
    if filter ~= self.eventFilter or order ~= self.eventOrder then self.eventOffset = 0 end
    self.eventFilter, self.eventOrder = filter, order
    local displayed = {}
    for _, event in ipairs(events) do
        if filter == "all" or filter == "damage" and event.kind == "damage"
            or filter == "recovery" and event.kind ~= "damage" then displayed[#displayed + 1] = event end
    end
    if order == "oldest" then
        for index = 1, math.floor(#displayed / 2) do
            local opposite = #displayed - index + 1
            displayed[index], displayed[opposite] = displayed[opposite], displayed[index]
        end
    elseif order == "largest" then
        table.sort(displayed, function(left, right)
            if left.amount ~= right.amount then return left.amount > right.amount end
            return (left.ago or self.deathTime - left.time) < (right.ago or self.deathTime - right.time)
        end)
    end
    if not recorded and #events > 0 then
        trace.Sample("recap-native-history", "displayed-attacks", #displayed, "order", order)
    end
    local emptyMessage = filter == "damage" and "No damage in this time range."
        or filter == "recovery" and "No healing or absorption in this time range." or "No events in this time range."
    self.emptyMessage:SetText(emptyMessage)
    self.displayEvents, self.historyClipped = displayed, clipped
    self:LayoutEventColumns()
    self:RenderEvents()
    local lost = self.settings.deathRecapShowTelVar and GetNumTelvarStonesLost() or 0
    self.loss:SetText(lost > 0 and ("Tel Var Stones lost  %s"):format(Amount(lost)) or "")
    self.renderedAttacks, self.needsRender = self.attacks, false
end

function recap:ScrollTo(offset)
    if not self.open or not self.displayEvents then return end
    offset = math.max(0, math.min(self.maxEventOffset or 0, math.floor(offset + 0.5)))
    if offset == self.eventOffset then return end
    self.eventOffset = offset
    self:RenderEvents()
end

function recap:RenderEvents()
    local style = self.style
    local events = self.displayEvents
    local count = #events
    local maximum = math.max(0, count - EVENT_ROWS)
    self.eventOffset = math.min(self.eventOffset, maximum)
    local scrollable = maximum > 0
    self.syncingScrollbar = true
    if self.maxEventOffset ~= maximum then
        self.maxEventOffset = maximum
        self.scrollbar:SetMinMax(0, math.max(1, maximum))
    end
    self.scrollbar:SetValue(self.eventOffset)
    self.syncingScrollbar = false
    self.scrollTrack:SetHidden(not scrollable)
    self.scrollbar:SetHidden(not scrollable)
    self.pageLabel:SetText(count > 0 and ("%d–%d of %d%s"):format(self.eventOffset + 1,
        math.min(self.eventOffset + EVENT_ROWS, count), count, self.historyClipped and "  ·  History limit reached" or "") or "")
    self.emptyMessage:SetHidden(count > 0)
    for index, row in ipairs(self.rows) do
        local event = events[self.eventOffset + index]
        row.control:SetHidden(not event)
        if event then
            local icon = self.settings.deathRecapShowIcons
                and (event.icon or (event.abilityId and event.abilityId > 0 and GetAbilityIcon(event.abilityId)))
            row.icon:SetHidden(not icon or icon == "")
            if icon and icon ~= "" then row.icon:SetTexture(icon) end
            local name = event.name
            if not name or name == "" then
                name = event.abilityId and event.abilityId > 0 and GetAbilityName(event.abilityId, PLAYER)
            end
            row.name:SetText(name and name ~= "" and zo_strformat(SI_UNIT_NAME, name) or "Unknown ability")
            style.Color(row.name, event.killingBlow and style.colors.gold or style.colors.text)
            local detail = eventLabels[event.kind]
            if event.hits and event.hits > 1 then detail = detail .. ("  ·  %d hits"):format(event.hits) end
            if self.settings.deathRecapShowSource then
                local source = event.source and event.source ~= "" and zo_strformat(SI_UNIT_NAME, event.source) or "Unknown source"
                detail = source .. "  ·  " .. detail
            end
            row.source:SetText(detail)
            local age = event.ago or self.deathTime - event.time
            row.time:SetText(("%.1fs"):format(age / 1000))
            row.amount:SetText(Amount(event.amount))
            row.health:SetText(event.health ~= nil and Amount(event.health) or "–")
            row.shield:SetText(event.shield ~= nil and Amount(event.shield) or "–")
            style.Color(row.amount, style.colors[eventColors[event.kind]])
        end
    end
end

function recap:OwnsRespawnPrompt()
    return self.control and not self.control:IsHidden()
end

function recap:UpdateEquipmentCondition()
    if not self.equipmentDirty then return end
    self.equipmentDirty = false
    local showEquipment = self.settings.deathRecapShowEquipment
    local showPieces = showEquipment and self.settings.deathRecapShowEquipmentPieces
    self.equipmentSummary:SetHidden(not showEquipment)
    self.equipmentPieces:SetHidden(not showPieces)
    if not showEquipment then return end
    local damaged, total, pieces = 0, 0, {}
    local lowest = self.readEquipmentCondition(function(slot, condition)
        total = total + 1
        if showPieces then
            local name = GetString("SI_EQUIPSLOT", slot)
            if name == "" then name = GetItemName(BAG_WORN, slot) end
            pieces[#pieces + 1] = ("%s %d%%"):format(name, condition)
        end
        if condition < 100 then damaged = damaged + 1 end
    end)

    local summary = total > 0 and ("Equipment damage  ·  %d/%d"):format(damaged, total) or "No durable equipment"
    self.equipmentSummary:SetText(summary)
    local style = self.style
    style.Color(self.equipmentSummary, lowest == 0 and style.colors.red
        or damaged > 0 and style.colors.cooldownText or style.colors.text)
    if showPieces then
        if DidDeathCauseDurabilityDamage() then pieces[#pieces + 1] = "This death caused wear" end
        self.equipmentPieces:SetText(table.concat(pieces, "  ·  "))
    end
end

function recap:SuppressNativePrompt(control)
    if control == self.nativePrompt then return end
    if self.nativePrompt then self.nativePrompt:SetAlpha(self.nativePromptAlpha) end
    self.nativePrompt = control
    if control then
        -- Keep ESO's death scene, button callbacks, and binding layer running.
        self.nativePromptAlpha = control:GetAlpha()
        control:SetAlpha(0)
    end
end

local function IsRespawnHere(kind, option)
    return option.slot == 1 and (kind == "Death" or kind == "ImperialPvE")
end

local function RespawnLabel(kind, option)
    if kind == "Resurrect" then
        return option.slot == 1 and "Accept Revive" or "Decline Revive"
    end
    if IsRespawnHere(kind, option) then
        local cost = option.name ~= GetString(SI_DEATH_PROMPT_HERE) and option.tooltipName or nil
        return "Respawn Here", cost
    end
    if (kind == "Death" and option.slot == 2)
        or (kind == "ReleaseOnly" and option.name == GetString(SI_DEATH_PROMPT_WAYSHRINE)) then
        return "Respawn at Wayshrine"
    end
    return option.tooltipName
end

function recap:UpdateRespawn()
    local style = self.style
    local prompt = hud.interactionPanel:ReadDeathPrompt()
    local title, detail = "Respawn", "Waiting for respawn options…"
    local options = prompt and prompt.options or {}
    self:SuppressNativePrompt(prompt and prompt.source)
    if IsResurrectPending() then
        local character, timeLeft, account = GetPendingResurrectInfo()
        title = zo_strformat(SI_DEATH_PROMPT_RESURRECT_TEXT, ZO_GetPrimaryPlayerName(account, character))
        detail = ("Revive offer expires in %ds"):format(math.max(0, math.ceil(timeLeft / 1000)))
        if not prompt or prompt.kind ~= "Resurrect" then options = {} end
    elseif prompt then
        title = prompt.title
        detail = prompt.detail or ""
        if prompt.kind == "Resurrect" then
            title, options = "Respawn", {}
        elseif prompt.kind == "InEncounter" then
            detail = GetString(SI_DEATH_PROMPT_IN_ENCOUNTER)
        elseif IsUnitBeingResurrected(PLAYER) then
            detail = "A revive is in progress…"
        end
    end

    self.canChooseSoulGem = false
    local count = #options
    for index, view in ipairs(self.respawnButtons) do
        local option = options[index]
        view.option = option
        if option then
            if IsRespawnHere(prompt.kind, option) then self.canChooseSoulGem = option.enabled end
            local label, cost = RespawnLabel(prompt.kind, option)
            if cost and detail == "" then detail = cost end
            if self.settings.deathRecapShowRespawnKeys and option.key ~= "" then label = option.key .. "   " .. label end
            if self.respawnButtonCount ~= count then
                local gap = 14 * self.widthRatio
                local width = math.floor((856 * self.widthRatio - (count - 1) * gap) / count)
                view.control:SetWidth(width)
                style.Anchor(view.control, TOPLEFT, self.respawnPanel, 28 * self.widthRatio + (index - 1) * (width + gap),
                    RESPAWN_BUTTON_TOP)
            end
            if view.label:GetText() ~= label then view.label:SetText(label) end
            if view.enabled ~= option.enabled then
                view.enabled = option.enabled
                self:SetButtonEnabled(view.control, option.enabled)
                style.Color(view.label, option.enabled and style.colors.gold or style.colors.muted)
            end
        end
        view.control:SetHidden(not option)
    end
    self.respawnButtonCount = count
    if self.respawnTitle:GetText() ~= title then self.respawnTitle:SetText(title) end
    if self.respawnDetail:GetText() ~= detail then self.respawnDetail:SetText(detail) end
end

function recap:UpdateSoulGems()
    local shown = self.settings.deathRecapShowSoulGems
    if self.soulGemControlsShown ~= shown then
        self.soulGemControlsShown = shown
        self.soulGemLabel:SetHidden(not shown)
        for _, button in pairs(self.soulGemButtons) do button.control:SetHidden(not shown) end
    end
    if not shown then return end
    if self.soulGemsDirty then
        local counts = {}
        for _, gem in ipairs(SOUL_GEMS) do counts[gem.id] = 0 end
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local itemId = GetItemId(BAG_BACKPACK, slot)
            if counts[itemId] then
                counts[itemId] = counts[itemId] + GetSlotStackSize(BAG_BACKPACK, slot)
            end
        end
        self.soulGemCounts, self.soulGemsDirty = counts, false
    end

    local preference = GetSoulGemPreference()
    local style = self.style
    for _, gem in ipairs(SOUL_GEMS) do
        local button = self.soulGemButtons[gem.id]
        local count = self.soulGemCounts[gem.id]
        local enabled = self.canChooseSoulGem and count > 0
        local preferred = preference == tostring(gem.choice)
        local text = gem.name .. "  " .. Amount(count) .. (preferred and "  · First" or "")
        if button.label:GetText() ~= text then button.label:SetText(text) end
        if button.enabled ~= enabled or button.preferred ~= preferred then
            button.enabled, button.preferred = enabled, preferred
            self:SetButtonEnabled(button.control, enabled)
            style.Color(button.label, enabled and (preferred and style.colors.gold or style.colors.text) or style.colors.muted)
        end
    end
end

function recap:PreferSoulGem(gem)
    if not IsWorldReady(self) or not self.settings.deathRecapShowSoulGems or not self.open
        or not self:OwnsRespawnPrompt() or not IsUnitDead(PLAYER) or ZO_Dialogs_IsShowingDialog() then return end
    self:UpdateSoulGems()
    if not self.soulGemButtons[gem.id].enabled then return end
    local previous, choice = GetSoulGemPreference(), tostring(gem.choice)
    if previous == choice then return end
    -- Revive() uses ESO's first-choice setting and does not accept an inventory slot.
    SetSoulGemPreference(choice)
    if GetSoulGemPreference() == choice then
        if previous ~= self.appliedSoulGemChoice then self.previousSoulGemChoice = previous end
        self.appliedSoulGemChoice = choice
    end
    self:UpdateSoulGems()
end

function recap:RestoreSoulGemPreference()
    local previous, applied = self.previousSoulGemChoice, self.appliedSoulGemChoice
    if previous and previous ~= applied and GetSoulGemPreference() == applied then
        SetSoulGemPreference(previous)
    end
    self.previousSoulGemChoice, self.appliedSoulGemChoice = nil, nil
end

function recap:ActivateRespawn(index)
    if not IsWorldReady(self) or not self.open or not self:OwnsRespawnPrompt()
        or not IsUnitDead(PLAYER) or ZO_Dialogs_IsShowingDialog() then return end
    local shown = self.respawnButtons[index].option
    local prompt = hud.interactionPanel:ReadDeathPrompt()
    local current = prompt and prompt.options[index]
    if current and shown and current.button == shown.button and current.enabled
        and (prompt.kind == "Resurrect") == IsResurrectPending()
        and (prompt.kind ~= "Resurrect" or prompt.title == self.respawnTitle:GetText()) then
        trace.Event("respawn-selected", "kind", prompt.kind, "slot", current.slot)
        current.button:OnClicked()
    end
end

local function IsDeathHudShowing()
    return HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()
end

function recap:UnlockCursor()
    if IsGameCameraActive() and not IsGameCameraUIModeActive() and SCENE_MANAGER:SetInUIMode(true) then
        self.ownsCursor = true
        SCENE_MANAGER:ShowBaseScene()
    end
end

function recap:RestoreCursor()
    if not self.ownsCursor then return end
    self.ownsCursor = nil
    if IsDeathHudShowing() and IsGameCameraUIModeActive() and not ZO_Dialogs_IsShowingDialog() then
        SCENE_MANAGER:SetInUIMode(false)
    end
end

function recap:Update()
    if not IsWorldReady(self) then return end
    if not IsUnitDead(PLAYER) then
        self:Reset()
        return
    end
    local visible = IsDeathHudShowing() and not ZO_Dialogs_IsShowingDialog()
        and (not IsSpectatorCameraActive() or IsResurrectPending())
    if not visible then
        if self.closing then
            self:SetOpen(false, true)
            return
        end
        self.control:SetHidden(true)
        self:SuppressNativePrompt(nil)
        if IsSpectatorCameraActive() then self:RestoreCursor() end
        return
    end
    if self.closing then return end

    local opening = self.control:IsHidden()
    self:ResizeToViewport()
    local key = ZO_Keybindings_GetHighestPriorityBindingStringFromAction("DEATH_RECAP_TOGGLE")
    local toggleText = key and key ~= "" and (key .. "   Hide death screen") or "Hide death screen"
    if self.toggleLabel:GetText() ~= toggleText then self.toggleLabel:SetText(toggleText) end
    self:UpdateRespawn()
    self:UpdateSoulGems()
    self:UpdateEquipmentCondition()
    if self.needsRender or self.attacks ~= self.renderedAttacks then
        self:Render()
    end
    if self.fadePending then
        local fadeOption = self.fadePending
        self.fadePending = nil
        self.fade:FadeIn(0, FADE_IN_MS, fadeOption)
    else
        self.control:SetHidden(false)
    end
    if opening and self.settings.deathRecapUnlockCursor then self:UnlockCursor() end
end

function recap:FinishHide()
    self.closing = nil
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    if self.control then self.control:SetHidden(true) end
    self:SuppressNativePrompt(nil)
    self:RestoreCursor()
end

function recap:SetOpen(open, immediate)
    if open == self.open and not (immediate and self.closing) then return end
    if open and not IsWorldReady(self) then return end
    trace.Event("recap-view", "open", open, "immediate", immediate == true)
    self.open = open
    if open then
        if not self.control then self:CreateView() end
        local reversing = self.closing
        self.closing = nil
        if reversing then self.fade:Stop() end
        self.needsRender = true
        if self.settings.deathRecapAnimate then
            self.fadePending = reversing and ZO_ALPHA_ANIMATION_OPTION_USE_CURRENT_ALPHA or ZO_ALPHA_ANIMATION_OPTION_FORCE_ALPHA
        else
            self.control:SetAlpha(1)
        end
        local function MarkInventoryDirty() self.soulGemsDirty, self.equipmentDirty = true, true end
        MarkInventoryDirty()
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE, MarkInventoryDirty)
        hud.RegisterInventoryEvent(NAME, BAG_BACKPACK, function() self.soulGemsDirty = true end)
        hud.RegisterInventoryEvent(NAME, BAG_WORN, function() self.equipmentDirty = true end)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEATH_INFO_UPDATE, function() self.equipmentDirty = true end)
        if not reversing then EVENT_MANAGER:RegisterForUpdate(NAME, 100, function() self:Update() end) end
        self:Update()
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_INVENTORY_FULL_UPDATE)
        hud.UnregisterInventoryEvent(NAME, BAG_BACKPACK)
        hud.UnregisterInventoryEvent(NAME, BAG_WORN)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_DEATH_INFO_UPDATE)
        self.fadePending = nil
        if not immediate and self.settings.deathRecapAnimate and self.control
            and not self.control:IsHidden() and self.control:GetAlpha() > 0 then
            self.closing = true
            self.fade:FadeOut(0, FADE_OUT_MS, ZO_ALPHA_ANIMATION_OPTION_USE_CURRENT_ALPHA, function()
                if self.closing then self:FinishHide() end
            end)
        else
            self:FinishHide()
            if self.fade then self.fade:Stop() end
        end
    end
end

function recap:OnDeath()
    if not self.enabled or self.deathTime or not IsWorldReady(self) or not IsUnitDead(PLAYER) then return end
    self.deathTime = GetFrameTimeMilliseconds()
    trace.Event("recap-start", "combat-events", self.eventCount,
        "auto-open", self.settings.deathRecapOpenAutomatically == true)
    self:SetLookback(self.settings.deathRecapLookbackSeconds)
    self.eventOffset = 0
    self.attacks = ReadAttacks()
    trace.Event("recap-attack-data", "killing-attacks", #self.attacks)
    -- Keep the native recap button available to reopen our screen, including on deaths without attack data.
    DEATH:SetDeathRecapToggleButtonsEnabled(true)
    if self.settings.deathRecapOpenAutomatically then self:SetOpen(true) end
end

function recap:Reset()
    local wasDead = self.deathTime ~= nil
    self.events, self.eventHead, self.eventCount, self.overwrittenAt = {}, 0, 0, nil
    self.deathTime, self.attacks, self.renderedAttacks, self.displayEvents = nil, nil, nil, nil
    self:RestoreSoulGemPreference()
    self:SetOpen(false, true)
    if wasDead then DEATH:SetDeathRecapToggleButtonsEnabled(DEATH_RECAP:IsDeathRecapAvailable()) end
end

function recap:Configure(settings)
    self.settings = settings
    if self.configuredLookback ~= settings.deathRecapLookbackSeconds then
        self.configuredLookback = settings.deathRecapLookbackSeconds
        self:SetLookback(self.configuredLookback)
    end
    if self.configuredViewport ~= settings.deathRecapViewportPercent then
        self.configuredViewport = settings.deathRecapViewportPercent
        self.viewportWidth = nil
    end
    self.needsRender, self.equipmentDirty = true, true
    self:ApplyTheme()
    if not settings.deathRecapShowSoulGems then self:RestoreSoulGemPreference() end
    if not settings.deathRecapUnlockCursor then self:RestoreCursor() end
    if self.control and not settings.deathRecapAnimate then
        if self.closing then
            self:SetOpen(false, true)
        elseif self.open then
            self.fade:Stop()
            self.fadePending = nil
            self.control:SetAlpha(1)
        end
    end
    local enabled = settings.enabled and settings.showDeathRecap
    if enabled == self.enabled then return end
    self.enabled = enabled
    DEATH_RECAP_FRAGMENT:SetHiddenForReason(NAME, enabled)
    if enabled then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, function(_, result, _, ability, _, _, source, _, _, _, hitValue,
            _, _, _, _, _, abilityId)
            if not self.deathTime or GetFrameTimeMilliseconds() == self.deathTime then
                self:RecordCombat(result, hitValue, ability, source, abilityId)
            end
        end)
        EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
        self:OnDeath()
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_COMBAT_EVENT)
        self:Reset()
    end
end

function recap:Initialize(style, readShield, readEquipmentCondition, isHudActive)
    self.style = style
    self.isHudActive = isHudActive
    self.readShield = readShield
    self.readEquipmentCondition = readEquipmentCondition
    self.open = false
    self:Reset()
    local nativeIsOpen = DEATH_RECAP.IsWindowOpen
    DEATH_RECAP.IsWindowOpen = function(manager)
        if self.enabled and self.deathTime then return self.open end
        return nativeIsOpen(manager)
    end
    -- Route the existing recap button and keybind without changing ESO's saved preference.
    ZO_PreHook(DEATH_RECAP, "SetWindowOpen", function(_, open)
        if not self.enabled or not self.deathTime then return false end
        self:SetOpen(open)
        return true
    end)
    ZO_PreHook(DEATH_RECAP_TOGGLE, "Toggle", function()
        if not self.enabled or not self.deathTime then return false end
        self:SetOpen(not self.open)
        return true
    end)
    local nativeHide = DEATH_RECAP_TOGGLE.Hide
    DEATH_RECAP_TOGGLE.Hide = function(toggle)
        -- The native hide binding doubles as the cursor key. Let it reach cursor mode.
        if self.enabled and self.deathTime then return false end
        return nativeHide(toggle)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEAD, function() self:OnDeath() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, function() self:Reset() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function() self:Reset() end)
    DEATH_RECAP:RegisterCallback("OnDeathRecapAvailableChanged", function(available)
        if not self.enabled or not self.deathTime or not IsWorldReady(self) or not IsUnitDead(PLAYER) then return end
        self.attacks = ReadAttacks()
        trace.Event("recap-attack-data", "available", available, "killing-attacks", #self.attacks)
        if not available then DEATH:SetDeathRecapToggleButtonsEnabled(true) end
    end)
end
