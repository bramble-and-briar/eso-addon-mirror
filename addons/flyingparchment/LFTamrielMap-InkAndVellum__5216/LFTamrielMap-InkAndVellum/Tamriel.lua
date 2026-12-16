-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local ADDON = "LFTamrielMap-InkAndVellum"
local MAP = 27
local TILE_COUNT = 16
local LABEL_FONT_SIZE = 32
local ASSETS = ADDON .. "/art/labels/"
local FONT_CHARACTERS = " ¡¢£¤¥¦§¨©ª«¬­®¯°±²³´µ¶·¸¹º»¼½¾¿ÀÁÂÃÄÅÆÇÈÉÊËÌÍÎÏÐÑÒÓÔÕÖ×ØÙÚÛÜÝÞßàáâãäåæçèéêëìíîïðñòóôõö÷øùúûüýþÿĀāĂăĄąĆćČčĎďĐđĒēĖėĘęĚěĞğĢģĪīĮįİıĶķĹĺĻļĽľŁłŃńŅņŇňŌōŐőŒœŔŕŖŗŘřŚśŞşŠšŢţŤťŪūŮůŰűŲųŴŵŶŷŸŹźŻżŽžſƒȘșȚțˆˇˉ˘˙˚˛˜˝̦;μẀẁẂẃẄẅỲỳ–—‘’‚“”„†‡•…‰‹›⁄€™⅓⅔⅛⅜⅝⅞∕∙☜☞ﬀﬁﬂﬃﬄﬅ"
local DEFAULT_WIDTH = 0.135

local function matchesLayout(tiles)
    if not tiles then return false end
    local cols, rows = GetMapNumTilesForMapId(MAP)
    if cols ~= 4 or rows ~= 4 then return false end
    for i = 1, TILE_COUNT do
        local original = GetMapTileTextureForMapId(MAP, i)
        if not tiles:GetActiveObject(i) or not original or
           original:lower():gsub("^/", "") ~= ("art/maps/tamriel/tamriel_%d.dds"):format(i-1) then
            return false
        end
    end
    return true
end

local labels = {}
local lastWidth, lastHeight
local labelCount = 0

local function clearLabels()
    for i = 1, labelCount do
        local entry = labels[i]
        entry.ink:SetHidden(true)
        if entry.patch then entry.patch:SetHidden(true) end
    end
    labelCount = 0
    lastWidth, lastHeight = nil, nil
end

local function placeName(entry, x, y, width)
    entry.x, entry.y = x, y
    entry.anchor, entry.align = CENTER, TEXT_ALIGN_CENTER
    entry.width = width > 0 and width or DEFAULT_WIDTH

    -- Native label anchors on the 2048px sheet identify the zones across
    -- locales. The engraved sea name occupies x=161..324 and y=1043..1107.
    local px, py = x * 2048, y * 2048
    entry.telvanni = math.abs(px - 1790) < 12 and math.abs(py - 879) < 12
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

local function createControl(kind, level)
    local control = WINDOW_MANAGER:CreateControl(nil, ZO_WorldMapContainer, kind)
    control:SetPixelRoundingEnabled(false)
    control:SetMouseEnabled(false)
    control:SetDrawLayer(DL_BACKGROUND)
    control:SetDrawLevel(level)
    return control
end

local function createLabel()
    local ink = createControl(CT_LABEL, 4)
    local patch
    if FONT_CHARACTERS then
        ink:SetColor(60/255, 39/255, 27/255, 1)
        patch = createControl(CT_TEXTURE, 3)
        patch:SetTexture(ASSETS .. "label-highlight.dds")
        patch:SetColor(241/255, 225/255, 193/255, 1)
    else
        local face = ZoGetOfficialGameLanguage() == OFFICIAL_LANGUAGE_JAPANESE and "$(CHAT_FONT)" or "$(ANTIQUE_FONT)"
        ink:SetFont(("%s|%d"):format(face, LABEL_FONT_SIZE))
        ink:SetColor(0.25, 0.18, 0.11, 1)
    end
    return {ink = ink, patch = patch}
end

local function vellumFont(text)
    for character in text:gmatch("[\194-\244][\128-\191]*") do
        if not FONT_CHARACTERS:find(character, 1, true) then return "$(CHAT_FONT)" end
    end
    return ASSETS .. "InkAndVellum-Regular.slug"
end

local function measureName(entry, text)
    local ink = entry.ink
    ink:SetFont(("%s|%d|outline"):format(vellumFont(text), LABEL_FONT_SIZE))
    ink:SetStyleColor(60/255, 39/255, 27/255, 0.65)
    ink:SetScale(1)
    ink:SetWidth(2048)
    -- Keep words intact in the narrower island and province labels where possible.
    entry.minWidth = 0
    for word in text:gmatch("%S+") do
        ink:SetText(word)
        entry.minWidth = math.max(entry.minWidth, ink:GetTextWidth() + 4)
    end
    ink:SetText(text)
    entry.textWidth, entry.textHeight = ink:GetTextWidth(), ink:GetTextHeight()
    if entry.anchor == TOP or entry.anchor == LEFT then
        -- Give Galen and Stros M'Kai room to avoid wrapping into High Isle and Hew's Bane.
        entry.minWidth = math.max(entry.minWidth, math.min(entry.textWidth + 4, 5.5 * LABEL_FONT_SIZE))
    end
end

local function readLabels()
    for blob = 1, GetNumMapBlobs() do
        local name, x, y, width, scale = GetMapBlobNameInfo(blob)
        if name and name ~= "" then
            labelCount = labelCount + 1
            local entry = labels[labelCount] or createLabel()
            labels[labelCount] = entry
            placeName(entry, x, y, width)
            entry.scale = scale
            local text = zo_strformat(SI_ZONE_NAME, name)
            entry.ink:SetHorizontalAlignment(entry.align)
            if entry.patch then
                measureName(entry, text)
                entry.patch:SetHidden(false)
            else
                entry.ink:SetText(text)
            end
            entry.ink:SetHidden(false)
        end
    end
end

local function layoutVellum(entry, x, y, width, scale)
    local ink, patch = entry.ink, entry.patch
    local labelWidth = math.max(entry.width * width / scale, math.min(entry.minWidth, DEFAULT_WIDTH * width / scale))
    ink:SetWidth(labelWidth)
    -- Only wrapped names need a new measurement during zoom.
    local w, h = entry.textWidth, entry.textHeight
    if w + 4 > labelWidth then
        ink:SetScale(1)
        w, h = ink:GetTextWidth(), ink:GetTextHeight()
    end
    if entry.telvanni then
        -- Leave room for Bal Foyen (x=1636) without pushing a long translation off the map.
        local left = 1636/2048 * width + 2.7 * LABEL_FONT_SIZE * scale
        x = math.min(math.max(x, left + w * scale / 2), width - (w / 2 + 8) * scale)
    end
    local pad = 8 * scale
    local extra = 0.36 * LABEL_FONT_SIZE * scale
    patch:SetDimensions(w * scale + 2 * pad, h * scale + extra)
    -- The island labels grow rightwards or downwards from their anchors.
    local patchX = entry.anchor == LEFT and x - pad or x
    local patchY = entry.anchor == TOP and y - extra / 2 or y
    patch:ClearAnchors()
    patch:SetAnchor(entry.anchor, ZO_WorldMapContainer, TOPLEFT, patchX, patchY - 0.05 * LABEL_FONT_SIZE * scale)
    return x
end

local function updateLabels()
    if ZO_WorldMapContainer:IsHidden() then return end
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
        -- Keep one font raster and scale it continuously as the map moves.
        local size = zo_clamp(11 + width * entry.scale / 175, 15, LABEL_FONT_SIZE)
        local scale = size / LABEL_FONT_SIZE
        -- ESO measures wrapping in the control's unscaled coordinates.
        local x, y = entry.x * width, entry.y * height
        if entry.patch then
            x = layoutVellum(entry, x, y, width, scale)
        else
            entry.ink:SetWidth(entry.width * width / scale)
        end
        entry.ink:SetScale(scale)
        entry.ink:ClearAnchors()
        entry.ink:SetAnchor(entry.anchor, ZO_WorldMapContainer, TOPLEFT, x, y)
    end
end

local function initializeMap(manager)
    local pool = manager.blobNameLabelControlPool
    local supported
    local suppressed = {}
    local function syncStockLabel(label)
        if supported then
            -- The container can be hidden while ESO prepares the next map.
            if not label:IsControlHidden() then
                label:SetHidden(true)
                suppressed[label] = true
            end
        elseif suppressed[label] then
            label:SetHidden(false)
            suppressed[label] = nil
        end
    end

    local function setSupported(value)
        if supported == value then return end
        supported = value
        if not supported then clearLabels() end
        for _, label in pool:ActiveObjectIterator() do syncStockLabel(label) end
    end

    -- Cache both outcomes across zoom frames. A texture refresh can change
    -- the layout without changing the map ID, and blobs can reset separately.
    local function checkLayout(tiles)
        if GetCurrentMapId() ~= MAP then
            setSupported(nil)
        elseif tiles or supported == nil then
            setSupported(matchesLayout(tiles or WORLD_MAP_TILES_MANAGER))
        end
        return supported
    end

    SecurePostHook(ZO_WorldMapTiles_Manager, "UpdateTextures", function(tiles)
        if not checkLayout(tiles) then return end
        for i = 1, TILE_COUNT do
            tiles:GetActiveObject(i):SetTexture(("/%s/art/tamriel_%d.dds"):format(ADDON, i-1))
        end
        updateLabels()
    end)
    -- ESO reacquires labels during zoom fades and reuses them on other maps.
    SecurePostHook(pool, "AcquireObject", function(self, key)
        checkLayout()
        local label = self:GetActiveObject(key)
        if label then syncStockLabel(label) end
    end)
    SecurePostHook(manager, "ResetBlobs", function()
        setSupported(nil)
    end)
    SecurePostHook(manager, "UpdateBlobs", function()
        if checkLayout() then updateLabels() end
    end)
    ZO_PostHookHandler(ZO_WorldMapContainer, "OnEffectivelyShown", function()
        if checkLayout() then updateLabels() end
    end)
end

local function initialize(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    initializeMap(WORLD_MAP_MANAGER)
    if WORLD_MAP_TILES_MANAGER and GetCurrentMapId() == MAP then
        WORLD_MAP_TILES_MANAGER:UpdateTextures()
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, initialize)
