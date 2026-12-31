function CCIT:InitVisuals()
    if RETICLE and RETICLE.TryHandlingInteraction then
        ZO_PreHook(RETICLE, "TryHandlingInteraction", function()
            if CCIT.sv.silentInteractPrompts and ZO_ReticleContainerInteract then
                ZO_ReticleContainerInteract:SetAlpha(0)
            end
            return false
        end)
    end

    if RETICLE and RETICLE.UpdateReticle then
        ZO_PostHook(RETICLE, "UpdateReticle", function()
            CCIT:EnforceReticleAndStealth()
        end)
    end

    if ZO_ReticleContainerReticle then
        ZO_ReticleContainerReticle:SetHandler("OnEffectivelyShown", function(ctrl)
            if CCIT.sv and CCIT.sv.microReticleEnabled then
                ctrl:SetAlpha(0)
            end
        end)
    end

    EVENT_MANAGER:RegisterForEvent(self.name .. "_PreLoad", EVENT_PLAYER_DEACTIVATED, function()
        self:FadeControl(CCIT_OverlayRootLetterboxTop, 0.0, 250)
        self:FadeControl(CCIT_OverlayRootLetterboxBottom, 0.0, 250)
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "_Vis", EVENT_PLAYER_ACTIVATED, function()
        self:UpdateLetterbox(true)
        self:EnforceReticleAndStealth()
    end)

    EVENT_MANAGER:RegisterForUpdate(self.name .. "_VisPoll", 200, function()
        self:EnforceReticleAndStealth()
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

function CCIT:EnforceReticleAndStealth()
    if ZO_ReticleContainerReticle then
        ZO_ReticleContainerReticle:SetAlpha(self.sv.microReticleEnabled and 0 or 1)
    end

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
