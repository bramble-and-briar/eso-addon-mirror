--[[
  Drawing it. Only where the soul is: no time, no text. In the world there are two looks (the setting "style"):
    minimal   one thin circle on the ground, as wide as the place is unsure, and one thin line standing in it.
    hologram  a circle with a honeycomb inside, a second ring turning the other way and waves running outwards; from
              its middle a pillar of light with hoops climbing up and a lens flare at the foot. White-hot if the place
              is known, softer if it is a guess.
  Both go by the same settings.
  On the screen: if the place is off screen, an arrow around the crosshair pointing the way. A big arrow floating over
  the place can be switched on.

  The game draws pictures in the 3D world at about 45 % of the strength asked for. So the bright parts are drawn two to
  four times, one over the other.

  To cost as little as possible: nothing runs without a soul, a look is only made when it is used, and the game is only
  told what has changed since the last frame.
]]
local SB = SoulBeacon
local D = {}
SB.Display = D

local DIR = "SoulBeacon/textures/"
local CIRCLE_MIN, CIRCLE_MAX, CIRCLE_MORE = 3.5, 9, 1.3 -- metres (radius); wider than the place is unsure
local HEIGHT = 26                -- metres: the pillar and the line
local LINE = 0.11                -- metres: how wide the thin line is
local FULL_SIZE = 16             -- metres from the camera: further away they get wider, to stay as easy to see
local POINTER_HEIGHT = 2.2       -- metres over the ground
local HOOPS, HOOP_TOP, HOOP_TIME = 3, 7.5, 2.4 -- how many climb, how high (metres), how long it takes (seconds)
local WAVES, WAVE_TIME = 2, 1.8  -- waves running outwards
local ARRIVE = 0.45              -- seconds it takes to appear
local UPDATE = "SoulBeacon_Draw"

-- the pictures of each look, from bottom to top. n: how many, one over the other; add: lights up what is behind it
local PICTURES = {
    minimal = {
        { key = "circle", file = "circle.dds", n = 4 },
        { key = "line", file = "line.dds", n = 4 },
    },
    hologram = {
        { key = "disc", file = "disc.dds", n = 2 },
        { key = "wave", file = "wave.dds", n = WAVES, add = true },
        { key = "shock", file = "wave.dds", n = 2, add = true },
        { key = "ring", file = "ring.dds", n = 3 },
        { key = "inner", file = "inner.dds", n = 2 },
        { key = "halo", file = "halo.dds", n = 2, add = true },
        { key = "pillar", file = "beam.dds", n = 2 },
        { key = "hoop", file = "hoop.dds", n = HOOPS * 3 },
        { key = "core", file = "core.dds", n = 3 },
        { key = "flare", file = "flare.dds", n = 3, add = true },
    },
}

local sin, cos, floor, max, min, exp, sqrt, abs = math.sin, math.cos, math.floor, math.max, math.min, math.exp, math.sqrt, math.abs
local world, hud                 -- the two windows
local looks = {}                 -- [style] = { [key] = its quads, all = all of them }, once it was used
local shownLook                  -- the one on the screen
local pointer, arrow
local running = false
D.live = false                   -- /soul live

--------------------------------------------------------------------------------
-- controls
--------------------------------------------------------------------------------
local function Texture(parent, file)
    local c = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    c:SetTexture(DIR .. file)
    c:SetHidden(true)
    return c
end

-- gives a quad its place in the world (again): nothing the game was told about it before counts
local function Make3D(q)
    q.c:Create3DRenderSpace()
    q.c:Set3DRenderSpaceUsesDepthBuffer(false) -- seen through enemies and effects
    q.x, q.turn, q.fx, q.w = nil, nil, nil, nil
end

-- A quad is a picture in the world: c is its control, the rest is what the game was told last:
-- on; r, g, b, a; x, y, z (origin); w, h (size); turn, over (lying) or fx, fz (standing)
local function Look(style)
    local look = looks[style]
    if look then return look end
    look = { all = {} }
    for _, p in ipairs(PICTURES[style]) do
        local list = {}
        for i = 1, p.n do
            local q = { c = Texture(world, p.file), on = false }
            Make3D(q)
            look.all[#look.all + 1] = q
            q.c:SetDrawLevel(#look.all)
            if p.add then q.c:SetBlendMode(TEX_BLEND_MODE_ADD) end
            list[i] = q
        end
        look[p.key] = list
    end
    looks[style] = look
    return look
end

-- only there while playing, not in menus
local function Window(name, tier)
    local w = WINDOW_MANAGER:CreateTopLevelWindow(name)
    w:SetAnchorFill(GuiRoot)
    w:SetMouseEnabled(false)
    w:SetDrawTier(tier)
    local fragment = ZO_SimpleSceneFragment:New(w)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    return w
end

function D.Init()
    world = Window("SoulBeaconWorld", DT_LOW)
    world:Create3DRenderSpace()
    SB.cameraControl = WINDOW_MANAGER:CreateControl(SB.CAMERA, world, CT_CONTROL)
    SB.cameraControl:Create3DRenderSpace()
    Look(SB.sv.style)

    hud = Window("SoulBeaconHud", DT_HIGH)
    pointer = Texture(hud, "arrow.dds")
    pointer:SetTextureRotation(math.pi, 0.5, 0.5) -- (the picture points up)
    arrow = Texture(hud, "arrow.dds")
end

-- 3D parts can be dead after a loading screen until they are made again
function D.Rebuild()
    for _, c in ipairs({ world, SB.cameraControl }) do
        c:Destroy3DRenderSpace()
        c:Create3DRenderSpace()
    end
    for _, look in pairs(looks) do
        for _, q in ipairs(look.all) do
            q.c:Destroy3DRenderSpace()
            Make3D(q)
        end
    end
end

--------------------------------------------------------------------------------
-- quads
--------------------------------------------------------------------------------
local ox, oy, oz                 -- the place, in the game's 3D space

local function Off(list)
    for _, q in ipairs(list) do
        if q.on then
            q.on = false
            q.c:SetHidden(true)
        end
    end
end

-- how strong; too weak to see: hidden. Returns true if it has to be placed
local function Light(q, r, g, b, a)
    if a < 0.01 then
        if q.on then
            q.on = false
            q.c:SetHidden(true)
        end
        return false
    end
    a = min(1, a)
    if a ~= q.a or r ~= q.r or g ~= q.g or b ~= q.b then
        q.r, q.g, q.b, q.a = r, g, b, a
        q.c:SetColor(r, g, b, a)
    end
    if not q.on then
        q.on = true
        q.c:SetHidden(false)
    end
    return true
end

local function Put(q, x, y, z, w, h)
    if x ~= q.x or y ~= q.y or z ~= q.z then
        q.x, q.y, q.z = x, y, z
        q.c:Set3DRenderSpaceOrigin(x, y, z)
    end
    if w ~= q.w or h ~= q.h then
        q.w, q.h = w, h
        q.c:Set3DLocalDimensions(w, h)
    end
end

-- lying flat at height h, turned; seen from above or (over the camera) from below
local function Flat(q, h, size, turn, camY)
    local over = oy + h > camY
    Put(q, ox, oy + h, oz, size, size)
    if turn == q.turn and over == q.over then return end
    q.turn, q.over = turn, over
    local s, k, side = sin(turn), cos(turn), over and -1 or 1
    q.c:Set3DRenderSpaceForward(0, -side, 0)
    q.c:Set3DRenderSpaceRight(side * k, 0, -side * s)
    q.c:Set3DRenderSpaceUp(s, 0, k)
end

-- standing upright, turned towards the camera. v: see below
local function Upright(q, v, width, height)
    Put(q, ox, oy + height / 2, oz, width, height)
    if v.fx == q.fx and v.fz == q.fz then return end
    q.fx, q.fz = v.fx, v.fz
    q.c:Set3DRenderSpaceForward(v.fx, 0, v.fz)
    q.c:Set3DRenderSpaceRight(v.cam.rx, 0, v.cam.rz)
    q.c:Set3DRenderSpaceUp(0, 1, 0)
end

--------------------------------------------------------------------------------
-- in the world
--------------------------------------------------------------------------------
-- The two looks. v: all they need to know: cam, camY (its height), fx, fz (where it looks, seen from above; length 1;
-- nil: straight down), radius, sure, color, now, age (seconds since it appeared), grow (0 to 1 while it appears),
-- size (of what stands there), you (metres from you to it)
local DRAW = {}

function DRAW.minimal(look, v)
    local sv, r, g, b = SB.sv, v.color[1], v.color[2], v.color[3]
    local grow = max(0.05, v.grow)
    for _, q in ipairs(look.circle) do
        -- (the line is at 95 % of the picture)
        if Light(q, r, g, b, sv.ring and sv.bright or 0) then Flat(q, 0.05, 2 * v.radius / 0.95 * grow, 0, v.camY) end
    end
    for _, q in ipairs(look.line) do
        -- (the line fills half of the picture)
        if Light(q, r, g, b, sv.beam and v.fx and sv.bright or 0) then
            Upright(q, v, 2 * LINE * v.size, HEIGHT * max(1, sv.beacon) * grow)
        end
    end
end

function DRAW.hologram(look, v)
    local sv, cam, camY, now, age, grow, radius = SB.sv, v.cam, v.camY, v.now, v.age, v.grow, v.radius
    local r, g, b = v.color[1], v.color[2], v.color[3]
    local wr, wg, wb = r + (1 - r) * 0.8, g + (1 - g) * 0.8, b + (1 - b) * 0.8 -- white-hot, with a touch of the color
    local light = sv.bright
    local pulse = 0.5 + 0.5 * sin(now * 5)
    local flash = exp(-age / (ARRIVE * 0.4))

    if sv.ring then
        local size = 2 * radius / 0.94 * grow -- (the line is at 94 % of the picture)
        for _, q in ipairs(look.disc) do
            if Light(q, r, g, b, light * (0.55 + 0.25 * pulse + flash)) then Flat(q, 0.03, size, 0, camY) end
        end
        for i, q in ipairs(look.ring) do
            local lit
            if i < 3 then lit = Light(q, r, g, b, light)
            else lit = Light(q, wr, wg, wb, light * (0.45 + 0.35 * pulse)) end -- the last one nearly white: the lines glow
            if lit then Flat(q, 0.06, size, now * 0.35, camY) end
        end
        for _, q in ipairs(look.inner) do
            if Light(q, wr, wg, wb, light * 0.9) then Flat(q, 0.08, size * 0.60, -now * 1.1, camY) end
        end
        for i, q in ipairs(look.wave) do
            local t = (now / WAVE_TIME + i / WAVES) % 1
            if Light(q, r, g, b, light * 0.9 * (1 - t) * min(1, t * 8) * grow) then Flat(q, 0.05, size * (0.15 + 0.95 * t), 0, camY) end
        end
    else
        Off(look.disc) Off(look.ring) Off(look.inner) Off(look.wave)
    end

    -- the shock wave when it appears
    local t = age / (ARRIVE * 1.6)
    if t < 1 and (sv.ring or sv.beam) then
        for _, q in ipairs(look.shock) do
            if Light(q, wr, wg, wb, light * (1 - t) ^ 1.5) then Flat(q, 0.1, 2 * radius * (0.3 + 2.4 * (1 - (1 - t) ^ 2)), 0, camY) end
        end
    else Off(look.shock) end

    if not sv.beam or not v.fx then
        Off(look.halo) Off(look.pillar) Off(look.core) Off(look.hoop) Off(look.flare)
        return
    end
    local size = v.size
    -- standing in it, you still want to see your own character
    local power = light * SB.Clamp((v.you - 0.8) / 2.5, 0.4, 1) * (v.sure and 1 or 0.75)
    local height = HEIGHT * max(1, sv.beacon)
    for _, q in ipairs(look.halo) do
        if Light(q, r, g, b, power * (0.55 + 0.2 * pulse + flash)) then Upright(q, v, size * (5 + 5 * flash), height) end
    end
    for _, q in ipairs(look.pillar) do
        if Light(q, r, g, b, power * (0.85 + 0.15 * pulse)) then Upright(q, v, size * (2 + 2.5 * flash), height) end
    end
    for i, q in ipairs(look.core) do
        if Light(q, wr, wg, wb, power * (v.sure and 1 or 0.55)) then
            Upright(q, v, size * (0.55 + 0.12 * pulse + 1.5 * flash) * (1 - 0.15 * (i - 1)), height)
        end
    end
    for i, q in ipairs(look.hoop) do
        local hoop, layer = floor((i - 1) / 3) + 1, (i - 1) % 3
        local up = (now / HOOP_TIME + hoop / HOOPS) % 1
        local a = power * min(1, up * 6) * (1 - up) ^ 0.7 * grow
        local lit
        if layer < 2 then lit = Light(q, r, g, b, a) else lit = Light(q, wr, wg, wb, a) end
        if lit then Flat(q, up * HOOP_TOP * sv.beacon, size * (4.6 - 1.4 * up), (hoop % 2 == 0 and 1 or -1) * now * 1.6, camY) end
    end
    local a = power * (v.sure and 1 or 0.7) * (0.75 + 0.25 * pulse + flash)
    for i, q in ipairs(look.flare) do
        local lit
        if i == 1 then lit = Light(q, r, g, b, a) else lit = Light(q, wr, wg, wb, a) end
        if lit then -- (facing the camera)
            local w = size * (13 + 2 * pulse + 9 * flash) * (i < 3 and 1 or 0.6)
            Put(q, ox, oy + 1.1, oz, w, w / 2)
            q.c:Set3DRenderSpaceForward(cam.fx, cam.fy, cam.fz)
            q.c:Set3DRenderSpaceRight(cam.rx, cam.ry, cam.rz)
            q.c:Set3DRenderSpaceUp(cam.ux, cam.uy, cam.uz)
        end
    end
end

local view = {}
local function DrawWorld(cam, x, y, z, off, sure, color, now, age)
    local sv, v = SB.sv, view
    ox, oy, oz = WorldPositionToGuiRender3DPosition(floor(x * 100 + 0.5), floor(y * 100 + 0.5), floor(z * 100 + 0.5))
    local fh = sqrt(cam.fx * cam.fx + cam.fz * cam.fz)
    if fh < 0.05 then v.fx, v.fz = nil, nil else v.fx, v.fz = cam.fx / fh, cam.fz / fh end
    v.cam, v.camY, v.sure, v.color, v.now, v.age = cam, oy + cam.y - y, sure, color, now, age
    v.grow = 1 - (1 - min(1, age / ARRIVE)) ^ 3
    v.radius = SB.Clamp(off * CIRCLE_MORE, CIRCLE_MIN, CIRCLE_MAX) * sv.circle
    v.size = sv.beacon * max(1, sqrt((x - cam.x) ^ 2 + (z - cam.z) ^ 2) / FULL_SIZE)
    v.you = sqrt((x - cam.px) ^ 2 + (z - cam.pz) ^ 2)
    local look = Look(sv.style)
    if shownLook and shownLook ~= look then Off(shownLook.all) end
    shownLook = look
    DRAW[sv.style](look, v)
end

--------------------------------------------------------------------------------
-- on the screen
--------------------------------------------------------------------------------
-- from the centre of the screen; nil: behind you
function D.Project(cam, x, y, z)
    local dx, dy, dz = (x - cam.x) * 100, (y - cam.y) * 100, (z - cam.z) * 100
    local depth = dx * cam.fx + dy * cam.fy + dz * cam.fz
    if depth < 30 then return nil end
    local w, h = GetWorldDimensionsOfViewFrustumAtDepth(depth)
    if not w or w <= 0 or not h or h <= 0 then return nil end
    local right = dx * cam.rx + dy * cam.ry + dz * cam.rz
    local up = dx * cam.ux + dy * cam.uy + dz * cam.uz
    return right * GuiRoot:GetWidth() / w, -up * GuiRoot:GetHeight() / h
end

-- which way to turn: 0 = ahead, clockwise
function D.Bearing(cam, x, z)
    local dx, dz = x - cam.px, z - cam.pz
    return math.atan2(dx * cam.rx + dz * cam.rz, dx * cam.fx + dz * cam.fz)
end

local visible = {}               -- [arrow] = true while it is on the screen
local function Show(control, on)
    if (visible[control] or false) == on then return end
    visible[control] = on
    control:SetHidden(not on)
end

local function Place(control, x, y, size, color)
    control:ClearAnchors()
    control:SetAnchor(CENTER, hud, CENTER, x, y)
    control:SetDimensions(size, size)
    control:SetColor(color[1], color[2], color[3], 1)
end

local function DrawScreen(cam, x, y, z, color, now)
    local sv = SB.sv
    local showPointer, showArrow = false, false
    if sv.pointer or sv.arrow then
        local halfW, halfH = GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
        local pulse = 0.5 + 0.5 * sin(now * 6)
        local sx, sy = D.Project(cam, x, y + POINTER_HEIGHT, z)
        local seen = sx and abs(sx) < halfW - 40 and sy > -halfH - 200 and sy < halfH - 60
        if seen and sv.pointer then
            showPointer = true
            local size = 72 * sv.scale
            Place(pointer, sx, max(sy, -halfH + size) - 10 * pulse, size, color)
        elseif not seen and sv.arrow then
            showArrow = true
            local turn, radius = D.Bearing(cam, x, z), halfH * 0.42
            Place(arrow, sin(turn) * radius, -cos(turn) * radius, 96 * sv.scale * (0.9 + 0.1 * pulse), color)
            arrow:SetTextureRotation(-turn, 0.5, 0.5)
        end
    end
    Show(pointer, showPointer)
    Show(arrow, showArrow)
end

--------------------------------------------------------------------------------
-- every frame
--------------------------------------------------------------------------------
-- the place gets better while you look around: glide there instead of jumping
local shown = {}
local function Glide(what, now, x, y, z, off)
    local k = 1
    if shown.what == what and now - shown.t < 0.5 then k = 1 - exp(-(now - shown.t) / 0.1) else shown.sure = nil end
    shown.what, shown.t = what, now
    if k == 1 or abs(x - shown.x) + abs(y - shown.y) + abs(z - shown.z) + abs(off - shown.off) < 0.01 then
        shown.x, shown.y, shown.z, shown.off = x, y, z, off
    else
        shown.x, shown.y = shown.x + (x - shown.x) * k, shown.y + (y - shown.y) * k
        shown.z, shown.off = shown.z + (z - shown.z) * k, shown.off + (off - shown.off) * k
    end
    shown.sure = off <= SB.Soul.SURE + (shown.sure and 0.5 or 0) -- (no flickering between the colors)
    return shown.x, shown.y, shown.z, shown.off, shown.sure
end

-- /soul live: where the enemy under the crosshair should be
local function Live(now)
    local tr = SB.Tracker.Current()
    if not tr then return nil end
    local x, z, off = SB.Tracker.Place(tr, now)
    if not x then return nil end
    local _, myFloor = SB.PlayerPos()
    return x, SB.GroundAt(x, z, tr.floorY or myFloor), z, off
end

local function Frame()
    local now = SB.Now()
    SB.Soul.Update(now)
    local a = SB.Soul.active
    local x, y, z, off
    if a then x, y, z, off = a.x, a.y, a.z, a.off elseif D.live then x, y, z, off = Live(now) end
    if x then
        local cam, sure, _ = SB.ReadCamera()
        cam.px, _, cam.pz = SB.PlayerPos()
        x, y, z, off, sure = Glide(a or "live", now, x, y, z, off)
        local color = sure and SB.sv.sure or SB.sv.guess
        DrawWorld(cam, x, y, z, off, sure, color, now, a and now - a.start or 99)
        DrawScreen(cam, x, y, z, color, now)
        return
    end
    if shownLook then Off(shownLook.all) end
    Show(pointer, false)
    Show(arrow, false)
    if not D.live then
        running = false
        EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    end
end

-- draws until there is nothing to draw any more
function D.Run()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, Frame)
end
