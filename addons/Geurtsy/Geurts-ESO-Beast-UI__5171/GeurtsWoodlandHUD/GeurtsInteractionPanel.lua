local hud = GeurtsESOBeast.hud
local trace = GeurtsESOBeast.log.For("HUD", "Interaction")
hud.interactionPanel = {}
local panel = hud.interactionPanel

local TRAVEL_UPDATE = "GeurtsWoodlandHUDTravelPrompt"
local TRAVEL_DIALOGS = {"FAST_TRAVEL_CONFIRM", "RECALL_CONFIRM", "TRAVEL_TO_HOUSE_CONFIRM"}
local PLAYER_DIALOG = "GEURTS_WOODLAND_PLAYER_ACTIONS"
local PLAYER_UNIT_TAG = "reticleoverplayer"
local INSET_X, INSET_Y, GAP = 14, 4, 2
local MIN_FONT_SIZE, MAX_FONT_SIZE = 11, 16
local WARNING = {1, 0.55, 0.41, 1}

local function IsVisible(control)
    return control and not control:IsControlHidden()
end

local function ReadLabel(label)
    if IsVisible(label) then
        local text = label:GetText()
        if text and text:find("%S") then return text end
    end
end

local function AddOption(prompt, button, canClick, slot)
    if not IsVisible(button) or not button.nameText or button.nameText == "" then return end
    local prefix = ReadLabel(button:GetNamedChild("ReviveText"))
    prompt.options[#prompt.options + 1] = {
        button = button,
        name = button.nameText,
        tooltipName = prefix and (prefix .. " " .. button.nameText) or button.nameText,
        key = ReadLabel(button.keyLabel) or "",
        enabled = button:IsEnabled(),
        canClick = canClick,
        slot = slot,
    }
    prompt.originals[button] = canClick
end

function panel:ReadDeathPrompt(includeRecap)
    local kind = DEATH and DEATH.currentType
    local deathType = kind and DEATH.types[kind]
    if not deathType or not IsVisible(deathType.control) then return end
    local prompt = {source = deathType.control, kind = kind, options = {}, originals = {}, title = "Respawn"}
    for index = 1, 3 do AddOption(prompt, deathType.buttons[index], true, index) end
    if includeRecap and #prompt.options > 0 then
        AddOption(prompt, deathType.deathRecapToggleButton, true)
    end
    local message = deathType.control:GetNamedChild("Message")
    local messageText = message and message.GetText and ReadLabel(message)
    if messageText then
        prompt.title = messageText
        prompt.originals[message] = false
    end
    prompt.detail = ReadLabel(deathType.cyclicRespawnLabel)
    if prompt.detail then prompt.originals[deathType.cyclicRespawnLabel] = false end
    if kind == "Resurrect" and IsResurrectPending() then
        local _, timeLeft = GetPendingResurrectInfo()
        prompt.detail = ("Revive offer expires in %ds"):format(math.max(0, math.ceil(timeLeft / 1000)))
        prompt.originals[deathType.timerCooldown] = false
    elseif (kind == "AvA" or kind == "ImperialPvP") and IsVisible(deathType.timerCooldown) then
        local _, timeLeft = GetDeathInfo()
        prompt.detail = ZO_FormatTimeMilliseconds(timeLeft, TIME_FORMAT_STYLE_SHOW_LARGEST_TWO_UNITS,
            TIME_FORMAT_PRECISION_SECONDS)
        prompt.originals[deathType.timerCooldown] = false
    end
    return prompt
end

function panel:ReadHudPrompt()
    if ZO_Dialogs_IsShowingDialog() or hud.deathRecap:OwnsRespawnPrompt() then return end
    local death = self:ReadDeathPrompt(true)
    if death then
        if self.settings.showHudRespawnPrompt and next(death.originals) then return death end
        return
    end

    if not self.settings.showWorldInteractionPrompt or not IsGameCameraActive() or IsGameCameraUIModeActive() then return end
    if not IsVisible(RETICLE.interact) then
        local title = ReadLabel(RETICLE.nonInteractText)
        if title then
            return {source = RETICLE.nonInteract, title = title, options = {}, originals = {[RETICLE.nonInteract] = false}}
        end
        return
    end
    local prompt = {
        source = RETICLE.interact,
        title = ReadLabel(RETICLE.interactContext),
        detail = ReadLabel(RETICLE.additionalInfo),
        options = {},
        originals = {[RETICLE.interact] = false},
    }
    AddOption(prompt, RETICLE.interactKeybindButton, false)
    if #prompt.options == 0 then return end
    local _, _, _, owned, _, _, _, criminal = GetGameCameraInteractableActionInfo()
    local warning = criminal and "Criminal action" or (owned and "Owned")
    if not prompt.options[1].enabled then
        warning = warning and (warning .. "  ·  Unavailable") or "Unavailable"
    end
    if warning then
        prompt.detail = prompt.detail and (warning .. "  ·  " .. prompt.detail) or warning
        prompt.warning = warning
    end
    return prompt
end

function panel:ReadPlayerPrompt()
    local manager = PLAYER_TO_PLAYER
    if not self.playerEnabled or not self.settings.showPlayerInteractionPrompt
        or not IsGameCameraActive() or IsGameCameraUIModeActive() or ZO_Dialogs_IsShowingDialog()
        or IsUnitDead("player") or manager.isInteracting or not IsVisible(manager.container)
        or SHARED_INFORMATION_AREA:IsSuppressed() or INTERACTIVE_WHEEL_MANAGER:IsInteracting()
        or manager.showingGamepadResponseMenu then return end

    local title = ReadLabel(manager.targetLabel)
    local detailLabel = manager.resurrectable and manager.pendingResurrectInfo or manager.additionalInfo
    local detail = ReadLabel(detailLabel)
    local prompt = {
        source = manager.container,
        title = title,
        detail = detail,
        showKeys = manager.resurrectable or manager.showingResponsePrompt,
        response = manager.showingResponsePrompt and manager.incomingQueue[1],
        options = {},
        originals = {},
    }
    -- The target label also anchors subtitles. Hide its text without moving its control.
    if title then prompt.originals[manager.targetLabel] = false end
    if detail then prompt.originals[detailLabel] = false end
    AddOption(prompt, manager.actionKeybindButton, false)
    if manager.showingResponsePrompt then
        AddOption(prompt, manager.promptKeybindButton1, true)
        AddOption(prompt, manager.promptKeybindButton2, true)
    end
    if #prompt.options > 0 or detail then return prompt end
end

function panel:SuppressOriginals(originals)
    for control, saved in pairs(self.suppressed) do
        if originals[control] == nil then
            control:SetAlpha(saved.alpha)
            if saved.mouse ~= nil then control:SetMouseEnabled(saved.mouse) end
            self.suppressed[control] = nil
        end
    end
    for control, hideMouse in pairs(originals) do
        if not self.suppressed[control] then
            local saved = {alpha = control:GetAlpha()}
            if hideMouse then
                saved.mouse = control:IsMouseEnabled()
                control:SetMouseEnabled(false)
            end
            self.suppressed[control] = saved
            control:SetAlpha(0)
        end
    end
end

local function EnableWrapping(label)
    label:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    label:SetMaxLineCount(0)
end

function panel:CreatePromptView()
    local style = self.style
    local view = {control = style.Control(self.control, CT_CONTROL, 1, 1, 0, 0), rows = {}}
    view.control:SetHidden(true)
    view.face, view.restartPulse = self:CreatePromptBackdrop(view.control, true)
    style.Anchor(view.face, CENTER, view.control, 0, 0)
    view.face:SetHidden(false)
    view.title = style.Label(view.face, 1, 1, INSET_X, 0, MAX_FONT_SIZE, style.colors.gold, nil, true, true)
    view.detail = style.Label(view.face, 1, 1, INSET_X, 0, MAX_FONT_SIZE, style.colors.text, nil, false, true)
    EnableWrapping(view.title)
    EnableWrapping(view.detail)
    view.title:SetDrawLayer(DL_TEXT)
    view.detail:SetDrawLayer(DL_TEXT)
    return view
end

function panel:Initialize(parent, style, settings)
    trace.Event("initialize")
    self.settings = settings
    self.style, self.suppressed, self.travelViews = style, {}, {}
    self.control = style.Control(parent, CT_CONTROL, 1, 1, 0, 0)
    self.control:SetClampedToScreen(true)
    self.control:SetDrawLayer(DL_OVERLAY)
    self.control:SetHidden(true)
    self.normalView = self:CreatePromptView()
    self.playerView = self:CreatePromptView()
    self:HookPlayerInteraction()
    SecurePostHook(_G, "ZO_Dialogs_ShowDialog", function(name, data, _, isGamepad)
        if not self.watchingTravel or isGamepad or not data then return end
        for _, travelName in ipairs(TRAVEL_DIALOGS) do
            if name == travelName then
                -- ESO also calls ShowDialog to queue requests. Only attach to the one it actually showed.
                local shown = ZO_Dialogs_FindDialog(name)
                if shown and shown.data == data then self:UpdateTravel("native-show") end
                return
            end
        end
    end)
end

function panel:CreatePromptBackdrop(parent, grow)
    local style = self.style
    local control = style.Backdrop(parent, 1, 1, 0, 0, style.colors.panel, style.colors.border)
    style.RoundPanel(control)
    control:SetInheritAlpha(false)
    control:SetHidden(true)
    local function StartPulse()
        if not self.settings.animateInteractionPrompts then return end
        local started = GetFrameTimeSeconds()
        style.Pulse(control, 0, 2, grow)
        control:SetHandler("OnUpdate", function(_, now)
            local elapsed = self.settings.animateInteractionPrompts and now - started or math.huge
            if not style.Pulse(control, elapsed, 2, grow) then
                control:SetHandler("OnUpdate", nil)
            end
        end)
    end
    control:SetHandler("OnEffectivelyShown", StartPulse)
    control:SetHandler("OnEffectivelyHidden", function()
        control:SetHandler("OnUpdate", nil)
        style.Pulse(control, math.huge, 2, grow)
    end, "GeurtsInteractionPulse")
    return control, StartPulse
end

function panel:CreateRow(view)
    local style = self.style
    local button = style.Control(view.face, CT_BUTTON, 1, 1, 0, 0)
    local key = style.Label(button, 1, 1, 0, 0, 12, style.colors.gold, TEXT_ALIGN_CENTER, true, true)
    local keycap = style.Backdrop(button, 1, 1, 0, 0, style.colors.counterBackground, style.colors.border)
    keycap:ClearAnchors()
    keycap:SetAnchorFill(key)
    style.RoundPanel(keycap, 3, false)
    local name = style.Label(button, 1, 1, 0, 0, 14, style.colors.text, nil, true, true)
    key:SetDrawLayer(DL_TEXT)
    name:SetDrawLayer(DL_TEXT)
    EnableWrapping(key)
    EnableWrapping(name)
    local row = {button = button, key = key, name = name, keycap = keycap}
    style.Hover(button, function() return row.clickable end)
    button:SetHandler("OnMouseEnter", function(control)
        if row.tooltip then ZO_Tooltips_ShowTextTooltip(control, TOP, row.tooltip) end
    end)
    local function ClearTooltip(control)
        if InformationTooltip and InformationTooltip:GetOwner() == control then ZO_Tooltips_HideTextTooltip() end
    end
    button:SetHandler("OnMouseExit", ClearTooltip)
    button:SetHandler("OnEffectivelyHidden", ClearTooltip)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    button:SetHandler("OnClicked", function(_, mouseButton)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not row.clickable or not self.active then return end
        local readPrompt = view == self.playerView and self.ReadPlayerPrompt or self.ReadHudPrompt
        local current = readPrompt(self)
        local shown = view.prompt
        if not shown or not current or current.source ~= shown.source or current.kind ~= shown.kind
            or current.response ~= shown.response or (not current.response and current.title ~= shown.title) then return end
        for _, option in ipairs(current.options) do
            if option.button == row.source and option.name == row.name:GetText() and option.canClick and option.enabled then
                option.button:OnClicked()
                return
            end
        end
    end)
    return row
end

function panel:RenderPrompt(view, prompt)
    local previous = view.prompt
    if (previous ~= nil) ~= (prompt ~= nil) then
        trace.Event("prompt-visibility", prompt ~= nil)
    end
    view.prompt = prompt
    view.control:SetHidden(not prompt)
    if not prompt then return end
    local oldAction = previous and previous.options[1]
    local newAction = prompt.options[1]
    if previous and (previous.source ~= prompt.source or previous.title ~= prompt.title
        or (oldAction and oldAction.name) ~= (newAction and newAction.name)) then
        view.restartPulse()
    end
    local style = self.style
    view.title:SetHidden(not prompt.title)
    view.title:SetText(prompt.title or "")
    local showDetail = prompt.kind or prompt.showKeys or self.settings.showInteractionDetail
    view.detailText = showDetail and prompt.detail or prompt.warning
    view.detail:SetHidden(not view.detailText)
    view.detail:SetText(view.detailText or "")
    style.Color(view.detail, prompt.warning and WARNING or style.colors.text)
    for index, option in ipairs(prompt.options) do
        local row = view.rows[index] or self:CreateRow(view)
        view.rows[index] = row
        row.source = option.button
        row.tooltip = (prompt.title and prompt.title .. "\n" or "") .. option.tooltipName
            .. (prompt.detail and "\n" .. prompt.detail or "")
        row.button:SetHidden(false)
        row.clickable = option.canClick and option.enabled or false
        row.button:SetMouseEnabled(option.canClick)
        row.keyText = (prompt.kind or prompt.showKeys or self.settings.showInteractionKeyBadges) and option.key or ""
        row.key:SetText(row.keyText)
        row.keycap:SetHidden(row.keyText == "")
        row.name:SetText(option.name)
        style.Color(row.key, option.enabled and style.colors.gold or style.colors.muted)
        style.Color(row.name, option.enabled and style.colors.text or style.colors.muted)
    end
    for index = #prompt.options + 1, #view.rows do
        view.rows[index].button:SetHidden(true)
    end
end

function panel:UpdateHud(enabled)
    self.playerEnabled = enabled
    local normal = enabled and self:ReadHudPrompt()
    local player = enabled and not (normal and normal.kind) and self:ReadPlayerPrompt()
    self.active = not not (normal or player)
    self.control:SetHidden(not self.active)
    self:RenderPrompt(self.normalView, normal)
    self:RenderPrompt(self.playerView, player)
    local originals = normal and normal.originals or {}
    if player then
        for control, hideMouse in pairs(player.originals) do originals[control] = hideMouse end
    end
    if next(originals) or next(self.suppressed) then self:SuppressOriginals(originals) end
    return self.active
end

local function MeasureHudLabel(style, label, width, preferredSize)
    label:SetWidth(width)
    label:SetHeight(0)
    for size = preferredSize, MIN_FONT_SIZE, -1 do
        style.SetLabelSize(label, size)
        if label:GetNumLines() <= 1 and not label:WasTruncated() then break end
    end
    local textHeight = math.max(label:GetTextHeight(), label:GetFontHeight() * label:GetNumLines())
    return math.max(label:GetFontHeight(), math.ceil(textHeight)) + 2
end

function panel:LayoutPrompt(view, width, height, theme)
    local prompt = view.prompt
    local texts = {prompt.title or "", view.detailText or ""}
    for index, option in ipairs(prompt.options) do
        texts[#texts + 1] = view.rows[index].keyText
        texts[#texts + 1] = option.name
    end
    local textKey = table.concat(texts, "\0")
    if view.layoutWidth == width and view.layoutBaseHeight == height
        and view.layoutTheme == theme and view.layoutText == textKey then return view.layoutHeight * self.style.pulseScale end
    view.layoutWidth, view.layoutBaseHeight = width, height
    view.layoutTheme, view.layoutText = theme, textKey

    local style = self.style
    local count = #prompt.options
    local lines = count + (prompt.title and 1 or 0) + (view.detailText and 1 or 0)
    local preferredSize = math.min(MAX_FONT_SIZE, math.max(MIN_FONT_SIZE,
        math.floor((height - 2 * INSET_Y - (lines - 1) * GAP) / lines) - 2))
    local keySize = math.max(MIN_FONT_SIZE, preferredSize - 1)
    local contentWidth = width - 2 * INSET_X
    local keyWidth = 0
    for index = 1, count do
        local row = view.rows[index]
        if row.keyText ~= "" then
            style.SetLabelSize(row.key, keySize)
            keyWidth = math.max(keyWidth, math.ceil(row.key:GetStringWidth(row.keyText) + 6))
        end
    end
    if keyWidth > 0 then keyWidth = math.min(76, contentWidth * 0.3, math.max(24, keyWidth)) end
    local nameX = keyWidth > 0 and keyWidth + 6 or 0

    local headerHeight, rowHeights, totalHeight = {}, {}, 0
    local function MeasureHeader(label)
        headerHeight[label] = MeasureHudLabel(style, label, contentWidth, preferredSize)
        totalHeight = totalHeight + headerHeight[label] + GAP
    end
    if prompt.title then MeasureHeader(view.title) end
    if view.detailText then MeasureHeader(view.detail) end
    for index = 1, count do
        local row = view.rows[index]
        local nameHeight = MeasureHudLabel(style, row.name, contentWidth - nameX, preferredSize)
        local keyHeight = row.keyText ~= "" and MeasureHudLabel(style, row.key, keyWidth, keySize) or 0
        rowHeights[index] = math.max(nameHeight, keyHeight)
        row.key:SetHeight(keyHeight)
        row.name:SetHeight(rowHeights[index])
        style.Anchor(row.key, TOPLEFT, row.button, 0, (rowHeights[index] - keyHeight) / 2)
        style.Anchor(row.name, TOPLEFT, row.button, nameX, 0)
        totalHeight = totalHeight + rowHeights[index] + GAP
    end

    totalHeight = math.max(0, totalHeight - GAP)
    view.layoutHeight = math.max(height, totalHeight + 2 * INSET_Y)
    -- Reserve the largest animated footprint so the surrounding HUD stays anchored.
    view.control:SetWidth(width * style.pulseScale)
    view.control:SetHeight(view.layoutHeight * style.pulseScale)
    view.face:SetWidth(width)
    view.face:SetHeight(view.layoutHeight)
    local y = math.floor((view.layoutHeight - totalHeight) / 2)
    for _, label in ipairs({view.title, view.detail}) do
        if headerHeight[label] then
            label:SetHeight(headerHeight[label])
            style.Anchor(label, TOPLEFT, view.face, INSET_X, y)
            y = y + headerHeight[label] + GAP
        end
    end
    for index, rowHeight in ipairs(rowHeights) do
        local button = view.rows[index].button
        button:SetWidth(contentWidth)
        button:SetHeight(rowHeight)
        style.Anchor(button, TOPLEFT, view.face, INSET_X, y)
        y = y + rowHeight + GAP
    end
    return view.layoutHeight * style.pulseScale
end

function panel:Layout(width, height, theme, gap)
    local style = self.style
    local totalHeight = 0
    for _, view in ipairs({self.normalView, self.playerView}) do
        if view.prompt then
            if totalHeight > 0 then totalHeight = totalHeight + (gap or 0) end
            if view.top ~= totalHeight then
                style.Anchor(view.control, TOP, self.control, 0, totalHeight)
                view.top = totalHeight
            end
            totalHeight = totalHeight + self:LayoutPrompt(view, width, height, theme)
        end
    end
    if self.stackWidth ~= width then
        self.control:SetWidth(width * style.pulseScale)
        self.stackWidth = width
    end
    if self.stackHeight ~= totalHeight then
        self.control:SetHeight(totalHeight)
        self.stackHeight = totalHeight
    end
    return totalHeight
end

-- Collect the native actions for this player without changing the live radial menu.
local function CollectPlayerActions(manager)
    local actions = {}
    local radial = {Clear = function() end, Show = function() end}
    local collector = {
        GetRadialMenu = function() return radial end,
        AddMenuEntry = function(_, name, _, enabled, callback)
            if callback then
                actions[#actions + 1] = {name = name, enabled = enabled, callback = callback}
            end
        end,
    }
    -- Use the keyboard menu builder so the dialog keeps ESO's permission checks and callbacks.
    manager.ShowPlayerInteractMenu(collector, PLAYER_UNIT_TAG)
    if #actions > 0 then return actions end
end

function panel:CreatePlayerDialog()
    local style = self.style
    local width, inset, buttonHeight, rowGap = 440, 18, 36, 5
    local window = WINDOW_MANAGER:CreateControlFromVirtual("GeurtsWoodlandPlayerActions", GuiRoot, "ZO_CustomDialogFrame")
    window:SetResizeToFitDescendents(false)
    window:GetNamedChild("BG"):SetHidden(true)
    local backdrop = style.Backdrop(window, width, 1, 0, 0, style.colors.panel, style.colors.border)
    backdrop:ClearAnchors()
    backdrop:SetAnchorFill(window)
    style.RoundPanel(backdrop)
    local heading = style.Label(window, width - 2 * inset, 24, inset, 14, 16, style.colors.gold, TEXT_ALIGN_CENTER, true, true)
    heading:SetDrawLayer(DL_TEXT)
    heading:SetText(GetString(SI_BINDING_NAME_PLAYER_TO_PLAYER_INTERACT))
    local target = style.Label(window, width - 2 * inset, 26, inset, 40, 14, style.colors.text, TEXT_ALIGN_CENTER, false, true)
    target:SetDrawLayer(DL_TEXT)

    local rows = {}
    local function AddButton(parent, w, h, x, y, callback)
        local button, label = style.Button(parent, w, h, x, y, callback, {rounded = true, stretch = true})
        style.SetLabelSize(label, 14)
        return button, label
    end
    local cancel, cancelLabel = AddButton(window, width - 2 * inset, buttonHeight, inset, 0, function()
        ZO_Dialogs_ReleaseDialog(PLAYER_DIALOG)
    end)
    cancelLabel:SetText(GetString(SI_DIALOG_CANCEL))
    local function CreateRow(index)
        local button, label = AddButton(window, width - 2 * inset, buttonHeight, inset,
            74 + (index - 1) * (buttonHeight + rowGap), function()
                local data = window.data
                local action = data and data.actions[index]
                if action and action.enabled and IsPlayerActivated() and not IsUnitDead("player")
                    and not SCENE_MANAGER.isLoadingScreenShown
                    and ZO_Dialogs_ReleaseDialogOnButtonPress(PLAYER_DIALOG) then
                    action.callback()
                end
            end)
        return {button = button, label = label}
    end

    ZO_Dialogs_RegisterCustomDialog(PLAYER_DIALOG, {
        customControl = window,
        setup = function(control, data)
            target:SetText(data.title)
            for index, action in ipairs(data.actions) do
                local row = rows[index] or CreateRow(index)
                rows[index] = row
                row.button:SetHidden(false)
                row.button:SetEnabled(action.enabled)
                row.label:SetText(action.name)
                style.Color(row.label, action.enabled and style.colors.text or style.colors.muted)
            end
            for index = #data.actions + 1, #rows do rows[index].button:SetHidden(true) end
            local cancelY = 84 + #data.actions * (buttonHeight + rowGap)
            style.Anchor(cancel, TOPLEFT, control, inset, cancelY)
            control:SetDimensions(width, cancelY + buttonHeight + inset)
        end,
        updateFn = function()
            if not self.settings.useHudPlayerActions or not self.settings.showPlayerInteractionPrompt
                or not IsPlayerActivated() or IsUnitDead("player") or IsInGamepadPreferredMode()
                or SCENE_MANAGER.isLoadingScreenShown then self:ClosePlayerDialog() end
        end,
        finishedCallback = function(control) control.data = nil end,
    })
    self.playerDialog = window
end

function panel:ClosePlayerDialog()
    if self.playerDialog then ZO_Dialogs_ReleaseDialog(PLAYER_DIALOG) end
end

function panel:HookPlayerInteraction()
    trace.Event("hook-player-dialog")
    local manager = PLAYER_TO_PLAYER
    if self.playerHooked or ZO_IsConsoleOrGameCoreUI() then return end
    ZO_PreHook(manager, "StartInteraction", function(owner)
        if not self.settings.useHudPlayerActions or not IsPlayerActivated() or owner.targetUnitTag ~= PLAYER_UNIT_TAG
            or owner.resurrectable or owner.showingResponsePrompt or IsInGamepadPreferredMode()
            or SCENE_MANAGER:IsInUIMode() or SCENE_MANAGER.isLoadingScreenShown then return end
        local prompt = self:ReadPlayerPrompt()
        if not prompt or not prompt.title then return end
        local character, account = GetRawUnitName(PLAYER_UNIT_TAG), GetUnitDisplayName(PLAYER_UNIT_TAG)
        local actions = CollectPlayerActions(owner)
        if not actions or character ~= GetRawUnitName(PLAYER_UNIT_TAG)
            or account ~= GetUnitDisplayName(PLAYER_UNIT_TAG) then return end
        if not self.playerDialog then self:CreatePlayerDialog() end
        return ZO_Dialogs_ShowDialog(PLAYER_DIALOG, {title = prompt.title, actions = actions}) ~= nil
    end)
    self.playerHooked = true
end

local function ReadTravelDestination(dialog)
    local data = dialog.data
    if not data then return end
    if data.nodeIndex then return select(2, GetFastTravelNodeInfo(data.nodeIndex)) end
    if data.houseId then
        local name = GetCollectibleName(GetCollectibleIdForHouse(data.houseId))
        if name and name ~= "" then
            local textId = data.travelOutside and SI_WORLD_MAP_ACTION_TRAVEL_TO_HOUSE_OUTSIDE
                or SI_WORLD_MAP_ACTION_TRAVEL_TO_HOUSE_INSIDE
            return zo_strformat(textId, name)
        end
    end
end

local function ReadTravelCost(dialog)
    if dialog.name ~= "RECALL_CONFIRM" then return "Free" end
    local node = dialog.data.nodeIndex
    local cost = GetRecallCost(node)
    if cost <= 0 then return "Free" end
    local currency = GetRecallCurrency(node)
    return ZO_CommaDelimitNumber(cost) .. " " .. GetCurrencyName(currency, cost == 1, true),
        cost > GetCurrencyAmount(currency, CURRENCY_LOCATION_CHARACTER)
end

local function TravelButtonEnabled(button)
    return not button:IsControlHidden() and button:IsEnabled()
end

local function TravelUnavailableReason(self)
    if not self.watchingTravel then return "disabled" end
    if not IsPlayerActivated() or SCENE_MANAGER.isLoadingScreenShown then return "world-transition" end
    if IsInGamepadPreferredMode() then return "gamepad-mode" end
end

function panel:GetTravelView(dialog, nativeButtons)
    local cached = self.travelViews[dialog]
    if cached then return cached end

    local style = self.style
    local view = {labels = {}, buttons = {}}
    local control = self:CreatePromptBackdrop(dialog)
    control:SetExcludeFromResizeToFitExtents(true)
    control:ClearAnchors()
    control:SetAnchor(CENTER, GuiRoot, CENTER)
    view.control = control

    for index = 1, 3 do
        local label = style.Label(control, 1, 1, 0, 0, 14, style.colors.text, nil, index == 2, true)
        label:SetDrawLayer(DL_TEXT)
        label:SetMaxLineCount(1)
        view.labels[index] = label
    end

    for index, nativeButton in ipairs(nativeButtons) do
        local pressedFor
        local button, label = style.Button(control, 1, 1, 0, 0, function()
            local active = self.travel
            local pressed = pressedFor
            pressedFor = nil
            if not pressed then return end
            local reason = TravelUnavailableReason(self)
            if reason or pressed ~= active or dialog.instanceId ~= pressed.instanceId or dialog.data ~= pressed.data
                or dialog.hiding or ZO_Dialogs_FindDialog(pressed.name) ~= dialog then
                trace.Event("travel-confirmation-click-discarded", "dialog", pressed.name, "instance", pressed.instanceId,
                    "reason", reason or "stale-dialog")
                if reason and pressed == active then self:RestoreTravel(reason) end
                return
            end
            if not TravelButtonEnabled(nativeButton) then return end
            trace.Event("travel-confirmation-button", "dialog", pressed.name, "instance", pressed.instanceId,
                "action", index == 1 and "confirm" or "cancel", "node", pressed.data.nodeIndex)
            nativeButton:OnClicked()
        end, {border = index == 1 and style.colors.green or style.colors.border, rounded = true, stretch = true})
        ZO_PreHookHandler(button, "OnMouseDown", function(_, mouseButton)
            local active = self.travel
            if mouseButton == MOUSE_BUTTON_INDEX_LEFT and active and active.dialog == dialog then
                pressedFor = active
            end
        end)
        local name = GetString(index == 1 and SI_DIALOG_CONFIRM or SI_DIALOG_CANCEL)
        view.buttons[index] = {control = button, label = label, native = nativeButton, name = name}
    end

    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function()
        if view.tooltip then ZO_Tooltips_ShowTextTooltip(control, TOP, view.tooltip) end
    end)
    local function ClearTooltip()
        if InformationTooltip and InformationTooltip:GetOwner() == control then ZO_Tooltips_HideTextTooltip() end
    end
    control:SetHandler("OnMouseExit", ClearTooltip)
    control:SetHandler("OnEffectivelyHidden", ClearTooltip)
    -- Restore before ESO can reuse the keyboard dialog for the next prompt in its queue.
    ZO_PreHookHandler(dialog, "OnEffectivelyHidden", function()
        if self.travel and self.travel.dialog == dialog then self:RestoreTravel("native-hidden") end
    end)

    self.travelViews[dialog] = view
    return view
end

local function FitTravelText(style, label, text, width, fontSize)
    label:SetText(text)
    style.SetLabelSize(label, fontSize)
    local textWidth = label:GetTextWidth()
    if textWidth > width then
        style.SetLabelSize(label, math.max(9, math.floor(fontSize * width / textWidth)))
    end
end

local function LayoutTravel(style, view, quest, destination, cost, insufficient)
    local width, height = math.min(500, GuiRoot:GetWidth() - 32), 108
    if view.width == width and view.height == height and view.quest == quest
        and view.destination == destination and view.cost == cost and view.insufficient == insufficient then return end

    view.width, view.height = width, height
    view.control:SetDimensions(width, height)
    view.quest, view.destination, view.cost, view.insufficient = quest, destination, cost, insufficient
    local fields = {quest, destination, cost}

    local pad = math.min(INSET_X, height * 0.14)
    local gap = math.min(4, height * 0.08)
    local buttonWidth = math.min(154, width * 0.36)
    local buttonHeight = math.min(32, (height - 2 * pad - gap) / 2)
    local labelCount = quest and 3 or 2
    local labelWidth = width - buttonWidth - 3 * pad
    local lineHeight = math.min(20, (height - 2 * pad) / labelCount)
    local fieldY = (height - lineHeight * labelCount) / 2
    for index, label in ipairs(view.labels) do
        local value = fields[index]
        label:SetHidden(not value)
        if value then
            label:SetDimensions(labelWidth, lineHeight)
            label:ClearAnchors()
            label:SetAnchor(TOPLEFT, view.control, TOPLEFT, pad, fieldY)
            local color = index == 2 and style.colors.gold or style.colors.text
            style.Color(label, index == 3 and insufficient and WARNING or color)
            FitTravelText(style, label, value, labelWidth, math.max(9, math.min(15, math.floor(lineHeight - 1))))
            fieldY = fieldY + lineHeight
        end
    end

    local buttonY = (height - 2 * buttonHeight - gap) / 2
    for _, row in ipairs(view.buttons) do
        row.control:SetDimensions(buttonWidth, buttonHeight)
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPRIGHT, view.control, TOPRIGHT, -pad, buttonY)
        buttonY = buttonY + buttonHeight + gap
    end
end

local function HideTravelVisual(control, originalAlpha)
    if not control then return end
    local alpha = control:GetAlpha()
    if originalAlpha[control] == nil then originalAlpha[control] = alpha end
    if alpha ~= 0 then control:SetAlpha(0) end
    for index = 1, control:GetNumChildren() do
        HideTravelVisual(control:GetChild(index), originalAlpha)
    end
end

local function HideNativeTravelVisuals(active)
    local dialog = active.dialog
    -- Keep the native dialog and its modal underlay active so its keybinds and confirmation still apply.
    for index = 1, dialog:GetNumChildren() do
        local child = dialog:GetChild(index)
        if child ~= active.underlay and child ~= active.view.control then
            HideTravelVisual(child, active.originalAlpha)
        end
    end
end

function panel:RestoreTravel(reason)
    local saved = self.travel
    if not saved then return end
    self.travel = nil
    trace.Event("travel-confirmation-closed", "dialog", saved.name, "instance", saved.instanceId, "node", saved.data.nodeIndex,
        "confirmed-fast-travel", saved.data.confirmedFastTravel, "reason", reason)
    saved.view.control:SetHidden(true)
    for control, alpha in pairs(saved.originalAlpha) do control:SetAlpha(alpha) end
    saved.dialog:SetMouseEnabled(saved.mouse)
    for index, row in ipairs(saved.view.buttons) do row.native:SetMouseEnabled(saved.buttonMouse[index]) end
end

function panel:UpdateTravel(source)
    local reason = TravelUnavailableReason(self)
    if reason then
        trace.Sample("travel-confirmation-update-skipped", "reason", reason)
        self:RestoreTravel(reason)
        return
    end
    trace.Sample("travel-confirmation-update")
    local dialog
    for _, name in ipairs(TRAVEL_DIALOGS) do
        dialog = ZO_Dialogs_FindDialog(name)
        if dialog then break end
    end
    if not dialog or not dialog.data then
        self:RestoreTravel("native-missing")
        return
    end
    if dialog.hiding then
        self:RestoreTravel("native-closing")
        return
    end
    local active = self.travel
    if active and (dialog ~= active.dialog or dialog.instanceId ~= active.instanceId
        or dialog.data ~= active.data or dialog.name ~= active.name) then
        self:RestoreTravel("instance-replaced")
        active = nil
    end
    local destination = ReadTravelDestination(dialog)
    if not destination or destination == "" then
        self:RestoreTravel("destination-unavailable")
        return
    end

    if not active then
        local primary, cancel = dialog:GetNamedChild("Button1"), dialog:GetNamedChild("Button2")
        local underlay = dialog:GetNamedChild("ModalUnderlay")
        if not primary or not cancel or not underlay then return end
        local view = self:GetTravelView(dialog, {primary, cancel})
        active = {
            dialog = dialog, instanceId = dialog.instanceId, data = dialog.data, name = dialog.name, view = view,
            mouse = dialog:IsMouseEnabled(), underlay = underlay, originalAlpha = {},
            buttonMouse = {primary:IsMouseEnabled(), cancel:IsMouseEnabled()},
        }
        self.travel = active
        trace.Event("travel-confirmation-opened", "dialog", active.name, "instance", active.instanceId, "node", active.data.nodeIndex,
            "source", source or "poll", "destination", destination)
        dialog:SetMouseEnabled(false)
        primary:SetMouseEnabled(false)
        cancel:SetMouseEnabled(false)
    end
    HideNativeTravelVisuals(active)
    active.view.control:SetHidden(false)

    local quest = self.settings.showTravelQuestName and dialog.data.geurtsQuestName
    local price, insufficient = ReadTravelCost(dialog)
    local cost = "Cost  " .. price .. (insufficient and "  ·  Insufficient funds" or "")
    quest = quest and quest ~= "" and "Quest  " .. quest or nil
    destination = "Destination  " .. destination
    local view = active.view
    LayoutTravel(self.style, view, quest, destination, cost, insufficient)
    view.tooltip = (quest and quest .. "\n" or "") .. destination .. "\n" .. cost
    if dialog.name == "RECALL_CONFIRM" then
        local remaining = GetRecallCooldown()
        if remaining > 0 then
            view.tooltip = view.tooltip .. "\nIncreased fee for " .. ZO_FormatTimeMilliseconds(remaining,
                TIME_FORMAT_STYLE_SHOW_LARGEST_TWO_UNITS, TIME_FORMAT_PRECISION_SECONDS)
        end
    end
    local colors = self.style.colors
    for index, row in ipairs(view.buttons) do
        local enabled = TravelButtonEnabled(row.native)
        local key = ReadLabel(row.native.keyLabel)
        local text = key and (key .. "  " .. row.name) or row.name
        if row.label:GetText() ~= text or row.labelWidth ~= view.width then
            row.labelWidth = view.width
            FitTravelText(self.style, row.label, text, row.control:GetWidth() - 4, 14)
        end
        if row.enabled ~= enabled then
            row.enabled = enabled
            row.control:SetEnabled(enabled)
            self.style.Color(row.label, enabled and (index == 1 and colors.gold or colors.text) or colors.muted)
        end
    end
end

function panel:ConfigureTravel(enabled, reason)
    if enabled == self.watchingTravel then return end
    trace.Event("travel-dialog", "enabled", enabled == true)
    self.watchingTravel = enabled
    if enabled then
        EVENT_MANAGER:RegisterForUpdate(TRAVEL_UPDATE, 125, function() self:UpdateTravel() end)
        self:UpdateTravel("enabled")
    else
        EVENT_MANAGER:UnregisterForUpdate(TRAVEL_UPDATE)
        self:RestoreTravel(reason or "disabled")
    end
end
