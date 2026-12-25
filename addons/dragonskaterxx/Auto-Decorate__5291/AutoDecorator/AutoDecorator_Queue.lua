-- Auto Decorator: the work queue. The game answers housing requests with events, so jobs
-- run one at a time: ask, wait for the answer, short pause, next.
--
-- A job goes through phases:
--   place    put a new piece down
--   measure  only for models not seen before: read the real size from the placed piece
--   move     put a piece where it belongs
--   remove   put a piece away
--   survey   look through your furniture, then queue the measuring and the plan
--   plan     plan the room, then queue a place job for each piece

local AD = AutoDecorator
local Queue = {}
AD.Queue = Queue

local NAME = "AutoDecoratorQueue"
local TICK_MS = 10
local PLAN_MS = 10                -- planning time per frame
local GAP_MS = 120                -- pause between requests
local ANSWER_MS = 5000            -- longest wait for the game's answer
local MEASURE_MS = 3000           -- longest wait for a new piece's size
local LATE_CM = 2                 -- how far from its spot a late piece may be
local LATE_MS = 60000             -- how long a late piece is still recognized
local READ_MS = 50                -- pause between two readings of the size
local RETRY_MS = 500
local MAX_RETRIES = 6
local MAX_FAILS_IN_A_ROW = 3
local BAGS_DELAY_MS = 600         -- before reading the bags: put away pieces take a moment to get there

local SUCCESS = HOUSING_REQUEST_RESULT_SUCCESS
local NOTHING_TO_DO = "nothing"
local NO_PIECE_LEFT = "none"
local NO_ANSWER = "The game didn't answer."

local TRY_AGAIN = {
    [HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS] = true,
    [HOUSING_REQUEST_RESULT_ALREADY_BEING_MOVED] = true,
}
-- Only this spot is bad, so these don't count as "it keeps failing".
local BAD_SPOT = {
    [HOUSING_REQUEST_RESULT_IN_SAFE_ZONE] = true,
    [HOUSING_REQUEST_RESULT_INVALID_FURNITURE_POSITION] = true,
}

local jobs = {}
local current
local busy = false
local editorReady, editorDeadline
local failsInARow = 0
local lateJobs = {}              -- place jobs we stopped waiting for: the piece may still come
local report = {}                -- counts for the closing message
local measured = { 0, 0, 0, 0, 0, 0 }
local measuredBefore = { 0, 0, 0, 0, 0, 0 }

function Queue.IsBusy()
    return busy
end

------------------------------------------------------------------------
-- Requests, one per phase. Each returns a HousingRequestResult or one of the two texts above.
------------------------------------------------------------------------

local START = {}

function START.survey()
    AD.QueueProbes()
    Queue.Add("plan")
    return NOTHING_TO_DO
end

function START.plan()
    AD.StartPlan()
    report.isPlanned = true
    return SUCCESS
end

function START.place(job)
    local piece = job.piece
    local x, y, z, pitch, yaw, roll
    if piece.isProbe then
        -- Unturned, so that its box in the world is its own size.
        local spot = piece.spots[1]
        x, y, z, pitch, yaw, roll = spot.x, spot.y, spot.z, 0, 0, 0
    else
        x, y, z, pitch, yaw, roll = AD.GetTarget(piece)
    end
    if not x then return NO_PIECE_LEFT end
    job.roomId = AD.GetRoom().id
    job.x, job.y, job.z, job.pitch, job.yaw, job.roll = x, y, z, pitch, yaw, roll

    if piece.collectibleId then
        return HousingEditorRequestCollectiblePlacement(piece.collectibleId, x, y, z, pitch, yaw, roll)
    end
    local bagId, slotIndex = AD.FindItem(piece.dataId)
    if not bagId then return NO_PIECE_LEFT end
    return HousingEditorRequestItemPlacement(bagId, slotIndex, x, y, z, pitch, yaw, roll)
end

function START.measure(job)
    job.deadline = GetGameTimeMilliseconds() + MEASURE_MS
    job.readAt = 0
    ZO_ClearNumericallyIndexedTable(measuredBefore)
    return SUCCESS
end

function START.move(job)
    local piece = job.piece
    local furnitureId = StringToId64(piece.id)
    local x, y, z, pitch, yaw, roll = AD.GetTarget(piece)
    if not x or AD.IsAt(furnitureId, x, y, z, pitch, yaw, roll) then return NOTHING_TO_DO end
    job.x, job.y, job.z, job.pitch, job.yaw, job.roll = x, y, z, pitch, yaw, roll
    return HousingEditorRequestChangePositionAndOrientation(furnitureId, x, y, z, pitch, yaw, roll)
end

function START.remove(job)
    local furnitureId = StringToId64(job.piece.id)
    if not AD.IsPlaced(furnitureId) then
        AD.ForgetPiece(job.piece.id)
        return NOTHING_TO_DO
    end
    return HousingEditorRequestRemoveFurniture(furnitureId)
end

------------------------------------------------------------------------
-- Moving through the phases
------------------------------------------------------------------------

local function Count(key)
    report[key] = (report[key] or 0) + 1
end

local function GoTo(job, phase)
    job.phase = phase
    job.started = false
    job.startAt = GetGameTimeMilliseconds() + GAP_MS
end

local function Complete()
    current = nil
end

-- After several failures in a row the rest would most likely fail too. When it was only the
-- measuring that failed, the room is still planned with the furniture that's known.
local function DropJobs(isProbe)
    for index = #jobs, 1, -1 do
        local piece = jobs[index].piece
        if not isProbe or piece and piece.isProbe then table.remove(jobs, index) end
    end
end

local function RememberLate(job)
    job.lateUntil = GetGameTimeMilliseconds() + LATE_MS
    lateJobs[#lateJobs + 1] = job
end

local function Fail(job, reason, isBadSpot)
    local isProbe = job.piece ~= nil and job.piece.isProbe == true
    report.reason = report.reason or reason
    if job.phase == "place" then RememberLate(job) end
    if not isProbe then
        Count("failed")
    elseif job.phase == "remove" then
        -- Measured pieces must not pile up: stop measuring, and try to put this one away later.
        DropJobs(true)
        if job.isRetry then
            Count("failed")
        else
            jobs[#jobs + 1] = { phase = "remove", piece = job.piece, isRetry = true }
        end
    end
    if not isBadSpot then
        failsInARow = failsInARow + 1
        if failsInARow >= MAX_FAILS_IN_A_ROW then
            DropJobs(isProbe)
            failsInARow = 0
        end
    end
    Complete()
end

local function MarkInPlace(job)
    local piece = job.piece
    piece.atX, piece.atY, piece.atZ, piece.atYaw = job.x, job.y, job.z, job.yaw
    -- Only leaning books and pillows are tilted.
    piece.atPitch = job.pitch ~= 0 and job.pitch or nil
    piece.atRoll = job.roll ~= 0 and job.roll or nil
end

-- The current phase worked.
local function Advance(job)
    failsInARow = 0
    local isProbe = job.piece ~= nil and job.piece.isProbe
    if job.phase == "place" and isProbe then
        GoTo(job, "measure")
    elseif job.phase == "measure" then
        GoTo(job, "remove")
    else
        if job.phase == "place" then
            Count("placed")
        elseif job.phase == "move" then
            Count("moved")
        elseif job.phase == "remove" and not isProbe then
            Count("removed")
        end
        Complete()
    end
end

local function OnRefused(job, result)
    if TRY_AGAIN[result] and (job.retries or 0) < MAX_RETRIES then
        job.retries = (job.retries or 0) + 1
        job.started = false
        job.startAt = GetGameTimeMilliseconds() + RETRY_MS
        return
    end
    if result == HOUSING_REQUEST_RESULT_NO_CHANGES and job.phase == "move" then
        MarkInPlace(job)
        Advance(job)
        return
    end
    if BAD_SPOT[result] and job.phase == "place" and job.piece.isProbe then
        -- All probes share the list of spots, so none of them tries this one again.
        table.remove(job.piece.spots, 1)
        if #job.piece.spots > 0 then
            GoTo(job, "place")
        else
            DropJobs(true)
            Complete()
        end
        return
    end
    Fail(job, GetString("SI_HOUSINGREQUESTRESULT", result), BAD_SPOT[result])
end

local function Begin(job)
    local phase = job.phase
    job.started = true
    job.deadline = GetGameTimeMilliseconds() + ANSWER_MS
    if job.progress then AD.SetProgress(job.progress) end
    local result = START[phase](job)
    -- The answer may already have come in during the request.
    if current ~= job or job.phase ~= phase or not job.started then return end
    if result == NOTHING_TO_DO then
        if phase == "move" then Complete() else Advance(job) end
    elseif result == NO_PIECE_LEFT then
        Complete()
    elseif result ~= SUCCESS then
        OnRefused(job, result)
    end
end

local function OnTimeout(job)
    if job.phase == "measure" then
        AD.GiveUpMeasuring(job.piece.dataId)
        Advance(job)
    elseif job.phase == "move" and AD.IsAt(StringToId64(job.piece.id), job.x, job.y, job.z, job.pitch, job.yaw, job.roll) then
        MarkInPlace(job)
        Advance(job)
    elseif job.phase == "remove" and not AD.IsPlaced(StringToId64(job.piece.id)) then
        AD.ForgetPiece(job.piece.id)
        Advance(job)
    else
        Fail(job, NO_ANSWER)
    end
end

-- The size counts once two readings in a row agree. The piece stands unturned, so its
-- box in the world minus its position is its own size.
local function PollSize(job)
    local furnitureId = StringToId64(job.piece.id)
    local x, y, z = HousingEditorGetFurnitureWorldPosition(furnitureId)
    local m = measured
    m[1], m[2], m[3], m[4], m[5], m[6] = HousingEditorGetFurnitureWorldBounds(furnitureId)
    local isSame = true
    for i = 1, 6, 3 do
        m[i], m[i + 1], m[i + 2] = m[i] - x, m[i + 1] - y, m[i + 2] - z
    end
    for i = 1, 6 do
        if m[i] ~= measuredBefore[i] then isSame = false end
        measuredBefore[i] = m[i]
    end
    if isSame and m[4] > m[1] and m[5] > m[2] and m[6] > m[3] then
        AD.SaveSize(job.piece.dataId, m)
        Advance(job)
    end
end

------------------------------------------------------------------------
-- Running
------------------------------------------------------------------------

local function Finish(message)
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    ZO_ClearNumericallyIndexedTable(jobs)
    if current and current.phase == "place" and current.started then RememberLate(current) end
    current = nil
    busy = false
    AD.OnQueueFinished(report, message)
end

local function Tick()
    local now = GetGameTimeMilliseconds()
    if not AD.IsInOwnHouse() then
        Finish("Stopped, because you left the house.")
        return
    end
    if GetHousingEditorMode() ~= HOUSING_EDITOR_MODE_SELECTION then
        if editorReady then
            Finish("Stopped, because the housing editor was closed.")
        elseif now > editorDeadline then
            Finish("The housing editor didn't open.")
        end
        return
    end
    editorReady = true

    local job = current
    if not job then
        job = table.remove(jobs, 1)
        if not job then
            Finish()
            return
        end
        current = job
        job.startAt = now + ((job.phase == "survey" or job.phase == "plan") and BAGS_DELAY_MS or GAP_MS)
    end
    if not job.started then
        if now >= job.startAt then Begin(job) end
    elseif job.phase == "plan" then
        if AD.ContinuePlan(PLAN_MS) then Complete() end
    elseif now > job.deadline then
        OnTimeout(job)
    elseif job.phase == "measure" and now >= job.readAt then
        job.readAt = now + READ_MS
        PollSize(job)
    end
end

-- progress: a text to show when this job starts
function Queue.Add(phase, piece, progress)
    jobs[#jobs + 1] = { phase = phase, piece = piece, progress = progress }
end

-- Call after adding jobs. Returns false when there's a reason not to start.
function Queue.Start()
    if busy then return true end
    local mode = GetHousingEditorMode()
    if mode ~= HOUSING_EDITOR_MODE_SELECTION then
        local result = HousingEditorRequestModeChange(HOUSING_EDITOR_MODE_SELECTION)
        if result ~= SUCCESS and result ~= HOUSING_REQUEST_RESULT_ALREADY_SET_TO_MODE then
            ZO_ClearNumericallyIndexedTable(jobs)
            AD.SetStatus(GetString("SI_HOUSINGREQUESTRESULT", result), true)
            return false
        end
        AD.openedEditor = true
    end
    busy = true
    current = nil
    failsInARow = 0
    ZO_ClearTable(report)
    editorReady = false
    editorDeadline = GetGameTimeMilliseconds() + 3000
    EVENT_MANAGER:RegisterForUpdate(NAME, TICK_MS, Tick)
    return true
end

-- Finishes the piece in hand, then stops.
function Queue.Stop()
    if not busy then return end
    ZO_ClearNumericallyIndexedTable(jobs)
    if current and (current.phase == "plan" or current.phase == "survey") then current = nil end
    report.isStopped = true
end

-- Stops at once, for loading screens. Returns whether there was something to stop.
function Queue.Abort()
    local wasBusy = busy
    if busy then Finish("Stopped, because you left the house.") end
    ZO_ClearNumericallyIndexedTable(lateJobs)
    return wasBusy
end

------------------------------------------------------------------------
-- The game's answers
------------------------------------------------------------------------

local function IsWaiting(phase)
    return current and current.started and current.phase == phase
end

-- Finds the job of a piece that came after we stopped waiting. It has to stand exactly where
-- that job wanted it, so furniture you place yourself isn't taken for ours.
local function TakeLateJob(furnitureId, dataId)
    local now = GetGameTimeMilliseconds()
    local x, y, z = HousingEditorGetFurnitureWorldPosition(furnitureId)
    for index = #lateJobs, 1, -1 do
        local job = lateJobs[index]
        if now > job.lateUntil then
            table.remove(lateJobs, index)
        elseif job.piece.dataId == dataId and zo_abs(job.x - x) <= LATE_CM
            and zo_abs(job.y - y) <= LATE_CM and zo_abs(job.z - z) <= LATE_CM then
            return table.remove(lateJobs, index)
        end
    end
end

function Queue.OnPlaced(_, furnitureId)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(furnitureId)
    local job = TakeLateJob(furnitureId, dataId)
    if not job and IsWaiting("place") and current.piece.dataId == dataId then job = current end
    if not job then return end
    job.piece.id = Id64ToString(furnitureId)
    MarkInPlace(job)
    AD.RememberPiece(job.piece, job.roomId)
    if job == current then
        Advance(job)
    elseif busy and job.piece.isProbe then
        Queue.Add("remove", job.piece)
    end
end

function Queue.OnMoved(_, furnitureId)
    if not IsWaiting("move") or current.piece.id ~= Id64ToString(furnitureId) then return end
    MarkInPlace(current)
    Advance(current)
end

function Queue.OnRemoved(_, furnitureId)
    local id = Id64ToString(furnitureId)
    local isOurs = IsWaiting("remove") and current.piece.id == id
    AD.ForgetPiece(id)
    if isOurs then Advance(current) end
end

function Queue.OnResult(_, result)
    if result == SUCCESS or not current or not current.started or current.phase == "measure" or current.phase == "plan" then
        return
    end
    OnRefused(current, result)
end
