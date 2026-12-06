-- SlashCommandActions.lua: /ec
local SlashCommandActions = {}

local Log = ErrorCatcher.LogUtils

local USAGE = "/ec status | mem (memory, add-on time, long frames, saves seen and the pool by scene now) | files (what each add-on's files took) | who (each add-on's work this login; who on|off follows callbacks or not) | forced (the forced UI reloads on record) | crashes (the crashes on record) | detail on|off (the lines about untrusted buttons, merchants and saves) | collect on|off (run the collector while a login lasts and at the game's low memory warning) | controls (count the UI's controls now) | order (the load order) | scan (list every untrusted game function again) | save on|off (priority saves) | export"

local INTRUSIVE_OFF = "this version follows no add-on's files or callbacks and runs no collection: with them the game went down at every login (0.10.0)"

---A switch kept in the saved variables.
---@param key string
---@param argument string "on" or "off"
---@param label string
---@return boolean|nil enabled nil when the argument is neither
local function SetSwitch(key, argument, label)
    if argument ~= "on" and argument ~= "off" then
        Log.Chat(USAGE)
        return nil
    end
    ErrorCatcher.state.savedVars[key] = argument == "on"
    Log.Chat("%s %s", label, argument)
    return argument == "on"
end

---@param lines string[]|nil
---@param none string
local function PrintLines(lines, none)
    if not lines or #lines == 0 then
        Log.Chat("%s", none)
        return
    end
    for _, line in ipairs(lines) do
        Log.Chat("%s", line)
    end
end

local function PrintStatus()
    local state = ErrorCatcher.state
    local counters = state.counters
    Log.Chat("v%s: trust check %s; this UI load: %d errors with a trace, %d dialogs, %d hooks by add-ons, %d untrusted buttons; scan %s",
        ErrorCatcher.version, state.trustApi and "on" or "unavailable",
        counters.errors, counters.dialogs, counters.hooks, counters.untrustedButtons,
        state.scan.done and "done" or (state.scan.running and "running" or "not run yet"))
end

local function PrintMemory()
    Log.Chat("%s", ErrorCatcher.MemoryActions.Describe("/ec mem") or "the game gives no add-on pool figure here")
    local frames = ErrorCatcher.FrameActions.Describe()
    if frames then
        Log.Chat("%s", frames)
    end
    local long = ErrorCatcher.StallActions.Describe()
    if long then
        Log.Chat("%s", long)
    end
    local writes = ErrorCatcher.DiskActions.Describe()
    if writes then
        Log.Chat("%s", writes)
    end
    local scenes = ErrorCatcher.LedgerActions.Describe()
    if scenes then
        Log.Chat("%s", scenes)
    end
    Log.Chat("%s; priority saves %s", ErrorCatcher.SessionActions.SaveCounts(),
        ErrorCatcher.state.savedVars.prioritySave == false and "off" or "on")
end

---@param argument string "on" or "off"
local function SetPrioritySave(argument)
    if argument ~= "on" and argument ~= "off" then
        Log.Chat(USAGE)
        return
    end
    ErrorCatcher.SessionActions.SetPrioritySave(argument == "on")
    Log.Chat("priority saves %s", argument)
end

---@param args string Raw command arguments
function SlashCommandActions.HandleCommand(args)
    local command, argument = ErrorCatcher.SlashCommandUtils.ParseCommand(args)
    if command == "" or command == "status" then
        PrintStatus()
    elseif command == "mem" or command == "memory" then
        PrintMemory()
    elseif command == "files" then
        PrintLines(ErrorCatcher.WhoActions.DescribeFiles(), "the files of the add-ons were not followed on this UI load")
    elseif command == "who" then
        if argument == "" then
            local words = ErrorCatcher.WhoActions.DescribeLogin()
            Log.Chat("%s", words and ("work by add-on this login: " .. words) or "no callback of an add-on was followed on this UI load")
        elseif not ErrorCatcher.intrusive then
            Log.Chat("%s", INTRUSIVE_OFF)
        else
            local enabled = SetSwitch("who", argument, "following the add-ons' callbacks at a login:")
            if enabled ~= nil then
                ErrorCatcher.WhoActions.SetEnabled(enabled)
            end
        end
    elseif command == "forced" then
        PrintLines(ErrorCatcher.SessionActions.DescribeForced(), "no forced UI reload on record")
    elseif command == "detail" then
        SetSwitch("detail", argument, "lines of detail")
    elseif command == "collect" and not ErrorCatcher.intrusive then
        Log.Chat("%s", INTRUSIVE_OFF)
    elseif command == "collect" then
        SetSwitch("collect", argument, "collections while a login lasts and at the game's low memory warning:")
    elseif command == "crashes" then
        for _, line in ipairs(ErrorCatcher.SessionActions.DescribeCrashes()) do
            Log.Chat("%s", line)
        end
    elseif command == "controls" then
        Log.Chat(ErrorCatcher.ControlActions.Begin(true) and "count started; the result is in the log" or "a count is already running, or the game gives no controls to count")
    elseif command == "order" then
        for _, line in ipairs(ErrorCatcher.LoadActions.DescribeOrder()) do
            Log.Chat("%s", line)
        end
    elseif command == "save" then
        SetPrioritySave(argument)
    elseif command == "scan" then
        Log.Chat(ErrorCatcher.ScanActions.Start(true) and "scan started; the result is in the log" or "a scan is already running")
    elseif command == "export" then
        Log.Export()
    else
        Log.Chat(USAGE)
    end
end

ErrorCatcher.SlashCommandActions = SlashCommandActions
