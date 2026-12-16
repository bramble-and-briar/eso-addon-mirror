ArdysTether = ArdysTether or {}
local AT = ArdysTether

local LOOP_NAME = "ArdysTetherFrame"

local running = false
local view = {}
local tetherSpecs = {}
local guardSpec = {}

local function ReadPosition(unitTag)
    local zone, x, y, z = GetUnitRawWorldPosition(unitTag)
    if x == 0 and y == 0 and z == 0 then return nil end
    return zone, x, y, z
end

local function DrawTo(beam, spec, pZone, px, py, pz, unitTag)
    if not unitTag or not pZone then
        beam:Clear()
        return
    end
    local zone, x, y, z = ReadPosition(unitTag)
    if not zone or zone ~= pZone or zo_distance3D(px, py, pz, x, y, z) > AT.sv.maxLength * 100 then
        beam:Clear()
        return
    end
    beam:Draw(px, py, pz, x, y, z, spec, view)
end

local function OnFrame()
    local sv = AT.sv
    AT.EnsureLayer()

    view.depth = sv.depthBuffer
    view.nowMs = GetFrameTimeMilliseconds()

    local pZone, px, py, pz = ReadPosition("player")

    -- Whoever you're linked to by Guard gets the Guard beam instead of their tether
    local guard = sv.guard
    local guardTag = guard.enabled and AT.guardPartner or nil
    if guardTag and not DoesUnitExist(guardTag) then guardTag = nil end

    for slot = 1, AT.MAX_TETHERS do
        local saved = sv.tethers[slot]
        local spec = tetherSpecs[slot]
        spec.colour, spec.rainbow, spec.fade = saved.colour, saved.rainbow, false
        spec.width, spec.lift = sv.beamWidth / 100, sv.height * 100
        local tag = AT.ResolveTarget(saved.target)
        if tag and guardTag and AreUnitsEqual(tag, guardTag) then
            tag = nil
        end
        DrawTo(AT.tetherBeams[slot], spec, pZone, px, py, pz, tag)
    end

    guardSpec.colour, guardSpec.rainbow, guardSpec.fade = guard.colour, false, guard.fade
    guardSpec.width, guardSpec.lift = sv.beamWidth / 100, sv.height * 100
    DrawTo(AT.guardBeam, guardSpec, pZone, px, py, pz, guardTag)

    -- Remember how far apart you are, so a broken Guard can say whether it was range
    if guardTag and pZone then
        local zone, x, y, z = ReadPosition(guardTag)
        if zone == pZone then
            AT.guardDistanceCm = zo_distance3D(px, py, pz, x, y, z)
        end
    end
    AT.CheckGuardStillUp(view.nowMs)
end

local LUCENT_CITADEL_ZONE_ID = 1478

-- True while we should keep every beam off (inside Lucent Citadel, if that setting is on)
function AT.IsStoodDown()
    return AT.sv.hideInLucent and GetZoneId(GetUnitZoneIndex("player")) == LUCENT_CITADEL_ZONE_ID
end

local function AnythingToDraw()
    if AT.IsStoodDown() then return false end
    if AT.sv.guard.enabled and AT.guardPartner then return true end
    for slot = 1, AT.MAX_TETHERS do
        if AT.sv.tethers[slot].target ~= "" then return true end
    end
    return false
end

local function ClearEverything()
    for slot = 1, AT.MAX_TETHERS do
        AT.tetherBeams[slot]:Clear()
    end
    AT.guardBeam:Clear()
end

-- Starts or stops the per-frame drawing depending on whether there's anything to show
function AT.RefreshLoop()
    if not AT.sv or not AT.guardBeam then return end
    local want = AnythingToDraw()
    if want and not running then
        EVENT_MANAGER:RegisterForUpdate(LOOP_NAME, 0, OnFrame)
        running = true
    elseif not want and running then
        EVENT_MANAGER:UnregisterForUpdate(LOOP_NAME)
        running = false
        ClearEverything()
    end
end

function AT.IsDrawing()
    return running
end

for slot = 1, AT.MAX_TETHERS do
    tetherSpecs[slot] = {}
end
