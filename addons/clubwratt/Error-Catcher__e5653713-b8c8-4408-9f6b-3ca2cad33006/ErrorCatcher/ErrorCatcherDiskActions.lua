-- ErrorCatcherDiskActions.lua: when the saved variables reach the disk
--
-- A crash leaves the record as the game last wrote it, and what makes a console write in play is its own
-- matter: of five crash records whose last moment could be checked (2026-11-30 to 12-03), four ended the
-- very second the world map or the notifications opened. Either the game writes as a menu opens and the
-- crash came minutes later, or the UI stopped there. The room the saved variables take on disk is read
-- every five seconds, one call: a figure that moved is a write that came in between, counted by what came
-- just before it and, in play, a line. A figure that stands still across two loading screens, where the
-- game does write, is not read live: that is said once and the reading ends.
local DiskActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local DiskUtils = ErrorCatcher.DiskUtils
local SessionActions = ErrorCatcher.SessionActions

local UPDATE_NAME = ErrorCatcher.name .. "_Disk"
local EVENT_NAMESPACE = ErrorCatcher.name .. "_Disk"
local SAMPLE_MS = 5000
-- Lines for writes in play per UI load; the record goes on counting past them.
local MAX_LINES = 15
-- A write this long after an arrival still counts to the loading screen, seconds.
local LOADING_AFTER_SECONDS = 10
-- Loading screens the figure may stand still across before it is taken for one that is not read live.
local QUIET_SCREENS = 2

---@return ErrorCatcherDiskTally|nil
local function Tally()
    local record = ErrorCatcher.state.session.record
    return record and record.disk or nil
end

---A reading that differs from the one before: a write came in between.
---@param disk ErrorCatcherDiskState
---@param from number MB
---@param to number MB
---@param clock number The game's clock, seconds
local function Seen(disk, from, to, clock)
    local session = ErrorCatcher.state.session
    local sinceScene = session.sceneClock and clock - session.sceneClock or nil
    local sinceAsk = session.saveAskedAt and clock - session.saveAskedAt or nil
    local kind = DiskUtils.Kind(disk.loading, sinceScene)
    disk.live = true
    disk.seen = disk.seen + 1
    local tally = Tally()
    if tally then
        DiskUtils.Count(tally, kind, sinceAsk, SessionActions.Age())
    end
    -- A loading screen is where the game is known to write: counted, and no line.
    if kind == "loading" or disk.lines >= MAX_LINES then
        return
    end
    disk.lines = disk.lines + 1
    Log.Detail.Line("saved variables were written to disk within the %d s before this line (the figure for all add-ons moved %.3f -> %.3f MB), #%d seen this UI load: %s | %d s after UI load, zone=%s scene=%s%s",
        SAMPLE_MS / 1000, from, to, disk.seen, DiskUtils.Before(sinceScene, session.sceneName, sinceAsk), SessionActions.Age(),
        GameUtils.ZoneName(), GameUtils.SceneName(),
        disk.lines == MAX_LINES and " (the last such line of this UI load; the record goes on counting)" or "")
end

local function Tick()
    local disk = ErrorCatcher.state.disk
    local manager = GameUtils.AddOnManager()
    local used = manager and GameUtils.ManagerRead(manager, "GetTotalUserAddOnSavedVariablesDiskUsageMB") or nil
    if type(used) ~= "number" then
        -- A client that gives no such figure has nothing to follow, and nothing to say of it.
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        return
    end
    local clock = GameUtils.GameClock()
    if disk.last ~= nil and used ~= disk.last then
        Seen(disk, disk.last, used, clock)
    end
    disk.last = used
    if disk.loading and disk.arrivedClock and clock - disk.arrivedClock >= LOADING_AFTER_SECONDS then
        disk.loading = false
        if disk.left and not disk.live then
            disk.quiet = disk.quiet + 1
            if disk.quiet >= QUIET_SCREENS then
                local tally = Tally()
                if tally then
                    tally.still = true
                end
                EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
                Log.Line("saved variables on disk: the figure stood still across two loading screens (%.3f MB), where the game writes them: it is not read live here, so a write cannot be seen this way; it is read no more", used)
            end
        end
        disk.left = false
    end
end

local function OnDeactivated()
    local disk = ErrorCatcher.state.disk
    disk.loading, disk.left, disk.arrivedClock = true, true, nil
end

local function OnActivated()
    ErrorCatcher.state.disk.arrivedClock = GameUtils.GameClock()
end

---The writes seen so far as a line, written nowhere; nil when none are followed.
---@return string|nil
function DiskActions.Describe()
    local tally = Tally()
    return tally and DiskUtils.Words(tally, "so far") or nil
end

---At this add-on's own load event, once the record of this UI load is there: begin anew.
function DiskActions.Start()
    local state = ErrorCatcher.state
    state.disk = ErrorCatcher.State.CreateDisk()
    local record = state.session.record
    if record then
        record.disk = DiskUtils.NewTally()
    end
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, SAMPLE_MS, GameUtils.Guard("Disk.Tick", Tick))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, GameUtils.Guard("Disk.OnActivated", OnActivated))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, GameUtils.Guard("Disk.OnDeactivated", OnDeactivated))
end

ErrorCatcher.DiskActions = DiskActions
