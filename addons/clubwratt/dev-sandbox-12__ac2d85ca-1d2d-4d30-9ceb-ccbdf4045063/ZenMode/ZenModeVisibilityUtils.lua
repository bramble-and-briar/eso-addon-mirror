-- ZenModeVisibilityUtils.lua: Pure rules for when the UI shows.
--
-- The UI is hidden in exactly one place: the plain HUD with nothing on it that
-- needs reading. Everywhere else it shows, so a state nobody thought of shows
-- the UI. ShowReason names why it shows; nil means hide.

local ZenModeVisibilityUtils = {}

---A wheel opens after its button is held 250 ms (TIME_TO_HOLD_KEY_MS in the
---game's zo_radialmenucontroller.lua); a tap, which uses the quickslot or
---casts the fishing line, is shorter. The UI comes back between the two, so a
---tap never flashes it and the wheel has the UI when it opens.
ZenModeVisibilityUtils.WHEEL_HOLD_MS = 150

local REASON = {
    off = "off",
    loading = "loading",
    menu = "menu",
    dead = "dead",
    dialog = "dialog",
    request = "request",
    wheel = "wheel",
    pvp = "pvp area",
    combat = "combat",
}
ZenModeVisibilityUtils.REASON = REASON

---@param beginHoldMs number|nil When the wheel's button went down; nil when it is up or the wheel has opened
---@param isOpen boolean The wheel is on screen
---@param nowMs number
---@return boolean
function ZenModeVisibilityUtils.IsWheelUp(beginHoldMs, isOpen, nowMs)
    if isOpen then
        return true
    end
    return beginHoldMs ~= nil and nowMs - beginHoldMs >= ZenModeVisibilityUtils.WHEEL_HOLD_MS
end

---@param world ZenModeWorld
---@param settings ZenModeSavedVars
---@return boolean
function ZenModeVisibilityUtils.IsCombatRecent(world, settings)
    if world.inCombat then
        return true
    end
    return world.msSinceCombat ~= nil and world.msSinceCombat < settings.combatLingerSeconds * 1000
end

---@param world ZenModeWorld
---@param settings ZenModeSavedVars
---@return string|nil reason Why the UI shows; nil hides it
function ZenModeVisibilityUtils.ShowReason(world, settings)
    if not settings.enabled then
        return REASON.off
    end
    if not world.activated then
        return REASON.loading
    end
    if not world.onHud then
        return REASON.menu
    end
    if world.dead then
        return REASON.dead
    end
    if world.dialog then
        return REASON.dialog
    end
    if world.request then
        return REASON.request
    end
    if world.wheel then
        return REASON.wheel
    end
    if world.layer then
        return world.layer
    end
    if settings.showInPvp and world.inPvpArea then
        return REASON.pvp
    end
    if settings.showInCombat and ZenModeVisibilityUtils.IsCombatRecent(world, settings) then
        return REASON.combat
    end
    return nil
end

ZenMode.VisibilityUtils = ZenModeVisibilityUtils
