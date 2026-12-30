-- Reuses the game's own target frame, so textures, gloss, colours and status
-- effects stay stock. Only the way health is spread over the two halves changes.

local ADDON_NAME = "RightToLeftTargetBar"

local STYLES = {
    gamepad = { offsetX = 10, rightX = -9, width = 16 },
    keyboard = { offsetX = 7, rightX = -7, width = 14 },
}

local function GetStyle()
    return IsInGamepadPreferredMode() and STYLES.gamepad or STYLES.keyboard
end

local function SetDirection(bar, alignment)
    bar:SetBarAlignment(alignment)
    local gloss = bar:GetNamedChild("Gloss")
    if gloss then gloss:SetBarAlignment(alignment) end
end

-- The tip is a REVERSE bar as wide as the angled end. To show only its left
-- part, move its right edge in and fill the same amount.
local function SetTipAmount(frame, tip, amount)
    local style = GetStyle()
    local filled = style.width * amount
    tip:SetHidden(amount <= 0)
    tip:ClearAnchors()
    tip:SetAnchor(RIGHT, frame.frame, LEFT, style.offsetX + filled, 0)
    tip:SetWidth(style.width)
    tip:SetMinMax(0, style.width)
    tip:SetValue(filled)
end

-- Colour at distance `t` from the outer end (0) to the centre (1), as stock.
local function ShadeAt(t)
    local colors = ZO_POWER_BAR_GRADIENT_COLORS[COMBAT_MECHANIC_FLAGS_HEALTH]
    local r1, g1, b1, a1 = colors[2]:UnpackRGBA()
    local r2, g2, b2, a2 = colors[1]:UnpackRGBA()
    local function Mix(x, y) return zo_clamp(x + (y - x) * t, 0, 1) end
    return ZO_ColorDef:New(Mix(r1, r2), Mix(g1, g2), Mix(b1, b2), Mix(a1, a2))
end

-- Both left pieces share one continuous gradient that reaches the
-- centre colour exactly at the centre, so no line shows there.
local function ApplyShading(leftBar, tip)
    local width = leftBar:GetWidth()
    if width <= 0 then return end
    local tipShare = GetStyle().width / width
    ZO_StatusBar_SetGradientColor(tip, { ShadeAt(tipShare), ShadeAt(0) })
    ZO_StatusBar_SetGradientColor(leftBar, { ShadeAt(tipShare), ShadeAt(1 + tipShare) })
end

-- Layout, left to right:
--   tip      static angled end
--   leftBar  starts after the tip and runs a little PAST the centre
--   rightBar starts at the centre and is drawn over that overlap, hiding
--            the left bar's angled end so there is no notch
local function ApplyLayout(frame, leftBar, rightBar, tip)
    local style = GetStyle()

    leftBar:ClearAnchors()
    leftBar:SetAnchor(LEFT, frame.frame, LEFT, style.offsetX + style.width, 0)
    leftBar:SetAnchor(RIGHT, frame.frame, CENTER, style.width, 0)

    rightBar:ClearAnchors()
    rightBar:SetAnchor(LEFT, frame.frame, CENTER, 0, 0)
    rightBar:SetAnchor(RIGHT, frame.frame, RIGHT, style.rightX, 0)
    rightBar:SetDrawLevel(560)
    rightBar:GetNamedChild("Gloss"):SetDrawLevel(561)

    SetDirection(leftBar, BAR_ALIGNMENT_NORMAL)
    SetDirection(rightBar, BAR_ALIGNMENT_NORMAL)

    ApplyTemplateToControl(tip, ZO_GetPlatformTemplate("ZO_TargetAttributeStatusBar"))
    ApplyTemplateToControl(tip:GetNamedChild("Gloss"), ZO_GetPlatformTemplate("ZO_TargetAttributeStatusBarGloss"))
    SetDirection(tip, BAR_ALIGNMENT_REVERSE)
    tip:SetFadeOutLossColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_POWER_FADE_OUT, COMBAT_MECHANIC_FLAGS_HEALTH))
    tip:SetFadeOutGainColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_POWER_FADE_IN, COMBAT_MECHANIC_FLAGS_HEALTH))
    ApplyShading(leftBar, tip)
end

local function Setup()
    local frame = ZO_UnitFrames_GetUnitFrame("reticleover")
    if not frame or not frame.healthBar then return end

    local healthBar = frame.healthBar
    local leftBar, rightBar = unpack(healthBar.barControls)
    if not rightBar then return end

    local tip = CreateControlFromVirtual("$(parent)Tip", leftBar, "RightToLeftTargetBar_Tip")
    ApplyLayout(frame, leftBar, rightBar, tip)

    -- A hidden bar that runs the game's normal smoothing on TOTAL health,
    -- so the drain crosses the middle without a gap.
    local total = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "Total", GuiRoot, CT_STATUSBAR)
    total:SetHidden(true)
    local totalMax = 0

    local function Distribute()
        local half = totalMax / 2
        local value = total:GetValue()
        local style = GetStyle()
        local leftWidth = leftBar:GetWidth()
        if leftWidth <= 0 then leftWidth = rightBar:GetWidth() end

        -- Health represented by the tip
        local tipMax = leftWidth > 0 and half * style.width / leftWidth or 0

        SetTipAmount(frame, tip, tipMax > 0 and zo_clamp(value / tipMax, 0, 1) or 0)
        leftBar:SetMinMax(0, half)
        leftBar:SetValue(zo_clamp(value - tipMax, 0, half))
        rightBar:SetMinMax(0, half)
        rightBar:SetValue(zo_max(value - half, 0))

        -- The shield module reads these as "half of max health".
        leftBar.max, rightBar.max = half, half
    end

    -- Re-split when the bar changes width, and restore our layout if the game resets it.
    leftBar:SetHandler("OnRectWidthChanged", function()
        ApplyShading(leftBar, tip)
        Distribute()
    end, ADDON_NAME)
    ZO_PostHook(frame, "ApplyVisualStyle", function()
        ApplyLayout(frame, leftBar, rightBar, tip)
        Distribute()
    end)
    total:SetHandler("OnValueChanged", Distribute)

    -- Regeneration arrows: one direction across the whole bar, instead of
    -- two mirrored sets. Damage over time runs right to left, healing left to right.
    if frame.attributeVisualizer then
        for module in pairs(frame.attributeVisualizer.visualModules) do
            if module.arrowPool and module.PlayArrow then
                module.PlayArrow = function(self, bar, stat, value, takeControl)
                    if stat == STAT_HEALTH_REGEN_COMBAT then
                        -- The game's "right side" arrow, given the full width
                        self:PlayRightArrow(bar, value > 0, 1.0, takeControl)
                    end
                end
            end
        end
    end

    -- Shields, trauma and anti-healing overlays
    local shieldModule
    local visualizer = frame.attributeVisualizer
    if visualizer then
        for module in pairs(visualizer.visualModules) do
            if module.layoutData and module.layoutData.barLeftOverlayTemplate then
                shieldModule = module
            end
        end
    end

    if shieldModule then
        -- Place an overlay covering `value / attributeMax` of the whole bar,
        -- starting at the left edge.
        shieldModule.ApplyValueToBar = function(self, attributeBar, barInfo, leftControl, rightControl, value)
            local percent = zo_clamp(value / barInfo.attributeMax, 0, 1)
            local halfWidth = leftBar:GetWidth()
            local leftWidth = halfWidth * zo_min(percent * 2, 1)
            local rightWidth = halfWidth * zo_max(percent * 2 - 1, 0)

            leftControl:SetHidden(percent <= .01)
            leftControl:ClearAnchors()
            leftControl:SetAnchor(LEFT, tip, LEFT, 0, 0)
            leftControl:SetAnchor(RIGHT, tip, LEFT, leftWidth, 0)

            if rightControl then
                rightControl:SetHidden(percent <= .01 or rightWidth <= 0)
                rightControl:ClearAnchors()
                rightControl:SetAnchor(LEFT, rightBar, LEFT, 0, 0)
                rightControl:SetAnchor(RIGHT, rightBar, LEFT, rightWidth, 0)
            end
        end

        local originalChanged = shieldModule.OnStatusBarValueChanged
        shieldModule.OnStatusBarValueChanged = function(self, attributeBar, barInfo)
            if totalMax <= 0 then return end
            -- The stock maths expects "half" units.
            barInfo.attributeValue = total:GetValue() / 2
            barInfo.attributeMax = totalMax / 2
            originalChanged(self, attributeBar, barInfo)
        end

        total:SetHandler("OnValueChanged", function()
            Distribute()
            local info = shieldModule.attributeInfo and shieldModule.attributeInfo[ATTRIBUTE_HEALTH]
            if info then shieldModule:UpdateValue(frame.frame, info) end
        end)
    end

    -- Replace the update for this one bar only (not group or player frames).
    healthBar.Update = function(self, barType, cur, max, forceInit)
        totalMax = max
        ZO_StatusBar_SmoothTransition(total, cur, max, forceInit)
        Distribute()

        local updateValue = cur ~= self.currentValue or max ~= self.maxValue
        local updateType = barType ~= self.barType
        self.currentValue, self.maxValue = cur, max
        if updateType then
            self.barType = barType
            self.barTypeName = GetString("SI_COMBATMECHANICFLAGS", barType)
        end
        self:UpdateText(updateType, updateValue)
    end

    local health, maxHealth = GetUnitPower("reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
    healthBar:Update(COMBAT_MECHANIC_FLAGS_HEALTH, health, maxHealth, true)
end

-- Boss bar: same three pieces as the target bar, using the boss bar's own art.
local BOSS_END_WIDTH = 11 -- width of the angled end on these bars

local function SetupBossBar()
    if not BOSS_BAR then return end
    local leftBar, rightBar = unpack(BOSS_BAR.bars)
    local container = leftBar:GetParent()

    local tip = CreateControlFromVirtual("$(parent)Tip", leftBar, "RightToLeftTargetBar_BossTip")
    tip:SetDrawLevel(leftBar:GetDrawLevel())

    leftBar:ClearAnchors()
    leftBar:SetAnchor(LEFT, container, LEFT, BOSS_END_WIDTH, 0)
    leftBar:SetAnchor(RIGHT, container, CENTER, BOSS_END_WIDTH, 0)
    rightBar:ClearAnchors()
    rightBar:SetAnchor(LEFT, container, CENTER, 0, 0)
    rightBar:SetAnchor(RIGHT, container, RIGHT, 0, 0)
    rightBar:SetDrawLevel(560)
    rightBar:GetNamedChild("Gloss"):SetDrawLevel(561)

    SetDirection(leftBar, BAR_ALIGNMENT_NORMAL)
    SetDirection(rightBar, BAR_ALIGNMENT_NORMAL)
    SetDirection(tip, BAR_ALIGNMENT_REVERSE)

    local total = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "BossTotal", GuiRoot, CT_STATUSBAR)
    total:SetHidden(true)
    local totalMax = 1

    local function Distribute()
        local width = leftBar:GetWidth()
        if width <= 0 then return end
        local half = totalMax / 2
        local value = total:GetValue()
        local tipMax = half * BOSS_END_WIDTH / width
        local filled = BOSS_END_WIDTH * zo_clamp(value / tipMax, 0, 1)

        tip:SetHidden(filled <= 0)
        tip:ClearAnchors()
        tip:SetAnchor(RIGHT, container, LEFT, filled, 0)
        tip:SetDimensions(BOSS_END_WIDTH, leftBar:GetHeight())
        tip:SetMinMax(0, BOSS_END_WIDTH)
        tip:SetValue(filled)

        leftBar:SetMinMax(0, half)
        leftBar:SetValue(zo_clamp(value - tipMax, 0, half))
        rightBar:SetMinMax(0, half)
        rightBar:SetValue(zo_max(value - half, 0))
    end

    local function Refresh()
        local width = leftBar:GetWidth()
        if width > 0 then
            local share = BOSS_END_WIDTH / width
            ZO_StatusBar_SetGradientColor(tip, { ShadeAt(share), ShadeAt(0) })
            ZO_StatusBar_SetGradientColor(leftBar, { ShadeAt(share), ShadeAt(1 + share) })
        end
        Distribute()
    end

    total:SetHandler("OnValueChanged", Distribute)
    leftBar:SetHandler("OnRectWidthChanged", Refresh, ADDON_NAME)
    leftBar:SetHandler("OnRectHeightChanged", Distribute, ADDON_NAME)

    BOSS_BAR.RefreshBossHealthBar = function(self, smoothAnimate)
        local health, maxHealth = 0, 0
        for _, boss in pairs(self.bossHealthValues) do
            health = health + boss.health
            maxHealth = maxHealth + boss.maxHealth
        end

        totalMax = zo_max(maxHealth, 1)
        ZO_StatusBar_SmoothTransition(total, health, totalMax, not smoothAnimate)
        Distribute()

        self.healthText:SetText(ZO_FormatResourceBarCurrentAndMax(health, maxHealth))
        COMPASS_FRAME:SetBossBarActive(health > 0)
    end

    Refresh()
    BOSS_BAR:RefreshBossHealthBar(false)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
    Setup()
    SetupBossBar()
end)
