-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Skill bar: larger, in one joined bronze frame (Artwork.lua), two spaced rows and a
-- countdown at the bottom of each ability. The timers and the second row come from
-- Timers.lua, or from Lui Extended after "/herald lui back".
local HUD = BlackmoonHerald
local MEDIA = "BlackmoonHerald/media/"
local FRONT_FIRST, FRONT_LAST, ULTIMATE = 3, 7, 8
local BACK_OFFSET = 50 -- Lui Extended numbers its second row 53 to 57
local SLOT_GAP = 10    -- between slots, so that the frames meet edge to edge
local ROW_FACTOR = 0.96 -- of the bar height, between the two rows
local ARROW = 11
local SLOT, BADGE = 50, 28

-- { setting, value }
local LUI_SETTINGS = {
    { "BarShowBack", true },
    { "BarShowLabel", true },
    { "BarGameFallbackTimers", true }, -- timers the game knows and Lui Extended does not; hides the game's own
    { "BarMillis", true },
    { "BarMillisAboveTen", false },
    { "BarFontSize", 22 },
    { "BarLabelPosition", -28 },
    { "UltimateFontSize", 20 },
    { "UltimateLabelPosition", -28 },
    { "GlobalShowGCD", true }, -- the short sweep right after any ability
}

local frames = {}
local settingsChanged = false

local function LuiBar()
    local bar = LUIE and LUIE.ActionBar
    if bar and bar.Enabled and type(bar.SV) == "table" then return bar end
end

local function WriteLuiSettings()
    local bar = LuiBar()
    if not bar or HUD.sv.barBackup then return end
    local backup = {}
    local hadSweep = bar.SV.GlobalShowGCD
    for _, entry in ipairs(LUI_SETTINGS) do
        backup[entry[1]] = bar.SV[entry[1]]
        bar.SV[entry[1]] = entry[2]
    end
    HUD.sv.barBackup = backup
    if not hadSweep and bar.HookGCD then bar.HookGCD() end
    settingsChanged = true
end

local function RestoreLuiSettings()
    local bar = LuiBar()
    if bar and HUD.sv.barBackup then
        for key, value in pairs(HUD.sv.barBackup) do bar.SV[key] = value end
    end
    HUD.sv.barBackup = nil
end

local function AddTexture(parent, suffix, file, size, point, relativePoint, y)
    local key = parent:GetName() .. suffix
    if frames[key] then return end
    local t = WINDOW_MANAGER:CreateControl("BlackmoonHerald" .. key, parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file)
    HUD.Tone(t, file)
    t:SetDimensions(size, size)
    -- On the slot, not on its flipping card, so the frame stays still during a weapon swap.
    t:SetAnchor(point, parent, relativePoint, 0, y or 0)
    t:SetDrawTier(DT_MEDIUM)
    t:SetDrawLayer(DL_OVERLAY)
    t:SetDrawLevel(5)
    t:SetMouseEnabled(false)
    frames[key] = t
end

local function Frame(button)
    if not (button and button.slot) then return end
    HUD.AddRing(button.slot)
    local decoration = button.slot:GetNamedChild("Decoration")
    if decoration then decoration:SetAlpha(0) end
end

-- All slots at the same distance: quickslot, the companion's ultimate while one is with you,
-- the five skills, your ultimate. The game leaves gaps for its weapon swap button and before
-- the ultimate. Same anchor points as the game's, so that it can place them again.
local PlaceSwapButton
local function PlaceSlots()
    local first, ultimate = ZO_ActionBar_GetButton(FRONT_FIRST), ZO_ActionBar_GetButton(ULTIMATE)
    local quickslot = ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    local companion = ZO_ActionBar_GetButton(ULTIMATE, HOTBAR_CATEGORY_COMPANION)
    if not (first and ultimate and quickslot) then return end
    local hasCompanion = companion and DoesUnitExist("companion") and HasActiveCompanion()
    local step = SLOT + SLOT_GAP
    local before = hasCompanion and 2 or 1
    local width = (before + 6) * step - SLOT_GAP
    for _, button in ipairs({ first, ultimate, quickslot, companion }) do button.slot:ClearAnchors() end
    first.slot:SetAnchor(LEFT, ZO_ActionBar1, CENTER, before * step - width / 2, -7)
    if companion then companion:ApplyAnchor(first.slot, SLOT_GAP, true) end
    quickslot:ApplyAnchor(hasCompanion and companion.slot or first.slot, SLOT_GAP, true)
    ultimate:ApplyAnchor(ZO_ActionBar_GetButton(FRONT_LAST).slot, SLOT_GAP)
    PlaceSwapButton(before * step - width / 2 + 2 * step + SLOT / 2)
end

-- On the badge, but hung on the bar itself: at a change of mode the game hangs its slots on this
-- button again, and it must not hang on one of them in turn.
function PlaceSwapButton(x)
    local button = ZO_ActionBar1:GetNamedChild("WeaponSwap")
    if not button then return end
    button:SetAlpha(0)
    button:SetDimensions(BADGE, BADGE)
    button:ClearAnchors()
    button:SetAnchor(CENTER, ZO_ActionBar1, CENTER, x, -7 - SLOT / 2 - 8.5)
end

-- Weapon swap: a small bronze badge between the two rows, with the number of the bar in
-- use. The game's own button lies on it, invisible, so a click still swaps.
local badge
local function UpdateBadge()
    if not badge then return end
    local earned = GetUnitLevel("player") >= GetWeaponSwapUnlockedLevel()
    badge:SetHidden(not earned)
    badge.number:SetText(GetActiveHotbarCategory() == HOTBAR_CATEGORY_BACKUP and "II" or "I")
end

function HUD.SwapBadgeTop()
    return badge and not badge:IsHidden() and badge:GetTop() or nil
end

local function PlaceSwapBadge()
    local button, middle = ZO_ActionBar1:GetNamedChild("WeaponSwap"), ZO_ActionBar_GetButton(FRONT_FIRST + 2)
    if not (button and middle) then return end
    if not badge then
        badge = WINDOW_MANAGER:CreateControl("BlackmoonHeraldSwap", ZO_ActionBar1, CT_CONTROL)
        badge:SetDimensions(BADGE, BADGE)
        badge:SetMouseEnabled(false)
        local dark = WINDOW_MANAGER:CreateControl("BlackmoonHeraldSwapDark", badge, CT_TEXTURE)
        dark:SetTexture(MEDIA .. "fr_flat.dds")
        dark:SetColor(0.04, 0.035, 0.03, 1)
        dark:SetDimensions(BADGE - 5, BADGE - 5)
        local ring = WINDOW_MANAGER:CreateControl("BlackmoonHeraldSwapRing", badge, CT_TEXTURE)
        ring:SetTexture(MEDIA .. "bar_slot.dds")
        ring:SetDimensions(BADGE, BADGE)
        HUD.Tone(ring, "bar_slot")
        badge.number = WINDOW_MANAGER:CreateControl("BlackmoonHeraldSwapNumber", badge, CT_LABEL)
        badge.number:SetFont("$(ANTIQUE_FONT)|15|soft-shadow-thin")
        badge.number:SetDimensions(BADGE, BADGE)
        badge.number:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        badge.number:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        badge.number:SetColor(0.96, 0.84, 0.56, 1)
        for level, part in ipairs({ dark, ring, badge.number }) do
            part:SetAnchor(CENTER, badge, CENTER, 0, 0)
            part:SetMouseEnabled(false)
            part:SetDrawTier(DT_HIGH)
            part:SetDrawLayer(DL_OVERLAY)
            part:SetDrawLevel(10 + level)
        end
        EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldSwap", 200, UpdateBadge)
    end
    badge:ClearAnchors()
    badge:SetAnchor(CENTER, middle.slot, TOP, 0, -8.5) -- half of the room between the rows
    button:SetDrawTier(DT_HIGH)
    UpdateBadge()
end

-- Gamepad mode has larger slots, frames of its own and other key names. Ours keep one size and
-- one look in both modes, so everything that hangs on the slots fits.
local ICON = 47
local dressed, keyNames = {}, {}
local PAD_ART = { "Backdrop", "Frame", "FillAnimationLeft", "FillAnimationRight", "LeftKeybind", "RightKeybind", "CooldownEdge" }

function HUD.QuietPadArt(button)
    for _, name in ipairs(PAD_ART) do
        local piece = button.slot:GetNamedChild(name)
        if piece then piece:SetAlpha(0) end
    end
end

-- The game's short bounce after each skill, for our size: shrink, grow, back.
local function SetBounce(button)
    for timeline, small in pairs({ [button.bounceAnimation or false] = 0.9, [button.iconBounceAnimation or false] = 0.8 }) do
        if timeline then
            for i, sizes in ipairs({ { 1, small }, { small, 1.1 }, { 1.1, 1 } }) do
                local step = timeline:GetAnimation(i)
                step:SetStartAndEndWidth(ICON * sizes[1], ICON * sizes[2])
                step:SetStartAndEndHeight(ICON * sizes[1], ICON * sizes[2])
            end
        end
    end
end

-- The two keys that make up an ultimate: both shoulder buttons, for the companion both sticks.
local function PairName(button, companion)
    local label = keyNames[button]
    local show = HUD.IsPad() and (not ZO_Keybindings_ShouldShowGamepadKeybind or ZO_Keybindings_ShouldShowGamepadKeybind())
    if not label then
        if not (show and ZO_Keybindings_GenerateIconKeyMarkup) then return end
        label = WINDOW_MANAGER:CreateControl("BlackmoonHerald" .. button.slot:GetName() .. "Keys", button.slot, CT_LABEL)
        label:SetFont("$(GAMEPAD_MEDIUM_FONT)|12|soft-shadow-thin")
        label:SetDimensions(SLOT + SLOT_GAP, 22)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetAnchor(TOP, button.slot, BOTTOM, 0, -3)
        label:SetMouseEnabled(false)
        label:SetDrawTier(DT_HIGH)
        local left, right = KEY_GAMEPAD_LEFT_SHOULDER, KEY_GAMEPAD_RIGHT_SHOULDER
        if companion then left, right = KEY_GAMEPAD_LEFT_STICK, KEY_GAMEPAD_RIGHT_STICK end
        label:SetText(ZO_Keybindings_GenerateIconKeyMarkup(left, 180) .. ZO_Keybindings_GenerateIconKeyMarkup(right, 180))
        keyNames[button] = label
    end
    label:SetHidden(not show)
    if button.buttonText then button.buttonText:SetHidden(show) end
end

local function SizeForPad(button)
    if not (HUD.sv.bar and HUD.IsPad()) then return end
    local slot = button.slot
    slot:SetDimensions(SLOT, SLOT)
    local card, icon = button.flipCard or slot:GetNamedChild("FlipCard"), button.icon or slot:GetNamedChild("Icon")
    if card then card:SetDimensions(ICON, ICON) end
    if icon and card then icon:SetDimensions(ICON, ICON) end
    HUD.QuietPadArt(button)
    if button.buttonText then
        button.buttonText:SetFont("$(GAMEPAD_MEDIUM_FONT)|12|soft-shadow-thin")
        button.buttonText:SetDimensions(SLOT + SLOT_GAP, 22)
        button.buttonText:ClearAnchors()
        button.buttonText:SetAnchor(TOP, slot, BOTTOM, 0, -3)
    end
    if button.countText then button.countText:SetFont("ZoFontGameShadow") end
    button.needsAnimationParameterUpdate = true
    if button.ApplySwapAnimationStyle then button:ApplySwapAnimationStyle() end
end

local function DressButton(button, ultimate, companion)
    if not (button and button.slot) then return end
    if not dressed[button] then
        dressed[button] = true
        if button.ApplyStyle then
            SecurePostHook(button, "ApplyStyle", function(self) HUD.Guarded("barError", nil, SizeForPad)(self) end)
        end
        if button.SetBounceAnimationParameters then
            SecurePostHook(button, "SetBounceAnimationParameters", function(self)
                if HUD.sv.bar and HUD.IsPad() then HUD.Guarded("barError", nil, SetBounce)(self) end
            end)
        end
    end
    SizeForPad(button)
    if ultimate then PairName(button, companion) end
end

local function EachButton(what)
    for slot = FRONT_FIRST, FRONT_LAST do what(ZO_ActionBar_GetButton(slot)) end
    what(ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL))
    what(ZO_ActionBar_GetButton(ULTIMATE), true)
    what(ZO_ActionBar_GetButton(ULTIMATE, HOTBAR_CATEGORY_COMPANION), true, true)
end

-- A controller and a keyboard can take turns in gamepad mode: the names follow the last one used.
local function RefreshKeyNames()
    if not (HUD.sv.bar and HUD.IsPad()) then return end
    PairName(ZO_ActionBar_GetButton(ULTIMATE))
    local companion = ZO_ActionBar_GetButton(ULTIMATE, HOTBAR_CATEGORY_COMPANION)
    if companion then PairName(companion, true) end
end

-- now: also in a fight, after the game went to the other mode and put its own bar back.
local function StyleBar(now)
    local sv = HUD.sv
    if not (sv and sv.bar and ZO_ActionBar1) or IsUnitInCombat("player") and not now then return end
    EachButton(DressButton)
    ZO_ActionBar1:SetScale(sv.barScale)

    local last
    for slot = FRONT_FIRST, FRONT_LAST do
        local button = ZO_ActionBar_GetButton(slot)
        if button then
            if last then button:ApplyAnchor(last.slot, SLOT_GAP) end
            Frame(button)
            last = button
        end
    end
    local ultimate = ZO_ActionBar_GetButton(ULTIMATE)
    local quickslot = ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    PlaceSlots()
    PlaceSwapBadge()
    Frame(ultimate)
    Frame(ZO_ActionBar_GetButton(ULTIMATE, HOTBAR_CATEGORY_COMPANION))
    Frame(quickslot)
    if ultimate and quickslot then
        local shade = ZO_ActionBar1:GetNamedChild("KeybindBG")
        if shade then shade:SetAlpha(0) end
        HUD.AddRail("Rail", ZO_ActionBar1, quickslot.slot, ultimate.slot, 1, true)
        if sv.dragons then HUD.AddDragons(quickslot.slot, ultimate.slot) end
        if sv.xp then HUD.AddExperienceBar(quickslot.slot, ultimate.slot, sv.barScale) end
        HUD.LiftBar(ultimate.slot, sv.barScale, sv.xp, true, now)
    end

    if sv.own then
        for slot = FRONT_FIRST, ULTIMATE do HUD.AddFrontTimers(slot, ZO_ActionBar_GetButton(slot)) end
        local first, final = HUD.BackRow(SLOT_GAP)
        HUD.StackRows(first.slot, ZO_ActionBar_GetButton(FRONT_FIRST).slot)
        for slot = FRONT_FIRST, FRONT_LAST do
            local entry = HUD.BackSlot(slot)
            HUD.AddRing(entry.slot)
            if slot ~= FRONT_FIRST + 2 then AddTexture(entry.slot, "Arrow", "bar_arrow.dds", ARROW, CENTER, BOTTOM, 9) end
        end
        local time = HUD.BackSlot(FRONT_FIRST + 2).time -- clear of the badge
        time:ClearAnchors()
        time:SetAnchor(BOTTOM, HUD.BackSlot(FRONT_FIRST + 2).slot, BOTTOM, 0, -4)
        HUD.AddRail("OwnBackRail", first.slot:GetParent(), first.slot, final.slot, 0.6)
        if ultimate then HUD.AddUltimatePoints(ultimate.slot) end
        if quickslot then HUD.AddPotionTimer(quickslot.slot) end
        return
    end

    WriteLuiSettings() -- in case Lui Extended was not ready when this addon loaded
    local bar = LuiBar()
    if not bar then return end
    local style, back = bar.KEYBOARD_CONSTANTS, bar.Backbar
    if style and back and back.BackbarSetupTemplate and back.GetButtons then
        if style.abilitySlotOffsetX ~= SLOT_GAP then
            style.abilitySlotOffsetX = SLOT_GAP
            style.backbarOffsetMultiplier = ROW_FACTOR
            back.BackbarSetupTemplate()
        end
        for slot = FRONT_FIRST, FRONT_LAST do
            local button = back.GetButtons()[slot + BACK_OFFSET]
            if button then
                Frame(button)
                AddTexture(button.slot, "Arrow", "bar_arrow.dds", ARROW, CENTER, BOTTOM, 9)
            end
        end
        local first, final = back.GetButtons()[FRONT_FIRST + BACK_OFFSET], back.GetButtons()[FRONT_LAST + BACK_OFFSET]
        if first and final then
            HUD.StackRows(first.slot, ZO_ActionBar_GetButton(FRONT_FIRST).slot)
            -- In Lui Extended's own holder, so the frame comes and goes with the second row.
            HUD.AddRail("BackRail", first.slot:GetParent(), first.slot, final.slot, 0.6)
        end
    end
    if settingsChanged then
        settingsChanged = false
        for _, name in ipairs({ "ApplyFont", "ResetBarLabel", "ResetUltimateLabel" }) do
            if bar[name] then bar[name]() end
        end
    end
    local value = bar.uiUltimate and bar.uiUltimate.LabelVal -- "117/275", on the lower edge of the ultimate
    if value and ultimate then
        value:SetFont("$(BOLD_FONT)|14|soft-shadow-thick")
        value:ClearAnchors()
        value:SetAnchor(BOTTOM, ultimate.slot, BOTTOM, 0, -1)
    end
end

-- A change in the game or in Lui Extended must not break the rest of the addon.
local function SafeStyleBar(now)
    local ok, message = pcall(StyleBar, now == true)
    HUD.sv.barError = not ok and tostring(message) or nil
end

function HUD.OnBarCommand(value)
    local sv, size = HUD.sv, tonumber(value)
    if size then
        local was = sv.bar
        sv.bar, sv.barScale = true, zo_clamp(size, 0.8, 2)
        if not was then return BlackmoonHerald.Reload() end -- its countdowns start with the interface
        SafeStyleBar()
        BlackmoonHerald.Print(string.format("Blackmoon Herald: skill bar size %.2f", sv.barScale))
        return
    end
    sv.bar = not sv.bar
    if not sv.bar then RestoreLuiSettings() end
    BlackmoonHerald.Reload()
end

function HUD.InitSkillBar()
    if HUD.sv.bar and HUD.sv.own then
        HUD.InitTimers()
    elseif HUD.sv.bar then
        local ok, message = pcall(WriteLuiSettings)
        if not ok then HUD.sv.barError = tostring(message) end
    end
    if HUD.sv.bar and HUD.sv.xp then
        HUD.HideGameExperienceBar()
        EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldExperience", 500, HUD.UpdateExperience)
    end
    local function Soon() zo_callLater(function() SafeStyleBar() end, 400) end
    -- The game puts the quickslot next to its weapon swap button again when a companion comes
    -- or goes. Put it back at once, also in a fight.
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldSlots", EVENT_ACTIVE_COMPANION_STATE_CHANGED, function()
        zo_callLater(function()
            if HUD.sv.bar and badge then pcall(PlaceSlots) end
        end, 50)
    end)
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldBar", EVENT_PLAYER_ACTIVATED, function()
        if HUD.sv.bar then
            local ok, message = pcall(HUD.ArrangeLuiFrames)
            if not ok then HUD.sv.barError = tostring(message) end
        end
        Soon()
    end)
    for _, event in ipairs({ EVENT_SCREEN_RESIZED, EVENT_ACTIVE_COMPANION_STATE_CHANGED }) do
        EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldBar", event, Soon)
    end
    HUD.OnSwitch("bar", function(pad)
        for button, label in pairs(keyNames) do
            label:SetHidden(not pad)
            if not pad and button.buttonText then button.buttonText:SetHidden(false) end
        end
        SafeStyleBar(true)
    end)
    EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldKeyNames", 500, HUD.Guarded("barError", "BlackmoonHeraldKeyNames", RefreshKeyNames))
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldBar", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if not inCombat then Soon() end
    end)
end
