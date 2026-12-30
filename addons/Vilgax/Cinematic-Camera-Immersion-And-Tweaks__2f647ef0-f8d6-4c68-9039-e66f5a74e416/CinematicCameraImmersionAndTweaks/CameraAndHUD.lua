local FONT_OPTIONS = {
    [1] = { name = "ESO Default", path = "$(GAMEPAD_MEDIUM_FONT)", scale = 1.0 },
    [2] = { name = "Cinematic Handwritten", path = "$(HANDWRITTEN_FONT)", scale = 1.0 },
    [3] = { name = "Tamrielic Parchment", path = "$(ANTIQUE_FONT)", scale = 1.0 },
    [4] = { name = "Skyrim Condensed", path = "$(BOLD_FONT)", scale = 0.95 },
    [5] = { name = "Clean Modern Sans", path = "$(MEDIUM_FONT)", scale = 1.0 },
}

local TAMRIEL_MONTHS = {
    "Morning Star", "Sun's Dawn", "First Seed", "Rain's Hand",
    "Second Seed", "Midyear", "Sun's Height", "Last Seed",
    "Hearthfire", "Frostfall", "Sun's Dusk", "Evening Star"
}

function CCIT:InitCameraAndHUD()
    self.lastShownSixHourBlock = -1

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Cam", EVENT_PLAYER_COMBAT_STATE, function()
        self:UpdateDynamicHUD()
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Zone", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateDynamicHUD()
        self:ApplyUILayout()
        self:ApplyAllFontsAndColors()
        self:TriggerLoreClock(true)
    end)

    -- Cinematic Dialogue Overhaul: strip borders & fade in choices after NPC speaks
    EVENT_MANAGER:RegisterForEvent(self.name .. "_ChatterBegin", EVENT_CHATTER_BEGIN, function()
        self:StyleDialogueWindow(true)
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_ConvUpdate", EVENT_CONVERSATION_UPDATED, function()
        self:StyleDialogueWindow(true)
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Subtitle", EVENT_SHOW_SUBTITLE, function()
        self:StyleDialogueWindow(false)
    end)

    -- Keep HUD visibility & nameplate styles enforced smoothly
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_HUDPoll", 500, function()
        self:UpdateDynamicHUD()
    end)

    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockPoll", 10000, function()
        self:CheckSixHourMilestone()
    end)
end

function CCIT:UpdateDynamicHUD()
    local inCombat = IsUnitInCombat("player")

    -- 1. Compass Visibility ("HIDE", "SHOW", "COMBAT", "NON_COMBAT")
    local compassCtrl = COMPASS_FRAME and COMPASS_FRAME.control or ZO_CompassFrame
    if compassCtrl then
        local cMode = self.sv.compassMode
        local showCompass = true
        if cMode == "HIDE" then
            showCompass = false
        elseif cMode == "COMBAT" then
            showCompass = inCombat
        elseif cMode == "NON_COMBAT" then
            showCompass = not inCombat
        end
        compassCtrl:SetHidden(not showCompass)
        compassCtrl:SetAlpha(showCompass and 1.0 or 0.0)
    end

    -- 2. Health / Attribute Bars ("HIDE", "SHOW", "COMBAT")
    local healthCtrl = ZO_PlayerAttributeHealth or ZO_PlayerAttribute
    if healthCtrl then
        local hMode = self.sv.healthBarMode
        local showHealth = (hMode == "SHOW") or (hMode == "COMBAT" and inCombat)
        if ZO_PlayerAttribute then
            ZO_PlayerAttribute:SetHidden(not showHealth)
            ZO_PlayerAttribute:SetAlpha(showHealth and 1.0 or 0.0)
        end
    end

    -- 3. Group Tracker ("HIDE", "SHOW", "COMBAT")
    local groupCtrl = ZO_SmallGroupAnchorFrame or ZO_UnitFramesGroups
    if groupCtrl then
        local gMode = self.sv.groupTrackerMode
        local showGroup = (gMode == "SHOW") or (gMode == "COMBAT" and inCombat)
        groupCtrl:SetHidden(not showGroup)
        groupCtrl:SetAlpha(showGroup and 1.0 or 0.0)
    end
end

function CCIT:StyleDialogueWindow(isNewLine)
    local interactWin = ZO_InteractWindow_Gamepad or ZO_InteractWindow
    if not interactWin then return end

    -- Hide background border plates to match Cinematic Dialogue look
    local bgControls = {
        ZO_InteractWindow_GamepadBg,
        ZO_InteractWindow_GamepadLeftBg,
        ZO_InteractWindow_GamepadRightBg,
        ZO_InteractWindowTopBG,
        ZO_InteractWindowBottomBG,
        ZO_InteractWindowDivider,
    }
    for _, bg in ipairs(bgControls) do
        if bg then
            bg:SetHidden(self.sv.hideDialogueBorders)
            bg:SetAlpha(self.sv.hideDialogueBorders and 0.0 or 1.0)
        end
    end

    -- Fade in dialogue choices after NPC finishes speaking
    local optionsList = ZO_InteractWindow_GamepadOptions or ZO_InteractWindowPlayerAreaOptions
    if optionsList and self.sv.fadeDialogueChoices and isNewLine then
        optionsList:SetAlpha(0.0)
        EVENT_MANAGER:UnregisterForUpdate(self.name .. "_DialogueChoiceFade")
        EVENT_MANAGER:RegisterForUpdate(self.name .. "_DialogueChoiceFade", 2400, function()
            EVENT_MANAGER:UnregisterForUpdate(self.name .. "_DialogueChoiceFade")
            self:FadeControl(optionsList, 1.0, 500)
        end)
    elseif optionsList then
        optionsList:SetAlpha(1.0)
    end
end

function CCIT:ApplyFontGroup(controls, fontIdx, colorTbl, defaultSize)
    local choice = FONT_OPTIONS[fontIdx] or FONT_OPTIONS[2]
    local c = colorTbl or { r = 1, g = 1, b = 1, a = 1 }

    for _, ctrl in ipairs(controls) do
        if ctrl then
            if ctrl.SetFont then
                local _, size, style = ctrl:GetFontInfo()
                local finalSize = math.floor((size or defaultSize or 24) * choice.scale)
                ctrl:SetFont(string.format("%s|%d|%s", choice.path, finalSize, style or "soft-shadow-thin"))
            end
            if ctrl.SetColor then
                ctrl:SetColor(c.r, c.g, c.b, c.a or 1)
            end
        end
    end
end

function CCIT:ApplyAllFontsAndColors()
    -- 1. Menu Font & Color
    self:ApplyFontGroup({
        ZoFontGamepad34, ZoFontGamepad27, ZoFontGamepad22, ZoFontGamepad18
    }, self.sv.menuFont, self.sv.menuColor, 24)

    -- 2. Lore Clock Font & Color
    self:ApplyFontGroup({
        CCIT_HUDRootLoreClock
    }, self.sv.clockFont, self.sv.clockColor, 32)

    -- 3. Nameplates & Target Frame Font & Color
    self:ApplyFontGroup({
        ZoFontGamepadNameplate, ZO_TargetUnitFramereticleoverName, ZO_TargetUnitFramereticleoverCaption
    }, self.sv.nameplateFont, self.sv.nameplateColor, 22)

    -- 4. Dialogue & Subtitle Font & Color
    self:ApplyFontGroup({
        ZO_InteractWindowTargetAreaBodyText,
        ZO_InteractWindow_GamepadTitle,
        ZO_SubtitlesText,
        ZoInteractionPrompt
    }, self.sv.dialogueFont, self.sv.dialogueColor, 26)
end

function CCIT:ApplyUILayout()
    local layout = self.sv.uiLayout
    if not layout then return end

    local targets = {
        { key = "interact", ctrl = ZO_ReticleContainerInteract, point = TOP, relTo = ZO_ReticleContainer, relPoint = BOTTOM, baseY = 10 },
        { key = "quest", ctrl = ZO_FocusedQuestTrackerPanelContainer or ZO_FocusedQuestTrackerPanel, point = TOPRIGHT, relTo = GuiRoot, relPoint = TOPRIGHT, baseY = 260 },
        { key = "group", ctrl = ZO_SmallGroupAnchorFrame, point = TOPLEFT, relTo = GuiRoot, relPoint = TOPLEFT, baseY = 180 },
        { key = "health", ctrl = ZO_PlayerAttribute, point = BOTTOM, relTo = GuiRoot, relPoint = BOTTOM, baseY = -120 },
        { key = "compass", ctrl = COMPASS_FRAME and COMPASS_FRAME.control or ZO_CompassFrame, point = TOP, relTo = GuiRoot, relPoint = TOP, baseY = 40 },
    }

    for _, item in ipairs(targets) do
        local cfg = layout[item.key]
        if item.ctrl and cfg then
            item.ctrl:SetScale(cfg.scale or 1.0)
            if cfg.x ~= 0 or cfg.y ~= 0 then
                item.ctrl:ClearAnchors()
                item.ctrl:SetAnchor(item.point, item.relTo, item.relPoint, cfg.x, (item.baseY or 0) + cfg.y)
            end
        end
    end
end

function CCIT:GetTamrielicDateTime()
    local timeStr = GetTimeString()
    local hour, minute = string.match(timeStr, "^(%d+):(%d+)")
    hour = tonumber(hour) or 0
    minute = tonumber(minute) or 0

    local monthIdx = tonumber(os.date("%m")) or 1
    local dayNum = tonumber(os.date("%d")) or 1
    local monthName = TAMRIEL_MONTHS[monthIdx] or "Morning Star"

    return string.format("%d %s, 2E 582  •  %02d:%02d", dayNum, monthName, hour, minute), hour
end

function CCIT:CheckSixHourMilestone()
    if not self.sv.loreClockEnabled then return end
    local _, hour = self:GetTamrielicDateTime()
    local block = math.floor(hour / 6)

    if block ~= self.lastShownSixHourBlock then
        self.lastShownSixHourBlock = block
        self:TriggerLoreClock(false)
    end
end

function CCIT:TriggerLoreClock(isZoneLoad)
    local label = CCIT_HUDRootLoreClock
    if not label or not self.sv.loreClockEnabled then return end

    local formatted, hour = self:GetTamrielicDateTime()
    if isZoneLoad then
        self.lastShownSixHourBlock = math.floor(hour / 6)
    end

    label:SetText(formatted)
    self:FadeControl(label, 1.0, 600)

    EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_ClockFade", self.sv.clockFadeDuration, function()
        EVENT_MANAGER:UnregisterForUpdate(self.name .. "_ClockFade")
        self:FadeControl(label, 0.0, 900)
    end)
end
