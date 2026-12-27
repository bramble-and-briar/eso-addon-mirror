GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

--[[
  Mesh.lua - draws a marker so it lies on the ground.

  A marker is drawn with textured quads in the 3D UI space:
   - the outline is a chain of thin ribbons, each piece lying on the learned ground
     under it, so the line runs up and down with hills, stairs and ditches.
   - the fill is one tilted quad where the ground is even. Elsewhere it is made of
     triangles that share their corners with the outline and with each other.
   - orbs also carry arrows showing which way they fly.

  Quads are tilted by setting their axes directly (Set3DRenderSpaceRight/Up/
  Forward). M.Probe() checks at load that the engine accepts this. If it doesn't,
  they are tilted with angles instead (along their length only).
]]
local M = {}
GHM.Mesh = M

local WM = WINDOW_MANAGER
local sqrt, abs, floor, ceil, min, max = math.sqrt, math.abs, math.floor, math.ceil, math.min, math.max
local HALF_PI = math.pi / 2

local TEX_DIR = "GroundHealMarkers/textures/"
-- the ability's edge sits at 90% of the texture's half-width (room for the glow outside)
local EDGE_FRACTION = 0.90
local RECT_BASE_W, RECT_BASE_L = 8, 20                 -- m: a rectangle of unknown size
local RECT_TEX_W, RECT_TEX_L = 10.870 / 8, 21.739 / 20 -- rect_fill.dds: its size / the rectangle in it
local TRI_TEX, TRI_PART = TEX_DIR .. "tri_fill.dds", 112 / 128 -- the triangle takes this part of its texture
local RECT_STEP, RECT_STEP_MOVING = 1.4, 2.5 -- m between a rectangle's ground heights (moving: while winding up)
local PLANE_PASSES, PLANE_OFF = 3, 0.2      -- fitting the flat fill; m: heights this far off it count half
local BEND_ENTER, BEND_LEAVE = 0.12, 0.09    -- m: how uneven the ground must be to bend the fill / to stop
local JOINT = 1.5                            -- how much neighbouring line pieces overlap (see JointExt)
local FILL_CORNERS, FILL_RINGS = 24, 2       -- a bent circle's fill: about this many corners around, rings at most
local LIFT_GLOW, LIFT_LINE = 0.01, 0.02     -- m: keeps the layers in a fixed order
-- fill: one quad, or triangles · glow, line: the outline's ribbons · arrows: orbs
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
       "axes"    quads tilted by setting their axes: follows any slope exactly
       "pitch"   quads tilted with Set3DRenderSpaceOrientation (what 1.4 used to turn the
                 rectangle): follows the slope along each quad's up side, level across it
       "stepped" level quads at their own heights ]]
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
        how = "slopes: stepped pieces"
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
-- pooled control happened to be created first, so where two markers of many quads overlap,
-- each quad picked its own order and the overlap looked blocky.
local visualSeq = 0
local LAYER_LEVEL = { fill = 1, glow = 2, line = 3, arrowOut = 4, arrow = 5 }
local LEVELS_PER_MARKER = 5

function M.NewVisual()
    visualSeq = visualSeq + 1
    return {
        files = { fill = TRI_TEX, glow = GLOW_TEX, line = LINE_TEX.plain,
                  arrow = TEX_DIR .. "arrow_fill.dds", arrowOut = TEX_DIR .. "arrow_outline.dds" },
        fill = {}, glow = {}, line = {}, arrow = {}, arrowOut = {},
        rim = {}, -- the outline's heights (see HoldRim)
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

-- the layer's quads show another texture from now on
local function SetFile(v, layer, file)
    if v.files[layer] ~= file then
        Trim(v, layer, 0)
        v.files[layer] = file
    end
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

--[[ Turns and sizes one quad whose up side runs along the horizontal unit vector (sx, sz) and
     rises gv per metre; its right side is straight across and rises gu per metre (axes only).
     w, h: its footprint (m). Pitch: tilted along its up side (pitch below 90 degrees lifts
     the up side, whatever the engine's handedness). Stepped: flat. ]]
local function Turn(c, sx, sz, gu, gv, w, h)
    local method = M.method
    if method == "axes" then
        Frame(hs * sz, -hs * sx, sx, sz, gu, gv) -- (the handedness of the engine's flat quads)
        AxesMode(c)
        SetFrame(c)
        SetDims(c, w * flr, h * flu)
        return
    end
    EulerMode(c)
    if method ~= "pitch" then gv = 0 end
    SetAngles(c, HALF_PI - math.atan(gv), YawToward(sx, sz))
    SetDims(c, w, h * sqrt(1 + gv * gv))
end

-- a level square quad turned by yaw (/ghm dots)
function M.PlaceFlat(c, ox, oy, oz, size, yaw)
    SetOrigin(c, ox, oy, oz)
    EulerMode(c)
    SetAngles(c, HALF_PI, yaw)
    SetDims(c, size, size)
    SetCoords(c, 0, 1, 0, 1)
end

------------------------------------------------------------------------
-- The ground under a marker (1.9.0)
------------------------------------------------------------------------
--[[ Up to 1.8.1 a marker was one flat, tilted plane. Real ground is hardly ever that even:
     measured on 86,000 points of ground walked in game, that outline ran more than 25 cm
     above or below the ground along 41% of its length. Now every piece of the outline takes
     the learned height of its own spot.

     Heights are looked up from the centre outwards, each one near the height expected from
     the spots further in. That finds the right floor on steep slopes, on bridges and under
     them. Where nothing is known, or only another floor (the road under a bridge), the
     marker carries on along the slope it has there.

     Coordinates: (a, b) metres from the centre along the marker's axes; heights in metres
     from its reference height m.y. ]]
local gOX, gOY, gOZ = 0, 0, 0             -- the centre in render space (metres, the world's axes)
local gCX, gCZ, gRefY = 0, 0, 0           -- the centre in the world (cm)
local gUx, gUz, gVx, gVz = 1, 0, 0, 1     -- the marker's axes
local gP0, gPa, gPb, gResid = 0, 0, 0, 0  -- the plane through all the heights; its largest miss
local gFollow = false
local REACH, REACH_SLOPE = 3, 1.2         -- m, + m per m: a height further off the expected one is another floor
local WALK_BASE, WALK_SLOPE = 0.5, 0.9    -- m, + m per m: closer to it than this, it is surely the same one
local GUESS_SLOPE = 0.5                   -- m per m: a slope carried on over unknown ground is this steep at most
local PA, PB, PH, PW, gN = {}, {}, {}, {}, 0 -- this layout's heights, for the plane
local gArea = 1                              -- how much of the area the points looked up next stand for
local function Point(a, b, h)
    gN = gN + 1
    PA[gN], PB[gN], PH[gN], PW[gN] = a, b, h, gArea
    return h
end

-- height at (a, b), or nil: nothing known there, or it is another floor than one near `near`
local function Look(a, b, near, reach)
    if not gFollow then return nil end
    local h = GHM.Terrain.Height(gCX + (gUx * a + gVx * b) * 100, gCZ + (gUz * a + gVz * b) * 100, gRefY + near * 100)
    if not h then return nil end
    h = (h - gRefY) * 0.01
    if abs(h - near) > reach then return nil end
    return h
end

--[[ The height of a spot `len` metres further out than one of height h0. A height that no slope
     leads to is taken when it is the ground next to ours (a ledge, a drop), but not when that
     floor also runs over or under the spot further in: then it is a bridge, or a road below one. ]]
local function LookOut(a0, b0, h0, a, b, near, len)
    local slope = WALK_BASE + WALK_SLOPE * len
    local h = Look(a, b, near, REACH + REACH_SLOPE * len)
    if not h or (abs(h - near) >= slope and abs(h - h0) >= slope
        and GHM.Terrain.HasFloor(gCX + (gUx * a0 + gVx * b0) * 100, gCZ + (gUz * a0 + gVz * b0) * 100, gRefY + h * 100, slope * 100)) then
        local rise = GUESS_SLOPE * len
        h = max(h0 - rise, min(h0 + rise, near))
    end
    return Point(a, b, h)
end

local function FitPlane()
    for pass = 1, PLANE_PASSES do
        local s, sa, sb, saa, sab, sbb, sh, sah, sbh = 0, 0, 0, 0, 0, 0, 0, 0, 0
        for k = 1, gN do
            local a, b, h, w = PA[k], PB[k], PH[k], PW[k]
            if pass > 1 then -- what is far off the first plane (a ledge, a rock) counts less
                local d = (h - gP0 - gPa * a - gPb * b) / PLANE_OFF
                w = w / (1 + d * d)
            end
            local wa, wb = w * a, w * b
            s = s + w; sa = sa + wa; sb = sb + wb
            saa = saa + wa * a; sab = sab + wa * b; sbb = sbb + wb * b
            sh = sh + w * h; sah = sah + wa * h; sbh = sbh + wb * h
        end
        gP0, gPa, gPb = GHM.Terrain.Solve3(s, sa, sb, saa, sab, sbb, sh, sah, sbh, 1e-6 * s)
        gResid = 0
        for k = 1, gN do
            local d = abs(PH[k] - gP0 - gPa * PA[k] - gPb * PB[k])
            if d > gResid then gResid = d end
        end
        if gResid < BEND_LEAVE then return end -- even ground: done
    end
end

--[[ The outline's heights, kept from layout to layout: rim[k] height, rim[-k] rise per metre
     outwards. Learned ground gets known a little better all the time; under RIM_HOLD a height
     stays as it was, so its two pieces needn't be sent to the game again. ]]
local RIM_HOLD, RIM_SLOPE_HOLD, MAX_TILT = 0.01, 0.03, 1
local function HoldRim(rim, k, h, slope)
    local h0, s0 = rim[k], rim[-k]
    if not h0 or abs(h - h0) > RIM_HOLD then rim[k] = h end
    slope = max(-MAX_TILT, min(MAX_TILT, slope)) -- (a ledge would turn the line on its side)
    if not s0 or abs(slope - s0) > RIM_SLOPE_HOLD then rim[-k] = slope end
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

local RING_STEP = 4         -- m: a circle's inner rings are at most this far apart
local RINGS = {}            -- RINGS[j]: heights around inner ring j ([0] .. [n], the last one closes it)
local gRings, gC0 = 1, 0    -- rings up to and with the outline; height of the centre

-- height on inner ring j (0 = the centre) at t of a full turn
local function RingHeight(j, t)
    if j < 1 then return gC0 end
    local ring = RINGS[j]
    local p = t * ring.n
    local i = floor(p)
    return ring[i] + ((ring[i + 1] or ring[0]) - ring[i]) * (p - i)
end

-- the height to expect one ring further out than j at t: on along the slope from ring j - 1
local function Expect(j, t)
    if j < 1 then return gC0 end
    return 2 * RingHeight(j, t) - RingHeight(j - 1, t)
end

-- a circle: centre, inner rings, then the n corners of its outline
local function CircleGround(v, R, n)
    gRings = max(1, ceil(R / RING_STEP))
    local dr = R / gRings
    gArea = dr / 8 -- (areas in units of 2 pi dr)
    gC0 = Point(0, 0, Look(0, 0, 0, 9) or 0)
    for j = 1, gRings - 1 do
        local ring = RINGS[j]
        if not ring then ring = {}; RINGS[j] = ring end
        local r = j * dr
        ring.n = r < 6 and 12 or 24
        gArea = r / ring.n
        local uc = UnitCircle(ring.n)
        for i = 0, ring.n - 1 do
            local co, si, t = uc.cos[i + 1], uc.sin[i + 1], i / ring.n
            ring[i] = LookOut((r - dr) * co, (r - dr) * si, RingHeight(j - 1, t), r * co, r * si, Expect(j - 1, t), dr)
        end
        ring[ring.n] = ring[0]
    end
    local uc, rim = UnitCircle(n), v.rim
    if rim.n ~= n then rim = { n = n }; v.rim = rim end
    gArea = R / 2 / n
    for k = 1, n do
        local co, si, t = uc.cos[k], uc.sin[k], (k - 1) / n
        local h1 = RingHeight(gRings - 1, t)
        local h = LookOut((R - dr) * co, (R - dr) * si, h1, R * co, R * si, Expect(gRings - 1, t), dr)
        HoldRim(rim, k, h, (h - h1) / dr)
    end
    rim[n + 1], rim[-n - 1] = rim[1], rim[-1]
    FitPlane()
end

-- a rectangle: a grid of ground heights, indexed i * (nv + 1) + j + 1
local H = {}
local gNu, gNv = 1, 1

-- grid vertices sorted from the centre outwards, each with its neighbour further in (kept per grid size)
local gridOrders = {}
local function GridOrder(nu, nv)
    local key = nu * 1000 + nv
    local order = gridOrders[key]
    if order then return order end
    local ci, cj = nu * 0.5, nv * 0.5
    order = {}
    for i = 0, nu do
        for j = 0, nv do
            local di, dj = i - ci, j - cj
            order[#order + 1] = { i = i, j = j, ring = max(abs(di), abs(dj)), idx = i * (nv + 1) + j + 1,
                ii = (di >= 1 and i - 1) or (di <= -1 and i + 1) or i, jj = (dj >= 1 and j - 1) or (dj <= -1 and j + 1) or j }
        end
    end
    table.sort(order, function(p, q)
        if p.ring ~= q.ring then return p.ring < q.ring end
        return p.idx < q.idx
    end)
    gridOrders[key] = order
    return order
end

local function RectGround(hw, hl, step)
    local nu, nv = 2 * max(1, ceil(hw / step)), 2 * max(1, ceil(hl / step)) -- even: a vertex in the centre
    local su, sl = 2 * hw / nu, 2 * hl / nv
    gNu, gNv = nu, nv
    local order = GridOrder(nu, nv)
    gArea = 1
    for k = 1, #order do
        local o = order[k]
        local a, b = o.i * su - hw, o.j * sl - hl
        if k == 1 then
            H[o.idx] = Point(a, b, Look(a, b, 0, 9) or 0)
        else
            local a0, b0 = o.ii * su - hw, o.jj * sl - hl
            local h0 = H[o.ii * (nv + 1) + o.jj + 1]
            H[o.idx] = LookOut(a0, b0, h0, a, b, h0, sqrt((a - a0) ^ 2 + (b - b0) ^ 2))
        end
    end
    FitPlane()
end

------------------------------------------------------------------------
-- The outline (1.8.0): a chain of ribbons (see LINE_TEX)
------------------------------------------------------------------------
--[[ One ribbon from marker point (a0, b0) at height h0 to (a1, b1) at h1: w metres wide,
     lifted y above the ground, ext metres longer at both ends. Its up side runs along the
     piece, so the texture's cross-section (along u) lies across it. slope: how the ground
     rises across it, per metre towards the marker's outside (oa, ob). ]]
local function PlaceRibbon(c, a0, b0, h0, a1, b1, h1, oa, ob, slope, w, y, ext)
    local da, db = a1 - a0, b1 - b0
    local len = sqrt(da * da + db * db)
    local am, bm = (a0 + a1) * 0.5, (b0 + b1) * 0.5
    SetOrigin(c, gOX + gUx * am + gVx * bm, gOY + (h0 + h1) * 0.5 + y, gOZ + gUz * am + gVz * bm)
    local sx, sz = (gUx * da + gVx * db) / len, (gUz * da + gVz * db) / len
    -- does the quad's right side (hs * sz, -hs * sx) point outwards or inwards?
    if hs * (sz * (gUx * oa + gVx * ob) - sx * (gUz * oa + gVz * ob)) < 0 then slope = -slope end
    Turn(c, sx, sz, slope, (h1 - h0) / len, w, len + 2 * ext)
    -- the texture only changes across the ribbon: a sliver of it along, so the GPU picks
    -- its size for the cross-section alone
    SetCoords(c, 0, 1, 0.49, 0.51)
end

--[[ How much further a line piece runs at both ends (seen from above), half its width e: where
     the tilt across the line changes along it (from t0 to t1), neighbours' ends differ by up to
     e times that in height, and a slit would show between them. Nothing on even ground, and
     less on a steep piece (grade), which would shoot far past its corner. ]]
local function JointExt(e, t0, t1, grade)
    return e * min(1, JOINT * abs(t1 - t0)) / (1 + grade * grade)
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

local function CircleOutline(v, R, n, width, yLine, yGlow, lineOn, glowOn)
    local uc, rim = UnitCircle(n), v.rim
    local co, si = uc.cos, uc.sin
    -- the line lies just inside the area: its outer side is the exact edge (standing on
    -- the line = inside), like the game's own circles. The glow is centred on that edge.
    local e = width / 2
    -- corners a little outside the circle and the middles of the pieces a little inside,
    -- by the same amount; each line piece runs past its corners just enough to close the
    -- outer notch between neighbours
    local half = math.pi / n
    local k2 = 2 / (1 + math.cos(half))
    local rl, rg = max(0.05, R - e) * k2, R * k2
    local ext = e * math.tan(half)
    local perPiece = n / (2 * math.pi * rl)
    for k = 1, n do
        local c0, s0, c1, s1 = co[k], si[k], co[k + 1], si[k + 1]
        local h0, h1, t0, t1 = rim[k], rim[k + 1], rim[-k], rim[-k - 1]
        local slope = (t0 + t1) * 0.5
        if lineOn then
            PlaceRibbon(Use(v, "line", k), rl * c0, rl * s0, h0, rl * c1, rl * s1, h1, c0 + c1, s0 + s1, slope, width / SEG_VISIBLE, yLine, ext + JointExt(e, t0, t1, (h1 - h0) * perPiece))
        end
        if glowOn then
            PlaceRibbon(Use(v, "glow", k), rg * c0, rg * s0, h0, rg * c1, rg * s1, h1, c0 + c1, s0 + s1, slope, width + GLOW_BAND, yGlow, 0)
        end
    end
    return n
end

--[[ One side of a rectangle: ribbons along its grid vertices. off: how far inside the edge
     its middle runs; cut: how much shorter (or longer, < 0) than the edge it is at both ends. ]]
local function Side(v, layer, k, hw, hl, long, sign, off, cut, w, y)
    local n, half, other = long and gNv or gNu, long and hl or hw, long and hw or hl
    local stride = gNv + 1
    local step, inStep = 2 * half / n, 2 * other / (long and gNu or gNv)
    local edge = sign > 0 and (long and gNu or gNv) or 0
    local at = sign * (other - off)
    for p = 0, n - 1 do
        local i0, i1, in0, in1 -- the piece's two grid vertices and their neighbours further in
        if long then
            i0 = edge * stride + p + 1
            i1, in0 = i0 + 1, i0 - sign * stride
            in1 = in0 + 1
        else
            i0 = p * stride + edge + 1
            i1, in0 = i0 + stride, i0 - sign
            in1 = in0 + stride
        end
        local h0, h1 = H[i0], H[i1]
        local t0, t1 = (h0 - H[in0]) / inStep, (h1 - H[in1]) / inStep
        local slope = (t0 + t1) * 0.5
        local s0, s1, grade = p * step - half, (p + 1) * step - half, (h1 - h0) / step
        local ext = layer == "line" and JointExt(off, t0, t1, grade) or 0
        local short = cut + ext -- the outer ends stay where they belong
        if p == 0 then s0, h0 = s0 + short, h0 + grade * short end
        if p == n - 1 then s1, h1 = s1 - short, h1 - grade * short end
        k = k + 1
        if long then
            PlaceRibbon(Use(v, layer, k), at, s0, h0, at, s1, h1, sign, 0, slope, w, y, ext)
        else
            PlaceRibbon(Use(v, layer, k), s0, at, h0, s1, at, h1, 0, sign, slope, w, y, ext)
        end
    end
    return k
end

local function RectOutline(v, hw, hl, width, yLine, yGlow, lineOn, glowOn)
    local nl, ng = 0, 0
    -- the long sides run on to the outer corners and the short ends stop at the long sides'
    -- inner edge: square corners, nothing drawn twice
    if lineOn then
        local w, e = width / SEG_VISIBLE, width / 2
        for sign = -1, 1, 2 do
            nl = Side(v, "line", nl, hw, hl, true, sign, e, 0, w, yLine)
            nl = Side(v, "line", nl, hw, hl, false, sign, e, width, w, yLine)
        end
    end
    if glowOn then
        local w = width + GLOW_BAND
        for sign = -1, 1, 2 do
            ng = Side(v, "glow", ng, hw, hl, true, sign, 0, -w / 2, w, yGlow)
            ng = Side(v, "glow", ng, hw, hl, false, sign, 0, w / 2, w, yGlow)
        end
    end
    return nl, ng
end

------------------------------------------------------------------------
-- The fill: one tilted quad on even ground, else triangles that bend with it
------------------------------------------------------------------------
-- the whole area as one quad on the fitted plane; w, l: its texture's footprint (m)
local function PlaneFill(v, file, round, w, l, y)
    SetFile(v, "fill", file)
    local c = Use(v, "fill", 1)
    SetOrigin(c, gOX, gOY + gP0 + y, gOZ)
    local sx, sz, gu, gv = gVx, gVz, gPa, gPb
    if hs * (sz * gUx - sx * gUz) < 0 then gu = -gu end
    if round and M.method == "axes" then
        -- a circle can be turned freely: its up side straight up the slope keeps both sides
        -- perpendicular (exact on any client)
        local gx, gz = gPa * gUx + gPb * gVx, gPa * gUz + gPb * gVz
        local g = sqrt(gx * gx + gz * gz)
        if g > 0.002 then sx, sz, gu, gv = gx / g, gz / g, 0, g end
    end
    Turn(c, sx, sz, gu, gv, w, l)
    SetCoords(c, 0, 1, 0, 1)
    return 1
end

-- a texture whose top belongs at the quad's up side (/ghm flipv: this client has it upside down)
local function Upright(c)
    if GHM.sv.texFlipV then SetCoords(c, 0, 1, 1, 0) else SetCoords(c, 0, 1, 0, 1) end
end

--[[ A triangle: its base from (a0, b0) to (a1, b1), its tip at (a2, b2), heights h0, h1, h2.
     Drawn with a quad whose texture holds a triangle. The quad's up side runs from the middle
     of the base to the tip, its right side along the base, so the three corners are exactly on
     the ground and neighbours share their edges: no gaps, no overlaps. ]]
local function Triangle(c, a0, b0, h0, a1, b1, h1, a2, b2, h2, y)
    local am, bm, hm = (a0 + a1) * 0.5, (b0 + b1) * 0.5, (h0 + h1) * 0.5
    local da, db = a2 - am, b2 - bm
    local len, base = sqrt(da * da + db * db), sqrt((a1 - a0) ^ 2 + (b1 - b0) ^ 2)
    local sx, sz = (gUx * da + gVx * db) / len, (gUz * da + gVz * db) / len
    local gu = (h1 - h0) / base
    local bx, bz = gUx * (a1 - a0) + gVx * (b1 - b0), gUz * (a1 - a0) + gVz * (b1 - b0)
    if hs * (sz * bx - sx * bz) < 0 then gu = -gu end
    am, bm = (am + a2) * 0.5, (bm + b2) * 0.5
    SetOrigin(c, gOX + gUx * am + gVx * bm, gOY + (hm + h2) * 0.5 + y, gOZ + gUz * am + gVz * bm)
    Turn(c, sx, sz, gu, (h2 - hm) / len, base / TRI_PART, len / TRI_PART)
    Upright(c)
end

--[[ A circle: rings of triangles between (some of) the ground rings of CircleGround, and a fan
     in the middle. The outer corners are corners of the outline. Each ring is turned half a step
     against the next, so all triangles are even-sided and the quads' sides perpendicular. ]]
local FA, FB, FH = {}, {}, {} -- corners of the ring drawn last (FA[0] .. FA[nk])
local NA, NB, NH = {}, {}, {} -- and of the one being drawn
local function RingFill(v, R, n, y)
    SetFile(v, "fill", TRI_TEX)
    local every = max(1, min(3, floor(n / FILL_CORNERS + 0.5)))
    while n % every ~= 0 do every = every - 1 end
    local nk = n / every
    local uc, rim = UnitCircle(2 * nk), v.rim
    local nf, off = 0, 1
    local by = max(1, floor(gRings / FILL_RINGS + 0.5))
    for j = gRings, 1, -by do
        local r = R * j / gRings
        off = 1 - off -- in half steps
        local pa, pb, ph -- the corner before
        for k = 0, nk do
            local at = (2 * k + off) % (2 * nk)
            local a, b = r * uc.cos[at + 1], r * uc.sin[at + 1]
            local h = j == gRings and rim[(k % nk) * every + 1] or RingHeight(j, at / (2 * nk))
            if j < gRings then
                -- this corner is the tip of the triangle on the outer ring's edge around it
                local q = off == 1 and k or k - 1 -- the outer edge starts at this corner
                if k < nk then
                    q = q % nk
                    nf = nf + 1
                    Triangle(Use(v, "fill", nf), FA[q], FB[q], FH[q], FA[q + 1], FB[q + 1], FH[q + 1], a, b, h, y)
                end
                if pa then -- and the edge from the corner before carries one with its tip on the outer ring
                    local o = off == 1 and k or k - 1
                    nf = nf + 1
                    Triangle(Use(v, "fill", nf), pa, pb, ph, a, b, h, FA[o], FB[o], FH[o], y)
                end
            end
            if j <= by and pa then
                nf = nf + 1
                Triangle(Use(v, "fill", nf), pa, pb, ph, a, b, h, 0, 0, gC0, y)
            end
            pa, pb, ph = a, b, h
            NA[k], NB[k], NH[k] = a, b, h
        end
        FA, NA = NA, FA; FB, NB = NB, FB; FH, NH = NH, FH
    end
    return nf
end

-- a rectangle: every two by two grid cells, four triangles with their tips in the middle
-- (even-sided, so the quads' sides stay perpendicular)
local function GridFill(v, hw, hl, y)
    SetFile(v, "fill", TRI_TEX)
    local su, sl, stride = 2 * hw / gNu, 2 * hl / gNv, gNv + 1
    local nf = 0
    for i = 0, gNu - 2, 2 do
        local a0, a1 = i * su - hw, (i + 2) * su - hw
        for j = 0, gNv - 2, 2 do
            local b0, b1 = j * sl - hl, (j + 2) * sl - hl
            local i0 = i * stride + j + 1
            local h00, h01, h10, h11 = H[i0], H[i0 + 2], H[i0 + 2 * stride], H[i0 + 2 * stride + 2]
            local am, bm, hm = a0 + su, b0 + sl, H[i0 + stride + 1]
            Triangle(Use(v, "fill", nf + 1), a0, b0, h00, a1, b0, h10, am, bm, hm, y)
            Triangle(Use(v, "fill", nf + 2), a1, b0, h10, a1, b1, h11, am, bm, hm, y)
            Triangle(Use(v, "fill", nf + 3), a1, b1, h11, a0, b1, h01, am, bm, hm, y)
            Triangle(Use(v, "fill", nf + 4), a0, b1, h01, a0, b0, h00, am, bm, hm, y)
            nf = nf + 4
        end
    end
    return nf
end

--[[ Orb direction arrows (1.7.0): six arrows in two rows of three inside the circle, pointing
     the way the orb travels. Each lies on the learned ground under it, tilted with it
     (1.9.0, they used to be level), a few cm above the marker's own layers. ]]
local ARROW_SPOTS = { { -0.45, 0.36 }, { 0, 0.42 }, { 0.45, 0.36 }, { -0.45, -0.36 }, { 0, -0.30 }, { 0.45, -0.36 } } -- {across, along} x radius
local ARROW_SIZE = 0.22      -- x radius (m): 1.8 m arrows on an 8 m orb (1.7.2, was 0.30)
local ARROW_LIFT = 0.04      -- m above the ground (outline), fill another 1.2 cm above it

local function LayoutArrows(m, v, lift)
    if m.shape ~= "orb" or GHM.sv.orbArrows == false then
        Trim(v, "arrow", 0)
        Trim(v, "arrowOut", 0)
        return
    end
    local fx, fz = m.fwdX or 0, m.fwdZ or 1
    local fl = sqrt(fx * fx + fz * fz)
    if fl < 1e-6 then fx, fz, fl = 0, 1, 1 end
    fx, fz = fx / fl, fz / fl
    local rx, rz = hs * fz, -hs * fx
    local R = (m.radius or 8) * GHM.Style(m, "sizeScale")
    local size = R * ARROW_SIZE
    local function At(dx, dz) -- world metres from the centre
        local a, b = dx * gUx + dz * gUz, dx * gVx + dz * gVz
        local plane = gP0 + gPa * a + gPb * b
        return Look(a, b, plane, 1 + gResid) or plane
    end
    for k, s in ipairs(ARROW_SPOTS) do
        local dx, dz = (rx * s[1] + fx * s[2]) * R, (rz * s[1] + fz * s[2]) * R
        local q = size * 0.5
        local front, back = At(dx + fx * q, dz + fz * q), At(dx - fx * q, dz - fz * q)
        local right, left = At(dx + rx * q, dz + rz * q), At(dx - rx * q, dz - rz * q)
        local oy = gOY + (front + back + right + left) * 0.25 + lift + ARROW_LIFT
        for layer = 0, 1 do
            local c = Use(v, layer == 0 and "arrowOut" or "arrow", k)
            SetOrigin(c, gOX + dx, oy + layer * 0.012, gOZ + dz)
            Turn(c, fx, fz, (right - left) / size, (front - back) / size, size, size)
            Upright(c)
        end
    end
end

--[[ An orb between two fits: every quad moves with it, along the slope of the last fit
     (one engine call per quad). The offset is measured in render space, so it stays
     right even if the game moves the render space's origin in between. ]]
local function Slide(m)
    local dx, dz = (m.x - m.layX) * 0.01, (m.z - m.layZ) * 0.01 -- metres
    local ox, oy, oz = WorldPositionToGuiRender3DPosition(m.x, m.layY + (m.laySx * dx + m.laySz * dz) * 100, m.z)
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

--[[ Lays the marker's quads on the ground: heights first, then the outline, the fill and
     the arrows. Layers that would be invisible (fill, outline or glow at 0%) get no quads. ]]
function M.Layout(m)
    local sv = GHM.sv
    local v = m.visual
    local isRect = m.shape == "rect"
    local scale = GHM.Style(m, "sizeScale")
    local yaw
    gUx, gUz, gVx, gVz, yaw = MarkerAxes(m)
    gCX, gCZ, gRefY = m.x, m.z, m.y
    gOX, gOY, gOZ = WorldPositionToGuiRender3DPosition(gCX, gRefY, gCZ)
    gFollow = sv.terrainFollow and GHM.Terrain ~= nil
    gN = 0

    -- 1) the ground
    local R, n, hw, hl
    if isRect then
        hw, hl = (m.width or RECT_BASE_W) * scale / 2, (m.length or RECT_BASE_L) * scale / 2
        RectGround(hw, hl, m.following and RECT_STEP_MOVING or RECT_STEP)
    else
        R = (m.radius or 8) * scale
        n = CircleSegments(R, sv.liteMode or m.shape == "orb")
        CircleGround(v, R, n)
    end
    m.meshSlope, m.meshResid = sqrt(gPa * gPa + gPb * gPb), gResid
    if M.method == "pitch" and not isRect and m.meshSlope > 0.02 then
        -- turn the circle so its up side runs up the slope (next layout)
        local want = YawToward(gPa * gUx + gPb * gVx, gPa * gUz + gPb * gVz)
        if abs((want - yaw + math.pi) % (2 * math.pi) - math.pi) > 0.05 then
            m.tiltYaw = want
            m.layoutDirty = true
        end
    end

    -- 2) this marker's own look (an ally's can differ from yours)
    local _, _, _, lookFill, lookLine, lookGlow = GHM.GetMarkerLook(m)
    v.additive = GHM.Style(m, "additiveGlow") and true or false
    local lineOn, glowOn = lookLine > 0.001, lookGlow > 0.001
    local lift = GHM.Style(m, "heightOffset")
    -- with the depth test on, markers at the same height would fight over the same
    -- pixels: keep each one a few mm apart (newer ones higher)
    if sv.useDepthBuffer then lift = lift + (v.seq % 8) * 0.005 end

    -- 3) the fill
    local mode, nf = "plane", 0
    if sv.terrainBend and not sv.liteMode and not m.following and M.method == "axes"
        and gResid > (m.meshMode == "bent" and BEND_LEAVE or BEND_ENTER) then
        mode = "bent"
    end
    if lookFill > 0.001 then
        if mode == "bent" then
            nf = isRect and GridFill(v, hw, hl, lift) or RingFill(v, R, n, lift)
        elseif isRect then
            nf = PlaneFill(v, TEX_DIR .. "rect_fill.dds", false, 2 * hw * RECT_TEX_W, 2 * hl * RECT_TEX_L, lift)
        else
            nf = PlaneFill(v, TEX_DIR .. "circle_fill.dds", true, 2 * R / EDGE_FRACTION, 2 * R / EDGE_FRACTION, lift)
        end
    end
    m.meshMode = mode
    Trim(v, "fill", nf)

    -- 4) the outline and the arrows
    SetFile(v, "line", sv.lineDarkEdge and LINE_TEX.dark or LINE_TEX.plain)
    local width = GHM.Style(m, "lineWidth") or 0.15
    local nl, ng
    if isRect then
        nl, ng = RectOutline(v, hw, hl, width, lift + LIFT_LINE, lift + LIFT_GLOW, lineOn, glowOn)
    else
        CircleOutline(v, R, n, width, lift + LIFT_LINE, lift + LIFT_GLOW, lineOn, glowOn)
        nl, ng = lineOn and n or 0, glowOn and n or 0
    end
    Trim(v, "line", nl)
    Trim(v, "glow", ng)
    LayoutArrows(m, v, lift)

    -- what Slide needs to move the quads along this fit
    m.layX, m.layZ, m.layY = gCX, gCZ, gRefY
    m.laySx, m.laySz = gPa * gUx + gPb * gVx, gPa * gUz + gPb * gVz
    m.layOX, m.layOY, m.layOZ = gOX, gOY, gOZ
end

-- fit markers to the ground again now and then (see STILL_REFIT_MS); winding-up ones
-- turn with you, so they are laid out every frame; orbs and markers on you slide in between fits
function M.Update(m, now)
    if m.following or m.layoutDirty or not m.nextLayout or now >= m.nextLayout then
        m.layoutDirty = false -- (Layout may ask for another pass)
        if m.moves then m.y = GHM.GroundAt(m.x, m.z, m.y) end -- the ground where it has got to
        M.Layout(m)
        m.nextLayout = now + (m.moves and ORB_REFIT_MS or STILL_REFIT_MS)
    elseif m.moves and now - (m.slideT or 0) >= SLIDE_MS then
        m.slideT = now
        Slide(m)
    end
end

-- one layer's colour, sent only when its opacity changed by a visible bit (v.cr = nil: all
-- layers again). Fades would otherwise recolour every piece on every frame.
local ALPHA_STEP = 0.006
local function Tint(v, layer, key, r, g, b, a)
    local old = v[key]
    if old and (old == a or (a > 0 and abs(old - a) < ALPHA_STEP)) then return end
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
