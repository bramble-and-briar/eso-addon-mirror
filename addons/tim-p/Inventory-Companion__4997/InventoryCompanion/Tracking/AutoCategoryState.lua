-- Tracking/AutoCategoryState.lua
-- Whether the AutoCategory integration works, what went wrong, and how long its actions take.
local this = InventoryCompanion
local integration = {}
this.AutoCategoryIntegration = integration

local contexts = {
    { key = "backpack", title = "Backpack", bagType = function() return AC_BAG_TYPE_BACKPACK end,
        inventoryType = function() return INVENTORY_BACKPACK end },
    { key = "bank", title = "Bank", bagType = function() return AC_BAG_TYPE_BANK end,
        inventoryType = function() return INVENTORY_BANK end },
    { key = "guild_bank", title = "Guild Bank", bagType = function() return AC_BAG_TYPE_GUILDBANK end,
        inventoryType = function() return INVENTORY_GUILD_BANK end },
    { key = "house_bank", title = "House Bank", bagType = function() return AC_BAG_TYPE_HOUSEBANK end,
        inventoryType = function() return INVENTORY_HOUSE_BANK end },
    { key = "crafting_station", title = "Crafting Station", bagType = function() return AC_BAG_TYPE_CRAFTSTATION end,
        inventoryType = function() return 880 end },
    { key = "craft_bag", title = "Craft Bag", bagType = function() return AC_BAG_TYPE_CRAFTBAG end,
        inventoryType = function() return INVENTORY_CRAFT_BAG end },
    { key = "furniture_vault", title = "Furniture Vault", bagType = function() return AC_BAG_TYPE_FURNVAULT end,
        inventoryType = function() return INVENTORY_FURNITURE_VAULT end },
}

local contextByKey = {}
for _, context in ipairs(contexts) do contextByKey[context.key] = context end

local status = { state = "uninitialized", message = "AutoCategory integration has not initialized." }
integration.unavailableAssignments = {}

local nextErrorWindow = 0

local CopySavedValue
local function SetStatus(state, message)
    if status.state == state and status.message == message then return end
    status.state, status.message = state, message
    if state == "unsupported" then
        d("[InventoryCompanion] WARNING: " .. message
            .. " Open the IC AutoCategory panel for recovery, or IC Settings > AutoCategory Integration > More information.")
    end
    this.Changes.Announce("AutoCategoryStatus")
end

-- Action timing diagnostics, active only in Debug Mode. Slow actions are reported to chat, never raised, so
-- diagnostics cannot block the editor or disable the integration.
local timing = {
    historySize = 12,
    history = {},
}
integration.Timing = timing
local activeAction
local nextFrameCheck = 0
local unpackValues = unpack or table.unpack

local function PackValues(...)
    return { n = select("#", ...), ... }
end

local function FormatTimingValue(value)
    if type(value) ~= "table" then return tostring(value) end
    local parts = {}
    for index, item in ipairs(value) do parts[index] = tostring(item) end
    return "[" .. #parts .. "] " .. table.concat(parts, ", ")
end

local function BuildTimingReport(record, stage, elapsedMs)
    local lines = {
        string.format("[InventoryCompanion] Slow AutoCategory %s: %s took %d ms %s (threshold %d ms).",
            record.source, record.operation, elapsedMs, stage, record.thresholdMs),
        "Synchronous total: " .. tostring(record.totalMs) .. " ms",
        "Since previous timed action finished: "
            .. (record.sincePreviousMs and (record.sincePreviousMs .. " ms") or "none this session"),
    }
    if record.failure then lines[#lines + 1] = "Integration failed during this action: " .. record.failure end
    lines[#lines + 1] = "Phases:"
    for _, phase in ipairs(record.phases) do
        lines[#lines + 1] = "  " .. string.rep("  ", phase.depth) .. phase.name .. ": "
            .. (phase.ms and (phase.ms .. " ms") or "did not finish")
    end
    lines[#lines + 1] = "State at start:"
    local keys = {}
    for key in pairs(record.snapshot) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        lines[#lines + 1] = "  " .. key .. ": " .. FormatTimingValue(record.snapshot[key])
    end
    lines[#lines + 1] = "Recent timed actions (oldest first):"
    for _, entry in ipairs(timing.history) do
        lines[#lines + 1] = string.format("  %s: %s, %d ms, +%s ms after previous", entry.source, entry.operation,
            entry.totalMs, tostring(entry.sincePreviousMs or "-"))
    end
    return table.concat(lines, "\n")
end

local function ReportSlowAction(record, stage, elapsedMs)
    local report = BuildTimingReport(record, stage, elapsedMs)
    timing.lastSlowReport = report
    d(report)
end

local function ScheduleNextFrameCheck(record)
    nextFrameCheck = nextFrameCheck + 1
    local updateName = "InventoryCompanion_AutoCategoryTiming" .. nextFrameCheck
    EVENT_MANAGER:RegisterForUpdate(updateName, 0, function()
        EVENT_MANAGER:UnregisterForUpdate(updateName)
        local elapsed = GetGameTimeMilliseconds() - record.started
        record.nextFrameMs = elapsed
        if elapsed > record.thresholdMs then ReportSlowAction(record, "before the next frame", elapsed) end
    end)
end

local function AppendTraceback(failure)
    return debug.traceback(tostring(failure), 2)
end

function integration.TimePhase(name, operation, ...)
    local record = activeAction
    if record == nil then return operation(...) end
    local phase = { name = name, depth = record.depth }
    record.phases[#record.phases + 1] = phase
    record.depth = record.depth + 1
    local started = GetGameTimeMilliseconds()
    local results = PackValues(operation(...))
    phase.ms = GetGameTimeMilliseconds() - started
    record.depth = phase.depth
    return unpackValues(results, 1, results.n)
end

-- Times a user action or deferred callback; nested calls are recorded as phases of the outer action.
function integration.TimeAction(source, operation, snapshot, action, ...)
    assert(type(source) == "string" and type(operation) == "string", "Timed action requires source and operation names")
    assert(type(snapshot) == "function" and type(action) == "function", "Timed action requires snapshot and action functions")
    if activeAction ~= nil then return integration.TimePhase(source .. " " .. operation, action, ...) end
    if this.accountWide.debugEnabled ~= true then return action(...) end
    local started = GetGameTimeMilliseconds()
    local record = {
        source = source, operation = operation, snapshot = snapshot(), phases = {}, depth = 0, started = started,
        sincePreviousMs = timing.lastFinished and started - timing.lastFinished or nil,
        thresholdMs = this.accountWide.autoCategoryTimingThresholdMs,
    }
    local faultedBefore = integration.IsFaulted()
    local arguments = PackValues(...)
    activeAction = record
    -- Lua 5.1 xpcall does not forward extra arguments.
    local results = PackValues(xpcall(function() return action(unpackValues(arguments, 1, arguments.n)) end,
        AppendTraceback))
    activeAction = nil
    if not faultedBefore and integration.IsFaulted() then record.failure = this.autoCategoryFailure end
    local finished = GetGameTimeMilliseconds()
    record.totalMs = finished - started
    timing.lastFinished = finished
    timing.lastAction = record
    table.insert(timing.history, {
        source = source, operation = operation, totalMs = record.totalMs, sincePreviousMs = record.sincePreviousMs,
    })
    if #timing.history > timing.historySize then table.remove(timing.history, 1) end
    if not results[1] then error(results[2], 0) end
    if record.totalMs > record.thresholdMs then
        ReportSlowAction(record, "synchronously", record.totalMs)
    else
        ScheduleNextFrameCheck(record)
    end
    return unpackValues(results, 2, results.n)
end

local function IntegrationSnapshot()
    return {
        integrationState = status.state,
        faulted = integration.IsFaulted(),
        reconciling = this.AutoCategorySync.IsReconciling(),
        autoCategoryInited = AutoCategory ~= nil and AutoCategory.Inited == true,
    }
end
integration.TimingSnapshot = IntegrationSnapshot

function integration.GetStatus()
    return status.state, status.message
end

function integration.IsFaulted()
    return this.autoCategoryFailure ~= nil
end

function integration.NeedsRecovery()
    return integration.IsFaulted() or status.state == "unsupported"
end

function integration.GetRecoveryMessage()
    assert(integration.NeedsRecovery(), "AutoCategory has no failure to display")
    local reason = this.autoCategoryFailure or status.message
    return "|cFF4444|t24:24:EsoUI/Art/Miscellaneous/large_yellow_warning.dds|t "
        .. "AutoCategory integration needs attention.|r\n"
        .. "Synchronization has stopped to protect your data. Your groups and saved order are preserved.\n\n"
        .. "Reason: " .. LibTimsUtilities.Text.EscapeEsoMarkup(reason)
end

function integration.GetProblemRowsMessage()
    assert(integration.NeedsRecovery(), "AutoCategory has no failure to display")
    local records = integration.unavailableAssignments
    if #records == 0 then
        return "No specific problematic assignment rows were identified. Use Log error to save the failure report."
    end
    local lines = { "Problematic assignments (" .. #records .. "):" }
    for _, record in ipairs(records) do
        lines[#lines + 1] = contextByKey[record.context].title .. ": "
            .. LibTimsUtilities.Text.EscapeEsoMarkup(record.line.name)
            .. " [key=" .. LibTimsUtilities.Text.EscapeEsoMarkup(record.ruleKey) .. "]"
    end
    return table.concat(lines, "\n")
end

local function GetLastErrorReport()
    assert(integration.IsFaulted(), "AutoCategory has no stored integration error")
    local report = this.autoCategoryFailureTraceback or this.autoCategoryFailure
    return report
end

local function GetLastErrorLines()
    local lines = {}
    for line in (GetLastErrorReport() .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = line
    end
    return lines
end

function integration.LogRecoveryDetails()
    assert(integration.NeedsRecovery(), "AutoCategory has no failure details")
    local lines
    if integration.IsFaulted() then
        lines = GetLastErrorLines()
    else
        lines = { status.message, "", "Problematic assignments:" }
        for _, record in ipairs(integration.unavailableAssignments) do
            lines[#lines + 1] = contextByKey[record.context].title .. ": "
                .. record.line.name .. " [key=" .. record.ruleKey .. "]"
        end
    end
    local recorded, reason = this.DiagnosticLog.Event("acFailure", "AutoCategory failure report requested.", lines, true)
    if not recorded then
        local message = "AutoCategory error could not be logged: " .. tostring(reason)
        d("[InventoryCompanion] " .. message)
        return false, message
    end
    local message = "AutoCategory error logged. /reloadui or log out to save it to disk."
    d("[InventoryCompanion] " .. message)
    return true, message
end

local function ScheduleErrorWindow(message)
    nextErrorWindow = nextErrorWindow + 1
    local updateName = "InventoryCompanion_AutoCategoryError" .. nextErrorWindow
    EVENT_MANAGER:RegisterForUpdate(updateName, 0, function()
        EVENT_MANAGER:UnregisterForUpdate(updateName)
        error(message, 0)
    end)
end

function integration.Run(operation, ...)
    if integration.IsFaulted() then return false, this.autoCategoryFailure end
    local arguments = { n = select("#", ...), ... }
    local traceback
    -- Lua 5.1 xpcall does not forward extra arguments; the handler keeps the stack for Debug Mode reports.
    local ok, result = xpcall(function() return operation(unpackValues(arguments, 1, arguments.n)) end,
        function(failure)
            traceback = debug.traceback(tostring(failure), 2)
            return failure
        end)
    if not ok then
        integration.Fail(result, traceback)
        return false, result
    end
    return result
end

function integration.IsAvailable()
    return not integration.IsFaulted() and (status.state == "available" or status.state == "disabled")
end

function integration.IsEditorActive()
    return integration.IsAvailable() and this.GetAutoCategoryState().enabled
end

function integration.IsPanelAvailable()
    return type(AutoCategory) == "table"
end

function integration.GetContexts()
    local result = {}
    for _, context in ipairs(contexts) do
        result[#result + 1] = { key = context.key, title = context.title }
    end
    return result
end

local function CheckExternalShape(ac)
    assert(type(ac) == "table", "AutoCategory namespace must be a table")
    assert(type(ac.RegisterPlugin) == "function" and type(ac.AddRuleFunc) == "function",
        "AutoCategory plugin registration APIs are unavailable")
    assert(type(ac.Plugins) == "table" and type(ac.RulesW) == "table"
        and type(ac.RulesW.ruleList) == "table" and type(ac.RulesW.ruleNames) == "table",
        "AutoCategory rule/plugin registries are incompatible")
    assert(type(ac.acctSaved) == "table" and type(ac.charSaved) == "table",
        "AutoCategory account or character saved profiles are unavailable")
    assert(type(ac.GetRuleByName) == "function" and type(ac.predefinedRules) == "table"
        and type(ac.RefreshList) == "function",
        "AutoCategory rule lookup, definitions, or refresh APIs are unavailable")
    assert(type(ac.cacheInitBag) == "function" and type(ac.cacheInitialize) == "function"
        and type(ac.cacheRuleInitialize) == "function" and type(ac.RulesW.CompileAll) == "function"
        and type(ac.RulesW.compiled) == "table",
        "AutoCategory cache or rule lifecycle APIs are incompatible")
end

local function CheckActiveAssignments(ac, allowNotReady)
    if allowNotReady and ac.Inited ~= true then
        if type(ac.saved) ~= "table" or type(ac.saved.bags) ~= "table" then return false end
        for _, context in ipairs(contexts) do
            local bag = ac.saved.bags[context.bagType()]
            if bag == nil then return false end
            assert(type(bag) == "table", "AutoCategory active assignments are malformed for " .. context.title)
            if bag.rules == nil then return false end
            assert(type(bag.rules) == "table", "AutoCategory active assignments are malformed for " .. context.title)
        end
        return true
    end
    assert(type(ac.saved) == "table" and type(ac.saved.bags) == "table",
        "AutoCategory active profile assignments are unavailable")
    for _, context in ipairs(contexts) do
        local bagType = context.bagType()
        assert(type(bagType) == "number" and type(ac.saved.bags[bagType]) == "table"
            and type(ac.saved.bags[bagType].rules) == "table",
            "AutoCategory is missing active assignments for " .. context.title)
    end
    return true
end

-- Debug Mode raises the failure from the next frame so the failing caller still gets its normal false result.
local function RaiseDebugFailure(message, traceback)
    -- Saved-variable migration can disable the integration before accountWide (and its Debug Mode flag) loads.
    if this.accountWide == nil or this.accountWide.debugEnabled ~= true then return end
    local report = "[InventoryCompanion] AutoCategory synchronization stopped after this failure (Debug Mode report):\n"
        .. (traceback or debug.traceback(message, 3))
    integration.lastFailureReport = report
    ScheduleErrorWindow(report)
end

function integration.Fail(failure, traceback)
    if integration.IsFaulted() then return end
    this.autoCategoryFailure = tostring(failure)
    this.autoCategoryFailureTraceback = traceback or debug.traceback(this.autoCategoryFailure, 2)
    RaiseDebugFailure(this.autoCategoryFailure, traceback)
    this.AutoCategorySync.CancelPendingReconcile()
    this.AutoCategorySync.EndProjection()
    status.state = "error"
    status.message = "AutoCategory synchronization stopped: " .. this.autoCategoryFailure
            .. " Open the IC AutoCategory panel for recovery, or IC Settings > Integrations > AutoCategory"
            .. " > Settings. Saved settings are preserved; other IC features remain available."
    this.DiagnosticLog.Event("acFailure", "AutoCategory synchronization stopped.", GetLastErrorLines())
    d("[InventoryCompanion] WARNING: " .. status.message)
    if this.state ~= nil and this.state.isLoaded then
        local ok, refreshFailure = pcall(this.Changes.Announce, "AutoCategoryStatus")
        if not ok then
            d("[InventoryCompanion] WARNING: AutoCategory UI refresh also failed: " .. tostring(refreshFailure))
        end
    end
end

CopySavedValue = function(value, activeTables)
    local valueType = type(value)
    assert(valueType == "table" or valueType == "boolean" or valueType == "number" or valueType == "string",
        "AutoCategory assignment contains an unsupported saved value")
    if valueType ~= "table" then return value end
    activeTables = activeTables or {}
    assert(not activeTables[value], "AutoCategory assignment contains a circular table")
    activeTables[value] = true
    local copy = {}
    for key, nestedValue in pairs(value) do
        assert(type(key) == "string" or type(key) == "number",
            "AutoCategory assignment contains an unsupported saved key")
        copy[key] = CopySavedValue(nestedValue, activeTables)
    end
    activeTables[value] = nil
    return copy
end

local function FormatSavedValue(value)
    if type(value) == "string" then return string.format("%q", value) end
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = key end
    table.sort(keys, function(left, right) return tostring(left) < tostring(right) end)
    local parts = {}
    for _, key in ipairs(keys) do
        parts[#parts + 1] = FormatSavedValue(key) .. "=" .. FormatSavedValue(value[key])
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

local function ReportProjectionFailure(failure)
    if status.state == "unsupported" then return false end
    integration.Fail(failure)
    return false
end

function this.GetAutoCategoryState()
    local profile = this.GetSettingsProfile()
    local configuredEnabled = this.accountWide.autoCategoryIntegrationEnabled == true
    local failed = this.AutoCategoryIntegration.NeedsRecovery()
    return {
        enabled = configuredEnabled and not failed,
        configuredEnabled = configuredEnabled,
        failed = failed,
        order = profile.autoCategoryOrder,
    }
end

-- Before a new attempt. Unlike SetStatus it doesn't redraw anything, as the attempt ends with that.
local function SetPendingStatus(message)
    status.state, status.message = "pending", message
end

local acState = {}
this.AutoCategoryState = acState
acState.contexts = contexts
acState.contextByKey = contextByKey
acState.status = status
acState.CopySavedValue = CopySavedValue
acState.SetStatus = SetStatus
acState.AppendTraceback = AppendTraceback
acState.IntegrationSnapshot = IntegrationSnapshot
acState.CheckExternalShape = CheckExternalShape
acState.CheckActiveAssignments = CheckActiveAssignments
acState.FormatSavedValue = FormatSavedValue
acState.ReportProjectionFailure = ReportProjectionFailure
acState.SetPendingStatus = SetPendingStatus
