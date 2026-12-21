-- =========================================================
-- Kwibus Colorless Pool (KCP)
-- =========================================================
-- Reminds you during combat when Colorless Pool is slotted
-- and your living, attackable reticle target lacks Minor Brittle.

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

local IsNonEmptyString = KRT.IsNonEmptyString

local DEFAULTS = {
    kcp = {
        enabled = true,
        text = "BRITTLE MISSING!",
        offsetX = 0,
        offsetY = 100,
        fontScale = 1.0,
        enableReposition = false,
    },
}

local BARS_TO_CHECK = { 0, 1 } -- Front bar (0) and Back bar (1)

KRT.KCP = {
    id = "kcp",
    defaults = DEFAULTS.kcp,
    SKILL_ID = 183267,  -- Colorless Pool skill ability ID
    DEBUFF_ID = 145975, -- Minor Brittle debuff ID
    BARS_TO_CHECK = BARS_TO_CHECK,

    overlay = nil,

    _slotted = false,
    _hasDebuff = false,
    _hasDebuffAtMs = 0,
    _isShowing = nil,
}

KRT:DefineModule(KRT.KCP)

-- =========================================================
-- Overlay
-- =========================================================

function KRT.KCP:EnsureOverlay()
    if self.overlay then return self.overlay end

    self.overlay = KRT.CreateTextOverlay({
        mod = self,
        name = "KwibusColorlessPool_UI",
        labelName = "KwibusColorlessPool_Lbl",
        font = "ZoFontCallout",
        color = { 1, 0, 0, 1 },
        anchorMode = "CENTER",
        defaultX = DEFAULTS.kcp.offsetX,
        defaultY = DEFAULTS.kcp.offsetY,
        drawLevel = 9999,
        getSV = function() return self:SV() end,
        svKeys = {
            x = "offsetX",
            y = "offsetY",
            reposition = "enableReposition",
            scale = "fontScale",
            text = "text",
        },
        defaultText = DEFAULTS.kcp.text,
        defaultScale = DEFAULTS.kcp.fontScale,
        minScale = 0.5,
        maxScale = 3.0,
        minWidth = 60,
        minHeight = 30,
        sceneFragment = { type = "hudFade", scenes = { "hud", "hudui" } },
        onRepositionChanged = function(isRep)
            self._isShowing = nil
            if not isRep then
                self:UpdateVisibility()
            end
        end,
    })

    self.overlay:ApplyStyle()
    return self.overlay
end

-- =========================================================
-- Skill Slotting & Debuff State
-- =========================================================

function KRT.KCP:_ComputeIsSkillSlotted()
    for _, bar in ipairs(self.BARS_TO_CHECK) do
        for slot = 3, 8 do
            if GetSlotBoundId(slot, bar) == self.SKILL_ID then
                return true
            end
        end
    end
    return false
end

function KRT.KCP:UpdateSlottedState()
    self._slotted = self:_ComputeIsSkillSlotted()
    return self._slotted
end

function KRT.KCP:IsSkillSlotted()
    return self._slotted == true
end

function KRT.KCP:_ComputeHasDebuff()
    for i = 1, GetNumBuffs("reticleover") do
        local _, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("reticleover", i)
        if id == self.DEBUFF_ID then
            return true
        end
    end
    return false
end

function KRT.KCP:HasDebuffCached(maxAgeMs)
    local nowMs = (type(GetFrameTimeMilliseconds) == "function" and GetFrameTimeMilliseconds())
        or KRT.GetRuntime().nowMs()
    if (nowMs - (self._hasDebuffAtMs or 0)) > (maxAgeMs or 120) then
        self._hasDebuff = self:_ComputeHasDebuff()
        self._hasDebuffAtMs = nowMs
    end
    return self._hasDebuff
end

function KRT.KCP:UpdateVisibility()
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

    local shouldShow = false
    if self._slotted
        and IsUnitInCombat("player")
        and DoesUnitExist("reticleover")
        and IsUnitAttackable("reticleover")
        and not IsUnitDead("reticleover") then
        shouldShow = not self:HasDebuffCached(120)
    end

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

function KRT.KCP:OnCombatUpdate()
    self:UpdateVisibility()
end

-- =========================================================
-- Managed Lifecycle
-- =========================================================

function KRT.KCP:OnActivate(sv)
    self._isShowing = nil
    self:EnsureOverlay()
    self.overlay:SetEnabled(true)

    local function OnSkillsChanged()
        self:UpdateSlottedState()
        self:OnCombatUpdate()
    end

    self:RegisterEvent(EVENT_ACTION_SLOTS_FULL_UPDATE, OnSkillsChanged)
    self:RegisterEvent(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, OnSkillsChanged)
    self:RegisterEvent(EVENT_ACTION_SLOT_UPDATED, OnSkillsChanged)

    self:RegisterEvent(EVENT_PLAYER_ACTIVATED, function()
        self:UpdateSlottedState()
        if self.overlay then
            self.overlay:ApplyAnchor()
        end
        self:OnCombatUpdate()
    end)

    self:RegisterEvent(EVENT_PLAYER_COMBAT_STATE, function()
        self:OnCombatUpdate()
    end)

    self:RegisterEvent(EVENT_RETICLE_TARGET_CHANGED, function()
        if not self._isShowing and not IsUnitInCombat("player") then return end
        self._hasDebuffAtMs = 0
        self:UpdateVisibility()
    end)

    self:RegisterEvent(EVENT_EFFECT_CHANGED, {
        { REGISTER_FILTER_UNIT_TAG, "reticleover" },
        { REGISTER_FILTER_ABILITY_ID, self.DEBUFF_ID },
    }, function()
        if not self._isShowing and not IsUnitInCombat("player") then return end
        self._hasDebuffAtMs = 0
        self:UpdateVisibility()
    end)

    self:UpdateSlottedState()
    self:OnCombatUpdate()
end

function KRT.KCP:OnDeactivate()
    self._slotted = false
    self._hasDebuff = false
    self._hasDebuffAtMs = 0
    self._isShowing = nil
    if self.overlay then
        self.overlay:SetEnabled(false)
    end
end

-- =========================================================
-- Settings Menu
-- =========================================================

function KRT.KCP:GetLAMSubmenu()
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
            self:SV().text = IsNonEmptyString(v) and v or DEFAULTS.kcp.text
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

    return {
        type = "submenu",
        name = "Kwibus Colorless Pool",
        controls = controls,
    }
end
