local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Helpers
--------------------------------------------------
local charFilled = false

function Shared.CharSettings()
    local cv = ME.charVariables
    if not cv then return nil end
    if type(cv.actionBarCharSettings) ~= "table" then cv.actionBarCharSettings = {} end
    local settings = cv.actionBarCharSettings
    if not settings.seeded then
        local account = ME.savedVariables
        for key, value in pairs(AB.defaults) do
            local current = account and account[key]
            if current == nil then current = value end
            settings[key] = current
        end
        settings.seeded = true
        charFilled = true
    elseif not charFilled then
        for key, value in pairs(AB.defaults) do
            if settings[key] == nil then settings[key] = value end
        end
        charFilled = true
    end
    return settings
end

function AB:UsesCharacterSettings()
    return ME.charVariables ~= nil and ME.charVariables.actionBarUseCharacter == true
end

function Shared.SV()
    if AB:UsesCharacterSettings() then
        return Shared.CharSettings() or ME.savedVariables
    end
    return ME.savedVariables
end

function Shared.SavedTip()
    if AB:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function Shared.IsEnabled()
    local sv = Shared.SV()
    return sv ~= nil and sv.actionBarEnabled == true
end

function Shared.BuffsBelow()
    return Shared.IsEnabled() and Shared.SV().actionBarBuffs == "Below"
end

local function BuffSpace()
    return IsInGamepadPreferredMode() and Shared.BUFF_SPACE_GAMEPAD or Shared.BUFF_SPACE_KEYBOARD
end

function Shared.NumberText(value)
    local text = Shared.numberTexts[value]
    if not text then
        text = tostring(value)
        Shared.numberTexts[value] = text
    end
    return text
end

function Shared.PercentText(value)
    local text = Shared.percentTexts[value]
    if not text then
        text = value .. "%"
        Shared.percentTexts[value] = text
    end
    return text
end

function Shared.TimerText(ms)
    if ms >= 60000 then
        local minutes = zo_floor(ms / 60000)
        local text = Shared.minuteTexts[minutes]
        if not text then
            text = minutes .. "m"
            Shared.minuteTexts[minutes] = text
        end
        return text
    elseif ms >= 3000 then
        return Shared.NumberText(zo_floor(ms / 1000))
    end
    local tenths = zo_floor(ms / 100)
    if tenths < 0 then tenths = 0 end
    local text = Shared.tenthTexts[tenths]
    if not text then
        text = string.format("%.1f", tenths / 10)
        Shared.tenthTexts[tenths] = text
    end
    return text
end

function Shared.TimerColor(ms)
    if ms >= 3000 then return Shared.numR, Shared.numG, Shared.numB, 1 end
    if ms >= 1000 then return 1, 0.6, 0.1, 1 end
    return 1, 0.25, 0.25, 1
end

function Shared.SetLabel(label, text)
    if label.shown ~= text then
        label.shown = text
        label:SetText(text)
    end
end

function Shared.SetLabelColor(label, r, g, b)
    if label.r ~= r or label.g ~= g or label.b ~= b then
        label.r, label.g, label.b = r, g, b
        label:SetColor(r, g, b, 1)
    end
end

function Shared.Font(size, style)
    return string.format("%s|%d|%s", Shared.FONT, math.max(10, size), style or "thick-outline")
end

local function PickColor(style, custom, r, g, b)
    if style == "Custom" and type(custom) == "table" then
        return custom.r or 1, custom.g or 1, custom.b or 1
    end
    if style == "Gold" then return Shared.GOLD_R, Shared.GOLD_G, Shared.GOLD_B end
    if style == "Rainbow" then return 1, 1, 1 end
    return r, g, b
end

function Shared.ResolveColors()
    local r, g, b = 1, 1, 1
    local color = GetAllianceColor(GetUnitAlliance("player"))
    if color then r, g, b = color:UnpackRGB() end
    local sv = Shared.SV()
    Shared.ringR, Shared.ringG, Shared.ringB = PickColor(sv.actionBarRingStyle, sv.actionBarRingColor, r, g, b)
    Shared.numR, Shared.numG, Shared.numB = PickColor(sv.actionBarNumStyle, sv.actionBarNumColor, r, g, b)
    Shared.readyR, Shared.readyG, Shared.readyB = PickColor(sv.actionBarReadyStyle, sv.actionBarReadyColor, r, g, b)
    Shared.glowR, Shared.glowG, Shared.glowB = PickColor(sv.actionBarGlowStyle, sv.actionBarGlowColor, r, g, b)
    Shared.readyRainbow = sv.actionBarReadyStyle == "Rainbow"
    Shared.glowRainbow = sv.actionBarGlowStyle == "Rainbow"
end

local function ResolveBars()
    Shared.activeBar = GetActiveHotbarCategory()
    if Shared.activeBar == HOTBAR_CATEGORY_PRIMARY then
        Shared.backBar = HOTBAR_CATEGORY_BACKUP
    elseif Shared.activeBar == HOTBAR_CATEGORY_BACKUP then
        Shared.backBar = HOTBAR_CATEGORY_PRIMARY
    else
        Shared.backBar = nil
    end
end

local function StyleIcon(slotIndex, hotbar)
    if GetSlotType(slotIndex, hotbar) ~= ACTION_TYPE_ABILITY then return nil end
    local abilityId = GetSlotBoundId(slotIndex, hotbar)
    if not abilityId or abilityId == 0 then return nil end
    local skillType, lineIndex, skillIndex = GetSpecificSkillAbilityKeysByAbilityId(abilityId)
    if not (skillType and lineIndex and skillIndex) or skillType == 0 or lineIndex == 0 or skillIndex == 0 then
        return nil
    end
    local progressionId = GetProgressionSkillProgressionId(skillType, lineIndex, skillIndex)
    if not progressionId or progressionId == 0 then return nil end
    local collectibleId = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progressionId)
    if not collectibleId or collectibleId == 0 then return nil end
    local icon = GetCollectibleIcon(collectibleId)
    if type(icon) ~= "string" or icon == "" then return nil end
    return icon
end

local function SlotIcon(slotIndex, hotbar)
    if not hotbar or not IsSlotUsed(slotIndex, hotbar) then return nil end
    if hotbar ~= Shared.QUICKSLOT_BAR then
        local styled = StyleIcon(slotIndex, hotbar)
        if styled then return styled end
    end
    local icon = GetSlotTexture(slotIndex, hotbar)
    if type(icon) ~= "string" or icon == "" then return nil end
    return icon
end

--------------------------------------------------
-- Controls
--------------------------------------------------
function Shared.NewTexture(name, parent, path, level)
    local texture = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
    if path then texture:SetTexture(path) end
    texture:SetDrawLevel(level)
    return texture
end

local function NewLabel(name, parent, level)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetDrawLevel(level)
    return label
end

local function NewCooldown(name, parent, level)
    local cooldown = WINDOW_MANAGER:CreateControl(name, parent, CT_COOLDOWN)
    cooldown:SetDrawLevel(level)
    return cooldown
end

function Shared.ApplyEdge(slot)
    if slot.glow then
        slot.edge:SetColor(Shared.ringR, Shared.ringG, Shared.ringB, 1)
        return
    end
    slot.edge:SetColor(0, 0, 0, slot.used and 1 or 0.6)
end

local function CreateSlot(name, parent, slotIndex, withKey, isBack)
    local slot = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    slot.slotIndex = slotIndex
    slot.isBack = isBack
    slot.frame  = Shared.NewTexture(name .. "Frame", slot, nil, 2)
    slot.icon   = Shared.NewTexture(name .. "Icon", slot, nil, 3)
    slot.cd     = NewCooldown(name .. "Cooldown", slot, 4)
    slot.edge   = Shared.NewTexture(name .. "Edge", slot, Shared.TEX_FRAME, 5)
    slot.timer  = NewLabel(name .. "Timer", slot, 6)
    slot.stacks = NewLabel(name .. "Stacks", slot, 6)

    if isBack then slot.icon:SetDesaturation(1) end

    slot.edge:SetAnchorFill(slot)
    slot.frame:SetColor(0, 0, 0, 1)
    Shared.ApplyEdge(slot)
    slot.cd:SetFillColor(0, 0, 0, 0.7)
    slot.cd:SetHidden(true)
    slot.stacks:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    slot.stacks:SetVerticalAlignment(TEXT_ALIGN_TOP)
    slot.stacks:SetColor(0.45, 0.9, 1, 1)

    if withKey then
        slot.key = NewLabel(name .. "Key", parent, 1)
        ZO_Keybindings_RegisterLabelForBindingUpdate(slot.key, "ACTION_BUTTON_" .. slotIndex, false,
            "GAMEPAD_ACTION_BUTTON_" .. slotIndex, nil, nil, nil, Shared.KEY_SCALE)
    end
    return slot
end

local function UltimateKeys(label)
    if IsInGamepadPreferredMode() and ZO_Keybindings_ShouldShowGamepadKeybind() then
        label:SetText(ZO_Keybindings_GenerateIconKeyMarkup(KEY_GAMEPAD_LEFT_SHOULDER, Shared.KEY_SCALE)
            .. ZO_Keybindings_GenerateIconKeyMarkup(KEY_GAMEPAD_RIGHT_SHOULDER, Shared.KEY_SCALE))
    end
end

local function ClipRound(texture)
    texture:SetHandler("OnRectChanged", function(control, left, top, right, bottom)
        control:SetCircularClip((left + right) / 2, (top + bottom) / 2, (right - left) / 2)
    end)
end

local function CreateRound(name, parent, level)
    local round = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    round.bg    = Shared.NewTexture(name .. "Bg", round, Shared.TEX_DISC, level)
    round.icon  = Shared.NewTexture(name .. "Icon", round, nil, level + 1)
    round.track = Shared.NewTexture(name .. "Track", round, Shared.TEX_RING_EDGE, level + 2)
    round.fill  = NewCooldown(name .. "Fill", round, level + 3)

    round.bg:SetColor(0, 0, 0, 0.8)
    round.bg:SetAnchorFill(round)
    round.track:SetColor(0, 0, 0, 0.9)
    round.track:SetAnchorFill(round)
    round.fill:SetTexture(Shared.TEX_RING)
    round.fillTexture = Shared.TEX_RING
    round.fill:SetAnchorFill(round)
    ClipRound(round.icon)
    return round
end

local function CreateRing(name, parent, keyboardAction, gamepadAction, onKeyChanged)
    local ring = CreateRound(name, parent, 1)
    ring.value = NewLabel(name .. "Value", ring, 11)
    ring.sub   = NewLabel(name .. "Sub", ring, 11)
    ring.sub:SetColor(0.85, 0.85, 0.85, 1)
    ring.value:SetColor(1, 1, 1, 1)

    ring.key = NewLabel(name .. "Key", parent, 1)
    ZO_Keybindings_RegisterLabelForBindingUpdate(ring.key, keyboardAction, false, gamepadAction, onKeyChanged,
        nil, nil, Shared.KEY_SCALE)
    return ring
end

function AB:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_ActionBarPanel")
    panel:SetClampedToScreen(true)
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetHidden(true)
    self.panel = panel

    for i = 1, Shared.SLOT_COUNT do
        local slotIndex = Shared.FIRST_SLOT + i - 1
        Shared.front[i] = CreateSlot("AllinOne_ActionBarFront" .. i, panel, slotIndex, true, false)
        Shared.back[i]  = CreateSlot("AllinOne_ActionBarBack" .. i, panel, slotIndex, false, true)
    end

    local arrowTop = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_ActionBarArrowPanel")
    arrowTop:SetDrawLayer(DL_CONTROLS)
    arrowTop:SetDrawTier(DT_LOW)
    arrowTop:SetDrawLevel(2)
    arrowTop:SetHidden(true)
    arrowTop:SetAnchorFill(panel)
    self.arrowPanel = arrowTop
    self.arrowEdge = Shared.NewTexture("AllinOne_ActionBarArrowEdge", arrowTop, Shared.TEX_ARROW_EDGE, 1)
    self.arrowEdge:SetColor(0, 0, 0, 1)
    self.arrow = Shared.NewTexture("AllinOne_ActionBarArrow", arrowTop, Shared.TEX_ARROW, 2)

    self.potion   = CreateRing("AllinOne_ActionBarPotion", panel, "ACTION_BUTTON_9", "GAMEPAD_ACTION_BUTTON_9")
    self.ultimate = CreateRing("AllinOne_ActionBarUltimate", panel, "ACTION_BUTTON_" .. Shared.ULT_SLOT,
        "GAMEPAD_ACTION_BUTTON_" .. Shared.ULT_SLOT, UltimateKeys)
    local miniTop = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_ActionBarMiniPanel")
    miniTop:SetDrawLayer(DL_BACKGROUND)
    miniTop:SetDrawTier(DT_LOW)
    miniTop:SetDrawLevel(1)
    miniTop:SetHidden(true)
    miniTop:SetAnchorFill(panel)
    self.miniPanel = miniTop

    self.ultimate.mini = CreateRound("AllinOne_ActionBarUltimateBack", miniTop, 1)
    self.ultimate.mini.icon:SetDesaturation(1)
    self.ultimate.mini:SetHidden(true)
    self.ultimate.mini.value = NewLabel("AllinOne_ActionBarUltimateBackValue", self.ultimate.mini, 11)
    self.ultimate.mini.value:SetColor(1, 1, 1, 1)
    self.ultimate.mini.value:SetHidden(true)

    self.food = CreateRound("AllinOne_ActionBarFood", miniTop, 1)
    self.food.value = NewLabel("AllinOne_ActionBarFoodValue", self.food, 11)
    self.food.value:SetColor(1, 1, 1, 1)
    self.food.value:SetHidden(true)
    self.delve = CreateRound("AllinOne_ActionBarDelve", miniTop, 1)
    self.delve.value = NewLabel("AllinOne_ActionBarDelveValue", self.delve, 11)
    self.delve.value:SetColor(1, 1, 1, 1)
    self.delve.value:SetHidden(true)
    self.delve.icon:SetTexture(GetAbilityIcon(Shared.DELVE_BUFF_ID))
    self.attack = CreateRound("AllinOne_ActionBarAttack", miniTop, 1)
    self.attack.value = NewLabel("AllinOne_ActionBarAttackValue", self.attack, 11)
    self.attack.value:SetColor(1, 1, 1, 1)
    self.attack.value:SetHidden(true)
    self.attack.icon:SetTexture(Shared.ATTACK_ICON)
end

--------------------------------------------------
-- Layout
--------------------------------------------------
local function LayoutSlot(slot, panel, x, y, size, border, edge)
    slot:ClearAnchors()
    slot:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
    slot:SetDimensions(size, size)

    slot.frame:ClearAnchors()
    slot.frame:SetAnchor(TOPLEFT, slot, TOPLEFT, edge, edge)
    slot.frame:SetAnchor(BOTTOMRIGHT, slot, BOTTOMRIGHT, -edge, -edge)

    local inner = size - border * 2
    slot.icon:ClearAnchors()
    slot.icon:SetAnchor(CENTER, slot, CENTER, 0, 0)
    slot.icon:SetDimensions(inner, inner)
    slot.cd:ClearAnchors()
    slot.cd:SetAnchor(CENTER, slot, CENTER, 0, 0)
    slot.cd:SetDimensions(inner, inner)

    slot.timer:ClearAnchors()
    local timerSize = zo_floor(size * 0.58)
    slot.timer:SetAnchor(CENTER, slot, CENTER, 0, zo_floor(timerSize * Shared.NUMBER_DROP))
    slot.timer:SetFont(Shared.Font(timerSize))

    slot.stacks:ClearAnchors()
    slot.stacks:SetAnchor(TOPRIGHT, slot, TOPRIGHT, -border - 1, border)
    slot.stacks:SetDimensions(size, size)
    slot.stacks:SetFont(Shared.Font(zo_floor(size * 0.3)))
end

function Shared.SizeGlow(round, size)
    if not round.glow then return end
    round.glow:SetDimensions(zo_floor(size * Shared.GLOW_INNER), zo_floor(size * Shared.GLOW_INNER))
    round.glowOuter:SetDimensions(zo_floor(size * Shared.GLOW_OUTER), zo_floor(size * Shared.GLOW_OUTER))
end

local function LayoutRound(round, size)
    round:SetDimensions(size, size)
    Shared.SizeGlow(round, size)
    local iconSize = zo_floor(size * 0.8)
    round.icon:ClearAnchors()
    round.icon:SetAnchor(CENTER, round, CENTER, 0, 0)
    round.icon:SetDimensions(iconSize, iconSize)
    round.pct = nil
end

local function LayoutRing(ring, panel, centerX, centerY, ringSize, valueScale, valueDrop, keyY, keyHeight, showKeys)
    ring:ClearAnchors()
    ring:SetAnchor(CENTER, panel, TOPLEFT, centerX, centerY)
    ring:SetDimensions(ringSize, ringSize)

    LayoutRound(ring, ringSize)

    ring.value:ClearAnchors()
    local valueSize = zo_floor(ringSize * valueScale)
    ring.value:SetAnchor(CENTER, ring, CENTER, 0, zo_floor(valueSize * valueDrop))
    ring.value:SetFont(Shared.Font(valueSize))

    ring.sub:ClearAnchors()
    ring.sub:SetAnchor(TOP, ring, CENTER, 0, zo_floor(ringSize * 0.17))
    ring.sub:SetFont(Shared.Font(zo_floor(ringSize * 0.22)))

    ring.key:ClearAnchors()
    ring.key:SetAnchor(TOP, panel, TOPLEFT, centerX, keyY)
    ring.key:SetDimensions(ringSize, keyHeight)
    ring.key:SetFont(Shared.Font(zo_floor(keyHeight * 0.8), "soft-shadow-thick"))
    ring.key:SetHidden(not showKeys)
end

function AB:Layout()
    if not self.panel then return end
    local sv = Shared.SV()
    local panel = self.panel

    local size     = sv.actionBarSize
    local gap      = math.max(2, zo_floor(size * 0.08))
    local gapX     = gap
    local edge     = math.max(2, zo_floor(size * 0.08))
    local border   = math.max(1, edge - 1)
    local ringSize = zo_floor(size * 1.7)
    local arrowW   = zo_floor(size * 0.4)
    local showKeys = sv.actionBarButtons == true
    local keyH     = zo_floor(size * 0.5)
    local side     = gap * 2

    local rowsW  = Shared.SLOT_COUNT * size + (Shared.SLOT_COUNT - 1) * gapX
    local rowsH  = size * 2 + gap
    local miniSize = zo_floor(ringSize * 0.5)
    local miniPad  = zo_floor(ringSize * 0.14)
    local rowsX  = miniPad + ringSize + side + arrowW + gap
    local width  = rowsX + rowsW + side + ringSize + miniPad
    local height = rowsH + (showKeys and keyH or 0)

    panel:SetDimensions(width, height)
    self.panelHeight = height

    local backY = size + gap
    for i = 1, Shared.SLOT_COUNT do
        local x = rowsX + (i - 1) * (size + gapX)
        LayoutSlot(Shared.back[i], panel, x, backY, size, border, edge)
        LayoutSlot(Shared.front[i], panel, x, 0, size, border, edge)

        local key = Shared.front[i].key
        key:ClearAnchors()
        key:SetAnchor(TOP, panel, TOPLEFT, x + zo_floor(size / 2), rowsH)
        key:SetDimensions(size, keyH)
        key:SetFont(Shared.Font(zo_floor(keyH * 0.8), "soft-shadow-thick"))
        key:SetHidden(not showKeys)
    end

    local arrowSize = zo_floor(size * 0.53)
    self.arrow:SetDimensions(arrowSize, arrowSize)
    self.arrowEdge:SetDimensions(arrowSize, arrowSize)
    self.rowLayout = {
        rowsX  = rowsX,
        size   = size,
        gap    = gapX,
        backY  = backY,
        arrowX = miniPad + ringSize + side + zo_floor(arrowW / 2),
    }
    self:PlaceRows(true)

    local centerY = zo_floor(rowsH / 2)
    LayoutRing(self.potion, panel, miniPad + zo_floor(ringSize / 2), centerY, ringSize, 0.4, 0, rowsH, keyH, showKeys)
    LayoutRing(self.ultimate, panel, width - miniPad - zo_floor(ringSize / 2), centerY, ringSize, 0.3, Shared.NUMBER_DROP,
        rowsH, keyH, showKeys)

    local mini = self.ultimate.mini
    mini:ClearAnchors()
    mini:SetAnchor(CENTER, self.ultimate, BOTTOMRIGHT, -zo_floor(ringSize * 0.12), -zo_floor(ringSize * 0.1))
    LayoutRound(mini, miniSize)
    mini.value:ClearAnchors()
    mini.value:SetAnchor(CENTER, mini, CENTER, 0, 0)
    mini.value:SetFont(Shared.Font(zo_floor(miniSize * 0.34)))

    local food = self.food
    food:ClearAnchors()
    food:SetAnchor(CENTER, self.potion, BOTTOMLEFT, zo_floor(ringSize * 0.12), -zo_floor(ringSize * 0.1))
    LayoutRound(food, miniSize)
    food.value:ClearAnchors()
    food.value:SetAnchor(CENTER, food, CENTER, 0, 0)
    food.value:SetFont(Shared.Font(zo_floor(miniSize * 0.4)))

    local extraSize = miniSize
    local extras = {
        { self.delve,  zo_floor(ringSize * 0.237), zo_floor(ringSize * 0.015) },
        { self.attack, -zo_floor(ringSize * 0.047), zo_floor(ringSize * 0.428) },
    }
    for i = 1, #extras do
        local round, offsetX, offsetY = extras[i][1], extras[i][2], extras[i][3]
        round:ClearAnchors()
        round:SetAnchor(CENTER, self.potion, TOPLEFT, offsetX, offsetY)
        LayoutRound(round, extraSize)
        round.value:ClearAnchors()
        round.value:SetAnchor(CENTER, round, CENTER, 0, 0)
        round.value:SetFont(Shared.Font(zo_floor(extraSize * 0.4)))
    end
    self:ApplyStack()
    self:ApplyStretch()
end

function AB:ApplyPosition()
    if not self.panel then return end
    local sv = Shared.SV()
    local lift = 0
    if Shared.BuffsBelow() then
        lift = math.max(0, sv.actionBarPosY + BuffSpace() - GuiRoot:GetHeight())
    end
    self.panel:ClearAnchors()
    self.panel:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, sv.actionBarPosX, sv.actionBarPosY - lift)
    self:ApplyStack()
    self:ApplyStretch()
end

function Shared.StretchFactor()
    return zo_clamp(tonumber(Shared.SV().actionBarStretch) or 100, ME.STRETCH_MIN, ME.STRETCH_MAX) / 100
end

function AB:ApplyStretch()
    if not self.panel then return end
    local percent = Shared.StretchFactor() * 100
    local controls = { self.panel, self.miniPanel, self.arrowPanel }
    for i = 1, #controls do
        ME:ApplyStretch(controls[i], percent)
    end
    self:ApplyResourceLayout(GetControl("ZO_PlayerAttribute"))
end

--------------------------------------------------
-- Icons
--------------------------------------------------
local function SetSlotIcon(slot, hotbar)
    slot.hotbar = hotbar
    local icon = SlotIcon(slot.slotIndex, hotbar)
    slot.used = icon ~= nil
    if icon then
        slot.icon:SetTexture(icon)
        slot.icon:SetHidden(false)
    else
        slot.icon:SetHidden(true)
        slot.timer:SetHidden(true)
        slot.stacks:SetHidden(true)
        slot.cd:SetHidden(true)
        slot.cdExpire = nil
        slot.glow = nil
    end
    Shared.ApplyEdge(slot)
end

function AB:PlaceRows(force)
    local rows = self.rowLayout
    if not rows then return end
    local swapped = Shared.SV().actionBarStatic == true and Shared.activeBar == HOTBAR_CATEGORY_BACKUP
    if not force and self.rowsSwapped == swapped then return end
    self.rowsSwapped = swapped
    local activeY = swapped and rows.backY or 0
    local otherY  = swapped and 0 or rows.backY
    local panel = self.panel
    for i = 1, Shared.SLOT_COUNT do
        local x = rows.rowsX + (i - 1) * (rows.size + rows.gap)
        Shared.front[i]:ClearAnchors()
        Shared.front[i]:SetAnchor(TOPLEFT, panel, TOPLEFT, x, activeY)
        Shared.back[i]:ClearAnchors()
        Shared.back[i]:SetAnchor(TOPLEFT, panel, TOPLEFT, x, otherY)
    end
    local arrowY = activeY + zo_floor(rows.size / 2)
    self.arrow:ClearAnchors()
    self.arrow:SetAnchor(CENTER, panel, TOPLEFT, rows.arrowX, arrowY)
    self.arrowEdge:ClearAnchors()
    self.arrowEdge:SetAnchor(CENTER, panel, TOPLEFT, rows.arrowX, arrowY)
end

function AB:RefreshIcons()
    if not self.panel or not Shared.IsEnabled() then return end
    ResolveBars()
    self:PlaceRows()

    local hasBack = Shared.backBar ~= nil
    for i = 1, Shared.SLOT_COUNT do
        SetSlotIcon(Shared.front[i], Shared.activeBar)
        if hasBack then SetSlotIcon(Shared.back[i], Shared.backBar) end
        Shared.back[i]:SetHidden(not hasBack)
    end

    local ult = self.ultimate
    local ultIcon = SlotIcon(Shared.ULT_SLOT, Shared.activeBar)
    ult.used = ultIcon ~= nil
    if ultIcon then ult.icon:SetTexture(ultIcon) end
    ult.icon:SetHidden(not ultIcon)

    local mini = ult.mini
    local backUlt = SlotIcon(Shared.ULT_SLOT, Shared.backBar)
    mini.used = backUlt ~= nil
    if backUlt then mini.icon:SetTexture(backUlt) end
    mini:SetHidden(not backUlt)
    mini.pct = nil

    local potion = self.potion
    local quickslot = GetCurrentQuickslot()
    local potionIcon = quickslot and SlotIcon(quickslot, Shared.QUICKSLOT_BAR) or nil
    potion.slotIndex = quickslot
    potion.used = potionIcon ~= nil
    if potionIcon then potion.icon:SetTexture(potionIcon) end
    potion.icon:SetHidden(not potionIcon)

    self.potion.pct = nil
    self.ultimate.pct = nil
end
