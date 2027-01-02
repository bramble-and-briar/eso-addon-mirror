-- Both bars: what each slot shows (icon, timer, frame, fill, toggle glow), your ultimate points and the quickslot.
-- See ActionBars.lua.

local QOL = FurysQualityOfLife
local I = QOL.barsInner
local FIRST, ULT, SIZE, FILL_EDGE_H, FLASH_ALPHA, FRAME = I.FIRST, I.ULT, I.SIZE, I.FILL_EDGE_H, I.FLASH_ALPHA, I.FRAME
local TOGGLE_GOLD, rows, Paint = I.TOGGLE_GOLD, I.rows, I.Paint

local FLASH_MS = 1000                              -- the flash when a slot fills up
local QUICK_MIN_COOLDOWN_MS = 2000                 -- shorter quickslot cooldowns get no fill or flash
local READY_FRAME = 4
-- Two of the game's own looping animations (64 frames in one row, added light): the gold swirl its bar
-- plays when a skill procs, on toggles that are on, and the green loop its bar plays around a ready
-- ultimate. Different color and motion, so the two never look alike.
local SWIRL_ART = "EsoUI/Art/ActionBar/abilityHighlightAnimation.dds"
local SWIRL_FPS = 30
local SWIRL_ALPHA = 0.6              -- full strength washes the icon out
local ULT_LOOP_ART = "EsoUI/Art/ActionBar/abilityHighlight_mage_med.dds"
local ULT_LOOP_FPS = 32
local TOGGLE_FRAME = 4

local function Seconds(ms)
    if ms >= 10000 then return string.format("%d", zo_floor(ms / 1000)) end
    return QOL.Theme.Fmt("%.1f", ms / 1000)
end

-- Keeping it up to date
-- The bars are read ten times a second, but most of the time nothing on them changes.
local function Seen(slot)
    local seen = slot.seen
    if not seen then
        seen = {}
        slot.seen = seen
    end
    return seen
end

local function HideOnce(seen, key, control, hidden)
    if seen[key] ~= hidden then
        seen[key] = hidden
        control:SetHidden(hidden)
    end
end

local function TextOnce(seen, key, control, text)
    if seen[key] ~= text then
        seen[key] = text
        control:SetText(text)
    end
end

local function PaintOnce(seen, key, control, color)
    if seen[key] ~= color then
        seen[key] = color
        Paint(control, color)
    end
end

local function ShowTimer(slot, ms)
    local seen = Seen(slot)
    if ms and ms > 0 then
        -- whole seconds from 10 s up, tenths below: the text is only made when it would change
        local step = ms >= 10000 and zo_floor(ms / 1000) * 10 or zo_floor(ms / 100 + 0.5)
        if seen.timerStep ~= step then
            seen.timerStep = step
            slot.timer:SetText(Seconds(ms))
        end
        HideOnce(seen, "timerHidden", slot.timer, false)
    else
        seen.timerStep = nil
        HideOnce(seen, "timerHidden", slot.timer, true)
    end
end

-- Can this slot be used right now? The same test the game's own buttons use: not enough
-- magicka/stamina, no target, out of range and the like. On the bar you are not on only the cost
-- counts (the rest would say "no" for every skill there).
local function Unusable(index, bar, active, isUltimate)
    local cost = ActionSlotHasCostFailure(index, bar)
    if not active then return cost and not isUltimate end
    if ActionSlotHasNonCostStateFailure(index, bar) then return true end
    return cost and not isUltimate
end

local function ShowIcon(slot, texture, active, unusable)
    local seen = Seen(slot)
    if texture and texture ~= "" then
        if seen.texture ~= texture then
            seen.texture = texture
            slot.icon:SetTexture(texture)
        end
        HideOnce(seen, "iconHidden", slot.icon, false)
    else
        HideOnce(seen, "iconHidden", slot.icon, true)
    end
    -- Brightness is set with the icon's color only: SetColor also sets the alpha, so dimming with
    -- SetAlpha was undone by it. The bar you are not on is always dimmed and greyed; unusable is
    -- darkened the way the game's own bar shows it; both together darker still.
    local dim = not active
    local shade = 1
    if unusable then shade = 0.5 end
    if dim then shade = shade * 0.45 end
    if seen.shade ~= shade then
        seen.shade = shade
        slot.icon:SetColor(shade, shade, shade, 1)
    end
    if seen.dim ~= dim then
        seen.dim = dim
        slot.icon:SetDesaturation(dim and 0.7 or 0)
    end
end

-- A ready ultimate gets a thicker frame, so ready shows by shape and not only by color. The icon, its
-- dark back and the fill shade move in with the frame.
local function SetFrameWidth(slot, width)
    slot.back:ClearAnchors()
    slot.back:SetAnchor(TOPLEFT, slot.control, TOPLEFT, width, width)
    slot.back:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -width, -width)
    slot.icon:ClearAnchors()
    slot.icon:SetAnchor(TOPLEFT, slot.control, TOPLEFT, width + 1, width + 1)
    slot.icon:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -width - 1, -width - 1)
    slot.inset = width + 1
    slot.seen.shadeH = nil   -- place the shade again for the new icon size
end

-- Skill styles. The game's bar draws the plain icon (GetSlotTexture); the style you equipped is a
-- collectible, and its icon is the styled skill icon, the same one the game's Skills window shows.
-- Looked up once per skill and kept until a collectible changes.
local styleIcons = {}   -- abilityId -> icon, or false for no style

function QOL.ClearSkillStyles()
    ZO_ClearTable(styleIcons)
end

-- The icon of the skill style in use for a skill, or false when it has none.
local function ReadStyleIcon(abilityId)
    local data = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
    if not (data and data.GetProgressionId) then return false end
    local collectibleId = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(data:GetProgressionId())
    if not collectibleId or collectibleId == 0 then return false end
    local styled = GetCollectibleIcon(collectibleId)
    if styled and styled ~= "" then return styled end
    return false
end

local function StyleIcon(abilityId)
    local icon = styleIcons[abilityId]
    if icon == nil then
        icon = ReadStyleIcon(abilityId)
        styleIcons[abilityId] = icon
    end
    return icon
end

local function SlotTexture(index, bar)
    if QOL.SV().barStyles and GetSlotType(index, bar) == ACTION_TYPE_ABILITY then
        local icon = StyleIcon(GetSlotBoundId(index, bar))
        if icon then return icon end
    end
    return GetSlotTexture(index, bar)
end

-- One of the game's looping animations over a slot's icon. Made the first time it shows (nothing is
-- made while the switches are off); the timeline runs only while it shows.
local function ShowLoop(slot, art, fps, alpha, on)
    local loop = slot.loop
    if not loop then
        if not on then return end
        loop = WINDOW_MANAGER:CreateControl(slot.loopName, slot.control, CT_TEXTURE)
        loop:SetTexture(art)
        loop:SetBlendMode(TEX_BLEND_MODE_ADD)
        loop:SetAlpha(alpha)
        loop:SetDrawLevel(4)
        loop:SetAnchorFill(slot.icon)
        local anim = CreateSimpleAnimation(ANIMATION_TEXTURE, loop)
        anim:SetImageData(64, 1)
        anim:SetFramerate(fps)
        anim:GetTimeline():SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
        loop.timeline = anim:GetTimeline()
        slot.loop = loop
    end
    loop:SetHidden(not on)
    if on then loop.timeline:PlayFromStart() else loop.timeline:Stop() end
end

-- A toggle that is on (the game's own check): thick gold frame, glow, toggled art.
local function ShowToggle(slot, on)
    local seen = Seen(slot)
    if seen.toggleOn == on then return end
    seen.toggleOn = on
    Paint(slot.frame, on and TOGGLE_GOLD or QOL.Theme.EDGE)
    SetFrameWidth(slot, on and TOGGLE_FRAME or FRAME)
    slot.glow:SetHidden(not on)
    ShowLoop(slot, SWIRL_ART, SWIRL_FPS, SWIRL_ALPHA, on)   -- was the still art
end

local function RefreshSkills(r, bar, active)
    local marks = QOL.SV().barToggles
    for i = 1, 5 do
        local slot = rows[r][i]
        local index = FIRST + i - 1
        local used = IsSlotUsed(index, bar)
        ShowIcon(slot, used and SlotTexture(index, bar) or nil, active, used and Unusable(index, bar, active, false))
        ShowToggle(slot, marks and used and IsSlotToggled(index, bar) == true or false)
        local timeLeft = 0   -- plain if (Baertram checker reads "x and F() or 0" as a fallback)
        if used then timeLeft = GetActionSlotEffectTimeRemaining(index, bar) end
        ShowTimer(slot, timeLeft)
        -- the crux count on skills that use crux (Crux.lua), else nothing
        local abilityId = 0
        if used and GetSlotType(index, bar) == ACTION_TYPE_ABILITY then
            abilityId = GetSlotBoundId(index, bar)
        end
        QOL.ShowCrux(slot.number, abilityId)
    end
end

-- The fill shade. `missing` is the share still to go (0 to 1): points still needed on an ultimate,
-- cooldown left on the quickslot. Its height is that share of the icon in whole pixels (the game's own
-- bar does the same: zo_floor(height * (1 - points / cost))).
local function ShowFill(slot, seen, missing)
    local iconH = SIZE - 2 * slot.inset
    local height = 0
    if missing > 0 then height = zo_floor(iconH * zo_min(missing, 1)) end
    -- It was filling and now it is full: flash for a second (not when the bar is built)
    local filling = height > 0
    if seen.filling and not filling then
        slot.flashAt = GetFrameTimeMilliseconds()
    end
    seen.filling = filling
    if slot.flashAt then
        local age = GetFrameTimeMilliseconds() - slot.flashAt
        if age >= 0 and age < FLASH_MS then
            -- faded with the color's alpha (SetColor would undo a SetAlpha)
            slot.flash:SetColor(1, 1, 1, FLASH_ALPHA * (1 - age / FLASH_MS))
            slot.flash:SetHidden(false)
        else
            slot.flashAt = nil
            slot.flash:SetHidden(true)
        end
    end
    if seen.shadeH == height then return end
    seen.shadeH = height
    local show = height > 0
    slot.shade:SetHidden(not show)
    slot.fillEdge:SetHidden(not show)
    if show then
        slot.shade:SetHeight(height)
        -- the line sits on the shade's lower edge and always inside the icon
        local edgeY = zo_min(zo_max(height - 1, 0), iconH - FILL_EDGE_H)
        slot.fillEdge:ClearAnchors()
        slot.fillEdge:SetAnchor(TOPLEFT, slot.icon, TOPLEFT, 0, edgeY)
        slot.fillEdge:SetAnchor(TOPRIGHT, slot.icon, TOPRIGHT, 0, edgeY)
    end
end

local function RefreshUltimate(r, bar, active, power)
    local T = QOL.Theme
    local sv = QOL.SV()
    local slot = rows[r].ult
    local used = IsSlotUsed(ULT, bar)
    local cost, timeLeft = 0, 0   -- plain if (checker)
    if used then
        cost = GetSlotAbilityCost(ULT, COMBAT_MECHANIC_FLAGS_ULTIMATE, bar)
        timeLeft = GetActionSlotEffectTimeRemaining(ULT, bar)
    end
    ShowIcon(slot, used and SlotTexture(ULT, bar) or nil, active, used and Unusable(ULT, bar, active, true))
    ShowTimer(slot, timeLeft)
    local ready = used and cost > 0 and power >= cost
    local seen = Seen(slot)
    PaintOnce(seen, "frameColor", slot.frame, ready and T.GOOD or T.EDGE)
    if seen.ready ~= ready then
        seen.ready = ready
        SetFrameWidth(slot, ready and READY_FRAME or FRAME)
    end
    -- The game's own ready-ultimate loop, with "Animate a ready ultimate" on
    local loopOn = ready and sv.barUltLoop or false
    if seen.ultLoop ~= loopOn then
        seen.ultLoop = loopOn
        ShowLoop(slot, ULT_LOOP_ART, ULT_LOOP_FPS, 1, loopOn)
    end
    ShowFill(slot, seen, (used and cost > 0 and power < cost) and (1 - power / cost) or 0)
    -- the cost on this ultimate: only with "Ultimate points" and "Points and cost" both on
    local showCost = used and cost > 0 and sv.barUltPoints and sv.barUltCost
    if showCost then
        TextOnce(seen, "cost", slot.number, tostring(cost))
        if ready then
            PaintOnce(seen, "numberColor", slot.number, T.GOOD)
        elseif power >= cost * 0.9 then
            PaintOnce(seen, "numberColor", slot.number, T.WARN)
        else
            PaintOnce(seen, "numberColor", slot.number, T.BAD)
        end
    end
    HideOnce(seen, "numberHidden", slot.number, not showCost)
    return used
end

-- The game's item count is a slow call: asked again when the slot, its item or its cooldown changes, else twice a
-- second.
local COUNT_EVERY_MS = 500
local counted = { at = 0 }

local function QuickCount(index, wheel, cooling)
    local now, item = GetFrameTimeMilliseconds(), GetSlotBoundId(index, wheel)
    local same = counted.index == index and counted.item == item and counted.cooling == cooling
    if not same or now < counted.at or now - counted.at >= COUNT_EVERY_MS then
        counted.index, counted.item, counted.cooling, counted.at = index, item, cooling, now
        counted.n = GetSlotItemCount(index, wheel)
    end
    return counted.n
end

local function RefreshQuickslot()
    local T = QOL.Theme
    local index = GetCurrentQuickslot()
    local wheel = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local used = index and IsSlotUsed(index, wheel)
    local seen = Seen(I.quick)
    if used then
        local remain, duration, global, globalType = GetSlotCooldownInfo(index, wheel)
        -- the short pause after any skill is not this item's cooldown; only collectibles share theirs
        local shared = globalType == ACTION_TYPE_COLLECTIBLE and GetSlotType(index, wheel) == ACTION_TYPE_COLLECTIBLE
        if global and not shared then remain = 0 end
        local count = QuickCount(index, wheel, (remain or 0) > 0)
        ShowIcon(I.quick, GetSlotTexture(index, wheel), true, (count or 0) == 0)
        ShowTimer(I.quick, remain)
        -- Shaded from the top while it cools down, brightening from the bottom up
        local long = remain and duration and duration >= QUICK_MIN_COOLDOWN_MS
        ShowFill(I.quick, seen, long and (remain / duration) or 0)
        TextOnce(seen, "count", I.quick.number, count or "")
        HideOnce(seen, "numberHidden", I.quick.number, not count or count == 0)
        PaintOnce(seen, "numberColor", I.quick.number, T.TEXT)
    else
        ShowIcon(I.quick, nil, true, used)
        ShowTimer(I.quick, 0)
        ShowFill(I.quick, seen, 0)
        HideOnce(seen, "numberHidden", I.quick.number, true)
    end
end

I.Seen, I.HideOnce, I.TextOnce, I.RefreshSkills, I.RefreshUltimate = Seen, HideOnce, TextOnce, RefreshSkills, RefreshUltimate
I.RefreshQuickslot = RefreshQuickslot
