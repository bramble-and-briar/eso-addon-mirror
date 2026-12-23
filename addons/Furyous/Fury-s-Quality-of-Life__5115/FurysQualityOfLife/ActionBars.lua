-- Fury's Quality of Life - both bars
-- Idea from Fancy Action Bar+ by Incanus, dack_janiels, nogetrandom and andy.s (credited in the
-- settings, README and ESOUI page). Our own code.
--
-- A movable two-row action bar: the front bar on top, the back bar under it, and an arrow
-- pointing at the bar you are on. The quickslot sits on the left. On the right are both
-- ultimates, the front one on top and the back one under it. 1.0.35: your ultimate points show
-- once, beside the two ultimates, and each ultimate can show its own cost; a ready ultimate
-- gets a thicker frame (not only a green one). 1.0.38: each ultimate icon is shaded from the
-- top and brightens from the bottom up as your points near its cost, like the game's own bar;
-- 1.0.39: the quickslot does the same while its cooldown runs, and its count matches the cost.
-- Every slot shows how long its effect has left.
-- 2026.12.14.19: werewolf form and other special bars show in the top row while they are up.
-- 2026.12.14.07: toggles that are on play the game's gold swirl, a ready ultimate its green loop.
-- 2026.12.14.06: skill styles (the icon of the style you equipped, like the game's Skills window),
-- toggles that are on get a gold frame with a glow and the game's own gold swirl (.07), and a
-- Timer look choice (Current stays the default).
-- It only shows: your keys still fire the game's own buttons, so a back-bar skill or the
-- back-bar ultimate needs a bar swap first (the game decides that, not addons). With "Hide the
-- game's action bar" on, ours is the only one you see.

local QOL = FurysQualityOfLife

local UPDATE_NAME = QOL.name .. "ActionBars"
local PREFIX = "FurysQualityOfLife_Bar"
local FIRST = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1   -- the first skill slot (3)
local ULT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1         -- the ultimate slot (8)
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local SIZE = 50
local GAP = 6
local ARROW_W = 34
local NUMBER_SIZE = 18                             -- quickslot count
local COST_SIZE = 16                               -- the cost on each ultimate (1.0.35)
local FILL_EDGE_H = 2                              -- 1.0.38: the bright line at the top of the fill
local FLASH_MS = 1000                              -- 1.0.39: the flash when a slot fills up
local FLASH_ALPHA = 0.6
local QUICK_MIN_COOLDOWN_MS = 2000                 -- shorter quickslot cooldowns get no fill or flash
local PTS_W = 50                                   -- the points column right of the ultimates
local PTS_SIZE = 22                                -- your ultimate points
local PTS_CAPTION_SIZE = 14
local FRAME = 2                                    -- frame width; a ready ultimate gets READY_FRAME
local READY_FRAME = 4
local ARROW = "EsoUI/Art/Buttons/large_rightArrow_up.dds"
-- 2026.12.14.07: two of the game's own looping animations (64 frames in one row, added light):
-- the gold swirl its bar plays when a skill procs, on toggles that are on, and the green loop its
-- bar plays around a ready ultimate. Different color and motion, so the two never look alike.
local SWIRL_ART = "EsoUI/Art/ActionBar/abilityHighlightAnimation.dds"
local SWIRL_FPS = 30
local SWIRL_ALPHA = 0.6              -- full strength washes the icon out
local ULT_LOOP_ART = "EsoUI/Art/ActionBar/abilityHighlight_mage_med.dds"
local ULT_LOOP_FPS = 32
local TOGGLE_FRAME = 4
local TOGGLE_GOLD = ZO_ColorDef:New(1, 0.83, 0.42, 1)   -- gold, never the green of a ready ultimate
local GLOW = 4                                     -- how far the toggle glow reaches past the slot
-- 2026.12.14.06: Timer look. "current" is the look the bar always had.
local TIMER_LOOKS = {
    current = { size = 22 },
    bright  = { size = 22, color = ZO_ColorDef:New(1, 0.95, 0, 1), pill = true },
    big     = { size = 28 },
    corner  = { size = 16, corner = true },
}

local win, body, arrow, hud
local points             -- 1.0.35: your ultimate points, shown once (points.value, points.caption)
local rows = {}          -- rows[1..2][1..5] skill slots, rows[r].ult the ultimate of that bar
local quick              -- the quickslot

local function Paint(control, color)
    control:SetColor(color:UnpackRGBA())
end

local function Seconds(ms)
    if ms >= 10000 then return string.format("%d", zo_floor(ms / 1000)) end
    return string.format("%.1f", ms / 1000)
end

------------------------------------------------------------------------------
-- Hover tips: our own slots show the tip of the skill under the mouse, the same tip the
-- game's own buttons show.
------------------------------------------------------------------------------
local shownTip
local OnMoveStop

local function HideTip()
    if shownTip then ClearTooltip(shownTip) end
    shownTip = nil
end

local function ShowTip(slot)
    HideTip()
    if IsInGamepadPreferredMode() then return end
    if slot.isQuick then
        local index = GetCurrentQuickslot()
        local wheel = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
        if not index or GetSlotType(index, wheel) == ACTION_TYPE_NOTHING then return end
        InitializeTooltip(ItemTooltip, slot.control, BOTTOM, 0, -5, TOP)
        ItemTooltip:SetAction(index, wheel)
        shownTip = ItemTooltip
        return
    end
    if not IsSlotUsed(slot.index, slot.bar) then return end
    -- the game's own way (it knows scribed skills too); if it has nothing, the plain skill tip
    local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(slot.bar)
    local slotData = hotbar and hotbar:GetSlotData(slot.index)
    local tooltip = slotData and slotData:GetKeyboardTooltipControl()
    if tooltip then
        InitializeTooltip(tooltip, slot.control, BOTTOM, 0, -5, TOP)
        slotData:SetKeyboardTooltip(tooltip)
        shownTip = tooltip
        return
    end
    local abilityId = GetSlotBoundId(slot.index, slot.bar)
    if not abilityId or abilityId == 0 then return end
    InitializeTooltip(AbilityTooltip, slot.control, BOTTOM, 0, -5, TOP)
    AbilityTooltip:SetAbilityId(abilityId)
    shownTip = AbilityTooltip
end

------------------------------------------------------------------------------
-- Building the bar
------------------------------------------------------------------------------
local function MakeSlot(name, x, y)
    local T = QOL.Theme
    local slot = {}
    slot.control = WINDOW_MANAGER:CreateControl(name, body, CT_CONTROL)
    slot.control:SetDimensions(SIZE, SIZE)
    slot.control:SetAnchor(TOPLEFT, body, TOPLEFT, x, y)
    slot.frame = T.Rect(name .. "Frame", slot.control, T.EDGE, DL_BACKGROUND, 1)
    slot.frame:SetAnchorFill(slot.control)
    local back = T.Rect(name .. "Back", slot.control, T.VOID, DL_BACKGROUND, 2)
    back:SetAnchor(TOPLEFT, slot.control, TOPLEFT, FRAME, FRAME)
    back:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -FRAME, -FRAME)
    slot.back = back
    slot.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", slot.control, CT_TEXTURE)
    slot.icon:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 3, 3)
    slot.icon:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, -3)
    slot.icon:SetDrawLevel(3)
    slot.timer = WINDOW_MANAGER:CreateControl(name .. "Timer", slot.control, CT_LABEL)
    slot.timer:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|22|thick-outline"))
    slot.timer:SetAnchor(CENTER, slot.control, CENTER, 0, 0)
    slot.timer:SetDrawLevel(5)
    Paint(slot.timer, T.TEXT)
    -- 2026.12.14.06: the dark pill behind the timer for the Bright look; a child of the timer, so
    -- it hides with it
    slot.pill = WINDOW_MANAGER:CreateControl(name .. "TimerPill", slot.timer, CT_TEXTURE)
    slot.pill:SetDrawLevel(4)
    slot.pill:SetColor(0.03, 0.02, 0.05, 0.72)
    slot.pill:SetAnchor(TOPLEFT, slot.timer, TOPLEFT, -5, 0)
    slot.pill:SetAnchor(BOTTOMRIGHT, slot.timer, BOTTOMRIGHT, 5, 0)
    slot.pill:SetHidden(true)
    -- bottom right number: points on an ultimate, the count on the quickslot
    slot.number = WINDOW_MANAGER:CreateControl(name .. "Number", slot.control, CT_LABEL)
    slot.number:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. NUMBER_SIZE .. "|thick-outline"))
    slot.number:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -3, 0)
    slot.number:SetDrawLevel(5)
    slot.control:SetHandler("OnMouseEnter", function() ShowTip(slot) end)
    slot.control:SetHandler("OnMouseExit", HideTip)
    -- the slots take the mouse for their tips, so while you move your windows a drag
    -- that starts on a slot moves the whole bar
    slot.control:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and QOL.SV().barMove then
            HideTip()
            win:StartMoving()
        end
    end)
    slot.control:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and QOL.SV().barMove then
            win:StopMovingOrResizing()
            OnMoveStop()
        end
    end)
    return slot
end

-- A key label under a slot, kept up to date by the game when you rebind.
local function KeyLabel(name, slot, action)
    local label = WINDOW_MANAGER:CreateControl(name .. "Key", slot.control, CT_LABEL)
    label:SetFont(QOL.Theme.Font(LibFury.FONT_16_THICK))
    label:SetAnchor(TOP, slot.control, BOTTOM, 0, 2)
    Paint(label, QOL.Theme.SUB)
    ZO_Keybindings_RegisterLabelForBindingUpdate(label, action, false, "GAMEPAD_" .. action)
    return label
end

OnMoveStop = function()
    local sv = QOL.SV()
    local x, y = win:GetCenter()
    local cx = GuiRoot:GetCenter()
    sv.barX, sv.barY = zo_round(x - cx - PTS_W / 2), zo_round(y - GuiRoot:GetBottom())
end

-- 1.0.35: the bar grew PTS_W on the right for the points. Its saved place is still the center
-- of the old width, so your bar's left edge stays where you put it.
local function SavedCenterX(sv)
    return sv.barX + PTS_W / 2
end

local function Make()
    local skillsX = SIZE + GAP + ARROW_W
    local ultX = skillsX + 5 * (SIZE + GAP) + GAP
    win = WINDOW_MANAGER:CreateTopLevelWindow(PREFIX)
    win:SetDimensions(ultX + SIZE + PTS_W, 2 * SIZE + GAP + 22)
    win:SetClampedToScreen(true)
    win:SetHandler("OnMoveStop", OnMoveStop)
    body = WINDOW_MANAGER:CreateControl(PREFIX .. "Body", win, CT_CONTROL)
    body:SetAnchorFill(win)

    quick = MakeSlot(PREFIX .. "Quick", 0, zo_floor((SIZE + GAP) / 2))
    quick.isQuick = true
    quick.key = KeyLabel(PREFIX .. "Quick", quick, "ACTION_BUTTON_9")

    arrow = WINDOW_MANAGER:CreateControl(PREFIX .. "Arrow", body, CT_TEXTURE)
    arrow:SetDimensions(ARROW_W, ARROW_W)
    arrow:SetTexture(ARROW)
    Paint(arrow, QOL.Theme.GOOD)

    for r = 1, 2 do
        local y = (r - 1) * (SIZE + GAP)
        rows[r] = { y = y }
        for i = 1, 5 do
            local slot = MakeSlot(PREFIX .. r .. "_" .. i, skillsX + (i - 1) * (SIZE + GAP), y)
            if r == 2 then slot.key = KeyLabel(PREFIX .. r .. "_" .. i, slot, "ACTION_BUTTON_" .. (FIRST + i - 1)) end
            slot.index, slot.bar = FIRST + i - 1, BARS[r]
            rows[r][i] = slot
        end
        rows[r].ult = MakeSlot(PREFIX .. r .. "_Ult", ultX, y)
        rows[r].ult.index, rows[r].ult.bar = ULT, BARS[r]
    end
    -- 1.0.38: no dark strip under the cost any more; the number's thick outline keeps it
    -- readable over bright art. Instead each ultimate gets a fill shade, the way the game's own
    -- keyboard bar shows it: a dark shade over the top of the icon, as tall as the share of
    -- points you still need, with a bright line at its lower edge. Ready: no shade.
    -- 1.0.39: the quickslot gets the same fill (it brightens as its cooldown ends) and its count
    -- the same size and corner as the ultimate cost.
    local T = QOL.Theme
    local function MakeFill(slot, name)
        -- made like the icon (same draw layer), one level above it and under the number
        slot.shade = WINDOW_MANAGER:CreateControl(name .. "Shade", slot.control, CT_TEXTURE)
        slot.shade:SetDrawLevel(4)
        local pr, pg, pb = T.VOID:UnpackRGBA()
        slot.shade:SetColor(pr, pg, pb, 0.7)
        slot.shade:SetAnchor(TOPLEFT, slot.icon, TOPLEFT, 0, 0)
        slot.shade:SetAnchor(TOPRIGHT, slot.icon, TOPRIGHT, 0, 0)
        slot.shade:SetHidden(true)
        slot.fillEdge = WINDOW_MANAGER:CreateControl(name .. "FillEdge", slot.control, CT_TEXTURE)
        slot.fillEdge:SetDrawLevel(4)
        slot.fillEdge:SetColor(1, 0.93, 0.8, 0.9)
        slot.fillEdge:SetHeight(FILL_EDGE_H)
        slot.fillEdge:SetHidden(true)
        -- 1.0.39: a white flash over the icon for a second when it fills up (ready)
        slot.flash = WINDOW_MANAGER:CreateControl(name .. "Flash", slot.control, CT_TEXTURE)
        slot.flash:SetDrawLevel(4)
        slot.flash:SetAnchorFill(slot.icon)
        slot.flash:SetColor(1, 1, 1, FLASH_ALPHA)
        slot.flash:SetHidden(true)
        slot.inset = 3   -- the icon's inset in MakeSlot; SetFrameWidth changes it on ultimates
        slot.number:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. COST_SIZE .. "|thick-outline"))
        slot.number:ClearAnchors()
        slot.number:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, -FRAME - 2, 0)
    end
    for r = 1, 2 do
        MakeFill(rows[r].ult, PREFIX .. r .. "_Ult")
        rows[r].ult.loopName = PREFIX .. r .. "_UltReadyLoop"
    end
    -- 2026.12.14.06: a toggle that is on: gold glow around the slot (behind its frame) and the
    -- game's own gold swirl over the icon (2026.12.14.07; made when first needed). Only the five
    -- skills of each bar.
    for r = 1, 2 do
        for i = 1, 5 do
            local slot, name = rows[r][i], PREFIX .. r .. "_" .. i
            slot.glow = T.Rect(name .. "Glow", slot.control, TOGGLE_GOLD, DL_BACKGROUND, 0)
            slot.glow:SetAlpha(0.4)
            slot.glow:SetAnchor(TOPLEFT, slot.control, TOPLEFT, -GLOW, -GLOW)
            slot.glow:SetAnchor(BOTTOMRIGHT, slot.control, BOTTOMRIGHT, GLOW, GLOW)
            slot.glow:SetHidden(true)
            slot.loopName = name .. "Toggled"
        end
    end
    MakeFill(quick, PREFIX .. "Quick")
    -- your points once, centered between the two ultimates, with "points" under it
    points = {}
    points.value = WINDOW_MANAGER:CreateControl(PREFIX .. "Points", body, CT_LABEL)
    points.value:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. PTS_SIZE .. "|thick-outline"))
    points.value:SetAnchor(BOTTOM, body, TOPLEFT, ultX + SIZE + PTS_W / 2, SIZE + GAP / 2)
    Paint(points.value, T.TEXT)
    points.caption = WINDOW_MANAGER:CreateControl(PREFIX .. "PointsCaption", body, CT_LABEL)
    points.caption:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. PTS_CAPTION_SIZE .. "|soft-shadow-thick"))
    points.caption:SetAnchor(TOP, points.value, BOTTOM, 0, 0)
    points.caption:SetText("points")
    Paint(points.caption, T.SUB)
    rows[2].ult.key = KeyLabel(PREFIX .. "2_Ult", rows[2].ult, "ACTION_BUTTON_" .. ULT)

    -- 1.0.19: while it is unlocked, the shared "Unlocked: drag to move" frame (LibFury, T.Hud)
    local moveBox = WINDOW_MANAGER:CreateControl(PREFIX .. "MoveBox", body, CT_CONTROL)
    moveBox:SetAnchor(TOPLEFT, body, TOPLEFT, -4, -4)
    moveBox:SetAnchor(BOTTOMRIGHT, body, BOTTOMRIGHT, 4, 4)
    hud = QOL.Theme.Hud(PREFIX, moveBox)
    QOL.Theme.Tip(win, GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_BOTH))
    -- Only on the game screen (with or without the mouse cursor), never in menus.
    local fragment = ZO_HUDFadeSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    body:SetHidden(true)
end

------------------------------------------------------------------------------
-- Keeping it up to date
------------------------------------------------------------------------------
-- 1.0.10: the bars are read ten times a second, but most of the time nothing on them changes.
-- Each slot remembers what it last showed (slot.seen), and only what is different is sent to
-- the game: an icon is set once, not ten times a second.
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
-- magicka/stamina, no target, out of range and the like. On the bar you are not on only the
-- cost counts (the rest would say "no" for every skill there). An ultimate short only on
-- points stays bright, like the game's own; its frame shows when it is ready.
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
    -- Brightness is set with the icon's color only: SetColor also sets the alpha, so dimming
    -- with SetAlpha was undone by it. The bar you are not on is always dimmed and greyed;
    -- unusable is darkened the way the game's own bar shows it; both together darker still.
    -- Timers and points stay bright: they are separate labels.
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

-- 1.0.35: a ready ultimate gets a thicker frame, so ready shows by shape and not only by color.
-- The icon, its dark back and the fill shade move in with the frame.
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

-- 2026.12.14.06: skill styles. The game's bar draws the plain icon (GetSlotTexture); the style you
-- equipped is a collectible, and its icon is the styled skill icon, the same one the game's Skills
-- window shows. Looked up once per skill and kept until a collectible changes.
local styleIcons = {}   -- abilityId -> icon, or false for no style

function QOL.ClearSkillStyles()
    ZO_ClearTable(styleIcons)
end

local function StyleIcon(abilityId)
    local icon = styleIcons[abilityId]
    if icon == nil then
        icon = false
        local data = SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(abilityId)
        if data and data.GetProgressionId then
            local collectibleId = GetActiveProgressionSkillAbilityFxOverrideCollectibleId(data:GetProgressionId())
            if collectibleId and collectibleId ~= 0 then
                local styled = GetCollectibleIcon(collectibleId)
                if styled and styled ~= "" then icon = styled end
            end
        end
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

-- 2026.12.14.07: one of the game's looping animations over a slot's icon. Made the first time it
-- shows (nothing is made while the switches are off); the timeline runs only while it shows.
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

-- 2026.12.14.06: a toggle that is on (the game's own check): thick gold frame, glow, toggled art.
local function ShowToggle(slot, on)
    local seen = Seen(slot)
    if seen.toggleOn == on then return end
    seen.toggleOn = on
    Paint(slot.frame, on and TOGGLE_GOLD or QOL.Theme.EDGE)
    SetFrameWidth(slot, on and TOGGLE_FRAME or FRAME)
    slot.glow:SetHidden(not on)
    ShowLoop(slot, SWIRL_ART, SWIRL_FPS, SWIRL_ALPHA, on)   -- 2026.12.14.07: was the still art
end

local function RefreshSkills(r, bar, active)
    local marks = QOL.SV().barToggles
    for i = 1, 5 do
        local slot = rows[r][i]
        local index = FIRST + i - 1
        local used = IsSlotUsed(index, bar)
        ShowIcon(slot, used and SlotTexture(index, bar) or nil, active, used and Unusable(index, bar, active, false))
        ShowToggle(slot, marks and used and IsSlotToggled(index, bar) == true or false)
        local timeLeft = 0   -- 2026.12.17.07: plain if (Baertram checker reads "x and F() or 0" as a fallback)
        if used then timeLeft = GetActionSlotEffectTimeRemaining(index, bar) end
        ShowTimer(slot, timeLeft)
        -- the crux count on skills that use crux (Crux.lua), else nothing
        local abilityId = 0
        if used and GetSlotType(index, bar) == ACTION_TYPE_ABILITY then abilityId = GetSlotBoundId(index, bar) end
        QOL.ShowCrux(slot.number, abilityId)
    end
end

-- 1.0.38: the fill shade. `missing` is the share still to go (0 to 1): points still needed on
-- an ultimate, cooldown left on the quickslot (1.0.39). Its height is that share of the icon in
-- whole pixels (the game's own bar does the same: zo_floor(height * (1 - points / cost))).
local function ShowFill(slot, seen, missing)
    local iconH = SIZE - 2 * slot.inset
    local height = 0
    if missing > 0 then height = zo_floor(iconH * zo_min(missing, 1)) end
    -- 1.0.39: it was filling and now it is full: flash for a second (not when the bar is built)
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
    local cost, timeLeft = 0, 0   -- 2026.12.17.07: plain if (checker)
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
    -- 2026.12.14.07: the game's own ready-ultimate loop, with "Animate a ready ultimate" on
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

-- Your ultimate points, once for both bars (it is the same number on both).
local function RefreshPoints(power, anyUltimate)
    local seen = Seen(points)
    local show = QOL.SV().barUltPoints and anyUltimate
    if show then TextOnce(seen, "power", points.value, tostring(power)) end
    HideOnce(seen, "valueHidden", points.value, not show)
    HideOnce(seen, "captionHidden", points.caption, not show)
end

local function RefreshQuickslot()
    local T = QOL.Theme
    local index = GetCurrentQuickslot()
    local wheel = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local used = index and IsSlotUsed(index, wheel)
    -- 1.0.37: the item count is asked for once per refresh (it was asked twice).
    local count = nil
    if used then count = GetSlotItemCount(index, wheel) end
    local empty = used and (count or 0) == 0
    local icon = nil   -- 2026.12.17.07: plain if (checker)
    if used then icon = GetSlotTexture(index, wheel) end
    ShowIcon(quick, icon, true, empty)
    local seen = Seen(quick)
    if used then
        local remain, duration = GetSlotCooldownInfo(index, wheel)
        ShowTimer(quick, remain)
        -- 1.0.39: shaded from the top while it cools down, brightening from the bottom up
        local long = remain and duration and duration >= QUICK_MIN_COOLDOWN_MS
        ShowFill(quick, seen, long and (remain / duration) or 0)
        TextOnce(seen, "count", quick.number, count or "")
        HideOnce(seen, "numberHidden", quick.number, not count or count == 0)
        PaintOnce(seen, "numberColor", quick.number, T.TEXT)
    else
        ShowTimer(quick, 0)
        ShowFill(quick, seen, 0)
        HideOnce(seen, "numberHidden", quick.number, true)
    end
end

-- The game's own buttons, so a hidden game bar can't show its hover tips through ours.
local function GameButtons()
    local list = {}
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for index = FIRST, ULT do
            local button = ZO_ActionBar_GetButton(index, bar)
            if button then list[#list + 1] = button end
        end
    end
    local quickButton = ZO_ActionBar_GetButton(nil, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if quickButton then list[#list + 1] = quickButton end
    return list
end

-- Every part of the game's bar that answers the mouse (skill buttons, the weapon swap button
-- and the rest), remembered the first time so they can be given back as they were.
local gameMouse = {}

local function SetGameMouse(control, hide)
    -- some of the game's bar parts have empty child slots, so skip those
    if not control then return end
    if gameMouse[control] == nil then gameMouse[control] = control:IsMouseEnabled() end
    if gameMouse[control] then control:SetMouseEnabled(not hide) end
    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child then SetGameMouse(child, hide) end
    end
end

-- 1.0.10: `quick` is the ten-times-a-second call. It only keeps the game's bar invisible (the
-- game fades it back in by itself). Walking every part of the game's bar to switch its mouse off
-- is done when the setting is applied and then once a second, not ten times a second.
local MOUSE_EVERY_MS = 1000
local mouseAt = 0

local function HideGameBar(hide, quick)
    -- the game fades its own bar in and out, so this is set again on every refresh
    ZO_ActionBar1:SetAlpha(hide and 0 or 1)
    if quick then
        local now = GetFrameTimeMilliseconds()
        if now - mouseAt < MOUSE_EVERY_MS and now >= mouseAt then return end
    end
    mouseAt = GetFrameTimeMilliseconds()
    -- 1.0.37: the once-a-second check only switches off the parts found the first time
    -- (about 250 of them), without walking the whole game bar again to find them.
    if quick and hide and next(gameMouse) then
        for control, wasOn in pairs(gameMouse) do
            if wasOn then control:SetMouseEnabled(false) end
        end
        return
    end
    -- invisible parts still answer the mouse (and show their tips through ours)
    SetGameMouse(ZO_ActionBar1, hide)
    for _, button in ipairs(GameButtons()) do
        if button.button then SetGameMouse(button.button, hide) end
    end
end

local arrowRow = false          -- the row the arrow points at (false: not placed yet)
local specialShown = false      -- 2026.12.14.19: a special bar (werewolf...) is in the top row

local function Refresh()
    if not body or body:IsHidden() then return end
    local sv = QOL.SV()
    local power = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local current = GetActiveHotbarCategory()
    local activeRow = nil
    local anyUltimate = false
    -- 2026.12.14.19: a special bar the game swaps in (werewolf form, Volendrung and other
    -- temporary weapon bars, the wisp in Lucent Citadel) shows in the top row while it is up, and the back row hides; when
    -- it ends, both rows come back. Before, both rows stayed on your normal skills, dimmed.
    -- Any bar that is not your front or back bar counts (Lucent Citadel's wisp form too), as long
    -- as it holds a skill, so an empty bar the game switches to never blanks the top row.
    local special = current ~= HOTBAR_CATEGORY_PRIMARY and current ~= HOTBAR_CATEGORY_BACKUP
    if special then
        special = false
        for index = FIRST, ULT do
            if IsSlotUsed(index, current) then
                special = true
                break
            end
        end
    end
    if special ~= specialShown then
        specialShown = special
        for i = 1, 5 do rows[2][i].control:SetHidden(special) end
        rows[2].ult.control:SetHidden(special)
    end
    for r, bar in ipairs(BARS) do
        if special then
            if r == 1 then bar = current end
        end
        if not (special and r == 2) then
            local active = bar == current
            if active then activeRow = r end
            -- hover tips follow the bar a row shows
            for i = 1, 5 do rows[r][i].bar = bar end
            rows[r].ult.bar = bar
            RefreshSkills(r, bar, active)
            if RefreshUltimate(r, bar, active, power) then anyUltimate = true end
        end
    end
    RefreshPoints(power, anyUltimate)
    -- the arrow points at the bar you are on (a special bar is in the top row);
    -- 1.0.10: moved only when you change bars
    if activeRow ~= arrowRow then
        arrowRow = activeRow
        if activeRow then
            arrow:ClearAnchors()
            arrow:SetAnchor(LEFT, body, TOPLEFT, SIZE + GAP - 2, rows[activeRow].y + SIZE / 2)
            arrow:SetHidden(false)
        else
            arrow:SetHidden(true)
        end
    end
    RefreshQuickslot()
    if sv.barHideGame then HideGameBar(true, true) end
end

local gameBarHidden = false

local stylesWatched = false

function QOL.RefreshActionBars()
    local sv = QOL.SV()
    -- 2026.12.14.06: picking another skill style (or any collectible change) looks styles up again.
    -- 2026.12.22.02: only once Skill bars is on (it was listening with the feature off).
    if sv.barWidget and not stylesWatched then
        stylesWatched = true
        ZO_COLLECTIBLE_DATA_MANAGER:RegisterCallback("OnCollectibleUpdated", QOL.ClearSkillStyles)
        ZO_COLLECTIBLE_DATA_MANAGER:RegisterCallback("OnCollectionUpdated", QOL.ClearSkillStyles)
    end
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    -- give the game's bar back once we no longer hide it
    if gameBarHidden and not (sv.barWidget and sv.barHideGame) then
        HideGameBar(false)
        gameBarHidden = false
    end
    if not sv.barWidget then
        if body then
            body:SetHidden(true)
            win:SetMouseEnabled(false)
            -- 2026.12.14.07: stop the animations; they start again when the bar comes back
            local function Stop(slot)
                if slot.loop then
                    slot.loop.timeline:Stop()
                    slot.loop:SetHidden(true)
                end
                if slot.seen then slot.seen.toggleOn, slot.seen.ultLoop = nil, nil end
            end
            for r = 1, 2 do
                for i = 1, 5 do Stop(rows[r][i]) end
                Stop(rows[r].ult)
            end
        end
        return
    end
    if not win then Make() end
    win:ClearAnchors()
    win:SetAnchor(CENTER, GuiRoot, BOTTOM, SavedCenterX(sv), sv.barY)
    win:SetScale((sv.barScale or 100) / 100)
    win:SetMovable(sv.barMove)
    win:SetMouseEnabled(sv.barMove)
    hud.Set(false, sv.barMove)
    -- hover tips on our slots, always (while moving, a drag on a slot moves the bar)
    quick.control:SetMouseEnabled(true)
    for r = 1, 2 do
        for i = 1, 5 do rows[r][i].control:SetMouseEnabled(true) end
        rows[r].ult.control:SetMouseEnabled(true)
    end
    body:SetHidden(false)
    quick.control:SetHidden(not sv.barQuickslot)
    -- 2026.12.14.06: Timer look, and skill styles looked up again (the switch may have changed)
    QOL.ClearSkillStyles()
    local look = TIMER_LOOKS[sv.barTimerLook] or TIMER_LOOKS.current
    local function Look(slot)
        slot.timer:SetFont(QOL.Theme.Font("$(ANTIQUE_FONT)|" .. look.size .. "|thick-outline"))
        slot.timer:ClearAnchors()
        if look.corner then
            slot.timer:SetAnchor(TOPLEFT, slot.control, TOPLEFT, 5, 2)
        else
            slot.timer:SetAnchor(CENTER, slot.control, CENTER, 0, 0)
        end
        Paint(slot.timer, look.color or QOL.Theme.TEXT)
        slot.pill:SetHidden(not look.pill)
        if slot.seen then slot.seen.texture = nil end   -- set the icon again (styles on or off)
    end
    Look(quick)
    for r = 1, 2 do
        for i = 1, 5 do Look(rows[r][i]) end
        Look(rows[r].ult)
    end
    -- the game shows and hides key labels itself when you rebind, so ours fade instead
    local keyAlpha = sv.barKeys and 1 or 0
    quick.key:SetAlpha(keyAlpha)
    for i = 1, 5 do rows[2][i].key:SetAlpha(keyAlpha) end
    rows[2].ult.key:SetAlpha(keyAlpha)
    gameBarHidden = sv.barHideGame
    mouseAt = 0   -- walk the game's bar on the next refresh
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 100, Refresh)
    Refresh()
end

function QOL.InitActionBars()
    QOL.RefreshActionBars()
end
