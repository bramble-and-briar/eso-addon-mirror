-- ==================================================================================================
-- Sharing measured map data with the author (opt-in "Share map data" setting)

-- Records maps whose results were sent: sentValues is mapId -> coefficient exactly as sent, so a map
-- measured again with a different value can be told apart from one already sent
local function MarkMapsSent(sentValues)
    local sent = MapRadar.accountData.worldScaleDataSent
    for mapId, coefficient in pairs(sentValues) do
        sent[mapId] = coefficient
    end
end

-- WorldScaleCalibrator.lua loads first
local IsMeasuredByPlayers = MapRadarWorldScale.IsMeasuredByPlayers
local NameUnknownMap = MapRadarWorldScale.NameUnknownMap

-- Maps listed in Autoscaled.lua ship a zone data value measured by players, so the results sent for
-- them have been merged and need no more tracking.
-- In a later release ZoneData.lua will hold this itself and Autoscaled.lua will be gone; the check
-- will then read zone data instead.
local function RemoveSentMapsMerged()
    local sent = MapRadar.accountData.worldScaleDataSent
    local removed = 0

    for mapId in pairs(sent) do
        if IsMeasuredByPlayers(mapId) then
            sent[mapId] = nil
            removed = removed + 1
        end
    end

    if removed > 0 then
        MapRadar.debug("[Sharing] Removed <<1>> sent maps now merged into zone data", removed)
    end
end

-- ==================================================================================================
-- Message format v1 (draft 0003): the fields packed with BitPacking.lua, then a 2-character checksum.
-- One field table drives both the encoder and the decoder, so they can't drift apart

local FORMAT_VERSION = 1

-- Keep in step with "## Version" in MapRadar.txt
local ADDON_VERSION = {major = 2, minor = 0, patch = 0}

-- {name, bits}, in the order written. 0 means "unknown" in every quality field
local HEADER_FIELDS = {
    {"format", 6},
    {"engine", 6}, -- calibrator version that measured the maps
    {"api", 12}, -- game API version when measured, minus 100000
    {"addonMajor", 4},
    {"addonMinor", 6},
    {"addonPatch", 6},
    {"contributor", 30}, -- hash of the account name
    {"mapCount", 8}
}

-- A field with onlyIf is written only when that earlier field is 1, so a map takes 64 bits, or 93 with a drift
local MAP_FIELDS = {
    {"mapId", 13},
    {"coefficient", 29}, -- x 10^10, rounded
    {"how", 3}, -- how it was calculated
    {"points", 7}, -- capped at 127
    {"coverage", 7}, -- percent
    {"mapType", 4}, -- MapTypes.lua, numbered as in the map data app (added 2026-10-31, before any v1 mail was sent)
    -- 1 when the value is over 0.5% from the game's own scale (worldScaleDataApiDrift), which then follows as a
    -- coefficient x 10^10 (added 2026-11-04, before any v1 mail was sent)
    {"apiDrift", 1, default = 0},
    {"apiScale", 29, onlyIf = "apiDrift"}
}

local MAX_MAP_ID = 2 ^ 13 - 1
local MAX_SCALED_COEFFICIENT = 2 ^ 29 - 1

-- Bits of a set of fields; with values, only the conditional fields that are written for them
local function SumBits(fields, values)
    local total = 0
    for _, field in ipairs(fields) do
        if field.onlyIf == nil or (values ~= nil and values[field.onlyIf] == 1) then
            total = total + field[2]
        end
    end
    return total
end

-- The game's mail body limit if it has one, otherwise the 700 characters assumed in draft 0003, less the 2 checksum
-- characters and the header. 64 maps fit in 700 characters, fewer when some carry a drift
local MAIL_BODY_LIMIT = MAIL_MAX_BODY_CHARACTERS or 700
local MAP_BITS_PER_MAIL = (MAIL_BODY_LIMIT - 2) * 6 - SumBits(HEADER_FIELDS)
local MAX_MAPS_PER_MAIL = 2 ^ 8 - 1
local MAPS_PER_MAIL = math.min(MAX_MAPS_PER_MAIL, math.floor(MAP_BITS_PER_MAIL / SumBits(MAP_FIELDS)))

-- Coefficients are sent as whole numbers x 10^10, the 10 decimals SavedVariables keep
local function ScaleCoefficient(coefficient)
    return math.floor(coefficient * 1e10 + 0.5)
end

-- 30-bit hash of the account name: the same on every character and PC, so a resend replaces earlier results
local function ContributorId(displayName)
    local hash = 0
    for i = 1, #displayName do
        hash = (hash * 31 + displayName:byte(i)) % 2 ^ 30
    end
    return hash
end

-- A missing value with a default (apiDrift) is written as the default
local function WriteFields(writer, fields, values)
    for _, field in ipairs(fields) do
        if field.onlyIf == nil or values[field.onlyIf] == 1 then
            local value = values[field[1]]
            if value == nil then
                value = field.default
            end
            writer:Write(value, field[2])
        end
    end
end

local function ReadFields(reader, fields)
    local values = {}
    for _, field in ipairs(fields) do
        if field.onlyIf == nil or values[field.onlyIf] == 1 then
            local value = reader:Read(field[2])
            if value == nil then
                return nil
            end
            values[field[1]] = value
        end
    end
    return values
end

-- header holds the HEADER_FIELDS values; mapCount is set here. maps is a list of MAP_FIELDS values
local function EncodeMessage(header, maps)
    header.mapCount = #maps

    local writer = MapRadarBitPacking.NewWriter()
    WriteFields(writer, HEADER_FIELDS, header)
    for _, map in ipairs(maps) do
        WriteFields(writer, MAP_FIELDS, map)
    end

    local text = writer:Finish()
    return text .. MapRadarBitPacking.Checksum(text)
end

-- Returns header, maps; nil when the checksum fails, the format is unknown or the message is cut off
local function DecodeMessage(message)
    local text, checksum = message:sub(1, -3), message:sub(-2)
    if #message < 3 or MapRadarBitPacking.Checksum(text) ~= checksum then
        return nil
    end

    local reader = MapRadarBitPacking.NewReader(text)
    local header = ReadFields(reader, HEADER_FIELDS)
    if header == nil or header.format ~= FORMAT_VERSION then
        return nil
    end

    local maps = {}
    for i = 1, header.mapCount do
        maps[i] = ReadFields(reader, MAP_FIELDS)
        if maps[i] == nil then
            return nil
        end
    end
    return header, maps
end

-- ==================================================================================================
-- Sending: at most one mail each time the player opens their mailbox, only with consent, with a chat line once it's
-- sent. A mail goes once it's full, or once results have waited a week, and only from the inbox list

-- The collector account on each megaserver; mail doesn't cross megaservers
local COLLECTORS = {
    ["EU Megaserver"] = "@awamani",
    ["NA Megaserver"] = "@awamani"
}

local MAIL_SUBJECT = "MapRadar map data"
local SEND_EVENT_NAMESPACE = "MapRadar_ShareSend"
local SEND_TIMEOUT_MS = 10000
-- After a send fails or gets no answer, the next try waits a day, with no chat line. The data isn't urgent, and a
-- full collector inbox (about 72 mails; the game doesn't queue mail) would otherwise fail at every opening
local RETRY_WAIT_SECONDS = 24 * 60 * 60
-- Full mails only, so small ones don't fill the collector's inbox. Results that can't fill a mail go after a week
-- anyway: a player who stops measuring, or the maps of an older engine or API version, which can't grow any more
local FULL_MAIL_WAIT_SECONDS = 7 * 24 * 60 * 60
-- A moment after the mailbox opens, so the mail screen has settled on its tab
local SEND_DELAY_MS = 1000

local hasTriedThisOpening = false
local openingNumber = 0 -- changes at every opening and closing, so a delayed send knows its opening is still on
local pendingSend = nil -- the mail in flight: {values = mapId -> coefficient, count, remaining, recipient}

-- The inbox list, not the compose screen. The game treats our mail like the player's own: once it's sent, the compose
-- screen is cleared, and "Send Mail" from the friends list or guild roster opens the mailbox right on it, with the
-- recipient filled in. Keyboard: the inbox and compose screens are scenes. Gamepad: tabs (fragments) of one scene
local function IsInboxShowing()
    if SCENE_MANAGER:IsShowing("mailInbox") then
        return true
    end
    return GAMEPAD_MAIL_INBOX_FRAGMENT ~= nil and SCENE_MANAGER:IsShowing("mailGamepad") and
        GAMEPAD_MAIL_INBOX_FRAGMENT:IsShowing()
end

-- A saved quality value as a field: 0 (unknown) when it is missing or doesn't fit
local function QualityField(value, max)
    if value == nil or value < 0 or value > max then
        return 0
    end
    return value
end

-- The game's own scale for a simulated value that drifts from it, as the scaled whole number; nil when there's no
-- drift entry or the scale doesn't fit the field
local function ScaledApiScale(drift)
    if drift == nil or drift.scale == nil then
        return nil
    end
    local scaled = ScaleCoefficient(drift.scale)
    if scaled < 1 or scaled > MAX_SCALED_COEFFICIENT then
        return nil
    end
    return scaled
end

-- Maps with a result not sent yet: the simulated value, otherwise the real calibration, with the quality
-- info saved for it, the map's type and its drift from the game's scale. Skips maps in Autoscaled.lua, maps already
-- sent with the same value, and values the format can't hold. Sorted by engine and API version, then map ID, so each
-- version's maps are together
local function CollectUnsentMaps()
    local accountData = MapRadar.accountData
    local sent = accountData.worldScaleDataSent
    local simulated = accountData.worldScaleDataSimulated
    local mapTypes = accountData.mapTypes or {}
    local drifts = accountData.worldScaleDataApiDrift or {}

    local values = {}
    for mapId, coefficient in pairs(accountData.worldScaleData) do
        values[mapId] = coefficient
    end
    for mapId, coefficient in pairs(simulated) do
        values[mapId] = coefficient
    end

    local maps = {}
    for mapId, coefficient in pairs(values) do
        local scaled = ScaleCoefficient(coefficient)
        local fits = mapId >= 1 and mapId <= MAX_MAP_ID and scaled >= 1 and scaled <= MAX_SCALED_COEFFICIENT
        -- Compared as whole numbers: a value read back from SavedVariables isn't the same double
        local isSent = sent[mapId] ~= nil and ScaleCoefficient(sent[mapId]) == scaled

        if fits and not isSent and not IsMeasuredByPlayers(mapId) then
            -- The info and the drift describe the simulated value; a real calibration sent in its place goes out as
            -- unknown, with no drift
            local isSimulated = simulated[mapId] ~= nil
            local info = isSimulated and accountData.worldScaleDataInfo[mapId] or {}
            local apiScale = isSimulated and ScaledApiScale(drifts[mapId]) or nil

            maps[#maps + 1] = {
                mapId = mapId,
                coefficient = scaled,
                how = QualityField(info.how, 2 ^ 3 - 1),
                points = math.min(info.points or 0, 2 ^ 7 - 1), -- 127 = "127 or more"
                coverage = math.min(info.coverage or 0, 100),
                -- Unknown (0) when the player hasn't been on the map since types were detected
                mapType = QualityField(mapTypes[mapId], 2 ^ 4 - 1),
                apiDrift = apiScale ~= nil and 1 or 0,
                apiScale = apiScale,
                engine = QualityField(info.engine, 2 ^ 6 - 1),
                api = QualityField(info.api and info.api - 100000, 2 ^ 12 - 1),
                value = coefficient
            }
        end
    end

    table.sort(
        maps,
        function(a, b)
            if a.engine ~= b.engine then
                return a.engine < b.engine
            end
            if a.api ~= b.api then
                return a.api < b.api
            end
            return a.mapId < b.mapId
        end
    )
    return maps
end

-- The first maps of a version's list that fit one mail, in order: as many as the bits allow (a map with a drift takes
-- more), at most 255. Second value: true when the mail is full, so no further map would fit
local function TakeMailBatch(group)
    local batch, bits = {}, 0
    for _, map in ipairs(group) do
        local mapBits = SumBits(MAP_FIELDS, map)
        if #batch >= MAX_MAPS_PER_MAIL or bits + mapBits > MAP_BITS_PER_MAIL then
            return batch, true
        end
        batch[#batch + 1] = map
        bits = bits + mapBits
    end
    -- Everything fit; full only if not even a map without a drift would fit any more
    return batch, #batch >= MAX_MAPS_PER_MAIL or bits + SumBits(MAP_FIELDS) > MAP_BITS_PER_MAIL
end

-- CollectUnsentMaps's list cut into one list per engine and API version, oldest first
local function SplitByVersion(maps)
    local groups = {}
    for _, map in ipairs(maps) do
        local group = groups[#groups]
        if group == nil or map.engine ~= group[1].engine or map.api ~= group[1].api then
            group = {}
            groups[#groups + 1] = group
        end
        group[#group + 1] = map
    end
    return groups
end

local SECONDS_PER_DAY = 24 * 60 * 60

-- A GetTimeStamp() time as the player's local date and time, "2026-11-23 18:59", for debug lines. The game has no
-- local date function (GetDateStringFromTimestamp doesn't say which zone, and has no time), so the zone comes from
-- the local and UTC times of day now, rounded to 15 minutes as every zone is (which also absorbs a second ticking
-- between the two calls), then taken between -10 and +13:45 hours. +14 reads like -10 (Hawaii), a day early
local function FormatLocalTime(timestamp)
    local offset = GetSecondsSinceMidnight() - GetTimeStamp() % SECONDS_PER_DAY
    offset = math.floor(offset / 900 + 0.5) * 900
    local min = -10 * 3600
    offset = (offset - min) % SECONDS_PER_DAY + min

    local localTime = timestamp + offset
    local days = math.floor(localTime / SECONDS_PER_DAY)
    local secondsOfDay = localTime - days * SECONDS_PER_DAY

    -- Days since 1970-01-01 to year, month and day (the proleptic Gregorian calendar, in 400-year eras from March)
    local z = days + 719468
    local era = math.floor(z / 146097)
    local dayOfEra = z - era * 146097
    local yearOfEra =
        math.floor(
        (dayOfEra - math.floor(dayOfEra / 1460) + math.floor(dayOfEra / 36524) - math.floor(dayOfEra / 146096)) / 365
    )
    local dayOfYear = dayOfEra - (365 * yearOfEra + math.floor(yearOfEra / 4) - math.floor(yearOfEra / 100))
    local monthFromMarch = math.floor((5 * dayOfYear + 2) / 153)
    local day = dayOfYear - math.floor((153 * monthFromMarch + 2) / 5) + 1
    local month = monthFromMarch < 10 and monthFromMarch + 3 or monthFromMarch - 9
    local year = yearOfEra + era * 400 + (month <= 2 and 1 or 0)

    return string.format(
        "%04d-%02d-%02d %02d:%02d",
        year,
        month,
        day,
        math.floor(secondsOfDay / 3600),
        math.floor(secondsOfDay % 3600 / 60)
    )
end

-- Account-wide, so other characters wait too. Only a send that went through shows a chat line; the reason
-- for one that didn't goes to /mr debug
local function WaitBeforeRetry(reasonText)
    MapRadar.accountData.shareRetryAfter = GetTimeStamp() + RETRY_WAIT_SECONDS
    MapRadar.debug("[Sharing] Map data mail not sent (<<1>>), trying again in a day", reasonText)
end

local function OnSendTimeout(send)
    if pendingSend == send then
        pendingSend = nil
        WaitBeforeRetry("no answer")
    end
end

-- The collector account for this megaserver and the player's account name; nil and "noCollector" or "isCollector"
-- when this account can't send
local function GetShareRecipient()
    local recipient = COLLECTORS[GetWorldName()]
    local displayName = GetDisplayName()
    if recipient == nil or displayName == nil or displayName == "" then
        return nil, "noCollector"
    end

    -- Mail can't be sent to your own account
    if recipient:lower() == displayName:lower() then
        return nil, "isCollector"
    end
    return recipient, displayName
end

local function SendMapData()
    local accountData = MapRadar.accountData
    if not accountData.shareCalibrationData then
        return
    end

    local recipient, displayName = GetShareRecipient()
    if recipient == nil then
        if displayName == "isCollector" then
            MapRadar.debug("[Sharing] Not sending: this is the collector account")
        else
            MapRadar.debug("[Sharing] No collector account for <<1>>", GetWorldName())
        end
        return
    end

    local retryAfter = accountData.shareRetryAfter
    if retryAfter ~= nil and GetTimeStamp() < retryAfter then
        MapRadar.debug(
            "[Sharing] Not sending: the last map data mail wasn't sent, waiting until <<1>>",
            FormatLocalTime(retryAfter)
        )
        return
    end

    local maps = CollectUnsentMaps()
    if #maps == 0 then
        accountData.shareWaitingSince = nil
        return
    end

    -- The header carries one engine and API version, so a mail never mixes them. A full mail goes from the first
    -- version with one, so an older version's leftovers never hold it back
    local groups = SplitByVersion(maps)
    local batch = nil
    for _, candidate in ipairs(groups) do
        local candidateBatch, isFull = TakeMailBatch(candidate)
        if isFull then
            batch = candidateBatch
            break
        end
    end

    -- No full mail: wait a week from the first opening that found results waiting, then send the oldest version's
    if batch == nil then
        local now = GetTimeStamp()
        accountData.shareWaitingSince = accountData.shareWaitingSince or now
        local sendAt = accountData.shareWaitingSince + FULL_MAIL_WAIT_SECONDS
        if now < sendAt then
            MapRadar.debug(
                "[Sharing] Not sending: <<1>> map results waiting for a full mail of <<2>>, or until <<3>>",
                #maps,
                MAPS_PER_MAIL,
                FormatLocalTime(sendAt)
            )
            return
        end
        batch = TakeMailBatch(groups[1])
    end

    -- A mail is due. Only from the inbox, so the player's own mail isn't cleared; otherwise the next opening tries
    if not IsInboxShowing() then
        MapRadar.debug("[Sharing] Not sending: the inbox isn't on screen, trying at the next opening")
        return
    end

    local values = {}
    for _, map in ipairs(batch) do
        values[map.mapId] = map.value
    end
    local first = batch[1]

    local header = {
        format = FORMAT_VERSION,
        engine = first.engine,
        api = first.api,
        addonMajor = ADDON_VERSION.major,
        addonMinor = ADDON_VERSION.minor,
        addonPatch = ADDON_VERSION.patch,
        contributor = ContributorId(displayName)
    }

    local send = {values = values, count = #batch, remaining = #maps - #batch, recipient = recipient}
    pendingSend = send
    SendMail(recipient, MAIL_SUBJECT, EncodeMessage(header, batch))
    zo_callLater(
        function()
            OnSendTimeout(send)
        end,
        SEND_TIMEOUT_MS
    )
end

-- Once per opening, a moment after it, if the mailbox is still open by then
local function OnMailboxOpened()
    if hasTriedThisOpening or pendingSend ~= nil or not MapRadar.accountData.shareCalibrationData then
        return
    end
    hasTriedThisOpening = true

    openingNumber = openingNumber + 1
    local opening = openingNumber
    zo_callLater(
        function()
            if opening == openingNumber and pendingSend == nil then
                SendMapData()
            end
        end,
        SEND_DELAY_MS
    )
end

local function OnMailboxClosed()
    hasTriedThisOpening = false
    openingNumber = openingNumber + 1
end

local function OnMailSent()
    -- Nothing of ours in flight: it's the player's own mail
    if pendingSend == nil then
        return
    end

    local send = pendingSend
    pendingSend = nil
    MarkMapsSent(send.values)
    MapRadar.accountData.shareRetryAfter = nil
    -- What's left waits a week from now, unless it fills a mail first
    MapRadar.accountData.shareWaitingSince = send.remaining > 0 and GetTimeStamp() or nil

    local line =
        string.format(
        "MapRadar: shared %d map %s with %s",
        send.count,
        send.count == 1 and "result" or "results",
        send.recipient
    )
    if send.remaining > 0 then
        line = line .. string.format(", %d more later", send.remaining)
    end
    d(line)
end

local function OnMailSendFailed(_, reason)
    if pendingSend == nil then
        return
    end
    pendingSend = nil

    local reasonText = GetString("SI_SENDMAILRESULT", reason)
    if reasonText == nil or reasonText == "" then
        reasonText = tostring(reason)
    end
    WaitBeforeRetry(reasonText)
end

-- ==================================================================================================
-- Developer mode (collector account, /mr devmode): on mailbox open, save the packed body of every map data
-- mail not saved yet, for the import outside the game, and delete the ones already on disk. An inbox holds
-- about 72 mails and mail to a full inbox fails, so saved mails have to go. Saved variables only reach disk
-- on reload or logout, so only mails saved before this session are deleted; one saved now waits for a reload.
-- A saved body is decoded only to name the maps zone data has no value for; the import decodes the values

local RECEIVE_EVENT_NAMESPACE = "MapRadar_ShareReceive"
local REQUEST_TIMEOUT_MS = 5000

local isMailboxOpen = false
local mailQueue = {} -- mails to read or delete, in inbox order: {mailId, key, sender, isDelete}
local queuedKeys = {} -- key -> true for every mail queued this opening, so none is handled twice
local mailInFlight = nil -- waiting for EVENT_MAIL_READABLE, or EVENT_MAIL_REMOVED when isDelete
local savedCount = 0 -- mails saved since the last chat line
local deletedCount = 0 -- mails deleted since the last chat line
local savedOnDisk = {} -- key -> true for mails already saved when the game loaded

local function RememberMailsOnDisk()
    for key in pairs(MapRadar.accountData.receivedMapData or {}) do
        savedOnDisk[key] = true
    end
end

local function IsMailSaved(key)
    local received = MapRadar.accountData.receivedMapData
    return received ~= nil and received[key] ~= nil
end

local function QueueMapDataMails()
    local mailId = GetNextMailId(nil)
    while mailId ~= nil do
        local key = Id64ToString(mailId)
        local sender, _, subject, _, _, _, _, _, numAttachments, attachedMoney = GetMailItemInfo(mailId)

        if subject == MAIL_SUBJECT and not queuedKeys[key] then
            if not IsMailSaved(key) then
                queuedKeys[key] = true
                mailQueue[#mailQueue + 1] = {mailId = mailId, key = key, sender = sender}
            elseif savedOnDisk[key] and numAttachments == 0 and attachedMoney == 0 and not IsMailReturnable(mailId) then
                -- Only plain text, as players send: the game's inbox doesn't delete anything else without asking
                queuedKeys[key] = true
                mailQueue[#mailQueue + 1] = {mailId = mailId, key = key, sender = sender, isDelete = true}
            end
        end
        mailId = GetNextMailId(mailId)
    end
end

local function ReportMails()
    if savedCount > 0 then
        d(string.format("MapRadar: saved %d map data %s", savedCount, savedCount == 1 and "mail" or "mails"))
    end
    if deletedCount > 0 then
        d(
            string.format(
                "MapRadar: deleted %d map data %s saved earlier",
                deletedCount,
                deletedCount == 1 and "mail" or "mails"
            )
        )
    end
    savedCount, deletedCount = 0, 0
end

local ProcessNextMail

-- No answer in time: the mail stays as it is until the next opening, and the queue moves on
local function OnRequestTimeout(mail)
    if mailInFlight == mail then
        mailInFlight = nil
        MapRadar.debug(
            "[Sharing] No answer <<1>> mail <<2>> from <<3>>",
            mail.isDelete and "deleting" or "reading",
            mail.key,
            mail.sender
        )
        ProcessNextMail()
    end
end

-- One mail at a time: RequestReadMail then EVENT_MAIL_READABLE, or DeleteMail then EVENT_MAIL_REMOVED (the server
-- takes one delete at a time). The chat lines follow once the queue is empty
ProcessNextMail = function()
    while mailInFlight == nil do
        local mail = table.remove(mailQueue, 1)
        if mail == nil then
            ReportMails()
            return
        end

        mailInFlight = mail
        if mail.isDelete then
            -- One argument, as in the API 101051 doc and both of the game's inboxes (an older source passed true too)
            DeleteMail(mail.mailId)
        else
            local result = RequestReadMail(mail.mailId)
            local isRefused =
                result == REQUEST_READ_MAIL_RESULT_NOT_IN_MAIL_INTERACTION or
                result == REQUEST_READ_MAIL_RESULT_NO_SUCH_MAIL
            if isRefused then
                -- Refused, so no readable event follows: left unsaved for the next opening
                MapRadar.debug("[Sharing] Can't read mail <<1>> from <<2>> (<<3>>)", mail.key, mail.sender, result)
                mailInFlight = nil
            end
        end

        -- Not already answered inside the call, as a cached mail might be
        if mailInFlight == mail then
            zo_callLater(
                function()
                    OnRequestTimeout(mail)
                end,
                REQUEST_TIMEOUT_MS
            )
        end
    end
end

local function OnMailRemoved(_, mailId)
    -- Also fires for mails the player deletes in the inbox
    if mailInFlight == nil or not mailInFlight.isDelete or Id64ToString(mailId) ~= mailInFlight.key then
        return
    end

    mailInFlight = nil
    deletedCount = deletedCount + 1
    ProcessNextMail()
end

-- Names, in this client's language, of the maps in a received mail that zone data has no value for, saved in
-- unknownMapNames for the import. GetMapNameById knows every map, wherever the collector is. A mail that doesn't
-- decode names nothing; its body is saved all the same
local function NameReceivedMaps(mail, body)
    local _, maps = DecodeMessage(body)
    if maps == nil then
        MapRadar.debug("[Sharing] Mail <<1>> from <<2>> doesn't decode, its maps aren't named", mail.key, mail.sender)
        return
    end

    for _, map in ipairs(maps) do
        local name = NameUnknownMap(map.mapId)
        if name ~= nil then
            MapRadar.debug("[Sharing] New map <<1>> <<2>> in mail from <<3>>", map.mapId, name, mail.sender)
        end
    end
end

local function OnMailReadable(_, mailId)
    -- Also fires for mails the player opens in the inbox
    if mailInFlight == nil or mailInFlight.isDelete or Id64ToString(mailId) ~= mailInFlight.key then
        return
    end

    local mail = mailInFlight
    mailInFlight = nil

    local body = ReadMail(mailId)
    if body ~= nil and body ~= "" then
        local accountData = MapRadar.accountData
        -- Created with the first mail, so players who never receive any don't get an empty table
        if accountData.receivedMapData == nil then
            accountData.receivedMapData = {}
        end
        accountData.receivedMapData[mail.key] = {sender = mail.sender, body = body, saved = GetTimeStamp()}
        savedCount = savedCount + 1
        NameReceivedMaps(mail, body)
    else
        MapRadar.debug("[Sharing] Mail <<1>> from <<2>> has no text, not saved", mail.key, mail.sender)
    end

    ProcessNextMail()
end

local function CollectMapDataMails()
    if not MapRadar.accountData.developerMode then
        return
    end
    QueueMapDataMails()
    ProcessNextMail()
end

local function OnMailboxOpenedForReading()
    isMailboxOpen = true
    CollectMapDataMails()
end

-- Mails can arrive after the open event. Mail can't be read with the mailbox closed
local function OnInboxUpdate()
    if isMailboxOpen then
        CollectMapDataMails()
    end
end

local function OnMailboxClosedForReading()
    isMailboxOpen = false
    mailQueue, queuedKeys, mailInFlight = {}, {}, nil
    ReportMails()
end

-- The map data app only reads the saved variables, so receivedMapData would grow forever. After an import, the app
-- shows "/mr flush <time>" with the newest saved time it read; mails saved up to then go. Mails saved this
-- session aren't on disk yet, so the app can't have read them: they always stay. A cleared mail still in the inbox is
-- saved again at the next opening, which the import's key on the mail ID makes harmless

local FLUSH_USAGE = "MapRadar: /mr flush <time>, with the time the map data app shows after an import"

local function MailsWord(count)
    return count == 1 and "mail" or "mails"
end

-- /mr flush
local function ReportReceivedMapData()
    local total, onDisk, newestOnDisk = 0, 0, nil
    for key, entry in pairs(MapRadar.accountData.receivedMapData or {}) do
        total = total + 1
        if savedOnDisk[key] then
            onDisk = onDisk + 1
            if entry.saved ~= nil and (newestOnDisk == nil or entry.saved > newestOnDisk) then
                newestOnDisk = entry.saved
            end
        end
    end

    local line = string.format("MapRadar: %d map data %s saved, %d on disk", total, MailsWord(total), onDisk)
    if newestOnDisk ~= nil then
        line = line .. string.format(", the newest saved at %.0f", newestOnDisk)
    end
    d(line)
    d(FLUSH_USAGE)
end

-- /mr flush <time>
local function ClearReceivedMapData(upTo)
    local accountData = MapRadar.accountData
    local received = accountData.receivedMapData
    local cleared, left = 0, 0

    for key, entry in pairs(received or {}) do
        if savedOnDisk[key] and entry.saved ~= nil and entry.saved <= upTo then
            received[key] = nil
            cleared = cleared + 1
        else
            left = left + 1
        end
    end
    -- Gone with the last entry, as before the first mail
    if left == 0 then
        accountData.receivedMapData = nil
    end

    -- %.0f, not %d: the game's %d is 32-bit, and a mistyped time can be longer
    d(string.format("MapRadar: cleared %d map data %s saved up to %.0f, %d left", cleared, MailsWord(cleared), upTo, left))
end

-- ==================================================================================================
-- Asking the player once whether to share (popup 2 seconds after a loading screen)

local SHARE_ASK_DIALOG = "MAPRADAR_SHARE_ASK"
local SHARE_ASK_EVENT_NAMESPACE = "MapRadar_ShareAsk"
local SHARE_ASK_DELAY_MS = 2000

local isAskScheduled = false
local isAskShown = false

-- Any answer, including closing the dialog without one, means the player was asked and is never asked again
local function RecordShareAnswer(share)
    MapRadar.accountData.shareCalibrationData = share
    MapRadar.accountData.shareAsked = true
    EVENT_MANAGER:UnregisterForEvent(SHARE_ASK_EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED)
end

-- No popups mid-fight or in group content: not in combat, a dungeon or trial, Cyrodiil, Imperial City
-- or a battleground
local function IsSafeToAsk()
    -- On the plain HUD only (the base scene, hud or hudui): not over a menu, and in gamepad mode a dialog asked for
    -- while a scene isn't fully shown is closed at once as "no choice" (ZO_Dialogs_ShowGamepadDialog)
    if not SCENE_MANAGER:IsShowingBaseScene() then
        return false
    end
    local busy =
        IsUnitInCombat("player") or IsUnitInDungeon("player") or IsPlayerInRaid() or IsPlayerInAvAWorld() or
        IsActiveWorldBattleground()
    return not busy
end

local function AskToShare()
    isAskScheduled = false

    local accountData = MapRadar.accountData
    if accountData.shareAsked or isAskShown then
        return
    end

    -- Turned on by the player already (settings or /mr share), which answers the question
    if accountData.shareCalibrationData then
        RecordShareAnswer(true)
        return
    end

    -- Not a good moment: try again after the next loading screen
    if not IsSafeToAsk() then
        return
    end

    isAskShown = true
    ZO_Dialogs_ShowPlatformDialog(SHARE_ASK_DIALOG)
end

local function OnPlayerActivated()
    if not isAskScheduled and not MapRadar.accountData.shareAsked then
        isAskScheduled = true
        zo_callLater(AskToShare, SHARE_ASK_DELAY_MS)
    end
end

ZO_Dialogs_RegisterCustomDialog(
    SHARE_ASK_DIALOG,
    {
        -- Without it the dialog doesn't show in gamepad mode
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.BASIC},
        canQueue = true,
        title = {text = "Help improve MapRadar?"},
        mainText = {
            text = "Hello, and thank you for using MapRadar!\n\nThis version adds automatic scaling for maps that are missing data. At first it measures all maps, to double-check the results.\n\nWould you like to help by sharing them?\n\nIf you agree, your results, once collected, will be sent periodically to the author by in-game mail when you open your mailbox. You can turn this off any time with /mr share or in the options.\n\nThanks in advance!"
        },
        buttons = {
            {
                text = "Agree to share",
                keybind = "DIALOG_PRIMARY",
                callback = function()
                    RecordShareAnswer(true)
                end
            },
            {
                text = "No thanks",
                keybind = "DIALOG_NEGATIVE",
                callback = function()
                    RecordShareAnswer(false)
                end
            }
        },
        -- Closed without a button: counts as asked, with sharing off. Skipped once a button answered,
        -- in case the game calls this on every close
        noChoiceCallback = function(dialog)
            -- Never shown: the gamepad path passes this info table instead of the dialog control when the scene
            -- isn't fully shown. Not an answer, so ask again after the next loading screen
            if dialog == ESO_Dialogs[SHARE_ASK_DIALOG] then
                isAskShown = false
                return
            end
            if not MapRadar.accountData.shareAsked then
                RecordShareAnswer(false)
            end
        end
    }
)

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarInitialized",
    function()
        -- Results already sent: mapId -> coefficient as sent
        if MapRadar.accountData.worldScaleDataSent == nil then
            MapRadar.accountData.worldScaleDataSent = {}
        end

        RemoveSentMapsMerged()
        RememberMailsOnDisk()

        EVENT_MANAGER:RegisterForEvent(SEND_EVENT_NAMESPACE, EVENT_MAIL_OPEN_MAILBOX, OnMailboxOpened)
        EVENT_MANAGER:RegisterForEvent(SEND_EVENT_NAMESPACE, EVENT_MAIL_CLOSE_MAILBOX, OnMailboxClosed)
        EVENT_MANAGER:RegisterForEvent(SEND_EVENT_NAMESPACE, EVENT_MAIL_SEND_SUCCESS, OnMailSent)
        EVENT_MANAGER:RegisterForEvent(SEND_EVENT_NAMESPACE, EVENT_MAIL_SEND_FAILED, OnMailSendFailed)

        -- Always registered, so /mr devmode works without a reload; the handlers check the setting
        EVENT_MANAGER:RegisterForEvent(RECEIVE_EVENT_NAMESPACE, EVENT_MAIL_OPEN_MAILBOX, OnMailboxOpenedForReading)
        EVENT_MANAGER:RegisterForEvent(RECEIVE_EVENT_NAMESPACE, EVENT_MAIL_INBOX_UPDATE, OnInboxUpdate)
        EVENT_MANAGER:RegisterForEvent(RECEIVE_EVENT_NAMESPACE, EVENT_MAIL_READABLE, OnMailReadable)
        EVENT_MANAGER:RegisterForEvent(RECEIVE_EVENT_NAMESPACE, EVENT_MAIL_REMOVED, OnMailRemoved)
        EVENT_MANAGER:RegisterForEvent(RECEIVE_EVENT_NAMESPACE, EVENT_MAIL_CLOSE_MAILBOX, OnMailboxClosedForReading)

        if not MapRadar.accountData.shareAsked then
            EVENT_MANAGER:RegisterForEvent(SHARE_ASK_EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
        end
    end
)

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarSlashCommand",
    function(args)
        -- For testing the popup: back to "never asked" with sharing off (sharing on would skip the question),
        -- then reload so it shows again a few seconds after the loading screen
        if args == "resetask" then
            MapRadar.accountData.shareAsked = false
            MapRadar.accountData.shareCalibrationData = false
            ReloadUI("ingame")
        end

        -- For testers (not in the README): the next mailbox opening sends what's unsent now, without waiting for a full
        -- mail, a week, or a day after a failed send. Every other condition still holds (consent, collector, the inbox
        -- list on screen), and afterwards the normal rule applies again
        if args == "sharenow" then
            local accountData = MapRadar.accountData
            local recipient, reason = GetShareRecipient()
            local waiting = recipient ~= nil and #CollectUnsentMaps() or 0

            if not accountData.shareCalibrationData then
                d("MapRadar: turn on map data sharing first (/mr share)")
            elseif reason == "noCollector" then
                d("MapRadar: map data is only shared on the EU and NA megaservers")
            elseif reason == "isCollector" then
                d("MapRadar: this is the collector account, it doesn't send map data")
            elseif waiting == 0 then
                d("MapRadar: no map results to send yet")
            else
                accountData.shareWaitingSince = GetTimeStamp() - FULL_MAIL_WAIT_SECONDS
                accountData.shareRetryAfter = nil
                d(
                    string.format(
                        "MapRadar: %d map %s waiting, sent the next time you open your mailbox (up to %d per mail)",
                        waiting,
                        waiting == 1 and "result" or "results",
                        MAPS_PER_MAIL
                    )
                )
            end
        end

        -- /mr flush: what's saved; /mr flush <time>: clear what the import has read
        if args == "flush" then
            ReportReceivedMapData()
        end
        local flushArgs = type(args) == "string" and args:match("^flush%s+(.-)%s*$") or nil
        if flushArgs ~= nil then
            local upTo = tonumber(flushArgs)
            if upTo == nil then
                d(FLUSH_USAGE)
            else
                ClearReceivedMapData(upTo)
            end
        end
    end
)

MapRadarDataSharing = {
    MarkMapsSent = MarkMapsSent,
    -- For tests, an in-game check and the import side
    Encode = EncodeMessage,
    Decode = DecodeMessage,
    ContributorId = ContributorId
}
