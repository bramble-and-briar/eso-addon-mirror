local minimap = GeurtsESOBeast.minimap
minimap.frame = {}
local frame = minimap.frame
local atlas = "/GeurtsESOBeastMinimap/MatrixPanel.dds"
local cutouts = "/GeurtsESOBeastMinimap/MapCornerCutouts.dds"

local function CreateTexture(parent, path, color, layer, level)
    local texture = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    texture:SetTexture(path)
    texture:SetColor(unpack(color))
    texture:SetDrawLayer(layer)
    texture:SetDrawLevel(level)
    texture:SetMouseEnabled(false)
    return texture
end

local function SlicePanel(parent, radius, color, layer, level, outline)
    local anchors = {
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {TOPLEFT, TOPLEFT, TOPRIGHT, TOPRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
        {BOTTOMLEFT, BOTTOMLEFT, BOTTOMRIGHT, BOTTOMRIGHT},
    }
    local offsets, pixels = {0, radius, -radius, 0}, {8, 24, 40, 56}
    local shift = outline and 64 or 0
    for y = 1, 3 do
        for x = 1, 3 do
            if not outline or x ~= 2 or y ~= 2 then
                local texture = CreateTexture(parent, atlas, color, layer, level)
                texture:SetTextureCoords((pixels[x] + shift) / 128, (pixels[x + 1] + shift) / 128,
                    pixels[y] / 64, pixels[y + 1] / 64)
                texture:SetAnchor(TOPLEFT, parent, anchors[y][x], offsets[x], offsets[y])
                texture:SetAnchor(BOTTOMRIGHT, parent, anchors[y + 1][x + 1], offsets[x + 1], offsets[y + 1])
            end
        end
    end
end

function frame.CreatePanel(parent, radius, fill, border)
    SlicePanel(parent, radius, fill, DL_BACKGROUND, 0, false)
    local outline = {border[1], border[2], border[3], border[4] * 0.76}
    SlicePanel(parent, radius, outline, DL_BACKGROUND, 1, true)
end

function frame.RoundMap(parent, radius, panelColor, border)
    local fill = {panelColor[1], panelColor[2], panelColor[3], 1}
    for _, corner in ipairs({
        {TOPLEFT, 0, 0}, {TOPRIGHT, 0.5, 0}, {BOTTOMLEFT, 0, 0.5}, {BOTTOMRIGHT, 0.5, 0.5},
    }) do
        local point, u, v = unpack(corner)
        local texture = CreateTexture(parent, cutouts, fill, DL_CONTROLS, 18)
        texture:SetDimensions(radius, radius)
        texture:SetTextureCoords(u, u + 0.5, v, v + 0.5)
        texture:SetAnchor(point, parent, point, 0, 0)
    end
    SlicePanel(parent, radius, border, DL_CONTROLS, 19, true)
end
