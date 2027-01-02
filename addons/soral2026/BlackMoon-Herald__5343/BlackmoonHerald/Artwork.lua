-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Painted artwork around the skill bar: the joined bronze frame, a dragon on each end,
-- and an experience bar underneath that replaces the game's own.
-- Pieces are lined up edge to edge or middle to middle, never by an offset, so they keep
-- together at any skill bar size.
local HUD = BlackmoonHerald
local MEDIA = "BlackmoonHerald/media/"
local SLOT = 50                 -- size of a skill slot
local DRAGON, RING, RAIL = 240, 62.5, 70
local XP_HEIGHT, XP_CAP, XP_MIDDLE = 40.6, 50.1, 102.6
local XP_INSET, XP_GLOW, XP_TICK = 8.4, 26.3, 4.8
local XP_COVERED = 11.5         -- the inset at the left while the emblem lies over that end
local END = 16                  -- the frame goes this far past the outer slots, room for the dragons' heads
local XP_REACH = 24 + 2 * END   -- how far the experience bar goes past the middle of the outer slots, both together
local KEY_ROOM = 12.7           -- between a slot and the experience bar, for the key names
local PAD_ROOM = 4              -- more of it in gamepad mode: buttons are drawn, not written
local BELOW = 77                -- from the middle of a slot to the bottom of the screen
local NOTHING_BELOW = 47        -- the same without the experience bar
local ROW_ROOM = 17             -- between the two rows of skills
local TICKS = 10
local EMBLEM, EMBLEM_X, EMBLEM_Y = 46, -5, 17 -- the round emblem with your level: size, and where its middle is
local LEVEL_FONT = { "$(BOLD_FONT)|21|thick-outline", "$(BOLD_FONT)|21|thick-outline", "$(BOLD_FONT)|17|thick-outline", "$(BOLD_FONT)|13|thick-outline" } -- by the number of digits
local PULSE = 6                 -- seconds
local PAD_BAR_Y = -25           -- where the game puts its bar in gamepad mode

local made, xp = {}, nil
local liftPending = false

local function Texture(name, parent, file, width, height, tier, layer, level)
    local t = made[name]
    if not t then
        t = WINDOW_MANAGER:CreateControl("BlackmoonHerald" .. name, parent, CT_TEXTURE)
        t:SetTexture(MEDIA .. file)
        HUD.Tone(t, file)
        t:SetMouseEnabled(false)
        t:SetDrawTier(tier)
        t:SetDrawLayer(layer)
        t:SetDrawLevel(level)
        made[name] = t
    end
    t:ClearAnchors()
    t:SetDimensions(width, height)
    return t
end

local function Spacer(name, parent, width, height)
    local c = made[name]
    if not c then
        c = WINDOW_MANAGER:CreateControl("BlackmoonHerald" .. name, parent, CT_CONTROL)
        c:SetMouseEnabled(false)
        made[name] = c
    end
    c:ClearAnchors()
    c:SetDimensions(width, height)
    return c
end

function HUD.AddRing(slot)
    local t = Texture(slot:GetName() .. "Ring", slot, "bar_slot.dds", RING, RING, DT_MEDIUM, DL_OVERLAY, 5)
    t:SetAnchor(CENTER, slot, CENTER, 0, 0)
end

function HUD.AddRail(name, parent, first, last, portion, ends)
    ends = ends and END + 7 or 0 -- up to the feet of the dragons
    local t = Texture(name, parent, "bar_rail.dds", RAIL, RAIL, DT_LOW, DL_BACKGROUND, 0)
    t:SetTextureCoords(0, portion, 0, 1)
    t:SetAnchor(LEFT, first, LEFT, -ends, 0)
    t:SetAnchor(RIGHT, last, RIGHT, ends, 0)
end

-- Second row above the first, with room for the arrows between the two frames.
function HUD.StackRows(back, front)
    local room = Spacer("RowRoom", front, SLOT, ROW_ROOM)
    room:SetAnchor(BOTTOM, front, TOP, 0, 0)
    back:ClearAnchors()
    back:SetAnchor(BOTTOM, room, TOP, 0, 0)
end

function HUD.AddDragons(left, right)
    for name, slot in pairs({ DragonLeft = left, DragonRight = right }) do
        local t = Texture(name, slot, "bar_dragon.dds", DRAGON, DRAGON, DT_MEDIUM, DL_OVERLAY, 6)
        if slot == right then t:SetTextureCoords(1, 0, 0, 1) end
        t:SetAnchor(CENTER, slot, CENTER, slot == right and END or -END, 0)
    end
end

-- Left edge, top and tip of the snout of the left dragon as drawn, without the empty border
-- of its picture.
function HUD.DragonEdges()
    local t = made.DragonLeft
    if not t or t:IsHidden() then return end
    local left, top, right = t:GetLeft(), t:GetTop(), t:GetRight()
    if not left or right <= left then return end
    return left + (right - left) * 0.045, top + (right - left) * 0.094, left + (right - left) * 0.695
end

-- Experience bar ------------------------------------------------------------------------

local function Progress()
    if CanUnitGainChampionPoints("player") then
        local size = GetNumChampionXPInChampionPoint(GetPlayerChampionPointsEarned())
        if not size or size <= 0 then return 1 end -- every champion point is earned
        return zo_clamp(GetPlayerChampionXP() / size, 0, 1)
    end
    local size = GetUnitXPMax("player")
    if not size or size <= 0 then return 1 end
    return zo_clamp(GetUnitXP("player") / size, 0, 1)
end

-- With the mouse on the bar: how much there is, how much it takes and how much is missing.
local hovered = false
local function ShowNumbers()
    local head, have, size
    if CanUnitGainChampionPoints("player") then
        local points = GetPlayerChampionPointsEarned()
        have, size = GetPlayerChampionXP(), GetNumChampionXPInChampionPoint(points)
        head = string.format("Champion point %s", ZO_CommaDelimitNumber(points + 1))
    else
        have, size = GetUnitXP("player"), GetUnitXPMax("player")
        head = string.format("Level %d to level %d", GetUnitLevel("player"), GetUnitLevel("player") + 1)
    end
    InitializeTooltip(InformationTooltip, xp.root, BOTTOM, 0, -4, TOP)
    if not size or size <= 0 then
        InformationTooltip:AddLine("You have earned every champion point", "ZoFontWinH4", 0.95, 0.78, 0.42)
        return
    end
    InformationTooltip:AddLine(head, "ZoFontWinH4", 0.95, 0.78, 0.42)
    if CanUnitGainChampionPoints("player") then
        InformationTooltip:AddLine(string.format("Level %d, %s champion points earned", GetUnitLevel("player"), ZO_CommaDelimitNumber(GetPlayerChampionPointsEarned())), "ZoFontGame", 0.93, 0.89, 0.8)
    end
    InformationTooltip:AddLine(string.format("%s of %s experience (%d%%)", ZO_CommaDelimitNumber(have), ZO_CommaDelimitNumber(size), zo_floor(have / size * 100)), "ZoFontGame", 0.93, 0.89, 0.8)
    InformationTooltip:AddLine(string.format("%s still to go", ZO_CommaDelimitNumber(zo_max(size - have, 0))), "ZoFontGame", 0.93, 0.89, 0.8)
end

-- Width of the channel in the bar's own units, read from where the slots really are.
local function ChannelWidth()
    local slotWidth = xp.left:GetRight() - xp.left:GetLeft()
    if slotWidth <= 0 then return end
    local distance = (xp.right:GetLeft() - xp.left:GetLeft()) / (slotWidth / SLOT)
    return distance + XP_REACH - XP_INSET - xp.inset
end

-- The emblem: the level, from level 50 on the champion points. It glows softly for a while when the number rises.
local function Pulse()
    local t = GetFrameTimeSeconds() - xp.pulseAt
    local over = t >= PULSE
    xp.shine:SetHidden(over)
    if over then
        EVENT_MANAGER:UnregisterForUpdate("BlackmoonHeraldLevel")
        return
    end
    xp.shine:SetAlpha((0.4 - 0.4 * math.cos(t * math.pi * 2 / 1.5)) * zo_min(1, (PULSE - t) / 1.5))
end

local function UpdateLevel()
    local shown = HUD.sv.level ~= false
    xp.emblem:SetHidden(not shown)
    xp.inset = shown and XP_COVERED or XP_INSET
    made.XPInsetLeft:SetWidth(xp.inset)
    if not shown then return end
    local points = CanUnitGainChampionPoints("player") and GetPlayerChampionPointsEarned() or 0
    local champion = points > 0
    local number = champion and points or GetUnitLevel("player")
    if number == xp.number and champion == xp.champion then return end
    local before = xp.number
    local rose = before and (champion and not xp.champion or champion == xp.champion and number > before)
    xp.number, xp.champion = number, champion
    local text = tostring(number)
    xp.level:SetFont(LEVEL_FONT[zo_min(#text, #LEVEL_FONT)])
    xp.level:SetText(text)
    if champion then xp.level:SetColor(0.72, 0.86, 1, 1) else xp.level:SetColor(1, 0.85, 0.55, 1) end
    if rose then
        xp.pulseAt = GetFrameTimeSeconds()
        EVENT_MANAGER:UnregisterForUpdate("BlackmoonHeraldLevel")
        EVENT_MANAGER:RegisterForUpdate("BlackmoonHeraldLevel", 30, Pulse)
    end
end

function HUD.OnLevelCommand()
    HUD.sv.level = HUD.sv.level == false
    HUD.UpdateExperience()
    HUD.Print("Blackmoon Herald: your level at the experience bar is " .. (HUD.sv.level and "on." or "off."))
end

local function UpdateExperience()
    if not xp then return end
    UpdateLevel()
    local width, progress = ChannelWidth(), Progress()
    if not width or width < 50 then return end
    if xp.width == width and xp.progress == progress then return end
    xp.width, xp.progress = width, progress
    if hovered then ShowNumbers() end
    xp.fill:SetHidden(progress <= 0)
    xp.glow:SetHidden(progress <= 0.04 or progress >= 1)
    xp.fill:SetWidth(zo_max(width * progress, 0.1))
    xp.fill:SetTextureCoords(0, progress, 0, 68 / 128)
    for i = 1, TICKS - 1 do xp.ticks[i]:SetWidth(width * i / TICKS) end
end

function HUD.UpdateExperience()
    local ok, message = pcall(UpdateExperience)
    if not ok then HUD.sv.xpError = tostring(message) end
end

function HUD.AddExperienceBar(left, right, scale)
    if not xp then
        local root = WINDOW_MANAGER:CreateTopLevelWindow("BlackmoonHeraldExperience")
        root:SetHidden(true)
        xp = { root = root, ticks = {}, emblem = Spacer("XPEmblem", root, EMBLEM, EMBLEM) }
        for _, area in ipairs({ root, xp.emblem }) do
            area:SetMouseEnabled(true)
            area:SetHandler("OnMouseEnter", function()
                hovered = true
                local ok, message = pcall(ShowNumbers)
                if not ok then HUD.sv.xpError = tostring(message) end
            end)
            area:SetHandler("OnMouseExit", function()
                hovered = false
                ClearTooltip(InformationTooltip)
            end)
        end
        -- Its own window, so it stays on screen even when the game fades the skill bar.
        local fragment = ZO_HUDFadeSceneFragment:New(root)
        for _, name in ipairs({ "hud", "hudui" }) do
            local scene = SCENE_MANAGER:GetScene(name)
            if scene then scene:AddFragment(fragment) end
        end
    end
    xp.left, xp.right, xp.width = left, right, nil
    local root, low, back = xp.root, DT_LOW, DL_BACKGROUND
    local a = Spacer("KeyRoomLeft", left, XP_REACH, KEY_ROOM + (HUD.IsPad() and PAD_ROOM or 0))
    a:SetAnchor(TOP, left, BOTTOM, 0, 0)
    local b = Spacer("KeyRoomRight", right, XP_REACH, KEY_ROOM + (HUD.IsPad() and PAD_ROOM or 0))
    b:SetAnchor(TOP, right, BOTTOM, 0, 0)
    root:SetScale(scale)
    root:ClearAnchors()
    root:SetHeight(XP_HEIGHT)
    root:SetAnchor(TOPLEFT, a, BOTTOMLEFT, 0, 0)
    root:SetAnchor(TOPRIGHT, b, BOTTOMRIGHT, 0, 0)

    local insetLeft = Spacer("XPInsetLeft", root, XP_INSET, XP_HEIGHT)
    insetLeft:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local insetRight = Spacer("XPInsetRight", root, XP_INSET, XP_HEIGHT)
    insetRight:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)

    local empty = Texture("XPEmpty", root, "xp_empty.dds", 100, XP_HEIGHT, low, back, 0)
    empty:SetTextureCoords(0, 1, 0, 68 / 128)
    empty:SetAnchor(TOPLEFT, insetLeft, TOPRIGHT, 0, 0)
    empty:SetAnchor(TOPRIGHT, insetRight, TOPLEFT, 0, 0)
    xp.fill = Texture("XPFill", root, "xp_fill.dds", 0.1, XP_HEIGHT, low, back, 1)
    xp.fill:SetAnchor(TOPLEFT, insetLeft, TOPRIGHT, 0, 0)
    xp.glow = Texture("XPGlow", root, "xp_glow.dds", XP_GLOW, XP_HEIGHT, low, back, 2)
    xp.glow:SetTextureCoords(0, 44 / 64, 0, 68 / 128)
    xp.glow:SetAnchor(TOPRIGHT, xp.fill, TOPRIGHT, 0, 0)
    for i = 1, TICKS - 1 do
        local s = Spacer("XPStep" .. i, root, 1, XP_HEIGHT)
        s:SetAnchor(TOPLEFT, insetLeft, TOPRIGHT, 0, 0)
        local tick = Texture("XPTick" .. i, root, "xp_tick.dds", XP_TICK, XP_HEIGHT, low, back, 3)
        tick:SetTextureCoords(0, 1, 0, 68 / 128)
        tick:SetAnchor(TOP, s, TOPRIGHT, 0, 0)
        xp.ticks[i] = s
    end

    local capLeft = Texture("XPCapLeft", root, "xp_cap.dds", XP_CAP, XP_HEIGHT, low, back, 4)
    capLeft:SetTextureCoords(0, 84 / 128, 0, 68 / 128)
    capLeft:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    local capRight = Texture("XPCapRight", root, "xp_cap.dds", XP_CAP, XP_HEIGHT, low, back, 4)
    capRight:SetTextureCoords(84 / 128, 0, 0, 68 / 128)
    capRight:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)
    local middle = Texture("XPMiddle", root, "xp_mid.dds", XP_MIDDLE, XP_HEIGHT, low, back, 4)
    middle:SetTextureCoords(0, 172 / 256, 0, 68 / 128)
    middle:SetAnchor(TOP, root, TOP, 0, 0)
    for name, ends in pairs({ XPRailLeft = { capLeft, middle }, XPRailRight = { middle, capRight } }) do
        local rail = Texture(name, root, "xp_rail.dds", 10, XP_HEIGHT, low, back, 4)
        rail:SetTextureCoords(0, 1, 0, 68 / 128)
        rail:SetAnchor(TOPLEFT, ends[1], TOPRIGHT, 0, 0)
        rail:SetAnchor(TOPRIGHT, ends[2], TOPLEFT, 0, 0)
    end

    -- The bar grows out of it: it covers the left end.
    local emblem = xp.emblem
    emblem:ClearAnchors()
    emblem:SetAnchor(CENTER, root, TOPLEFT, EMBLEM_X, EMBLEM_Y)
    Texture("XPLevel", emblem, "xp_level.dds", EMBLEM, EMBLEM, low, back, 5):SetAnchor(CENTER, emblem, CENTER, 0, 0)
    if not xp.shine then
        xp.shine = Texture("XPLevelShine", emblem, "xp_level.dds", EMBLEM, EMBLEM, low, back, 6)
        xp.shine:SetAnchor(CENTER, emblem, CENTER, 0, 0)
        HUD.NoTone(xp.shine)
        xp.shine:SetColor(1, 0.6, 0.25, 1)
        xp.shine:SetBlendMode(TEX_BLEND_MODE_ADD)
        xp.shine:SetHidden(true)
        xp.level = WINDOW_MANAGER:CreateControl("BlackmoonHeraldXPLevelText", emblem, CT_LABEL)
        xp.level:SetAnchor(CENTER, emblem, CENTER, 0, 0)
        xp.level:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        xp.level:SetDrawTier(low)
        xp.level:SetDrawLayer(back)
        xp.level:SetDrawLevel(7)
    end
    HUD.UpdateExperience()
end

-- The game's bar keeps running, because its announcements wait for it, but is never visible.
function HUD.HideGameExperienceBar()
    local bar = PLAYER_PROGRESS_BAR
    if not (bar and bar.control) then return end
    bar.RefreshAlpha = function(self)
        self.control:SetAlpha(0)
        if self.barControl then self.barControl:SetMouseEnabled(false) end
    end
    bar:RefreshAlpha()
end

-- Raises the skill bar to make room. Measured and corrected a few times, and left alone
-- when the bar has been moved with the game's own HUD editor.
function HUD.LiftBar(slot, scale, hasExperience, isOn, now)
    if liftPending then return end
    local sv, bar, tries = HUD.sv, ZO_ActionBar1, 0
    local function Step()
        liftPending = false
        if IsUnitInCombat("player") and not now then return end
        local valid, point, _, relativePoint, x, y = bar:GetAnchor(0)
        if not valid or point ~= BOTTOM or relativePoint ~= BOTTOM or zo_abs(x) > 1 then return end
        local pad = HUD.IsPad()
        if zo_abs(y) > 1 and zo_abs(y - (sv.barLift or 0)) > 1 and not (pad and zo_abs(y - PAD_BAR_Y) <= 1) then return end
        local wanted = 0
        if isOn then
            local _, middle = slot:GetCenter()
            if not middle or middle <= 0 then return end
            wanted = y + (GuiRoot:GetBottom() - middle) - ((hasExperience and BELOW or NOTHING_BELOW) + (pad and PAD_ROOM or 0)) * scale
            wanted = zo_clamp(wanted, -250, 0)
        end
        if zo_abs(wanted - y) <= 1 then return end
        sv.barLift = wanted
        bar:ClearAnchors()
        bar:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, wanted)
        tries = tries + 1
        if tries < 8 then
            liftPending = true
            zo_callLater(Step, 60)
        end
    end
    liftPending = true
    zo_callLater(Step, 60)
end

-- Lui Extended: no second experience bar.
function HUD.ArrangeLuiFrames()
    local frames, sv = LUIE and LUIE.UnitFrames, HUD.sv
    if not (frames and frames.Enabled and type(frames.SV) == "table") then return end
    if sv.xp and frames.SV.PlayerEnableAltbarXP then
        sv.luiXpBar = true
        frames.SV.PlayerEnableAltbarXP = false
        if frames.CustomFramesSetupAlternative then frames.CustomFramesSetupAlternative() end
    end
end

function HUD.OnExperienceCommand()
    local sv = HUD.sv
    sv.xp = not sv.xp
    local frames = LUIE and LUIE.UnitFrames
    if not sv.xp and sv.luiXpBar and frames and frames.SV then
        frames.SV.PlayerEnableAltbarXP = true
        sv.luiXpBar = nil
    end
    BlackmoonHerald.Reload()
end

function HUD.OnDragonsCommand()
    HUD.sv.dragons = not HUD.sv.dragons
    BlackmoonHerald.Reload()
end
