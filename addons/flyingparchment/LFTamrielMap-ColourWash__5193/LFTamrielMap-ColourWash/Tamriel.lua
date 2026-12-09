-- SPDX-License-Identifier: 0BSD
-- SPDX-FileCopyrightText: 2026 flyingparchment

local ADDON = "LFTamrielMap-ColourWash"
local MAP = 27
local TILE_COUNT = 16
local LABEL_FONT_SIZE = 32

local function apply(manager)
    if GetCurrentMapId() ~= MAP then return end
    local cols, rows = GetMapNumTilesForMapId(MAP)
    if cols ~= 4 or rows ~= 4 then return end
    for i = 1, TILE_COUNT do
        local original = GetMapTileTextureForMapId(MAP, i)
        if not original or original:lower():gsub("^/", "") ~= ("art/maps/tamriel/tamriel_%d.dds"):format(i-1) then
            return
        end
    end
    for i = 1, TILE_COUNT do
        manager:GetActiveObject(i):SetTexture(("/%s/art/tamriel_%d.dds"):format(ADDON, i-1))
    end
end

local labels = {}
local lastWidth, lastHeight
local labelCount = 0

local function clearLabels()
    for i = 1, labelCount do
        labels[i].control:SetHidden(true)
    end
    labelCount = 0
    lastWidth, lastHeight = nil, nil
end

local function placeName(entry, x, y, width)
    entry.x, entry.y = x, y
    entry.anchor, entry.align = CENTER, TEXT_ALIGN_CENTER
    entry.width = width > 0 and width or 0.135

    -- Native label anchors on the 2048px sheet identify the islands across
    -- locales. The engraved sea name occupies x=161..324 and y=1043..1107.
    local px, py = x * 2048, y * 2048
    if math.abs(px - 145) < 12 and math.abs(py - 1115) < 12 then
        -- Galen and Y'ffelon: wrap downward into the space east of the island.
        entry.x, entry.y, entry.width = 191/2048, 1120/2048, 145/2048
        entry.anchor = TOP
    elseif math.abs(px - 327) < 12 and math.abs(py - 1073) < 12 then
        -- Stros M'Kai: grow east from the right edge of the inscription.
        entry.x, entry.width = 346/2048, 150/2048
        entry.anchor, entry.align = LEFT, TEXT_ALIGN_LEFT
    end
end

local function readLabels()
    local face = ZoGetOfficialGameLanguage() == OFFICIAL_LANGUAGE_JAPANESE and "$(CHAT_FONT)" or "$(ANTIQUE_FONT)"
    for blob = 1, GetNumMapBlobs() do
        local name, x, y, width, scale = GetMapBlobNameInfo(blob)
        if name and name ~= "" then
            labelCount = labelCount + 1
            local entry = labels[labelCount]
            if not entry then
                local control = WINDOW_MANAGER:CreateControl(nil, ZO_WorldMapContainer, CT_LABEL)
                control:SetFont(("%s|%d"):format(face, LABEL_FONT_SIZE))
                control:SetPixelRoundingEnabled(false)
                control:SetMouseEnabled(false)
                control:SetDrawLayer(DL_BACKGROUND)
                control:SetDrawLevel(4)
                control:SetColor(0.25, 0.18, 0.11, 1)
                entry = { control = control }
                labels[labelCount] = entry
            end
            placeName(entry, x, y, width)
            entry.scale = scale
            entry.control:SetText(zo_strformat(SI_ZONE_NAME, name))
            entry.control:SetHorizontalAlignment(entry.align)
            entry.control:SetHidden(false)
        end
    end
end

local function updateLabels()
    if GetCurrentMapId() ~= MAP then
        if lastWidth then clearLabels() end
        return
    end
    local width, height = ZO_WorldMap_GetMapDimensions()
    if not width or not height or width <= 0 or height <= 0 then return end
    if lastWidth == width and lastHeight == height then return end
    if not lastWidth then
        readLabels()
        if labelCount == 0 then return end
    end
    lastWidth, lastHeight = width, height
    for i = 1, labelCount do
        local entry = labels[i]
        local control = entry.control
        -- Keep one font raster and scale it continuously as the map moves.
        local size = zo_clamp(11 + width * entry.scale / 175, 15, LABEL_FONT_SIZE)
        local scale = size / LABEL_FONT_SIZE
        control:SetScale(scale)
        -- ESO measures wrapping in the control's unscaled coordinates.
        control:SetWidth(entry.width * width / scale)
        control:ClearAnchors()
        control:SetAnchor(entry.anchor, ZO_WorldMapContainer, TOPLEFT, entry.x * width, entry.y * height)
    end
end

local function initializeLabels(manager)
    local pool = manager.blobNameLabelControlPool
    -- ESO reacquires its own labels during zoom fades. Suppress just those
    -- controls, and restore them if the pool reuses them on another map.
    local suppressed = {}
    local function suppress(label)
        label:SetHidden(true)
        suppressed[label] = true
    end
    SecurePostHook(pool, "AcquireObject", function(self, key)
        local label = self:GetActiveObject(key)
        if label then
            if GetCurrentMapId() == MAP then
                suppress(label)
            elseif suppressed[label] then
                label:SetHidden(false)
                suppressed[label] = nil
            end
        end
    end)
    if GetCurrentMapId() == MAP then
        for _, label in pool:ActiveObjectIterator() do suppress(label) end
    end
    SecurePostHook(manager, "ResetBlobs", clearLabels)
    SecurePostHook(manager, "UpdateBlobs", updateLabels)
    updateLabels()
end

local function initialize(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    if WORLD_MAP_MANAGER and WORLD_MAP_MANAGER.blobNameLabelControlPool then
        initializeLabels(WORLD_MAP_MANAGER)
    else
        SecurePostHook(ZO_WorldMapManager, "InitializeBlobManagement", initializeLabels)
    end
    SecurePostHook(ZO_WorldMapTiles_Manager, "UpdateTextures", apply)
    if WORLD_MAP_TILES_MANAGER and GetCurrentMapId() == MAP then
        WORLD_MAP_TILES_MANAGER:UpdateTextures()
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, initialize)
