KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

local DEFAULTS = {
    enabled = true,
    offsetX = 0,
    offsetY = -100,
    fontScale = 1.0,
    enableReposition = false,
    enterText = "IN COMBAT",
    exitText = "WOW ENEMY DIED",
    durationMs = 3000,
    enterColor = { r = 1, g = 0, b = 0 },
    exitColor = { r = 0, g = 1, b = 0 },
}

local FALLBACK_COLOR = { r = 1, g = 1, b = 1 }
local REPOSITION_PLACEHOLDER = { text = "move me", color = { 1, 1, 1, 1 } }

local KIC = KRT:DefineModule({
    id = "kic",
    defaults = DEFAULTS,
    overlay = nil,
    _testRestoreReposition = false,
})
KRT.KIC = KIC

function KIC:EnsureOverlay()
    if self.overlay then return self.overlay end

    self.overlay = KRT.CreateTextOverlay({
        name = "KwibusInCombat_UI",
        labelName = "KwibusInCombat_UI_Label",
        mod = self,
        getSV = function() return self:SV() end,
        svKeys = {
            x = "offsetX",
            y = "offsetY",
            reposition = "enableReposition",
            scale = "fontScale",
        },
        font = "ZoFontWinH1",
        anchorMode = "CENTER",
        defaultX = DEFAULTS.offsetX,
        defaultY = DEFAULTS.offsetY,
        width = 400,
        height = 60,
        minWidth = 120,
        minHeight = 40,
        minScale = 0.5,
        maxScale = 2.0,
        defaultScale = DEFAULTS.fontScale,
        dragBackdrop = {
            name = "KwibusInCombat_UI_DragBG",
            centerColor = { 0, 0, 0, 0.4 },
            edgeColor = { 1, 1, 1, 0.67 },
            edgeSize = 1,
        },
        repositionPlaceholder = REPOSITION_PLACEHOLDER,
        sceneFragment = {
            type = "hudFade",
            scenes = { "hud", "hudui" },
        },
        enabled = self:IsEnabled(),
    })

    self.overlay:SyncSceneFragments({ show = false })
    return self.overlay
end

function KIC:ShowMessage(text, color, durationMs)
    local sv = self:SV()
    if not (sv and sv.enabled) then return end

    local overlay = self:EnsureOverlay()
    if not overlay then return end

    overlay:Show({
        text = text or "",
        color = color or FALLBACK_COLOR,
        durationMs = durationMs or sv.durationMs or DEFAULTS.durationMs,
    })
end

function KIC:OnCombatStateChanged(inCombat)
    local sv = self:SV()
    if not (sv and sv.enabled) then return end
    if sv.enableReposition then return end

    if inCombat then
        self:ShowMessage(sv.enterText, sv.enterColor, sv.durationMs)
    else
        self:ShowMessage(sv.exitText, sv.exitColor, sv.durationMs)
    end
end

function KIC:RunTest()
    local sv = self:SV()
    if not (sv and sv.enabled) then return end

    local overlay = self:EnsureOverlay()
    if not overlay then return end

    local prevMove = self._testRestoreReposition or (sv.enableReposition == true)
    self._testRestoreReposition = prevMove
    if sv.enableReposition then
        overlay:SetRepositioning(false)
    end

    local duration = sv.durationMs or DEFAULTS.durationMs
    self:ShowMessage(sv.enterText, sv.enterColor, duration)

    self:SetTimer("kic_test", duration + 500, function()
        local sv2 = self:SV()
        if not (sv2 and sv2.enabled) then
            self._testRestoreReposition = false
            return
        end

        local exitDuration = sv2.durationMs or DEFAULTS.durationMs
        self:ShowMessage(sv2.exitText, sv2.exitColor, exitDuration)

        if self._testRestoreReposition then
            self:SetTimer("kic_test", exitDuration, function()
                self._testRestoreReposition = false
                local sv3 = self:SV()
                if sv3 and sv3.enabled and self.overlay then
                    self.overlay:SetRepositioning(true)
                end
            end)
        end
    end)
end

function KIC:RegisterSlashCommands()
    if not SLASH_COMMANDS then return end
    SLASH_COMMANDS["/kic"] = function(arg)
        arg = string.lower(arg or "")
        if arg == "test" then
            self:RunTest()
        elseif type(d) == "function" then
            d("[KRT] /kic test")
        end
    end
end

function KIC:OnInitialize()
    if self.overlay then
        self.overlay:SetEnabled(false)
        self.overlay = nil
    end
    self._testRestoreReposition = false
    self:RegisterSlashCommands()
end

function KIC:OnActivate()
    local overlay = self:EnsureOverlay()
    if overlay then
        overlay:ApplyAnchor()
        overlay:ApplyStyle()
        overlay:SetEnabled(true)
    end

    self:RegisterEvent(EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        self:OnCombatStateChanged(inCombat)
    end)
end

function KIC:OnDeactivate()
    self._testRestoreReposition = false
    if self.overlay then
        self.overlay:SetEnabled(false)
    end
end

function KIC:GetLAMSubmenu()
    local overlay = self:EnsureOverlay()
    local controls = {
        {
            type = "checkbox",
            name = "Enable Module",
            getFunc = function() return self:SV().enabled end,
            setFunc = function(v) self:SetEnabled(v) end,
            default = DEFAULTS.enabled,
            width = "full",
        },
    }

    overlay:AppendPositionLAMControls(controls, {
        repositionName = "Enable Repositioning (Drag)",
        repositionTooltip = "Shows a drag box and a move me message.",
        repositionDefault = DEFAULTS.enableReposition,
        resetHorizontalName = "Reset Horizontal Position",
        resetVerticalName = "Reset Vertical Position",
    })

    controls[#controls + 1] = {
        type = "editbox",
        name = "Enter Combat Text",
        isMultiline = false,
        getFunc = function() return self:SV().enterText end,
        setFunc = function(v) self:SV().enterText = v end,
        default = DEFAULTS.enterText,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }
    controls[#controls + 1] = {
        type = "editbox",
        name = "Exit Combat Text",
        isMultiline = false,
        getFunc = function() return self:SV().exitText end,
        setFunc = function(v) self:SV().exitText = v end,
        default = DEFAULTS.exitText,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }
    controls[#controls + 1] = {
        type = "colorpicker",
        name = "Enter Combat Color",
        getFunc = function()
            local c = self:SV().enterColor or DEFAULTS.enterColor
            return c.r or c[1] or 1, c.g or c[2] or 0, c.b or c[3] or 0
        end,
        setFunc = function(r, g, b)
            local sv = self:SV()
            sv.enterColor = sv.enterColor or {}
            sv.enterColor.r, sv.enterColor.g, sv.enterColor.b = r, g, b
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }
    controls[#controls + 1] = {
        type = "colorpicker",
        name = "Exit Combat Color",
        getFunc = function()
            local c = self:SV().exitColor or DEFAULTS.exitColor
            return c.r or c[1] or 0, c.g or c[2] or 1, c.b or c[3] or 0
        end,
        setFunc = function(r, g, b)
            local sv = self:SV()
            sv.exitColor = sv.exitColor or {}
            sv.exitColor.r, sv.exitColor.g, sv.exitColor.b = r, g, b
        end,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }
    controls[#controls + 1] = {
        type = "slider",
        name = "Text Scale",
        min = 0.5,
        max = 2.0,
        step = 0.05,
        getFunc = function() return self:SV().fontScale end,
        setFunc = function(v)
            self:SV().fontScale = v
            if self.overlay then
                self.overlay:ApplyStyle()
            end
        end,
        default = DEFAULTS.fontScale,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }
    controls[#controls + 1] = {
        type = "slider",
        name = "Duration (ms)",
        min = 500,
        max = 8000,
        step = 100,
        getFunc = function() return self:SV().durationMs end,
        setFunc = function(v) self:SV().durationMs = v end,
        default = DEFAULTS.durationMs,
        width = "full",
        disabled = function() return not self:SV().enabled end,
    }

    return {
        type = "submenu",
        name = "Kwibus In Combat",
        controls = controls,
    }
end
