-- SnipersFriendState.lua: Pure data initialization (defaults + runtime state)

local SnipersFriendState = {}

---@return SnipersFriendSavedVars
function SnipersFriendState.Defaults()
    return {
        reticle = {
            enabled = true,
            style = "dot_medium",
            size = 32,
            color = { r = 1, g = 1, b = 1, a = 1 },
            hostileColor = { r = 1, g = 0.25, b = 0.25, a = 1 },
            hostileTint = true,
            hitFlash = true,
            offsetY = 0,
        },
        camera = {
            applyOnLoad = true,
            synced = false,
            sensitivityX = 0.85,
            sensitivityY = 0.85,
            sensitivityFirstPersonX = 0.72,
            sensitivityFirstPersonY = 0.72,
            syncFirstPerson = false,
            distance = 2.5,
            distanceSheathed = 2.5,
            distanceSiege = 6.0,
            syncDistances = true,
            lockDistance = false,
            height = 0,
            horizontalOffset = 0,
            fov = 50,
            unlockNativeSliders = true,
            limits = {
                sensitivityMax = 3.00,
                distanceMax = 12.00,
                heightMin = -0.30, -- native bounds; raise in the addon menu if wanted
                heightMax = 0.50,
                offsetMax = 3.00,
                fovMin = 20,
                fovMax = 110,
            },
        },
        debug = false,
    }
end

---@return SnipersFriendState
function SnipersFriendState.Create()
    return {
        savedVars = SnipersFriendState.Defaults(),
        dotControl = nil,
        nativeReticle = nil,
        nativeReticleAlpha = nil,
        hitTimeline = nil,
        hitAnimation = nil,
        hooksInstalled = false,
        isHostile = false,
        lockTimerRegistered = false,
        settingsPanel = nil,
        nativeRanges = {},
        canQueryHostile = false,
        distanceInjected = false,
    }
end

SnipersFriend.State = SnipersFriendState
