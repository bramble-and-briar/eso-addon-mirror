-- Diablo Frames Console 0.1.8, GPL-3.0-or-later.
-- Original art: Forsion. Original addon: BulDeZir.
-- Gamepad HUD port: native active buttons, event-driven orbs, shared addon settings.
local NAME = "DiabloFramesConsole"
local TEX = NAME .. "/Textures/"
local DFC = { pending = false, originals = {}, backSlots = {}, nativeTimers = {}, pools = {}, active = false }
DiabloFramesConsole = DFC
-- Centers in the artwork's coordinate space, not ESO's native action-bar width.
local WIDTH, HEIGHT = 605, 256
local ART_WIDTH = WIDTH + 2 * (256 - 77 + 200 - 90)
local SLOT_X = { -148, -74, 0, 74, 148, 238 }
-- The cropped frame's inner edges are 15 and 180 units above its bottom.
-- Allow for the 91-unit ultimate surround, not just its 70-unit slot.
local ACTIVE_Y, BACK_Y = 132, 40
local TIMER_UPDATE = NAME .. "InactiveTimers"
local MOUNT_UPDATE = NAME .. "MountWatch"
local function SlotNumber(index)
    return index == 6 and ACTION_BAR_ULTIMATE_SLOT_INDEX + 1 or ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + index
end
local PRESETS = {
    { name = "Compact", scale = 0.80 },
    { name = "Standard", scale = 1.00 },
    { name = "Large", scale = 1.10 },
}
local DEFAULTS = {
    enabled = true, preset = 2, backBar = true, backTimers = true,
    barX = 0, barHeight = 0,
    moveBuffs = true, buffX = 0, buffY = 0,
    moveSynergy = true, synergyX = 0, synergyY = 0,
}
local unpack = unpack or table.unpack
local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end
local function FormatPower(value)
    if value >= 1000 then return string.format("%.1fk", value / 1000) end
    return tostring(math.floor(value))
end
local function Anchor(control, point, relative, relativePoint, x, y)
    control:ClearAnchors()
    control:SetAnchor(point, relative, relativePoint, x or 0, y or 0)
    local state = DFC.originals[control]
    if state and state.anchors then
        state.point, state.relative, state.relativePoint = point, relative, relativePoint
        state.x, state.y = x or 0, y or 0
    end
end
local function StillAnchoredByUs(control, state)
    if not state.point or control:GetNumAnchors() ~= 1 then return false end
    local valid, point, relative, relativePoint, x, y = control:GetAnchor(0)
    return valid and point == state.point and relative == state.relative and relativePoint == state.relativePoint
        and x == state.x and y == state.y
end
local function Texture(name, parent, file, width, height, level)
    local control = WINDOW_MANAGER:CreateControl(NAME .. name, parent, CT_TEXTURE)
    control:SetDimensions(width, height)
    control:SetTexture(TEX .. file)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetDrawLevel(level or 1)
    control:SetMouseEnabled(false)
    return control
end
local function Label(name, parent, width, height)
    local control = WINDOW_MANAGER:CreateControl(NAME .. name, parent, CT_LABEL)
    control:SetDimensions(width, height)
    control:SetFont("ZoFontGamepad18")
    control:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetMouseEnabled(false)
    return control
end
-- All native state touched by this addon is recorded and restored on disable.
function DFC:Remember(control, sizeOnly)
    if not control or self.originals[control] then return end
    local state = { scale = control:GetScale() }
    self.originals[control] = state
    if sizeOnly then return end
    state.anchors = {}
    for index = 0, control:GetNumAnchors() - 1 do
        local valid, point, relative, relativePoint, x, y, constraints = control:GetAnchor(index)
        if valid then state.anchors[#state.anchors + 1] = { point, relative, relativePoint, x, y, constraints } end
    end
end
function DFC:RestoreNative()
    for control in pairs(self.originals) do self:RestoreControl(control) end
end
function DFC:RestoreControl(control)
    local state = control and self.originals[control]
    if not state then return end
    if state.anchors then
        control:ClearAnchors()
        for _, anchor in ipairs(state.anchors) do control:SetAnchor(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5], anchor[6]) end
    end
    if state.resized then control:SetDimensions(state.width, state.height) end
    if state.anchors or state.rescaled then control:SetScale(state.scale) end
    self.originals[control] = nil
end
local function SynergyContainer()
    return ZO_SynergyTopLevelContainer or (ZO_SynergyTopLevel and ZO_SynergyTopLevel:GetNamedChild("Container"))
end
function DFC:LayoutAuxiliaryControls(bottom, scale)
    local hudHeight = bottom + HEIGHT * scale
    local function Position(control, enabled, x, y, gap)
        if not control then return end
        if not enabled then self:RestoreControl(control); return end
        self:Remember(control)
        local horizontalLimit = math.max(0, GuiRoot:GetWidth() / 2 - 280)
        local offsetX = Clamp(x, -horizontalLimit, horizontalLimit)
        local height = Clamp(hudHeight + gap - y, 72, math.max(72, GuiRoot:GetHeight() - 72))
        Anchor(control, BOTTOM, GuiRoot, BOTTOM, offsetX, -height)
    end
    -- Move the containers only; ESO keeps ownership of icons, timers, visibility and bindings.
    Position(ZO_BuffDebuffTopLevelSelfContainer, self.settings.moveBuffs, self.settings.buffX, self.settings.buffY, 40)
    Position(SynergyContainer(), self.settings.moveSynergy, self.settings.synergyX, self.settings.synergyY, 120)
end
function DFC:CreatePool(name, parent, powerType, left, right, width, offset, color)
    local pool = { powerType = powerType, left = left, right = right, width = width,
        offset = offset or 0, value = -1, maximum = -1 }
    pool.fill = Texture(name .. "Fill", parent, "Smoke.dds", width, 150, 3)
    pool.fill:SetColor(unpack(color))
    pool.label = Label(name .. "Value", parent, 120, 46)
    pool.label:SetFont("ZoFontGamepad34")
    local bubble = Texture(name .. "Bubble", parent, "TooltipBorder.dds", 84, 84, 6)
    Anchor(bubble, CENTER, parent, TOPLEFT, offset == 75 and 150 or 0, -32)
    Anchor(pool.label, CENTER, bubble, CENTER)
    self.pools[powerType] = pool
    return pool
end
function DFC:UpdatePool(powerType, value, maximum)
    local pool = self.pools[powerType]
    if not pool then return end
    value, maximum = math.max(0, value or 0), math.max(0, maximum or 0)
    if pool.value == value and pool.maximum == maximum then return end
    pool.value, pool.maximum = value, maximum
    local fraction = maximum > 0 and Clamp(value / maximum, 0, 1) or 0
    local height = 150 * fraction
    pool.fill:SetHidden(height <= 0)
    pool.fill:SetHeight(math.max(0.01, height))
    pool.fill:SetTextureCoords(pool.left, pool.right, 1 - fraction, 1)
    Anchor(pool.fill, TOPLEFT, pool.parent, TOPLEFT, pool.offset, 150 - height)
    local text = FormatPower(value)
    if pool.text ~= text then pool.label:SetText(text); pool.text = text end
end
function DFC:Build()
    self.root = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Root")
    self.root:SetDimensions(WIDTH, HEIGHT)
    self.root:SetMouseEnabled(false)
    self.root:SetHidden(true)
    -- The upper part of each DDS is transparent. Use the same vertical crop on
    -- all three pieces so the visible panel fits both rows and gamepad glyphs.
    local middle = Texture("Middle", self.root, "FancyActionBarXpMiddleTest.dds", WIDTH, HEIGHT, 1)
    local left = Texture("Left", self.root, "FancyActionBarXpLeftTest.dds", 256, HEIGHT, 2)
    local right = Texture("Right", self.root, "FancyActionBarXpRightTest.dds", 256, HEIGHT, 2)
    for _, texture in ipairs({ middle, left, right }) do
        texture:SetTextureCoords(0, 1, 1 - 1 / 1.625, 1)
    end
    Anchor(middle, BOTTOM, self.root, BOTTOM)
    Anchor(left, BOTTOMRIGHT, middle, BOTTOMLEFT, 77, 0)
    Anchor(right, BOTTOMLEFT, middle, BOTTOMRIGHT, -77, 0)
    local demon = Texture("Demon", self.root, "Demon.dds", 200, 200, 10)
    local angel = Texture("Angel", self.root, "Angel.dds", 200, 200, 10)
    Anchor(demon, BOTTOMRIGHT, left, BOTTOMLEFT, 90, 0)
    Anchor(angel, BOTTOMLEFT, right, BOTTOMRIGHT, -90, 0)
    local function Orb(name, relative, point, relativePoint, x)
        local orb = WINDOW_MANAGER:CreateControl(NAME .. name, self.root, CT_CONTROL)
        orb:SetDimensions(150, 150)
        Anchor(orb, point, relative, relativePoint, x, -16)
        local shade = Texture(name .. "Shade", orb, "Shade.dds", 150, 150, 4)
        local border = Texture(name .. "Border", orb, "border.dds", 166, 166, 7)
        Anchor(shade, CENTER, orb, CENTER)
        Anchor(border, CENTER, orb, CENTER)
        return orb
    end
    local health = Orb("Health", left, BOTTOMLEFT, BOTTOMLEFT, 20)
    local resource = Orb("Resource", right, BOTTOMRIGHT, BOTTOMRIGHT, -20)
    self:CreatePool("Health", health, COMBAT_MECHANIC_FLAGS_HEALTH, 0, 1, 150, 0, { 1, 0.05, 0.05 }).parent = health
    self:CreatePool("Magicka", resource, COMBAT_MECHANIC_FLAGS_MAGICKA, 0, 0.5, 75, 0, { 0, 0.4, 1 }).parent = resource
    self:CreatePool("Stamina", resource, COMBAT_MECHANIC_FLAGS_STAMINA, 0.5, 0, 75, 75, { 0.1, 0.9, 0.1 }).parent = resource
    local split = Texture("Split", resource, "Split.dds", 166, 166, 8)
    Anchor(split, CENTER, resource, CENTER)
    -- The same label and line show mount stamina while riding.
    self.barName = Label("BarName", self.root, 320, 24)
    Anchor(self.barName, CENTER, self.root, BOTTOM, 0, -218)
    self.line = WINDOW_MANAGER:CreateControl(NAME .. "UltimateLine", self.root, CT_STATUSBAR)
    self.line:SetDimensions(591, 6)
    Anchor(self.line, CENTER, self.root, BOTTOM, 0, -191)
    self.line:SetMinMax(0, 1)
    self.line:SetColor(0.73, 0.3, 0.035, 1)
    self.line:SetMouseEnabled(false)
    self.activeRow = WINDOW_MANAGER:CreateControl(NAME .. "ActiveRow", self.root, CT_CONTROL)
    self.activeRow:SetDimensions(WIDTH, 70)
    Anchor(self.activeRow, CENTER, self.root, BOTTOM, 0, -ACTIVE_Y)
    -- Keep the scaled companion on the same grid even with the preview off.
    self.companionCenter = WINDOW_MANAGER:CreateControl(NAME .. "CompanionCenter", self.root, CT_CONTROL)
    self.companionCenter:SetDimensions(1, 1)
    Anchor(self.companionCenter, CENTER, self.root, BOTTOM, -SLOT_X[6], -BACK_Y)
    -- Inactive row is a display only. It never executes abilities or rebinds controls.
    self.backRoot = WINDOW_MANAGER:CreateControl(NAME .. "BackRoot", self.root, CT_CONTROL)
    self.backRoot:SetDimensions(WIDTH, 44)
    Anchor(self.backRoot, CENTER, self.root, BOTTOM, 0, -BACK_Y)
    for index = 1, 6 do
        local icon = WINDOW_MANAGER:CreateControl(NAME .. "Back" .. index, self.backRoot, CT_TEXTURE)
        icon:SetDimensions(44, 44)
        icon:SetDrawLayer(DL_CONTROLS)
        icon:SetAlpha(1)
        icon:SetDesaturation(0)
        icon:SetMouseEnabled(false)
        Anchor(icon, CENTER, self.backRoot, CENTER, SLOT_X[index], 0)
        local shade = WINDOW_MANAGER:CreateControl(NAME .. "TimerShade" .. index, icon, CT_TEXTURE)
        shade:SetDimensions(44, 24)
        shade:SetColor(0, 0, 0, 0.72)
        shade:SetDrawLayer(DL_OVERLAY)
        shade:SetDrawLevel(1)
        shade:SetMouseEnabled(false)
        Anchor(shade, CENTER, icon, CENTER)
        local timer = Label("Timer" .. index, icon, 58, 26)
        timer:SetFont("ZoFontGamepad22")
        timer:SetDrawLevel(2)
        Anchor(timer, CENTER, icon, CENTER)
        timer:SetHidden(true)
        shade:SetHidden(true)
        icon.timer, icon.shade, icon.seconds = timer, shade, 0
        self.backSlots[index] = icon
    end
    self.backRoot:SetHandler("OnEffectivelyHidden", function() self:StopTimers() end)
    self.backRoot:SetHandler("OnEffectivelyShown", function() self:RefreshTimers() end)
    self.fragment = ZO_HUDFadeSceneFragment:New(self.root)
    HUD_SCENE:AddFragment(self.fragment)
    HUD_UI_SCENE:AddFragment(self.fragment)
end
local function DisplayTime(icon, seconds)
    if icon.seconds == seconds then return end
    icon.seconds = seconds
    icon.shade:SetHidden(seconds == 0)
    icon.timer:SetHidden(seconds == 0)
    if seconds == 0 then
        icon.timer:SetText("")
        return
    end
    local text = tostring(seconds)
    if seconds >= 600 then
        text = tostring(math.ceil(seconds / 60)) .. "m"
    elseif seconds >= 60 then
        text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
    end
    icon.shade:SetWidth(#text > 3 and 56 or 44)
    if seconds <= 3 then icon.timer:SetColor(1, 0.72, 0.22, 1)
    else icon.timer:SetColor(1, 1, 1, 1) end
    icon.timer:SetText(text)
end
function DFC:StopTimers()
    if self.ticking then
        EVENT_MANAGER:UnregisterForUpdate(TIMER_UPDATE)
        self.ticking = false
    end
    for _, icon in ipairs(self.backSlots) do DisplayTime(icon, 0) end
end
function DFC:RefreshTimers()
    if not self.inactive or not self.settings.backTimers or not GetActionSlotEffectTimeRemaining
        or self.backRoot:IsControlHidden() or self.currentBar ~= GetActiveHotbarCategory() then
        self:StopTimers()
        return
    end
    -- Re-read ESO's effect time, not the global cooldown or a guessed cast duration.
    local running = false
    for index, icon in ipairs(self.backSlots) do
        local ms = icon.currentTexture and GetActionSlotEffectTimeRemaining(SlotNumber(index), self.inactive) or 0
        local seconds = ms > 0 and math.ceil(ms / 1000) or 0
        DisplayTime(icon, seconds)
        if seconds > 0 then running = true end
    end
    if running and not self.ticking then
        self.ticking = true
        EVENT_MANAGER:RegisterForUpdate(TIMER_UPDATE, 150, function() self:RefreshTimers() end)
    elseif not running and self.ticking then
        self:StopTimers()
    end
end
function DFC:HideBackBar()
    self.inactive, self.currentBar = nil, nil
    self:StopTimers()
    self.backRoot:SetHidden(true)
    for slot, alpha in pairs(self.nativeTimers) do
        slot:SetAlpha(alpha)
        self.nativeTimers[slot] = nil
    end
end
function DFC:RefreshBackBar()
    local category = GetActiveHotbarCategory()
    local normal = category == HOTBAR_CATEGORY_PRIMARY or category == HOTBAR_CATEGORY_BACKUP
    if not self.watchingMount then
        self.barName:SetText(category == HOTBAR_CATEGORY_BACKUP and "BACK BAR ACTIVE" or normal and "FRONT BAR ACTIVE" or "SPECIAL BAR ACTIVE")
    end
    if not normal or not self.active or self.zoning or not self.settings.backBar or IsUnitDead("player") then
        self:HideBackBar()
        return
    end
    local inactive = category == HOTBAR_CATEGORY_PRIMARY and HOTBAR_CATEGORY_BACKUP or HOTBAR_CATEGORY_PRIMARY
    self.currentBar, self.inactive = category, inactive
    for index = 1, 6 do
        local slot = SlotNumber(index)
        local texture = IsSlotUsed(slot, inactive) and GetSlotTexture(slot, inactive) or nil
        local icon = self.backSlots[index]
        if texture == "" then texture = nil end
        icon:SetHidden(not texture)
        if texture and icon.currentTexture ~= texture then icon:SetTexture(texture) end
        icon.currentTexture = texture or false
        -- Do not let ESO's second set of back-row icons overlap the custom row.
        -- Leave its effects, visibility logic and the user's UI settings intact.
        local native = ZO_ActionBar_GetButton(slot, inactive)
        if native and native.slot and native ~= ZO_ActionBar_GetButton(slot) then
            local control = native.slot
            if self.nativeTimers[control] == nil then self.nativeTimers[control] = control:GetAlpha() end
            control:SetAlpha(0)
        end
    end
    self.backRoot:SetHidden(false)
    self:RefreshTimers()
end
function DFC:RefreshPowers()
    for powerType in pairs(self.pools) do
        local value, maximum = GetUnitPower("player", powerType)
        self:UpdatePool(powerType, value, maximum)
    end
    if self.watchingMount then self:UpdateMountStamina() else self:UpdateUltimate() end
end
function DFC:UpdateUltimate()
    if self.watchingMount then return end
    local value = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local cost = GetSlotAbilityCost(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1, COMBAT_MECHANIC_FLAGS_ULTIMATE, GetActiveHotbarCategory())
    self.line:SetValue(cost and cost > 0 and Clamp((value or 0) / cost, 0, 1) or 0)
end
-- Keep the rider's green orb separate from the mount's stamina. An absent
-- maximum during loading (or on a passenger seat) is not an exhausted mount.
function DFC:UpdateMountStamina(value, maximum)
    if not self.watchingMount then return end
    if value == nil and COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA then
        value, maximum = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA)
    end
    local percent = -1
    if value and maximum and maximum > 0 then
        percent = math.floor(Clamp(value / maximum, 0, 1) * 100 + 0.5)
    end
    if self.mountPercent == percent then return end
    self.mountPercent = percent
    self.line:SetHidden(percent < 0)
    if percent >= 0 then
        self.line:SetValue(percent / 100)
        self.barName:SetText("MOUNT STAMINA " .. percent .. "%")
    else
        self.barName:SetText("MOUNTED")
    end
end
-- Reuse the dismount check to pick up late power data without a second timer.
function DFC:SetMountWatch(enabled)
    if self.watchingMount == enabled then return end
    self.watchingMount = enabled
    self.mountPercent = nil
    if enabled then
        self.line:SetColor(0.1, 0.9, 0.1, 1)
        EVENT_MANAGER:RegisterForUpdate(MOUNT_UPDATE, 500, function()
            if not self.watchingMount then return end
            if IsMounted() then self:UpdateMountStamina() else self:QueueLayout() end
        end)
    else
        EVENT_MANAGER:UnregisterForUpdate(MOUNT_UPDATE)
        self.line:SetColor(0.73, 0.3, 0.035, 1)
        self.line:SetHidden(false)
    end
end
function DFC:RefreshVisibility()
    local transformed = IsPlayerInWerewolfForm and IsPlayerInWerewolfForm() or false
    self.active = self.settings.enabled and IsInGamepadPreferredMode() and not transformed
    local mounted = IsMounted()
    local dismounted = self.watchingMount and not mounted and self.active and not self.zoning
    self:SetMountWatch(self.active and mounted and not self.zoning)
    if dismounted then self:ScheduleRechecks() end
    self.fragment:SetHiddenForReason(NAME, not self.active or IsUnitDead("player"))
    if PLAYER_ATTRIBUTE_BARS_FRAGMENT then
        PLAYER_ATTRIBUTE_BARS_FRAGMENT:SetHiddenForReason(NAME, self.active and not IsUnitDead("player"))
    end
end
-- Reposition existing labels/textures; ESO supplies platform-specific glyphs and bindings.
function DFC:PlacePrompts(button, companion)
    if not button or not button.slot then return end
    if button.buttonText then
        self:Remember(button.buttonText)
        if companion then
            Anchor(button.buttonText, BOTTOM, button.slot, BOTTOM)
        else
            -- Center the gamepad labels on the same baseline as the two shoulder keys.
            Anchor(button.buttonText, CENTER, button.slot, CENTER, 0, 52)
        end
    end
    local leftKey = button.leftKey or button.slot:GetNamedChild("LeftKeybind")
    local rightKey = button.rightKey or button.slot:GetNamedChild("RightKeybind")
    if leftKey and rightKey then
        self:Remember(leftKey)
        self:Remember(rightKey)
        leftKey:SetScale(0.7)
        rightKey:SetScale(0.7)
        if companion then
            Anchor(leftKey, RIGHT, button.slot, LEFT, -14, 0)
            Anchor(rightKey, LEFT, button.slot, RIGHT, 14, 0)
        else
            Anchor(leftKey, TOPRIGHT, button.slot, BOTTOM, -2, 3)
            Anchor(rightKey, TOPLEFT, button.slot, BOTTOM, 2, 3)
        end
    end
end
-- ESO's ultimate meter can restore the native key anchors as power changes.
-- Wait for its handlers to finish; do not rebuild the HUD on each power tick.
function DFC:QueueUltimatePrompts()
    if not self.active or self.promptsPending then return end
    self.promptsPending = true
    zo_callLater(function()
        self.promptsPending = false
        if not self.active or self.zoning or not self.settings.enabled or not IsInGamepadPreferredMode() then return end
        local slot = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1
        self:PlacePrompts(ZO_ActionBar_GetButton(slot))
        self:PlacePrompts(ZO_ActionBar_GetButton(slot, HOTBAR_CATEGORY_COMPANION), true)
    end, 0)
end
-- Gamepad template sizes are local units. The HUD preset belongs only on
-- ZO_ActionBar1; multiplying an already scaled child can shrink it on each load.
local function Playing(timeline)
    return timeline and timeline:IsPlaying()
end
function DFC:CheckSize(control, size)
    if not control then return false end
    self:Remember(control, true)
    local state = self.originals[control]
    local width, height = control:GetDimensions()
    if not state.width then state.width, state.height = width, height end
    local small = width < size - 0.5 or height < size - 0.5
    local scaled = control:GetScale() < 0.995
    if scaled then
        control:SetScale(1)
        state.rescaled = true
    end
    if small then
        control:SetDimensions(size, size)
        state.resized = true
    end
    return small or scaled
end
function DFC:CheckButtonSize(button, ultimate)
    if not button or not button.slot or Playing(button.hotbarSwapAnimation)
        or Playing(button.bounceAnimation) or Playing(button.iconBounceAnimation) then return end
    local size = ultimate and (ZO_GAMEPAD_ULTIMATE_BUTTON_SIZE or 67) or (ZO_GAMEPAD_ACTION_BUTTON_SIZE or 61)
    local slotChanged = self:CheckSize(button.slot, ultimate and 70 or 64)
    local cardChanged = self:CheckSize(button.flipCard, size)
    self:CheckSize(button.icon, size)
    -- ESO caches the flip card's dimensions in the swap animation.
    if (slotChanged or cardChanged) and button.hotbarSwapAnimation and button.ApplySwapAnimationStyle then
        button:ApplySwapAnimationStyle()
    end
end
function DFC:Layout()
    self:RefreshVisibility()
    if not self.active then self:HideBackBar(); self:RestoreNative(); return end
    if self.zoning then return end
    local preset = PRESETS[self.settings.preset] or PRESETS[2]
    local width, height = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    if width <= 0 or height <= 0 then return end
    local scale = math.min(preset.scale, width / ART_WIDTH, height / HEIGHT)
    local limit = math.max(0, (width - ART_WIDTH * scale) / 2)
    local x = Clamp(self.settings.barX, -limit, limit)
    -- Leave room above the frame for the enabled prompts at their default offsets.
    local headroom = self.settings.moveSynergy and 192 or self.settings.moveBuffs and 112 or 0
    local bottom = Clamp(self.settings.barHeight, 0, math.max(0, height - HEIGHT * scale - headroom))
    self.root:SetScale(scale)
    Anchor(self.root, BOTTOM, GuiRoot, BOTTOM, x, -bottom)
    self:LayoutAuxiliaryControls(bottom, scale)
    -- Native active bar has its own scene/visibility logic. Keep that intact.
    self:Remember(ZO_ActionBar1)
    ZO_ActionBar1:SetScale(scale)
    Anchor(ZO_ActionBar1, CENTER, self.activeRow, CENTER)
    local category = GetActiveHotbarCategory()
    local normalBar = category == HOTBAR_CATEGORY_PRIMARY or category == HOTBAR_CATEGORY_BACKUP
    local function Place(button, offsetX, ultimate)
        if not button or not button.slot then return end
        self:Remember(button.slot)
        if normalBar and not self.watchingMount and not IsUnitDead("player") then self:CheckButtonSize(button, ultimate) end
        Anchor(button.slot, CENTER, ZO_ActionBar1, CENTER, offsetX, 0)
        self:PlacePrompts(button)
    end
    for index, center in ipairs(SLOT_X) do Place(ZO_ActionBar_GetButton(SlotNumber(index)), center, index == 6) end
    Place(ZO_ActionBar_GetButton(1, HOTBAR_CATEGORY_QUICKSLOT_WHEEL), -SLOT_X[6])
    local companion = ZO_ActionBar_GetButton(ACTION_BAR_ULTIMATE_SLOT_INDEX + 1, HOTBAR_CATEGORY_COMPANION)
    if companion and companion.slot then
        self:Remember(companion.slot)
        companion.slot:SetScale(0.5)
        Anchor(companion.slot, CENTER, self.companionCenter, CENTER)
        self:PlacePrompts(companion, true)
    end
    self:RefreshBackBar()
    self:RefreshPowers()
end
function DFC:QueueLayout()
    if self.pending then return end
    self.pending = true
    zo_callLater(function()
        self.pending = false
        self:Layout()
    end, 100)
end
-- Zone loads and mount transitions can reapply the native style after the first layout.
function DFC:ScheduleRechecks()
    local token = {}
    self.layoutToken = token
    local function recheck()
        if self.layoutToken ~= token or self.zoning or not self.active or not self.settings.enabled
            or not IsInGamepadPreferredMode() or IsUnitDead("player") then return end
        self:Layout()
    end
    zo_callLater(recheck, 650)
    zo_callLater(recheck, 2000)
end
function DFC:ShowSettings()
    local library = LibHarvensAddonSettings
    if self.settingsMenu and library and library.ShowSettingsMenu then
        library.ShowSettingsMenu(self.settingsMenu)
    end
end
function DFC:ResetSettings()
    for key, value in pairs(DEFAULTS) do self.settings[key] = value end
    self:QueueLayout()
    if self.settingsMenu then self.settingsMenu:UpdateControls() end
end
function DFC:ResetPosition(kind)
    local keys = kind == "bar" and { "barX", "barHeight" }
        or kind == "buff" and { "moveBuffs", "buffX", "buffY" }
        or { "moveSynergy", "synergyX", "synergyY" }
    for _, key in ipairs(keys) do self.settings[key] = DEFAULTS[key] end
    self:QueueLayout()
    if self.settingsMenu then self.settingsMenu:UpdateControls() end
end
function DFC:BuildSettings()
    if self.settingsMenu then return end
    local library = LibHarvensAddonSettings
    if not library or not library.AddAddon then return end
    local menu = library:AddAddon("Diablo Frames Console", { allowDefaults = false, allowRefresh = true })
    self.settingsMenu = menu
    menu.author = "BulDeZir, Forsion; Console Adaptation Contributors"
    menu.version = "0.1.8"
    local function Checkbox(label, key, enableKey)
        menu:AddSetting({
            type = library.ST_CHECKBOX, label = label, default = DEFAULTS[key],
            getFunction = function() return self.settings[key] end,
            setFunction = function(value) self.settings[key] = value == true; self:QueueLayout() end,
            disable = enableKey and function() return not self.settings.enabled or not self.settings[enableKey] end,
        })
    end
    local function Offset(label, key, enableKey, low, high, step)
        menu:AddSetting({
            type = library.ST_SLIDER, label = label, default = DEFAULTS[key],
            min = low, max = high, step = step or 10, format = "%d", unit = " px",
            getFunction = function() return self.settings[key] end,
            setFunction = function(value)
                self.settings[key] = Clamp(math.floor(tonumber(value) or 0), low, high)
                self:QueueLayout()
            end,
            disable = function() return not self.settings.enabled or not self.settings[enableKey] end,
        })
    end
    Checkbox("Enable Diablo HUD", "enabled")
    local sizes = {}
    for index, preset in ipairs(PRESETS) do sizes[index] = { name = preset.name, preset = index } end
    menu:AddSetting({
        type = library.ST_DROPDOWN, label = "HUD Size", items = sizes, default = PRESETS[DEFAULTS.preset].name,
        getFunction = function() return PRESETS[self.settings.preset].name end,
        setFunction = function(_, name, item)
            for index, preset in ipairs(PRESETS) do
                if (item and item.preset == index) or name == preset.name then
                    self.settings.preset = index; self:QueueLayout(); return
                end
            end
        end,
    })
    Checkbox("Show Inactive Bar", "backBar")
    Checkbox("Show Inactive Bar Timers", "backTimers", "backBar")
    menu:AddSetting({ type = library.ST_LABEL, label = "Action Bar Position" })
    Offset("Action Bar Horizontal Offset", "barX", "enabled", -600, 600, 5)
    Offset("Action Bar Height From Bottom", "barHeight", "enabled", 0, 600, 5)
    menu:AddSetting({ type = library.ST_BUTTON, label = "Reset Action Bar Position", clickHandler = function() self:ResetPosition("bar") end })
    menu:AddSetting({ type = library.ST_LABEL, label = "Player Buff Bar" })
    Checkbox("Move Player Buff Bar", "moveBuffs")
    Offset("Buff Bar Horizontal Offset", "buffX", "moveBuffs", -600, 600)
    Offset("Buff Bar Vertical Offset", "buffY", "moveBuffs", -400, 400)
    menu:AddSetting({ type = library.ST_BUTTON, label = "Reset Buff Bar Position", clickHandler = function() self:ResetPosition("buff") end })
    menu:AddSetting({ type = library.ST_LABEL, label = "Synergy Prompt" })
    Checkbox("Move Synergy Prompt", "moveSynergy")
    Offset("Synergy Horizontal Offset", "synergyX", "moveSynergy", -600, 600)
    Offset("Synergy Vertical Offset", "synergyY", "moveSynergy", -400, 400)
    menu:AddSetting({ type = library.ST_BUTTON, label = "Reset Synergy Position", clickHandler = function() self:ResetPosition("synergy") end })
    menu:AddSetting({ type = library.ST_BUTTON, label = "Restore All Defaults", clickHandler = function() self:ResetSettings() end })
    SLASH_COMMANDS["/dfc"] = function(command)
        if command == "off" then self.settings.enabled = false; self:QueueLayout()
        elseif command == "on" then self.settings.enabled = true; self:QueueLayout()
        elseif command == "reset" then self:ResetSettings()
        else self:ShowSettings() end
    end
end
function DFC:Initialize()
    self.settings = ZO_SavedVars:NewAccountWide("DiabloFramesConsoleSavedVariables", 1, nil, DEFAULTS)
    self.settings.preset = Clamp(math.floor(tonumber(self.settings.preset) or 2), 1, #PRESETS)
    if self.settings.backTimers == nil then self.settings.backTimers = true end
    for _, key in ipairs({ "barX", "barHeight", "buffX", "buffY", "synergyX", "synergyY" }) do
        local value = tonumber(self.settings[key]) or 0
        if value ~= value then value = 0 end
        local limit = (key == "buffY" or key == "synergyY") and 400 or 600
        self.settings[key] = Clamp(math.floor(value), key == "barHeight" and 0 or -limit, limit)
    end
    self:Build()
    self:BuildSettings()
    local function LayoutEvent(event, mounted)
        if self.zoning then return end
        self:QueueLayout()
        if event == EVENT_MOUNTED_STATE_CHANGED and mounted then self:ScheduleRechecks() end
    end
    local events = { EVENT_ADD_ONS_LOADED, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,
        EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, EVENT_HOTBAR_SLOT_UPDATED,
        EVENT_ACTIVE_COMPANION_STATE_CHANGED, EVENT_SCREEN_RESIZED,
        EVENT_ALL_GUI_SCREENS_RESIZED, EVENT_PLAYER_DEAD, EVENT_PLAYER_ALIVE,
        EVENT_MOUNTED_STATE_CHANGED, EVENT_WEREWOLF_STATE_CHANGED, EVENT_ACTIVE_QUICKSLOT_CHANGED }
    -- An optional event missing on one platform must not truncate later registrations.
    for _, event in pairs(events) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, LayoutEvent)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_EFFECT_UPDATE, function(_, category)
        if category == self.inactive then self:RefreshTimers() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_EFFECTS_CLEARED, function() self:StopTimers() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        self.zoning = true
        self.layoutToken = nil
        self:SetMountWatch(false)
        self:HideBackBar()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        self.zoning = false
        self:QueueLayout()
        self:ScheduleRechecks()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        -- ESO may already have applied the new platform style to some controls.
        self:HideBackBar()
        self.layoutToken = nil
        for control, state in pairs(self.originals) do
            if StillAnchoredByUs(control, state) then
                self:RestoreControl(control)
            elseif state.anchors or state.rescaled then
                control:SetScale(state.scale)
            end
        end
        self.originals = {}
        self:QueueLayout()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_POWER_UPDATE, function(_, _, _, powerType, value, maximum)
        if self.active then
            if powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE then
                self:UpdateUltimate()
                self:QueueUltimatePrompts()
            elseif powerType == COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA then
                self:UpdateMountStamina(value, maximum)
            else self:UpdatePool(powerType, value, maximum) end
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME .. "Companion", EVENT_POWER_UPDATE, function() self:QueueUltimatePrompts() end)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Companion", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "companion", REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE)
    if EVENT_ULTIMATE_ABILITY_COST_CHANGED then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ULTIMATE_ABILITY_COST_CHANGED, function()
            self:UpdateUltimate()
            self:QueueUltimatePrompts()
        end)
    end
    if HUD_MANAGER and HUD_MANAGER.RegisterCallback then
        HUD_MANAGER:RegisterCallback("PropagateSettings", function()
            -- Native resize/style changes establish new restore anchors before our deferred layout.
            if ZO_BuffDebuffTopLevelSelfContainer then self.originals[ZO_BuffDebuffTopLevelSelfContainer] = nil end
            local synergy = SynergyContainer()
            if synergy then self.originals[synergy] = nil end
            self:QueueLayout()
        end)
    end
    self:QueueLayout()
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    DFC:Initialize()
end)
