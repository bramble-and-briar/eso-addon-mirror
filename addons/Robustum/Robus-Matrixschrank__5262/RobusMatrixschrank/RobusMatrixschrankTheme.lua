local RMS = RobusMatrixschrank

RMS.Theme = {}

local Theme = RMS.Theme

-- ========================================
-- FARBEN
-- ========================================

Theme.colors = {
    background = {0, 0, 0, 0.95},
    black = {0, 0, 0, 1},
    white = {1, 1, 1, 1},
    silver = {0.75, 0.75, 0.75, 1},
    gray = {0.35, 0.35, 0.35, 1},
    red = {0.85, 0.05, 0.05, 1},
    green = {0.1, 0.85, 0.05, 1},
    transparent = {0, 0, 0, 0},
}

-- ========================================
-- SCHRIFTARTEN
-- ========================================

Theme.fonts = {
    title = "$(BOLD_FONT)|28|soft-shadow-thick",
    heading = "$(BOLD_FONT)|24|soft-shadow-thick",
    normal = "$(MEDIUM_FONT)|18|soft-shadow-thick",
    small = "$(MEDIUM_FONT)|14|soft-shadow-thick",
}

-- ========================================
-- GRAFIKORDNER
-- ========================================

Theme.texturePath = "RobusMatrixschrank/Textures/"

-- ========================================
-- FANTASY-GRAFIKEN
-- ========================================

Theme.textures = {

    matrixFrame = Theme.texturePath .. "MatrixFrame.dds",
    frame = Theme.texturePath .. "MatrixFrame.dds",

    frameTop = Theme.texturePath .. "FrameTop.dds",
    frameBottom = Theme.texturePath .. "FrameBottom.dds",
    frameLeft = Theme.texturePath .. "FrameLeft.dds",
    frameRight = Theme.texturePath .. "FrameRight.dds",

    background = Theme.texturePath .. "Background.dds",

    dragonLeft = Theme.texturePath .. "DragonLeft.dds",
    dragonRight = Theme.texturePath .. "DragonRight.dds",

}

-- ========================================
-- STANDARD-FENSTERGROESSE
-- ========================================

Theme.window = {

    width = 800,
    height = 800,
    minHeight = 800,
    movable = true,

}

-- ========================================
-- DYNAMISCHER FANTASY-RAHMEN
-- ========================================

Theme.frame = {

    topHeight = 250,
    bottomHeight = 250,
    sideWidth = 100,

}

-- ========================================
-- MATRIX-SPEICHERPLAETZE
-- ========================================

Theme.matrix = {

    columns = 2,
    cardWidth = 320,
    cardHeight = 145,
    cardSpacing = 15,

}

-- ========================================
-- EINHEITLICHE HINTERGRUNDGESTALTUNG
-- ========================================

function Theme.ApplyBackdrop(backdrop)

    backdrop:SetCenterColor(
        unpack(Theme.colors.background)
    )

    backdrop:SetEdgeColor(
        unpack(Theme.colors.transparent)
    )

end

-- ========================================
-- RMS THEME DATEIENDE
-- ========================================