-- Critical Reload: reloads the UI after UI errors, except out-of-memory warnings. An
-- addon whose error is still there after the reload is disabled. /critreload lists the commands.

local NAME = "CriticalReload"
local TEST_MARK = "CRTEST" -- marks errors raised by /critreload test

local DEFAULTS = {
    enabled = true,
    waitForCombat = false,
    countdown = 3,    -- seconds
    anyError = true,  -- react to every UI error, not only to ones that break the UI
    blockedEnabled = true, -- react to "private function ... insecure code" errors
    floodEnabled = false,
    floodCount = 10,  -- same error this often within FLOOD_WINDOW_MS = critical
    maxReloads = 3,   -- automatic reloads allowed within MAX_RELOADS_WINDOW_S
    disableCulprit = true, -- disable the addon behind an error that survives a reload
    -- Errors involving these addons or files only count if the chat or UI is really broken.
    ignored = "ActionBar, ActionDuration, AbilityIcons",
}
local SETTINGS_VERSION = 3
local FLOOD_WINDOW_MS = 10000
local MAX_RELOADS_WINDOW_S = 600
local REPEAT_WINDOW_S = 120 -- same error this soon after its reload = reloading doesn't help
local LOG_SIZE = 20
local KNOWN_ERROR_DAYS = 30

-- Error text, lowercase.
local BLOCKED_TEXT = { "from insecure code", "private function", "protected function" }
local FATAL_TEXT = { "stack overflow" }
local MEMORY_TEXT = { "not enough memory", "out of memory", "low on memory", "low memory", "memory limit" } -- never a reason to reload

-- Functions that open the chat input, lowercase. An error passing through one of
-- them means the chat may not have opened.
local CHAT_OPEN_FUNCTIONS = { "starttextentry", "startchatinput", "textentry:open" }

-- Main parts of the HUD. Addons often hide some of them, but never all.
local HUD_CONTROLS = { "ZO_PlayerAttribute", "ZO_ActionBar1", "ZO_CompassFrame", "ZO_ReticleContainer", "ZO_ChatWindow" }

local HEALTH_CHECKS = 6   -- seconds to watch the UI after an error
local HEALTH_FAILURES = 3 -- failed checks in a row before the UI counts as missing

local sv                -- saved variables, set in OnAddOnLoaded
local active = false    -- player is in the world (not on a loading screen)
local readyTime         -- timestamp of the first activation after this load
local queued = {}       -- critical errors seen before the player was in the world
local pending           -- critical error whose countdown is running
local dryRun = false
local flood = {}
local blocked = {}
local alertLabel
local menuEntryAdded = false
local lastError         -- most recent error: signature and trace
local healthChecksLeft, healthFailures, healthProblem = 0, 0, nil
local fakeMissingUI = false -- set by /critreload test ui
local startedAfter = {} -- addons that finished loading after this one

local function Chat(text, ...)
    if select("#", ...) > 0 then text = string.format(text, ...) end
    pcall(d, "|cFF5555[Critical Reload]|r " .. text)
end

-- Never let a broken UI stop the reload: the on-screen text is optional.
local function ShowAlert(text)
    pcall(function()
        if not alertLabel then
            local window = WINDOW_MANAGER:CreateTopLevelWindow("CriticalReloadAlert")
            window:SetDimensions(900, 120)
            window:SetAnchor(TOP, GuiRoot, TOP, 0, 160)
            window:SetDrawTier(DT_HIGH)
            window:SetMouseEnabled(false)
            alertLabel = WINDOW_MANAGER:CreateControl("CriticalReloadAlertText", window, CT_LABEL)
            alertLabel:SetAnchorFill(window)
            alertLabel:SetFont("ZoFontWinH2")
            alertLabel:SetColor(1, 0.3, 0.3, 1)
            alertLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        end
        alertLabel:SetText(text or "")
        alertLabel:GetParent():SetHidden(text == nil)
    end)
end

-------------------------------------------------------------------------------
-- Classification
-------------------------------------------------------------------------------

local function IsFlooding(signature)
    local now = GetGameTimeMilliseconds()
    local entry = flood[signature]
    if not entry or now - entry.start > FLOOD_WINDOW_MS then
        entry = { start = now, count = 0 }
        flood[signature] = entry
    end
    entry.count = entry.count + 1
    return entry.count >= sv.floodCount
end

local function ContainsAny(text, patterns)
    for _, pattern in ipairs(patterns) do
        if text:find(pattern, 1, true) then return true end
    end
    return false
end

local function IsIgnored(text)
    text = text:lower()
    for pattern in (sv and sv.ignored or DEFAULTS.ignored):lower():gmatch("[^,]+") do
        pattern = pattern:match("^%s*(.-)%s*$")
        if pattern ~= "" and text:find(pattern, 1, true) then return true end
    end
    return false
end

local function InvolvesIgnored(trace)
    for path in trace:gmatch("[^%s:]+%.lua") do
        if IsIgnored(path) then return true end
    end
    return false
end

-- Returns the reason the error is critical, or nil. The second result is true when it
-- only counts because of the "every UI error" setting.
local function GetCriticalReason(signature, trace)
    if InvolvesIgnored(trace) then return nil end

    local firstLine = signature:lower()
    if ContainsAny(firstLine, MEMORY_TEXT) then return nil end
    if ContainsAny(firstLine, FATAL_TEXT) then return "out of Lua stack" end
    -- sv is nil for errors raised before this addon has finished loading.
    if (not sv or sv.blockedEnabled) and ContainsAny(firstLine, BLOCKED_TEXT) then
        return "game function blocked"
    end
    if sv and sv.floodEnabled and IsFlooding(signature) then
        return string.format("same error %d times in %d seconds", sv.floodCount, FLOOD_WINDOW_MS / 1000)
    end
    -- The missing UI test raises an error only to start the health checks.
    if (not sv or sv.anyError) and not fakeMissingUI then return "UI error", true end
end

-- Returns what is wrong with the visible UI, or nil.
local function FindMissingUI()
    if fakeMissingUI then return TEST_MARK .. " UI missing" end
    if GetGuiHidden("ingame") then return nil end -- hidden by the player on purpose
    if type(SCENE_MANAGER) ~= "table" then return "UI missing: no scene manager" end
    local scene = SCENE_MANAGER:GetCurrentScene()
    if not scene then return "UI missing: nothing is shown" end

    local state = scene:GetState()
    if state == SCENE_SHOWING or state == SCENE_HIDING then
        return string.format("UI stuck while %s '%s'", state, scene:GetName())
    end
    if state == SCENE_SHOWN and SCENE_MANAGER:IsShowingBaseScene() then
        for _, name in ipairs(HUD_CONTROLS) do
            local control = _G[name]
            if control and not control:IsHidden() then
                sv.hudSeen = true
                return nil
            end
        end
        -- Only a problem if the HUD is normally visible for this player.
        if sv.hudSeen then return "UI missing: the whole HUD is gone" end
    end
end

-- Only a problem if this game version had a chat before: not every platform does.
local function IsChatMissing()
    if type(CHAT_SYSTEM) == "table" and type(CHAT_SYSTEM.StartTextEntry) == "function" then
        sv.chatSeen = true
        return false
    end
    return sv.chatSeen == true
end

local function IsChatInputOpen()
    local ok, isOpen = pcall(function() return CHAT_SYSTEM:IsTextEntryOpen() end)
    return ok and isOpen == true
end

-------------------------------------------------------------------------------
-- Reloading
-------------------------------------------------------------------------------

-- True if this error already caused a reload and came straight back afterwards.
local function IsErrorLoop(critical)
    local reloadedAt = sv.reloadedFor[critical.signature]
    -- Ordinary errors may need some play time to show up again.
    if critical.anyError then return reloadedAt ~= nil and GetTimeStamp() - reloadedAt < MAX_RELOADS_WINDOW_S end
    return reloadedAt ~= nil and readyTime - reloadedAt < 300 and GetTimeStamp() - readyTime < REPEAT_WINDOW_S
end

local function FindAddOn(name)
    local manager = GetAddOnManager()
    for i = 1, manager:GetNumAddOns() do
        local addOnName, title, _, _, enabled = manager:GetAddOnInfo(i)
        if addOnName == name then return i, enabled, title end
    end
end

-- Returns name, title of the addon closest to the error. Libraries are skipped:
-- the addon calling them is the likelier cause, and others depend on them. The third
-- result is the title of a library on the way, for when no addon is found.
local function FindCulprit(trace)
    local manager = GetAddOnManager()
    local addOns = {}
    for i = 1, manager:GetNumAddOns() do
        local name, title, _, _, enabled, _, _, isLibrary = manager:GetAddOnInfo(i)
        if enabled then
            local root = manager:GetAddOnRootDirectoryPath(i):lower():gsub("/+$", "") .. "/"
            addOns[#addOns + 1] = {
                name = name,
                title = title,
                root = root,
                folder = root:match("/[^/]+/$") or root,
                isLibrary = isLibrary or name:find("^Lib") ~= nil,
                skip = isLibrary or name == NAME or IsIgnored(name) or name:find("^Lib") ~= nil,
            }
        end
    end

    local libraryTitle
    for line in trace:lower():gmatch("[^\r\n]+") do
        -- Lua cuts the start off long paths, and managed addons can run from another root.
        local byFolder = line:find("^%s*%.%.%.") or line:find("/addonsmanaged/", 1, true)
        local owner -- longest match, because addons can be nested inside others
        for _, addOn in ipairs(addOns) do
            local found = line:find(addOn.root, 1, true) or (byFolder and line:find(addOn.folder, 1, true))
            if found and (not owner or #addOn.root > #owner.root) then
                owner = addOn
            end
        end
        if owner and not owner.skip then return owner.name, owner.title end
        if owner and owner.isLibrary then libraryTitle = libraryTitle or owner.title end
    end
    return nil, nil, libraryTitle
end

local function GetDisabledFor(signature)
    for _, entry in ipairs(sv.disabledAddOns) do
        if entry.signature == signature then return entry end
    end
end

-- Errors that a reload can't fix are remembered, so they don't cost a reload at every login.
local function RememberError(signature)
    sv.knownErrors[signature] = GetTimeStamp()
end

-- The user wants to keep this addon: don't disable it for the same error again.
local function KeepAddOn(entry)
    if entry.anyError then RememberError(entry.signature) end
end

-- Returns why an automatic reload must not happen, or nil. Prevents reload loops.
-- The second result is true if reloading can never fix this error.
-- Sets critical.culprit when the reload should also disable an addon.
local function GetBlockReason(critical)
    if critical.isTest and not critical.isLoopTest then return nil end

    if IsErrorLoop(critical) then
        local disabled = GetDisabledFor(critical.signature)
        if disabled then
            -- Wrong guess: never work through the user's addons one after another.
            return string.format("disabling %s did not fix this error. You can turn it back on with /critreload restore", disabled.title), true
        end
        local name, title, libraryTitle = FindCulprit(critical.trace)
        if not name and libraryTitle then
            return string.format("it comes from the library %s, which is never disabled because other addons need it", libraryTitle), true
        elseif not name then
            return "the last reload did not fix this error, and the addon causing it could not be identified", true
        elseif not sv.disableCulprit then
            return string.format("the last reload did not fix this error. It seems to come from %s. Disable or update that addon", title)
        end
        critical.culprit, critical.culpritTitle = name, title
        return nil
    end

    local now = GetTimeStamp()
    local recent = {}
    for _, time in ipairs(sv.reloadTimes) do
        if now - time < MAX_RELOADS_WINDOW_S then recent[#recent + 1] = time end
    end
    sv.reloadTimes = recent
    if #recent >= sv.maxReloads then
        return string.format("already reloaded %d times in %d minutes", sv.maxReloads, MAX_RELOADS_WINDOW_S / 60)
    end
end

local function StopCountdown()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Countdown")
    pending = nil
    fakeMissingUI = false
    ShowAlert(nil)
end

local function ClearLoopTests()
    sv.loopTest = 0
    sv.disableTest = 0
end

-- Takes effect at the next reload. Returns true if the game accepted the change.
local function SetAddOnEnabled(name, enabled)
    local index = FindAddOn(name)
    if not index then return false end
    pcall(function() GetAddOnManager():SetAddOnEnabled(index, enabled) end)
    local _, isEnabled = FindAddOn(name)
    return isEnabled == enabled
end

local function DoReload()
    local critical = pending
    StopCountdown()

    if dryRun then
        ClearLoopTests()
        if critical.culprit then
            Chat("Dry run: %s would be disabled and the UI would reload now.", critical.culpritTitle)
        else
            Chat("Dry run: the UI would reload now.")
        end
        return
    end

    local now = GetTimeStamp()
    local report = critical.reason
    local disabledTitles, isDisabled = {}, {}
    for _, item in ipairs({ critical, unpack(critical.joined) }) do
        if item.culprit then
            if not SetAddOnEnabled(item.culprit, false) then
                blocked[item.signature] = true
                Chat("Could not disable %s. Please disable it yourself in the Add-Ons menu.", item.culpritTitle)
                if item == critical then
                    ClearLoopTests()
                    return
                end
            else
                table.insert(sv.disabledAddOns, {
                    name = item.culprit,
                    title = item.culpritTitle,
                    signature = item.signature,
                    anyError = item.anyError,
                    time = now,
                })
                if not isDisabled[item.culprit] then
                    isDisabled[item.culprit] = true
                    disabledTitles[#disabledTitles + 1] = item.culpritTitle
                end
            end
        end
    end
    if #disabledTitles > 0 then
        sv.disabledNotice = table.concat(disabledTitles, ", ")
        report = string.format("disabled %s (%s)", sv.disabledNotice, critical.reason)
    end
    if not critical.culprit and not critical.isTest then
        sv.reloadTimes[#sv.reloadTimes + 1] = now
    end

    for signature, time in pairs(sv.reloadedFor) do
        if now - time > MAX_RELOADS_WINDOW_S then sv.reloadedFor[signature] = nil end
    end
    sv.reloadedFor[critical.signature] = now
    for _, item in ipairs(critical.joined) do sv.reloadedFor[item.signature] = now end
    sv.report = report
    table.insert(sv.log, 1, { time = now, reason = report, error = critical.signature:sub(1, 300) })
    sv.log[LOG_SIZE + 1] = nil
    ReloadUI("ingame")
end

local function OnCountdownTick()
    if not active then return end -- wait for the loading screen to finish
    if sv.waitForCombat and IsUnitInCombat("player") then
        ShowAlert("Critical UI error: reloading after combat")
        return
    end
    if pending.seconds <= 0 then
        DoReload()
        return
    end
    if pending.culprit then
        ShowAlert(string.format("Error loop: disabling %s and reloading in %d...", pending.culpritTitle, pending.seconds))
    else
        ShowAlert(string.format("Critical UI error: reloading in %d...", pending.seconds))
    end
    pending.seconds = pending.seconds - 1
end

-- Handle an ordinary error together with the reload that is already counting down,
-- so that several broken addons don't each cost their own reloads.
local function JoinPending(critical)
    if critical.signature == pending.signature then return end
    for _, item in ipairs(pending.joined) do
        if item.signature == critical.signature then return end
    end
    if IsErrorLoop(critical) then
        if GetBlockReason(critical) then return end -- reported after the reload
        if critical.culprit ~= pending.culprit then
            Chat("%s also keeps causing an error and will be disabled too.", critical.culpritTitle)
        end
    end
    table.insert(pending.joined, critical)
end

local function HandleCritical(critical)
    if not sv.enabled or blocked[critical.signature] then return end
    if critical.anyError then
        -- Checked again: the settings were not loaded yet for the earliest errors.
        if not sv.anyError or sv.knownErrors[critical.signature] or InvolvesIgnored(critical.trace) then return end
        if pending then
            JoinPending(critical)
            return
        end
    end
    -- A broken chat or missing UI takes over from a running countdown.
    if pending and (pending.immediate or pending.culprit or not critical.immediate) then return end

    local blockReason, isPermanent = GetBlockReason(critical)
    if blockReason then
        blocked[critical.signature] = true
        if isPermanent and critical.anyError then RememberError(critical.signature) end
        ClearLoopTests()
        fakeMissingUI = false
        Chat("%s, but not reloading: %s. Error: %s", critical.anyError and "UI error" or "Critical error", blockReason, (critical.signature:gsub("|", "/")))
        return
    end

    pending = critical
    pending.joined = {}
    pending.seconds = (critical.immediate and not critical.culprit) and 0 or sv.countdown
    if critical.culprit then
        Chat("The same error came back after a reload. Disabling %s, which seems to cause it. Type /critreload cancel to stop this.", critical.culpritTitle)
    elseif pending.seconds > 0 then
        Chat("Reloading the UI (%s). Type /critreload cancel to stop the reload.", critical.reason)
    end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Countdown", 1000, OnCountdownTick)
    OnCountdownTick()
end

local function Submit(critical)
    if active then
        HandleCritical(critical)
    elseif critical.immediate then
        table.insert(queued, 1, critical)
    elseif #queued < 50 then
        queued[#queued + 1] = critical
    end
end

-- For problems found by looking at the UI. The last error is the likely cause.
local function SubmitProblem(problem)
    Submit({
        signature = problem,
        reason = problem,
        isTest = problem:find(TEST_MARK, 1, true) ~= nil,
        immediate = true,
        trace = lastError and lastError.trace or "",
    })
end

local function StopHealthChecks()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Health")
    healthChecksLeft, healthFailures, healthProblem = 0, 0, nil
end

local function OnHealthCheck()
    if not active then return end -- loading screens hide everything
    if IsChatMissing() then
        StopHealthChecks()
        SubmitProblem("chat is missing")
        return
    end

    local ok, problem = pcall(FindMissingUI)
    problem = ok and problem or nil
    if problem and problem == healthProblem then
        healthFailures = healthFailures + 1
    else
        healthProblem, healthFailures = problem, problem and 1 or 0
    end

    if healthFailures >= HEALTH_FAILURES then
        StopHealthChecks()
        SubmitProblem(problem)
        return
    end
    healthChecksLeft = healthChecksLeft - 1
    if healthChecksLeft <= 0 and healthFailures == 0 then StopHealthChecks() end
end

local function StartHealthChecks()
    if healthChecksLeft <= 0 then
        EVENT_MANAGER:RegisterForUpdate(NAME .. "Health", 1000, OnHealthCheck)
    end
    healthChecksLeft = HEALTH_CHECKS
end

local function OnLuaError(_, errorString)
    if type(errorString) ~= "string" then return end
    local signature = errorString:match("[^\r\n]+") or errorString
    signature = signature:gsub("(%a+): 0?x?%x%x%x%x%x%x%x%x+", "%1") -- memory addresses differ every time
    local isTest = signature:find(TEST_MARK, 1, true) ~= nil
    -- Never react to this addon's own bugs.
    if not isTest and signature:find("/CriticalReload/", 1, true) then return end

    local trace = errorString:gsub("<Locals>.-</Locals>", "")
    lastError = { signature = signature, trace = trace }
    StartHealthChecks()

    local critical = {
        signature = signature,
        isTest = isTest,
        isLoopTest = isTest and (signature:find(TEST_MARK .. " loop", 1, true)
            or signature:find(TEST_MARK .. " disable", 1, true)) ~= nil,
        trace = trace,
    }

    if ContainsAny(trace:lower(), CHAT_OPEN_FUNCTIONS) then
        critical.reason = "chat could not open"
        critical.immediate = true
        -- Wait a moment, then make sure the chat really stayed closed.
        zo_callLater(function()
            if not IsChatInputOpen() then Submit(critical) end
        end, 100)
        return
    end

    critical.reason, critical.anyError = GetCriticalReason(signature, trace)
    if critical.reason then Submit(critical) end
end

-------------------------------------------------------------------------------
-- Tests: each raises an actual Lua error, so the whole chain is exercised
-------------------------------------------------------------------------------

local function Raise(text, delay)
    zo_callLater(function() error(text, 0) end, delay or 100)
end

local function RaiseFromTestAddOn(delay)
    zo_callLater(function() CriticalReloadTest_RaiseError() end, delay or 100)
end

local TESTS = {
    private = function()
        Raise("Attempt to access a private function '" .. TEST_MARK .. "' from insecure code.")
        return "blocked game function. Expected: countdown, then reload."
    end,
    chat = function()
        -- Delayed so that the chat input used to type the command is closed again.
        Raise("CRTEST chat failure in function 'StartTextEntry'", 1000)
        return "chat can't open. Expected: immediate reload."
    end,
    ui = function()
        fakeMissingUI = true
        Raise(TEST_MARK .. " ui")
        return "UI missing after an error. Expected: reload after about 3 seconds, without a countdown."
    end,
    actionbar = function()
        Raise("user:/AddOns/FancyActionBar+/main.lua:1: " .. TEST_MARK .. " private function from insecure code")
        return "action bar addon error. Expected: the error window only, NO reload."
    end,
    flood = function()
        if not sv.floodEnabled then return "skipped, because reloading on repeating errors is turned off." end
        for i = 1, sv.floodCount do Raise(TEST_MARK .. " flood", i * 200) end
        return "repeating error. Expected: countdown within a few seconds, then reload."
    end,
    minor = function()
        Raise(TEST_MARK .. " minor")
        if sv.anyError then return "ordinary error. Expected: countdown, then reload." end
        return "ordinary error. Expected: the error window only, NO reload, because 'Every UI error' is off."
    end,
    memory = function()
        Raise(TEST_MARK .. " not enough memory")
        return "out of memory. Expected: the error window only, NO reload."
    end,
    loop = function()
        sv.reloadedFor = {}
        sv.loopTest = 3
        blocked = {}
        Raise(TEST_MARK .. " loop: stack overflow")
        return "error that comes back after every reload. Expected: ONE reload, then a 'not reloading' message."
    end,
    disable = function()
        if not sv.disableCulprit then return "skipped. Turn on 'Disable addons stuck in an error loop' in the settings first." end
        if dryRun then return "skipped. Turn off dry run first, because this test needs real reloads." end
        if not CriticalReloadTest_RaiseError then
            return "skipped. 'Critical Reload - Test Addon' is not enabled. If an earlier test disabled it, type /critreload restore."
        end
        sv.reloadedFor = {}
        sv.disableTest = 3
        blocked = {}
        RaiseFromTestAddOn()
        return "addon stuck in an error loop. Expected: a reload, then a second reload that disables 'Critical Reload - Test Addon' and tells you."
    end,
}

-------------------------------------------------------------------------------
-- Slash command
-------------------------------------------------------------------------------

local function OnOff(value) return value and "|c55FF55ON|r" or "|cFF5555OFF|r" end

local function SetEnabled(value)
    sv.enabled = value
    if not value then StopCountdown() end
end

local function RunTest(name)
    if not sv.enabled then
        Chat("Automatic reload is off. Turn it on first.")
        return
    end
    flood = {}
    StopHealthChecks()
    Chat("Test: %s", TESTS[name]())
end

local function RestoreAddOns()
    if #sv.disabledAddOns == 0 then
        Chat("No addons were disabled by Critical Reload.")
        return
    end
    local failed = {}
    for _, entry in ipairs(sv.disabledAddOns) do
        if not SetAddOnEnabled(entry.name, true) then failed[#failed + 1] = entry.title end
        KeepAddOn(entry)
    end
    sv.disabledAddOns = {}
    sv.reloadedFor = {}
    if #failed > 0 then
        Chat("Could not turn on: %s. Use the Add-Ons menu instead, then type /reloadui.", table.concat(failed, ", "))
        return
    end
    ReloadUI("ingame")
end

local function PrintLog()
    if #sv.log == 0 then Chat("No reloads recorded.") end
    for i, entry in ipairs(sv.log) do
        Chat("%d. %s: %s || %s", i, GetDateStringFromTimestamp(entry.time), entry.reason, (entry.error:gsub("|", "/")))
    end
end

-- Errors from addons that load earlier can't be seen, so show which ones those are.
local function PrintLoadOrder()
    local manager = GetAddOnManager()
    local earlier = {}
    for i = 1, manager:GetNumAddOns() do
        local name, _, _, _, _, state = manager:GetAddOnInfo(i)
        if state == ADDON_STATE_ENABLED and name ~= NAME and not startedAfter[name] then
            earlier[#earlier + 1] = name
        end
    end
    if #earlier == 0 then
        Chat("Load order: Critical Reload loaded first.")
    else
        Chat("Load order: %d addons loaded before Critical Reload: %s%s", #earlier,
            table.concat(earlier, ", ", 1, math.min(#earlier, 10)), #earlier > 10 and ", ..." or "")
    end
end

-- Saved data is loaded on every UI load, so big files cost loading time.
local function PrintSavedDataSizes()
    local manager = GetAddOnManager()
    if not manager.GetUserAddOnSavedVariablesDiskUsageMB then
        Chat("This game version can't report saved data sizes.")
        return
    end
    local sizes = {}
    for i = 1, manager:GetNumAddOns() do
        local size = manager:GetUserAddOnSavedVariablesDiskUsageMB(i) or 0
        if size > 0 then sizes[#sizes + 1] = { name = (manager:GetAddOnInfo(i)), size = size } end
    end
    table.sort(sizes, function(a, b) return a.size > b.size end)
    Chat("Saved data: %.2f MB of %.2f MB", manager:GetTotalUserAddOnSavedVariablesDiskUsageMB() or 0,
        manager:GetTotalUserAddOnSavedVariablesDiskCapacityMB() or 0)
    if #sizes == 0 then Chat("The game reported no size for any addon.") end
    for i = 1, math.min(#sizes, 10) do
        Chat("%d. %s: %.2f MB", i, sizes[i].name, sizes[i].size)
    end
end

local function OnSlashCommand(args)
    local command, option = (args or ""):lower():match("^%s*(%S*)%s*(%S*)")

    if command == "on" or command == "off" then
        SetEnabled(command == "on")
        Chat("Automatic reload: %s", OnOff(sv.enabled))
    elseif command == "cancel" then
        Chat(pending and "Reload cancelled." or "No reload is pending.")
        if pending then blocked[pending.signature] = not pending.isTest or nil end
        ClearLoopTests()
        StopCountdown()
    elseif command == "combat" then
        sv.waitForCombat = not sv.waitForCombat
        Chat("Wait until combat ends before reloading: %s", OnOff(sv.waitForCombat))
    elseif command == "dry" then
        dryRun = not dryRun
        Chat("Dry run (announce but don't reload, until the next reload): %s", OnOff(dryRun))
    elseif command == "restore" then
        RestoreAddOns()
    elseif command == "log" then
        PrintLog()
    elseif command == "sizes" then
        PrintSavedDataSizes()
    elseif command == "settings" then
        CriticalReload.ShowSettings()
    elseif command == "test" and TESTS[option] then
        RunTest(option)
    else
        Chat("Automatic reload: %s, wait for combat: %s, dry run: %s", OnOff(sv.enabled), OnOff(sv.waitForCombat), OnOff(dryRun))
        PrintLoadOrder()
        Chat("/critreload settings, on, off, cancel, combat, dry, log, sizes, restore")
        Chat("/critreload test chat, ui, actionbar, minor, memory, private, flood, loop, disable (one at a time)")
    end
end

-------------------------------------------------------------------------------
-- Shared with Settings.lua
-------------------------------------------------------------------------------

CriticalReload = {
    VERSION = "1.7.0",
    DEFAULTS = DEFAULTS,
    SetEnabled = SetEnabled,
    RunTest = RunTest,
    PrintLog = PrintLog,
    RestoreAddOns = RestoreAddOns,
    IsDryRun = function() return dryRun end,
    SetDryRun = function(value) dryRun = value end,
    GetTitle = function()
        local _, _, title = FindAddOn(NAME)
        return title or "Critical Reload"
    end,
}

-------------------------------------------------------------------------------
-- Startup
-------------------------------------------------------------------------------

local function OnPlayerActivated()
    active = true
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    -- Look at the UI once after every loading screen: this also finds damage from
    -- errors that happened before this addon was loaded.
    zo_callLater(StartHealthChecks, 2000)
    if not readyTime then
        readyTime = GetTimeStamp()
        -- Forget addons that the user has turned back on or deleted.
        local stillDisabled = {}
        for _, entry in ipairs(sv.disabledAddOns) do
            local _, enabled = FindAddOn(entry.name)
            if enabled == false then
                stillDisabled[#stillDisabled + 1] = entry
            elseif enabled then
                KeepAddOn(entry)
            end
        end
        sv.disabledAddOns = stillDisabled

        if sv.disabledNotice then
            local title = sv.disabledNotice
            sv.disabledNotice = nil
            sv.report = nil
            zo_callLater(function()
                Chat("%s was disabled because its error kept coming back after a reload. Update it, or type /critreload restore to turn it back on.", title)
                if pending then return end
                ShowAlert(title .. " was disabled: it caused an error loop")
                zo_callLater(function() if not pending then ShowAlert(nil) end end, 8000)
            end, 1000)
        end
        if sv.report then
            local report = sv.report
            sv.report = nil
            zo_callLater(function() Chat("The UI was reloaded automatically: %s", report) end, 1000)
        end
        if sv.loopTest > 0 then
            sv.loopTest = sv.loopTest - 1
            Raise(TEST_MARK .. " loop: stack overflow", 2000)
        end
        if sv.disableTest > 0 then
            sv.disableTest = CriticalReloadTest_RaiseError and sv.disableTest - 1 or 0
            if CriticalReloadTest_RaiseError then RaiseFromTestAddOn(2000) end
        end
    end
    local waiting = queued
    queued = {}
    for _, critical in ipairs(waiting) do HandleCritical(critical) end
    if not menuEntryAdded then
        menuEntryAdded = true
        pcall(CriticalReload.AddMenuEntry) -- a menu problem must not affect the rest
    end
end

local function OnAddOnLoaded(_, addOnName)
    startedAfter[addOnName] = true
    if addOnName ~= NAME then return end

    CriticalReload_SV = CriticalReload_SV or {}
    sv = CriticalReload_SV
    CriticalReload.sv = sv
    for key, value in pairs(DEFAULTS) do
        if sv[key] == nil then sv[key] = value end
    end
    if (sv.version or 1) < SETTINGS_VERSION then
        if (sv.version or 1) < 2 then sv.floodEnabled = DEFAULTS.floodEnabled end -- was on by default and too sensitive
        sv.disableCulprit = DEFAULTS.disableCulprit -- part of handling every UI error since 1.7
        sv.version = SETTINGS_VERSION
    end
    sv.reloadTimes = sv.reloadTimes or {}
    sv.log = sv.log or {}
    sv.loopTest = sv.loopTest or 0
    sv.disableTest = sv.disableTest or 0
    sv.reloadedFor = sv.reloadedFor or {}
    sv.disabledAddOns = sv.disabledAddOns or {}
    sv.knownErrors = sv.knownErrors or {}
    for signature, time in pairs(sv.knownErrors) do
        if GetTimeStamp() - time > KNOWN_ERROR_DAYS * 86400 then sv.knownErrors[signature] = nil end
    end

    SLASH_COMMANDS["/critreload"] = OnSlashCommand
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function() active = false end)

end

-- Registered right away so errors from addons that load later are caught too.
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_LUA_ERROR, OnLuaError)
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
