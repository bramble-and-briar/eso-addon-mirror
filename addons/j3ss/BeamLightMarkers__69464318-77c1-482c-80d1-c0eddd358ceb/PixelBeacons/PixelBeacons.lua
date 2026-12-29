-- Pixel Beacons: low-lag beams of light on group members.
--
-- How it stays light:
--   * One flat texture per person, placed by the game's own world renderer.
--   * WHO gets a beam, and its colour, is worked out twice a second (or on an event).
--   * WHERE it is, is updated at a capped rate, and only if that person moved.
--   * Solo, or with nobody to show, the update loop is switched off completely.

PixelBeacons = {}
local PB = PixelBeacons
local NAME = "PixelBeacons"
local EM = EVENT_MANAGER

PB.MODE_ALL, PB.MODE_KEY, PB.MODE_LEADER = 1, 2, 3

PB.defaults = {
    version = 2,
    enabled = true,
    crownIcon = true,    -- floating crown over the leader
    crownBig = true,     -- leader's beam is taller, wider and brighter
    mode = 1,            -- everyone
    pvpOnly = false,
    showDead = true,     -- dead players get a beam in every mode
    maxBeams = 12,
    rate = 30,           -- position updates per second
    maxDistance = 500,   -- metres
    nearFade = 3,        -- metres; beam is gone when closer than this
    height = 25,         -- metres
    width = 100,         -- percent
    brightness = 80,     -- percent
    growFar = true,
    glow = false,        -- additive blending
    pixel = false,       -- chunky pixel texture
    picked = {},         -- [@name] = true
    personColors = {},   -- [@name] = { r, g, b, 1 }
    personTops = {},     -- [@name] = { r, g, b, 1 }
    twoTone = false,     -- blend from colors (bottom) to topColors (top)
    colors = {
        group  = { 0.30, 0.75, 1.00, 1 },
        friend = { 0.35, 1.00, 0.45, 1 },
        leader = { 1.00, 0.80, 0.20, 1 },
        picked = { 1.00, 0.40, 0.95, 1 },
        dead   = { 1.00, 0.12, 0.12, 1 },
        rez    = { 1.00, 1.00, 1.00, 1 },
    },
    topColors = {
        group  = { 0.70, 0.35, 1.00, 1 },
        friend = { 1.00, 1.00, 0.35, 1 },
        leader = { 1.00, 0.35, 0.10, 1 },
        picked = { 0.35, 0.90, 1.00, 1 },
        dead   = { 1.00, 0.55, 0.10, 1 },
        rez    = { 0.45, 1.00, 0.60, 1 },
    },
}

local sv
local root
local beams = {}          -- every beam ever made, re-used
local activeCount = 0     -- beams[1..activeCount] are in use
local candidates = {}     -- re-used tables, so nothing piles up in memory
local running = false
local testUntil = 0
local lastYaw, lastOriginX, lastOriginZ
local tickNumber = 0
local crown = { hidden = true }  -- the floating icon; only ever one

local GetPos = GetUnitRawWorldPosition
local ToRender = WorldPositionToGuiRender3DPosition
local abs, sqrt, atan2, pi = math.abs, math.sqrt, zo_atan2 or math.atan2, math.pi

local TEST_SECONDS = 60
-- One-click looks. The menu works out which one is active by comparing values.
PB.SIZES = {
    { name = "Small",  height = 12, width = 70,  brightness = 60 },
    { name = "Normal", height = 25, width = 100, brightness = 80 },
    { name = "Big",    height = 40, width = 170, brightness = 90 },
    { name = "Huge",   height = 80, width = 260, brightness = 100 },
}
local function Theme(name, group, friend, leader, picked, dead, rez)
    return { name = name, colors = { group = group, friend = friend, leader = leader, picked = picked, dead = dead, rez = rez } }
end
PB.THEMES = {
    Theme("Classic", { .30, .75, 1, 1 }, { .35, 1, .45, 1 }, { 1, .80, .20, 1 }, { 1, .40, .95, 1 }, { 1, .12, .12, 1 }, { 1, 1, 1, 1 }),
    Theme("Neon", { 0, .95, 1, 1 }, { .25, 1, 0, 1 }, { 1, .95, 0, 1 }, { 1, 0, .85, 1 }, { 1, 0, .15, 1 }, { 1, 1, 1, 1 }),
    Theme("Pastel", { .65, .82, 1, 1 }, { .70, 1, .78, 1 }, { 1, .92, .62, 1 }, { 1, .72, .92, 1 }, { 1, .50, .50, 1 }, { 1, 1, 1, 1 }),
    Theme("Colour-blind friendly", { .34, .71, .91, 1 }, { 0, .62, .45, 1 }, { .94, .89, .26, 1 }, { .80, .47, .65, 1 }, { .84, .37, 0, 1 }, { 1, 1, 1, 1 }),
}

local TEST_KINDS = { "group", "friend", "leader", "picked", "dead" }

---------------------------------------------------------------------
-- Beams
---------------------------------------------------------------------

local function StyleBeam(beam)
    beam.light:SetTexture(sv.pixel and "PixelBeacons/textures/pixel.dds" or "PixelBeacons/textures/soft.dds")
    beam.light:SetBlendMode(sv.glow and TEX_BLEND_MODE_ADD or TEX_BLEND_MODE_ALPHA)
end

-- Colours are painted onto the image corners, so two colours cost the same as one
local function PaintBeam(beam, kind, name)
    local bottom, top = sv.colors[kind], sv.topColors[kind]
    if kind == "picked" and name then
        bottom = sv.personColors[name] or bottom
        top = sv.personTops[name] or top
    end
    if not sv.twoTone then top = bottom end
    local light = beam.light
    light:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, bottom[1], bottom[2], bottom[3], 1)
    light:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, bottom[1], bottom[2], bottom[3], 1)
    light:SetVertexColors(VERTEX_POINTS_TOPLEFT, top[1], top[2], top[3], 1)
    light:SetVertexColors(VERTEX_POINTS_TOPRIGHT, top[1], top[2], top[3], 1)
end

local function GetBeam(index)
    local beam = beams[index]
    if not beam then
        local control = CreateControlFromVirtual("PixelBeaconsBeam" .. index, root, "PixelBeaconsBeam")
        control:SetSpace(SPACE_WORLD)
        control:SetScale(0.01)
        control:SetTransformNormalizedOriginPoint(0.5, 0.5)
        beam = { control = control, light = control:GetNamedChild("Light"), hidden = true }
        beams[index] = beam
        StyleBeam(beam)
    end
    return beam
end

local function HideBeam(beam)
    if not beam.hidden then
        beam.hidden = true
        beam.control:SetHidden(true)
    end
end

local function ForgetPlacement(beam)
    beam.x, beam.y, beam.z, beam.alpha, beam.scaleX, beam.yaw = nil, nil, nil, nil, nil, nil
    beam.meters = 0
end

local function HideCrown()
    if not crown.hidden then
        crown.hidden = true
        crown.control:SetHidden(true)
    end
end

local function PaintCrown()
    if not crown.control then return end
    local c = sv.colors.leader
    crown.light:SetColor(c[1], c[2], c[3], 1)
end

-- Floats over the leader's head. Never fades up close, so you always know who it is.
local function PlaceCrown(x, y, z, meters, yaw)
    if not sv.crownIcon or meters > sv.maxDistance then
        HideCrown()
        return
    end
    if not crown.control then
        crown.control = CreateControlFromVirtual("PixelBeaconsCrown", root, "PixelBeaconsBeam")
        crown.control:SetSpace(SPACE_WORLD)
        crown.control:SetScale(0.01)
        crown.control:SetTransformNormalizedOriginPoint(0.5, 0.5)
        crown.light = crown.control:GetNamedChild("Light")
        crown.light:SetTexture("PixelBeacons/textures/crown.dds")
        crown.light:SetDrawLevel(10)
        PaintCrown()
    end
    -- grows with distance so it stays readable
    local size = 0.9 * (1 + math.min(meters, 300) / 18)
    if not crown.size or abs(size - crown.size) > crown.size * 0.04 then
        crown.size, crown.x = size, nil
        crown.control:SetTransformScaleX(size)
        crown.control:SetTransformScaleY(size)
    end
    if not crown.x or abs(x - crown.x) > 4 or abs(y - crown.y) > 4 or abs(z - crown.z) > 4 then
        crown.x, crown.y, crown.z = x, y, z
        local rx, ry, rz = ToRender(x, y, z)
        crown.control:SetTransformOffset(rx, ry + 2.5 + crown.size / 2, rz)
    end
    if crown.yaw ~= yaw then
        crown.yaw = yaw
        crown.control:SetTransformRotation(0, yaw, 0)
    end
    if crown.hidden then
        crown.hidden = false
        crown.control:SetHidden(false)
    end
end

-- Moves one beam. Only talks to the game when something really changed.
local function PlaceBeam(beam, x, y, z, px, py, pz, yaw)
    local dx, dy, dz = x - px, y - py, z - pz
    local meters = sqrt(dx * dx + dy * dy + dz * dz) / 100
    beam.meters = meters
    if beam.leader then PlaceCrown(x, y, z, meters, yaw) end

    local boost = beam.leader and sv.crownBig
    local height = boost and sv.height * 1.5 or sv.height
    local alpha = sv.brightness / 100
    if boost then alpha = math.min(1, alpha * 1.25) end
    if not beam.noFade and sv.nearFade > 0 then
        -- invisible inside nearFade, full strength at twice that distance
        local f = (meters - sv.nearFade) / sv.nearFade
        if f <= 0 then alpha = 0 elseif f < 1 then alpha = alpha * f end
    end
    if meters > sv.maxDistance then alpha = 0 end
    if alpha <= 0.01 then
        HideBeam(beam)
        return
    end

    if not beam.x or abs(x - beam.x) > 4 or abs(y - beam.y) > 4 or abs(z - beam.z) > 4 then
        beam.x, beam.y, beam.z = x, y, z
        local rx, ry, rz = ToRender(x, y, z)
        beam.control:SetTransformOffset(rx, ry + height / 2, rz)
    end

    -- Widen distant beams so they do not shrink to a hair
    local width = 1.2 * sv.width / 100
    if boost then width = width * 1.8 end
    if sv.growFar then width = width * (1 + math.min(meters, 400) / 50) end
    if not beam.scaleX or abs(width - beam.scaleX) > beam.scaleX * 0.04 then
        beam.scaleX = width
        beam.control:SetTransformScaleX(width)
        beam.control:SetTransformScaleY(height)
    end

    if beam.yaw ~= yaw then
        beam.yaw = yaw
        beam.control:SetTransformRotation(0, yaw, 0)
    end

    if not beam.alpha or abs(alpha - beam.alpha) > 0.02 then
        beam.alpha = alpha
        beam.control:SetAlpha(alpha)
    end

    if beam.hidden then
        beam.hidden = false
        beam.control:SetHidden(false)
    end
end

---------------------------------------------------------------------
-- Fast loop: positions only
---------------------------------------------------------------------

-- Screens the beams show on. We only LOOK at which screen is open, from our own
-- timer. Nothing is attached to the game's screens, chat or menus.
local SCREENS = {
    hud = true, hudui = true, siegeBar = true, siegeBarUI = true,
    LibHarvensAddonSettingsScene = true,
}
local rootShown = false

local function FastTick()
    local scene = SCENE_MANAGER:GetCurrentScene()
    local show = scene ~= nil and SCREENS[scene:GetName()] == true
    if show ~= rootShown then
        rootShown = show
        root:SetHidden(not show)
    end
    if not show then return end
    tickNumber = tickNumber + 1

    local myZone, px, py, pz = GetPos("player")

    -- Beams stay upright and turn to face the camera
    local fx, _, fz = GetCameraForward(SPACE_WORLD)
    local yaw = atan2(fx, fz) - pi
    if lastYaw and abs(yaw - lastYaw) < 0.008 then yaw = lastYaw end
    lastYaw = yaw

    -- The game sometimes moves its drawing origin; everything must then be re-placed
    local ox, _, oz = ToRender(0, 0, 0)
    local force = ox ~= lastOriginX or oz ~= lastOriginZ
    lastOriginX, lastOriginZ = ox, oz
    if force then
        -- hidden beams too, or they would come back in the wrong spot
        for i = 1, activeCount do beams[i].x = nil end
        crown.x = nil
    end

    for i = 1, activeCount do
        local beam = beams[i]
        if beam.fixed then
            PlaceBeam(beam, beam.tx, beam.ty, beam.tz, px, py, pz, yaw)
        elseif force or beam.hidden or beam.meters < 60 or (tickNumber + i) % 3 == 0 then
            -- people over 60m away only need every third update
            local zone, x, y, z = GetPos(beam.tag)
            if zone == myZone and (x ~= 0 or z ~= 0) then
                PlaceBeam(beam, x, y, z, px, py, pz, yaw)
            else
                HideBeam(beam)
                if beam.leader then HideCrown() end
            end
        elseif beam.yaw ~= yaw then
            -- position can wait, but always keep facing the camera
            beam.yaw = yaw
            beam.control:SetTransformRotation(0, yaw, 0)
            if beam.leader and not crown.hidden then
                crown.yaw = yaw
                crown.control:SetTransformRotation(0, yaw, 0)
            end
        end
    end
end

local function SetRunning(on)
    if on == running then return end
    running = on
    if on then
        EM:RegisterForUpdate(NAME .. "Fast", math.floor(1000 / sv.rate), FastTick)
    else
        EM:UnregisterForUpdate(NAME .. "Fast")
    end
end

---------------------------------------------------------------------
-- Slow loop: who gets a beam, and which colour
---------------------------------------------------------------------

local function InPvP()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
end

-- Returns colour key and priority (lower = kept first if over the beam limit)
local function Classify(tag, isLeader)
    if sv.showDead and IsUnitDead(tag) then
        local rez = IsUnitBeingResurrected(tag) or DoesUnitHaveResurrectPending(tag)
        return rez and "rez" or "dead", isLeader and 0 or 1
    end
    if isLeader then return "leader", 0 end          -- the crown always gets a beam

    local mode = sv.mode
    if mode == PB.MODE_LEADER then return nil end
    local name = GetUnitDisplayName(tag)
    if name and sv.picked[name] then return "picked", 2 end
    if IsUnitFriend(tag) then return "friend", 3 end
    if mode == PB.MODE_ALL then return "group", 4 end
    return nil
end

local function ByPriority(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    if a.distance ~= b.distance then return a.distance < b.distance end
    return a.tag < b.tag
end

local sorted = {}
local reassigned = false

local function AssignBeam(index, tag, kind, leader)
    local beam = GetBeam(index)
    if beam.tag ~= tag or beam.fixed or beam.leader ~= leader then
        beam.tag, beam.fixed, beam.leader = tag, nil, leader
        ForgetPlacement(beam)
        reassigned = true
    end
    beam.noFade = kind == "dead" or kind == "rez"
    -- Group tags get re-used when people leave, so check the name as well
    local name = GetUnitDisplayName(tag)
    if beam.kind ~= kind or beam.name ~= name then
        beam.kind, beam.name = kind, name
        PaintBeam(beam, kind, name)
    end
end

function PB.Refresh()
    if not sv or not root then return end
    if testUntil > 0 then
        if GetFrameTimeSeconds() < testUntil then return end
        testUntil = 0
    end

    local count, hasLeader = 0, false
    if sv.enabled and IsUnitGrouped("player") and (not sv.pvpOnly or InPvP()) then
        local myZone, px, _, pz = GetPos("player")
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) and IsUnitOnline(tag)
                and not AreUnitsEqual("player", tag)
                and not IsGroupMemberInRemoteRegion(tag)
                and IsGroupMemberInSameInstanceAsPlayer(tag) then
                local zone, x, _, z = GetPos(tag)
                if zone == myZone then
                    local leader = IsUnitGroupLeader(tag) == true
                    local kind, priority = Classify(tag, leader)
                    if kind then
                        count = count + 1
                        local c = candidates[count] or {}
                        candidates[count] = c
                        c.tag, c.kind, c.priority, c.leader = tag, kind, priority, leader
                        if leader then hasLeader = true end
                        c.distance = (x - px) ^ 2 + (z - pz) ^ 2
                    end
                end
            end
        end
    end

    local use = math.min(count, sv.maxBeams)
    if count > use then
        -- over the limit: keep the most important, then the nearest
        for i = 1, count do sorted[i] = candidates[i] end
        for i = count + 1, #sorted do sorted[i] = nil end
        table.sort(sorted, ByPriority)
        for i = 1, use do AssignBeam(i, sorted[i].tag, sorted[i].kind, sorted[i].leader) end
    else
        for i = 1, use do AssignBeam(i, candidates[i].tag, candidates[i].kind, candidates[i].leader) end
    end
    for i = use + 1, activeCount do
        HideBeam(beams[i])
        beams[i].tag = nil
    end
    activeCount = use
    if not hasLeader then HideCrown() end
    SetRunning(use > 0)
    if reassigned then
        -- place swapped beams straight away so nothing flickers
        reassigned = false
        if use > 0 then FastTick() end
    end
end

-- Call after any setting changes
function PB.Apply()
    for i = 1, #beams do
        StyleBeam(beams[i])
        ForgetPlacement(beams[i])
        beams[i].kind = nil
        HideBeam(beams[i])
    end
    HideCrown()
    crown.x, crown.size, crown.yaw = nil, nil, nil
    PaintCrown()
    SetRunning(false)
    if testUntil > 0 then
        for i = 1, activeCount do
            PaintBeam(beams[i], TEST_KINDS[i], PB.testName)
        end
        SetRunning(true)
    else
        PB.Refresh()
    end
end

-- After a look setting changes: if you are not in a group, show the preview
-- by itself so you can see what you just did.
function PB.ApplyLook()
    PB.Apply()
    if not sv.enabled then return end
    if testUntil > 0 then
        testUntil = GetFrameTimeSeconds() + TEST_SECONDS
    elseif activeCount == 0 then
        PB.StartTest()
    end
end

---------------------------------------------------------------------
-- Test beams: one of each colour in front of you, no group needed
---------------------------------------------------------------------

function PB.StopTest()
    testUntil = 0
    PB.Refresh()
end

function PB.StartTest()
    local _, px, py, pz = GetPos("player")
    local fx, _, fz = GetCameraForward(SPACE_WORLD)
    local length = sqrt(fx * fx + fz * fz)
    if length < 0.01 then fx, fz, length = 0, 1, 1 end
    fx, fz = fx / length, fz / length

    local ahead = math.max(20, sv.nearFade * 2 + 5) * 100
    for i = 1, #TEST_KINDS do
        local side = (i - 3) * 500
        local beam = GetBeam(i)
        ForgetPlacement(beam)
        HideBeam(beam)
        beam.tag, beam.fixed, beam.noFade, beam.kind = nil, true, true, nil
        beam.leader = TEST_KINDS[i] == "leader"
        beam.tx = math.floor(px + fx * ahead + fz * side)
        beam.ty = py
        beam.tz = math.floor(pz + fz * ahead - fx * side)
        PaintBeam(beam, TEST_KINDS[i], PB.testName)
    end
    for i = #TEST_KINDS + 1, activeCount do
        HideBeam(beams[i])
        beams[i].tag = nil
    end
    activeCount = #TEST_KINDS
    testUntil = GetFrameTimeSeconds() + TEST_SECONDS
    SetRunning(true)
end

function PB.ToggleTest()
    if testUntil > 0 then PB.StopTest() else PB.StartTest() end
end

---------------------------------------------------------------------
-- Start up
---------------------------------------------------------------------

local function FillDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            FillDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

function PB.ResetSettings()
    for key in pairs(sv) do
        if key ~= "picked" and key ~= "personColors" and key ~= "personTops" then sv[key] = nil end
    end
    FillDefaults(sv, PB.defaults)
    PB.Apply()
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    PixelBeaconsSV = PixelBeaconsSV or {}
    sv = PixelBeaconsSV
    if not sv.version then
        -- from 1.x: move untouched old defaults to the new, easier to see ones
        if sv.nearFade == 8 then sv.nearFade = nil end
        if sv.brightness == 70 then sv.brightness = nil end
        if sv.mode == 4 then sv.mode = PB.MODE_KEY end
    end
    FillDefaults(sv, PB.defaults)
    PB.sv = sv

    root = PixelBeaconsRoot
    root:SetHidden(true)

    local function Refresh() PB.Refresh() end
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        testUntil = 0
        PB.Apply()
    end)
    EM:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, Refresh)
    EM:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_JOINED, Refresh)
    EM:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_LEFT, Refresh)
    EM:RegisterForEvent(NAME, EVENT_LEADER_UPDATE, Refresh)
    EM:RegisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, Refresh)
    EM:AddFilterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EM:RegisterForUpdate(NAME .. "Slow", 500, Refresh)

    if PB.BuildSettings then PB.BuildSettings() end
end

EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
