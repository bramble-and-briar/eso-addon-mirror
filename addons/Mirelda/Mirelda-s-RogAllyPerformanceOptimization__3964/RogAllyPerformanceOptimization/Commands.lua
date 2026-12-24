local Rapo = RAPO_Handheld
local Output = Rapo.output
-- Never accept a mode change, reload or deletion without a reply channel.
if Output == Rapo.emptyOutput then return end

local function handleModeCommand(name)
    local modes = Rapo.saved.modes
    if name == "" then
        Output.commandReply(Rapo.enabled and "mode" or "savedMode", Rapo.activeMode, modes.pending)
    elseif not Rapo.profiles[name] then
        Output.commandReply("unknownMode", name)
    elseif name == Rapo.activeMode then
        Output.commandReply("alreadyActive", name)
    elseif modes.pending == name then
        Output.commandReply("alreadyPending", name)
    else
        modes.pending = name
        Output.commandReply("pending", Rapo.activeMode, name)
    end
end

local function scheduleCommandReload(reload)
    local sent = false
    Output.commandReply("applying", Rapo.saved.modes.active)
    zo_callLater(function()
        if sent then return end
        sent = true
        reload()
    end, 3000)
end

SLASH_COMMANDS["/rapo"] = function(arg)
    if not Rapo.saved then return end
    local command, rest = (arg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    local isDetailedSync = command == "sync" and rest == "detail"
    if rest ~= "" and command ~= "diag" and command ~= "mode" and not isDetailedSync then
        Output.commandReply("usage")
        return
    end
    if command == "" or command == "stats" then
        Rapo.statistics.report()
        return
    end
    Rapo.graphics.poll()
    Rapo.statistics.flush()
    if not Rapo.enabled and (command == "sync" or command == "debug" or command == "confirm"
        or (command == "mode" and rest ~= "")) then
        Output.commandReply("disabled")
        return
    end
    if command == "sync" then
        Rapo.graphics.audit(isDetailedSync or "summary")
    elseif command == "debug" then
        Output.toggleDebug()
    elseif command == "diag" then
        Rapo.diagnostics.call("output", rest)
    elseif Rapo.reloadPending then
        Output.commandReply("reloading")
    elseif command == "mode" then
        handleModeCommand(rest)
    elseif command == "confirm" then
        local pending = Rapo.saved.modes.pending
        if pending then
            Rapo.applySettings(pending, Rapo.saved.periodic, false, scheduleCommandReload)
        else
            Output.commandReply("noPending")
        end
    elseif command == "cancel" then
        if Rapo.saved.modes.pending then
            Rapo.saved.modes.pending = nil
            Output.commandReply("canceled")
        else
            Output.commandReply("noPendingCancel")
        end
    else
        Output.commandReply("usage")
    end
end

-- Developer shortcut. Previewing a notice never polls graphics or flushes stats.
local function handleNoticeCommand(arg)
    local kind, language = (arg or ""):lower():match("^%s*([iu])%s*(%S*)%s*$")
    if not kind then
        Output.commandReply("noticeUsage")
    elseif not Rapo.previewNotice then
        Output.commandReply("noticeUnavailable")
    else
        Rapo.previewNotice(kind == "i", language ~= "" and language or nil)
    end
end

if SLASH_COMMANDS["/rn"] == nil then
    SLASH_COMMANDS["/rn"] = handleNoticeCommand
end
