GroundHealMarkers = GroundHealMarkers or {}
local GHM = GroundHealMarkers

GHM.name = "GroundHealMarkers"
GHM.displayName = "Ground Heal Markers"
GHM.version = "1.10.3"

local EM = EVENT_MANAGER
local WM = WINDOW_MANAGER

local UPDATE_NAME = GHM.name .. "_Update"
local TERRAIN_UPDATE = GHM.name .. "_Terrain"
local OWN_DEDUPE_MS = 800
local RECEIVE_TIMEOUT_MS = 3000
local RECT_BASE_W, RECT_BASE_L = 8, 20

local sv
local markers = {}
local allyInstances = {}
local lastOwnPlacement = {}
local updating = false
GHM.debugMode = false

-- data for the debug panel
GHM.receiving = {}   -- heals ticking on you, keyed by skill:source
GHM.buffs = {}       -- tracked buffs on you, keyed by abilityId
GHM.markers = markers

------------------------------------------------------------------------
-- Defaults
------------------------------------------------------------------------
function GHM.BuildDefaults()
    local defaults = {
        enabled = true,
        liteMode = false,           -- 1.7.4: cheaper drawing and ground learning (big groups, slower PCs)
        groupInstancesOnly = false, -- 1.6.6: only draw in group dungeons, trials and arenas
        showOwn = true,
        showAlly = false,     -- guess areas of allies without the addon, from their heals on you
        allyGroupOnly = false,
        shareOwn = true,      -- 1.6: send your areas to your group (LibGroupBroadcast)
        showShared = true,    -- 1.6: draw the areas group members send
        fillAlpha = 0.2,
        lineAlpha = 2.0,      -- solid outline that stays solid through the first half of the fade
        glowAlpha = 0,
        additiveGlow = false,
        lineWidth = 0.15,     -- 1.8.0: outline thickness (m)
        lineDarkEdge = false, -- 1.8.0: thin black border along the outline
        outsideFillMult = 0.55,
        allyAlphaMult = 0.75,
        allyLook = "caster",  -- 1.6.1: shared areas drawn as their caster set them up ("mine": the ally settings)
        allyFillAlpha = 0.55, -- 1.6.1: ally markers' own fill and outline (your own markers use fillAlpha/lineAlpha)
        allyLineAlpha = 1.0,
        allyUseOwnColor = false,
        allyColor = { 0.20, 0.85, 1.00 },
        sizeScale = 1.0,
        useDepthBuffer = false,
        heightOffset = 0.05,
        snapToTarget = true,
        fadeOutTime = 1.0,
        burstTime = 1.5,
        coneYawOffset = 0,
        orbSpeedScale = 1.0,
        orbArrows = true, -- 1.7.0: arrows on orbs showing which way they move
        prayerWindup = 0.35,
        -- floor & slopes (1.5)
        terrainFollow = true,
        terrainBend = true,   -- 1.9.0: the fill bends over bumps too (the outline always does)
        terrainFromGroup = true,
        terrainSave = true,
        terrainInstancesOnly = false, -- 1.6.7: only learn ground in group dungeons, trials, arenas
        terrainMaxMB = 5,             -- 1.6.7: size limit of the saved ground (was a fixed ~2.7 MB)
        texFlipV = false,    -- /ghm flipv
        meshMethod = "auto", -- auto / axes / pitch / stepped (/ghm mesh)
        tiltFlip = 0,        -- /ghm tilt (0..3)
        customAbilities = "",
        customRadius = 8,
        customDuration = 10,
        debugPanel = false,
        debugPanelPos = nil,
        styleRev = 5, -- new installs: the one-time setting changes of older versions don't apply
        skills = {},
    }
    local function add(skill)
        defaults.skills[skill.key] = { enabled = true, color = { skill.color[1], skill.color[2], skill.color[3] } }
    end
    for _, group in ipairs(GHM.SKILL_GROUPS) do
        for _, skill in ipairs(group.skills) do add(skill) end
    end
    add(GHM.CUSTOM_SKILL)
    return defaults
end

local function EnsureSkillSettings()
    local defaults = GHM.BuildDefaults()
    sv.skills = sv.skills or {}
    for key, def in pairs(defaults.skills) do
        local s = sv.skills[key]
        if type(s) ~= "table" then
            sv.skills[key] = ZO_DeepTableCopy(def)
        else
            if s.enabled == nil then s.enabled = true end
            if type(s.color) ~= "table" then s.color = ZO_DeepTableCopy(def.color) end
        end
    end
end

------------------------------------------------------------------------
-- 3D window
------------------------------------------------------------------------
local function CreateWindow()
    local win = WM:CreateTopLevelWindow(GHM.name .. "Window")
    win:SetAnchorFill(GuiRoot)
    win:SetMouseEnabled(false)
    win:Create3DRenderSpace()
    GHM.win = win

    -- helper control used to read the camera position / direction
    local cam = WM:CreateControl(GHM.name .. "Camera", win, CT_CONTROL)
    cam:Create3DRenderSpace()
    GHM.camera = cam

    local fragment = ZO_SimpleSceneFragment:New(win)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    -- back from a menu, the map, a cutscene or a special camera: draw on fresh render spaces
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWN then GHM.RepairDrawing("HUD shown again") end
    end)
end

-- After loading screens the 3D render spaces can go stale (circles stopped showing until
-- /reloadui). Every load rebuilds them; GHM.RepairDrawing does it at other moments.
function GHM.RebuildRenderSpaces()
    local function rebuild(ctrl)
        if ctrl.Destroy3DRenderSpace then ctrl:Destroy3DRenderSpace() end
        ctrl:Create3DRenderSpace()
    end
    rebuild(GHM.win)
    rebuild(GHM.camera)
    GHM.Mesh.RebuildRenderSpaces()
    GHM.renderSpaceRebuilds = (GHM.renderSpaceRebuilds or 0) + 1
end

--[[ Self-repair (1.8.1). The render spaces can also go stale with no loading screen and no
     error: after some boss mechanics (a portal to another part of the arena, a screen or
     camera effect) the markers stayed invisible until you left the trial. They are now
     rebuilt, markers and all, whenever such a moment is noticed: the HUD showing again,
     being revived, a jump of 40+ m, a zone change, the game moving its 3D origin, the
     camera reading back far from you (see Watch), the first marker after a quiet spell,
     and /ghm fix. A rebuild costs about a millisecond. ]]
local REPAIR_GAP_MS = 2000   -- at most one rebuild per 2 s (one asked for sooner waits)
local IDLE_REPAIR_MS = 15000 -- the first marker after a quiet spell rebuilds if the last rebuild is this old
local lastRepair, pendingRepair = 0, nil

function GHM.RepairDrawing(reason, force)
    if not GHM.win then return false end
    local now = GetGameTimeMilliseconds()
    if not force and now - lastRepair < REPAIR_GAP_MS then
        pendingRepair = pendingRepair or reason
        return false
    end
    lastRepair, pendingRepair = now, nil
    GHM.RebuildRenderSpaces()
    GHM.lastRepair = reason
    GHM.DebugPrint("3D drawing rebuilt (%s)", reason)
    if #markers > 0 then
        for _, m in ipairs(markers) do
            m.layoutDirty = true
            m.visual.cr = nil
        end
        GHM.OnUpdate() -- back in place before the next frame is drawn
    end
    return true
end

------------------------------------------------------------------------
-- Positions
------------------------------------------------------------------------
local function GetPlayerWorldPos()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    return x, y, z
end
GHM.GetPlayerWorldPos = GetPlayerWorldPos

-- x, groundY, z, grounded: the floor under you, also while jumping or falling
function GHM.GetPlayerGround()
    return GHM.Terrain.PlayerGround()
end

--[[ Where you were a moment ago (1.10.2). The server knows your position slightly late, and it
     places the areas you drop at your feet: cast on the run, they land a little behind where
     you pressed the key. Measured in two clips with the standard: 0.2 m behind at ~6.6 m/s,
     1.1 m at ~13 m/s, both straight back along the way you ran = about 0.07 s. ]]
local CAST_LAG_MS = 70
local TRAIL_MAX_MS = 350    -- older positions say nothing about now
local TRAIL_MAX_SPEED = 2.5 -- cm/ms (25 m/s): faster is a teleport or a leap, not running
local trail = {}            -- your last two positions (from OnTick, 10x a second)

local function RecordTrail()
    local _, x, _, z = GetUnitRawWorldPosition("player")
    local t = trail
    t.t2, t.x2, t.z2 = t.t1, t.x1, t.z1
    t.t1, t.x1, t.z1 = GetGameTimeMilliseconds(), x, z
end

-- x, z shifted back to where you were CAST_LAG_MS ago; unchanged if that isn't known
local function LagBehind(x, z)
    local now = GetGameTimeMilliseconds()
    local t, ox, oz = trail.t1, trail.x1, trail.z1
    if t and now - t < CAST_LAG_MS then t, ox, oz = trail.t2, trail.x2, trail.z2 end
    if not t then return x, z end
    local age = now - t
    if age < CAST_LAG_MS or age > TRAIL_MAX_MS then return x, z end
    local dx, dz = ox - x, oz - z
    local far = TRAIL_MAX_SPEED * age
    if dx * dx + dz * dz > far * far then return x, z end
    local k = CAST_LAG_MS / age
    return x + dx * k, z + dz * k
end

-- learned ground height at x, z (world cm); refY picks the floor; refY itself if unknown
function GHM.GroundAt(x, z, refY)
    return GHM.Terrain.Height(x, z, refY) or refY
end

local function ReadCamera()
    Set3DRenderSpaceToCurrentCamera(GHM.camera:GetName())
    local cx, cy, cz = GHM.camera:Get3DRenderSpaceOrigin()
    local fx, fy, fz = GHM.camera:Get3DRenderSpaceForward()
    return cx, cy, cz, fx, fy, fz
end

-- horizontal camera direction (unit vector, world axes) and its yaw
function GHM.GetCameraForward()
    local _, _, _, fx, _, fz = ReadCamera()
    local len = math.sqrt(fx * fx + fz * fz)
    if len < 0.0001 then return 0, 1, 0 end
    fx, fz = fx / len, fz / len
    return fx, fz, math.atan2(fx, fz)
end

local function WrapAngle(a)
    while a > math.pi do a = a - 2 * math.pi end
    while a <= -math.pi do a = a + 2 * math.pi end
    return a
end

--[[
  Direction your character is facing (not the camera), as a world unit vector + yaw.

  The game reports the character's heading in map terms. The 3D yaw is
  yaw = headingSign * heading + headingOffset, a fixed relationship that
  GHM.CalibrateHeading learns from the camera while you play (sign first, then
  offset). Once learned, only the character heading is used, so the rectangle
  doesn't jitter from mixing two values that update at different times.
]]
local headingOffset -- learned per load (world axes could differ between zones)

function GHM.GetCharacterForward()
    local _, _, charH = GetMapPlayerPosition("player")
    if type(charH) == "number" and headingOffset then
        local yaw = (sv.headingSign or 1) * charH + headingOffset
        return math.sin(yaw), math.cos(yaw), yaw
    end
    -- not calibrated yet: rotate the camera direction by the character/camera difference
    local cfx, cfz, camYaw = GHM.GetCameraForward()
    local camH = GetPlayerCameraHeading()
    if type(charH) ~= "number" or type(camH) ~= "number" then return cfx, cfz, camYaw end
    local yaw = camYaw + (sv.headingSign or 1) * WrapAngle(charH - camH)
    return math.sin(yaw), math.cos(yaw), yaw
end

local calib = {}
function GHM.ResetHeadingCalibration()
    headingOffset = nil
    calib = { offSin = 0, offCos = 0, offN = 0 }
    EM:RegisterForUpdate(GHM.name .. "_Calib", 100, GHM.CalibrateHeading)
end

function GHM.CalibrateHeading()
    if not HUD_SCENE:IsShowing() and not HUD_UI_SCENE:IsShowing() then calib.last = nil; return end
    local _, _, yaw = GHM.GetCameraForward()
    local h = GetPlayerCameraHeading()
    if type(h) ~= "number" then return end

    if calib.last then
        local dy, dh = WrapAngle(yaw - calib.last[1]), WrapAngle(h - calib.last[2])
        if not sv.headingSign then
            -- 1) which way round: does the yaw turn the same way as the heading?
            if math.abs(dh) > 0.05 and math.abs(dh) < 1.5 and math.abs(math.abs(dy) - math.abs(dh)) < 0.2 then
                local s = (dy * dh > 0) and 1 or -1
                if s == calib.sign then calib.votes = calib.votes + 1 else calib.sign, calib.votes = s, 1 end
                if calib.votes >= 5 then
                    sv.headingSign = s
                    GHM.DebugPrint("heading direction learned: %d", s)
                end
            end
        elseif math.abs(dh) < 0.01 and math.abs(dy) < 0.01 then
            -- 2) offset: only sample while the camera is still, so both values agree
            local off = WrapAngle(yaw - sv.headingSign * h)
            calib.offSin, calib.offCos = calib.offSin + math.sin(off), calib.offCos + math.cos(off)
            calib.offN = calib.offN + 1
            if calib.offN >= 10 then
                headingOffset = math.atan2(calib.offSin, calib.offCos)
                GHM.DebugPrint("heading offset learned: %.3f", headingOffset)
                EM:UnregisterForUpdate(GHM.name .. "_Calib")
            end
        end
    end
    calib.last = { yaw, h }
end

--[[
  Where the reticle meets the ground, clamped to maxRange metres.

  The camera ray is traced against the learned terrain (GHM.Terrain), so aiming
  up or down a slope lands where the game puts it. Where the ground is unknown,
  it counts as a flat floor at the height you stand on. While you jump, that is
  the floor under you, not your height in the air (the air height made the old
  circle land too close).
  World units are centimetres, render-space units are metres (same axes).
]]
function GHM.GetAimPoint(maxRange)
    local px, gy, pz = GHM.GetPlayerGround()
    local T = GHM.Terrain

    if sv.snapToTarget and DoesUnitExist("reticleover") then
        local _, tx, ty, tz = GetUnitRawWorldPosition("reticleover")
        local dx, dz = (tx - px) / 100, (tz - pz) / 100
        if dx * dx + dz * dz <= maxRange * maxRange then
            if (IsUnitInAir("reticleover") or IsUnitFalling("reticleover")) then
                ty = math.min(ty, T.Height(tx, tz, ty) or ty)
            end
            return tx, ty, tz
        end
    end

    local cx, cy, cz, fx, fy, fz = ReadCamera()
    local CX, CY, CZ = GuiRender3DPositionToWorldPosition(cx, cy, cz)

    -- start the trace about where the ray passes you (the ground behind you doesn't count)
    local fh = math.sqrt(fx * fx + fz * fz)
    local back = math.sqrt((px - CX) ^ 2 + (pz - CZ) ^ 2) / 100
    local t0 = fh > 0.05 and math.max(0, (back - 1.5) / fh) or 0
    local t1 = math.min(t0 + (maxRange + 8) / math.max(fh, 0.25), t0 + 90)
    local hx, hy, hz = T.Raycast(CX, CY, CZ, fx, fy, fz, t0, t1, gy)

    local ox, oz -- offset from you, metres
    if hx then
        ox, oz = (hx - px) / 100, (hz - pz) / 100
    elseif fy < -0.001 then
        -- flat floor at your feet
        local t = (gy - CY) / 100 / fy
        ox, oz = (CX + fx * t * 100 - px) / 100, (CZ + fz * t * 100 - pz) / 100
        hy = gy
    else
        ox, oz = fx * 10000, fz * 10000
    end

    local dist = math.sqrt(ox * ox + oz * oz)
    local clamped = false
    if dist > maxRange and dist > 0 then
        ox, oz = ox / dist * maxRange, oz / dist * maxRange
        clamped = true
    end
    local wx, wz = px + ox * 100, pz + oz * 100
    if clamped or not hy then
        hy = T.Height(wx, wz, gy) or gy
    end
    return wx, hy, wz
end

------------------------------------------------------------------------
-- Markers
------------------------------------------------------------------------
local function StartUpdates()
    if updating then return end
    updating = true
    EM:RegisterForUpdate(UPDATE_NAME, 0, GHM.OnUpdate)
end

local function StopUpdates()
    if not updating then return end
    updating = false
    EM:UnregisterForUpdate(UPDATE_NAME)
end

function GHM.GetSkillRadius(skill)
    if skill == GHM.CUSTOM_SKILL then return sv.customRadius end
    return skill.radius
end

function GHM.GetSkillDuration(skill)
    if skill == GHM.CUSTOM_SKILL then return sv.customDuration end
    return skill.duration
end

-- Ask the game for radius/duration of the actual cast (accounts for rank); fall back to table values.
local function QueryAbilityStats(abilityId, skill)
    local radius, duration = GHM.GetSkillRadius(skill), GHM.GetSkillDuration(skill)
    if abilityId and abilityId ~= 0 and skill ~= GHM.CUSTOM_SKILL then
        local r = GetAbilityRadius(abilityId)
        if type(r) == "number" and r >= 100 and r <= 4000 then radius = r / 100 end
        local dur = GetAbilityDuration(abilityId)
        if type(dur) == "number" and dur >= 1000 and dur <= 60000 then duration = dur / 1000 end
    end
    return radius, duration
end

--[[ opts: x, y, z (y = ground height), radius, duration, isAlly, sourceName,
           shape, fwdX, fwdZ, yaw (rect/orb), speed (orb, m/s), length/width (rect, m) ]]
function GHM.AddMarker(skill, opts)
    local now = GetGameTimeMilliseconds()
    local m = {
        skill = skill,
        shape = opts.shape or skill.shape or "ground",
        x = opts.x, y = opts.y, z = opts.z,
        x0 = opts.x, z0 = opts.z,
        radius = opts.radius,
        start = now,
        expires = now + opts.duration * 1000,
        isAlly = opts.isAlly,
        sourceName = opts.sourceName,
        casterName = opts.casterName, -- ally markers: who cast it (plain character name)
        shared = opts.shared,         -- sent by the caster, so it's exact
        abilityId = opts.abilityId,
        look = opts.look,             -- shared: color and opacities the caster draws it with
        fwdX = opts.fwdX or 0, fwdZ = opts.fwdZ or 1,
        yaw = opts.yaw or 0,
        speed = opts.speed or 0,
        length = opts.length or RECT_BASE_L,
        width = opts.width or RECT_BASE_W,
        following = opts.following,
        moves = (opts.shape or skill.shape) == "orb", -- drawn as a moving marker (Mesh.Update)
        followUntil = opts.followUntil,
        inside = false,
        dist = 0,
        layoutDirty = true,
    }
    if #markers == 0 and now - lastRepair > IDLE_REPAIR_MS then GHM.RepairDrawing("first marker after a pause") end
    m.visual = GHM.Mesh.NewVisual(m)
    markers[#markers + 1] = m
    StartUpdates()
    return m
end

local function KillMarker(m)
    m.dead = true
    GHM.Mesh.ReleaseVisual(m.visual)
end

-- Removes markers matching filter(m). Used so a recast replaces the previous area,
-- like the game does (the old one disappears when you cast the skill again).
function GHM.RemoveMarkers(filter)
    for i = #markers, 1, -1 do
        local m = markers[i]
        if filter(m) then
            KillMarker(m)
            table.remove(markers, i)
        end
    end
end


--[[ What kind of place you are in (1.6.7), for "Only in group instances" and the Memory
     section. Group dungeons, trials and arenas are the zones the game gives a difficulty
     (normal/veteran); trials and arenas are also named by zone id, since some report as
     raids and some don't. ]]
local TRIAL_ZONES = {
    [636] = true, [638] = true, [639] = true, [725] = true, [975] = true, [1000] = true, [1051] = true,
    [1121] = true, [1196] = true, [1263] = true, [1344] = true, [1427] = true, [1478] = true, [1548] = true,
}
local ARENA_ZONES = { [635] = true, [677] = true, [1082] = true, [1227] = true, [1436] = true }

-- "overland", "delve", "dungeon", "trial", "arena" or "house"
function GHM.ZoneKind(zoneId)
    if GetCurrentZoneHouseId and (GetCurrentZoneHouseId() or 0) ~= 0 then return "house" end
    zoneId = zoneId or (GetUnitRawWorldPosition("player"))
    if ARENA_ZONES[zoneId] then return "arena" end
    if TRIAL_ZONES[zoneId] then return "trial" end
    local inDungeon = not IsUnitInDungeon or IsUnitInDungeon("player")
    local hasDifficulty = GetCurrentZoneDungeonDifficulty and GetCurrentZoneDungeonDifficulty() ~= (DUNGEON_DIFFICULTY_NONE or 0)
    if IsPlayerInRaid and IsPlayerInRaid() and inDungeon then return "trial" end
    if inDungeon and hasDifficulty then return "dungeon" end
    if IsUnitInDungeon and IsUnitInDungeon("player") then return "delve" end
    return "overland"
end

-- group dungeons, trials and arenas (1.6.6)
function GHM.InGroupInstance()
    local k = GHM.ZoneKind()
    return k == "dungeon" or k == "trial" or k == "arena"
end

-- learn ground here? (Memory → Only learn in group instances, forced on by General → Only in group instances)
function GHM.LearnOnlyInInstances()
    return sv and (sv.terrainInstancesOnly or sv.groupInstancesOnly) or false
end
-- may new markers be drawn here and now
function GHM.IsActive()
    if not sv or not sv.enabled then return false end
    if sv.groupInstancesOnly and not GHM.InGroupInstance() then return false end
    return true
end
function GHM.ClearMarkers()
    for i = #markers, 1, -1 do
        KillMarker(markers[i])
        markers[i] = nil
    end
    allyInstances = {}
    StopUpdates()
end

function GHM.RefreshVisualSettings()
    GHM.Mesh.RefreshSettings(markers)
end

-- Lite mode (1.7.4): the same markers and features, refreshed less often (see Terrain.SetLite, Mesh.SetLite)
function GHM.ApplyLiteMode()
    local lite = sv.liteMode == true
    GHM.Terrain.SetLite(lite)
    GHM.Mesh.SetLite(lite)
    for _, m in ipairs(markers) do m.layoutDirty = true end
end

--[[ Custom appearance per skill (1.6.2): a skill with "Custom appearance" on uses its
     own copy of these Appearance settings; every other skill uses the main ones. ]]
GHM.STYLE_KEYS = { "fillAlpha", "lineAlpha", "glowAlpha", "additiveGlow", "sizeScale", "fadeOutTime", "heightOffset", "lineWidth" }

-- the value of one Appearance setting for marker m (or a skill table)
function GHM.Style(m, key)
    local skill = m and (m.skill or m)
    local s = skill and skill.key and sv.skills[skill.key]
    if s and s.customLook and s.style and s.style[key] ~= nil then return s.style[key] end
    return sv[key]
end

-- turning Custom appearance on starts from the current main look
function GHM.SetCustomLook(skillKey, on)
    local s = sv.skills[skillKey]
    if not s then return end
    s.customLook = on and true or nil
    if on and type(s.style) ~= "table" then
        s.style = {}
        for _, k in ipairs(GHM.STYLE_KEYS) do s.style[k] = sv[k] end
    end
    GHM.RefreshVisualSettings()
end

-- a shared marker drawn the way its caster set it up?
local function UsesCasterLook(m)
    return m.look ~= nil and sv.allyLook ~= "mine"
end

local function GetMarkerColor(m)
    if m.isAlly and not sv.allyUseOwnColor then
        return sv.allyColor[1], sv.allyColor[2], sv.allyColor[3]
    end
    local c = sv.skills[m.skill.key].color
    return c[1], c[2], c[3]
end

--[[ color, fill, outline (0-2) and glow opacity a marker is drawn with, before fading:
     yours: your settings · shared: the caster's look, or your ally settings · guessed: your ally settings ]]
function GHM.GetMarkerLook(m)
    local fillMult = sv.outsideFillMult or 0.55
    if m.isAlly then
        if UsesCasterLook(m) then
            local L = m.look
            return L.r, L.g, L.b, L.fill, L.line, L.glow
        end
        local r, g, b = GetMarkerColor(m)
        local k = sv.allyAlphaMult or 1
        return r, g, b, (sv.allyFillAlpha or 0) * fillMult * k, (sv.allyLineAlpha or 1) * k, GHM.Style(m, "glowAlpha") * k
    end
    local r, g, b = GetMarkerColor(m)
    return r, g, b, GHM.Style(m, "fillAlpha") * fillMult, GHM.Style(m, "lineAlpha"), GHM.Style(m, "glowAlpha")
end

-- is the player inside marker m? also stores the distance (metres)
local function UpdateInside(m, px, pz)
    local dx, dz = (px - m.x) / 100, (pz - m.z) / 100
    local dist = math.sqrt(dx * dx + dz * dz)
    m.dist = dist
    local inside
    if m.shape == "rect" then
        -- m.x/m.z is the rectangle's centre; check along/across its facing
        local along = dx * m.fwdX + dz * m.fwdZ
        local across = dx * m.fwdZ - dz * m.fwdX
        if m.following then
            -- you're the caster standing on its back edge: always count as inside,
            -- otherwise the fill would flicker between bright and dim every frame
            inside = true
        else
            -- small tolerance on the caster's edge for the same reason
            inside = along >= -m.length / 2 - 0.5 and along <= m.length / 2 and math.abs(across) <= m.width / 2
        end
    else
        inside = dist <= m.radius
    end
    m.inside = inside
end

function GHM.OnUpdate()
    local now = GetGameTimeMilliseconds()
    local px, _, pz = GetPlayerWorldPos()
    for i = #markers, 1, -1 do
        local m = markers[i]
        local settings = sv.skills[m.skill.key]
        if now >= m.expires or not settings.enabled or not sv.enabled then
            KillMarker(m)
            table.remove(markers, i)
        else
            if m.shape == "orb" then
                if m.settling then GHM.SettleOrb(m, now) end
                local t = (now - m.start) / 1000
                m.x = m.x0 + m.fwdX * m.speed * t * 100
                m.z = m.z0 + m.fwdZ * m.speed * t * 100 -- (its ground height: when it is fitted, Mesh.Update)
            elseif m.following then
                if now >= m.followUntil then
                    GHM.LockMarker(m, "windup timeout")
                else
                    GHM.FollowCharacter(m)
                end
            end
            UpdateInside(m, px, pz)
            if m.guess then GHM.CheckGuessMiss(m, now, px, pz) end
            GHM.Mesh.Update(m, now)

            local alpha = 1
            local remaining = (m.expires - now) / 1000
            local fadeOut = GHM.Style(m, "fadeOutTime")
            if fadeOut > 0 and remaining < fadeOut then
                alpha = remaining / fadeOut
            end
            alpha = alpha * zo_min(1, (now - m.start) / 120)
            -- still winding up (not fired yet): show a faint preview
            if m.following then alpha = alpha * 0.45 end
            -- in 2% steps: a fade changes the quads' colour ~50 times, not on every frame
            alpha = math.floor(alpha * 50 + 0.5) * 0.02

            -- always the look it has when you're outside it (no brightening when you step in)
            local r, g, b, fill, line, glow = GHM.GetMarkerLook(m)
            GHM.Mesh.SetColors(m, r, g, b, fill * alpha, line * alpha, glow * alpha)
        end
    end
    if #markers == 0 then StopUpdates() end
end

------------------------------------------------------------------------
-- Own casts
------------------------------------------------------------------------
local function DebugPrint(fmt, ...)
    if GHM.debugMode then d(string.format("|c33FF55[GHM]|r " .. fmt, ...)) end
end
GHM.DebugPrint = DebugPrint

local function ShareMarker(m)
    if GHM.Share and GHM.Share.SendMarker(m) then
        DebugPrint("shared %s with the group", m.skill.name)
    end
end

local function NormName(name)
    return zo_strformat(SI_UNIT_NAME, name or "")
end

-- keep a winding-up rectangle at your feet, pointing where your character faces
function GHM.FollowCharacter(m, snap)
    local px, gy, pz = GHM.GetPlayerGround()
    local _, _, target = GHM.GetCharacterForward()
    -- ease toward the facing instead of jumping, so the rectangle turns smoothly
    local now = GetGameTimeMilliseconds()
    if snap or not m.lastFollow then
        m.yaw = target
    else
        local k = zo_min(1, (now - m.lastFollow) / 1000 * 18)
        m.yaw = WrapAngle(m.yaw + WrapAngle(target - m.yaw) * k)
    end
    m.lastFollow = now
    local fx, fz = math.sin(m.yaw), math.cos(m.yaw)
    m.fwdX, m.fwdZ = fx, fz
    m.x = px + fx * m.length / 2 * 100
    m.z = pz + fz * m.length / 2 * 100
    -- the rectangle's centre is ~10 m ahead: its own ground height (slopes)
    m.y = GHM.GroundAt(m.x, m.z, gy)
end

--[[ An orb cast in the air (1.9.2, measured in two clips). Usually the cast turns your
     character to the camera within 0.1 s, and the orb flies where the camera looked at the key
     press. Sometimes the character doesn't turn, and the orb flies the way it faces instead,
     up to backwards. Which one it is only shows after the press, so the marker starts along
     the camera and changes to the character's direction if that hasn't come round in time.
     The orb itself only becomes visible after about 0.4 s. ]]
local AIR_FACING_MS, AIR_SETTLE_MS = 100, 250
local AIR_TURNED = math.rad(35) -- this close to the camera's direction, the character has turned
function GHM.SettleOrb(m, now)
    local age = now - m.start
    local _, _, yaw = GHM.GetCharacterForward()
    if math.abs(WrapAngle(yaw - m.yaw)) < AIR_TURNED then
        m.settling = nil
    else
        -- its facing at the cast: what it does later (landing, running on) doesn't count
        if not m.facing or age <= AIR_FACING_MS then m.facing = yaw end
        if age < AIR_SETTLE_MS then return end
        m.settling = nil
        m.yaw = m.facing
        m.fwdX, m.fwdZ = math.sin(m.yaw), math.cos(m.yaw)
        m.layoutDirty = true
        DebugPrint("%s: cast in the air without turning, it flies the way you face", m.skill.name)
    end
    if m.shareOnLock then
        m.shareOnLock = nil
        ShareMarker(m)
    end
end

-- the skill actually fired: freeze the area where it landed
function GHM.LockMarker(m, reason)
    if not m.following then return end
    GHM.FollowCharacter(m, true)
    m.following = false
    m.layoutDirty = true
    m.expires = GetGameTimeMilliseconds() + sv.burstTime * 1000
    DebugPrint("%s fired (%s), %.2fs after press", m.skill.name, reason, (GetGameTimeMilliseconds() - m.start) / 1000)
    if m.shareOnLock then
        m.shareOnLock = nil
        ShareMarker(m)
    end
end

function GHM.LockFiring(skill, reason)
    for _, m in ipairs(markers) do
        if m.following and not m.isAlly and m.skill == skill then GHM.LockMarker(m, reason) end
    end
end

-- Creates the marker for one of your own casts, according to the skill's shape
function GHM.PlaceForPlayer(skill, abilityId, isTest)
    local radius, duration = QueryAbilityStats(abilityId, skill)
    local shape = skill.shape or "ground"
    local opts = { radius = radius, duration = duration, shape = shape }
    local settling

    if shape == "ground" then
        opts.x, opts.y, opts.z = GHM.GetAimPoint(skill.range or 28)
    else
        -- your feet (the floor under you, also mid-jump)
        opts.x, opts.y, opts.z = GHM.GetPlayerGround()
        opts.fwdX, opts.fwdZ, opts.yaw = GHM.GetCameraForward()
        if shape == "self" then
            opts.x, opts.z = LagBehind(opts.x, opts.z)
            -- planted a little ahead of you (Standard of Might)
            local ahead = (skill.forward or 0) * 100
            opts.x, opts.z = opts.x + opts.fwdX * ahead, opts.z + opts.fwdZ * ahead
            opts.y = GHM.GroundAt(opts.x, opts.z, opts.y)
        end
        if shape == "pulse" then
            opts.duration = sv.burstTime
        elseif shape == "rect" then
            --[[ Combat Prayer & co. are "instant" but only fire when the staff slams down
                 (~0.65s after the key press, measured from gameplay). Until then the
                 rectangle follows your character's facing; it locks when the skill's
                 heal lands (or after the windup time). ]]
            local windup = sv.prayerWindup or 0.7
            if windup > 0 then
                opts.following = true
                opts.followUntil = GetGameTimeMilliseconds() + windup * 1000 -- the heal event can lock it sooner
                opts.duration = windup + sv.burstTime + 1
            else
                -- windup 0: place it locked straight away, where you face on the key press
                opts.duration = sv.burstTime
            end
            opts.fwdX, opts.fwdZ, opts.yaw = GHM.GetCharacterForward()
            -- the game reports the rectangle's length as its radius (20m for Combat Prayer)
            opts.length = (radius >= 5 and radius <= 40) and radius or (skill.length or RECT_BASE_L)
            opts.width = skill.width or RECT_BASE_W
            -- the rectangle starts at your feet and extends forward; markers are stored by centre
            opts.x = opts.x + opts.fwdX * opts.length / 2 * 100
            opts.z = opts.z + opts.fwdZ * opts.length / 2 * 100
            opts.y = GHM.GroundAt(opts.x, opts.z, opts.y)
        elseif shape == "orb" then
            -- it flies where the camera looks; cast in the air, see SettleOrb
            settling = IsUnitInAir("player") or IsUnitFalling("player")
            -- the orb appears on top of you and floats forward (speed measured in game)
            opts.speed = (skill.speed or 1.5) * (sv.orbSpeedScale or 1)
        end
    end
    if GHM.debugMode then
        local r = abilityId and GetAbilityRadius(abilityId)
        DebugPrint("placed %s [%s] r=%.1fm d=%.1fs%s, the game says radius %s", skill.name, shape, radius, opts.duration,
            isTest and " (test)" or "", type(r) == "number" and r > 0 and string.format("%.1fm", r / 100) or "unknown")
    end
    -- recasting replaces your previous one of the same skill
    GHM.RemoveMarkers(function(m) return not m.isAlly and m.skill == skill end)
    opts.abilityId = abilityId
    local m = GHM.AddMarker(skill, opts)
    m.settling = settling
    -- tell the group where it is; a winding-up one once it fires and its spot is final
    if m.following or settling then m.shareOnLock = true else ShareMarker(m) end
    return m
end

local function PlaceOwn(skill, abilityId)
    if not GHM.IsActive() or not sv.showOwn then return end
    if not sv.skills[skill.key].enabled then return end
    local now = GetGameTimeMilliseconds()
    if lastOwnPlacement[skill.key] and now - lastOwnPlacement[skill.key] < OWN_DEDUPE_MS then return end
    lastOwnPlacement[skill.key] = now
    GHM.PlaceForPlayer(skill, abilityId)
end

local function OnSlotAbilityUsed(_, slotIndex)
    local abilityId = GetSlotBoundId(slotIndex)
    if not abilityId or abilityId == 0 then return end
    local skill = GHM.FindSkill(abilityId)
    if GHM.debugMode then
        DebugPrint("slot %d used: %s (%d)%s", slotIndex, GetAbilityName(abilityId), abilityId, skill and " -> tracked" or "")
    end
    if skill then PlaceOwn(skill, abilityId) end
end

-- Backup trigger in case the slot event is missed. Only BEGIN is used:
-- EFFECT_GAINED can repeat on every tick and would spawn duplicate circles.
local function OnOwnCombatEvent(_, result, isError, abilityName, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
    if isError then return end
    if result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL then
        -- your heal landing on anyone = the moment a windup skill (Combat Prayer) actually fired
        local skill = GHM.FindSkill(abilityId, abilityName)
        if skill and skill.shape == "rect" then GHM.LockFiring(skill, "heal landed") end
        return
    end
    if result ~= ACTION_RESULT_BEGIN then return end
    local skill = GHM.FindSkill(abilityId, abilityName)
    if skill then PlaceOwn(skill, abilityId) end
end

------------------------------------------------------------------------
-- Heals landing on you (yours and allies')
------------------------------------------------------------------------
local HEAL_RESULTS = {
    [ACTION_RESULT_HEAL] = true,
    [ACTION_RESULT_CRITICAL_HEAL] = true,
    [ACTION_RESULT_HOT_TICK] = true,
    [ACTION_RESULT_HOT_TICK_CRITICAL] = true,
}

local function RecordReceived(skill, abilityName, sourceName, sourceType, sourceUnitId, hitValue)
    local now = GetGameTimeMilliseconds()
    local key = skill.key .. ":" .. tostring(sourceUnitId)
    local entry = GHM.receiving[key]
    if not entry or now - entry.last > RECEIVE_TIMEOUT_MS then
        entry = { skill = skill, ticks = 0, total = 0, first = now }
        GHM.receiving[key] = entry
    end
    entry.abilityName = zo_strformat(SI_ABILITY_NAME, abilityName)
    entry.isPlayer = sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET
    entry.source = entry.isPlayer and "you" or zo_strformat(SI_UNIT_NAME, sourceName)
    entry.ticks = entry.ticks + 1
    entry.total = entry.total + (hitValue or 0)
    entry.last = now
end

------------------------------------------------------------------------
-- Group members' areas, sent by them (exact)
------------------------------------------------------------------------
local SHARE_LATENCY = 0.8 -- s: usual time between their cast and the message reaching you

function GHM.OnSharedMarker(unitTag, caster, data)
    if not sv or not GHM.IsActive() or not sv.showShared then return end
    -- world positions only mean something in the same zone
    local zid = GetUnitRawWorldPosition(unitTag)
    local myZid = GetUnitRawWorldPosition("player")
    if zid and zid ~= 0 and myZid and myZid ~= 0 and zid ~= myZid then return end

    local d = GHM.Share.Decode(data)
    local skill = GHM.FindSkill(d.abilityId)
    if not skill or skill.personal then return end
    local settings = sv.skills[skill.key]
    if not settings or not settings.enabled then return end

    local shape = skill.shape or "ground"
    local opts = {
        x = d.x, y = d.y, z = d.z,
        radius = d.size >= 0.5 and d.size or GHM.GetSkillRadius(skill),
        duration = zo_max(0.3, d.duration - SHARE_LATENCY),
        shape = shape, fwdX = d.fwdX, fwdZ = d.fwdZ, yaw = d.yaw,
        isAlly = true, shared = true, sourceName = caster, casterName = caster, abilityId = d.abilityId,
        look = d.look,
    }
    if shape == "rect" then
        opts.length = (d.size >= 5 and d.size <= 40) and d.size or (skill.length or RECT_BASE_L)
        opts.width = skill.width or RECT_BASE_W
    elseif shape == "orb" then
        opts.speed = (skill.speed or 1.5) * (sv.orbSpeedScale or 1)
    end
    -- their recast replaces their previous one, and the exact spot replaces any guess
    GHM.RemoveMarkers(function(o) return o.isAlly and o.skill == skill and o.casterName == caster end)
    local m = GHM.AddMarker(skill, opts)
    -- an orb has been flying since they cast it
    if shape == "orb" then m.start = m.start - SHARE_LATENCY * 1000 end
    DebugPrint("%s's %s received (exact)", caster, skill.name)
    return m
end

------------------------------------------------------------------------
-- Allies without the addon: guessed from their heals on you
------------------------------------------------------------------------
--[[
  The game only reports an ally's area when it heals *you*, never where it was
  placed. Each tick on you says "you're inside it now"; ticks that stop right
  after you moved say "you walked out of it". A grid of possible centres around
  the first tick is scored against all of that, and the marker sits at the
  weighted average of the ones that fit best. For a group member we also know
  where they stood: an area centred on them sits about there, and a ground area
  is within their casting range.
]]
local GUESS_STEP = 100        -- cm between possible centres
local GUESS_IN_PENALTY = 4    -- a centre that couldn't have healed you on a tick
local GUESS_OUT_PENALTY = 1.5 -- a centre that should have healed you when the ticks stopped

local function FindGroupTagByName(name)
    if not IsUnitGrouped("player") then return nil end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and NormName(GetUnitName(tag)) == name then return tag end
    end
    return nil
end

local function NewGuess(skill, x, z, r, casterTag)
    local g = { r = r, cands = {}, tx = x, tz = z }
    local cx, cz
    if casterTag then
        local _, ux, _, uz = GetUnitRawWorldPosition(casterTag)
        if ux and (ux ~= 0 or uz ~= 0) then cx, cz = ux, uz end
    end
    local reach = ((skill.range or 28) + 5) * 100
    local n = math.ceil(r / GUESS_STEP)
    for i = -n, n do
        for j = -n, n do
            local dx, dz = i * GUESS_STEP, j * GUESS_STEP
            if dx * dx + dz * dz <= r * r then
                local c = { x = x + dx, z = z + dz, s = 0 }
                if cx then
                    local ex, ez = (c.x - cx) / 100, (c.z - cz) / 100
                    local d2 = ex * ex + ez * ez
                    if skill.shape == "self" then
                        c.s = -d2 / 2  -- centred on the caster (they may have moved a little since)
                    elseif d2 > (reach / 100) ^ 2 then
                        c.s = -2                  -- out of their casting range
                    end
                end
                g.cands[#g.cands + 1] = c
            end
        end
    end
    return g
end

local function GuessBest(g)
    local best = -math.huge
    for _, c in ipairs(g.cands) do if c.s > best then best = c.s end end
    return best
end

-- inside = you were healed at x,z: drop centres farther than the radius.
-- not inside = the ticks stopped there: (softly) drop centres that would still reach you.
local function GuessScore(g, x, z, inside)
    local lim = inside and (g.r + 50) or zo_max(0, g.r - 100)
    lim = lim * lim
    local pen = inside and GUESS_IN_PENALTY or GUESS_OUT_PENALTY
    for _, c in ipairs(g.cands) do
        local dx, dz = c.x - x, c.z - z
        local d2 = dx * dx + dz * dz
        if (inside and d2 > lim) or (not inside and d2 < lim) then c.s = c.s - pen end
    end
end

-- could any of the likely centres have healed you at x,z?
local function GuessFits(g, x, z)
    local best = GuessBest(g)
    local lim = (g.r + 50) ^ 2
    for _, c in ipairs(g.cands) do
        if c.s >= best - 1 then
            local dx, dz = c.x - x, c.z - z
            if dx * dx + dz * dz <= lim then return true end
        end
    end
    return false
end

local function GuessCentre(g)
    local best = GuessBest(g)
    local sx, sz, sw = 0, 0, 0
    for _, c in ipairs(g.cands) do
        local w = math.exp(c.s - best)
        sx, sz, sw = sx + c.x * w, sz + c.z * w, sw + w
    end
    return sx / sw, sz / sw
end

local function MoveGuessedMarker(m)
    local g = m.guess
    m.x, m.z = GuessCentre(g)
    m.y = GHM.GroundAt(m.x, m.z, g.sy / g.n)
    m.layoutDirty = true
end

-- called every frame for guessed markers: notice when the ticks stop after you moved
function GHM.CheckGuessMiss(m, now, px, pz)
    local g = m.guess
    if not g.period or now - g.lastTick < g.period * 1.5 + 250 then return end
    if g.lastMiss and now - g.lastMiss < g.period then return end
    -- standing still when the ticks stop says nothing (it ended, or you're out of its target cap)
    local dx, dz = px - g.tx, pz - g.tz
    if dx * dx + dz * dz < 150 * 150 then return end
    if g.mx then
        dx, dz = px - g.mx, pz - g.mz
        if dx * dx + dz * dz < 150 * 150 then return end
    end
    g.lastMiss, g.mx, g.mz = now, px, pz
    GuessScore(g, px, pz, false)
    MoveGuessedMarker(m)
end

local function TrackAllyArea(skill, sourceName, sourceType, sourceUnitId)
    if not skill.ally or (skill.shape ~= "ground" and skill.shape ~= "self") then return end
    if not GHM.IsActive() or not sv.showAlly or not sv.skills[skill.key].enabled then return end
    if sv.allyGroupOnly and sourceType ~= COMBAT_UNIT_TYPE_GROUP then return end
    local caster = NormName(sourceName)
    -- they share their areas: the exact one comes from them, no guessing
    if sv.showShared and GHM.Share and GHM.Share.IsSharer(caster) then return end

    local x, y, z = GHM.GetPlayerGround()
    local now = GetGameTimeMilliseconds()
    local key = tostring(sourceUnitId) .. ":" .. skill.key
    local inst = allyInstances[key]
    local m = inst and not inst.marker.dead and inst.marker or nil

    -- healed from a spot their area can't reach: they recast it somewhere else
    if m and not GuessFits(m.guess, x, z) then
        GHM.RemoveMarkers(function(o) return o == m end)
        m = nil
    end

    if m then
        local g = m.guess
        local gap = now - g.lastTick
        if gap >= 400 then g.period = zo_min(g.period or gap, gap) end
        g.lastTick, g.tx, g.tz = now, x, z
        g.sy, g.n = g.sy + y, g.n + 1
        GuessScore(g, x, z, true)
        MoveGuessedMarker(m)
    else
        local radius = GHM.GetSkillRadius(skill)
        local g = NewGuess(skill, x, z, radius * 100, FindGroupTagByName(caster))
        g.lastTick, g.sy, g.n = now, y, 1
        local cx, cz = GuessCentre(g)
        m = GHM.AddMarker(skill, {
            x = cx, y = GHM.GroundAt(cx, cz, y), z = cz,
            radius = radius,
            duration = GHM.GetSkillDuration(skill),
            shape = skill.shape, isAlly = true, sourceName = sourceName, casterName = caster,
        })
        m.guess = g
        allyInstances[key] = { marker = m }
    end
end

local function OnHealOnPlayer(_, result, isError, abilityName, _, _, sourceName, sourceType, _, _, hitValue, _, _, _, sourceUnitId, _, abilityId)
    if isError or not HEAL_RESULTS[result] then return end
    local skill = GHM.FindSkill(abilityId, abilityName)
    if GHM.debugMode then
        DebugPrint("heal on you: %s (%d) from %s [type %d]%s", abilityName, abilityId, zo_strformat(SI_UNIT_NAME, sourceName), sourceType, skill and " -> tracked" or "")
    end
    if not skill then return end
    if sv.debugPanel then RecordReceived(skill, abilityName, sourceName, sourceType, sourceUnitId, hitValue) end
    -- (your own windup skills are locked by the own-heal listener, which sees these too)
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER and sourceType ~= COMBAT_UNIT_TYPE_PLAYER_PET then
        -- part of "Group members' abilities", which is off while sharing is (see Share.lua)
        if GHM.Share and GHM.Share.IsOn() then TrackAllyArea(skill, sourceName, sourceType, sourceUnitId) end
    end
end

-- tracked buffs / HoTs on you (e.g. Echoing Vigor, Combat Prayer's buffs show up by name)
local function OnPlayerEffectChanged(_, changeType, _, effectName, _, _, endTime, _, _, _, _, _, _, _, _, abilityId, sourceType)
    local skill = GHM.FindSkill(abilityId, effectName)
    if not skill then return end
    if changeType == EFFECT_RESULT_FADED then
        GHM.buffs[abilityId] = nil
    else
        GHM.buffs[abilityId] = {
            skill = skill,
            name = zo_strformat(SI_ABILITY_NAME, effectName),
            endTime = endTime,
            fromPlayer = sourceType == COMBAT_UNIT_TYPE_PLAYER,
        }
    end
end

--[[ Event listeners that are only needed now and then (1.7.4). In a trial the game sends
     hundreds of combat and buff events a second; the "on you" ones only feed the debug
     panel, the chat debug and the ally guesses, so they are only listened to while one
     of those is on. ]]
local listening = {}
local function Listen(name, event, on, fn, ...)
    if on and not listening[name] then
        EM:RegisterForEvent(name, event, fn)
        EM:AddFilterForEvent(name, event, ...)
        listening[name] = true
    elseif not on and listening[name] then
        EM:UnregisterForEvent(name, event)
        listening[name] = nil
    end
end

function GHM.RefreshListeners()
    if not sv then return end
    local guessing = sv.showAlly and GHM.Share and GHM.Share.IsOn()
    Listen(GHM.name .. "HealIn", EVENT_COMBAT_EVENT, sv.debugPanel or GHM.debugMode or guessing, OnHealOnPlayer,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    Listen(GHM.name .. "Buffs", EVENT_EFFECT_CHANGED, sv.debugPanel, OnPlayerEffectChanged,
        REGISTER_FILTER_UNIT_TAG, "player")
    if not sv.debugPanel then GHM.receiving, GHM.buffs = {}, {} end
end

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------
local function Say(fmt, ...)
    d(string.format("|c33FF55[GHM]|r " .. fmt, ...))
end

function GHM.PrintTerrainStats()
    local s = GHM.Terrain.GetStats()
    local px, _, pz = GetPlayerWorldPos()
    Say("terrain: %d points learned here (%d within 10 m), %.0f samples/s, %s",
        s.levels, GHM.Terrain.CountNear(px, pz, 10), s.rate,
        s.saving and string.format("saving (%d saved for this zone)", s.saved) or "not saving here")
    Say("saved terrain: %d points in %d zones · 3D quads: %s", s.savedTotal, s.savedZones, GHM.Mesh.probeInfo)
end

local function SlashCommand(args)
    args = zo_strlower(zo_strtrim(args or ""))
    if args == "debug" then
        GHM.debugMode = not GHM.debugMode
        GHM.RefreshListeners()
        Say("chat debug %s", GHM.debugMode and "ON - cast abilities to see their IDs" or "OFF")
    elseif args == "lite" then
        sv.liteMode = not sv.liteMode
        GHM.ApplyLiteMode()
        if GHM.RefreshSettingsPanel then GHM.RefreshSettingsPanel() end
        Say("lite mode %s", sv.liteMode and "ON" or "OFF")
    elseif args == "ui" or args == "panel" then
        sv.debugPanel = not sv.debugPanel
        if GHM.UpdateDebugPanelVisibility then GHM.UpdateDebugPanelVisibility() end
    elseif args == "test" then
        GHM.PlaceForPlayer(GHM.skillsByKey.healingSprings, nil, true)
    elseif args == "prayer" or args == "rect" or args == "cone" then
        GHM.PlaceForPlayer(GHM.skillsByKey.combatPrayer, nil, true)
    elseif args == "orb" then
        GHM.PlaceForPlayer(GHM.skillsByKey.energyOrb, nil, true)
    elseif args == "pulse" then
        GHM.PlaceForPlayer(GHM.skillsByKey.echoingVigor, nil, true)
    elseif args == "share" then
        local S = GHM.Share
        if not S or not S.IsOn() then
            Say("group sharing is off in this version")
        else
            Say("sharing: %s · sending %s, showing others %s · sent %d, received %d%s",
                S.status, sv.shareOwn and "on" or "off", sv.showShared and "on" or "off", S.sent, S.received,
                S.lastFrom and (" (last from " .. S.lastFrom .. ")") or "")
        end
    elseif args == "fix" then
        GHM.RepairDrawing("/ghm fix", true)
        GHM.ResetHeadingCalibration()
        Say("rebuilt the 3D drawing (markers that went invisible should be back)")
    elseif args == "clear" then
        GHM.ClearMarkers()
    elseif args == "toggle" then
        sv.enabled = not sv.enabled
        Say(sv.enabled and "enabled" or "disabled")
    elseif args == "terrain" then
        GHM.PrintTerrainStats()
    elseif args == "dots" or args == "points" then
        GHM.Terrain.showPoints = not GHM.Terrain.showPoints
        GHM.Terrain.UpdatePoints()
        Say("learned ground points %s", GHM.Terrain.showPoints and "shown (white = solid, green = few samples, yellow = several floors)" or "hidden")
    elseif args == "forget" then
        GHM.Terrain.ForgetZone()
        Say("forgot the learned terrain of this zone")
    elseif args == "probe" then
        Say("checking how this client tilts 3D quads...")
        GHM.Mesh.Probe(function()
            local M = GHM.Mesh
            Say("3D quads: %s%s", M.probeInfo, (M.probeNote or "") ~= "" and (" (" .. M.probeNote .. ")") or "")
            if (M.probeRaw or "") ~= "" then Say("|c999999%s|r", M.probeRaw) end
        end)
    elseif args == "mesh" then
        local method = GHM.Mesh.CycleMethod()
        Say("drawing method: %s -> %s", method, GHM.Mesh.probeInfo)
    elseif args == "tilt" then
        local n, known = GHM.Mesh.FlipTilt()
        if known then
            Say("tilt guess %d/4 saved, but this client's quad axes were read, so it isn't needed", n + 1)
        else
            Say("tilt guess %d/4: cast on a slope and keep the one where the marker lies on the ground", n + 1)
        end
    elseif args == "flipv" then
        sv.texFlipV = not sv.texFlipV
        for _, m in ipairs(markers) do m.layoutDirty = true end
        Say("textures upside down: %s (matters for orb arrows, and for the fill on bumpy ground)", sv.texFlipV and "ON" or "off")
    elseif GHM.OpenSettings then
        GHM.OpenSettings()
    end
end

------------------------------------------------------------------------
-- Watch (1.8.1): notices the moments the 3D drawing can go stale with no loading screen
-- (see GHM.RepairDrawing). Runs with the ground learning, 10 times a second; costs next
-- to nothing.
------------------------------------------------------------------------
local TELEPORT_CM2 = 4000 * 4000  -- 40 m between two checks: a teleport, not running or riding
local CAMERA_FAR_CM2 = 6000 * 6000 -- the camera never gets this far from you
local watch = { n = 0 }

local function Watch()
    local w = watch
    if not w.active then return end -- (loading screens are handled by OnPlayerActivated)
    local zid, x, y, z = GetUnitRawWorldPosition("player")
    if not zid or zid == 0 then return end
    w.n = w.n + 1
    local rx, ry, rz = WorldPositionToGuiRender3DPosition(0, 0, 0)
    local reason
    if w.zone then
        if zid ~= w.zone then
            -- a new zone without a loading screen: its own ground, its own heading
            reason = "zone changed"
            GHM.Terrain.OnPlayerActivated()
            GHM.ResetHeadingCalibration()
        elseif (x - w.x) ^ 2 + (y - w.y) ^ 2 + (z - w.z) ^ 2 > TELEPORT_CM2 then
            reason = "teleported"
        elseif w.originChecks < 20 and math.abs(rx - w.rx) + math.abs(ry - w.ry) + math.abs(rz - w.rz) > 0.01 then
            -- (counted: should a client move it all the time, this check stops after 20)
            reason = "3D origin moved"
            w.originChecks = w.originChecks + 1
        end
    else
        w.originChecks = 0
    end
    w.zone, w.x, w.y, w.z, w.rx, w.ry, w.rz = zid, x, y, z, rx, ry, rz
    -- once a second while the HUD is up: is the window shown, does the camera read back right?
    if not reason and w.n % 10 == 0 and (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()) then
        if GHM.win:IsHidden() then
            w.hidden = (w.hidden or 0) + 1
            if w.hidden == 2 then
                GHM.win:SetHidden(false)
                reason = "window was left hidden"
            end
        else
            w.hidden = 0
        end
        local cx, cy, cz = ReadCamera()
        local CX, CY, CZ = GuiRender3DPositionToWorldPosition(cx, cy, cz)
        local far = (CX - x) ^ 2 + (CY - y) ^ 2 + (CZ - z) ^ 2 > CAMERA_FAR_CM2
        if far and not w.camFar then reason = reason or "camera lost" end
        w.camFar = far
    end
    if reason then
        GHM.RepairDrawing(reason)
    elseif pendingRepair and GetGameTimeMilliseconds() - lastRepair >= REPAIR_GAP_MS then
        GHM.RepairDrawing(pendingRepair)
    end
end

local function OnTick()
    Watch()
    RecordTrail()
    GHM.Terrain.Tick()
end

local function OnPlayerDeactivated()
    watch.active = false
    GHM.Terrain.OnPlayerDeactivated()
end

------------------------------------------------------------------------
-- Init
------------------------------------------------------------------------
local function OnPlayerActivated()
    GHM.ClearMarkers()
    GHM.receiving = {}
    GHM.buffs = {}
    lastOwnPlacement = {}
    trail.t1, trail.t2 = nil, nil
    watch.active, watch.zone, watch.camFar, watch.hidden = true, nil, nil, 0
    GHM.lastRepair = "load"
    lastRepair, pendingRepair = GetGameTimeMilliseconds(), nil
    GHM.RebuildRenderSpaces()
    if not GHM.Mesh.probeDone then GHM.Mesh.Probe() end -- once per session (/ghm probe re-runs it)
    GHM.Terrain.OnPlayerActivated()
    GHM.ResetHeadingCalibration()
    if GHM.UpdateDebugPanelVisibility then GHM.UpdateDebugPanelVisibility() end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= GHM.name then return end
    EM:UnregisterForEvent(GHM.name, EVENT_ADD_ON_LOADED)

    -- a first install? (looked up before the saved variables are made from the defaults)
    local saved = GroundHealMarkers_SV and GroundHealMarkers_SV.Default
    saved = saved and saved[GetDisplayName()]
    local fresh = not (saved and saved["$AccountWide"])
    local defaults = GHM.BuildDefaults()
    sv = ZO_SavedVars:NewAccountWide("GroundHealMarkers_SV", 2, nil, defaults)
    EnsureSkillSettings()
    -- settings and skills that no longer exist
    for _, k in ipairs({ "lineStyle", "highlightInside", "orbSpeed", "coneAngle", "terrainFromOthers", "terrainTiles", "texFlipU" }) do sv[k] = nil end
    for key in pairs(sv.skills) do
        if not defaults.skills[key] then sv.skills[key] = nil end
    end
    -- 1.3: switch existing saves to the sharp style once (glow off, solid fill)
    if (sv.styleRev or 0) < 2 then
        sv.fillAlpha, sv.lineAlpha, sv.glowAlpha, sv.additiveGlow = 0.55, 1.0, 0, false
        sv.styleRev = 2
    end
    -- 1.5.2: hide markers behind walls, players and objects (a bit higher, so the
    -- ground itself doesn't cover them)
    if (sv.styleRev or 0) < 3 then
        sv.useDepthBuffer = true
        if (sv.heightOffset or 0) < 0.10 then sv.heightOffset = 0.10 end
        sv.styleRev = 3
    end
    -- 1.5.3: the depth test only sorts addon textures against each other (the game
    -- draws them after the world, so walls and characters never cover them) and it made
    -- overlapping markers fight: back off, and back to the old height if 1.5.2 raised it
    if (sv.styleRev or 0) < 4 then
        sv.useDepthBuffer = false
        if math.abs((sv.heightOffset or 0) - 0.10) < 0.001 then sv.heightOffset = 0.05 end
        sv.styleRev = 4
    end
    sv.styleRev = 5
    GHM.sv = sv
    if fresh then
        -- moving and pulsing markers start without a fill: their outline is enough
        for _, key in ipairs({ "energyOrb", "mysticOrb", "echoingVigor", "protectTheBrood" }) do
            local s = sv.skills[key]
            s.customLook, s.style = true, {}
            for _, k in ipairs(GHM.STYLE_KEYS) do s.style[k] = sv[k] end
            s.style.fillAlpha = 0
        end
    end
    if GHM.Share then GHM.Share.Init() end

    GHM.ApplyCustomAbilities(sv.customAbilities)
    CreateWindow()
    GHM.Terrain.Init(sv)
    GHM.ApplyLiteMode()

    EM:RegisterForEvent(GHM.name, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotAbilityUsed)
    EM:RegisterForEvent(GHM.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(GHM.name, EVENT_PLAYER_DEACTIVATED, OnPlayerDeactivated)
    EM:RegisterForEvent(GHM.name, EVENT_PLAYER_ALIVE, function() GHM.RepairDrawing("revived") end)

    -- your own combat events, filtered by the game to the three kinds used: a cast
    -- beginning, and your heals landing (when a windup skill like Combat Prayer fired)
    local own = { Own = ACTION_RESULT_BEGIN, OwnHeal = ACTION_RESULT_HEAL, OwnCrit = ACTION_RESULT_CRITICAL_HEAL }
    for suffix, result in pairs(own) do
        EM:RegisterForEvent(GHM.name .. suffix, EVENT_COMBAT_EVENT, OnOwnCombatEvent)
        EM:AddFilterForEvent(GHM.name .. suffix, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    GHM.RefreshListeners()

    -- learn the ground and watch for stale drawing, 10x a second
    EM:RegisterForUpdate(TERRAIN_UPDATE, 100, OnTick)
    -- write learned terrain into the saved variables before they are saved
    local function Flush() GHM.Terrain.SaveDirty(math.huge) end -- returns nothing, so the original still runs
    for _, fn in ipairs({ "ReloadUI", "Logout", "Quit" }) do
        if type(_G[fn]) == "function" then ZO_PreHook(fn, Flush) end
    end

    SLASH_COMMANDS["/ghm"] = SlashCommand

    if GHM.CreateDebugPanel then GHM.CreateDebugPanel() end
    if GHM.BuildSettingsMenu then GHM.BuildSettingsMenu() end
end

EM:RegisterForEvent(GHM.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
