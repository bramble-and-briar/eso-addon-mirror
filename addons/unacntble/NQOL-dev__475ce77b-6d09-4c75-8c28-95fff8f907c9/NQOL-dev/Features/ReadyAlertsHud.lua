local ReadyAlerts = NQOL.Features.ReadyAlerts
local Hud = {}
ReadyAlerts.Hud = Hud

local NAMESPACE = "NQOL_ReadyAlertsHud"
local DRAW_LEVEL = 220
local MAX_WIDTH_FRACTION = 0.7
local BORDER_TEXTURE_SIZE = 8
local PULSE_PERIOD_MS = 850
local PULSE_MIN_ALPHA = 0.35
local SOUND_REPEAT_INTERVAL_MS = 650
local BANNER_GAP = 6
local CONTROL_NAMES = {
    potion = "NQOLPotionReady",
    ultimateFront = "NQOLUltimateReadyFront",
    ultimateBack = "NQOLUltimateReadyBack",
}

local controls = {}
local alerts = {}
local previewKey
local previewContent
local listeningForResize = false

local function RefreshSettingsPreview()
    if previewKey then Hud.Refresh(previewKey) end
end

local function RefreshVisibleAlerts()
    for key, control in pairs(controls) do
        if not control.root:IsHidden() then Hud.Refresh(key) end
    end
end

local function UpdateResizeRegistration()
    local visible = false
    for _, control in pairs(controls) do
        if not control.root:IsHidden() then visible = true; break end
    end
    if visible == listeningForResize then return end
    listeningForResize = visible
    if visible then
        EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_SCREEN_RESIZED, RefreshVisibleAlerts)
    else
        EVENT_MANAGER:UnregisterForEvent(NAMESPACE, EVENT_SCREEN_RESIZED)
    end
end

local function SetDrawOrder(control, level)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawTier(DT_HIGH)
    control:SetDrawLevel(level)
end

local function CreateLabel(parent)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    SetDrawOrder(label, DRAW_LEVEL + 2)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    return label
end

local function EnsureControl(key)
    if controls[key] then return controls[key] end
    if not WINDOW_MANAGER or not GuiRoot then return end

    local root = WINDOW_MANAGER:CreateTopLevelWindow(CONTROL_NAMES[key])
    root:SetHidden(true)
    root:SetClampedToScreen(true)
    root:SetMouseEnabled(false)
    SetDrawOrder(root, DRAW_LEVEL)

    local background = WINDOW_MANAGER:CreateControl(nil, root, CT_BACKDROP)
    background:SetAnchorFill(root)
    SetDrawOrder(background, DRAW_LEVEL)

    local control = {
        root = root,
        background = background,
        title = CreateLabel(root),
        name = key ~= "potion" and CreateLabel(root) or nil,
    }

    controls[key] = control
    return control
end

local function AddPulseAnimation(timeline, label)
    local animation = timeline:InsertAnimation(ANIMATION_ALPHA, label, 0)
    animation:SetDuration(PULSE_PERIOD_MS / 2)
    animation:SetAlphaValues(1, PULSE_MIN_ALPHA)
end

local function UpdatePulse(control, shouldPulse)
    local timeline = control.pulse
    if shouldPulse then
        if not timeline then
            timeline = ANIMATION_MANAGER:CreateTimeline()
            timeline:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
            AddPulseAnimation(timeline, control.title)
            if control.name then AddPulseAnimation(timeline, control.name) end
            control.pulse = timeline
        end
        if not timeline:IsPlaying() then timeline:PlayFromStart() end
    elseif timeline and timeline:IsPlaying() then
        timeline:Stop()
        control.title:SetAlpha(1)
        if control.name then control.name:SetAlpha(1) end
    end
end

local function PositionBanner(control, x, y)
    if control.x == x and control.y == y then return end

    control.x, control.y = x, y
    control.root:ClearAnchors()
    control.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function PositionBackBarBanner()
    local back = controls.ultimateBack
    if not back or back.root:IsHidden() then return end

    local x, y = back.configuredX, back.configuredY
    local front = controls.ultimateFront
    if front and not front.root:IsHidden() then
        local frontWidth, frontHeight = front.root:GetDimensions()
        local backWidth, backHeight = back.root:GetDimensions()
        local frontBottom = front.y + frontHeight
        if x < front.x + frontWidth and front.x < x + backWidth and y < frontBottom and front.y < y + backHeight then
            local maxY = math.max(0, GuiRoot:GetHeight() - backHeight)
            local below, above = frontBottom + BANNER_GAP, front.y - backHeight - BANNER_GAP
            if below <= maxY or (above < 0 and maxY - below >= above) then
                y = math.min(maxY, below)
            else
                y = math.max(0, above)
            end
        end
    end
    PositionBanner(back, x, y)
end

local function Render(key, control, content, appearance)
    local fontSize = appearance.fontSize
    local font = appearance.font
    local color = appearance.color
    local background = appearance.backgroundColor
    local border = appearance.borderColor
    local borderSize = appearance.borderSize
    local title = ReadyAlerts.GetLabel(key)
    local name = appearance.showUltimateName and content.name or ""
    local showName = control.name and name ~= ""
    local paddingX = math.ceil(fontSize * 0.55) + borderSize
    local paddingY = math.ceil(fontSize * 0.3) + borderSize
    local screenWidth, screenHeight = GuiRoot:GetDimensions()
    local maxLabelWidth = math.max(1, math.floor(screenWidth * MAX_WIDTH_FRACTION) - paddingX * 2)

    control.title:SetFont(NQOL.Util.CreateFontString(font, fontSize, "ZoFontGamepad34"))
    control.title:SetColor(color.r, color.g, color.b, color.a)
    control.title:SetHorizontalAlignment(showName and TEXT_ALIGN_CENTER or TEXT_ALIGN_LEFT)
    local measuredWidth = control.title:GetStringWidth(title)
    if showName then
        control.name:SetFont(NQOL.Util.CreateFontString(font, math.floor(fontSize * 0.85), "ZoFontGamepad27"))
        control.name:SetColor(color.r, color.g, color.b, color.a)
        control.name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        measuredWidth = math.max(measuredWidth, control.name:GetStringWidth(name))
    end

    local labelWidth = math.min(maxLabelWidth, math.ceil(measuredWidth) + math.ceil(fontSize * 0.2))
    control.title:SetDimensions(labelWidth, fontSize * 2)
    control.title:SetText(title)
    local titleHeight = math.ceil(math.max(fontSize * 1.32, control.title:GetTextHeight()))
    local nameHeight = 0
    if control.name then
        control.name:SetHidden(not showName)
        control.name:SetText(name)
        if showName then
            control.name:SetDimensions(labelWidth, fontSize * 2)
            nameHeight = math.ceil(math.max(fontSize * 1.12, control.name:GetTextHeight()))
            control.name:ClearAnchors()
            control.name:SetAnchor(TOPLEFT, control.title, BOTTOMLEFT, 0, 0)
            control.name:SetHeight(nameHeight)
        end
    end
    local width = labelWidth + paddingX * 2
    local height = titleHeight + nameHeight + paddingY * 2

    control.root:SetDimensions(width, height)
    local x = math.max(0, screenWidth - width) * appearance.horizontalPosition / 100
    local y = math.max(0, screenHeight - height) * appearance.verticalPosition / 100
    if key == "ultimateBack" then
        control.configuredX, control.configuredY = x, y
    else
        PositionBanner(control, x, y)
    end
    control.background:SetCenterColor(background.r, background.g, background.b, background.a)
    control.background:SetEdgeTexture("", BORDER_TEXTURE_SIZE, BORDER_TEXTURE_SIZE, math.max(1, borderSize))
    control.background:SetEdgeColor(border.r, border.g, border.b, borderSize > 0 and border.a or 0)

    control.title:ClearAnchors()
    control.title:SetAnchor(TOPLEFT, control.root, TOPLEFT, paddingX, paddingY)
    control.title:SetHeight(titleHeight)
end

function Hud.Refresh(key)
    local content = alerts[key]
    if content and ReadyAlerts.GetAlertType(key) == "sound" then content = nil end
    if key == previewKey and not (ZO_GenericGamepadDialog_IsShowing and ZO_GenericGamepadDialog_IsShowing()) then
        content = previewContent
    end
    local control = content and EnsureControl(key) or controls[key]
    if not control then return end

    if content then
        local appearance = ReadyAlerts.GetAppearance(key)
        Render(key, control, content, appearance)
        UpdatePulse(control, appearance.pulsate)
    else
        UpdatePulse(control, false)
    end
    control.root:SetHidden(not content)
    if key ~= "potion" then PositionBackBarBanner() end
    UpdateResizeRegistration()
end

function Hud.SetPreview(key, name)
    local previous = previewKey
    previewKey = key
    previewContent = key and { name = name }
    if key and not previous then
        CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogShowing", RefreshSettingsPreview)
        CALLBACK_MANAGER:RegisterCallback("OnGamepadDialogHidden", RefreshSettingsPreview)
    elseif previous and not key then
        CALLBACK_MANAGER:UnregisterCallback("OnGamepadDialogShowing", RefreshSettingsPreview)
        CALLBACK_MANAGER:UnregisterCallback("OnGamepadDialogHidden", RefreshSettingsPreview)
    end
    if previous and previous ~= key then Hud.Refresh(previous) end
    if key then Hud.Refresh(key) end
end

local function OnSceneChanged()
    if not ReadyAlerts.IsGameplayShowing() then Hud.ClearAlerts() end
end

function Hud.ClearAlert(key, abilityId)
    local alert = alerts[key]
    if not alert or (abilityId and alert.abilityId ~= abilityId) then return end
    alerts[key] = nil
    EVENT_MANAGER:UnregisterForUpdate(CONTROL_NAMES[key])
    ReadyAlerts.SetDismissalListening(key, false)
    if not next(alerts) then
        EVENT_MANAGER:UnregisterForEvent(NAMESPACE, EVENT_PLAYER_DEAD)
        SCENE_MANAGER:UnregisterCallback("SceneStateChanged", OnSceneChanged)
    end
    Hud.Refresh(key)
end

function Hud.ClearAlerts()
    for key in pairs(alerts) do Hud.ClearAlert(key) end
end

local updateAlert = {}

local function ScheduleAlertUpdate(key, alert, now)
    local updateAt = math.min(alert.repeatAt or alert.endAt, alert.endAt)
    local namespace = CONTROL_NAMES[key]
    EVENT_MANAGER:UnregisterForUpdate(namespace)
    EVENT_MANAGER:RegisterForUpdate(namespace, math.max(1, math.ceil(updateAt - now)), updateAlert[key])
end

local function UpdateAlert(key)
    local alert = alerts[key]
    if not alert then return end

    local now = GetFrameTimeMilliseconds()
    if now >= alert.endAt or not ReadyAlerts.IsGameplayShowing() then
        Hud.ClearAlert(key)
        return
    end
    if alert.repeatAt and now >= alert.repeatAt then
        NQOL.Util.PlayAlertSound(ReadyAlerts.GetSound(key))
        -- Advance from the scheduled time so frame delays do not accumulate.
        local missedIntervals = math.floor((now - alert.repeatAt) / SOUND_REPEAT_INTERVAL_MS)
        alert.repeatAt = alert.repeatAt + (missedIntervals + 1) * SOUND_REPEAT_INTERVAL_MS
    end
    ScheduleAlertUpdate(key, alert, now)
end

updateAlert.potion = function() UpdateAlert("potion") end
updateAlert.ultimateFront = function() UpdateAlert("ultimateFront") end
updateAlert.ultimateBack = function() UpdateAlert("ultimateBack") end

function Hud.UpdateAlertTimer(key)
    local alert = alerts[key]
    if not alert then return end

    local alertType = ReadyAlerts.GetAlertType(key)
    local repeats = alertType ~= "screen" and ReadyAlerts.GetRepeatSoundAlert(key)
    if alertType == "sound" and not repeats then
        Hud.ClearAlert(key)
        return
    end

    local now = GetFrameTimeMilliseconds()
    alert.repeatAt = repeats and now + SOUND_REPEAT_INTERVAL_MS or nil
    ScheduleAlertUpdate(key, alert, now)
end

function Hud.Show(key, name, abilityId)
    if not next(alerts) then
        EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_PLAYER_DEAD, Hud.ClearAlerts)
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneChanged)
    end
    if not alerts[key] then ReadyAlerts.SetDismissalListening(key, true) end
    local appearance = ReadyAlerts.GetAppearance(key)
    alerts[key] = {
        name = name,
        abilityId = abilityId,
        endAt = GetFrameTimeMilliseconds() + appearance.duration * 1000,
    }
    Hud.UpdateAlertTimer(key)
    Hud.Refresh(key)

    if ReadyAlerts.GetAlertType(key) ~= "sound" and SCREEN_NARRATION_MANAGER
        and GetSetting_Bool(SETTING_TYPE_ACCESSIBILITY, ACCESSIBILITY_SETTING_SCREEN_NARRATION) then
        local narration = SCREEN_NARRATION_MANAGER
        local entries = { narration:CreateNarratableObject(ReadyAlerts.GetLabel(key)) }
        if appearance.showUltimateName and name and name ~= "" then
            entries[2] = narration:CreateNarratableObject(name)
        end
        narration:NarrateText(entries, NARRATION_TYPE_CENTER_SCREEN_ANNOUNCEMENT)
    end
end
