if not BattleScrollsEnvironment.enabled or not BattleScrollsEnvironment.crutchMarkTrial then return end

-- Trial of a fix for the automatic markers of Crutch Alerts in the Infinite Archive, for all accounts of the
-- playground. In a group each client places marks of its own, so both players need it.
--
-- Crutch looks at "reticleover", the hostile unit nearest the crosshair, and then asks for a mark. The game puts
-- the mark on the nearest unit of any kind, so a pet or a groupmate standing closer to the crosshair gets it.
-- Here the mark waits until both are the same unit. /bsmarks prints what happened.
-- Remove this file once Crutch checks it itself.

local UPDATE_NAME = 'BattleScrollsCrutchMarks'
local RETRY_MS = 50
local LOG_LIMIT = 100 -- Lines kept in SavedVariables, the oldest go first
local LINES_PER_PAGE = 5

---@class WaitingMark
---@field marker number
---@field enemy string
---@field nearest string Unit that would have got the mark
---@field startMs number

---@type WaitingMark|nil
local waiting
local assign

---@return string|nil enemy Name of the enemy, when Crutch would mark it
local function unmarkedEnemy()
    if DoesUnitExist('reticleover') and not IsUnitDead('reticleover')
        and GetUnitReaction('reticleover') == UNIT_REACTION_HOSTILE
        and GetUnitTargetMarkerType('reticleover') == TARGET_MARKER_TYPE_NONE then
        return GetUnitName('reticleover')
    end
    return nil
end

---@param result string
---@param enemy string
---@param nearest string
---@param waitedMs number
local function log(result, enemy, nearest, waitedMs)
    local saved = BattleScrolls.storage.savedVariables
    if not saved then return end
    saved.crutchMarks = saved.crutchMarks or {}
    local lines = saved.crutchMarks
    if #lines >= LOG_LIMIT then table.remove(lines, 1) end
    lines[#lines + 1] = string.format('%s %s: %s, nearest was %s, waited %.1f s', os.date('%d %b %H:%M:%S'), result,
        enemy, nearest == GetUnitName('player') and 'yourself' or nearest ~= '' and nearest or 'nobody', waitedMs / 1000)
end

---@param result string
local function stopWaiting(result)
    if not waiting then return end
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    log(result, waiting.enemy, waiting.nearest, GetGameTimeMilliseconds() - waiting.startMs)
    waiting = nil
end

local function retry()
    if not waiting then return end
    if unmarkedEnemy() ~= waiting.enemy then
        stopWaiting('gave up')
    elseif GetUnitNameHighlightedByReticle() == waiting.enemy then
        assign(waiting.marker)
        stopWaiting('marked late')
    end
end

---@param marker number
---@return boolean handled True keeps the game from placing the mark now
local function onAssign(marker)
    local enemy = CrutchAlerts and IsInstanceEndlessDungeon() and unmarkedEnemy()
    if not enemy then return false end
    stopWaiting('gave up')
    local nearest = GetUnitNameHighlightedByReticle()
    if nearest == enemy then
        log('marked', enemy, nearest, 0)
        return false
    end
    waiting = { marker = marker, enemy = enemy, nearest = nearest, startMs = GetGameTimeMilliseconds() }
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, RETRY_MS, retry)
    return true
end

assign = ZO_PreHook('AssignTargetMarkerToReticleTarget', onAssign)

---/bsmarks: the newest marks; /bsmarks 2 and up: older ones
---@param argument string
SLASH_COMMANDS['/bsmarks'] = function(argument)
    local lines = BattleScrolls.storage.savedVariables and BattleScrolls.storage.savedVariables.crutchMarks or {}
    if #lines == 0 then d('No marks yet') end
    local newest = #lines - (zo_max(tonumber(argument) or 1, 1) - 1) * LINES_PER_PAGE
    for i = newest, zo_max(newest - LINES_PER_PAGE + 1, 1), -1 do d(lines[i]) end
end
