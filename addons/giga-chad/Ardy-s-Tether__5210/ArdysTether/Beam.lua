ArdysTether = ArdysTether or {}
local AT = ArdysTether

-- A tether is two glowing strips laid along the line between two players,
-- crossed in an X so there's always a strip facing you whatever the angle.

local sqrt = math.sqrt
local DIAGONAL = 0.70710678 -- sin/cos of 45 degrees

local Beam = {}
Beam.__index = Beam

function AT.InitBeams()
    -- One shared 3D layer for every tether, shown only while the normal HUD is up
    local layer = WINDOW_MANAGER:CreateTopLevelWindow("ArdysTetherLayer")
    layer:SetDrawLayer(DL_BACKGROUND)
    layer:SetDrawTier(DT_LOW)
    layer:Create3DRenderSpace()
    AT.layer = layer

    local fragment = ZO_HUDFadeSceneFragment:New(layer)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    LOOT_SCENE:AddFragment(fragment)

    AT.tetherBeams = {}
    for slot = 1, AT.MAX_TETHERS do
        AT.tetherBeams[slot] = AT.NewBeam("T" .. slot, AT.BEAM_TEXTURE)
    end
    AT.guardBeam = AT.NewBeam("G", AT.BEAM_TEXTURE)

    -- Loading screens can drop 3D surfaces; rebuild them fresh every time we arrive somewhere
    EVENT_MANAGER:RegisterForEvent(AT.NAME .. "BeamReset", EVENT_PLAYER_ACTIVATED, AT.ResetBeams)
end

local function Rebuild3D(control)
    if control:Has3DRenderSpace() then
        control:Destroy3DRenderSpace()
    end
    control:Create3DRenderSpace()
end

local function ForgetCache(piece)
    piece.atR, piece.atG, piece.atB, piece.atA, piece.atDepth = nil, nil, nil, nil, nil
end

function AT.ResetBeams()
    Rebuild3D(AT.layer)
    local function reset(beam)
        if beam.strips then
            for _, strip in ipairs(beam.strips) do
                strip:SetHidden(true)
                Rebuild3D(strip)
                ForgetCache(strip)
            end
        end
        beam.stripsShown = false
    end
    for slot = 1, AT.MAX_TETHERS do
        reset(AT.tetherBeams[slot])
    end
    reset(AT.guardBeam)
end

-- Called once per frame before drawing: make sure the shared layer still has its 3D surface
function AT.EnsureLayer()
    if not AT.layer:Has3DRenderSpace() then
        AT.layer:Create3DRenderSpace()
    end
end

function AT.NewBeam(key, texture)
    return setmetatable({ key = key, texture = texture, strips = nil, stripsShown = false }, Beam)
end

local function NewPiece(name, texture)
    local piece = WINDOW_MANAGER:CreateControl(name, AT.layer, CT_TEXTURE)
    piece:SetTexture(texture)
    piece:SetMouseEnabled(false)
    piece:Create3DRenderSpace()
    piece:SetHidden(true)
    return piece
end

-- Only repaint / resize when something actually changed
local function Paint(piece, r, g, b, a)
    if piece.atR ~= r or piece.atG ~= g or piece.atB ~= b or piece.atA ~= a then
        piece:SetColor(r, g, b, a)
        piece.atR, piece.atG, piece.atB, piece.atA = r, g, b, a
    end
end

local function UseDepth(piece, depth)
    if piece.atDepth ~= depth then
        piece:Set3DRenderSpaceUsesDepthBuffer(depth)
        piece.atDepth = depth
    end
end

function Beam:GetStrips()
    if not self.strips then
        local base = "ArdysTether" .. self.key .. "Strip"
        self.strips = { NewPiece(base .. "A", self.texture), NewPiece(base .. "B", self.texture) }
    end
    return self.strips
end

function Beam:HideStrips()
    if self.stripsShown then
        self.strips[1]:SetHidden(true)
        self.strips[2]:SetHidden(true)
        self.stripsShown = false
    end
end

-- a/b are the two ends already converted into the 3D UI space
function Beam:DrawStrips(ax, ay, az, bx, by, bz, distanceCm, spec, view)
    local dx, dy, dz = bx - ax, by - ay, bz - az
    local length = sqrt(dx * dx + dy * dy + dz * dz)
    if length < 0.01 then
        self:HideStrips()
        return
    end

    -- Unit vector along the tether
    local fx, fy, fz = dx / length, dy / length, dz / length

    -- Horizontal sideways vector (perpendicular to the tether and to straight up)
    local sx, sz = -fz, fx
    local side = sqrt(sx * sx + sz * sz)
    if side < 0.0001 then
        sx, sz = 1, 0 -- tether pointing straight up/down
    else
        sx, sz = sx / side, sz / side
    end
    local sy = 0

    -- "Up" relative to the tether: perpendicular to both the tether and sideways
    local ux = sy * fz - sz * fy
    local uy = sz * fx - sx * fz
    local uz = sx * fy - sy * fx

    local mx, my, mz = (ax + bx) * 0.5, (ay + by) * 0.5, (az + bz) * 0.5
    local width = spec.width
    local r, g, b, a = AT.BeamColour(spec, distanceCm, 0.5, view.nowMs)

    local strips = self:GetStrips()
    for i = 1, 2 do
        local strip = strips[i]
        if not strip:Has3DRenderSpace() then
            strip:Create3DRenderSpace()
            ForgetCache(strip)
        end
        -- Strip A leans 45 degrees one way, strip B 45 degrees the other: an X along the line
        local lean = (i == 1) and 1 or -1
        local vx = (ux + sx * lean) * DIAGONAL
        local vy = (uy + sy * lean) * DIAGONAL
        local vz = (uz + sz * lean) * DIAGONAL
        -- Face direction completes the set
        local nx = fy * vz - fz * vy
        local ny = fz * vx - fx * vz
        local nz = fx * vy - fy * vx

        strip:Set3DRenderSpaceOrigin(mx, my, mz)
        strip:Set3DRenderSpaceRight(fx, fy, fz)
        strip:Set3DRenderSpaceUp(vx, vy, vz)
        strip:Set3DRenderSpaceForward(nx, ny, nz)
        strip:Set3DLocalDimensions(length, width)
        UseDepth(strip, view.depth)
        Paint(strip, r, g, b, a)
        if not self.stripsShown then strip:SetHidden(false) end
    end
    self.stripsShown = true
end

---------------------------------------------------------------------------

function Beam:Clear()
    if self.strips then self:HideStrips() end
end

-- World positions (feet) of both ends
function Beam:Draw(x1, y1, z1, x2, y2, z2, spec, view)
    local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    local length = sqrt(dx * dx + dy * dy + dz * dz)
    local lift = spec.lift
    local ax, ay, az = WorldPositionToGuiRender3DPosition(x1, y1 + lift, z1)
    local bx, by, bz = WorldPositionToGuiRender3DPosition(x2, y2 + lift, z2)
    self:DrawStrips(ax, ay, az, bx, by, bz, length, spec, view)
end
