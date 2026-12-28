function CCIT:InitVisuals()
    -- Suppress floating reticle interaction text while preserving interaction
    ZO_PreHook(RETICLE, "TryHandlingInteraction", function(selfRef, interactionPossible)
        if CCIT.sv.silentInteractPrompts and ZO_ReticleContainerInteract then
            ZO_ReticleContainerInteract:SetAlpha(0)
        end
        return false
    end)

    -- Watch for 1st/3rd person camera transitions & zones
    EVENT_MANAGER:RegisterForEvent(self.name .. "_Vis", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateDoFAndVignette()
        self:UpdateDayNightLighting()
    end)

    EVENT_MANAGER:RegisterForUpdate(self.name .. "_VisPoll", 1000, function()
        self:UpdateDoFAndVignette()
    end)

    -- Check in-game time every 15 seconds for smooth Day/Night HDR & color balance
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_DayNightPoll", 15000, function()
        self:UpdateDayNightLighting()
    end)
end

function CCIT:UpdateLetterbox()
    local top = CCIT_OverlayRootLetterboxTop
    local bottom = CCIT_OverlayRootLetterboxBottom
    if not top or not bottom then return end

    local show = self.sv.letterboxEnabled
    top:SetHidden(not show)
    bottom:SetHidden(not show)

    if show then
        top:SetHeight(self.sv.letterboxHeight)
        bottom:SetHeight(self.sv.letterboxHeight)
    end
end

function CCIT:UpdateDoFAndVignette()
    local dofL = CCIT_OverlayRootDoFLeft
    local dofR = CCIT_OverlayRootDoFRight
    local vig = CCIT_OverlayRootVignette
    if not dofL or not dofR or not vig then return end

    local screenW = GuiRoot:GetWidth()
    local mode = self.sv.dofMode
    local isFirstPerson = (GetCameraMode() == CAMERA_MODE_FIRST_PERSON)

    vig:SetAlpha(self.sv.vignetteAlpha)

    if mode == "OFF" then
        dofL:SetAlpha(0)
        dofR:SetAlpha(0)
        return
    end

    local alpha = self.sv.dofIntensity

    -- First-Person Missing Eye Roleplay Presets
    if isFirstPerson and (mode == "BLIND_LEFT" or mode == "BLIND_RIGHT") then
        vig:SetAlpha(math.max(self.sv.vignetteAlpha, 0.55))
        if mode == "BLIND_LEFT" then
            dofL:SetWidth(screenW * 0.54)
            dofL:SetAlpha(0.92)
            dofR:SetAlpha(0)
        else
            dofR:SetWidth(screenW * 0.54)
            dofR:SetAlpha(0.92)
            dofL:SetAlpha(0)
        end
        return
    end

    if mode == "RADIAL" then
        dofL:SetAlpha(0)
        dofR:SetAlpha(0)
        vig:SetAlpha(math.min(0.95, self.sv.vignetteAlpha + alpha * 0.65))
        return
    end

    -- Default / Vertical Focus Slit Mode
    local centerX = (screenW * 0.5) + self.sv.dofOffsetX
    local halfFocus = self.sv.dofFocusWidth * 0.5
    local leftW = math.max(0, centerX - halfFocus)
    local rightW = math.max(0, screenW - (centerX + halfFocus))

    dofL:SetWidth(leftW)
    dofL:SetAlpha(alpha)
    dofR:SetWidth(rightW)
    dofR:SetAlpha(alpha)
end

function CCIT:UpdateMicroReticle()
    local dot = CCIT_HUDRootMicroReticle
    if not dot then return end

    dot:SetHidden(not self.sv.microReticleEnabled)
    dot:SetDimensions(self.sv.reticleSize, self.sv.reticleSize)
    dot:SetAlpha(self.sv.reticleAlpha)

    if ZO_ReticleContainerReticle then
        ZO_ReticleContainerReticle:SetAlpha(self.sv.hideDefaultReticle and 0 or 1)
    end
end

function CCIT:UpdateDayNightLighting()
    local grade = CCIT_OverlayRootColorGrade
    if not grade then return end

    if not self.sv.dayNightSync then
        grade:SetAlpha(0)
        return
    end

    local timeStr = GetTimeString()
    local hour = tonumber(string.match(timeStr, "^(%d+):")) or 12
    local isNight = (hour >= 18 or hour < 6)

    if isNight then
        -- Warm amber 2D wash to neutralize cool TV blue cast + lift HDR scene brightness
        grade:SetColor(1.0, 0.68, 0.35, self.sv.nightWarmTintAlpha)
        SetSetting(SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_HDR_SCENE_BRIGHTNESS, tostring(self.sv.nightHdrBrightness))
    else
        -- Subtle neutral-density filter to prevent daylight washout
        grade:SetColor(0.08, 0.08, 0.10, self.sv.dayNdTintAlpha)
        SetSetting(SETTING_TYPE_GRAPHICS, GRAPHICS_SETTING_HDR_SCENE_BRIGHTNESS, tostring(self.sv.dayHdrBrightness))
    end
end
