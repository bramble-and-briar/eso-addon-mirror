-- TrialPositions_Themes.lua
-- Central theme definitions, palette resolution and typography rules.
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.Themes = TP.Themes or {}
local Themes = TP.Themes

-- Standard designs are authored from a small set of semantic seed colors.
-- All component colors are derived consistently so each theme feels coherent.
local function clamp(value)
    value = tonumber(value) or 0
    return math.max(0, math.min(1, value))
end

local function alphaOf(color, fallback)
    return type(color) == "table" and color[4] ~= nil and color[4] or fallback or 1
end

local function mixColor(first, second, secondWeight, alpha)
    local weight = clamp(secondWeight)
    return {
        (first[1] or 0) * (1 - weight) + (second[1] or 0) * weight,
        (first[2] or 0) * (1 - weight) + (second[2] or 0) * weight,
        (first[3] or 0) * (1 - weight) + (second[3] or 0) * weight,
        alpha or alphaOf(first, 1),
    }
end

local function luminance(color)
    return (color[1] or 0) * 0.2126 + (color[2] or 0) * 0.7152 + (color[3] or 0) * 0.0722
end

-- Text selection in EditControls needs a distinct surface in every theme.
-- Derive it from the active background and accent so light and dark palettes
-- get a visible, matching highlight instead of ESO's default selection color.
local function buildEditSelectionColor(background, accent, text)
    local selection = mixColor(background, accent, 0.38, 1)
    local difference = math.max(
        math.abs(selection[1] - background[1]),
        math.abs(selection[2] - background[2]),
        math.abs(selection[3] - background[3]))
    if difference < 0.16 then
        -- Subtle custom accents can sit too close to their background.
        -- Bring in a small amount of the theme's text tone to keep the
        -- highlight readable while preserving the same color family.
        selection = mixColor(selection, text, 0.24, 1)
    end
    return selection
end

local THEME_SEEDS = {
    -- Midnight Slate: balanced charcoal-slate with a subtle cool cast.
    -- Softer and less blue than the previous pass; no teal, green or brown states.
    dark = {
        background = {0.047, 0.067, 0.094, 0.96}, -- #0C1118
        accent = {0.580, 0.650, 0.820, 1},         -- muted steel-lavender #94A6D1
        text = {0.880, 0.910, 0.940, 1},           -- original crisp title #E0E8F0
        muted = {0.670, 0.720, 0.780, 1},          -- cool slate secondary text
        alert = {0.875, 0.435, 0.420, 1},          -- restrained coral alert
        headerColor = {0.090, 0.120, 0.160, 0.98}, -- original blue-gray header #171F29
        paletteOverrides = {
            backgroundEdge = {0.205, 0.245, 0.300, 0.95},
            headerEdge = {0.245, 0.290, 0.355, 0.92},
            row = {0.071, 0.094, 0.129, 0.90},
            rowEdge = {0.175, 0.215, 0.275, 0.88},
            activeMark = {0.580, 0.650, 0.820, 1},
            activeText = {0.880, 0.910, 0.940, 1},
            activeRow = {0.125, 0.157, 0.220, 0.97},
            activeEdge = {0.390, 0.465, 0.600, 1},
            hoverText = {0.930, 0.945, 0.965, 1},
            hoverRow = {0.100, 0.130, 0.175, 0.96},
            hoverEdge = {0.310, 0.375, 0.475, 0.96},
            section = {0.735, 0.785, 0.865, 1},
            divider = {0.390, 0.455, 0.540, 0.54},
        },
    },
    -- Pearl Dawn: cool off-white, dark slate text and desaturated steel-blue.
    light = {
        background = {0.945, 0.957, 0.973, 0.985},
        accent = {0.32, 0.49, 0.64, 1},
        text = {0.20, 0.26, 0.34, 1},
        muted = {0.365, 0.416, 0.478, 1},
        alert = {0.71, 0.29, 0.33, 1},
    },
    -- Midnight Rose: restored from the original Pink-Dark look in v1.1.0.
    -- Deep plum surfaces, vivid hot-pink selection and soft blush text.
    pinkDark = {
        background = {0.075, 0.035, 0.065, 0.96}, -- #13090F
        accent = {1.000, 0.400, 0.700, 1},         -- #FF66B3
        text = {0.960, 0.880, 0.930, 1},           -- original soft blush
        muted = {0.850, 0.730, 0.810, 1},          -- original zone-label tone
        alert = {1.000, 0.580, 0.720, 1},          -- rose alert
        headerMix = 0.11,
        rowAccentMix = 0.08,
        rowAlpha = 0.90,
        activeMix = 0.19,
        hoverMix = 0.27,
        activeTextMix = 0.30,
        sectionSource = "muted",
        sectionMix = 0.40,
        activeEdgeMix = 0.78,
        hoverEdgeMix = 0.92,
        rowEdgeSource = "accent",
        rowEdgeMix = 0.35,
    },
    -- Strawberry Milk: restore the original 1.1 button treatment, not just its backdrop.
    -- Rows and tabs are softly pink-tinted; borders and selected states use matching rose.
    pinkLight = {
        background = {0.988, 0.929, 0.953, 0.98}, -- original #FCEEF3
        accent = {0.780, 0.250, 0.480, 1},         -- berry #C73F7A
        text = {0.310, 0.220, 0.270, 1},           -- original deep rose typography
        muted = {0.390, 0.270, 0.330, 1},          -- readable rose-plum labels
        alert = {0.620, 0.220, 0.350, 1},          -- original red-berry status tone
        paletteOverrides = {
            backgroundEdge = {0.720, 0.490, 0.600, 1},
            header = {0.953, 0.812, 0.871, 1},       -- #F3CFDE
            headerEdge = {0.800, 0.510, 0.650, 1},
            title = {0.360, 0.200, 0.280, 1},
            divider = {0.720, 0.480, 0.590, 0.62},
            section = {0.390, 0.250, 0.310, 1},
            row = {1.000, 0.965, 0.978, 1},          -- #FFF6F9: softly pink, not neutral white
            rowEdge = {0.820, 0.620, 0.710, 1},
            activeMark = {0.780, 0.250, 0.480, 1},
            activeText = {0.430, 0.200, 0.310, 1},
            activeRow = {0.970, 0.820, 0.890, 1},
            activeEdge = {0.780, 0.390, 0.570, 1},
            hoverText = {0.430, 0.170, 0.290, 1},
            hoverRow = {0.980, 0.870, 0.920, 1},
            hoverEdge = {0.780, 0.400, 0.580, 1},
            zoneText = {0.390, 0.270, 0.330, 1},
            playerText = {0.390, 0.270, 0.330, 1},
            healText = {0.460, 0.280, 0.370, 1},
            footerDivider = {0.720, 0.480, 0.590, 0.78},
            clearText = {0.620, 0.220, 0.350, 1},
            clearHoverText = {0.500, 0.150, 0.280, 1},
            clearPressedText = {0.420, 0.120, 0.230, 1},
            missingText = {0.620, 0.200, 0.340, 1},
            offlineText = {0.560, 0.170, 0.300, 1},
        },
    },
    -- Aldmeri Gold: charcoal-olive with antique gold, not bright yellow.
    dominionYellow = {
        background = {0.090, 0.084, 0.055, 0.97},
        accent = {0.77, 0.64, 0.37, 1},
        text = {0.94, 0.91, 0.82, 1},
        muted = {0.72, 0.67, 0.54, 1},
        alert = {0.86, 0.46, 0.37, 1},
    },
    -- Daggerfall Blue: deep navy with a calm sky-blue accent.
    covenantBlue = {
        background = {0.055, 0.090, 0.145, 0.97},
        accent = {0.40, 0.65, 0.82, 1},
        text = {0.89, 0.93, 0.97, 1},
        muted = {0.65, 0.73, 0.82, 1},
        alert = {0.85, 0.47, 0.42, 1},
    },
    -- Ebonheart Red: volcanic burgundy with ember red and a warm, separate alert.
    pactRed = {
        background = {0.105, 0.067, 0.075, 0.97},
        accent = {0.79, 0.39, 0.38, 1},
        text = {0.95, 0.89, 0.87, 1},
        muted = {0.72, 0.61, 0.61, 1},
        alert = {0.85, 0.63, 0.39, 1},
    },
}

-- Contrast calculations use the WCAG sRGB relative-luminance formula.
-- Status labels can appear over the normal, selected and hovered row surfaces,
-- so validate the complete set rather than checking only the panel backdrop.
local function linearizeSrgbChannel(channel)
    channel = clamp(channel)
    if channel <= 0.04045 then return channel / 12.92 end
    return ((channel + 0.055) / 1.055) ^ 2.4
end

local function relativeLuminance(color)
    return linearizeSrgbChannel(color[1] or 0) * 0.2126
        + linearizeSrgbChannel(color[2] or 0) * 0.7152
        + linearizeSrgbChannel(color[3] or 0) * 0.0722
end

local function contrastRatio(first, second)
    local firstLuminance = relativeLuminance(first)
    local secondLuminance = relativeLuminance(second)
    local lighter = math.max(firstLuminance, secondLuminance)
    local darker = math.min(firstLuminance, secondLuminance)
    return (lighter + 0.05) / (darker + 0.05)
end

local function compositeSurface(surface, background)
    local alpha = clamp(alphaOf(surface, 1))
    return {
        (surface[1] or 0) * alpha + (background[1] or 0) * (1 - alpha),
        (surface[2] or 0) * alpha + (background[2] or 0) * (1 - alpha),
        (surface[3] or 0) * alpha + (background[3] or 0) * (1 - alpha),
        1,
    }
end

local function getPaletteTextSurfaces(palette)
    local background = palette.background
    return {
        background,
        compositeSurface(palette.header, background),
        compositeSurface(palette.row, background),
        compositeSurface(palette.activeRow, background),
        compositeSurface(palette.hoverRow, background),
    }
end

local function ensureTextContrast(color, surfaces, isLight)
    if type(color) ~= "table" then return color end
    local opaqueColor = {clamp(color[1]), clamp(color[2]), clamp(color[3]), 1}
    local function passes(candidate)
        for _, surface in ipairs(surfaces) do
            if contrastRatio(candidate, surface) < 4.5 then return false end
        end
        return true
    end

    if passes(opaqueColor) then return opaqueColor end

    -- Move only as far as necessary toward the theme-appropriate neutral.
    -- Light themes darken their status text; dark themes lighten it.
    local target = isLight and {0, 0, 0, 1} or {1, 1, 1, 1}
    for step = 1, 100 do
        local candidate = mixColor(opaqueColor, target, step / 100, 1)
        if passes(candidate) then return candidate end
    end
    return target
end

local function applyStatusTextContrast(palette)
    local surfaces = getPaletteTextSurfaces(palette)
    -- Use the same light/dark classification as buildPalette and the custom
    -- palette resolver. The typography resolver works in authored sRGB space;
    -- comparing its 0.52 threshold to linearized WCAG luminance misclassified
    -- medium-light custom backgrounds and forced their status text to white.
    local isLight = palette.typography == "light"
    for _, key in ipairs({
        "clearText", "clearHoverText", "clearPressedText",
        "missingText", "offlineText",
    }) do
        palette[key] = ensureTextContrast(palette[key], surfaces, isLight)
    end
    return palette
end

local function buildPalette(seed)
    local background = seed.background
    local accent = seed.accent
    local text = seed.text
    local muted = seed.muted
    local alert = seed.alert
    local isLight = luminance(background) >= 0.52
    local white = {1, 1, 1, 1}

    -- A theme still has only five semantic seed colors. These small, internal
    -- mix controls tune the generated surfaces to preserve each design's identity.
    local headerSource = seed.headerSource == "muted" and muted or accent
    local headerWeight = seed.headerMix or (isLight and 0.045 or 0.105)
    local header = seed.headerColor or
        mixColor(background, headerSource, headerWeight, isLight and 1 or 0.99)

    local row
    if seed.rowAccentMix then
        row = mixColor(background, accent, seed.rowAccentMix, seed.rowAlpha or 0.91)
    else
        row = mixColor(background, white, seed.rowMix or (isLight and 0.52 or 0.075),
            seed.rowAlpha or (isLight and 1 or 0.91))
    end

    local backgroundEdge = mixColor(background, muted,
        seed.backgroundEdgeMix or (isLight and 0.48 or 0.43), 0.96)
    local headerEdge = mixColor(header, accent, seed.headerEdgeMix or 0.34, 0.92)
    local rowEdgeSource = seed.rowEdgeSource == "accent" and accent or muted
    local rowEdge = mixColor(row, rowEdgeSource,
        seed.rowEdgeMix or (isLight and 0.40 or 0.31), 0.88)
    local divider = mixColor(background, muted, isLight and 0.46 or 0.40,
        isLight and 0.62 or (seed.dividerAlpha or 0.54))

    local activeRow = mixColor(background, accent,
        seed.activeMix or (isLight and 0.12 or 0.15), isLight and 1 or 0.96)
    local hoverRow = mixColor(background, accent,
        seed.hoverMix or (isLight and 0.07 or 0.085), isLight and 1 or 0.95)
    local activeEdge = mixColor(background, accent, seed.activeEdgeMix or 0.72, 1)
    local hoverEdge = mixColor(background, accent, seed.hoverEdgeMix or 0.48, 0.96)

    local section
    if seed.sectionSource == "muted" then
        section = mixColor(muted, accent, seed.sectionMix or 0.30, 1)
    else
        section = mixColor(text, accent, 0.085, 1)
    end
    local activeText = seed.activeTextMix and mixColor(text, accent, seed.activeTextMix, 1) or text
    local hoverText = seed.hoverTextMix and mixColor(text, accent, seed.hoverTextMix, 1) or text

    -- Status text must move toward the opposite neutral of the surface.
    -- Choosing the neutral from alert brightness made light-theme warnings
    -- lighter and therefore less readable on pale rows.
    local alertTarget = isLight and {0.08, 0.08, 0.09, 1} or white

    local palette = {
        typography = isLight and "light" or "dark",
        background = background,
        backgroundEdge = backgroundEdge,
        header = header,
        headerEdge = headerEdge,
        accent = accent,
        title = text,
        divider = divider,
        footerDivider = muted, -- legacy alias; the UI uses zoneText for this rule.
        section = section,
        row = row,
        rowEdge = rowEdge,
        activeMark = accent,
        activeText = activeText,
        activeRow = activeRow,
        activeEdge = activeEdge,
        text = text,
        hoverText = hoverText,
        hoverRow = hoverRow,
        hoverEdge = hoverEdge,
        zoneText = muted,
        playerText = muted,
        healText = muted, -- legacy compatibility token; not exposed as an editor control.
        clearText = alert,
        clearHoverText = mixColor(alert, alertTarget, 0.13, 1),
        clearPressedText = mixColor(alert, alertTarget, 0.23, 1),
        missingText = alert,
        offlineText = mixColor(alert, alertTarget, 0.055, 1),
    }

    -- Preserve distinctive legacy component treatments where they are essential
    -- to a theme's identity (e.g. the pink-tinted Strawberry Milk buttons).
    for key, color in pairs(seed.paletteOverrides or {}) do
        palette[key] = color
    end
    palette.editSelection = buildEditSelectionColor(background, accent, text)
    return applyStatusTextContrast(palette)
end

local THEME_PALETTES = {}
for themeName, seed in pairs(THEME_SEEDS) do
    THEME_PALETTES[themeName] = buildPalette(seed)
end

local function getWorkingSV()
    return TP.ThemeDraft or TP.SV
end

function Themes:GetCustomThemeById(themeId)
    local sv = getWorkingSV()
    if not sv or type(sv.customThemes) ~= "table" or themeId == nil then return nil end
    local wantedId = tostring(themeId)
    for _, preset in ipairs(sv.customThemes) do
        if preset and preset.id ~= nil and tostring(preset.id) == wantedId then
            return preset
        end
    end
    return nil
end

local function findSelectedCustomTheme()
    local sv = getWorkingSV()
    if not sv or sv.selectedCustomTheme == nil then return nil end
    return Themes:GetCustomThemeById(sv.selectedCustomTheme)
end

function Themes:GetBuiltInPalette(theme)
    return THEME_PALETTES[theme] or THEME_PALETTES.dark
end

local function copyColor(color)
    if type(color) ~= "table" then return color end
    return {color[1], color[2], color[3], color[4]}
end

local function getPaletteFromColors(colors)
    local palette = {}
    for key, fallback in pairs(THEME_PALETTES.dark) do
        if key ~= "typography" then
            local customColor = colors and colors[key]
            if key == "footerDivider" and type(customColor) ~= "table" then
                -- Legacy custom themes may not contain the dedicated footer color.
                -- Reuse their neutral divider, boost its visibility, and never use
                -- the unrelated title accent as a separator color.
                local neutralDivider = colors and colors.divider
                if type(neutralDivider) == "table" then
                    customColor = {
                        neutralDivider[1] or fallback[1],
                        neutralDivider[2] or fallback[2],
                        neutralDivider[3] or fallback[3],
                        math.max(neutralDivider[4] or 1, 0.86),
                    }
                end
            end
            -- Never expose built-in palette arrays through a custom palette.
            -- The custom palette cache is refreshed in-place so controls can
            -- retain stable references; sharing a fallback array here would let
            -- a custom-theme edit mutate the built-in theme itself.
            palette[key] = copyColor(type(customColor) == "table" and customColor or fallback)
        end
    end

    local background = palette.background
    local luminance = (background[1] or 0) * 0.2126
        + (background[2] or 0) * 0.7152
        + (background[3] or 0) * 0.0722
    palette.typography = luminance >= 0.52 and "light" or "dark"
    -- Recompute from the saved colors for every custom theme, regardless of
    -- whether its background calls for light or dark typography.
    palette.editSelection = buildEditSelectionColor(
        palette.background, palette.accent, palette.text)
    return applyStatusTextContrast(palette)
end

local cachedCustomPaletteColors
local cachedCustomPalette
local customPaletteCacheDirty = true

function Themes:InvalidateCustomPaletteCache()
    customPaletteCacheDirty = true
end

local function refreshCachedPalette(target, source)
    -- Keep the palette and its color arrays stable because menu/row controls
    -- may retain references to either one for later hover handlers.
    for key in pairs(target) do
        if source[key] == nil then target[key] = nil end
    end
    for key, value in pairs(source) do
        local current = target[key]
        if type(value) == "table" and type(current) == "table" then
            for component = 1, 4 do
                current[component] = value[component]
            end
        else
            target[key] = value
        end
    end
end

function Themes:GetPalette()
    local sv = TP.ThemeDraft or TP.SV
    local theme = sv and sv.theme or "dark"
    if theme == "custom" then
        local preset = findSelectedCustomTheme()
        local colors = preset and preset.colors
        if type(colors) == "table" then
            if cachedCustomPaletteColors ~= colors then
                cachedCustomPaletteColors = colors
                customPaletteCacheDirty = true
            end
            if customPaletteCacheDirty or not cachedCustomPalette then
                local resolved = getPaletteFromColors(colors)
                if cachedCustomPalette then
                    refreshCachedPalette(cachedCustomPalette, resolved)
                else
                    cachedCustomPalette = resolved
                end
                customPaletteCacheDirty = false
            end
            return cachedCustomPalette
        end
    end
    return self:GetBuiltInPalette(theme)
end

function Themes:GetThemedFont(fontName, size)
    local palette = self:GetPalette()
    if palette.typography == "light" and fontName == "BOLD_FONT" then
        -- ESO's BOLD_FONT face is visually too heavy on pale surfaces.
        -- Resolve from palette brightness so copied/custom Light themes stay crisp.
        fontName = "MEDIUM_FONT"
    end
    -- Deliberately omit ESO's soft-shadow font flags in every theme.
    return string.format("$(%s)|%d", fontName, size)
end

local PLAIN_THEMED_FONTS = {
    ZoFontWinH4 = "$(MEDIUM_FONT)|16",
    ZoFontGameSmall = "$(MEDIUM_FONT)|12",
    ZoFontGame = "$(MEDIUM_FONT)|14",
}

function Themes:GetPlainThemedFont(fontName)
    return PLAIN_THEMED_FONTS[fontName] or fontName
end

-- Shared by the main window and custom-assignment dialogs.
TP.GetThemedFont = function(fontName, size)
    return Themes:GetThemedFont(fontName, size)
end
TP.GetPlainThemedFont = function(fontName)
    return Themes:GetPlainThemedFont(fontName)
end

-- Quick customization helpers use the same semantic roles as built-in designs.
-- Individual values remain available only as deliberate expert overrides.

function Themes:ApplyAccentColor(colors, red, green, blue)
    if type(colors) ~= "table" then return end
    local palette = getPaletteFromColors(colors)
    local accent = {clamp(red), clamp(green), clamp(blue), alphaOf(palette.accent, 1)}
    colors.accent = accent
    colors.activeMark = {accent[1], accent[2], accent[3], 1}
    -- Keep all labels readable; selection is carried by the tinted surface and edge.
    colors.activeText = palette.text
    colors.activeRow = mixColor(palette.background, accent, 0.14, alphaOf(palette.activeRow, 1))
    colors.activeEdge = mixColor(palette.background, accent, 0.72, alphaOf(palette.activeEdge, 1))
    colors.hoverText = palette.text
    colors.hoverEdge = mixColor(palette.background, accent, 0.48, alphaOf(palette.hoverEdge, 1))
    colors.hoverRow = mixColor(palette.background, accent, 0.075, alphaOf(palette.hoverRow, 1))
end


-- Keep primary text and its state variants in one semantic color family.
-- Navigation tabs deliberately use `text` directly; this helper derives the
-- selected/hovered assignment text from the same base for row states.
function Themes:ApplyPrimaryTextColor(colors, red, green, blue, alpha)
    if type(colors) ~= "table" then return end
    local primary = {clamp(red), clamp(green), clamp(blue), alpha == nil and 1 or clamp(alpha)}
    colors.text = primary
    colors.title = primary
    colors.section = mixColor(primary, colors.accent or THEME_PALETTES.dark.accent, 0.085, 1)
    local background = colors.background or THEME_PALETTES.dark.background
    local secondary = mixColor(primary, background, 0.22, 1)
    colors.zoneText = secondary
    colors.playerText = secondary
    colors.healText = secondary -- retained for old saved palettes, not a separate design role.
    colors.activeText = primary
    colors.hoverText = primary
end

-- A single alert color controls destructive actions and player status warnings.
-- Hover/pressed variants are derived subtly; the two player alerts stay legible
-- and visually related instead of drifting into unrelated reds/pinks.
function Themes:ApplyAlertColor(colors, red, green, blue, alpha)
    if type(colors) ~= "table" then return end
    local alert = {clamp(red), clamp(green), clamp(blue), alpha == nil and 1 or clamp(alpha)}
    local luminance = alert[1] * 0.2126 + alert[2] * 0.7152 + alert[3] * 0.0722
    local target = luminance >= 0.52 and {0, 0, 0, 1} or {1, 1, 1, 1}
    colors.clearText = alert
    colors.clearHoverText = mixColor(alert, target, 0.14, 1)
    colors.clearPressedText = mixColor(alert, target, 0.24, 1)
    colors.missingText = {alert[1], alert[2], alert[3], 1}
    colors.offlineText = mixColor(alert, target, 0.08, 1)
end

function Themes:ApplySurfaceColor(colors, red, green, blue)
    if type(colors) ~= "table" then return end
    local current = getPaletteFromColors(colors)
    local surface = {clamp(red), clamp(green), clamp(blue), alphaOf(current.background, 1)}
    local isLight = luminance(surface) >= 0.52
    local accent = colors.accent or current.accent
    local muted = colors.playerText or current.playerText
    local white = {1, 1, 1, 1}

    colors.background = surface
    colors.header = mixColor(surface, accent, isLight and 0.045 or 0.105, alphaOf(current.header, 1))
    colors.row = mixColor(surface, white, isLight and 0.52 or 0.075, alphaOf(current.row, 1))
    colors.backgroundEdge = mixColor(surface, muted, isLight and 0.48 or 0.43, alphaOf(current.backgroundEdge, 0.96))
    colors.headerEdge = mixColor(colors.header, accent, 0.34, alphaOf(current.headerEdge, 0.92))
    colors.rowEdge = mixColor(colors.row, muted, isLight and 0.40 or 0.31, alphaOf(current.rowEdge, 0.88))
    colors.divider = mixColor(surface, muted, isLight and 0.46 or 0.40, alphaOf(current.divider, isLight and 0.62 or 0.54))

    -- If the surface crosses from light to dark (or vice versa), select the
    -- matching neutral typography family. Accent and alert identities remain intact.
    local reference = THEME_PALETTES[isLight and "light" or "dark"]
    for _, key in ipairs({"title", "section", "text", "zoneText", "playerText", "healText"}) do
        local source = reference[key]
        if source then colors[key] = {source[1], source[2], source[3], alphaOf(current[key], source[4])} end
    end

    self:ApplyAccentColor(colors, accent[1], accent[2], accent[3])
end
