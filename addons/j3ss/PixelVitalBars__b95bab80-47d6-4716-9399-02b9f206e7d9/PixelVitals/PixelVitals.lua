-- Pixel Vitals: health on top, magicka and stamina side by side underneath.
-- Movement uses ZO_StatusBar_SmoothTransition, the same function that drives the
-- game's own attribute bars, so timing and easing match the default UI.

PixelVitals = {}
local PV = PixelVitals

PV.name = "PixelVitals"
PV.version = "1.6.0"

local HEALTH  = COMBAT_MECHANIC_FLAGS_HEALTH
local MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA
local STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA

local TEX_WHITE  = "PixelVitals/textures/white.dds"
local TEX_DIGITS = "PixelVitals/textures/digits.dds"
local TEX_ICONS  = "PixelVitals/textures/icons.dds"

-- Digit sheet: 16 cells across, each glyph 7x9 pixels, 4 texels per pixel.
local GLYPHS = "0123456789K.%, "
local CELL_U, GLYPH_U, GLYPH_V = 1 / 16, 28 / 512, 36 / 64
local GLYPH_W, GLYPH_H = 7, 9
local MAX_CHARS = 13
local NARROW = { ["."] = true, [","] = true, [" "] = true }
local ICON_INDEX = { health = 0, magicka = 1, stamina = 2 }

PV.defaults =
{
    offsetX = 0,
    offsetY = 330,
    healthWidth = 300,
    healthHeight = 30,
    powerWidth = 230,
    powerHeight = 26,
    pixel = 2,
    roundness = 100,
    direction = "game",      -- "game" or "left"
    showHealth = true,
    showMagicka = true,
    showStamina = true,
    -- "short", "full", "percent", "shortPercent", "fullPercent", "percentShort", "off"
    healthText = "short",
    magickaText = "short",
    staminaText = "short",
    textPixel = 2,
    showIcons = true,
    iconSize = 20,
    showShield = true,
    showTrauma = true,
    showNoHeal = true,
    hideStock = true,
    hideWhenFull = false,
    health  = { 1.00, 0.40, 0.52, 1 },
    magicka = { 0.42, 0.66, 1.00, 1 },
    stamina = { 0.48, 0.84, 0.46, 1 },
    shield  = { 0.62, 0.91, 1.00, 1 },
    trauma  = { 0.70, 0.52, 0.90, 1 },
    outline = { 0.20, 0.13, 0.25, 1 },
    text    = { 1, 1, 1, 1 },
}

-- Anything still on an older default moves to the new look. Changed settings stay.
local LOOK = 4
local OLD_DEFAULTS =
{
    health  = { { 0.86, 0.16, 0.20 } },
    magicka = { { 0.20, 0.45, 0.95 } },
    stamina = { { 0.27, 0.74, 0.26 } },
    shield  = { { 0.98, 0.80, 0.30 }, { 1.00, 0.87, 0.45 } },
    trauma  = { { 0.46, 0.74, 0.76 } },
}

local function SameColor(a, b)
    for i = 1, 3 do
        if zo_abs(a[i] - b[i]) > 0.004 then return false end
    end
    return true
end

local function UpgradeSettings(sv)
    if sv.look == LOOK then return end
    for key, olds in pairs(OLD_DEFAULTS) do
        for _, old in ipairs(olds) do
            if SameColor(sv[key], old) then
                sv[key] = { unpack(PV.defaults[key]) }
                break
            end
        end
    end
    if not sv.look and sv.powerHeight == 24 then sv.powerHeight = PV.defaults.powerHeight end
    if sv.iconSize == 26 then sv.iconSize = PV.defaults.iconSize end
    -- One number style for all bars became one for each.
    if sv.textMode then
        sv.healthText, sv.magickaText, sv.staminaText = sv.textMode, sv.textMode, sv.textMode
    end
    sv.look = LOOK
end

local KEYS = { "health", "magicka", "stamina" }
local POWER = { health = HEALTH, magicka = MAGICKA, stamina = STAMINA }

local SHOW = { health = "showHealth", magicka = "showMagicka", stamina = "showStamina" }
local TEXT = { health = "healthText", magicka = "magickaText", stamina = "staminaText" }

PV.bars = {}

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------

local function Solid(parent, level)
    local t = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(level)
    return t
end

local function StatusBar(parent, level)
    local s = WINDOW_MANAGER:CreateControl(nil, parent, CT_STATUSBAR)
    s:SetDrawLayer(DL_CONTROLS)
    s:SetDrawLevel(level)
    s:SetTexture(TEX_WHITE)
    -- Without this the edge jumps a whole screen pixel at a time.
    s:SetPixelRoundingEnabled(false)
    s:SetMinMax(0, 1)
    s:SetValue(0)
    return s
end

local function Place(control, parent, x, y, w, h)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(w, h)
end

-- Reusable controls, so changing size never piles up new ones.
local function NewPool(create, parent, level)
    return { create = create, parent = parent, level = level, used = 0, items = {} }
end

local function Take(pool)
    pool.used = pool.used + 1
    local item = pool.items[pool.used]
    if not item then
        item = pool.create(pool.parent, pool.level)
        pool.items[pool.used] = item
    end
    item:SetHidden(false)
    return item
end

local function HideRest(pool)
    for i = pool.used + 1, #pool.items do pool.items[i]:SetHidden(true) end
end

---------------------------------------------------------------------------
-- Rounded, moving fills
--
-- An invisible master bar glides using the game's own function. Every visible
-- pixel row copies it in the same frame, pulled in by that row's curve, so the
-- moving end is rounded too.
---------------------------------------------------------------------------

local function SyncLayer(layer, fraction)
    local length = fraction * layer.width * (layer.split and 0.5 or 1)
    -- Nothing moved, so touch nothing.
    if length == layer.length then return end
    layer.length = length
    local items = layer.pool.items
    for i = 1, layer.pool.used do
        local row = items[i]
        local value = length - row.pvTrim
        if value < 0 then value = 0 end
        if value ~= row.pvValue then
            row.pvValue = value
            row:SetValue(value)
        end
    end
end

local function Fraction(master)
    local _, max = master:GetMinMax()
    if max <= 0 then return 0 end
    return zo_clamp(master:GetValue() / max, 0, 1)
end

local function SyncBar(bar)
    if not bar.ready then return end
    local fraction = Fraction(bar.master)
    if bar.key ~= "health" then
        SyncLayer(bar.fill, fraction)
        return
    end
    -- Same sums as the game's own health bar. A shield grows out of the end of
    -- your health, and when it runs out of room it pushes in over the health.
    -- Each layer is drawn on top of the last: shield, trauma, health.
    local shield = PV.sv.showShield and Fraction(bar.shieldMaster) or 0
    local trauma = PV.sv.showTrauma and Fraction(bar.traumaMaster) or 0
    local total = fraction + shield
    local visible = zo_max(0, fraction - zo_max(0, total - 1))
    SyncLayer(bar.shield, shield > 0 and zo_min(1, total) or 0)
    SyncLayer(bar.trauma, trauma > 0 and visible or 0)
    SyncLayer(bar.fill, zo_max(0, visible - trauma))
end

local function CreateMaster(bar)
    local master = StatusBar(bar.control, 0)
    master:SetDimensions(1, 1)
    master:SetAnchor(TOPLEFT, bar.control, TOPLEFT, 0, 0)
    master:SetColor(0, 0, 0, 0)
    master:SetHandler("OnValueChanged", function() SyncBar(bar) end)
    master:SetHandler("OnMinMaxValueChanged", function() SyncBar(bar) end)
    return master
end

local function CreateBar(key)
    local bar = { key = key, current = 0, max = 0 }
    local c = WINDOW_MANAGER:CreateControl(nil, PV.root, CT_CONTROL)
    bar.control = c

    bar.outline = NewPool(Solid, c, 1)
    bar.trough = NewPool(Solid, c, 2)
    bar.fill = { pool = NewPool(StatusBar, c, 5) }
    bar.master = CreateMaster(bar)
    if key == "health" then
        bar.trauma = { pool = NewPool(StatusBar, c, 4) }
        bar.shield = { pool = NewPool(StatusBar, c, 3) }
        bar.traumaMaster = CreateMaster(bar)
        bar.shieldMaster = CreateMaster(bar)
    end
    bar.shine = NewPool(Solid, c, 6)

    bar.icon = Solid(c, 8)
    bar.icon:SetTexture(TEX_ICONS)
    local u = ICON_INDEX[key] / 4
    bar.icon:SetTextureCoords(u, u + 1 / 4, 0, 1)

    bar.glyphs = {}
    for i = 1, MAX_CHARS do
        local g = Solid(c, 8)
        g:SetTexture(TEX_DIGITS)
        g:SetHidden(true)
        bar.glyphs[i] = g
    end
    return bar
end

-- How far each pixel row is pulled in to draw a round end.
local function CurveFor(rows)
    local radius = rows / 2 * PV.sv.roundness / 100
    local curve = {}
    for i = 1, rows do
        local fromEdge = zo_min(i, rows + 1 - i) - 0.5
        local inset = 0
        if fromEdge < radius then
            local d = radius - fromEdge
            inset = zo_floor(radius - math.sqrt(radius * radius - d * d) + 0.5)
        end
        curve[i] = inset
    end
    return curve
end

-- Calls draw(firstRow, rowCount) for each run of rows that look the same.
local function ForRuns(first, last, sameAs, draw)
    local start = first
    for i = first + 1, last + 1 do
        if i > last or not sameAs(i, start) then
            draw(start, i - start)
            start = i
        end
    end
end

-- Candy shading: glossy near the top, deeper at the bottom.
local function ShadeFor(row, rows)
    if rows < 6 then return 0 end
    if row == 1 then return 0.18 end
    if row <= 3 then return 0.38 end
    if row == rows then return -0.32 end
    if row >= rows - 2 then return -0.16 end
    return 0
end

local function Shade(color, amount)
    local r, g, b = color[1], color[2], color[3]
    if amount >= 0 then
        return r + (1 - r) * amount, g + (1 - g) * amount, b + (1 - b) * amount
    end
    return r * (1 + amount), g * (1 + amount), b * (1 + amount)
end

local function LayoutLayer(bar, layer, first, last, color)
    local sv, p, curve, rows = PV.sv, PV.sv.pixel, bar.curve, bar.rows
    layer.split, layer.width = bar.split, bar.innerWidth
    layer.pool.used = 0
    layer.length = nil

    ForRuns(first, last, function(a, b)
        return curve[a] == curve[b] and ShadeFor(a, rows) == ShadeFor(b, rows)
    end, function(row, count)
        local inset = curve[row] * p
        local y, h = row * p, count * p
        local r, g, b = Shade(color, ShadeFor(row, rows))
        local function Add(x, w, alignment, trim)
            local s = Take(layer.pool)
            Place(s, bar.control, x, y, w, h)
            s:SetBarAlignment(alignment)
            s:SetColor(r, g, b, 1)
            s:SetMinMax(0, w)
            s.pvTrim = trim
            s.pvValue = nil
        end
        if bar.split then
            local half = bar.innerWidth / 2
            Add(p + inset, half - inset, BAR_ALIGNMENT_REVERSE, inset)
            Add(p + half, half - inset, BAR_ALIGNMENT_NORMAL, inset)
        else
            local reverse = bar.key == "magicka" and sv.direction == "game"
            Add(p + inset, bar.innerWidth - 2 * inset,
                reverse and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL, 2 * inset)
        end
    end)
    HideRest(layer.pool)
end

-- round = which outer corners are open to the screen: { TL, TR, BL, BR }.
-- The rest stay solid so neighbouring bars join with no gap showing.
local function LayoutBar(bar, x, y, cols, rows, round)
    bar.layout = { x, y, cols, rows, round }
    local sv = PV.sv
    local p = sv.pixel
    local c = bar.control
    local w, h = cols * p, rows * p
    Place(c, PV.root, x, y, w, h)
    bar.ready = false
    bar.width, bar.height = w, h
    bar.rows = rows - 2
    bar.innerWidth = w - 2 * p
    bar.curve = CurveFor(bar.rows)
    bar.split = bar.key == "health" and sv.direction == "game"
    local curve = bar.curve

    -- Outline: the inner curve grown by one pixel.
    local outer = {}
    for i = 1, rows do
        local k = i - 1
        outer[i] = zo_min(curve[k] or 999, (curve[k - 1] or 999) + 1, (curve[k + 1] or 999) + 1)
    end
    local left, right = {}, {}
    for i = 1, rows do
        local top = i <= rows / 2
        left[i] = round[top and 1 or 3] and outer[i] or 0
        right[i] = round[top and 2 or 4] and outer[i] or 0
    end
    bar.outline.used = 0
    ForRuns(1, rows, function(a, b) return left[a] == left[b] and right[a] == right[b] end, function(row, count)
        local t = Take(bar.outline)
        Place(t, c, left[row] * p, (row - 1) * p, w - (left[row] + right[row]) * p, count * p)
        local r, g, b = Shade(sv.outline, 0)
        if bar.noHeal then r, g, b = 0.80, 0.12, 0.22 end
        t:SetColor(r, g, b, 1)
    end)
    HideRest(bar.outline)

    local color = sv[bar.key]
    if bar.noHeal then color = { color[1] * 0.42, color[2] * 0.30, color[3] * 0.38 } end

    bar.trough.used = 0
    ForRuns(1, bar.rows, function(a, b) return curve[a] == curve[b] and (a == 1) == (b == 1) end, function(row, count)
        local t = Take(bar.trough)
        local dim = row == 1 and 0.22 or 0.32
        Place(t, c, p + curve[row] * p, row * p, bar.innerWidth - 2 * curve[row] * p, count * p)
        t:SetColor(color[1] * dim + 0.04, color[2] * dim + 0.03, color[3] * dim + 0.07, 1)
    end)
    HideRest(bar.trough)

    LayoutLayer(bar, bar.fill, 1, bar.rows, color)
    if bar.trauma then
        LayoutLayer(bar, bar.trauma, 1, bar.rows, sv.trauma)
        LayoutLayer(bar, bar.shield, 1, bar.rows, sv.shield)
    end

    -- A little shine on the glass.
    bar.shine.used = 0
    if bar.rows >= 7 then
        local sx = curve[2] + 2
        for _, spot in ipairs({ { sx, 2, 5 }, { sx + 6, 2, 1 }, { sx - 1, 3, 2 } }) do
            local t = Take(bar.shine)
            Place(t, c, (spot[1] + 1) * p, spot[2] * p, spot[3] * p, p)
            t:SetColor(1, 1, 1, 0.75)
        end
    end
    HideRest(bar.shine)

    bar.ready = true
    bar.shownText = nil
    bar.iconX = nil
    for i = 1, MAX_CHARS do
        bar.glyphs[i].pvX, bar.glyphs[i].pvChar = nil, nil
        bar.glyphs[i]:SetHidden(true)
    end
    SyncBar(bar)
end

---------------------------------------------------------------------------
-- Numbers
---------------------------------------------------------------------------

local function ShortNumber(value)
    if value < 1000 then return tostring(value) end
    return string.format("%.1fK", zo_floor(value / 100) / 10)
end

local function FullNumber(value)
    if value < 1000 then return tostring(value) end
    local thousands = zo_floor(value / 1000)
    return string.format("%d,%03d", thousands, value - thousands * 1000)
end

local function Percent(value, max)
    local pct = zo_floor(value / max * 100 + 0.5)
    if value > 0 and pct == 0 then pct = 1 end
    return pct .. "%"
end

local FORMATS =
{
    short = ShortNumber,
    full = FullNumber,
    percent = Percent,
    shortPercent = function(value, max) return ShortNumber(value) .. " " .. Percent(value, max) end,
    fullPercent = function(value, max) return FullNumber(value) .. " " .. Percent(value, max) end,
    percentShort = function(value, max) return Percent(value, max) .. " " .. ShortNumber(value) end,
}

local function FormatValue(bar, current, max)
    local format = FORMATS[PV.sv[TEXT[bar.key]]]
    if not format or max <= 0 then return "" end
    return format(current, max)
end

local function DrawText(bar, text)
    if not bar.shown or bar.shownText == text then return end
    bar.shownText = text

    local s = PV.sv.textPixel
    local count = zo_min(#text, MAX_CHARS)
    -- Glyph art is 5 wide plus a 1 pixel outline each side, so advance 6.
    local width = count > 0 and 1 or 0
    for i = 1, count do
        width = width + (NARROW[text:sub(i, i)] and 3 or 6)
    end

    local size = PV.sv.showIcons and PV.sv.iconSize or 0
    local space = (size > 0 and count > 0) and s or 0
    local x = zo_floor((bar.width - width * s - size - space) / 2)
    local y = zo_floor((bar.height - GLYPH_H * s) / 2)
    if bar.iconX ~= x then
        bar.iconX = x
        bar.icon:SetHidden(size == 0)
        if size > 0 then
            Place(bar.icon, bar.control, x, zo_floor((bar.height - size) / 2), size, size)
            local tint = bar.noHeal and 0.5 or 1
            bar.icon:SetColor(tint, tint, tint, 1)
        end
    end
    x = x + size + space
    local color = PV.sv.text
    for i = 1, MAX_CHARS do
        local g = bar.glyphs[i]
        if i <= count then
            local char = text:sub(i, i)
            local index = GLYPHS:find(char, 1, true) - 1
            local shift = NARROW[char] and 2 or 0
            local u = index * CELL_U
            -- Only redraw the digits that actually changed.
            local gx = x - shift * s
            if g.pvX ~= gx then
                g.pvX = gx
                Place(g, bar.control, gx, y, GLYPH_W * s, GLYPH_H * s)
            end
            if g.pvChar ~= char then
                if not g.pvChar then
                    g:SetColor(color[1], color[2], color[3], 1)
                    g:SetHidden(false)
                end
                g.pvChar = char
                g:SetTextureCoords(u, u + GLYPH_U, 0, GLYPH_V)
            end
            x = x + (NARROW[char] and 3 or 6) * s
        elseif g.pvChar then
            g.pvChar = nil
            g:SetHidden(true)
        end
    end
end

---------------------------------------------------------------------------
-- Values
---------------------------------------------------------------------------

-- While the bars are off screen there is nothing to see glide, so go straight
-- to the new value instead of animating.
local function SkipGlide(bar, instant)
    return instant or not PV.onScreen or not bar.shown
end

local function SetBar(bar, current, max, instant)
    if not instant and bar.current == current and bar.max == max then return end
    bar.current, bar.max = current, max
    ZO_StatusBar_SmoothTransition(bar.master, current, max, SkipGlide(bar, instant))
    DrawText(bar, FormatValue(bar, current, max))
end

local function SetEffect(bar, master, value, instant)
    local max = bar.max
    value = zo_min(value, max)
    if not instant and master.pvValue == value and master.pvMax == max then return end
    master.pvValue, master.pvMax = value, max
    ZO_StatusBar_SmoothTransition(master, value, max, SkipGlide(bar, instant))
end

local function SetEffects(shield, trauma, noHeal, instant)
    local bar = PV.bars.health
    if bar.max <= 0 then return end
    bar.shielded = shield > 0 and PV.sv.showShield
    SetEffect(bar, bar.shieldMaster, shield, instant)
    SetEffect(bar, bar.traumaMaster, trauma, instant)
    noHeal = noHeal and PV.sv.showNoHeal or false
    if noHeal ~= (bar.noHeal or false) then
        bar.noHeal = noHeal
        -- Only health changes colour, so leave the other bars alone.
        if bar.shown then
            LayoutBar(bar, unpack(bar.layout))
            DrawText(bar, FormatValue(bar, bar.current, bar.max))
        end
    end
end

local function HealthEffect(visual)
    return GetUnitAttributeVisualizerEffectInfo("player", visual, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH) or 0
end

local function RefreshEffects(instant)
    if PV.preview then return end
    SetEffects(HealthEffect(ATTRIBUTE_VISUAL_POWER_SHIELDING), HealthEffect(ATTRIBUTE_VISUAL_TRAUMA),
        HealthEffect(ATTRIBUTE_VISUAL_NO_HEALING) > 0, instant)
end

local function RefreshValues(instant)
    if PV.preview then return end
    for _, key in ipairs(KEYS) do
        local current, max = GetUnitPower("player", POWER[key])
        SetBar(PV.bars[key], current, max, instant)
    end
    RefreshEffects(instant)
end

---------------------------------------------------------------------------
-- Showing and hiding
---------------------------------------------------------------------------

local FADE_NAME = "PixelVitalsFade"
local alpha, targetAlpha = 1, 1

local function OnFade()
    local step = GetFrameDeltaTimeSeconds() * 4
    if alpha < targetAlpha then
        alpha = zo_min(targetAlpha, alpha + step)
    else
        alpha = zo_max(targetAlpha, alpha - step)
    end
    PV.root:SetAlpha(alpha)
    if alpha == targetAlpha then
        EVENT_MANAGER:UnregisterForUpdate(FADE_NAME)
    end
end

local function RefreshFade()
    local show = PV.preview or not PV.sv.hideWhenFull or IsUnitInCombat("player")
    if not show then
        for _, key in ipairs(KEYS) do
            local bar = PV.bars[key]
            if bar.shown and (bar.current < bar.max or bar.shielded) then show = true end
        end
    end
    local wanted = show and 1 or 0
    if wanted ~= targetAlpha then
        targetAlpha = wanted
        EVENT_MANAGER:UnregisterForUpdate(FADE_NAME)
        EVENT_MANAGER:RegisterForUpdate(FADE_NAME, 0, OnFade)
    end
end

-- Only the three main bars are hidden. Werewolf, mount and siege bars stay.
local STOCK = { "ZO_PlayerAttributeHealth", "ZO_PlayerAttributeMagicka", "ZO_PlayerAttributeStamina" }

local function RefreshStock()
    local hide = PV.sv.hideStock
    if not hide and not PV.stockHidden then return end
    PV.stockHidden = hide
    for _, name in ipairs(STOCK) do
        local control = _G[name]
        if control then control:SetHidden(hide) end
    end
end

-- Follow the default bars: whenever the game would show them, show ours.
local function RefreshVisibility()
    PV.onScreen = PLAYER_ATTRIBUTE_BARS_FRAGMENT:IsShowing() or PV.preview
    PV.root:SetHidden(not PV.onScreen)
    -- The preview has to sit above the settings menu.
    PV.root:SetDrawTier(PV.preview and DT_HIGH or DT_LOW)
    RefreshStock()
end

---------------------------------------------------------------------------
-- Preview (lets you see the bars while the settings menu is open)
---------------------------------------------------------------------------

local PREVIEW_NAME = "PixelVitalsPreview"
-- health, magicka, stamina, shield, trauma, healing blocked
local PREVIEW_STEPS =
{
    { 1.00, 1.00, 1.00, 0.00, 0.00 },
    { 0.62, 0.84, 1.00, 0.35, 0.00 },
    { 0.70, 0.68, 0.72, 0.15, 0.20 },
    { 0.58, 0.52, 0.45, 0.00, 0.00, true },
    { 0.90, 0.60, 0.60, 0.00, 0.00 },
}

local function PreviewStep()
    PV.previewStep = PV.previewStep % #PREVIEW_STEPS + 1
    local step = PREVIEW_STEPS[PV.previewStep]
    SetBar(PV.bars.health, zo_floor(28400 * step[1]), 28400)
    SetBar(PV.bars.magicka, zo_floor(19650 * step[2]), 19650)
    SetBar(PV.bars.stamina, zo_floor(24300 * step[3]), 24300)
    SetEffects(28400 * step[4], 28400 * step[5], step[6])
end

function PV.SetPreview(enabled)
    if PV.preview == enabled then return end
    PV.preview = enabled
    EVENT_MANAGER:UnregisterForUpdate(PREVIEW_NAME)
    RefreshVisibility()
    if enabled then
        PV.previewStep = 0
        PreviewStep()
        EVENT_MANAGER:RegisterForUpdate(PREVIEW_NAME, 900, PreviewStep)
    else
        RefreshValues(true)
    end
    RefreshFade()
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

function PV.LayoutBars()
    local sv, bars = PV.sv, PV.bars
    local p = sv.pixel

    for _, key in ipairs(KEYS) do
        local bar = bars[key]
        bar.shown = sv[SHOW[key]]
        bar.control:SetHidden(not bar.shown)
        if not bar.shown then bar.ready = false end
    end
    local health, magicka, stamina = bars.health.shown, bars.magicka.shown, bars.stamina.shown

    -- Everything is measured in whole art pixels. Neighbours share one outline.
    local powerCols = zo_floor(sv.powerWidth / p)
    local healthRows = zo_max(5, zo_floor(sv.healthHeight / p))
    local powerRows = zo_max(5, zo_floor(sv.powerHeight / p))
    local healthCols = health and zo_floor(sv.healthWidth / p / 2) * 2 or 0
    local baseCols = 0
    if magicka and stamina then
        baseCols = powerCols * 2 - 1
    elseif magicka or stamina then
        baseCols = powerCols
    end
    local lower = baseCols > 0
    local cols = zo_max(baseCols, healthCols, 1)
    local healthX = zo_floor((cols - healthCols) / 2)
    local baseX = zo_floor((cols - baseCols) / 2)
    local lowerY = health and (healthRows - 1) * p or 0

    -- Only round a corner where health and the lower bars meet if there is room.
    local lowerOpen = not health or healthX - baseX >= powerRows / 2
    local healthOpen = not lower or baseX - healthX >= healthRows / 2

    if health then
        LayoutBar(bars.health, healthX * p, 0, healthCols, healthRows, { true, true, healthOpen, healthOpen })
    end
    -- With only one lower bar showing, its inner end is open too.
    if magicka then
        LayoutBar(bars.magicka, baseX * p, lowerY, powerCols, powerRows,
            { lowerOpen, lowerOpen and not stamina, true, not stamina })
    end
    if stamina then
        local x = magicka and baseX + powerCols - 1 or baseX
        LayoutBar(bars.stamina, x * p, lowerY, powerCols, powerRows,
            { lowerOpen and not magicka, lowerOpen, not magicka, true })
    end
    for _, key in ipairs({ "magicka", "stamina" }) do
        DrawText(bars[key], FormatValue(bars[key], bars[key].current, bars[key].max))
    end
    PV.root:SetDimensions(cols * p, lower and lowerY + powerRows * p or healthRows * p)
end

function PV.ApplyLayout()
    local sv, root, bars = PV.sv, PV.root, PV.bars
    root:ClearAnchors()
    root:SetAnchor(CENTER, GuiRoot, CENTER, sv.offsetX, sv.offsetY)
    PV.LayoutBars()

    if PV.preview then
        for _, key in ipairs(KEYS) do
            SetBar(bars[key], bars[key].current, bars[key].max, true)
        end
    else
        RefreshValues(true)
    end
    RefreshVisibility()
    RefreshFade()
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

-- Swapping weapon bars can nudge your maximums for a moment while one set of
-- gear bonuses drops off and the other comes on. Keep the bar on its old maximum
-- until that settles. Damage and healing still show straight away.
local SETTLE_MS = 250

local function HoldMax(bar, current, max)
    local wasFull = bar.current >= bar.max
    if wasFull and current >= max then
        current = bar.max
    end
    SetBar(bar, zo_min(current, bar.max), bar.max)

    if bar.settling then return end
    bar.settling = true
    local id = "PixelVitalsSettle" .. bar.key
    EVENT_MANAGER:RegisterForUpdate(id, SETTLE_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(id)
        bar.settling = false
        if PV.preview then return end
        local now, newMax = GetUnitPower("player", POWER[bar.key])
        SetBar(bar, now, newMax)
        if bar.key == "health" then RefreshEffects() end
        RefreshFade()
    end)
end

local function RegisterEvents()
    for _, key in ipairs(KEYS) do
        local bar, id = PV.bars[key], PV.name .. key
        EVENT_MANAGER:RegisterForEvent(id, EVENT_POWER_UPDATE, function(_, _, _, _, current, max)
            if PV.preview then return end
            if max ~= bar.max and bar.max > 0 then
                HoldMax(bar, current, max)
            else
                SetBar(bar, current, max)
            end
            RefreshFade()
        end)
        EVENT_MANAGER:AddFilterForEvent(id, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, "player", REGISTER_FILTER_POWER_TYPE, POWER[key])
    end

    local function OnVisual(_, _, visual)
        if visual == ATTRIBUTE_VISUAL_POWER_SHIELDING or visual == ATTRIBUTE_VISUAL_TRAUMA
            or visual == ATTRIBUTE_VISUAL_NO_HEALING then
            RefreshEffects()
            RefreshFade()
        end
    end
    for _, event in ipairs({ EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED }) do
        EVENT_MANAGER:RegisterForEvent(PV.name, event, OnVisual)
        EVENT_MANAGER:AddFilterForEvent(PV.name, event, REGISTER_FILTER_UNIT_TAG, "player")
    end

    EVENT_MANAGER:RegisterForEvent(PV.name, EVENT_PLAYER_ACTIVATED, function()
        RefreshValues(true)
        RefreshVisibility()
        RefreshFade()
    end)
    EVENT_MANAGER:RegisterForEvent(PV.name, EVENT_PLAYER_COMBAT_STATE, RefreshFade)

    PLAYER_ATTRIBUTE_BARS_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        -- Leaving the menu always ends the preview.
        if newState == SCENE_FRAGMENT_SHOWING then PV.SetPreview(false) end
        RefreshVisibility()
    end)
end

local function OnLoaded(_, addonName)
    if addonName ~= PV.name then return end
    EVENT_MANAGER:UnregisterForEvent(PV.name, EVENT_ADD_ON_LOADED)

    PV.sv = ZO_SavedVars:NewAccountWide("PixelVitalsSV", 1, nil, PV.defaults)
    UpgradeSettings(PV.sv)

    PV.preview = false
    PV.root = WINDOW_MANAGER:CreateTopLevelWindow("PixelVitalsRoot")
    PV.root:SetMouseEnabled(false)
    PV.root:SetHidden(true)
    for _, key in ipairs(KEYS) do PV.bars[key] = CreateBar(key) end

    PV.ApplyLayout()
    RegisterEvents()
    PV.CreateSettings()
end

EVENT_MANAGER:RegisterForEvent(PV.name, EVENT_ADD_ON_LOADED, OnLoaded)
