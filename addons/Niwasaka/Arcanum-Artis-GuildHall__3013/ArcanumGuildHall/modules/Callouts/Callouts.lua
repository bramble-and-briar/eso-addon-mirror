local ArcanumGuildHall = _G["ArcanumGuildHall"]
local res = ArcanumGuildHallMediaRes

local CALLOUT_PROTOCOL_ID = 170
local CALLOUT_PROTOCOL_NAME = "ArcanumArtisCallouts"
local GROUPS_PROTOCOL_ID = 171
local GROUPS_PROTOCOL_NAME = "ArcanumArtisGroups"
local CALLOUT_SLOT_MIN = 3
local CALLOUT_SLOT_MAX = 9
local CALLOUT_TEXT_MAX = 15
local COUNTDOWN_TICK_FROM = 5
local SOUND_TICK = "COUNTDOWN_TICK"
local COUNTDOWN_MIN = 3
local COUNTDOWN_MAX = 30
local PAUSE_MIN_MINUTES = 1
local PAUSE_MAX_MINUTES = 10
local DURATION_MAX = PAUSE_MAX_MINUTES * 60
local WHEEL_SCALE_MIN = 80
local WHEEL_SCALE_MAX = 200
local WHEEL_SCALE_STEP = 10
local WHEEL_SIZE = 300
local WHEEL_BG_SIZE = 512

local MODE_CALLOUT = 0
local MODE_PAUSE = 1
local MODE_ABORT = 2

local CALLOUT_NOTE_KEYWORD = "|cAARAID|r"
local CONSENT_DIALOG = "ARCANUM_GUILD_HALL_CALLOUT_CONSENT"
local EXPORT_DIALOG = "ARCANUM_GUILD_HALL_CALLOUT_EXPORT"
local IMPORT_DIALOG = "ARCANUM_GUILD_HALL_CALLOUT_IMPORT"
local EXPORT_PREFIX = "AAC2"
local EXPORT_MAX_CHARS = 2000
local WHEEL_ACTION_LAYER = "ArcanumCalloutWheel"
local WHEEL_CONTROL_COLOR = 7

local GROUP_COUNT_MIN = 2
local GROUP_COUNT_MAX = 4
local MEMBER_ROW_HEIGHT = 26
local MEMBER_ROW_MAX = 12

local CALLOUT_COLORS = {
    { hex = "FFD700", key = "CALLOUT_COLOR_GOLD" },
    { hex = "FF4040", key = "CALLOUT_COLOR_RED" },
    { hex = "40C0F0", key = "CALLOUT_COLOR_BLUE" },
    { hex = "40E060", key = "CALLOUT_COLOR_GREEN" },
    { hex = "FF9020", key = "CALLOUT_COLOR_ORANGE" },
    { hex = "C080FF", key = "CALLOUT_COLOR_PURPLE" },
    { hex = "FFFFFF", key = "CALLOUT_COLOR_WHITE" },
    { hex = "FF60C0", key = "CALLOUT_COLOR_PINK" },
}

local OVERLAY_HEADER_HEIGHT = 36
local OVERLAY_ROW_HEIGHT = 21
local OVERLAY_GROUP_GAP = 8
local SLOT_HEIGHT = 30
local SLOTS_BG_PADDING = 72
local PANEL_BASE_HEIGHT = 432
local GROUPS_BG_PADDING = 142
local GROUPS_PANEL_BASE = 128

local STACK_UPDATE_NAME = "ArcanumCalloutStack"
local STACK_UPDATE_MS = 100
local CALLOUT_STACK_MAX = 5
local CALLOUT_LINE_MAX = 6

local groupTagFragment = ZO_HUDFadeSceneFragment:New(ArcanumCalloutGroupTag, nil, 0)
local overlayFragment = ZO_HUDFadeSceneFragment:New(ArcanumCalloutOverlay, nil, 0)
local panelFragment = ZO_HUDFadeSceneFragment:New(ArcanumCalloutPanel, nil, 0)
local calloutProtocol
local groupsProtocol
local myGroup = 0
local calloutStack = {}
local calloutLines = {}
local stackRunning = false
local panel
local groupMembers = {}
local groupByName = {}
local groupOrder = {}
local frameTags = {}
local wheel
local wheelEntries = {}
local wheelSetupIndex = 0
local wheelIndex
local panelTab = "callouts"

local function isGroupsTabVisible()
    return not ArcanumCalloutPanel:IsHidden() and panelTab == "groups"
end

local function refreshGroupsIfVisible()
    ArcanumGuildHall:RefreshGroupFrames()

    if isGroupsTabVisible() then
        ArcanumGuildHall:RefreshCalloutPanel()
    end
end

local function requestGroupRefresh()
    ArcanumGuildHall.Debounce("ArcanumCalloutGroupRefresh", 500, refreshGroupsIfVisible)
end

local function saveAssignment()
    ArcanumGuildHall.db.calloutGroupAssignment = groupByName
    ArcanumGuildHall.db.calloutGroupOrder = groupOrder
end

local function getActiveProfile()
    local db = ArcanumGuildHall.db
    return db.calloutProfiles[db.calloutActiveProfile]
end

local function getColorMarkup(colorIndex)
    return "|c" .. CALLOUT_COLORS[colorIndex].hex
end

local function getTargetText(target)
    if target == 0 then
        return ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_TARGET_ALL")
    end

    return zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_TARGET_GROUP"), target)
end

local function applySwatchColor(swatch, colorIndex)
    swatch:SetCenterColor(ArcanumGuildHall:ConvHexToRGB(getColorMarkup(colorIndex)))
end

local function hasCalloutNote(displayName)
    local memberIndex = GetGuildMemberIndexFromDisplayName(ArcanumGuildHall.guildId, displayName)
    if not memberIndex then
        return false
    end

    local _, memberNote = GetGuildMemberInfo(ArcanumGuildHall.guildId, memberIndex)
    if not memberNote or memberNote == "" then
        return false
    end

    return PlainStringFind(memberNote, CALLOUT_NOTE_KEYWORD)
end

local function countGroupMembers()
    local size = GetGroupSize()
    if size <= 1 then
        return 0
    end

    return size - 1
end

local function playCalloutSound(soundName)
    if ArcanumGuildHall.db.calloutPlaySound then
        PlaySound(SOUNDS[soundName or ArcanumGuildHall.db.calloutAlertSound])
    end
end

local function formatRemaining(seconds)
    if seconds < 60 then
        return string.format("%d", seconds)
    end

    return string.format("%d:%02d", zo_floor(seconds / 60), seconds % 60)
end

local function applyCalloutFont(line, scale)
    line:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick",
            zo_round(ArcanumGuildHall.db.calloutFontSize * scale)))
end

local function refreshCalloutStack()
    local db = ArcanumGuildHall.db
    local offsetY = 0
    local lineIndex = 0

    local function drawLine(text, colorMarkup, scale)
        lineIndex = lineIndex + 1

        local line = calloutLines[lineIndex]
        if not line then
            return
        end

        local lineHeight = zo_round(db.calloutFontSize * scale * 1.2)

        applyCalloutFont(line, scale)
        line:SetText(colorMarkup .. text .. "|r")
        line:SetDimensions(900, lineHeight)
        line:ClearAnchors()
        line:SetAnchor(TOP, ArcanumCallout, TOP, 0, offsetY)
        line:SetHidden(false)

        offsetY = offsetY + lineHeight
    end

    for index = 1, #calloutStack do
        local entry = calloutStack[index]
        local scale = index == 1 and 1 or 0.7
        local colorMarkup = entry.colorMarkup or getColorMarkup(entry.colorIndex)

        if entry.title then
            drawLine(entry.title, colorMarkup, scale * 0.6)
        end

        drawLine(entry.text, colorMarkup, scale)
    end

    for i = lineIndex + 1, #calloutLines do
        calloutLines[i]:SetHidden(true)
    end
end

local function stopStackTimer()
    EVENT_MANAGER:UnregisterForUpdate(STACK_UPDATE_NAME)
    stackRunning = false
end

local function startStackTimer()
    if stackRunning then
        return
    end

    stackRunning = true

    EVENT_MANAGER:RegisterForUpdate(STACK_UPDATE_NAME, STACK_UPDATE_MS, function()
        local now = GetGameTimeMilliseconds()
        local changed = false
        local finished = {}

        for index = #calloutStack, 1, -1 do
            local entry = calloutStack[index]

            if entry.timer then
                local remaining = zo_ceil((entry.endTime - now) / 1000)

                if remaining <= 0 then
                    table.remove(calloutStack, index)
                    finished[#finished + 1] = entry
                    changed = true
                elseif remaining ~= entry.shown then
                    entry.shown = remaining
                    entry.text = formatRemaining(remaining)
                    changed = true

                    if not entry.silent and remaining <= COUNTDOWN_TICK_FROM then
                        playCalloutSound(SOUND_TICK)
                    end
                end
            elseif now >= entry.endTime then
                table.remove(calloutStack, index)
                changed = true
            end
        end

        for _, entry in ipairs(finished) do
            if entry.silent then
                ArcanumGuildHall:ShowCallout(entry.finalText, entry.colorIndex, false)
            else
                ArcanumGuildHall:ShowCallout(entry.finalText, entry.colorIndex, ArcanumGuildHall.db.calloutCountdownSound)
            end
        end

        if changed then
            refreshCalloutStack()
        end

        if #calloutStack == 0 then
            stopStackTimer()
        end
    end)
end

local function pushCalloutEntry(entry)
    table.insert(calloutStack, 1, entry)

    while #calloutStack > CALLOUT_STACK_MAX do
        table.remove(calloutStack)
    end

    refreshCalloutStack()
    startStackTimer()
end

function ArcanumGuildHall:ShowCallout(text, colorIndex, soundName)
    pushCalloutEntry({
        text = text,
        colorIndex = colorIndex,
        endTime = GetGameTimeMilliseconds() + self.db.calloutDuration,
    })

    if soundName ~= false then
        playCalloutSound(soundName)
    end
end

function ArcanumGuildHall:ShowGroupCallout(group)
    pushCalloutEntry({
        text = zo_strformat(self.GetDefaultLocaleString("CALLOUT_GROUPS_ENTRY"), group),
        colorMarkup = self.db.calloutGroupTagColor,
        endTime = GetGameTimeMilliseconds() + self.db.calloutDuration,
    })

    playCalloutSound()
end

function ArcanumGuildHall:ShowTimer(seconds, colorIndex, finalText, silent)
    local isStandalone = finalText == ""

    if isStandalone then
        for index = #calloutStack, 1, -1 do
            if calloutStack[index].standalone then
                table.remove(calloutStack, index)
            end
        end
    end

    pushCalloutEntry({
        timer = true,
        standalone = isStandalone,
        silent = silent,
        colorIndex = colorIndex,
        title = silent and self.GetDefaultLocaleString("CALLOUT_PAUSE_TITLE") or nil,
        finalText = finalText ~= "" and finalText
                or self.GetDefaultLocaleString(silent and "CALLOUT_PAUSE_OVER" or "CALLOUT_COUNTDOWN_GO"),
        shown = seconds,
        text = formatRemaining(seconds),
        endTime = GetGameTimeMilliseconds() + seconds * 1000,
    })

    if not silent and seconds <= COUNTDOWN_TICK_FROM then
        playCalloutSound(SOUND_TICK)
    end
end

function ArcanumGuildHall:ReportCalloutDelivery(wasSent)
    if countGroupMembers() == 0 then
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_NO_RECEIVERS"))
        return
    end

    if not wasSent then
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_SEND_FAILED"))
        return
    end

    if not ArcanumCalloutPanel:IsHidden() then
        self:RefreshCalloutPanel()
    end
end

function ArcanumGuildHall:ApplyCalloutPosition()
    ArcanumCallout:ClearAnchors()
    ArcanumCallout:SetAnchor(TOP, GuiRoot, CENTER, 0, self.db.calloutOffsetY)
end

function ArcanumGuildHall:CanSendCallouts()
    return hasCalloutNote(GetDisplayName())
end

function ArcanumGuildHall:IsCalloutSenderReady()
    if not self:CanSendCallouts() then
        return false
    end

    if not self:IsCalloutLibraryAvailable() then
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_LIB_MISSING"))
        return false
    end

    if not self.db.calloutsEnabled then
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_DISABLED"))
        return false
    end

    return true
end

function ArcanumGuildHall:SendCalloutText(text, colorIndex, countdown, target)
    if not self:IsCalloutSenderReady() then
        return
    end

    text = zo_strtrim((string.gsub(text or "", "|", "")))
    if text == "" then
        return
    end

    text = self.CutText(text, CALLOUT_TEXT_MAX)
    countdown = countdown or 0

    if countdown > 0 then
        self:ShowTimer(countdown, colorIndex, text, false)
    else
        self:ShowCallout(text, colorIndex)
    end

    self:BroadcastCallout(MODE_CALLOUT, colorIndex, countdown, text, target)
end

function ArcanumGuildHall:BroadcastCallout(mode, colorIndex, duration, text, target)
    self:ReportCalloutDelivery(calloutProtocol
            and calloutProtocol:IsEnabled()
            and calloutProtocol:Send({
                mode = mode,
                colorIndex = colorIndex,
                duration = duration,
                text = text,
                target = target,
            }))
end

function ArcanumGuildHall:SendCallout(slotIndex)
    local profile = getActiveProfile()

    if slotIndex > profile.slotCount then
        return
    end

    self:SendCalloutText(profile.texts[slotIndex], profile.colors[slotIndex], profile.countdowns[slotIndex], profile.targets[slotIndex])
end

function ArcanumGuildHall:SendCountdown()
    if not self:IsCalloutSenderReady() then
        return
    end

    local seconds = self.db.calloutCountdownSeconds
    self:ShowTimer(seconds, self.db.calloutCountdownColor, "", false)
    self:BroadcastCallout(MODE_CALLOUT, self.db.calloutCountdownColor, seconds, "", 0)
end

function ArcanumGuildHall:SendPause()
    if not self:IsCalloutSenderReady() then
        return
    end

    local seconds = self.db.calloutPauseMinutes * 60
    self:ShowTimer(seconds, self.db.calloutPauseColor, "", true)
    self:BroadcastCallout(MODE_PAUSE, self.db.calloutPauseColor, seconds, "", 0)
end

function ArcanumGuildHall:SendAbort()
    if not self:IsCalloutSenderReady() then
        return
    end

    self:AbortCallout()
    self:BroadcastCallout(MODE_ABORT, 1, 0, "", 0)
end

function ArcanumGuildHall:AbortCallout()
    ZO_ClearNumericallyIndexedTable(calloutStack)
    stopStackTimer()
    refreshCalloutStack()
end

function ArcanumGuildHall:OnCalloutReceived(unitTag, data)
    if not self.db.calloutsEnabled then
        return
    end

    if AreUnitsEqual(unitTag, "player") then
        return
    end

    if not hasCalloutNote(GetUnitDisplayName(unitTag)) then
        return
    end

    if data.mode == MODE_ABORT then
        self:AbortCallout()
        return
    end

    if data.target > 0 and data.target ~= myGroup then
        return
    end

    local text = string.gsub(data.text, "|", "")

    if data.duration > 0 then
        self:ShowTimer(data.duration, data.colorIndex, text, data.mode == MODE_PAUSE)
        return
    end

    if text == "" then
        return
    end

    self:ShowCallout(text, data.colorIndex)
end

function ArcanumGuildHall:PreviewCallout()
    self:ShowCallout(self.GetDefaultLocaleString("SETTINGS_CALLOUT_PREVIEW_TEXT"), 1)
end

local ROLE_ICON_SIZE = 22

local ROLE_ICONS = {
    [LFG_ROLE_TANK] = res.IconTank,
    [LFG_ROLE_HEAL] = res.IconHeal,
    [LFG_ROLE_DPS] = res.IconDD,
}

local function getRoleIcon(role)
    local icon = ROLE_ICONS[role]
    if not icon then
        return ""
    end

    return string.format("|t%d:%d:%s|t", ROLE_ICON_SIZE, ROLE_ICON_SIZE, icon)
end

local function collectGroupMembers()
    local members = {}

    for i = 1, GetGroupSize() do
        local unitTag = GetGroupUnitTagByIndex(i)
        local name = unitTag and GetUnitDisplayName(unitTag)

        if name and name ~= "" and IsUnitOnline(unitTag) then
            members[#members + 1] = {
                name = name,
                unitTag = unitTag,
                role = GetGroupMemberSelectedRole(unitTag),
                group = 0,
            }
        end
    end

    return members
end

local function distributeByRole(members, role, groupCount, nextGroup)
    for _, member in ipairs(members) do
        if member.role == role then
            member.group = nextGroup
            nextGroup = (nextGroup % groupCount) + 1
        end
    end

    return nextGroup
end

function ArcanumGuildHall:DistributeGroups()
    local groupCount = self.db.calloutGroupCount
    local members = collectGroupMembers()

    local nextGroup = 1
    nextGroup = distributeByRole(members, LFG_ROLE_TANK, groupCount, nextGroup)
    nextGroup = distributeByRole(members, LFG_ROLE_HEAL, groupCount, nextGroup)
    distributeByRole(members, LFG_ROLE_DPS, groupCount, nextGroup)

    table.sort(members, function(left, right)
        if left.group ~= right.group then
            return left.group < right.group
        end

        if left.role ~= right.role then
            return left.role < right.role
        end

        return left.name < right.name
    end)

    groupByName = {}
    groupOrder = {}

    for index, member in ipairs(members) do
        groupByName[member.name] = member.group
        groupOrder[member.name] = index
    end

    saveAssignment()
    groupMembers = members
end

function ArcanumGuildHall:SyncGroupMembers()
    local current = collectGroupMembers()
    local nextOrder = MEMBER_ROW_MAX

    for _, member in ipairs(current) do
        if not groupByName[member.name] then
            nextOrder = nextOrder + 1
            groupByName[member.name] = 0
            groupOrder[member.name] = nextOrder
        end

        member.group = groupByName[member.name]
    end

    for _, member in ipairs(current) do
        if not groupOrder[member.name] then
            nextOrder = nextOrder + 1
            groupOrder[member.name] = nextOrder
        end
    end

    table.sort(current, function(left, right)
        local leftOrder = groupOrder[left.name]
        local rightOrder = groupOrder[right.name]

        if leftOrder ~= rightOrder then
            return leftOrder < rightOrder
        end

        return left.name < right.name
    end)

    groupMembers = current
end

local function getWheelCount()
    return #ArcanumGuildHall.db.calloutProfiles + 1
end

local function getWheelName(index)
    local profile = ArcanumGuildHall.db.calloutProfiles[index]
    return profile and profile.name or ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_CONTROLS")
end

local function hasGroupAssignment()
    for _, group in pairs(groupByName) do
        if group > 0 then
            return true
        end
    end

    return false
end

local function addWheelEntry(name, colorIndex, callback)
    wheelEntries[#wheelEntries + 1] = { name = name, colorIndex = colorIndex }
    wheel:AddEntry(name, nil, nil, callback)
end

local function populateWheel()
    local db = ArcanumGuildHall.db
    local profile = db.calloutProfiles[wheelIndex]
    local numWheels = getWheelCount()

    ZO_ClearNumericallyIndexedTable(wheelEntries)
    wheelSetupIndex = 0

    if profile then
        for i = 1, profile.slotCount do
            local text = zo_strtrim(profile.texts[i])

            if text ~= "" then
                local name = profile.targets[i] > 0 and string.format("%s: %s", getTargetText(profile.targets[i]), text) or text

                addWheelEntry(name, profile.colors[i], function()
                    ArcanumGuildHall:SendCalloutText(text, profile.colors[i], profile.countdowns[i], profile.targets[i])
                end)
            end
        end
    else
        addWheelEntry(zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_COUNTDOWN"), db.calloutCountdownSeconds),
                db.calloutCountdownColor, function()
                    ArcanumGuildHall:SendCountdown()
                end)
        addWheelEntry(zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_PAUSE"), db.calloutPauseMinutes),
                db.calloutPauseColor, function()
                    ArcanumGuildHall:SendPause()
                end)
        addWheelEntry(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_ABORT"), WHEEL_CONTROL_COLOR, function()
            ArcanumGuildHall:SendAbort()
        end)

        if hasGroupAssignment() then
            addWheelEntry(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_PUBLISH_GROUPS"), WHEEL_CONTROL_COLOR, function()
                ArcanumGuildHall:PublishGroupAssignment()
            end)
        end
    end

    local cancelText = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_CANCEL")
    wheelEntries[#wheelEntries + 1] = { name = cancelText, isCancel = true }
    wheel:AddEntry(cancelText, nil, nil, function() end)

    ArcanumCalloutWheelName:SetText(getWheelName(wheelIndex))
    ArcanumCalloutWheelCyclePreviousName:SetText(getWheelName((wheelIndex - 2) % numWheels + 1))
    ArcanumCalloutWheelCycleNextName:SetText(getWheelName(wheelIndex % numWheels + 1))
end

function ArcanumGuildHall:ShowCalloutWheel()
    if not self:IsCalloutSenderReady() then
        return
    end

    if not wheelIndex or wheelIndex > getWheelCount() then
        wheelIndex = self.db.calloutActiveProfile
    end

    wheel:Clear()
    populateWheel()

    local scale = self.db.calloutWheelScale / 100
    ArcanumCalloutWheelMenu:SetDimensions(WHEEL_SIZE * scale, WHEEL_SIZE * scale)
    ArcanumCalloutWheelMenuSelectedBackground:SetDimensions(WHEEL_BG_SIZE * scale, WHEEL_BG_SIZE * scale)
    ArcanumCalloutWheelMenuUnselectedBackground:SetDimensions(WHEEL_BG_SIZE * scale, WHEEL_BG_SIZE * scale)

    ArcanumCalloutWheelMenuHint:SetText("")
    ArcanumCalloutWheel:SetHidden(false)
    wheel:Show()

    LockCameraRotation(true)
    RETICLE:RequestHidden(true)
end

function ArcanumGuildHall:CycleCalloutWheel(step)
    if ArcanumCalloutWheel:IsHidden() then
        return
    end

    wheelIndex = (wheelIndex - 1 + step) % getWheelCount() + 1
    wheel:ResetData()
    populateWheel()
    wheel:Refresh()
end

function ArcanumGuildHall:HideCalloutWheel()
    if ArcanumCalloutWheel:IsHidden() then
        return
    end

    LockCameraRotation(false)
    RETICLE:RequestHidden(false)

    wheel:SelectCurrentEntry()
    wheel:Deactivate()
    ArcanumCalloutWheel:SetHidden(true)
end

function ArcanumGuildHall:RefreshGroupFrames()
    if not self.db.calloutShowFrameTags then
        HUD_SCENE:RemoveFragment(overlayFragment)
        HUD_UI_SCENE:RemoveFragment(overlayFragment)
        return
    end

    local byGroup = {}
    local highest = 0

    for index = 1, MEMBER_ROW_MAX do
        local unitTag = GetGroupUnitTagByIndex(index)

        if unitTag and IsUnitOnline(unitTag) then
            local name = GetUnitDisplayName(unitTag)
            local group = groupByName[name] or 0

            if group > 0 then
                byGroup[group] = byGroup[group] or {}
                table.insert(byGroup[group], name)
                highest = math.max(highest, group)
            end
        end
    end

    local offsetY = OVERLAY_HEADER_HEIGHT
    local row = 0

    for group = 1, highest do
        local names = byGroup[group]

        if names then
            table.sort(names)

            if row > 0 then
                offsetY = offsetY + OVERLAY_GROUP_GAP
            end

            row = row + 1
            local header = frameTags[row]
            header.name:SetText(zo_strformat(self.GetDefaultLocaleString("CALLOUT_OVERLAY_GROUP"), group))
            header.name:SetColor(self:ConvHexToRGB(self.db.calloutGroupTagColor))
            header.name:SetFont("$(BOLD_FONT)|17|soft-shadow-thin")
            header.control:ClearAnchors()
            header.control:SetAnchor(TOPLEFT, ArcanumCalloutOverlay, TOPLEFT, 12, offsetY)
            header.control:SetHidden(false)
            offsetY = offsetY + OVERLAY_ROW_HEIGHT

            for _, name in ipairs(names) do
                row = row + 1
                local entry = frameTags[row]

                entry.name:SetText(name)
                entry.name:SetColor(0.82, 0.82, 0.82, 1)
                entry.name:SetFont("$(MEDIUM_FONT)|17|soft-shadow-thin")
                entry.control:ClearAnchors()
                entry.control:SetAnchor(TOPLEFT, ArcanumCalloutOverlay, TOPLEFT, 12, offsetY)
                entry.control:SetHidden(false)
                offsetY = offsetY + OVERLAY_ROW_HEIGHT
            end
        end
    end

    for i = row + 1, #frameTags do
        frameTags[i].control:SetHidden(true)
    end

    if row == 0 then
        HUD_SCENE:RemoveFragment(overlayFragment)
        HUD_UI_SCENE:RemoveFragment(overlayFragment)
        return
    end

    ArcanumCalloutOverlay:SetHeight(offsetY + 10)
    HUD_SCENE:AddFragment(overlayFragment)
    HUD_UI_SCENE:AddFragment(overlayFragment)
end

function ArcanumGuildHall:RefreshGroupTag()
    if myGroup <= 0 or not self.db.calloutShowGroupTag then
        HUD_SCENE:RemoveFragment(groupTagFragment)
        HUD_UI_SCENE:RemoveFragment(groupTagFragment)
        return
    end

    ArcanumCalloutGroupTagText:SetText(zo_strformat(
            self.GetDefaultLocaleString("CALLOUT_GROUPS_ENTRY"), myGroup))
    ArcanumCalloutGroupTagText:SetColor(self:ConvHexToRGB(self.db.calloutGroupTagColor))

    HUD_SCENE:AddFragment(groupTagFragment)
    HUD_UI_SCENE:AddFragment(groupTagFragment)
end

function ArcanumGuildHall:SetMyGroup(group)
    if myGroup == group then
        return
    end

    myGroup = group
    self:RefreshGroupTag()

    if group > 0 then
        self:ShowGroupCallout(group)
    end
end

function ArcanumGuildHall:PublishGroupAssignment()
    if not self:IsCalloutSenderReady() then
        return
    end

    self:SyncGroupMembers()

    local payload = { groupCount = self.db.calloutGroupCount }

    for i = 1, MEMBER_ROW_MAX do
        payload["g" .. i] = 0
    end

    for _, member in ipairs(groupMembers) do
        local index = GetGroupIndexByUnitTag(member.unitTag)
        if index and index >= 1 and index <= MEMBER_ROW_MAX then
            payload["g" .. index] = member.group
        end
    end

    self:SetMyGroup(groupByName[GetDisplayName()] or 0)
    self:RefreshGroupFrames()

    self:ReportCalloutDelivery(groupsProtocol
            and groupsProtocol:IsEnabled()
            and groupsProtocol:Send(payload))
end

function ArcanumGuildHall:OnGroupAssignmentReceived(unitTag, data)
    if not self.db.calloutsEnabled then
        return
    end

    if AreUnitsEqual(unitTag, "player") then
        return
    end

    if not hasCalloutNote(GetUnitDisplayName(unitTag)) then
        return
    end

    groupByName = {}
    groupOrder = {}

    for i = 1, MEMBER_ROW_MAX do
        local memberTag = GetGroupUnitTagByIndex(i)
        local memberName = memberTag and GetUnitDisplayName(memberTag)

        if memberName and memberName ~= "" then
            groupByName[memberName] = data["g" .. i] or 0
            groupOrder[memberName] = i
        end
    end

    saveAssignment()
    self:SetMyGroup(groupByName[GetDisplayName()] or 0)
    refreshGroupsIfVisible()
end

function ArcanumGuildHall:DisableCallouts()
    self.db.calloutsEnabled = false
    self:AbortCallout()
    self:ResetGroupAssignment()
    self:HideCalloutPanel()
end

function ArcanumGuildHall:ResetGroupAssignment()
    groupMembers = {}
    groupByName = {}
    groupOrder = {}
    saveAssignment()
    myGroup = 0
    self:RefreshGroupTag()
    self:RefreshGroupFrames()

    if isGroupsTabVisible() then
        self:RefreshCalloutPanel()
    end
end

function ArcanumGuildHall:ClampMemberGroups()
    local groupCount = self.db.calloutGroupCount

    for name, group in pairs(groupByName) do
        if group > groupCount then
            groupByName[name] = groupCount
        end
    end
end

function ArcanumGuildHall:ShowMemberGroupMenu(index)
    local member = groupMembers[index]
    if not member then
        return
    end

    ClearMenu()

    AddCustomMenuItem(self.GetDefaultLocaleString("CALLOUT_GROUPS_NONE"), function()
        groupByName[member.name] = 0
        saveAssignment()
        self:RefreshCalloutPanel()
    end)

    for i = 1, self.db.calloutGroupCount do
        AddCustomMenuItem(zo_strformat(self.GetDefaultLocaleString("CALLOUT_GROUPS_ENTRY"), i), function()
            groupByName[member.name] = i
            saveAssignment()
            self:RefreshCalloutPanel()
        end)
    end

    ShowMenu()
end

function ArcanumGuildHall:GetGroupWarning()
    local groupCount = self.db.calloutGroupCount

    if #groupMembers < groupCount then
        return self.GetDefaultLocaleString("CALLOUT_GROUPS_WARN_MEMBERS")
    end

    local tanksByGroup = {}
    local healsByGroup = {}

    for i = 1, groupCount do
        tanksByGroup[i] = 0
        healsByGroup[i] = 0
    end

    for _, member in ipairs(groupMembers) do
        if member.group >= 1 and member.group <= groupCount then
            if member.role == LFG_ROLE_TANK then
                tanksByGroup[member.group] = tanksByGroup[member.group] + 1
            elseif member.role == LFG_ROLE_HEAL then
                healsByGroup[member.group] = healsByGroup[member.group] + 1
            end
        end
    end

    for i = 1, groupCount do
        if tanksByGroup[i] == 0 then
            return zo_strformat(self.GetDefaultLocaleString("CALLOUT_GROUPS_WARN_NO_TANK"), i)
        end
    end

    for i = 1, groupCount do
        if healsByGroup[i] == 0 then
            return zo_strformat(self.GetDefaultLocaleString("CALLOUT_GROUPS_WARN_NO_HEAL"), i)
        end
    end

    return ""
end

function ArcanumGuildHall:SaveCalloutPanelPosition()
    self.db.calloutPanelX = zo_floor(ArcanumCalloutPanel:GetLeft())
    self.db.calloutPanelY = zo_floor(ArcanumCalloutPanel:GetTop())
end

function ArcanumGuildHall:RefreshCalloutSendState()
    local profile = getActiveProfile()

    for i = 1, CALLOUT_SLOT_MAX do
        local slot = panel.slots[i]
        slot.send:SetEnabled(i <= profile.slotCount and zo_strtrim(slot.box:GetText()) ~= "")
    end

    panel.custom.send:SetEnabled(zo_strtrim(panel.custom.box:GetText()) ~= "")
end

function ArcanumGuildHall:SetCalloutPanelTab(tab)
    panelTab = tab
    self:RefreshCalloutPanel()
end

function ArcanumGuildHall:RefreshGroupsPage()
    self:SyncGroupMembers()

    panel.groupCountValue:SetText(string.format("%d", self.db.calloutGroupCount))

    local warning = self:GetGroupWarning()
    panel.groupWarning:SetText(warning)
    panel.groupWarning:SetColor(self:ConvHexToRGB(warning == "" and "|c60C060" or "|cFFA040"))

    for i = 1, MEMBER_ROW_MAX do
        local row = panel.memberRows[i]
        local member = groupMembers[i]

        row.control:SetHidden(member == nil)

        if member then
            row.group:SetText(member.group > 0
                    and zo_strformat(self.GetDefaultLocaleString("CALLOUT_GROUPS_ENTRY"), member.group)
                    or "+")
            row.role:SetText(getRoleIcon(member.role))
            row.name:SetText(member.name)
        end
    end
end

function ArcanumGuildHall:RefreshCalloutPanel()
    local db = self.db
    local profile = getActiveProfile()

    panel.profileBox:SetText(profile.name)

    for i = 1, CALLOUT_SLOT_MAX do
        local slot = panel.slots[i]

        slot.row:SetHidden(i > profile.slotCount)
        slot.box:SetText(profile.texts[i])
        slot.countdownBox:SetText(string.format("%d", profile.countdowns[i]))
        applySwatchColor(slot.swatch, profile.colors[i])
        slot.target:SetText(getTargetText(profile.targets[i]))
    end

    applySwatchColor(panel.custom.swatch, db.calloutCustomColor)
    panel.custom.target:SetText(getTargetText(db.calloutCustomTarget))
    panel.custom.countdownBox:SetText(string.format("%d", db.calloutCustomCountdown))
    applySwatchColor(panel.countdownSwatch, db.calloutCountdownColor)

    panel.slotCountValue:SetText(string.format("%d", profile.slotCount))
    panel.slotAdd:SetEnabled(profile.slotCount < CALLOUT_SLOT_MAX)
    panel.slotRemove:SetEnabled(profile.slotCount > CALLOUT_SLOT_MIN)

    panel.countdownValue:SetText(string.format("%d", db.calloutCountdownSeconds))
    panel.pauseValue:SetText(string.format("%d", db.calloutPauseMinutes))
    applySwatchColor(panel.pauseSwatch, db.calloutPauseColor)
    panel.receivers:SetText(zo_strformat(
            self.GetDefaultLocaleString("CALLOUT_PANEL_RECEIVERS"),
            countGroupMembers()
    ))

    local onGroups = panelTab == "groups"

    panel.tabCallouts:SetState(onGroups and BSTATE_NORMAL or BSTATE_PRESSED, not onGroups)
    panel.tabGroups:SetState(onGroups and BSTATE_PRESSED or BSTATE_NORMAL, onGroups)

    for _, control in ipairs(panel.calloutControls) do
        control:SetHidden(onGroups)
    end

    panel.groupsBG:SetHidden(not onGroups)

    if onGroups then
        self:RefreshGroupsPage()

        local rows = math.max(#groupMembers, 1)
        local groupsHeight = GROUPS_BG_PADDING + rows * MEMBER_ROW_HEIGHT
        panel.groupsBG:SetHeight(groupsHeight)
        ArcanumCalloutPanel:SetHeight(GROUPS_PANEL_BASE + groupsHeight)

        panel.receivers:ClearAnchors()
        panel.receivers:SetAnchor(TOPLEFT, panel.groupsBG, BOTTOMLEFT, 0, 12)
        panel.receivers:SetAnchor(TOPRIGHT, panel.groupsBG, BOTTOMRIGHT, 0, 12)
        return
    end

    local slotsHeight = SLOTS_BG_PADDING + profile.slotCount * SLOT_HEIGHT
    panel.slotsBG:SetHeight(slotsHeight)
    ArcanumCalloutPanel:SetHeight(PANEL_BASE_HEIGHT + slotsHeight)

    panel.receivers:ClearAnchors()
    panel.receivers:SetAnchor(TOPLEFT, ArcanumCalloutPanel:GetNamedChild("Abort"), BOTTOMLEFT, 0, 12)
    panel.receivers:SetAnchor(TOPRIGHT, ArcanumCalloutPanel:GetNamedChild("Abort"), BOTTOMRIGHT, 0, 12)

    self:RefreshCalloutSendState()
end

function ArcanumGuildHall:ShowCalloutPanel()
    if not self:IsCalloutSenderReady() then
        return
    end

    panelTab = "callouts"
    self:RefreshCalloutPanel()
    HUD_SCENE:AddFragment(panelFragment)
    HUD_UI_SCENE:AddFragment(panelFragment)
    ArcanumCalloutPanel:BringWindowToTop()
end

function ArcanumGuildHall:HideCalloutPanel()
    HUD_SCENE:RemoveFragment(panelFragment)
    HUD_UI_SCENE:RemoveFragment(panelFragment)
end

function ArcanumGuildHall:ToggleCalloutPanel()
    if ArcanumCalloutPanel:IsHidden() then
        self:EnsureHudScene()
        self:ShowCalloutPanel()
        return
    end

    self:HideCalloutPanel()
end

function ArcanumGuildHall:AddCalloutProfile()
    local db = self.db
    local texts = {}
    local colors = {}
    local countdowns = {}
    local targets = {}

    for i = 1, CALLOUT_SLOT_MAX do
        texts[i] = ""
        colors[i] = 1
        countdowns[i] = 0
        targets[i] = 0
    end

    db.calloutProfiles[#db.calloutProfiles + 1] = {
        name = self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_UNNAMED"),
        slotCount = CALLOUT_SLOT_MIN,
        texts = texts,
        colors = colors,
        countdowns = countdowns,
        targets = targets,
    }

    db.calloutActiveProfile = #db.calloutProfiles
    self:RefreshCalloutPanel()
end

function ArcanumGuildHall:DeleteCalloutProfile()
    local db = self.db

    if #db.calloutProfiles <= 1 then
        return
    end

    table.remove(db.calloutProfiles, db.calloutActiveProfile)
    db.calloutActiveProfile = math.min(db.calloutActiveProfile, #db.calloutProfiles)
    self:RefreshCalloutPanel()
end

local function encodeExportText(text)
    return (text:gsub("[^%w ]", function(character)
        return string.format("%%%02X", character:byte())
    end))
end

local function decodeExportText(text)
    return (text:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

function ArcanumGuildHall:GetCalloutProfileExport()
    local profile = getActiveProfile()
    local parts = { EXPORT_PREFIX, encodeExportText(profile.name), string.format("%d", profile.slotCount) }

    for i = 1, profile.slotCount do
        parts[#parts + 1] = string.format("%s,%d,%d,%d", encodeExportText(profile.texts[i]),
                profile.colors[i], profile.countdowns[i], profile.targets[i])
    end

    return table.concat(parts, ";")
end

function ArcanumGuildHall:ImportCalloutProfile(exportText)
    local parts = {}

    for part in zo_strtrim(exportText):gmatch("[^;]+") do
        parts[#parts + 1] = part
    end

    local slotCount = tonumber(parts[3])

    if parts[1] ~= EXPORT_PREFIX or not slotCount or slotCount < CALLOUT_SLOT_MIN or slotCount > CALLOUT_SLOT_MAX
            or #parts ~= 3 + slotCount then
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_IMPORT_FAILED"))
        return
    end

    local texts = {}
    local colors = {}
    local countdowns = {}
    local targets = {}

    for i = 1, CALLOUT_SLOT_MAX do
        texts[i] = ""
        colors[i] = 1
        countdowns[i] = 0
        targets[i] = 0
    end

    for i = 1, slotCount do
        local text, colorIndex, countdown, target = parts[3 + i]:match("^(.*),(%d+),(%d+),(%d+)$")

        if not text then
            CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_IMPORT_FAILED"))
            return
        end

        texts[i] = self.CutText(decodeExportText(text), CALLOUT_TEXT_MAX)
        colors[i] = zo_clamp(tonumber(colorIndex), 1, #CALLOUT_COLORS)
        countdowns[i] = zo_clamp(tonumber(countdown), 0, COUNTDOWN_MAX)
        targets[i] = zo_clamp(tonumber(target), 0, GROUP_COUNT_MAX)
    end

    local name = decodeExportText(parts[2])

    self.db.calloutProfiles[#self.db.calloutProfiles + 1] = {
        name = name,
        slotCount = slotCount,
        texts = texts,
        colors = colors,
        countdowns = countdowns,
        targets = targets,
    }

    self.db.calloutActiveProfile = #self.db.calloutProfiles
    self:RefreshCalloutPanel()
    CHAT_ROUTER:AddSystemMessage(zo_strformat(self.GetDefaultLocaleString("CALLOUT_IMPORT_DONE"), name))
end

function ArcanumGuildHall:RenameCalloutProfile()
    local name = zo_strtrim(panel.profileBox:GetText())

    if name == "" then
        panel.profileBox:SetText(getActiveProfile().name)
        return
    end

    getActiveProfile().name = name
end

function ArcanumGuildHall:ShowCalloutProfileMenu()
    local db = self.db

    ClearMenu()

    for i = 1, #db.calloutProfiles do
        AddCustomMenuItem(db.calloutProfiles[i].name, function()
            db.calloutActiveProfile = i
            self:RefreshCalloutPanel()
        end)
    end

    AddCustomMenuItem("-")
    AddCustomMenuItem(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_ADD"), function()
        self:AddCalloutProfile()
    end)

    if #db.calloutProfiles > 1 then
        AddCustomMenuItem(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_DELETE"), function()
            self:DeleteCalloutProfile()
        end)
    end

    AddCustomMenuItem(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_EXPORT"), function()
        ZO_Dialogs_ShowDialog(EXPORT_DIALOG, nil, { initialEditText = self:GetCalloutProfileExport() })
    end)
    AddCustomMenuItem(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_IMPORT"), function()
        ZO_Dialogs_ShowDialog(IMPORT_DIALOG)
    end)

    ShowMenu()
end

function ArcanumGuildHall:ShowCalloutColorMenu(slotIndex)
    ClearMenu()

    for i = 1, #CALLOUT_COLORS do
        local label = getColorMarkup(i) .. self.GetDefaultLocaleString(CALLOUT_COLORS[i].key) .. "|r"

        AddCustomMenuItem(label, function()
            if slotIndex == 0 then
                self.db.calloutCustomColor = i
            elseif slotIndex == -1 then
                self.db.calloutCountdownColor = i
            elseif slotIndex == -2 then
                self.db.calloutPauseColor = i
            else
                getActiveProfile().colors[slotIndex] = i
            end

            self:RefreshCalloutPanel()
        end)
    end

    ShowMenu()
end

function ArcanumGuildHall:ShowCalloutTargetMenu(slotIndex)
    ClearMenu()

    for target = 0, GROUP_COUNT_MAX do
        AddCustomMenuItem(getTargetText(target), function()
            if slotIndex == 0 then
                self.db.calloutCustomTarget = target
            else
                getActiveProfile().targets[slotIndex] = target
            end

            self:RefreshCalloutPanel()
        end)
    end

    ShowMenu()
end

function ArcanumGuildHall:ChangeCalloutSlotCount(step)
    local profile = getActiveProfile()
    local count = profile.slotCount + step

    if count < CALLOUT_SLOT_MIN or count > CALLOUT_SLOT_MAX then
        return
    end

    profile.slotCount = count
    self:RefreshCalloutPanel()
end

local function setupSlotRow(row, slotIndex)
    local colorButton = row:GetNamedChild("Color")
    local swatch = colorButton:GetNamedChild("Swatch")
    local send = row:GetNamedChild("Send")
    local target = row:GetNamedChild("Target")
    local box = row:GetNamedChild("TextContainer"):GetNamedChild("Box")
    local countdownBox = row:GetNamedChild("CountdownContainer"):GetNamedChild("Box")

    swatch:SetEdgeColor(0, 0, 0, 0)
    send:SetText(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_PANEL_SEND"))

    colorButton:SetHandler("OnClicked", function()
        ArcanumGuildHall:ShowCalloutColorMenu(slotIndex)
    end)

    target:SetHandler("OnClicked", function()
        ArcanumGuildHall:ShowCalloutTargetMenu(slotIndex)
    end)

    countdownBox:SetHandler("OnFocusLost", function()
        local seconds = zo_floor(math.max(0, math.min(tonumber(countdownBox:GetText()) or 0, COUNTDOWN_MAX)))

        if slotIndex == 0 then
            ArcanumGuildHall.db.calloutCustomCountdown = seconds
        else
            getActiveProfile().countdowns[slotIndex] = seconds
        end

        countdownBox:SetText(string.format("%d", seconds))
    end)

    box:SetHandler("OnTextChanged", function()
        local text = box:GetText()

        if #text > CALLOUT_TEXT_MAX then
            box:SetText(ArcanumGuildHall.CutText(text, CALLOUT_TEXT_MAX))
            return
        end

        if slotIndex > 0 then
            getActiveProfile().texts[slotIndex] = zo_strtrim(box:GetText())
        end

        ArcanumGuildHall:RefreshCalloutSendState()
    end)

    return {
        row = row,
        box = box,
        swatch = swatch,
        send = send,
        target = target,
        countdownBox = countdownBox,
    }
end

function ArcanumGuildHall:IsCalloutLibraryAvailable()
    return LibGroupBroadcast ~= nil
end

function ArcanumGuildHall:ConfirmCalloutsEnabled(callback)
    ZO_Dialogs_ShowDialog(CONSENT_DIALOG, { callback = callback })
end

local function registerConsentDialog()
    ESO_Dialogs[CONSENT_DIALOG] = {
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.BASIC,
        },
        title = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_CONSENT_TITLE"),
        },
        mainText = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_CONSENT_BODY"),
        },
        mustChoose = true,
        buttons = {
            [1] = {
                text = SI_DIALOG_ACCEPT,
                callback = function(dialog)
                    dialog.data.callback(true)
                end,
            },
            [2] = {
                text = SI_DIALOG_DECLINE,
                callback = function(dialog)
                    dialog.data.callback(false)
                end,
            },
        },
    }
end

local function registerProfileDialogs()
    ESO_Dialogs[EXPORT_DIALOG] = {
        title = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_EXPORT_TITLE"),
        },
        mainText = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_EXPORT_BODY"),
        },
        editBox = {
            maxInputCharacters = EXPORT_MAX_CHARS,
            selectAll = true,
        },
        buttons = {
            [1] = {
                text = SI_DIALOG_CLOSE,
            },
        },
    }

    ESO_Dialogs[IMPORT_DIALOG] = {
        title = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_IMPORT_TITLE"),
        },
        mainText = {
            text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_IMPORT_BODY"),
        },
        editBox = {
            maxInputCharacters = EXPORT_MAX_CHARS,
        },
        buttons = {
            [1] = {
                text = ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_IMPORT_BUTTON"),
                callback = function(dialog)
                    ArcanumGuildHall:ImportCalloutProfile(ZO_Dialogs_GetEditBoxText(dialog))
                end,
            },
            [2] = {
                text = SI_DIALOG_CANCEL,
            },
        },
    }
end

function ArcanumGuildHall:ToggleGroupOverlay()
    self.db.calloutShowFrameTags = not self.db.calloutShowFrameTags
    self:RefreshGroupFrames()
end

function ArcanumGuildHall:InitializeCalloutPanel()
    local slotsBG = ArcanumCalloutPanel:GetNamedChild("SlotsBG")
    local countdownColor = ArcanumCalloutPanel:GetNamedChild("CountdownColor")

    panel = {
        slots = {},
        slotsBG = slotsBG,
        profileBox = ArcanumCalloutPanel:GetNamedChild("ProfileNameContainer"):GetNamedChild("Box"),
        countdownValue = ArcanumCalloutPanel:GetNamedChild("CountdownValue"),
        pauseValue = ArcanumCalloutPanel:GetNamedChild("PauseValue"),
        pauseSwatch = ArcanumCalloutPanel:GetNamedChild("PauseColor"):GetNamedChild("Swatch"),
        countdownSwatch = countdownColor:GetNamedChild("Swatch"),
        receivers = ArcanumCalloutPanel:GetNamedChild("Receivers"),
        slotAdd = slotsBG:GetNamedChild("SlotAdd"),
        slotRemove = slotsBG:GetNamedChild("SlotRemove"),
        slotCountValue = slotsBG:GetNamedChild("SlotCountValue"),
        wheelValue = ArcanumCalloutPanel:GetNamedChild("WheelValue"),
    }

    panel.countdownSwatch:SetEdgeColor(0, 0, 0, 0)
    panel.pauseSwatch:SetEdgeColor(0, 0, 0, 0)

    local groupsBG = ArcanumCalloutPanel:GetNamedChild("GroupsBG")

    panel.groupsBG = groupsBG
    panel.groupCountValue = groupsBG:GetNamedChild("CountValue")
    panel.groupWarning = groupsBG:GetNamedChild("Warning")
    panel.memberRows = {}
    panel.calloutControls = {}

    for _, name in ipairs({ "ProfileLabel", "ProfileNameContainer", "ProfileMenu", "SlotsBG",
                            "CustomLabel", "Custom", "CountdownColor", "CountdownLabel",
                            "CountdownDown", "CountdownValue", "CountdownUp", "CountdownStart",
                            "PauseColor", "PauseLabel", "PauseDown", "PauseValue", "PauseUp",
                            "PauseStart", "WheelLabel", "WheelSlider", "WheelValue", "Abort" }) do
        panel.calloutControls[#panel.calloutControls + 1] = ArcanumCalloutPanel:GetNamedChild(name)
    end

    for i = 1, MEMBER_ROW_MAX + GROUP_COUNT_MAX do
        local overlayRow = CreateControlFromVirtual("ArcanumCalloutOverlayRow", ArcanumCalloutOverlay,
                "ArcanumCalloutOverlayRow", i)
        overlayRow:SetHidden(true)

        frameTags[i] = {
            control = overlayRow,
            name = overlayRow:GetNamedChild("Name"),
        }
    end

    for i = 1, MEMBER_ROW_MAX do
        local row = CreateControlFromVirtual("$(parent)Member", groupsBG, "ArcanumCalloutMemberRow", i)
        row:SetAnchor(TOPLEFT, groupsBG, TOPLEFT, 6, 96 + (i - 1) * MEMBER_ROW_HEIGHT)
        row:SetHidden(true)

        local groupButton = row:GetNamedChild("Group")
        groupButton:SetHandler("OnClicked", function()
            self:ShowMemberGroupMenu(i)
        end)

        panel.memberRows[i] = {
            control = row,
            group = groupButton,
            role = row:GetNamedChild("Role"),
            name = row:GetNamedChild("Name"),
        }
    end

    groupsBG:GetNamedChild("CountLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_COUNT"))
    groupsBG:GetNamedChild("Hint"):SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_HINT"))
    groupsBG:GetNamedChild("HeaderGroup"):SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_HEADER_GROUP"))
    groupsBG:GetNamedChild("HeaderRole"):SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_HEADER_ROLE"))
    groupsBG:GetNamedChild("HeaderName"):SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_HEADER_NAME"))

    local countDown = groupsBG:GetNamedChild("CountDown")
    countDown:SetText("-")
    countDown:SetHandler("OnClicked", function()
        self.db.calloutGroupCount = math.max(GROUP_COUNT_MIN, self.db.calloutGroupCount - 1)
        self:ClampMemberGroups()
        self:RefreshCalloutPanel()
    end)

    local countUp = groupsBG:GetNamedChild("CountUp")
    countUp:SetText("+")
    countUp:SetHandler("OnClicked", function()
        self.db.calloutGroupCount = math.min(GROUP_COUNT_MAX, self.db.calloutGroupCount + 1)
        self:RefreshCalloutPanel()
    end)

    local distribute = groupsBG:GetNamedChild("Distribute")
    distribute:SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_DISTRIBUTE"))
    distribute:SetHandler("OnClicked", function()
        self:DistributeGroups()
        self:RefreshCalloutPanel()
    end)

    distribute:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            self:ResetGroupAssignment()
            self:RefreshCalloutPanel()
        end
    end)

    local publish = groupsBG:GetNamedChild("Publish")
    publish:SetText(self.GetDefaultLocaleString("CALLOUT_GROUPS_PUBLISH"))
    publish:SetHandler("OnClicked", function()
        self:PublishGroupAssignment()
    end)

    local tabCallouts = ArcanumCalloutPanel:GetNamedChild("TabCallouts")
    panel.tabCallouts = tabCallouts
    tabCallouts:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_TAB_CALLOUTS"))
    tabCallouts:SetHandler("OnClicked", function()
        self:SetCalloutPanelTab("callouts")
    end)

    local tabGroups = ArcanumCalloutPanel:GetNamedChild("TabGroups")
    panel.tabGroups = tabGroups
    tabGroups:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_TAB_GROUPS"))
    tabGroups:SetHandler("OnClicked", function()
        self:SetCalloutPanelTab("groups")
    end)

    ArcanumCalloutPanel:GetNamedChild("Title"):SetText(res.IconAA .. " " .. self.GetDefaultLocaleString("CALLOUT_PANEL_TITLE"))
    ArcanumCalloutPanel:GetNamedChild("ProfileLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE"))
    ArcanumCalloutPanel:GetNamedChild("CustomLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_CUSTOM"))
    ArcanumCalloutPanel:GetNamedChild("CountdownLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_COUNTDOWN"))
    ArcanumCalloutPanel:GetNamedChild("PauseLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_PAUSE"))
    ArcanumCalloutPanel:GetNamedChild("WheelLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_WHEEL_SIZE"))

    slotsBG:GetNamedChild("HeaderText"):SetText(zo_strformat(
            self.GetDefaultLocaleString("CALLOUT_PANEL_HEADER_TEXT"), CALLOUT_TEXT_MAX))
    slotsBG:GetNamedChild("HeaderSeconds"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_HEADER_SECONDS"))
    slotsBG:GetNamedChild("HeaderTarget"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_HEADER_TARGET"))
    slotsBG:GetNamedChild("SlotCountLabel"):SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_SLOT_COUNT"))

    ArcanumCalloutPanel:GetNamedChild("Close"):SetHandler("OnClicked", function()
        self:HideCalloutPanel()
    end)

    self:CreateGuideHelp(ArcanumCalloutPanel, ArcanumCalloutPanel:GetNamedChild("Close"), "CALLOUTS_PANEL")

    ArcanumCalloutPanel:SetHandler("OnMoveStop", function()
        self:SaveCalloutPanelPosition()
    end)

    ArcanumCalloutOverlay:GetNamedChild("Title"):SetText(
            res.IconAA .. " " .. self.GetDefaultLocaleString("CALLOUT_OVERLAY_TITLE"))

    ArcanumCalloutOverlay:GetNamedChild("Close"):SetHandler("OnClicked", function()
        self.db.calloutShowFrameTags = false
        self:RefreshGroupFrames()
        CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_OVERLAY_HIDDEN"))
    end)

    ArcanumCalloutOverlay:SetHandler("OnMoveStop", function()
        self.db.calloutOverlayX = zo_floor(ArcanumCalloutOverlay:GetLeft())
        self.db.calloutOverlayY = zo_floor(ArcanumCalloutOverlay:GetTop())
    end)

    if self.db.calloutOverlayX ~= nil and self.db.calloutOverlayY ~= nil then
        ArcanumCalloutOverlay:ClearAnchors()
        ArcanumCalloutOverlay:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
                self.db.calloutOverlayX, self.db.calloutOverlayY)
    end

    ArcanumCalloutGroupTag:SetHandler("OnMouseEnter", function()
        InitializeTooltip(InformationTooltip, ArcanumCalloutGroupTag, BOTTOM, 0, -4, TOP)
        SetTooltipText(InformationTooltip, self.GetDefaultLocaleString("CALLOUT_GROUP_TAG_TOOLTIP"))
    end)

    ArcanumCalloutGroupTag:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    ArcanumCalloutGroupTag:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
            ClearTooltip(InformationTooltip)
            self.db.calloutShowGroupTag = false
            self:RefreshGroupTag()
            CHAT_ROUTER:AddSystemMessage(self.GetDefaultLocaleString("CALLOUT_GROUP_TAG_HIDDEN"))
        end
    end)

    ArcanumCalloutGroupTag:SetHandler("OnMoveStop", function()
        self.db.calloutGroupTagX = zo_floor(ArcanumCalloutGroupTag:GetLeft())
        self.db.calloutGroupTagY = zo_floor(ArcanumCalloutGroupTag:GetTop())
    end)

    if self.db.calloutGroupTagX ~= nil and self.db.calloutGroupTagY ~= nil then
        ArcanumCalloutGroupTag:ClearAnchors()
        ArcanumCalloutGroupTag:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
                self.db.calloutGroupTagX, self.db.calloutGroupTagY)
    end

    local profileMenu = ArcanumCalloutPanel:GetNamedChild("ProfileMenu")
    profileMenu:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_PROFILE_MENU"))
    profileMenu:SetHandler("OnClicked", function()
        self:ShowCalloutProfileMenu()
    end)

    panel.slotAdd:SetText("+")
    panel.slotAdd:SetHandler("OnClicked", function()
        self:ChangeCalloutSlotCount(1)
    end)

    panel.slotRemove:SetText("-")
    panel.slotRemove:SetHandler("OnClicked", function()
        self:ChangeCalloutSlotCount(-1)
    end)

    countdownColor:SetHandler("OnClicked", function()
        self:ShowCalloutColorMenu(-1)
    end)

    for i = 1, CALLOUT_SLOT_MAX do
        local slot = setupSlotRow(slotsBG:GetNamedChild("Slot" .. i), i)
        slot.send:SetHandler("OnClicked", function()
            local profile = getActiveProfile()
            self:SendCalloutText(profile.texts[i], profile.colors[i], profile.countdowns[i], profile.targets[i])
        end)
        panel.slots[i] = slot
    end

    panel.custom = setupSlotRow(ArcanumCalloutPanel:GetNamedChild("Custom"), 0)
    panel.custom.send:SetHandler("OnClicked", function()
        self:SendCalloutText(panel.custom.box:GetText(), self.db.calloutCustomColor, self.db.calloutCustomCountdown, self.db.calloutCustomTarget)
    end)

    local down = ArcanumCalloutPanel:GetNamedChild("CountdownDown")
    down:SetText("-")
    down:SetHandler("OnClicked", function()
        self.db.calloutCountdownSeconds = math.max(COUNTDOWN_MIN, self.db.calloutCountdownSeconds - 1)
        self:RefreshCalloutPanel()
    end)

    local up = ArcanumCalloutPanel:GetNamedChild("CountdownUp")
    up:SetText("+")
    up:SetHandler("OnClicked", function()
        self.db.calloutCountdownSeconds = math.min(COUNTDOWN_MAX, self.db.calloutCountdownSeconds + 1)
        self:RefreshCalloutPanel()
    end)

    ArcanumCalloutPanel:GetNamedChild("PauseColor"):SetHandler("OnClicked", function()
        self:ShowCalloutColorMenu(-2)
    end)

    local pauseDown = ArcanumCalloutPanel:GetNamedChild("PauseDown")
    pauseDown:SetText("-")
    pauseDown:SetHandler("OnClicked", function()
        self.db.calloutPauseMinutes = math.max(PAUSE_MIN_MINUTES, self.db.calloutPauseMinutes - 1)
        self:RefreshCalloutPanel()
    end)

    local pauseUp = ArcanumCalloutPanel:GetNamedChild("PauseUp")
    pauseUp:SetText("+")
    pauseUp:SetHandler("OnClicked", function()
        self.db.calloutPauseMinutes = math.min(PAUSE_MAX_MINUTES, self.db.calloutPauseMinutes + 1)
        self:RefreshCalloutPanel()
    end)

    local pauseStart = ArcanumCalloutPanel:GetNamedChild("PauseStart")
    pauseStart:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_COUNTDOWN_START"))
    pauseStart:SetHandler("OnClicked", function()
        self:SendPause()
    end)

    local wheelSlider = ArcanumCalloutPanel:GetNamedChild("WheelSlider")
    wheelSlider:SetMinMax(WHEEL_SCALE_MIN, WHEEL_SCALE_MAX)
    wheelSlider:SetValueStep(WHEEL_SCALE_STEP)
    wheelSlider:SetValue(self.db.calloutWheelScale)
    panel.wheelValue:SetText(self.db.calloutWheelScale .. "%")
    wheelSlider:SetHandler("OnValueChanged", function(_, value)
        self.db.calloutWheelScale = zo_round(value)
        panel.wheelValue:SetText(self.db.calloutWheelScale .. "%")
    end)

    local abort = ArcanumCalloutPanel:GetNamedChild("Abort")
    abort:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_ABORT"))
    abort:SetHandler("OnClicked", function()
        self:SendAbort()
    end)

    local start = ArcanumCalloutPanel:GetNamedChild("CountdownStart")
    start:SetText(self.GetDefaultLocaleString("CALLOUT_PANEL_COUNTDOWN_START"))
    start:SetHandler("OnClicked", function()
        self:SendCountdown()
    end)

    if self.db.calloutPanelX ~= nil and self.db.calloutPanelY ~= nil then
        ArcanumCalloutPanel:ClearAnchors()
        ArcanumCalloutPanel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.db.calloutPanelX, self.db.calloutPanelY)
    end
end

local function onWheelSelectionChanged(selected)
    for _, entry in ipairs(wheelEntries) do
        if selected and entry.name == selected.name and not entry.isCancel then
            ArcanumCalloutWheelMenuHint:SetText(ArcanumGuildHall.GetDefaultLocaleString("CALLOUT_WHEEL_SEND"))
            return
        end
    end

    ArcanumCalloutWheelMenuHint:SetText("")
end

local function setupWheelEntry(control)
    wheelSetupIndex = wheelSetupIndex + 1

    local entry = wheelEntries[wheelSetupIndex]

    control:GetNamedChild("Icon"):SetHidden(true)
    control:GetNamedChild("Name"):SetScale(ArcanumGuildHall.db.calloutWheelScale / 100)
    control:GetNamedChild("Name"):SetText(entry.isCancel
            and ("|c8A8A8A" .. entry.name .. "|r")
            or (getColorMarkup(entry.colorIndex) .. entry.name .. "|r"))
    control:SetHidden(false)
end

local function initWheel()
    wheel = ZO_RadialMenu:New(ArcanumCalloutWheelMenu, "ArcanumCalloutWheelEntry",
            "DefaultRadialMenuAnimation", "DefaultRadialMenuEntryAnimation", { "RadialMenu", WHEEL_ACTION_LAYER })
    wheel:SetCustomControlSetUpFunction(setupWheelEntry)
    wheel:SetOnSelectionChangedCallback(onWheelSelectionChanged)

    ZO_Keybindings_RegisterLabelForBindingUpdate(ArcanumCalloutWheelCyclePreviousKey, "AA_CALLOUT_WHEEL_PREVIOUS")
    ZO_Keybindings_RegisterLabelForBindingUpdate(ArcanumCalloutWheelCycleNextKey, "AA_CALLOUT_WHEEL_NEXT")

    if GetHighestPriorityActionBindingInfoFromName("AA_CALLOUT_WHEEL_PREVIOUS", false) == KEY_INVALID then
        CreateDefaultActionBind("AA_CALLOUT_WHEEL_PREVIOUS", KEY_MOUSE_LEFT)
    end

    if GetHighestPriorityActionBindingInfoFromName("AA_CALLOUT_WHEEL_NEXT", false) == KEY_INVALID then
        CreateDefaultActionBind("AA_CALLOUT_WHEEL_NEXT", KEY_MOUSE_RIGHT)
    end
end

function ArcanumGuildHall:InitializeCallouts()
    groupByName = self.db.calloutGroupAssignment
    groupOrder = self.db.calloutGroupOrder

    for _, profile in ipairs(self.db.calloutProfiles) do
        if not profile.targets then
            profile.targets = { 0, 0, 0, 0, 0, 0, 0, 0, 0 }
        end
    end
    myGroup = groupByName[GetDisplayName()] or 0

    registerConsentDialog()
    registerProfileDialogs()
    self:InitializeCalloutPanel()
    initWheel()

    for i = 1, CALLOUT_LINE_MAX do
        calloutLines[i] = CreateControlFromVirtual("ArcanumCalloutLine", ArcanumCallout, "ArcanumCalloutLine", i)
    end

    self:ApplyCalloutPosition()

    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutActivated", EVENT_PLAYER_ACTIVATED, function()
        if GetGroupSize() == 0 then
            self:ResetGroupAssignment()
            return
        end

        self:RefreshGroupTag()
        self:RefreshGroupFrames()
    end)

    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutRoleChanged", EVENT_GROUP_MEMBER_ROLE_CHANGED, requestGroupRefresh)
    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutGroupUpdate", EVENT_GROUP_UPDATE, requestGroupRefresh)
    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutMemberJoined", EVENT_GROUP_MEMBER_JOINED, requestGroupRefresh)
    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutMemberStatus", EVENT_GROUP_MEMBER_CONNECTED_STATUS, requestGroupRefresh)

    EVENT_MANAGER:RegisterForEvent(self.name .. "CalloutGroupLeft", EVENT_GROUP_MEMBER_LEFT,
            function(_, _, _, isLocalPlayer, _, memberDisplayName)
                if isLocalPlayer then
                    self:ResetGroupAssignment()
                    return
                end

                if memberDisplayName then
                    groupByName[memberDisplayName] = nil
                    groupOrder[memberDisplayName] = nil
                    saveAssignment()
                end

                requestGroupRefresh()
            end)

    if not LibGroupBroadcast then
        return
    end

    local handler = LibGroupBroadcast:RegisterHandler("ArcanumGuildHall")
    handler:SetDisplayName(self.GetDefaultLocaleString("CALLOUT_HANDLER_NAME"))
    handler:SetDescription(self.GetDefaultLocaleString("CALLOUT_HANDLER_DESCRIPTION"))

    calloutProtocol = handler:DeclareProtocol(CALLOUT_PROTOCOL_ID, CALLOUT_PROTOCOL_NAME)
    calloutProtocol:SetDisplayName(self.GetDefaultLocaleString("CALLOUT_PROTOCOL_NAME"))
    calloutProtocol:SetDescription(self.GetDefaultLocaleString("CALLOUT_PROTOCOL_DESCRIPTION"))
    calloutProtocol:AddField(LibGroupBroadcast.CreateNumericField("mode", { minValue = 0, maxValue = 2 }))
    calloutProtocol:AddField(LibGroupBroadcast.CreateNumericField("colorIndex", { minValue = 1, maxValue = #CALLOUT_COLORS }))
    calloutProtocol:AddField(LibGroupBroadcast.CreateNumericField("duration", { minValue = 0, maxValue = DURATION_MAX }))
    calloutProtocol:AddField(LibGroupBroadcast.CreateStringField("text", { maxLength = CALLOUT_TEXT_MAX, defaultValue = "" }))
    calloutProtocol:AddField(LibGroupBroadcast.CreateNumericField("target", { minValue = 0, maxValue = GROUP_COUNT_MAX }))
    calloutProtocol:OnData(function(unitTag, data)
        self:OnCalloutReceived(unitTag, data)
    end)
    calloutProtocol:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false })

    groupsProtocol = handler:DeclareProtocol(GROUPS_PROTOCOL_ID, GROUPS_PROTOCOL_NAME)
    groupsProtocol:SetDisplayName(self.GetDefaultLocaleString("GROUPS_PROTOCOL_NAME"))
    groupsProtocol:SetDescription(self.GetDefaultLocaleString("GROUPS_PROTOCOL_DESCRIPTION"))
    groupsProtocol:AddField(LibGroupBroadcast.CreateNumericField("groupCount", { minValue = GROUP_COUNT_MIN, maxValue = GROUP_COUNT_MAX }))

    for i = 1, MEMBER_ROW_MAX do
        groupsProtocol:AddField(LibGroupBroadcast.CreateNumericField("g" .. i, { minValue = 0, maxValue = GROUP_COUNT_MAX }))
    end

    groupsProtocol:OnData(function(unitTag, data)
        self:OnGroupAssignmentReceived(unitTag, data)
    end)
    groupsProtocol:Finalize({ isRelevantInCombat = false, replaceQueuedMessages = true })
end

ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_WHEEL", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_WHEEL"))
ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_PANEL", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_PANEL"))
ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_ABORT", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_ABORT"))
ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_OVERLAY", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_OVERLAY"))
ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_WHEEL_PREVIOUS", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_WHEEL_PREVIOUS"))
ZO_CreateStringId("SI_BINDING_NAME_AA_CALLOUT_WHEEL_NEXT", ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_WHEEL_NEXT"))

for i = 1, CALLOUT_SLOT_MAX do
    ZO_CreateStringId(
            "SI_BINDING_NAME_AA_CALLOUT_" .. i,
            zo_strformat(ArcanumGuildHall.GetDefaultLocaleString("BINDING_CALLOUT_SLOT"), i)
    )
end