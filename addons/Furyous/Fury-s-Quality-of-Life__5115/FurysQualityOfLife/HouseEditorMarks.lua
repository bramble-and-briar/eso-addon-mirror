-- Fury's Quality of Life - House editor, marks in the world (2026.12.23.01)
-- A ring on the floor around every picked item with its number above it, a gold ring around the
-- item the Item tab works on, and dashed rings that show where a layout would put things before
-- anything moves. Own textures (Art/HERing, HEDash, HENumbers). Nothing is built until the first
-- mark is asked for, and the small timer that turns the numbers toward you runs only while a
-- number shows.
--
-- Game facts used: a texture control with Create3DRenderSpace() is drawn in the world;
-- Set3DRenderSpaceOrigin takes WorldPositionToGuiRender3DPosition(x, y, z) (world cm in, meters
-- out); Set3DLocalDimensions is its size in meters; a pitch of 90 degrees lays it flat. Labels
-- cannot be drawn in the world, which is why the numbers are a picture (1 to 64, 8 by 8).

local QOL = FurysQualityOfLife
local HE = QOL.HE
local M = {}
HE.Marks = M

local NAME = QOL.name .. "HouseEditorMarks"
local ART = "FurysQualityOfLife/Art/"
local FILES = { ring = "HERing.dds", dash = "HEDash.dds", badge = "HENumbers.dds" }
local MOST = 64             -- numbers on the picture; more picked items get a ring only
local MOST_RINGS = 200
local FLAT = math.pi / 2

local root
local pools = { ring = {}, dash = {}, badge = {} }
local used = { ring = 0, dash = 0, badge = 0 }
local preview               -- the layout spots to show, or nil
local focus                 -- the Item tab's item, or nil
local ticking = false

local function Root()
    if root then return root end
    root = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    root:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    root:SetDimensions(1, 1)
    root:SetMouseEnabled(false)
    root:SetDrawTier(DT_LOW)
    root:Create3DRenderSpace()
    return root
end

local function Get(kind, i)
    local t = pools[kind][i]
    if not t then
        t = WINDOW_MANAGER:CreateControl(NAME .. kind .. i, Root(), CT_TEXTURE)
        t:SetTexture(ART .. FILES[kind])
        t:Create3DRenderSpace()
        t:Set3DRenderSpaceUsesDepthBuffer(kind ~= "badge")
        if kind ~= "badge" then t:Set3DRenderSpaceOrientation(FLAT, 0, 0) end
        pools[kind][i] = t
    end
    t:SetHidden(false)
    return t
end

local function Put(kind, x, y, z, size, color)
    used[kind] = used[kind] + 1
    local t = Get(kind, used[kind])
    t:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(zo_round(x), zo_round(y), zo_round(z)))
    t:Set3DLocalDimensions(size / 100, size / 100)
    if color then t:SetColor(color:UnpackRGBA()) end
    return t
end

local function Face()
    local heading = GetPlayerCameraHeading()
    for i = 1, used.badge do pools.badge[i]:Set3DRenderSpaceOrientation(0, heading, 0) end
end

local function Tick(on)
    if on == ticking then return end
    ticking = on
    if on then
        EVENT_MANAGER:RegisterForUpdate(NAME, 100, Face)
    else
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

-- The box of an item: middle x, bottom y, middle z, top y, widest side (cm).
local function Box(id)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureWorldBounds(id)
    if x2 - x1 < 1 and z2 - z1 < 1 then
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        return x, y, z, y + 100, 100
    end
    return (x1 + x2) / 2, y1, (z1 + z2) / 2, y2, math.max(x2 - x1, z2 - z1)
end

-- Draws everything again: call after the group, the Item tab's item or the preview changed, and
-- after items moved.
function M.Refresh()
    local T = QOL.Theme
    used.ring, used.dash, used.badge = 0, 0, 0
    local any = false
    HE.Clean()
    for i, id in ipairs(HE.group) do
        if i > MOST_RINGS then break end
        local x, bottom, z, top, wide = Box(id)
        Put("ring", x, bottom + 4, z, wide * 1.15 + 30, T.VIOLET)
        if i <= MOST then
            local badge = Put("badge", x, top + 45, z, 42)
            local col, line = (i - 1) % 8, zo_floor((i - 1) / 8)
            badge:SetTextureCoords(col / 8, (col + 1) / 8, line / 8, (line + 1) / 8)
        end
        any = true
    end
    if focus and HE.Placed(focus) and not HE.InGroup(focus) then
        local x, bottom, z, _, wide = Box(focus)
        Put("ring", x, bottom + 4, z, wide * 1.15 + 30, T.WARN)
        any = true
    end
    if preview then
        for i, m in ipairs(preview) do
            if i > MOST_RINGS then break end
            Put("dash", m.fx, m.fy + 5, m.fz, math.max(m.fw, m.fd, 30), T.WARN)
            any = true
        end
    end
    for kind, pool in pairs(pools) do
        for i = used[kind] + 1, #pool do pool[i]:SetHidden(true) end
    end
    if root then root:SetHidden(not any) end
    Tick(used.badge > 0)
    if used.badge > 0 then Face() end
end

function M.Focus(id)
    focus = id
    M.Refresh()
end

-- moves from HE.LayoutMoves or HE.LayoutBagMoves, or nil to take the preview away.
function M.Preview(moves)
    preview = moves
    M.Refresh()
end

function M.HasPreview() return preview ~= nil end

-- Leaving a house, or entering the next one: nothing shows, and the game needs the world
-- spaces made again after a zone change.
function M.Reset()
    preview, focus = nil, nil
    Tick(false)
    if not root then return end
    root:SetHidden(true)
    root:Destroy3DRenderSpace()
    root:Create3DRenderSpace()
    for kind, pool in pairs(pools) do
        for _, t in ipairs(pool) do
            t:SetHidden(true)
            t:Destroy3DRenderSpace()
            t:Create3DRenderSpace()
            t:Set3DRenderSpaceUsesDepthBuffer(kind ~= "badge")
            if kind ~= "badge" then t:Set3DRenderSpaceOrientation(FLAT, 0, 0) end
        end
    end
    used.ring, used.dash, used.badge = 0, 0, 0
end
