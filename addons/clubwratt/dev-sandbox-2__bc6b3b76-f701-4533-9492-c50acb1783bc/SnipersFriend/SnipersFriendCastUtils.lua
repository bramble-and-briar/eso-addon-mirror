-- SnipersFriendCastUtils.lua: Pure helpers for the ground-cast experiment (verdict + aim pin)

local CastUtils = {}

-- Engine verdicts for an aimed ground spot (ACTION_RESULT_* from GetGroundTargetingError).
CastUtils.RESULT_OUT_OF_RANGE = ACTION_RESULT_TARGET_OUT_OF_RANGE or 2100
CastUtils.RESULT_TOO_CLOSE = ACTION_RESULT_TARGET_TOO_CLOSE or 2370
CastUtils.RESULT_NOT_IN_VIEW = ACTION_RESULT_TARGET_NOT_IN_VIEW or 2070
CastUtils.RESULT_CANT_SEE = ACTION_RESULT_CANT_SEE_TARGET or 2330
CastUtils.RESULT_BAD_TARGET = ACTION_RESULT_BAD_TARGET or 2040

---@alias SnipersFriendCastVerdict "ok"|"range"|"los"|"other"

---@param err integer|nil nil = the engine accepts the aimed spot
---@return SnipersFriendCastVerdict
function CastUtils.Classify(err)
    if err == nil then return "ok" end
    if err == CastUtils.RESULT_OUT_OF_RANGE or err == CastUtils.RESULT_TOO_CLOSE then return "range" end
    if err == CastUtils.RESULT_NOT_IN_VIEW or err == CastUtils.RESULT_CANT_SEE then return "los" end
    return "other"
end

---A ground-placed ability: tooltip target "Ground", or "Area" with a range (a placed AoE; a
---self-centred AoE has range 0).
---@param targetDescription string|nil
---@param groundLabel string localized "Ground"
---@param areaLabel string|nil localized "Area"
---@param maxRangeM number|nil
---@return boolean
function CastUtils.IsGroundAbility(targetDescription, groundLabel, areaLabel, maxRangeM)
    if targetDescription == nil then return false end
    if targetDescription == groundLabel then return true end
    return areaLabel ~= nil and targetDescription == areaLabel and maxRangeM ~= nil and maxRangeM > 0
end

---The text shown under the dot for a verdict.
---@param verdict SnipersFriendCastVerdict
---@param engineText string|nil the engine's own wording, used for verdicts we do not name
---@return string
function CastUtils.VerdictText(verdict, engineText)
    if verdict == "ok" then return "CLEAR" end
    if verdict == "range" then return "OUT OF RANGE" end
    if verdict == "los" then return "NO LINE OF SIGHT" end
    if engineText and engineText ~= "" then return engineText end
    return "CANNOT CAST THERE"
end

---Length along the camera ray at which the HORIZONTAL distance from the player is distM
---(the far crossing of a vertical cylinder around the player).
---@param camX number camera origin, metres
---@param camY number
---@param camZ number
---@param fwdX number camera forward, unit vector
---@param fwdY number
---@param fwdZ number
---@param playerX number
---@param playerZ number
---@param distM number
---@param maxRayM number cap, also the answer for a near-vertical ray
---@return number rayLenM, boolean capped
function CastUtils.RayLengthAtHorizontal(camX, camY, camZ, fwdX, fwdY, fwdZ, playerX, playerZ, distM, maxRayM)
    local dx, dz = camX - playerX, camZ - playerZ
    local a = fwdX * fwdX + fwdZ * fwdZ
    if a < 1e-6 then return maxRayM, true end
    local b = 2 * (dx * fwdX + dz * fwdZ)
    local c = dx * dx + dz * dz - distM * distM
    local disc = b * b - 4 * a * c
    if disc < 0 then return maxRayM, true end
    local t = (-b + math.sqrt(disc)) / (2 * a)
    if t < 0 then return 0, false end
    if t > maxRayM then return maxRayM, true end
    return t, false
end

---Ray lengths of the pin's markers, far to near: the first is the end of range, the rest step
---back toward the player until startLen.
---@param startLen number nearest marker allowed
---@param endLen number the end of range
---@param stepM number
---@param maxCount integer
---@return number[]
function CastUtils.PinRayLengths(startLen, endLen, stepM, maxCount)
    local out = {}
    local t = endLen
    while t > startLen and #out < maxCount do
        out[#out + 1] = t
        t = t - stepM
    end
    return out
end

---World size that reads as one size on screen: sizeAt10M at 10 m, proportional to distance.
---@param sizeAt10M number
---@param distM number
---@return number
function CastUtils.ScreenConstantSize(sizeAt10M, distM)
    return sizeAt10M * math.max(distM, 0.5) / 10
end

---@param x number
---@param y number
---@param z number
---@return string
function CastUtils.Vec(x, y, z)
    return string.format("%.2f,%.2f,%.2f", x or 0, y or 0, z or 0)
end

SnipersFriend.CastUtils = CastUtils
