local name = "IntelligentESO"
local recorder = IntelligentESORecorder
local output = IntelligentESOOutput
local live = IntelligentESOLive
local enabled = false

local function say(message)
    d("[" .. name .. "] " .. message)
end

local function status()
    local companion = GetActiveCompanionDefId() or 0
    return string.format("API %s - %s - %s - companion %s - logging %s",
        GetAPIVersion(), GetUnitZone("player") or "unknown",
        IsMounted() and "mounted" or "on foot",
        companion == 0 and "none" or tostring(companion),
        enabled and "on" or "off") .. " - " .. recorder.status()
end

local function listen(event, callback)
    if event then EVENT_MANAGER:RegisterForEvent(name, event, callback) end
end

local function observe(eventName, code, diagnostic)
    listen(code, function(eventCode, ...)
        if eventName == "EVENT_PLAYER_ACTIVATED" and IntelligentESOProbes then
            IntelligentESOProbes.activate()
        end
        if eventName == "EVENT_PLAYER_ACTIVATED" and live then live.activate() end
        recorder.capture(eventName, eventCode, ...)
        if enabled then diagnostic(eventCode, ...) end
    end)
end

local function preview(delayed)
    local id, reason = output.present({
        text = delayed
            and "We could take the next turning and see where it leads. We can always find our way back."
            or "A quiet stretch of road. Shall we walk a little farther?",
        delayMs = delayed and 5000 or 0,
    })
    if not id then return say("Preview unavailable: " .. reason) end
    if delayed then say("Preview in five seconds. Type /ieso cancel to stop it.") end
end

local function loaded(_, addon)
    if addon ~= name then return end
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_ADD_ON_LOADED)
    local saved = recorder.initialize(IntelligentESOProbes)
    if IntelligentESOSettings then IntelligentESOSettings.initialize(saved, say) end
    if live then live.initialize(saved, say) end
    if IntelligentESOProbes then
        listen(EVENT_PLAYER_DEACTIVATED, function()
            IntelligentESOProbes.deactivate()
            if live then live.suspend() end
        end)
    end
    output.initialize(function(phase, id, reason, display)
        recorder.captureWith(display, "PROBE_OUTPUT", 0, phase, id, reason)
    end)
    SLASH_COMMANDS["/ieso"] = function(arg)
        arg = (arg or ""):lower():match("^%s*(.-)%s*$")
        if live and (arg == "stats" or arg == "places" or arg:match("^dialogue")
            or arg == "diagnostics" or arg:match("^diagnostics ")) then
            return live.command(arg)
        elseif IntelligentESOSettings and (arg == "packs" or arg:match("^packs ")) then
            return IntelligentESOSettings.command(arg)
        elseif arg == "on" then enabled = true
        elseif arg == "off" then enabled = false
        elseif arg == "preview" then return preview(false)
        elseif arg == "preview delay" then return preview(true)
        elseif arg == "cancel" then
            output.cancel()
            return say(output.status())
        elseif arg == "output" then return say(output.status())
        elseif arg ~= "" and arg ~= "status" then return recorder.command(arg, say) end
        say(status())
    end
    observe("EVENT_PLAYER_ACTIVATED", EVENT_PLAYER_ACTIVATED, function()
        say("Ready. " .. status())
    end)
    observe("EVENT_ZONE_CHANGED", EVENT_ZONE_CHANGED, function(_, zone, subzone)
        local detail = subzone and subzone ~= "" and subzone ~= zone
        say("Location: " .. ((zone ~= "" and zone) or GetUnitZone("player") or "unknown") .. (detail and " / " .. subzone or ""))
    end)
    observe("EVENT_MOUNTED_STATE_CHANGED", EVENT_MOUNTED_STATE_CHANGED, function(_, mounted)
        say(mounted and "Mounted" or "Dismounted")
    end)
    observe("EVENT_COMPANION_ACTIVATED", EVENT_COMPANION_ACTIVATED, function(_, id)
        say("Companion active: " .. tostring(id))
    end)
    observe("EVENT_COMPANION_DEACTIVATED", EVENT_COMPANION_DEACTIVATED, function()
        say("Companion inactive")
    end)
    observe("EVENT_QUEST_ADDED", EVENT_QUEST_ADDED, function(_, _, quest)
        say("Quest accepted: " .. (quest or "unknown"))
    end)
    observe("EVENT_QUEST_ADVANCED", EVENT_QUEST_ADVANCED, function(_, _, quest, _, complete)
        say((complete and "Quest objectives complete: " or "Quest advanced: ")
            .. (quest or "unknown"))
    end)
    observe("EVENT_QUEST_REMOVED", EVENT_QUEST_REMOVED, function(_, completed, _, quest)
        say((completed and "Quest completed: " or "Quest removed: ") .. (quest or "unknown"))
    end)
end

listen(EVENT_ADD_ON_LOADED, loaded)
