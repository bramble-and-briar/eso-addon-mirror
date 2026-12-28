-- A red rainbow ring on the ground around a pull.
-- The game never tells add-ons where the pull really is, so the centre is worked out:
--   Rush of Agony: where the gap closer landed, when it hit you or a group member.
--   Otherwise: the middle of everyone (you and your group) the set has caught.
local PW = PullWarning
local UPDATE = PW.name .. "Marker"
local GAP_MEMORY_MS = 1500
local LIFT = 15             -- cm above the ground

local window, ring
local active                -- { set, zone, x, y, z, hits, count, untilMs, fixed }
local gap

local function Position(tag)
    if not tag then return nil end
    local zone, x, y, z = GetUnitRawWorldPosition(tag)
    if not zone or (x == 0 and z == 0) then return nil end
    return zone, x, y, z
end

local function Stop()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    window:SetHidden(true)
    active = nil
end

local function Draw()
    local now = GetFrameTimeMilliseconds()
    if not active or now >= active.untilMs or GetUnitRawWorldPosition("player") ~= active.zone then return Stop() end
    -- The drawing origin shifts as you travel, so convert every time.
    ring:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(math.floor(active.x), math.floor(active.y + LIFT), math.floor(active.z)))
    ring:SetTextureRotation(now / 1000 % (2 * math.pi), 0.5, 0.5)
    local pulse = 0.8 + 0.2 * math.sin(now / 90)
    ring:SetAlpha(math.min(1, (active.untilMs - now) / 300) * pulse * PW.sv.markerStrength / 100)
end

local function Start(set, zone, x, y, z, fixed)
    local info = PW.SET_INFO[set]
    active = { set = set, zone = zone, x = x, y = y, z = z, hits = {}, count = 1, fixed = fixed,
        untilMs = GetFrameTimeMilliseconds() + info.total }
    ring:Set3DLocalDimensions(info.radius * 2, info.radius * 2)
    Draw()
    if not active then return end
    window:SetHidden(false)
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, Draw)
end

function PW.RememberGapCloser(tag)
    local zone, x, y, z = Position(tag)
    if zone then gap = { zone = zone, x = x, y = y, z = z, at = GetFrameTimeMilliseconds() } end
end

function PW.MarkHit(set, tag)
    if not PW.sv.marker or not ring then return end
    local zone, x, y, z = Position(tag)
    if not zone then return end
    if active and active.set == set then
        if active.fixed or active.hits[tag] or active.zone ~= zone then return end
        active.hits[tag] = true
        active.count = active.count + 1
        local share = 1 / active.count
        active.x = active.x + (x - active.x) * share
        active.y = active.y + (y - active.y) * share
        active.z = active.z + (z - active.z) * share
        return
    end
    local now = GetFrameTimeMilliseconds()
    if set == "roa" and gap and now - gap.at < GAP_MEMORY_MS and gap.zone == zone then
        Start(set, gap.zone, gap.x, gap.y, gap.z, true)
    else
        Start(set, zone, x, y, z, false)
        if active then active.hits[tag] = true end
    end
end

function PW.TestMarker(set)
    if active then Stop() end
    gap = nil
    PW.MarkHit(set, "player")
end

local function Build()
    window = WINDOW_MANAGER:CreateTopLevelWindow("PullWarningWorld")
    window:SetHidden(true)
    window:Create3DRenderSpace()
    local texture = WINDOW_MANAGER:CreateControl("PullWarningRing", window, CT_TEXTURE)
    texture:SetTexture("PullWarning/danger.dds")
    texture:Create3DRenderSpace()
    texture:Set3DRenderSpaceUsesDepthBuffer(false)          -- stay visible on slopes
    texture:Set3DRenderSpaceOrientation(math.rad(90), 0, 0) -- lie flat
    ring = texture
end

function PW.InitMarker()
    local ok, err = pcall(Build)
    if not ok then PW.Print("Ground ring unavailable: " .. tostring(err)) end
end
