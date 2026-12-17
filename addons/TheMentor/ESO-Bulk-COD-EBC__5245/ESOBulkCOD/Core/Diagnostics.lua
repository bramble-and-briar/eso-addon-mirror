local EBC = ESOBulkCOD

function EBC.Print(message)
    d(EBC.Text.prefix .. tostring(message))
end

-- Deliberately limited to core events. No item or recipient information.
function EBC.Record(event)
    if not EBC.storage then return end
    if event ~= "INITIALIZED" and event ~= "DEBUG_ON" and event ~= "DEBUG_OFF" then return end
    local log = EBC.storage.auditLog
    local stamp = GetTimeStamp()
    if type(stamp) ~= "number" then return end
    while #log >= EBC.auditLimit do table.remove(log, 1) end
    log[#log + 1] = {event = event, timestamp = stamp}
end

function EBC.Status()
    EBC.Print("Version " .. EBC.version .. " | API " .. tostring(GetAPIVersion()))
    if not EBC.initialized then
        EBC.Print("Storage unavailable: " .. tostring(EBC.initError or "NOT_INITIALIZED"))
    else
        EBC.Print("Storage schema " .. EBC.schemaVersion .. " | Debug " .. (EBC.storage.settings.debug and "ON" or "OFF"))
    end
    if EBC.controlledQA then
        EBC.Print("Controlled mail QA | " .. (EBC.Mail and EBC.Mail.QAState() or "DISARMED") .. " | 1 stack / 100 g or 7 stacks / 200 g, seller pays")
    else
        EBC.Print(EBC.mailEnabled and "Assisted mail enabled | Manual per-letter confirmation" or EBC.Text.disabled)
    end
end
