function CCIT:InitVisuals()
    -- Suppress floating reticle interaction text when enabled
    if RETICLE and RETICLE.TryHandlingInteraction then
        ZO_PreHook(RETICLE, "TryHandlingInteraction", function()
            if CCIT.sv.silentInteractPrompts and ZO_ReticleContainerInteract then
                ZO_ReticleContainerInteract:SetAlpha(0)
            end
            return false
        end)
    end

    -- Fade letterbox out before loading screens and smoothly back in after
    EVENT_MANAGER:RegisterForEvent(self.name .. "_PreLoad", EVENT_PLAYER_DEACTIVATED, function()
        self:FadeControl(CCIT_OverlayRootLetterboxTop, 0.0, 250)
        self:FadeControl(CCIT_OverlayRootLetterboxBottom, 0.0, 250)
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Vis", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateLetterbox(true)
        self:UpdateDoFAndVignette()
        self:UpdateDayNightLighting()
    end)

    -- Keep reticle, stealth text, and DoF state enforced even after opening Radial Menu
    EVENT_MANAGER:RegisterForUpdate(self.name .. "_VisPoll", 250, function()
        self:EnforceReticleAndStealth()
        self:UpdateDoFAndVignette()
    end)

    EVENT_MANAGER:RegisterForUpdate(self.name .. "_DayNightPoll", 15000, function()
        self:UpdateDayNightLighting()
    end)
end

function CCIT:UpdateLetterbox(useFade)
    local top = CCIT_OverlayRootLetterboxTop
    local bottom = CCIT_OverlayRootLetterboxBottom
    if not top or not bottom then return end

    top:SetHeight(self.sv.letterboxHeight)
    bottom:SetHeight(self.sv.letterboxHeight)

    local targetAlpha = self.sv.letterboxEnabled and 1.0 or 0.0
    local fadeTime = useFade and self.sv.letterboxFadeMs or 300
    self:FadeControl(top, targetAlpha, fadeTime)
    self:FadeControl(bottom, targetAlpha, fadeTime)
end

function CCIT:IsInFirstPerson()
    if self.sv.forceFirstPersonEye then return true end
    if type(GetSetting) == "function" then
        local ok, dist = pcall(GetSetting, SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE)
        if ok and tonumber(dist) then
            return tonumber(dist) <= 0.05
        end
    end
    return false
end

function CCIT:UpdateDoFAndVignette()
    local dofL = CCIT_OverlayRootDoFLeft
    local dofR = CCIT_OverlayRootDoFRight
    local vig = CCIT_OverlayRootVignette
    if not dofL or not dofR or not vig then return end

    local screenW, screenH = GuiRoot:GetDimensions()
    if not screenW or screenW <= 0 then screenW = 1920 end
    if not screenH or screenH <= 0 then screenH = 1080 end

    dofL:SetHeight(screenH)
    dofR:SetHeight(screenH)

    local mode = self.sv.dofMode
    local isFirstPerson = self:IsInFirstPerson()

    vig:SetHidden(false)
    vig:SetAlpha(self.sv.vignetteAlpha)

    if mode == "OFF" then
        dofL:SetHidden(true)
        dofR:SetHidden(true)
        return
    end

    local alpha = self.sv.dofIntensity

    -- First-Person Missing Eye Roleplay Presets
    if isFirstPerson and (mode == "BLIND_LEFT" or mode == "BLIND_RIGHT") then
        vig:SetAlpha(math.max(self.sv.vignetteAlpha, 0.55))
        if mode == "BLIND_LEFT" then
            dofL:SetHidden(false)
            dofL:SetWidth(screenW * 0.55)
            dofL:SetAlpha(0.94)
            dofR:SetHidden(true)
        else
            dofR:SetHidden(false)
            dofR:SetWidth(screenW * 0.55)
            dofR:SetAlpha(0.94)
            dofL:SetHidden(true)
        end
        return
    end

    if mode == "RADIAL" then
        dofL:SetHidden(true)
        dofR:SetHidden(true)
        vig:SetAlpha(math.min(0.95, self.sv.vignetteAlpha + alpha * 0.70))
        return
    end

    -- Default / Vertical Focus Slit Mode
    local centerX = (screenW * 0.5) + self.sv.dofOffsetX
    local halfFocus = self.sv.dofFocusWidth * 0.5
    local leftW = math.max(1, centerX - halfFocus)
    local rightW = math.max(1, screenW - (centerX + halfFocus))

    dofL:SetHidden(false)
    dofL:SetWidth(leftW)
    dofL:SetAlpha(alpha)

    dofR:SetHidden(false)
    dofR:SetWidth(rightW)
    dofR:SetAlpha(alpha)
end

function CCIT:EnforceReticleAndStealth()
    -- Prevent original reticle from reappearing after closing Radial Menu
    if ZO_ReticleContainerReticle then
        ZO_ReticleContainerReticle:SetAlpha(self.sv.hideDefaultReticle and 0 or 1)
    end

    -- Hide Sneak UI text ("HIDDEN" / "DETECTED") & control Eye Reticle opacity
    if ZO_ReticleContainerStealthIcon then
        ZO_ReticleContainerStealthIcon:SetAlpha(self.sv.stealthEyeAlpha)
        local stealthText = ZO_ReticleContainerStealthIconStealthText or GetControl("ZO_ReticleContainerStealthIconStealthText")
        if stealthText then
            stealthText:SetHidden(self.sv.hideStealthText)
            stealthText:SetAlpha(self.sv.hideStealthText and 0 or 1)
        end
    end
end

function CCIT:UpdateMicroReticle()
    local dot = CCIT_HUDRootMicroReticle
    if not dot then return end

    dot:SetHidden(not self.sv.microReticleEnabled)
    dot:SetDimensions(self.sv.reticleSize, self.sv.reticleSize)
    dot:SetAlpha(self.sv.reticleAlpha)
    self:EnforceReticleAndStealth()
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

    grade:SetHidden(false)
    if isNight then
        grade:SetColor(1.0, 0.72, 0.42, self.sv.nightWarmTintAlpha)
    else
        grade:SetColor(0.06, 0.06, 0.08, self.sv.dayNdTintAlpha)
    end
end
