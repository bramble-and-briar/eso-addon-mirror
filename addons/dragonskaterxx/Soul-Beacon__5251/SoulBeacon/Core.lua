--[[
  Soul Beacon: finds the soul of Sul-Xan's Torment.

  The game never tells addons where the soul is, nor where an enemy is. What it does tell is enough to work it out
  (checked against 899 souls in an Encounter.log, which does contain positions):
    - the soul lies where the enemy died, and appears 0-60 ms after the death
    - enemies hardly move before they die: the place where the crosshair was last on one is within 3 m of its corpse
      9 times out of 10
  So: Tracker.lua remembers where each enemy was when the crosshair was on it, Soul.lua finds out which enemy left the
  soul, Map.lua works out where it can be, Display.lua shows the place.

  Positions are in metres, world axes, y up (the game's own are the same in centimetres).
]]
SoulBeacon = {}
local SB = SoulBeacon

SB.name = "SoulBeacon"
SB.version = "1.6.0"

SB.SOUL_ID = 157738              -- the soul is waiting (on you, source you)
SB.BUFF_ID = 154737              -- picked up: Sul-Xan Soulbound
SB.SETS = { [586] = true, [590] = true } -- Sul-Xan's Torment, Perfected Sul-Xan's Torment
SB.SOUL_TIME = 6.2               -- seconds a soul stays

SB.DEFAULTS = {
    enabled = true,
    style = "minimal",               -- a thin line and a thin circle; or "hologram"
    ring = true, beam = true,        -- the circle on the ground; the line or pillar in it
    arrow = true,                    -- at the crosshair, when the place is off screen
    pointer = false,                 -- the big arrow floating over the place
    beacon = 0.5, circle = 1.2, scale = 1, -- sizes: line or pillar, circle, arrows
    bright = 1,
    sure = { 0.20, 0.95, 1.00 },     -- color: the place is known
    guess = { 1.00, 0.62, 0.12 },    -- color: search around here
    pickupSound = false,
    stats = { souls = 0, picked = 0, missed = 0 },
    recent = {},                     -- the latest souls: off (how unsure) and dist (you to the marker at the pickup)
}

local max, min, abs = math.max, math.min, math.abs

function SB.Now() return GetFrameTimeSeconds() end
function SB.Print(fmt, ...) d("|c33F2FF[Soul Beacon]|r " .. string.format(fmt, ...)) end
function SB.Clamp(v, lo, hi) return max(lo, min(hi, v)) end

-- names in events can carry grammar marks ("Frost Hound^n")
function SB.CleanName(name) return (string.gsub(name or "", "%^.*$", "")) end

--------------------------------------------------------------------------------
-- where you and the camera are
--------------------------------------------------------------------------------
local lastGround
-- x, floor height, z: while you jump, the floor you jumped from
function SB.PlayerPos()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    x, y, z = x / 100, y / 100, z / 100
    if not (IsUnitInAir("player") or IsUnitFalling("player")) or not lastGround or abs(lastGround - y) > 6 then
        lastGround = y
    end
    return x, min(lastGround, y), z
end

-- height of the ground at x, z. Ground Heal Markers learns the terrain; without it: as high as you stand
function SB.GroundAt(x, z, fallback)
    local T = GroundHealMarkers and GroundHealMarkers.Terrain
    if T and T.Height then
        local ok, y = pcall(T.Height, x * 100, z * 100, fallback * 100)
        if ok and type(y) == "number" and abs(y / 100 - fallback) < 8 then return y / 100 end
    end
    return fallback
end

SB.CAMERA = "SoulBeaconCamera"   -- the control that follows the camera (made in Display.lua)
local cam = {}
-- the same table every time
function SB.ReadCamera()
    local c = SB.cameraControl
    Set3DRenderSpaceToCurrentCamera(SB.CAMERA)
    local x, y, z = GuiRender3DPositionToWorldPosition(c:Get3DRenderSpaceOrigin())
    cam.x, cam.y, cam.z = x / 100, y / 100, z / 100
    cam.fx, cam.fy, cam.fz = c:Get3DRenderSpaceForward()
    cam.rx, cam.ry, cam.rz = c:Get3DRenderSpaceRight()
    cam.ux, cam.uy, cam.uz = c:Get3DRenderSpaceUp()
    return cam
end
