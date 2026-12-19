-- Observe WW's asynchronous work without cancelling or modifying its tasks.
WWDpadMonitor = {}
local M = WWDpadMonitor
local tasks = setmetatable({}, {__mode = "k"})
local active
local initialized = false
local canObserveTasks = false
local unpackValues = unpack or table.unpack

local function Pack(...) return {n = select("#", ...), ...} end

local function Busy(task)
    return type(task.callstack) ~= "table" or next(task.callstack) ~= nil or task.currentCallLaterId ~= nil
end

local function RelevantTask(ww,task)
    if type(task.name) ~= "string" then return false end
    for _,suffix in ipairs({"SetupTask","SkillTask","GearMoveTask","ValidationTask","Validation","Move"}) do
        if task.name == ww.name .. suffix then return true end
    end
    return false
end

local function TargetMatches(plan)
    local ww = WizardsWardrobe
    local setup = plan.setupRef
    if not WWDpadRouting.IsCurrent(plan) or ww.currentIndex ~= plan.index then return false end
    if not setup or not ww.settings or not ww.settings.auto then return false end
    local checked = false
    if ww.settings.auto.gear then
        if type(setup.gear) ~= "table" or type(ww.GEARSLOTS) ~= "table" then return false end
        for _,slot in pairs(ww.GEARSLOTS) do
            local gear = setup.gear[slot]
            if gear and gear.id then
                checked = true
                if Id64ToString(GetItemUniqueId(BAG_WORN,slot)) ~= gear.id then return false end
            elseif ww.settings.unequipEmpty then
                checked = true
                if GetItemId(BAG_WORN,slot) ~= 0 then return false end
            end
        end
    end
    if ww.settings.auto.skills then
        if type(setup.skills) ~= "table" then return false end
        for bar=0,1 do
            if type(setup.skills[bar]) ~= "table" then return false end
            local hotbar = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(bar)
            for slot=3,8 do
                local wanted = setup.skills[bar][slot]
                if wanted and (wanted>0 or ww.settings.unequipEmpty) then
                    checked = true
                    local data = hotbar:GetSlotData(slot)
                    local actual = data:IsEmpty() and 0 or data:GetEffectiveAbilityId()
                    if actual ~= wanted then return false end
                end
            end
        end
    end
    return checked
end

function M.Stop()
    active = nil
    EVENT_MANAGER:UnregisterForUpdate("WWDpadSwapWatch")
end

function M.Initialize(ww)
    if initialized then return end
    initialized = true
    if LibAsync and LibAsync.task and type(LibAsync.task.Resume) == "function" then
        ZO_PreHook(LibAsync.task, "Resume", function(task)
            -- WW.LoadCP owns/replaces its own pending CP request. A CP
            -- cooldown must not hold the equipment/skills completion lock.
            if RelevantTask(ww,task) then
                tasks[task] = true
                if active then
                    active.watched[task] = true
                    if task.name == ww.name .. "SetupTask" then active.sawSetupTask = true end
                    active.idleSamples = 0
                end
            end
        end)
        canObserveTasks = true
    end
    if ww.validation and type(ww.validation.SetupFailWorkaround) == "function" then
        ZO_PreHook(ww.validation, "SetupFailWorkaround", function()
            if active then active.validationSeen = true end
        end)
    end
    if type(ww.LoadGear) == "function" then
        local original = ww.LoadGear
        ww.LoadGear = function(...)
            local state = active
            local result = Pack(original(...))
            -- WW only starts success validation if all requested items exist.
            -- Preserve every return value; never change the underlying result.
            if state and state == active and not state.gearObserved then
                state.gearObserved = true
                if result[2] == false then state.noValidationExpected = true end
            end
            return unpackValues(result, 1, result.n)
        end
    end
    if type(ww.Log) == "function" and type(GetString) == "function" and WW_MSG_SWAP_FIX_FAIL then
        local original = ww.Log
        local failureText = GetString(WW_MSG_SWAP_FIX_FAIL)
        ww.Log = function(message, ...)
            if active and message == failureText then active.validationFailed = true end
            return original(message, ...)
        end
    end
end

local function Inspect()
    local state = active
    if not state then return end
    local now = GetFrameTimeMilliseconds()
    local delta = math.max(0, now - state.lastCheck)
    state.lastCheck = now
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        state.idleSamples = 0
        return -- combat time does not consume the out-of-combat watchdog
    end
    state.elapsed = state.elapsed + delta
    local ww = WizardsWardrobe
    local idle = canObserveTasks and (state.sawSetupTask or state.submissionFailed)
    for task in pairs(state.watched) do
        if Busy(task) then idle = false end
        if task.Error and task.Error ~= state.previousErrors[task] then
            state.validationFailed = true
            if not state.taskWarning then
                state.taskWarning = true
                state.warn("WW-Aufgabe fehlgeschlagen: " .. tostring(task.name) .. " – " .. tostring(task.Error))
            end
        end
    end
    if ww.queue then
        if ww.queue.queueRunning then idle = false end
        -- The queue also contains independent food, repair and prebuff work.
        -- WW's explicit success plus finished swap tasks completes our request.
        if not state.nativeSuccess and type(ww.queue.Size) == "function" and ww.queue.Size() > 0 then idle = false end
    end
    local verified = false
    if idle and not state.nativeSuccess and not state.validationFailed then
        local ok, matches = pcall(TargetMatches,state.plan)
        verified = ok and matches
    end
    local finishedWithoutSignal = (state.noValidationExpected and not state.validationSeen)
        or state.validationFailed or state.submissionFailed
    -- Selection is UI state, not evidence of asynchronous work. Once WW has
    -- completed and its swap tasks are idle, a changed page must not lock us.
    if idle and (state.nativeSuccess or verified or finishedWithoutSignal) then
        if state.nativeSuccess then
            M.Stop()
            state.finish(nil,true)
            return
        end
        state.idleSamples = state.idleSamples + 1
        if state.idleSamples >= 2 then
            M.Stop()
            if verified then state.finish(nil,true)
            else
                state.finish((state.validationFailed or state.submissionFailed) and "WW meldet fehlgeschlagenen Wechsel. Verarbeitung beendet; Ausruestung in WW pruefen."
                    or "WW-Verarbeitung beendet. Keine Abschlussmeldung vorgesehen; fehlende Ausruestung ggf. in WW pruefen.",false)
            end
            return
        end
    else state.idleSamples = 0 end
    if state.elapsed >= 45000 and not state.warned then
        state.warned = true
        state.warn("WW-Abschluss steht noch aus. " .. M.Describe())
    end
end

function M.Signal()
    if active and canObserveTasks and active.sawSetupTask then
        active.nativeSuccess = true
        -- Allow the currently executing WW task to return before inspecting it.
        zo_callLater(M.Check, 0)
        return true
    end
    return false
end

function M.Check()
    local ok,reason = pcall(Inspect)
    if not ok and active and not active.inspectWarning then
        active.inspectWarning = true
        active.warn("WW-Aufgabenstatus nicht lesbar: " .. tostring(reason))
    end
end

function M.SubmissionFailed()
    if active then active.submissionFailed=true end
end

function M.ResetClock()
    if active then active.lastCheck = GetFrameTimeMilliseconds() end
end

function M.Describe()
    if not active then return "Kein laufender WW-Auftrag in der Beobachtung." end
    local busy = {}
    for task in pairs(active.watched) do
        if Busy(task) then
            busy[#busy + 1] = tostring(task.name)
        end
    end
    table.sort(busy)
    local signal = active.nativeSuccess and "WW bestaetigt" or "WW-Abschlussmeldung fehlt"
    local observed = canObserveTasks and active.sawSetupTask and "Auftrag beobachtet" or "Auftrag nicht beobachtbar"
    return signal .. "; " .. observed .. "; aktive WW-Aufgaben: "
        .. (#busy > 0 and table.concat(busy, ", ") or "keine erkennbar")
        .. "; Zielindex=" .. tostring(active.plan.index)
        .. "; WW-Index=" .. tostring(WizardsWardrobe.currentIndex)
        .. "; ESO-Blockzustand=" .. tostring(type(IsBlockActive) == "function" and IsBlockActive() or false)
        .. "; gleiche Auswahl=" .. tostring(not not WWDpadRouting.IsCurrent(active.plan))
        .. "; WW-Warteschlange=" .. tostring(WizardsWardrobe.queue and
            (WizardsWardrobe.queue.queueRunning or
             (type(WizardsWardrobe.queue.Size) == "function" and WizardsWardrobe.queue.Size())) or false)
end

function M.Begin(plan, finish, warn)
    M.Stop()
    local previousErrors = setmetatable({}, {__mode = "k"})
    local watched = setmetatable({}, {__mode = "k"})
    for task in pairs(tasks) do
        previousErrors[task] = task.Error
        if Busy(task) then watched[task] = true end
    end
    local ww = WizardsWardrobe
    active = {
        plan = plan, finish = finish, warn = warn, previousErrors = previousErrors, watched = watched,
        noValidationExpected = ww.settings and ww.settings.auto and ww.settings.auto.gear == false,
        lastCheck = GetFrameTimeMilliseconds(), elapsed = 0, idleSamples = 0,
    }
    EVENT_MANAGER:RegisterForUpdate("WWDpadSwapWatch", 500, M.Check)
end
