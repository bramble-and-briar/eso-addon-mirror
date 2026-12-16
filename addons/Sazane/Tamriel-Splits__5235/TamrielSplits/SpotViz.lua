--[[
  Tamriel Splits — draws a "Cross a line" trigger on the ground (3D world markers)
  The line is made from small flat squares ("dots") on the ground plus a post at each end,
  so no rotation maths or special textures are needed. Positions are refreshed a few
  times a second because the game's 3D render origin moves as you travel.
]]

local TS = TamrielSplits
local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local V = { pool = {}, used = 0 }
TS.SpotViz = V

local DOT_SIZE   = 0.35    -- metres
local DOT_STEP   = 0.6     -- metres between dots
local MAX_DOTS   = 420
local POST_H     = 3.0
local POST_W     = 0.18
local COLOR      = { 0.42, 0.71, 1.00 }

local function Available()
    return type(WorldPositionToGuiRender3DPosition) == "function"
end

local function EnsureWindow()
    if V.win then return true end
    if not Available() then return false end
    local win = WM:CreateTopLevelWindow("TamrielSplitsSpotViz")
    win:SetDrawLayer(DL_BACKGROUND)
    win:SetDrawTier(DT_LOW)
    win:SetAnchorFill(GuiRoot)
    if win.Create3DRenderSpace then win:Create3DRenderSpace() end
    win:SetHidden(true)
    V.win = win
    V.fragment = ZO_SimpleSceneFragment:New(win)
    HUD_SCENE:AddFragment(V.fragment)
    HUD_UI_SCENE:AddFragment(V.fragment)
    if TS.SettingsWindow and TS.SettingsWindow.scene then TS.SettingsWindow.scene:AddFragment(V.fragment); V.inSettings = true end
    return true
end

-- (Re)creates a control's 3D render space. A loading screen (leaving and re-entering an
-- instance) can leave old render spaces dead, so they are rebuilt after every load and
-- every time the visualizer is turned on.
local function Rebuild3D(c, isQuad)
    if c.Destroy3DRenderSpace then c:Destroy3DRenderSpace() end
    c:Create3DRenderSpace()
    if isQuad then
        c:SetColor(COLOR[1], COLOR[2], COLOR[3], 0.85)
        if c.Set3DRenderSpaceUsesDepthBuffer then c:Set3DRenderSpaceUsesDepthBuffer(false) end   -- visible through walls
    end
end

local function RebuildAll()
    if not V.win then return end
    Rebuild3D(V.win, false)
    for _, q in ipairs(V.pool) do Rebuild3D(q, true) end
end

local function NewQuad()
    local q = WM:CreateControl("TamrielSplitsSpotQuad" .. (#V.pool + 1), V.win, CT_TEXTURE)
    Rebuild3D(q, true)
    V.pool[#V.pool + 1] = q
    return q
end

local function Quad()
    V.used = V.used + 1
    local q = V.pool[V.used] or NewQuad()
    q:SetHidden(false)
    return q
end

-- world position in centimetres -> render space
local function Place(q, wx, wy, wz)
    local rx, ry, rz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
    q:Set3DRenderSpaceOrigin(rx, ry, rz)
end

local function Dot(wx, wy, wz)
    if V.used >= MAX_DOTS then return end
    local q = Quad()
    q:Set3DLocalDimensions(DOT_SIZE, DOT_SIZE)
    q:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0)   -- flat on the ground
    q:SetAlpha(1)
    Place(q, wx, wy + 5, wz)
end

-- A post is two crossed vertical strips, so it's visible from every side.
local function Post(wx, wy, wz)
    for _, yaw in ipairs({ 0, math.pi / 2 }) do
        local q = Quad()
        q:Set3DLocalDimensions(POST_W, POST_H)
        q:Set3DRenderSpaceOrientation(0, yaw, 0)
        Place(q, wx, wy + POST_H * 50, wz)
    end
end

local function DotLine(a, b)
    local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
    local len = math.sqrt(dx * dx + dz * dz) / 100
    local n = math.max(1, math.floor(len / DOT_STEP))
    for i = 0, n do
        local t = i / n
        Dot(a[1] + dx * t, a[2] + dy * t, a[3] + dz * t)
    end
end

local function Draw(spot)
    V.used = 0
    if spot and spot.zone and type(GetUnitWorldPosition) == "function" then
        local zone = GetUnitWorldPosition("player")
        if zone == spot.zone then
            if spot.p1 then Post(spot.p1[1], spot.p1[2], spot.p1[3]) end
            if spot.p2 then Post(spot.p2[1], spot.p2[2], spot.p2[3]) end
            if spot.p1 and spot.p2 then DotLine(spot.p1, spot.p2) end
        end
    end
    for i = V.used + 1, #V.pool do V.pool[i]:SetHidden(true) end
end

-- getSpot: function returning the spot to draw (re-read every refresh, so edits show up live)
function V.Show(getSpot)
    if not EnsureWindow() then return false end
    V.getSpot = getSpot
    V.on = true
    local sw = TS.SettingsWindow
    if sw and sw.scene and not V.inSettings then sw.scene:AddFragment(V.fragment); V.inSettings = true end
    if V.fragment.IsShowing and V.fragment:IsShowing() then V.win:SetHidden(false) end
    RebuildAll()
    Draw(getSpot())
    EM:RegisterForUpdate(TS.name .. "_SpotViz", 200, function() Draw(V.getSpot and V.getSpot()) end)
    return true
end

-- after any loading screen: rebuild the 3D controls and redraw if the visualizer is on
-- (registered from EVENT_ADD_ON_LOADED in TamrielSplits.lua)
function V.RegisterEvents()
    EM:RegisterForEvent(TS.name .. "_SpotViz", EVENT_PLAYER_ACTIVATED, function()
        if not V.win then return end
        RebuildAll()
        if V.on then Draw(V.getSpot and V.getSpot()) end
    end)
end

function V.Hide()
    V.on = false
    EM:UnregisterForUpdate(TS.name .. "_SpotViz")
    if V.win then
        V.used = 0
        for _, q in ipairs(V.pool) do q:SetHidden(true) end
    end
end

function V.IsShown() return V.on == true end
function V.Available() return Available() end
