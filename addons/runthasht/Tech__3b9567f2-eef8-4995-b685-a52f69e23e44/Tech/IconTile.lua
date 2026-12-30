--[[
    Tech - IconTile.lua
    ------------------------------------------------------------------
    The square icon tile used by the gear set, Major debuff, siege and
    Riposte trackers. Since 1.3.0 these trackers have no progress bars: each item
    is its real game icon with the countdown drawn over it.

    One tile
      * icon      the game's own icon (set buff, debuff, siege, Riposte)
      * border    thin coloured frame (set / debuff / siege colour)
      * bg        dark square behind the icon
      * time      big countdown centred over the icon ("18", "4.2")
      * corner    small number in the bottom-right corner (a set's
                  cooldown while its buff is still running)
      * stacks    small "x3" or "7/10" in the top-left corner
      * caption   small word along the bottom ("BASH", "HIT", "READY").
                  Its label is only created on tiles that ever show one.
      * glow      pulsing outline around the tile: the re-proc cue, full
                  stacks, an armed Riposte
      * dimmed    grey, darker icon: the item is on cooldown

    Every setter remembers the last value it applied, so calling them on
    each update (20 times a second) only touches a control when something
    really changed.

    The border and the glow are each four thin solid-colour textures (a
    "ring"), not backdrop controls. A backdrop's edge only accepts a few
    texture sizes, and the game reports every other size as a UI error
    ("backdrop control invalid width ... supplied") without a Lua error
    that could be caught, which is what 1.3.0 / 1.3.1 ran into.
]]

local Tech = Tech
Tech.IconTile = Tech.IconTile or {}
local Tile = Tech.IconTile

local WM = WINDOW_MANAGER

-- Outlined numbers stay readable over any icon.
local FONT_TIME  = "$(GAMEPAD_BOLD_FONT)|%d|thick-outline"
local FONT_SMALL = "$(GAMEPAD_BOLD_FONT)|%d|outline"

Tile.FALLBACK_ICON = "/esoui/art/icons/icon_missing.dds"

-- Icons the game uses as placeholders: never worth showing.
local PLACEHOLDER_ICONS = {
    ability_mage_065 = true,
    icon_missing     = true,
}

-- True when an icon path is a real, specific icon.
function Tile.IsRealIcon(path)
    if type(path) ~= "string" or path == "" then
        return false
    end
    local key = Tech.Data.IconKey(path)
    return key ~= nil and not PLACEHOLDER_ICONS[key]
end

-- Border colour by time left, shared by the set and debuff icons: green
-- while fresh, orange at half time, red as it runs out, blended in steps.
-- Built once at load, so the 20-per-second redraw only picks an entry and
-- the border is only touched when the step changes.
local FADE_STEPS  = 40
local FADE_GREEN  = { 0.25, 0.85, 0.35 }
local FADE_ORANGE = { 1.0, 0.6, 0.1 }
local FADE_RED    = { 0.95, 0.15, 0.15 }
local FADE = {}            -- [0..FADE_STEPS] = { r, g, b }, 0 = no time left
do
    for i = 0, FADE_STEPS do
        local f = i / FADE_STEPS
        local from, to, t
        if f >= 0.5 then
            from, to, t = FADE_ORANGE, FADE_GREEN, (f - 0.5) * 2
        else
            from, to, t = FADE_RED, FADE_ORANGE, f * 2
        end
        FADE[i] = {
            from[1] + (to[1] - from[1]) * t,
            from[2] + (to[2] - from[2]) * t,
            from[3] + (to[3] - from[3]) * t,
        }
    end
end

-- { r, g, b } for "left" seconds out of "total", or nil when there is no
-- usable timer (no total, or a permanent effect).
function Tile.TimeLeftColor(left, total)
    if not left or not total or total <= 0 or left == math.huge then
        return nil
    end
    return FADE[zo_round(zo_clamp(left / total, 0, 1) * FADE_STEPS)]
end

-- "18" from 10 s up, "4.2" below, "" for no timer. Each text is built
-- once and reused, so the 20-per-second redraw makes no new strings.
local wholeText = {}       -- [seconds] = "18" (10 s up to 10 minutes)
local tenthText = {}       -- [tenths]  = "4.2" (below 10 s)
local MAX_CACHED_WHOLE = 600

function Tile.FormatTime(seconds)
    if not seconds or seconds == math.huge or seconds <= 0 then
        return ""
    end
    if seconds >= 10 then
        local n = math.floor(seconds)
        local text = wholeText[n]
        if not text then
            text = tostring(n)
            if n <= MAX_CACHED_WHOLE then
                wholeText[n] = text
            end
        end
        return text
    end
    local tenths = math.floor(seconds * 10)
    local text = tenthText[tenths]
    if not text then
        text = string.format("%.1f", tenths / 10)
        tenthText[tenths] = text
    end
    return text
end

----------------------------------------------------------------------
-- Ring: a frame of four solid strips inside its control's edges
----------------------------------------------------------------------
local function CreateRing(name, parent, drawLevel)
    local ring = WM:CreateControl(name, parent, CT_CONTROL)
    ring.strips = {}
    for i = 1, 4 do
        local strip = WM:CreateControl("$(parent)Strip" .. i, ring, CT_TEXTURE)
        strip:SetDrawLevel(drawLevel)
        ring.strips[i] = strip
    end
    return ring
end

-- Strips: 1 top, 2 bottom, 3 left, 4 right (the sides fit between).
local function SetRingThickness(ring, t)
    if ring.thickness == t then
        return
    end
    ring.thickness = t
    local top, bottom, left, right = ring.strips[1], ring.strips[2], ring.strips[3], ring.strips[4]
    top:ClearAnchors()
    top:SetAnchor(TOPLEFT, ring, TOPLEFT, 0, 0)
    top:SetAnchor(TOPRIGHT, ring, TOPRIGHT, 0, 0)
    top:SetHeight(t)
    bottom:ClearAnchors()
    bottom:SetAnchor(BOTTOMLEFT, ring, BOTTOMLEFT, 0, 0)
    bottom:SetAnchor(BOTTOMRIGHT, ring, BOTTOMRIGHT, 0, 0)
    bottom:SetHeight(t)
    left:ClearAnchors()
    left:SetAnchor(TOPLEFT, ring, TOPLEFT, 0, t)
    left:SetAnchor(BOTTOMLEFT, ring, BOTTOMLEFT, 0, -t)
    left:SetWidth(t)
    right:ClearAnchors()
    right:SetAnchor(TOPRIGHT, ring, TOPRIGHT, 0, t)
    right:SetAnchor(BOTTOMRIGHT, ring, BOTTOMRIGHT, 0, -t)
    right:SetWidth(t)
end

local function SetRingColor(ring, r, g, b, a)
    for i = 1, 4 do
        ring.strips[i]:SetColor(r, g, b, a or 1)
    end
end

function Tile.Create(parent, name)
    local control = WM:CreateControl(name, parent, CT_CONTROL)

    -- Re-proc glow: a ring just outside the tile, hidden until needed.
    local glow = CreateRing("$(parent)Glow", control, 0)
    glow:SetHidden(true)

    -- Dark square behind the icon.
    local bg = WM:CreateControl("$(parent)Bg", control, CT_TEXTURE)
    bg:SetAnchorFill(control)
    bg:SetColor(0, 0, 0, 0.65)
    bg:SetDrawLevel(1)

    local icon = WM:CreateControl("$(parent)Icon", control, CT_TEXTURE)
    icon:SetDrawLevel(2)

    -- Coloured border on the tile's edge, over the icon's outer pixels.
    local border = CreateRing("$(parent)Border", control, 3)
    border:SetAnchorFill(control)
    SetRingColor(border, 1, 1, 1, 1)

    local time = WM:CreateControl("$(parent)Time", control, CT_LABEL)
    time:SetAnchor(CENTER, control, CENTER, 0, 0)
    time:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    time:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    time:SetColor(1, 1, 1, 1)
    time:SetDrawLevel(4)

    local corner = WM:CreateControl("$(parent)Corner", control, CT_LABEL)
    corner:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    corner:SetColor(0.8, 0.82, 0.86, 1)
    corner:SetDrawLevel(4)

    local stacks = WM:CreateControl("$(parent)Stacks", control, CT_LABEL)
    stacks:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    stacks:SetColor(1, 0.9, 0.4, 1)
    stacks:SetDrawLevel(4)

    control:SetHidden(true)
    return {
        control = control,
        glow    = glow,
        border  = border,
        bg      = bg,
        icon    = icon,
        time    = time,
        corner  = corner,
        stacks  = stacks,
    }
end

-- Sizes one tile. fontSize is the big countdown; the corner texts are
-- a little over half of it.
function Tile.Layout(tile, size, fontSize)
    local borderSize = math.max(2, zo_round(size * 0.07)) -- 3 px at 40
    local inset = borderSize
    local glowPad = math.max(3, zo_round(size * 0.1))
    local small = math.max(8, zo_round(fontSize * 0.62))

    tile.control:SetDimensions(size, size)
    tile.icon:ClearAnchors()
    tile.icon:SetAnchor(TOPLEFT, tile.control, TOPLEFT, inset, inset)
    tile.icon:SetAnchor(BOTTOMRIGHT, tile.control, BOTTOMRIGHT, -inset, -inset)
    SetRingThickness(tile.border, borderSize)
    tile.glow:ClearAnchors()
    tile.glow:SetAnchor(TOPLEFT, tile.control, TOPLEFT, -glowPad, -glowPad)
    tile.glow:SetAnchor(BOTTOMRIGHT, tile.control, BOTTOMRIGHT, glowPad, glowPad)
    SetRingThickness(tile.glow, glowPad)
    tile.corner:ClearAnchors()
    tile.corner:SetAnchor(BOTTOMRIGHT, tile.control, BOTTOMRIGHT, -inset, 0)
    tile.stacks:ClearAnchors()
    tile.stacks:SetAnchor(TOPLEFT, tile.control, TOPLEFT, inset + 1, 0)

    tile.time:SetFont(string.format(FONT_TIME, math.max(8, fontSize)))
    tile.smallFont = string.format(FONT_SMALL, small)
    tile.corner:SetFont(tile.smallFont)
    tile.stacks:SetFont(tile.smallFont)
    if tile.caption then
        tile.caption:SetFont(tile.smallFont)
    end
end

function Tile.SetIcon(tile, path, r, g, b)
    path = path or Tile.FALLBACK_ICON
    if tile.lastIcon ~= path then
        tile.lastIcon = path
        tile.icon:SetTexture(path)
    end
    -- Optional tint (cold-fire siege shares the fire icon, tinted blue).
    r, g, b = r or 1, g or 1, b or 1
    if tile.tintR ~= r or tile.tintG ~= g or tile.tintB ~= b then
        tile.tintR, tile.tintG, tile.tintB = r, g, b
        tile.dimmedApplied = nil -- re-apply the colour below
    end
end

-- Cooldown look: grey and darker.
function Tile.SetDimmed(tile, dimmed)
    dimmed = dimmed and true or false
    if tile.dimmedApplied == dimmed then
        return
    end
    tile.dimmedApplied = dimmed
    local r, g, b = tile.tintR or 1, tile.tintG or 1, tile.tintB or 1
    if dimmed then
        tile.icon:SetDesaturation(1)
        tile.icon:SetColor(r * 0.55, g * 0.55, b * 0.55, 1)
    else
        tile.icon:SetDesaturation(0)
        tile.icon:SetColor(r, g, b, 1)
    end
end

function Tile.SetBorderColor(tile, r, g, b)
    if tile.borderR ~= r or tile.borderG ~= g or tile.borderB ~= b then
        tile.borderR, tile.borderG, tile.borderB = r, g, b
        SetRingColor(tile.border, r, g, b, 1)
    end
end

function Tile.SetTime(tile, text, r, g, b)
    if tile.lastTime ~= text then
        tile.lastTime = text
        tile.time:SetText(text)
    end
    r, g, b = r or 1, g or 1, b or 1
    if tile.timeR ~= r or tile.timeG ~= g or tile.timeB ~= b then
        tile.timeR, tile.timeG, tile.timeB = r, g, b
        tile.time:SetColor(r, g, b, 1)
    end
end

function Tile.SetCorner(tile, text)
    text = text or ""
    if tile.lastCorner ~= text then
        tile.lastCorner = text
        tile.corner:SetText(text)
    end
end

function Tile.SetStacks(tile, text)
    text = text or ""
    if tile.lastStacks ~= text then
        tile.lastStacks = text
        tile.stacks:SetText(text)
    end
end

-- A short word along the bottom edge ("" for none).
function Tile.SetCaption(tile, text, r, g, b)
    text = text or ""
    if (tile.lastCaption or "") == text then
        return
    end
    tile.lastCaption = text
    local caption = tile.caption
    if not caption then
        caption = WM:CreateControl("$(parent)Caption", tile.control, CT_LABEL)
        caption:SetAnchor(BOTTOM, tile.control, BOTTOM, 0, 0)
        caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        caption:SetDrawLevel(4)
        caption:SetFont(tile.smallFont)
        tile.caption = caption
    end
    caption:SetText(text)
    caption:SetColor(r or 1, g or 1, b or 1, 1)
end

-- alpha nil hides the glow; otherwise it shows at that alpha (pulse it by
-- passing a changing value).
function Tile.SetGlow(tile, alpha, r, g, b)
    if not alpha then
        if tile.glowOn then
            tile.glowOn = false
            tile.glow:SetHidden(true)
        end
        return
    end
    if not tile.glowOn then
        tile.glowOn = true
        tile.glow:SetHidden(false)
    end
    if tile.glowR ~= r or tile.glowG ~= g or tile.glowB ~= b then
        tile.glowR, tile.glowG, tile.glowB = r, g, b
        SetRingColor(tile.glow, r, g, b, 1)
    end
    tile.glow:SetAlpha(alpha)
end

function Tile.Show(tile)
    if not tile.visible then
        tile.visible = true
        tile.control:SetHidden(false)
    end
end

function Tile.Hide(tile)
    if tile.visible then
        tile.visible = false
        tile.control:SetHidden(true)
        Tile.SetGlow(tile, nil)
    end
end

-- Places tiles in a row (left to right) or a column (top to bottom).
function Tile.Place(tile, parent, index, size, spacing, vertical)
    local offset = (index - 1) * (size + spacing)
    tile.control:ClearAnchors()
    if vertical then
        tile.control:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, offset)
    else
        tile.control:SetAnchor(TOPLEFT, parent, TOPLEFT, offset, 0)
    end
end
