GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

--[[
  Mesh.lua - draws a marker so it lies on the ground.

  A marker is drawn with textured quads in the 3D UI space:
   - "plane": the ground under the marker is (close to) one flat or sloped plane.
     One quad per layer, tilted to the slope. The texture is projected straight
     down, like the game's own ground circles, so the outline keeps its true size.
   - "tiles": bumpy ground (crests, ditches, steps). The marker is cut into
     ~2 m tiles; each tile shows its piece of the texture and is tilted to the
     ground under it, so the outline bends with the terrain.

  Quads are tilted by setting their axes directly (Set3DRenderSpaceRight/Up/
  Forward). M.Probe() checks at load that the engine accepts this. If it doesn't,
  tiles are drawn flat at their own heights (stepped) instead.

  The outline (1.8) is not a texture layer: it is a chain of thin ribbons laid on the
  same ground fit (LayoutLines). Only the fill and the orb arrows are textures.
]]
local M = {}
GHM.Mesh = M

local WM = WINDOW_MANAGER
local sqrt, abs, floor, ceil, min, max = math.sqrt, math.abs, math.floor, math.ceil, math.min, math.max
local HALF_PI = math.pi / 2

local TEX_DIR = "GroundHealMarkers/textures/"
-- the ability's edge sits at 90% of the texture's half-width (room for the glow outside)
local EDGE_FRACTION = 0.90
-- rect_*.dds covers RECT_TEX_W x RECT_TEX_L metres for an 8 x 20 m rectangle
local RECT_BASE_W, RECT_BASE_L = 8, 20
local RECT_TEX_W, RECT_TEX_L = 10.870, 21.739
local TILE_STATIC, TILE_MOVING = 1.8, 2.4   -- target tile size (m)
local MAX_TILES_SIDE = 12
local MAX_TILES_U = 16 -- narrower columns across slopes for pitch-tilted tiles
local PLANE_ENTER, PLANE_LEAVE = 0.10, 0.06 -- m: bumpiness that switches plane -> tiles / back
local LIFT_GLOW, LIFT_LINE = 0.01, 0.02     -- m: keeps the layers in a fixed order
-- fill: texture (one quad, or tiles) · glow, line: the outline's ribbons · arrows: orbs
local LAYERS = { "fill", "glow", "line", "arrow", "arrowOut" }

--[[ The outline (1.8.0). Up to 1.7 it was one big ring texture (18 m wide for an 8 m
     circle); seen at a low angle the GPU switched to a smaller copy of it (its mipmaps) and
     the thin ring smeared into a blur. Now it is drawn like Breadcrumbs draws its lines: a
     chain of thin ribbons, each one quad lying on the ground. A ribbon's sharp edges are the
     quad's own edges, and its 64x64 texture only holds the line's cross-section (solid, with
     a 2-texel soft edge against jaggies), so nothing in it can smear. Far away a ribbon gets
     thinner, not blurrier. ]]
local LINE_TEX = { plain = TEX_DIR .. "line_seg.dds", dark = TEX_DIR .. "line_seg_dark.dds" }
local GLOW_TEX = TEX_DIR .. "line_glow.dds"
local SEG_VISIBLE = 56 / 64      -- the visible line fills this part of its texture's width
local SEG_SAG, SEG_SAG_LITE = 0.008, 0.016 -- m: how far a straight piece may cut inside a circle
local SEG_MIN, SEG_MAX, SEG_MAX_LITE = 24, 96, 64 -- pieces per circle
local SEG_BUMP_LEN = 1.5         -- m: on bumpy ground (tiles) straight edges are cut this short
local GLOW_BAND = 0.5            -- m: the glow ribbon is this much wider than the line

--[[ How often markers are fitted to the ground again (1.7.4). Still markers: the ground
     keeps getting better known. Orbs: in between they slide along the last fit, so they
     still move smoothly every frame. Lite mode refits less often, and moves orbs 30 times
     a second instead of every frame. ]]
local STILL_REFIT_MS, ORB_REFIT_MS, SLIDE_MS
function M.SetLite(lite)
    STILL_REFIT_MS, ORB_REFIT_MS, SLIDE_MS = lite and 2000 or 1000, lite and 250 or 100, lite and 33 or 0
end
M.SetLite(false)

M.axes, M.shear, M.order = false, false, nil
M.probeInfo = "not run"

-- the engine's own axes for a flat quad (pitch 90 degrees), filled in by the probe
local R0x, R0z, U0x, U0z = 1, 0, 0, 1
local hs, fs = 1, 1 -- handedness of (right, up) on the ground / sign of forward

local pool, all = {}, {}
local probeState -- the engine check (M.Probe) while it runs

------------------------------------------------------------------------
-- Quad state (1.7.4): engine calls cost far more than Lua, so every quad remembers what
-- it was last given and only changes are sent. Forgotten when a quad is taken from the
-- pool and when the render spaces are rebuilt.
------------------------------------------------------------------------
local function ForgetState(c)
    c.ghmOri, c.ghmX, c.ghmY, c.ghmZ, c.ghmW, c.ghmH = nil, nil, nil, nil, nil, nil
    c.ghmL, c.ghmR, c.ghmT, c.ghmTb, c.ghmP, c.ghmYaw, c.ghmA1 = nil, nil, nil, nil, nil, nil, nil
end

-- where Layout put the quad (ghmB*); orbs slide from there between fits
local function SetOrigin(c, x, y, z)
    c.ghmBX, c.ghmBY, c.ghmBZ = x, y, z
    if c.ghmX ~= x or c.ghmY ~= y or c.ghmZ ~= z then
        c.ghmX, c.ghmY, c.ghmZ = x, y, z
        c:Set3DRenderSpaceOrigin(x, y, z)
    end
end

local function SetDims(c, w, h)
    if c.ghmW ~= w or c.ghmH ~= h then
        c.ghmW, c.ghmH = w, h
        c:Set3DLocalDimensions(w, h)
    end
end

local function SetCoords(c, l, r, t, b)
    if c.ghmL ~= l or c.ghmR ~= r or c.ghmT ~= t or c.ghmTb ~= b then
        c.ghmL, c.ghmR, c.ghmT, c.ghmTb = l, r, t, b
        c:SetTextureCoords(l, r, t, b)
    end
end

local function SetAngles(c, pitch, yaw)
    if c.ghmP ~= pitch or c.ghmYaw ~= yaw then
        c.ghmP, c.ghmYaw = pitch, yaw
        c:Set3DRenderSpaceOrientation(pitch, yaw, 0)
    end
end

------------------------------------------------------------------------
-- Texture control pool
------------------------------------------------------------------------
function M.AcquireTex(file)
    local c = table.remove(pool)
    if not c then
        c = WM:CreateControl(nil, GHM.win, CT_TEXTURE)
        c:Create3DRenderSpace()
        c:SetMouseEnabled(false)
        if c.SetAddressMode and TEX_MODE_CLAMP then c:SetAddressMode(TEX_MODE_CLAMP) end
        all[#all + 1] = c
    end
    if c.ghmFile ~= file then
        c:SetTexture(file)
        c.ghmFile = file
    end
    ForgetState(c)
    c:SetBlendMode(TEX_BLEND_MODE_ALPHA)
    c:Set3DRenderSpaceUsesDepthBuffer(GHM.sv.useDepthBuffer)
    SetCoords(c, 0, 1, 0, 1)
    c:SetColor(1, 1, 1, 0)
    c:SetHidden(false)
    return c
end

function M.ReleaseTex(c)
    c:SetHidden(true)
    pool[#pool + 1] = c
end

--[[ The 3D render spaces can go stale (loading screens, some boss mechanics): recreate
     them. Quads in use stay shown; their markers are laid out again right after (Core). ]]
function M.RebuildRenderSpaces()
    local depth = GHM.sv.useDepthBuffer
    for i = 1, #all do
        local c = all[i]
        c:Destroy3DRenderSpace()
        c:Create3DRenderSpace()
        c:Set3DRenderSpaceUsesDepthBuffer(depth)
        ForgetState(c)
    end
    if M.probe then
        M.probe:Destroy3DRenderSpace()
        M.probe:Create3DRenderSpace()
        -- a probe still running lost its quad's state: start it again
        if probeState then M.Probe(probeState.onDone) end
    end
end

-- texture controls made so far, and how many of them are free (for the offline tests)
function M.CountControls()
    return #all, #pool
end

------------------------------------------------------------------------
-- Orientation
------------------------------------------------------------------------
-- axis setter order that the probe found to stick (1 = forward, 2 = right, 3 = up)
local ORDERS = { { 1, 2, 3 }, { 2, 3, 1 }, { 3, 1, 2 }, { 1, 3, 2 }, { 2, 1, 3 }, { 3, 2, 1 } }

-- current frame (set by Frame(), used by Place())
local frx, fry, frz, fux, fuy, fuz, ffx, ffy, ffz, flr, flu = 1, 0, 0, 0, 0, 1, 0, -1, 0, 1, 1

--[[ Axes for a quad whose footprint is spanned by the horizontal unit vectors
     u = (ux, uz) (its right side) and v = (vx, vz) (its up side), on ground that
     rises gu per metre along u and gv per metre along v. Also the stretch of the
     u and v sides (how much longer the slope is than its footprint). ]]
local function Frame(ux, uz, vx, vz, gu, gv)
    local lr, lu = sqrt(1 + gu * gu), sqrt(1 + gv * gv)
    local rx, ry, rz = ux / lr, gu / lr, uz / lr
    local Ux, Uy, Uz = vx / lu, gv / lu, vz / lu
    if not M.shear and gu ~= 0 and gv ~= 0 then
        -- the engine only keeps perpendicular axes: keep "up" exact (the long side
        -- of rectangles) and turn "right" perpendicular to it, in the same slope
        local d = rx * Ux + ry * Uy + rz * Uz
        rx, ry, rz = rx - d * Ux, ry - d * Uy, rz - d * Uz
        local l = sqrt(rx * rx + ry * ry + rz * rz)
        rx, ry, rz = rx / l, ry / l, rz / l
    end
    -- forward = the slope's normal, with the same handedness as the engine's flat quads
    local fx, fy, fz = ry * Uz - rz * Uy, rz * Ux - rx * Uz, rx * Uy - ry * Ux
    local fl = sqrt(fx * fx + fy * fy + fz * fz)
    frx, fry, frz, fux, fuy, fuz = rx, ry, rz, Ux, Uy, Uz
    ffx, ffy, ffz = fs * fx / fl, fs * fy / fl, fs * fz / fl
    flr, flu = lr, lu
end

local function ApplyFrame(c)
    local order = M.order
    for i = 1, 3 do
        local a = order[i]
        if a == 1 then
            c:Set3DRenderSpaceForward(ffx, ffy, ffz)
        elseif a == 2 then
            c:Set3DRenderSpaceRight(frx, fry, frz)
        else
            c:Set3DRenderSpaceUp(fux, fuy, fuz)
        end
    end
end

-- ApplyFrame for marker quads: skipped when the quad already has these axes
local function SetFrame(c)
    if c.ghmA1 ~= frx or c.ghmA2 ~= fry or c.ghmA3 ~= frz or c.ghmA4 ~= fux or c.ghmA5 ~= fuy or c.ghmA6 ~= fuz
        or c.ghmA7 ~= ffx or c.ghmA8 ~= ffy or c.ghmA9 ~= ffz or c.ghmOrder ~= M.order then
        c.ghmA1, c.ghmA2, c.ghmA3, c.ghmA4, c.ghmA5, c.ghmA6, c.ghmA7, c.ghmA8, c.ghmA9 = frx, fry, frz, fux, fuy, fuz, ffx, ffy, ffz
        c.ghmOrder = M.order
        ApplyFrame(c)
    end
end

local function ReadAxes(c)
    local rx, ry, rz = c:Get3DRenderSpaceRight()
    local ux, uy, uz = c:Get3DRenderSpaceUp()
    local fx, fy, fz = c:Get3DRenderSpaceForward()
    return { rx or 0, ry or 0, rz or 0 }, { ux or 0, uy or 0, uz or 0 }, { fx or 0, fy or 0, fz or 0 }
end

local function Unit(a)
    local l = sqrt(a[1] * a[1] + a[2] * a[2] + a[3] * a[3])
    if l < 1e-6 then return nil end
    return { a[1] / l, a[2] / l, a[3] / l }
end

local function Close(a, x, y, z)
    a = Unit(a)
    if not a then return false end
    local l = sqrt(x * x + y * y + z * z)
    return abs(a[1] - x / l) + abs(a[2] - y / l) + abs(a[3] - z / l) < 0.02
end

--[[ Find out how this client orients 3D quads. Runs over a few frames, because the
     engine only updates a quad's axes once it draws it (reading them back right after
     setting them gives stale values). The probe quad is shown fully transparent.
     1. the axes of a flat quad (pitch 90°), and which way yaw turns it
     2. whether setting the axes directly works (and in which order the setters stick)
     3. whether non-perpendicular axes are kept (exact downward projection on slopes)
     Drawing methods:
       "axes"    tiles tilted by setting their axes: follows any slope exactly
       "pitch"   tiles tilted with Set3DRenderSpaceOrientation (what 1.4 used to turn the
                 rectangle): follows the slope along each tile's up side, cross slopes
                 are stepped in narrow columns
       "stepped" flat tiles at their own heights ]]
local EM = EVENT_MANAGER
local PROBE_UPDATE = "GroundHealMarkers_Probe"
local yawSign = 1   -- +1: yaw turns (x, z) like (x cos + z sin, -x sin + z cos)
local flatRead = false

M.method = "pitch"
M.probeRaw = ""

local function Rot(x, z, yaw)
    local s, co = math.sin(yaw), math.cos(yaw)
    return x * co + yawSign * z * s, -yawSign * x * s + z * co
end

-- the flat-quad axes to assume when the engine can't be read back
local function DefaultFlatAxes()
    -- /ghm tilt cycles 0..3: bit 1 turns the up side around, bit 2 mirrors yaw
    local t = tonumber(GHM.sv and GHM.sv.tiltFlip) or 0
    R0x, R0z, U0x, U0z = 1, 0, 0, (t % 2 == 1) and -1 or 1
    hs = (R0x * U0z - R0z * U0x) >= 0 and 1 or -1
    fs, yawSign = 1, (t >= 2) and -1 or 1
end

local function Fmt(a)
    return string.format("(%.2f,%.2f,%.2f)", a[1], a[2], a[3])
end

local function ChooseMethod()
    local forced = GHM.sv and GHM.sv.meshMethod
    if forced == "axes" or forced == "pitch" or forced == "stepped" then
        M.method = forced
    else
        M.method = M.axes and "axes" or "pitch"
    end
    if M.method == "axes" and not M.order then M.order = ORDERS[1] end
end

local function Describe()
    local how
    if M.method == "axes" then
        how = M.shear and "slopes: exact" or "slopes: tilted"
    elseif M.method == "pitch" then
        how = "slopes: pitch tilt"
    else
        how = "slopes: stepped tiles"
    end
    local forced = GHM.sv and GHM.sv.meshMethod
    if forced and forced ~= "auto" then how = how .. " (forced by /ghm mesh)" end
    return how
end

local function FinishProbe(note)
    EM:UnregisterForUpdate(PROBE_UPDATE)
    if M.probe then M.probe:SetHidden(true) end
    if not flatRead then DefaultFlatAxes() end
    ChooseMethod()
    M.probeNote = note or ""
    M.probeDone = flatRead -- unread: try again on the next loading screen
    M.probeInfo = Describe()
    local done = probeState and probeState.onDone
    probeState = nil
    for _, m in ipairs(GHM.markers or {}) do m.layoutDirty = true end
    if done then done() end
end

local function IsIdentity(r, u)
    return r and u and abs(r[1] - 1) < 0.02 and abs(r[2]) < 0.02 and abs(r[3]) < 0.02
        and abs(u[1]) < 0.02 and abs(u[2] - 1) < 0.02 and abs(u[3]) < 0.02
end

local function HasSetters(c)
    return c.Set3DRenderSpaceRight and c.Set3DRenderSpaceUp and c.Set3DRenderSpaceForward
end

local function ResetAxes(c)
    c:Set3DRenderSpaceForward(0, 0, 1)
    c:Set3DRenderSpaceRight(1, 0, 0)
    c:Set3DRenderSpaceUp(0, 1, 0)
end

local function ProbeTick()
    local P = probeState
    if not P then return EM:UnregisterForUpdate(PROBE_UPDATE) end
    if P.wait > 0 then
        P.wait = P.wait - 1
        return
    end
    local c = M.probe
    local ok, err = pcall(function()
        local st = P.state
        if st == "cam" then
            -- the camera's axes give the engine's handedness (right x up = +/- forward)
            if Set3DRenderSpaceToCurrentCamera then
                Set3DRenderSpaceToCurrentCamera(c:GetName())
                P.state, P.wait = "camRead", 1
            else
                P.state = "flatSet"
            end
        elseif st == "camRead" then
            local r, u, f = ReadAxes(c)
            r, u, f = Unit(r), Unit(u), Unit(f)
            if r and u and f then
                local cx, cy, cz = r[2] * u[3] - r[3] * u[2], r[3] * u[1] - r[1] * u[3], r[1] * u[2] - r[2] * u[1]
                P.camHand = (cx * f[1] + cy * f[2] + cz * f[3]) >= 0 and 1 or -1
            end
            if HasSetters(c) then ResetAxes(c) end
            c:Set3DRenderSpaceOrigin(P.ox, P.oy, P.oz)
            P.state = "flatSet"
        elseif st == "flatSet" then
            c:Set3DRenderSpaceOrientation(HALF_PI, 0, 0)
            P.state, P.wait, P.tries = "flatRead", 2, 0
        elseif st == "flatRead" then
            local r, u, f = ReadAxes(c)
            M.probeRaw = "flat R" .. Fmt(r) .. " U" .. Fmt(u) .. " F" .. Fmt(f)
            local ru, uu = Unit(r), Unit(u)
            if ru and uu and abs(ru[2]) < 0.05 and abs(uu[2]) < 0.05 and abs(ru[1] * uu[1] + ru[3] * uu[3]) < 0.05 then
                -- the angles turn the axes themselves: read the flat axes from them
                local rl, ul = sqrt(ru[1] * ru[1] + ru[3] * ru[3]), sqrt(uu[1] * uu[1] + uu[3] * uu[3])
                R0x, R0z, U0x, U0z = ru[1] / rl, ru[3] / rl, uu[1] / ul, uu[3] / ul
                hs = (R0x * U0z - R0z * U0x) >= 0 and 1 or -1
                local fu = Unit(f)
                if fu then
                    local cx, cy, cz = ru[2] * uu[3] - ru[3] * uu[2], ru[3] * uu[1] - ru[1] * uu[3], ru[1] * uu[2] - ru[2] * uu[1]
                    fs = (cx * fu[1] + cy * fu[2] + cz * fu[3]) >= 0 and 1 or -1
                end
                flatRead = true
                P.state, P.wait = "yawSet", 0
            elseif IsIdentity(ru, uu) and P.tries >= 3 and HasSetters(c) then
                -- the angles are kept apart from the axes (the live client does this):
                -- the axes are ours to set; with the angles at 0 they place the quad alone
                flatRead = true
                R0x, R0z, U0x, U0z = 1, 0, 0, 1
                hs, fs, yawSign = 1, P.camHand or 1, 1
                P.state = "sepSet"
            elseif P.tries < 10 then
                P.tries, P.wait = P.tries + 1, 1 -- not updated yet: look again next frame
            else
                FinishProbe("flat quad axes can't be read")
                return
            end
        elseif st == "sepSet" then
            c:Set3DRenderSpaceOrientation(0, 0, 0)
            M.order, M.shear = ORDERS[1], true
            Frame(R0x, R0z, U0x, U0z, 0.35, 0.25)
            ApplyFrame(c)
            P.state, P.wait = "sepRead", 2
        elseif st == "sepRead" then
            local r2, u2 = ReadAxes(c)
            Frame(R0x, R0z, U0x, U0z, 0.35, 0.25)
            if Close(r2, frx, fry, frz) and Close(u2, fux, fuy, fuz) then
                -- the setters stick. Nothing tells whether the engine keeps slanted axes;
                -- a flat quad's corners come straight from right and up, so assume it does
                M.axes, M.shear = true, true
                FinishProbe("angles kept apart from axes")
            else
                M.axes, M.shear, M.order = false, false, nil
                M.probeRaw = M.probeRaw .. " · set R" .. Fmt(r2) .. " U" .. Fmt(u2)
                FinishProbe("angles kept apart, axis setters ignored")
            end
            ResetAxes(c)
            return
        elseif st == "yawSet" then
            c:Set3DRenderSpaceOrientation(HALF_PI, 0.5, 0)
            P.state, P.wait = "yawRead", 2
        elseif st == "yawRead" then
            local r = Unit((ReadAxes(c)))
            if r then
                yawSign = 1
                local x1, z1 = Rot(R0x, R0z, 0.5)
                yawSign = -1
                local x2, z2 = Rot(R0x, R0z, 0.5)
                yawSign = (abs(r[1] - x1) + abs(r[3] - z1) <= abs(r[1] - x2) + abs(r[3] - z2)) and 1 or -1
            end
            if not HasSetters(c) then
                FinishProbe("no axis setters")
                return
            end
            P.state, P.k = "orderSet", 1
        elseif st == "orderSet" then
            M.shear = false
            M.order = ORDERS[P.k]
            c:Set3DRenderSpaceOrientation(HALF_PI, 0, 0)
            Frame(R0x, R0z, U0x, U0z, 0.30, 0.18)
            ApplyFrame(c)
            P.state, P.wait = "orderRead", 2
        elseif st == "orderRead" then
            local r2, u2 = ReadAxes(c)
            Frame(R0x, R0z, U0x, U0z, 0.30, 0.18)
            if Close(r2, frx, fry, frz) and Close(u2, fux, fuy, fuz) then
                M.axes = true
                P.state = "shearSet"
            elseif P.k < #ORDERS then
                P.k, P.state = P.k + 1, "orderSet"
            else
                M.order = nil
                M.probeRaw = M.probeRaw .. " · tilted R" .. Fmt(r2) .. " U" .. Fmt(u2)
                FinishProbe("axis setters ignored")
                return
            end
        elseif st == "shearSet" then
            M.shear = true
            Frame(R0x, R0z, U0x, U0z, 0.35, 0.25)
            ApplyFrame(c)
            P.state, P.wait = "shearRead", 2
        elseif st == "shearRead" then
            local r3, u3 = ReadAxes(c)
            M.shear = true
            Frame(R0x, R0z, U0x, U0z, 0.35, 0.25)
            M.shear = Close(r3, frx, fry, frz) and Close(u3, fux, fuy, fuz)
            FinishProbe()
            return
        end
    end)
    if not ok then
        M.axes, M.shear, M.order = false, false, nil
        FinishProbe("probe error: " .. tostring(err))
    end
end

function M.Probe(onDone)
    local c = M.probe
    if not c then
        c = WM:CreateControl(GHM.name .. "Probe", GHM.win, CT_TEXTURE)
        c:Create3DRenderSpace()
        c:SetTexture(TEX_DIR .. "circle_fill.dds")
        M.probe = c
    end
    -- drawn (so the engine updates it) but invisible, tiny, at your feet
    c:SetColor(1, 1, 1, 0.01)
    c:Set3DLocalDimensions(0.01, 0.01)
    local _, x, y, z = GetUnitRawWorldPosition("player")
    local ox, oy, oz = WorldPositionToGuiRender3DPosition(x, y, z)
    c:Set3DRenderSpaceOrigin(ox, oy, oz)
    c:SetHidden(false)
    M.axes, M.shear, M.order = false, false, nil
    M.probeRaw = ""
    flatRead = false
    DefaultFlatAxes()
    ChooseMethod() -- usable right away (pitch tilt) until the probe is done
    M.probeInfo = "checking…"
    probeState = { state = "cam", wait = 1, onDone = onDone, ox = ox, oy = oy, oz = oz }
    EM:RegisterForUpdate(PROBE_UPDATE, 0, ProbeTick)
end

-- /ghm mesh: force a drawing method (auto -> axes -> pitch -> stepped -> auto)
function M.CycleMethod()
    local sv = GHM.sv
    local nextOf = { auto = "axes", axes = "pitch", pitch = "stepped", stepped = "auto" }
    sv.meshMethod = nextOf[sv.meshMethod or "auto"] or "auto"
    M.ApplyMethodSetting()
    return sv.meshMethod
end

function M.ApplyMethodSetting()
    if probeState then return end -- the running probe applies it when done
    ChooseMethod()
    M.probeInfo = Describe()
    for _, m in ipairs(GHM.markers or {}) do m.tiltYaw = nil; m.layoutDirty = true end
end

-- /ghm tilt: the assumed "up" side of flat quads is the other way (only used when the
-- engine's axes can't be read back)
function M.FlipTilt()
    local sv = GHM.sv
    sv.tiltFlip = ((tonumber(sv.tiltFlip) or 0) + 1) % 4
    if not flatRead then DefaultFlatAxes() end
    for _, m in ipairs(GHM.markers or {}) do m.tiltYaw = nil; m.layoutDirty = true end
    return sv.tiltFlip, flatRead
end

-- engine axes of a flat quad turned by yaw: right (ux, uz) and up (vx, vz)
local function FlatAxes(yaw)
    local ux, uz = Rot(R0x, R0z, yaw)
    local vx, vz = Rot(U0x, U0z, yaw)
    return ux, uz, vx, vz
end

-- the yaw that turns a flat quad's up side towards the horizontal direction (dx, dz)
local function YawToward(dx, dz)
    local a0 = math.atan2(U0x, U0z)
    local a = math.atan2(dx, dz)
    return yawSign * (a - a0)
end

------------------------------------------------------------------------
-- Marker geometry
------------------------------------------------------------------------
-- texture footprint (m) along the marker's right (u) and up (v) axes
function M.Span(m)
    local scale = GHM.Style(m, "sizeScale")
    if m.shape == "rect" then
        return RECT_TEX_W * (m.width / RECT_BASE_W) * scale, RECT_TEX_L * (m.length / RECT_BASE_L) * scale
    end
    local s = (m.radius * 2 / EDGE_FRACTION) * scale
    return s, s
end

-- horizontal right (u) / up (v) axes of the marker, and the yaw for flat quads
local function MarkerAxes(m)
    if m.shape == "rect" then
        -- the axes the engine gives a flat quad turned by this yaw: exactly the
        -- direction 1.4 drew the rectangle in (and that the direction setting tunes)
        local yaw = (m.yaw or 0) + math.rad(GHM.sv.coneYawOffset or 0)
        local ux, uz, vx, vz = FlatAxes(yaw)
        return ux, uz, vx, vz, yaw
    end
    if M.method == "pitch" then
        -- pitch tilts a quad along its up side only: turn circles (round, so any
        -- turn looks the same) so their up side runs straight up the slope
        local yaw = m.tiltYaw or 0
        local ux, uz, vx, vz = FlatAxes(yaw)
        return ux, uz, vx, vz, yaw
    end
    return R0x, R0z, U0x, U0z, 0
end

-- Draw order: every marker gets its own band of draw levels (newer markers on top) and
-- inside it fill, then glow, then outline. Without this the order came from whichever
-- pooled control happened to be created first, so where two tiled markers overlap,
-- each tile picked its own order and the overlap looked blocky.
local visualSeq = 0
local LAYER_LEVEL = { fill = 1, glow = 2, line = 3, arrowOut = 4, arrow = 5 }
local LEVELS_PER_MARKER = 5

function M.NewVisual(m)
    visualSeq = visualSeq + 1
    return {
        files = { fill = TEX_DIR .. (m.shape == "rect" and "rect_fill.dds" or "circle_fill.dds"),
                  glow = GLOW_TEX, line = LINE_TEX.plain,
                  arrow = TEX_DIR .. "arrow_fill.dds", arrowOut = TEX_DIR .. "arrow_outline.dds" },
        fill = {}, glow = {}, line = {}, arrow = {}, arrowOut = {},
        seq = visualSeq,
    }
end

local function Use(v, layer, k)
    local list = v[layer]
    local c = list[k]
    if not c then
        c = M.AcquireTex(v.files[layer])
        c:SetDrawLevel((v.seq % 300) * LEVELS_PER_MARKER + LAYER_LEVEL[layer])
        if layer == "glow" and v.additive then c:SetBlendMode(TEX_BLEND_MODE_ADD) end
        list[k] = c
        v.cr = nil -- new controls need their colour
    end
    return c
end

local function Trim(v, layer, used)
    local list = v[layer]
    for k = #list, used + 1, -1 do
        M.ReleaseTex(list[k])
        list[k] = nil
    end
end

function M.ReleaseVisual(v)
    for k = 1, #LAYERS do Trim(v, LAYERS[k], 0) end
end

-- the quad is turned by its axes alone (angles at 0)
local function AxesMode(c)
    if c.ghmOri ~= "axes" then
        c:Set3DRenderSpaceOrientation(0, 0, 0)
        c.ghmOri, c.ghmP, c.ghmYaw = "axes", 0, 0
    end
end

-- back to plain axes, so angles act on the world as in 1.4
local function EulerMode(c)
    if c.ghmOri ~= "euler" then
        if c.Set3DRenderSpaceRight then
            c:Set3DRenderSpaceForward(0, 0, 1)
            c:Set3DRenderSpaceRight(1, 0, 0)
            c:Set3DRenderSpaceUp(0, 1, 0)
        end
        c.ghmOri, c.ghmA1 = "euler", nil
    end
end

--[[ place one quad: centre (render space), size (m) of its footprint, texture rect.
     axes: the frame from Frame(). pitch: flat quad turned by yaw, its up side rising
     gv per metre (pitch below 90° lifts the up side, whatever the engine's handedness).
     stepped: flat. ]]
local function Place(c, ox, oy, oz, w, h, l, r, t, b, yaw, gv)
    SetOrigin(c, ox, oy, oz)
    local method = M.method
    if method == "axes" then
        AxesMode(c)
        SetFrame(c)
        SetDims(c, w * flr, h * flu)
    else
        EulerMode(c)
        if method == "pitch" then
            gv = gv or 0
            SetAngles(c, HALF_PI - math.atan(gv), yaw)
            SetDims(c, w, h * sqrt(1 + gv * gv))
        else
            SetAngles(c, HALF_PI, yaw)
            SetDims(c, w, h)
        end
    end
    SetCoords(c, l, r, t, b)
end

local H = {} -- scratch: vertex heights (m, relative to the marker's reference height)
local E = {} -- scratch: height used for the next vertex outwards (H, or the inner one's if dropped)

-- grid vertex indices sorted from the centre outwards (cached per grid size)
local ringOrders = {}
local function RingOrder(nu, nv)
    local key = nu * 1000 + nv
    local order = ringOrders[key]
    if order then return order end
    local stride = nv + 1
    local ci, cj = nu * 0.5, nv * 0.5
    local ring = {}
    order = {}
    for i = 0, nu do
        for j = 0, nv do
            local idx = i * stride + j + 1
            order[#order + 1] = idx
            ring[idx] = max(abs(i - ci), abs(j - cj))
        end
    end
    table.sort(order, function(p, q)
        if ring[p] ~= ring[q] then return ring[p] < ring[q] end
        return p < q
    end)
    ringOrders[key] = order
    return order
end

--[[ Orb direction arrows (1.7.0): six flat arrows in two rows of three inside the circle,
     pointing the way the orb travels. Each sits on the learned ground under it, a few cm
     above the marker's own layers. ]]
local ARROW_SPOTS = { { -0.45, 0.36 }, { 0, 0.42 }, { 0.45, 0.36 }, { -0.45, -0.36 }, { 0, -0.30 }, { 0.45, -0.36 } } -- {across, along} x radius
local ARROW_SIZE = 0.22      -- x radius (m): 1.8 m arrows on an 8 m orb (1.7.2, was 0.30)
local ARROW_LIFT = 0.04      -- m above the ground (outline), fill another 1.2 cm above it

-- a flat square quad turned by yaw (orb arrows, /ghm dots)
local function PlaceFlat(c, ox, oy, oz, size, yaw)
    SetOrigin(c, ox, oy, oz)
    EulerMode(c)
    SetAngles(c, HALF_PI, yaw)
    SetDims(c, size, size)
    SetCoords(c, 0, 1, 0, 1)
end
M.PlaceFlat = PlaceFlat

-- (bx, by, bz: the marker's centre at refY in render space; render axes are the world's, in metres)
local function LayoutArrows(m, v, refY, lift, bx, by, bz)
    local sv = GHM.sv
    if m.shape ~= "orb" or sv.orbArrows == false then
        Trim(v, "arrow", 0)
        Trim(v, "arrowOut", 0)
        return
    end
    local fx, fz = m.fwdX or 0, m.fwdZ or 1
    local fl = sqrt(fx * fx + fz * fz)
    if fl < 1e-6 then fx, fz, fl = 0, 1, 1 end
    fx, fz = fx / fl, fz / fl
    local rx, rz = fz, -fx
    local R = (m.radius or 8) * GHM.Style(m, "sizeScale")
    local size = R * ARROW_SIZE
    local yaw = YawToward(fx, fz)
    local follow = sv.terrainFollow and GHM.Terrain
    for k, s in ipairs(ARROW_SPOTS) do
        local a, b = s[1] * R, s[2] * R
        local dx, dz = rx * a + fx * b, rz * a + fz * b
        local y = follow and GHM.Terrain.Height(m.x + dx * 100, m.z + dz * 100, refY) or refY
        local ox, oy, oz = bx + dx, by + (y - refY) * 0.01 + lift + ARROW_LIFT, bz + dz
        PlaceFlat(Use(v, "arrowOut", k), ox, oy, oz, size, yaw)
        PlaceFlat(Use(v, "arrow", k), ox, oy + 0.012, oz, size, yaw)
    end
    Trim(v, "arrow", #ARROW_SPOTS)
    Trim(v, "arrowOut", #ARROW_SPOTS)
end

-- a tile's piece of the texture (u runs along "right", v from "up" down)
local function TexRect(a0, a1, b0, b1, spanW, spanL, flipU, flipV)
    local l, r = 0.5 + a0 / spanW, 0.5 + a1 / spanW
    local t, bt = 0.5 - b1 / spanL, 0.5 - b0 / spanL
    if flipU then l, r = r, l end
    if flipV then t, bt = bt, t end
    return l, r, t, bt
end

------------------------------------------------------------------------
-- The outline (1.8.0): a chain of ribbons (see LINE_TEX)
------------------------------------------------------------------------
-- the marker's ground fit, set by Layout for the ribbons: centre (render space, at the
-- reference height), axes, plane, grid
local gOX, gOY, gOZ, gUx, gUz, gVx, gVz = 0, 0, 0, 1, 0, 0, 1
local gP0, gPa, gPb = 0, 0, 0
local gTiles, gNu, gNv, gSu, gSl, gHalfW, gHalfL = false, 1, 1, 1, 1, 0, 0

-- (one call from Layout, which already has many upvalues)
local function SetRibbonFit(ox, oy, oz, ux, uz, vx, vz, p0, pa, pb, tiles, nu, nv, su, sl, halfW, halfL)
    gOX, gOY, gOZ, gUx, gUz, gVx, gVz = ox, oy, oz, ux, uz, vx, vz
    gP0, gPa, gPb = p0, pa, pb
    gTiles, gNu, gNv, gSu, gSl, gHalfW, gHalfL = tiles, nu, nv, su, sl, halfW, halfL
end

-- the fitted ground at marker point (a, b) (m from the centre along the marker's axes),
-- relative to its reference height: the plane, or the tiles' grid (bilinear) on bumps
local function FitHeight(a, b)
    if not gTiles then return gP0 + gPa * a + gPb * b end
    local fi, fj = (a + gHalfW) / gSu, (b + gHalfL) / gSl
    if fi < 0 then fi = 0 elseif fi > gNu then fi = gNu end
    if fj < 0 then fj = 0 elseif fj > gNv then fj = gNv end
    local i, j = floor(fi), floor(fj)
    if i >= gNu then i = gNu - 1 end
    if j >= gNv then j = gNv - 1 end
    local ti, tj = fi - i, fj - j
    local stride = gNv + 1
    local i0 = i * stride + j + 1
    local h00, h01, h10, h11 = H[i0], H[i0 + 1], H[i0 + stride], H[i0 + stride + 1]
    return (h00 * (1 - tj) + h01 * tj) * (1 - ti) + (h10 * (1 - tj) + h11 * tj) * ti
end

--[[ One ribbon from marker point (a0, b0) to (a1, b1): w metres wide, lifted y above the
     ground, ext metres longer at both ends. Its up side runs along the piece, so the texture's
     cross-section (along u) lies across it. Tilted along the piece by the ground under its
     two ends, and across it by the fitted plane. ]]
local function PlaceRibbon(c, a0, b0, a1, b1, w, y, ext)
    local da, db = a1 - a0, b1 - b0
    local len = sqrt(da * da + db * db)
    local h0, h1 = FitHeight(a0, b0), FitHeight(a1, b1)
    local sx, sz = (gUx * da + gVx * db) / len, (gUz * da + gVz * db) / len
    local gv = (h1 - h0) / len
    local am, bm = (a0 + a1) * 0.5, (b0 + b1) * 0.5
    SetOrigin(c, gOX + gUx * am + gVx * bm, gOY + (h0 + h1) * 0.5 + y, gOZ + gUz * am + gVz * bm)
    local long = len + 2 * ext
    local method = M.method
    if method == "axes" then
        -- right side across the piece, with the handedness of the engine's flat quads
        local rx, rz = hs * sz, -hs * sx
        local gu = gPa * (rx * gUx + rz * gUz) + gPb * (rx * gVx + rz * gVz)
        Frame(rx, rz, sx, sz, gu, gv)
        AxesMode(c)
        SetFrame(c)
        SetDims(c, w * flr, long * flu)
    else
        EulerMode(c)
        local yaw = YawToward(sx, sz)
        if method == "pitch" then
            SetAngles(c, HALF_PI - math.atan(gv), yaw)
            SetDims(c, w, long * sqrt(1 + gv * gv))
        else
            SetAngles(c, HALF_PI, yaw)
            SetDims(c, w, long)
        end
    end
    -- the texture only changes across the ribbon: a sliver of it along, so the GPU picks
    -- its size for the cross-section alone
    SetCoords(c, 0, 1, 0.49, 0.51)
end

-- a straight edge, cut into pieces that follow bumps when the marker is tiled; returns the
-- number of quads of the layer used so far
local function Edge(v, layer, k, a0, b0, a1, b1, w, y)
    local da, db = a1 - a0, b1 - b0
    local len = sqrt(da * da + db * db)
    if len < 0.01 then return k end
    local pieces = gTiles and max(1, ceil(len / SEG_BUMP_LEN)) or 1
    for p = 0, pieces - 1 do
        local t0, t1 = p / pieces, (p + 1) / pieces
        k = k + 1
        PlaceRibbon(Use(v, layer, k), a0 + da * t0, b0 + db * t0, a0 + da * t1, b0 + db * t1, w, y, 0)
    end
    return k
end

-- cos/sin around a circle in n steps (n + 1 entries, the last one closes it), kept per n
local unitCircles = {}
local function UnitCircle(n)
    local t = unitCircles[n]
    if not t then
        t = { cos = {}, sin = {} }
        for k = 0, n do
            local ang = 2 * math.pi * k / n
            t.cos[k + 1], t.sin[k + 1] = math.cos(ang), math.sin(ang)
        end
        unitCircles[n] = t
    end
    return t
end

-- pieces for a circle of radius R: few enough to be cheap, enough that the straight
-- pieces stay within SEG_SAG of the true circle (a multiple of 4, so it looks symmetric)
local function CircleSegments(R, lite)
    local sag = lite and SEG_SAG_LITE or SEG_SAG
    local n = SEG_MIN
    if R > sag then n = ceil(math.pi / math.acos(1 - sag / R)) end
    n = ceil(n / 4) * 4
    return max(SEG_MIN, min(lite and SEG_MAX_LITE or SEG_MAX, n))
end

local function LayoutLines(m, v, lift, lineOn, glowOn)
    local sv = GHM.sv
    local file = sv.lineDarkEdge and LINE_TEX.dark or LINE_TEX.plain
    if v.files.line ~= file then
        Trim(v, "line", 0) -- picked up again below with the other texture
        v.files.line = file
    end
    local width = GHM.Style(m, "lineWidth") or 0.15
    local w, gw = width / SEG_VISIBLE, width + GLOW_BAND
    local yLine, yGlow = lift + LIFT_LINE, lift + LIFT_GLOW
    local scale = GHM.Style(m, "sizeScale")
    local nl, ng = 0, 0
    -- the line lies just inside the area: its outer side is the exact edge (standing on
    -- the line = inside), like the game's own circles. The glow is centred on that edge.
    local e = width / 2
    if m.shape == "rect" then
        local hw, hl = (m.width or 8) * scale / 2, (m.length or 20) * scale / 2
        -- the line's centre runs e inside the edge; the long sides run on to the outer
        -- corners and the short ends stop at the long sides' inner edge: square corners,
        -- nothing drawn twice
        if lineOn then
            local lw, ll = max(0.05, hw - e), max(0.05, hl - e)
            nl = Edge(v, "line", nl, -lw, -hl, -lw, hl, w, yLine)
            nl = Edge(v, "line", nl, lw, -hl, lw, hl, w, yLine)
            nl = Edge(v, "line", nl, -lw + e, ll, lw - e, ll, w, yLine)
            nl = Edge(v, "line", nl, -lw + e, -ll, lw - e, -ll, w, yLine)
        end
        if glowOn then
            local ge = gw / 2
            ng = Edge(v, "glow", ng, -hw, -hl - ge, -hw, hl + ge, gw, yGlow)
            ng = Edge(v, "glow", ng, hw, -hl - ge, hw, hl + ge, gw, yGlow)
            ng = Edge(v, "glow", ng, -hw + ge, hl, hw - ge, hl, gw, yGlow)
            ng = Edge(v, "glow", ng, -hw + ge, -hl, hw - ge, -hl, gw, yGlow)
        end
    else
        local R = (m.radius or 8) * scale
        local n = CircleSegments(R, sv.liteMode or m.shape == "orb")
        local uc = UnitCircle(n)
        local co, si = uc.cos, uc.sin
        -- corners a little outside the circle and the middles of the pieces a little inside,
        -- by the same amount; each line piece runs past its corners just enough to close the
        -- outer notch between neighbours
        local half = math.pi / n
        local k2 = 2 / (1 + math.cos(half))
        local rl, rg = max(0.05, R - e) * k2, R * k2
        local ext = e * math.tan(half)
        for k = 1, n do
            local c0, s0, c1, s1 = co[k], si[k], co[k + 1], si[k + 1]
            if lineOn then
                nl = nl + 1
                PlaceRibbon(Use(v, "line", nl), rl * c0, rl * s0, rl * c1, rl * s1, w, yLine, ext)
            end
            if glowOn then
                ng = ng + 1
                PlaceRibbon(Use(v, "glow", ng), rg * c0, rg * s0, rg * c1, rg * s1, gw, yGlow, 0)
            end
        end
    end
    Trim(v, "line", nl)
    Trim(v, "glow", ng)
end

--[[ An orb between two fits: every quad moves with it, along the slope of the last fit
     (one engine call per quad). The offset is measured in render space, so it stays
     right even if the game moves the render space's origin in between. ]]
local function Slide(m)
    local dx, dz = (m.x - m.layX) * 0.01, (m.z - m.layZ) * 0.01 -- metres
    local rise = m.layPa * (dx * m.layUx + dz * m.layUz) + m.layPb * (dx * m.layVx + dz * m.layVz)
    local ox, oy, oz = WorldPositionToGuiRender3DPosition(m.x, m.layY + rise * 100, m.z)
    ox, oy, oz = ox - m.layOX, oy - m.layOY, oz - m.layOZ
    local v = m.visual
    for k = 1, #LAYERS do
        local list = v[LAYERS[k]]
        for i = 1, #list do
            local c = list[i]
            local x, y, z = c.ghmBX + ox, c.ghmBY + oy, c.ghmBZ + oz
            c.ghmX, c.ghmY, c.ghmZ = x, y, z
            c:Set3DRenderSpaceOrigin(x, y, z)
        end
    end
end

--[[ Lays the marker's quads on the ground. Vertex heights come from the learned
     terrain; a plane is fitted through the part that matters (the shape itself);
     if the ground is close to that plane the fill is one tilted quad, otherwise tiles.
     Layers that would be invisible (fill, outline or glow at 0%) get no quads at all.
     full = false (a still marker's regular refit): the outline is only laid out again
     if its ground fit changed, which most refits don't. ]]
function M.Layout(m, full)
    local sv = GHM.sv
    local v = m.visual
    local spanW, spanL = M.Span(m)
    local halfW, halfL = spanW / 2, spanL / 2
    local isRect = m.shape == "rect"
    local moving = m.shape == "orb" or m.following
    local ux, uz, vx, vz, yaw = MarkerAxes(m)
    local follow = sv.terrainFollow and GHM.Terrain
    local tilesOn = sv.terrainTiles and not sv.liteMode
    local refY = m.y
    local cx, cz = m.x, m.z
    -- this marker's own look (an ally's can differ from yours)
    local _, _, _, lookFill, lookLine, lookGlow = GHM.GetMarkerLook(m)
    v.additive = GHM.Style(m, "additiveGlow") and true or false
    local fillOn, lineOn, glowOn = lookFill > 0.001, lookLine > 0.001, lookGlow > 0.001

    local tile = moving and TILE_MOVING or TILE_STATIC
    local nu = max(2, min(MAX_TILES_SIDE, ceil(spanW / tile)))
    if M.method ~= "axes" and (m.crossSlope or 0) > 0.03 then
        -- pitch tilts tiles along their up side only: across the slope they step, so
        -- use narrower columns there (steps of ~15 cm at most)
        local tu = max(0.6, min(tile, 0.15 / m.crossSlope))
        nu = max(nu, min(MAX_TILES_U, ceil(spanW / tu)))
    end
    local nv = max(2, min(MAX_TILES_SIDE, ceil(spanL / tile)))
    if not tilesOn then
        -- one tilted texture only: a coarse grid is enough to fit its plane
        -- (about 25 ground lookups instead of up to ~170)
        nu, nv = min(nu, 4), min(nv, isRect and 6 or 4)
    end
    local su, sl = spanW / nu, spanL / nv
    local stride = nv + 1

    -- the part of the footprint that matters (shape + a little margin)
    local rIn = halfW * EDGE_FRACTION + 0.5
    local rIn2 = rIn * rIn
    local sizeScale = GHM.Style(m, "sizeScale")
    local wIn = (m.width or 0) * sizeScale / 2 + 0.5
    local lIn = (m.length or 0) * sizeScale / 2 + 0.5

    -- 1) ground height at every grid vertex
    for i = 0, nu do
        local a = -halfW + i * su
        for j = 0, nv do
            local b = -halfL + j * sl
            local h = follow and GHM.Terrain.Height(cx + (ux * a + vx * b) * 100, cz + (uz * a + vz * b) * 100, refY)
            H[i * stride + j + 1] = h and (h - refY) * 0.01 or false
        end
    end

    -- 1b) walk outwards from the centre: a vertex that jumps up or down more than a
    --     steep slope allows from its inner neighbour is another floor (the road under
    --     a bridge, the top of a wall): it is dropped and filled from the plane below
    local order = RingOrder(nu, nv)
    local ci, cj = nu * 0.5, nv * 0.5
    -- the walk starts from the known vertex nearest the centre
    local seed = 0
    for k = 1, #order do
        local h = H[order[k]]
        if h then
            seed = h
            break
        end
    end
    for k = 1, #order do
        local idx = order[k]
        local i = floor((idx - 1) / stride)
        local j = idx - 1 - i * stride
        local di, dj = i - ci, j - cj
        local ii = (di >= 1 and i - 1) or (di <= -1 and i + 1) or i
        local jj = (dj >= 1 and j - 1) or (dj <= -1 and j + 1) or j
        local h = H[idx]
        local inner, step
        if ii == i and jj == j then
            inner = seed -- the centre vertices: compare with the seed
            step = 2 * sqrt((di * su) ^ 2 + (dj * sl) ^ 2)
        else
            inner = E[ii * stride + jj + 1]
            step = sqrt(((i - ii) * su) ^ 2 + ((j - jj) * sl) ^ 2)
        end
        if h and abs(h - inner) > 0.6 + 1.2 * step then
            h = false
            H[idx] = false
        end
        E[idx] = h or inner
    end

    local known = 0
    local s0, sa, sb, saa, sab, sbb, sh, sah, sbh = 0, 0, 0, 0, 0, 0, 0, 0, 0
    for i = 0, nu do
        local a = -halfW + i * su
        for j = 0, nv do
            local b = -halfL + j * sl
            local h = H[i * stride + j + 1]
            if h then
                local relevant
                if isRect then relevant = abs(a) <= wIn and abs(b) <= lIn else relevant = a * a + b * b <= rIn2 end
                if relevant then
                    known = known + 1
                    s0 = s0 + 1; sa = sa + a; sb = sb + b
                    saa = saa + a * a; sab = sab + a * b; sbb = sbb + b * b
                    sh = sh + h; sah = sah + a * h; sbh = sbh + b * h
                end
            end
        end
    end

    -- 2) best plane through the shape; fill unknown vertices from it
    local p0, pa, pb = 0, 0, 0
    if known >= 3 then
        p0, pa, pb = GHM.Terrain.Solve3(s0, sa, sb, saa, sab, sbb, sh, sah, sbh, 1e-6 * s0)
    elseif known > 0 then
        p0 = sh / s0
    end
    local resid = 0
    for i = 0, nu do
        local a = -halfW + i * su
        for j = 0, nv do
            local b = -halfL + j * sl
            local idx = i * stride + j + 1
            local plane = p0 + pa * a + pb * b
            local h = H[idx]
            if h then
                local relevant
                if isRect then relevant = abs(a) <= wIn and abs(b) <= lIn else relevant = a * a + b * b <= rIn2 end
                if relevant then
                    local d = abs(h - plane)
                    if d > resid then resid = d end
                end
            else
                H[idx] = plane
            end
        end
    end

    -- 3) one tilted quad, or tiles?
    local mode = "plane"
    if follow and known >= 3 and tilesOn then
        if m.meshMode == "tiles" then
            if resid > PLANE_LEAVE then mode = "tiles" end
        elseif resid > PLANE_ENTER then
            mode = "tiles"
        end
        -- one quad can only follow a slope its drawing method can tilt to
        if M.method == "stepped" and (abs(pa) > 0.03 or abs(pb) > 0.03) then mode = "tiles" end
        if M.method == "pitch" and abs(pa) > 0.03 then mode = "tiles" end
    end
    m.meshMode, m.meshResid = mode, resid
    m.meshSlope = sqrt(pa * pa + pb * pb)
    -- narrower columns across the slope for the next layout (right away if it needs more)
    if M.method ~= "axes" and mode == "tiles" and abs(pa) > 0.03 then
        local tu = max(0.6, min(tile, 0.15 / abs(pa)))
        if min(MAX_TILES_U, ceil(spanW / tu)) > nu then m.layoutDirty = true end
    end
    m.crossSlope = abs(pa)
    if M.method == "pitch" and not isRect and known >= 3 then
        -- turn the circle so its up side runs up the slope (next layout)
        local gx, gz = pa * ux + pb * vx, pa * uz + pb * vz
        if gx * gx + gz * gz > 0.0004 then
            local want = YawToward(gx, gz)
            local d = (want - (m.tiltYaw or 0) + math.pi) % (2 * math.pi) - math.pi
            if abs(d) > 0.05 then
                m.tiltYaw = want
                m.layoutDirty = true
            end
        end
    end

    -- an orb: if the quads sliding along the last fit are within 1 cm of this one (even at
    -- the rim), keep sliding them; on even ground most refits end here
    if not full and m.shape == "orb" and m.layP0 then
        local dx, dz = (cx - m.layX) * 0.01, (cz - m.layZ) * 0.01
        local rise = m.layPa * (dx * m.layUx + dz * m.layUz) + m.layPb * (dx * m.layVx + dz * m.layVz)
        local off = (refY - m.layY) * 0.01 + p0 - m.layP0 - rise
        if abs(off) + (abs(pa - m.layPa) + abs(pb - m.layPb)) * halfW < 0.01 then
            Slide(m)
            return
        end
    end

    local lift = GHM.Style(m, "heightOffset")
    -- with the depth test on, markers at the same height would fight over the same
    -- pixels: keep each one a few mm apart (newer ones higher)
    if sv.useDepthBuffer then lift = lift + (v.seq % 8) * 0.005 end
    -- the centre in render space (render axes are the world's, in metres): every quad is
    -- placed from it, one engine conversion per layout
    local bx, by, bz = WorldPositionToGuiRender3DPosition(cx, refY, cz)
    local nf = 0
    if mode == "plane" then
        if fillOn then
            local gu, gv = pa, pb
            local qux, quz, qvx, qvz = ux, uz, vx, vz
            if not isRect and M.method == "axes" then
                -- circles: put "right" along the slope so both axes stay perpendicular (exact on any client)
                local gx, gz = pa * ux + pb * vx, pa * uz + pb * vz
                local gl = sqrt(gx * gx + gz * gz)
                if gl > 0.002 then
                    qux, quz = gx / gl, gz / gl
                    qvx, qvz = -hs * quz, hs * qux
                    gu, gv = gl, 0
                end
            end
            if M.method == "axes" then Frame(qux, quz, qvx, qvz, gu, gv) end
            nf = 1
            Place(Use(v, "fill", 1), bx, by + p0 + lift, bz, spanW, spanL, 0, 1, 0, 1, yaw, pb)
        end
        m.tileCount = nf
    elseif fillOn then
        local contentR = halfW * 0.97
        local rw = (m.width or 0) * sizeScale / 2
        local rl = (m.length or 0) * sizeScale / 2
        local flipU, flipV = sv.texFlipU, sv.texFlipV
        for i = 0, nu - 1 do
            local a0 = -halfW + i * su
            local a1 = a0 + su
            local nearA = (a1 < 0 and -a1) or (a0 > 0 and a0) or 0
            for j = 0, nv - 1 do
                local b0 = -halfL + j * sl
                local b1 = b0 + sl
                local nearB = (b1 < 0 and -b1) or (b0 > 0 and b0) or 0
                local needFill
                if isRect then
                    needFill = nearA <= rw + 0.3 and nearB <= rl + 0.3
                else
                    needFill = sqrt(nearA * nearA + nearB * nearB) < contentR
                end
                if needFill then
                    local i0 = i * stride + j + 1
                    local h00, h01 = H[i0], H[i0 + 1]
                    local h10, h11 = H[i0 + stride], H[i0 + stride + 1]
                    local hc = (h00 + h01 + h10 + h11) * 0.25
                    local gu = ((h10 + h11) - (h00 + h01)) / (2 * su)
                    local gv = ((h01 + h11) - (h00 + h10)) / (2 * sl)
                    if M.method == "axes" then Frame(ux, uz, vx, vz, gu, gv) end
                    local am, bm = (a0 + a1) * 0.5, (b0 + b1) * 0.5
                    -- (the see-through tiles don't overlap: overlaps would show as a brighter grid)
                    local l, r, t, bt = TexRect(a0, a1, b0, b1, spanW, spanL, flipU, flipV)
                    nf = nf + 1
                    Place(Use(v, "fill", nf), bx + ux * am + vx * bm, by + hc + lift, bz + uz * am + vz * bm, su, sl, l, r, t, bt, yaw, gv)
                end
            end
        end
        m.tileCount = nf
    else
        m.tileCount = 0
    end
    Trim(v, "fill", nf)
    -- the outline lies on the same fit as the fill: the plane, or the tiles' grid. A still
    -- marker's ground gets known a little better now and then: under 5 mm at the rim, the
    -- outline stays as it is
    if full or mode ~= "plane" or v.fitX ~= cx or v.fitZ ~= cz or v.fitY ~= refY or v.fitUx ~= ux or v.fitUz ~= uz
        or v.fitLift ~= lift or abs(p0 - v.fitP0) + (abs(pa - v.fitPa) + abs(pb - v.fitPb)) * halfW > 0.005 then
        v.fitX, v.fitZ, v.fitY, v.fitP0, v.fitPa, v.fitPb, v.fitUx, v.fitUz, v.fitLift = cx, cz, refY, p0, pa, pb, ux, uz, lift
        SetRibbonFit(bx, by, bz, ux, uz, vx, vz, p0, pa, pb, mode == "tiles", nu, nv, su, sl, halfW, halfL)
        LayoutLines(m, v, lift, lineOn, glowOn)
    end
    LayoutArrows(m, v, refY, lift, bx, by, bz)
    -- what Slide needs to move the quads along this fit
    m.layX, m.layZ, m.layY, m.layP0, m.layPa, m.layPb = cx, cz, refY, p0, pa, pb
    m.layUx, m.layUz, m.layVx, m.layVz = ux, uz, vx, vz
    m.layOX, m.layOY, m.layOZ = bx, by, bz
end

-- fit markers to the ground again now and then (see STILL_REFIT_MS); winding-up ones
-- turn with you, so they are laid out every frame; orbs slide in between fits
function M.Update(m, now)
    local full = m.following or m.layoutDirty or not m.nextLayout
    if full or now >= m.nextLayout then
        m.layoutDirty = false -- (Layout may ask for another pass)
        if m.shape == "orb" then m.y = GHM.GroundAt(m.x, m.z, m.y) end -- the ground where it has got to
        M.Layout(m, full)
        m.nextLayout = now + (m.shape == "orb" and ORB_REFIT_MS or STILL_REFIT_MS)
    elseif m.shape == "orb" and now - (m.slideT or 0) >= SLIDE_MS then
        m.slideT = now
        Slide(m)
    end
end

-- one layer's colour, sent only when its opacity changed (v.cr = nil: all layers again)
local function Tint(v, layer, key, r, g, b, a)
    if v[key] == a then return end
    v[key] = a
    local list = v[layer]
    for i = 1, #list do list[i]:SetColor(r, g, b, a) end
end

function M.SetColors(m, r, g, b, fillA, lineA, glowA)
    local v = m.visual
    if v.cr ~= r or v.cg ~= g or v.cb ~= b then
        v.cr, v.cg, v.cb = r, g, b
        v.aFill, v.aLine, v.aGlow, v.aArrow = nil, nil, nil, nil
    end
    Tint(v, "fill", "aFill", r, g, b, fillA)
    -- the outline is solid at 100%; above it, it only stays solid longer while fading out
    -- (and needs no colour changes meanwhile)
    Tint(v, "line", "aLine", r, g, b, min(1, lineA))
    Tint(v, "glow", "aGlow", r, g, b, glowA)
    -- orb direction arrows: the marker's colour with a black outline, as visible as its outline or fill
    local arrowA = min(1, max(lineA, fillA))
    if v.aArrow ~= arrowA then
        Tint(v, "arrow", "aArrow", r, g, b, arrowA)
        local list = v.arrowOut
        for i = 1, #list do list[i]:SetColor(0, 0, 0, arrowA) end
    end
end

-- depth buffer / blend mode / glow / size changed in the settings
function M.RefreshSettings(markers)
    local depth = GHM.sv.useDepthBuffer
    for _, m in ipairs(markers) do
        local v = m.visual
        local glowBlend = GHM.Style(m, "additiveGlow") and TEX_BLEND_MODE_ADD or TEX_BLEND_MODE_ALPHA
        for _, layer in ipairs(LAYERS) do
            for _, c in ipairs(v[layer]) do
                c:Set3DRenderSpaceUsesDepthBuffer(depth)
                if layer == "glow" then c:SetBlendMode(glowBlend) end
            end
        end
        v.cr = nil
        m.layoutDirty = true
    end
end
