local lib = LibTimsUtilities
lib.Messages = {}
local registrations = {}
local BURST_RESET_MS = 3000
local lastMessageTime, spamCount, lastSentText, lastSentTimeMS = 0, 0, "", 0
local capturedMessages, captureClockMs, savedLimiterState

local function Registration(token)
    local registration = registrations[token]
    assert(registration ~= nil, "Invalid LibTimsUtilities registration token")
    return registration
end

local function IsDebug(registration)
    local enabled = registration.debugGetter()
    assert(type(enabled) == "boolean", "Debug getter must return a boolean")
    return enabled
end

function lib.RegisterAddon(friendlyName, debugGetter)
    assert(type(friendlyName) == "string" and friendlyName:match("%S"), "A non-empty friendly name is required")
    assert(type(debugGetter) == "function", "A debug getter is required")
    local token = {}
    registrations[token] = { name = friendlyName, debugGetter = debugGetter, rateLimitHits = 0 }
    return token
end

function lib.DisplayName(token)
    return Registration(token).name
end

function lib.Messages.GetRateLimitHitCount(token)
    return Registration(token).rateLimitHits
end

local function ShowCSA(message, category)
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(category, SOUNDS.NONE)
    params:SetText(message)
    params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
    params:MarkSuppressIconFrame()
    CENTER_SCREEN_ANNOUNCE:DisplayMessage(params)
end

function lib.Messages.ShowAlertLarge(message)
    ShowCSA(message, CSA_CATEGORY_LARGE_TEXT)
end

function lib.Messages.ShowAlertMedium(message)
    ShowCSA(message, CSA_CATEGORY_MAJOR_TEXT)
end

function lib.Messages.ShowAlertSmall(message)
    ShowCSA(message, CSA_CATEGORY_SMALL_TEXT)
end

function lib.Messages.BeginMessageCapture(clockMs)
    assert(clockMs == nil or type(clockMs) == "function", "Capture clock must be a function or nil")
    capturedMessages = {}
    captureClockMs = clockMs
    savedLimiterState = { lastMessageTime, spamCount, lastSentText, lastSentTimeMS }
    lastMessageTime, spamCount, lastSentText, lastSentTimeMS = -math.huge, 0, "", -math.huge
end

function lib.Messages.EndMessageCapture()
    local messages = capturedMessages or {}
    if savedLimiterState then
        lastMessageTime, spamCount, lastSentText, lastSentTimeMS = unpack(savedLimiterState)
    end
    capturedMessages, captureClockMs, savedLimiterState = nil, nil, nil
    return messages
end

local function SendMessageNow(registration, chatMessage, hudAlert, colorPrefix)
    if capturedMessages then
        table.insert(capturedMessages, { chat = chatMessage, hud = hudAlert })
        return
    end
    if chatMessage then d(colorPrefix .. registration.name .. ": |r" .. chatMessage) end
    if hudAlert then lib.Messages.ShowAlertSmall(colorPrefix .. hudAlert .. "|r") end
end

local function HandleSpamAndSend(registration, message, alert, colorPrefix, restrictDestinations)
    local nowMS
    if captureClockMs then nowMS = captureClockMs() else nowMS = GetGameTimeMilliseconds() end
    local now = nowMS / 1000
    local textKey = message or alert or ""
    if restrictDestinations then textKey = tostring(message) .. "\001" .. tostring(alert) end

    if textKey == lastSentText and nowMS - lastSentTimeMS < 500 then
        if capturedMessages then
            table.insert(capturedMessages, { chat = message, hud = alert, suppressed = true })
            return
        end
        if IsDebug(registration) then
            local flaggedMessage = message and ("[DUPLICATE BLOCKED] " .. message) or nil
            local flaggedAlert = alert and ("[DUP] " .. alert) or nil
            SendMessageNow(registration, flaggedMessage, flaggedAlert, "|cFF9800")
        else
            if restrictDestinations and not message then return end
            d(string.format("|c888888[%s Dupe Suppressed]:|r %s", registration.name, tostring(message or alert)))
        end
        return
    end

    lastSentText, lastSentTimeMS = textKey, nowMS
    local isSpamming = now - lastMessageTime < BURST_RESET_MS / 1000
    lastMessageTime = now
    if not isSpamming then spamCount = 1 else spamCount = spamCount + 1 end
    if spamCount >= 6 and not capturedMessages then
        registration.rateLimitHits = registration.rateLimitHits + 1
    end
    if spamCount < 6 then
        SendMessageNow(registration, message, alert, colorPrefix)
    elseif spamCount == 6 then
        if restrictDestinations then
            SendMessageNow(registration, message, alert and (message and "...check chat for more!" or alert) or nil, colorPrefix)
        else
            SendMessageNow(registration, message, "...check chat for more!", colorPrefix)
        end
    elseif restrictDestinations then
        if message then SendMessageNow(registration, message, nil, colorPrefix) end
    else
        local chatText = message or alert
        if chatText then SendMessageNow(registration, chatText, nil, colorPrefix) end
    end
end

function lib.Messages.DebugMessage(token, message, alert)
    local registration = Registration(token)
    if IsDebug(registration) then
        if message then d("|c4FC3F7" .. registration.name .. " (DEBUG):|r " .. tostring(message)) end
        if alert then lib.Messages.ShowAlertSmall("|cff0000(DEBUG)|cFFFFFF" .. alert .. "|r") end
    end
end

function lib.Messages.UserMessage(token, message, alert)
    HandleSpamAndSend(Registration(token), message, alert, "|cFFFFFF")
end

function lib.Messages.UserError(token, message, alert)
    HandleSpamAndSend(Registration(token), message, alert, "|cFF5252")
end

function lib.Messages.UserWarning(token, message, alert, restrictDestinations)
    HandleSpamAndSend(Registration(token), message, alert, "|cFFEB3B", restrictDestinations)
end
