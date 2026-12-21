-- =========================================================
-- Kwibus Overload Watcher (KOW)
-- =========================================================
-- On-screen reminder while Sorcerer Overload is toggled on.

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

local IsNonEmptyString = KRT.IsNonEmptyString

local DEFAULTS = {
    kow = {
        enabled = true,
        text = "overload",
        fontScale = 1.0,
        offsetX = 0,
        offsetY = 0,
        enableReposition = false,
        textSide = "center", -- "left", "center", "right"
        color = { r = 1, g = 0.85, b = 0.2 },
    },
}

KRT.KOW = {
    id = "kow",
    defaults = DEFAULTS.kow,
    TARGET_BUFF_ID = 24806, -- Overload buff ID

    overlay = nil,
    _isShowing = nil,
}

KRT:DefineModule(KRT.KOW)

-- =========================================================
-- Overlay
-- =========================================================

function KRT.KOW:EnsureOverlay()
    if self.overlay then return self.overlay end

    self.overlay = KRT.CreateTextOverlay({
        mod = self,
        name = "KwibusOverloadWatcher_UI",
        labelName = "KwibusOverloadWatcher_Lbl",
        font = "ZoFontWinH1",
        color = DEFAULTS.kow.color,
        anchorMode = "CENTER",
        defaultX = DEFAULTS.kow.offsetX,
        defaultY = DEFAULTS.kow.offsetY,
        drawLevel = 999,
        getSV = function() return self:SV() end,
        svKeys = {
            x = "offsetX",
            y = "offsetY",
            reposition = "enableReposition",
            scale = "fontScale",
            text = "text",
            side = "textSide",
            alignment = "textSide",
            color = "color",
        },
        defaultText = DEFAULTS.kow.text,
        defaultScale = DEFAULTS.kow.fontScale,
        minScale = 0.5,
        maxScale = 3.0,
        minWidth = 80,
        minHeight = 30,
        sceneFragment = { type = "hudFade", scenes = { "hud", "hudui" } },
        onRepositionChanged = function(isRep)
            self._isShowing = nil
            if not isRep then
                self:UpdateDisplay()
            end
        end,
    })

    self.overlay:ApplyStyle()
    return self.overlay
end

-- =========================================================
-- Buff Detection & Display
-- =========================================================

function KRT.KOW:HasOverloadBuff()
    local numBuffs = GetNumBuffs("player")
    for i = 1, numBuffs do
        local _, _, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId == self.TARGET_BUFF_ID then
            return true
        end
    end
    return false
end

function KRT.KOW:UpdateDisplay(hasBuff)
    if not self.overlay then return end
    local sv = self:SV()
    if not (sv and sv.enabled and self:IsActive()) then
        self._isShowing = false
        self.overlay:Hide(true)
        self.overlay:SyncSceneFragments({ show = false })
        return
    end

    if self.overlay:IsRepositioning() then
        return
    end

    if hasBuff == nil then
        hasBuff = self:HasOverloadBuff()
    end

    local shouldShow = (hasBuff == true)
    if self._isShowing == shouldShow then
        return
    end
    self._isShowing = shouldShow

    if shouldShow then
        self.overlay:Show()
        self.overlay:SyncSceneFragments({ show = true })
    else
        self.overlay:Hide()
        self.overlay:SyncSceneFragments({ show = false })
    end
end

-- =========================================================
-- Managed Lifecycle
-- =========================================================

function KRT.KOW:OnActivate(sv)
    self._isShowing = nil
    self:EnsureOverlay()
    self.overlay:SetEnabled(true)

    self:RegisterEvent(EVENT_PLAYER_ACTIVATED, function()
        if self.overlay then
            self.overlay:ApplyAnchor()
            self.overlay:ApplyStyle()
        end
        self:UpdateDisplay()
    end)

    self:RegisterEvent(EVENT_EFFECT_CHANGED, {
        { REGISTER_FILTER_UNIT_TAG, "player" },
        { REGISTER_FILTER_ABILITY_ID, self.TARGET_BUFF_ID },
    }, function(_, changeType)
        if changeType == EFFECT_RESULT_GAINED then
            self:UpdateDisplay(true)
        elseif changeType == EFFECT_RESULT_FADED then
            self:UpdateDisplay(false)
        else
            self:UpdateDisplay()
        end
    end)

    self:UpdateDisplay()
end

function KRT.KOW:OnDeactivate()
    self._isShowing = nil
    if self.overlay then
        self.overlay:SetEnabled(false)
    end
end

-- =========================================================
-- Settings Menu
-- =========================================================

function KRT.KOW:GetLAMSubmenu()
    local overlay = self:EnsureOverlay()
    local controls = {
        {
            type = "checkbox",
            name = "Enable Module",
            getFunc = function() return self:SV().enabled end,
            setFunc = function(v) self:SetEnabled(v) end,
            width = "full",
        },
    }

    overlay:AppendPositionLAMControls(controls, {
        repositionTooltip = "Allows you to drag and reposition the reminder overlay.",
    })

    controls[#controls + 1] = {
        type = "editbox",
        name = "Reminder Text",
        isMultiline = false,
        getFunc = function() return self:SV().text end,
        setFunc = function(v)
            self:SV().text = IsNonEmptyString(v) and v or DEFAULTS.kow.text
            self:EnsureOverlay():ApplyStyle()
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }

    controls[#controls + 1] = {
        type = "colorpicker",
        name = "Text Color",
        getFunc = function()
            local c = self:SV().color or DEFAULTS.kow.color
            return c.r or 1, c.g or 0.85, c.b or 0.2
        end,
        setFunc = function(r, g, b)
            self:SV().color = { r = r, g = g, b = b }
            self:EnsureOverlay():ApplyStyle()
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }

    controls[#controls + 1] = {
        type = "slider",
        name = "Text Scale",
        min = 0.5,
        max = 3.0,
        step = 0.1,
        getFunc = function() return self:SV().fontScale end,
        setFunc = function(v)
            self:SV().fontScale = v
            self:EnsureOverlay():ApplyStyle()
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }

    controls[#controls + 1] = {
        type = "dropdown",
        name = "Text Side",
        choices = { "Left", "Center", "Right" },
        choicesValues = { "left", "center", "right" },
        getFunc = function() return self:SV().textSide end,
        setFunc = function(v)
            self:SV().textSide = v
            self:EnsureOverlay():ApplyStyle()
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }

    return {
        type = "submenu",
        name = "Overload Watcher",
        controls = controls,
    }
end
