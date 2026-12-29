-- TrialPositions.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local RELEASE_VERSION = "2.4.1"
local DISPLAY_VERSION = RELEASE_VERSION
if RELEASE_VERSION:match("%-beta%.%d+$") then
    DISPLAY_VERSION = RELEASE_VERSION:gsub("%-beta%.%d+$", " Beta")
elseif RELEASE_VERSION:match("%-rc%.%d+$") then
    DISPLAY_VERSION = RELEASE_VERSION:gsub("%-rc%.%d+$", " RC")
else
    DISPLAY_VERSION = DISPLAY_VERSION:gsub("^(%d+%.%d+)%.0(%-.*)$", "%1%2")
    DISPLAY_VERSION = DISPLAY_VERSION:gsub("^(%d+%.%d+)%.0$", "%1")
end
local BUILD_CHANNEL = "Stable"
if RELEASE_VERSION:match("%-beta%.%d+$") then
    BUILD_CHANNEL = "Private Beta"
elseif RELEASE_VERSION:match("%-rc%.") then
    BUILD_CHANNEL = "Release Candidate"
end

TP.VERSION = {
    canonical = RELEASE_VERSION,
    display = DISPLAY_VERSION,
    channel = BUILD_CHANNEL,
}
TP.version = TP.VERSION.display

function TP.Toggle()
    TP.UI:Toggle()
end

local function registerKeybinds()
    ZO_CreateStringId("SI_BINDING_NAME_TRIALPOSITIONS_PANEL_KEYBIND", "Toggle TrialPositions")
end

local function registerSlashCommands()
    SLASH_COMMANDS["/tp"] = TP.Toggle
    SLASH_COMMANDS["/tpsettings"] = TP.OpenSettings
end

local onGroupChanged
local updateGroupEventSubscriptions
local scheduleGroupRefresh
local groupWasPresent = false

local function isGroupRefreshPanelVisible()
    local ui = TP.UI
    return ui and ui.panelEnabled == true and ui.window ~= nil and not ui.window:IsHidden()
end

local function getActiveAssignmentTarget()
    local ui = TP.UI

    if ui.activeTab ~= "builtIn" then return nil end
    local trialKey = ui.myAssignmentsTrialKey
    if not trialKey then return nil end
    local customMechanicId
    if trialKey == TP.NON_TRIALS_KEY then
        customMechanicId = ui.nonTrialsLastMechanicId
    else
        customMechanicId = ui.customLastMechanicId
    end

    if customMechanicId then
        local savedGroup = TP.SV and TP.SV.customAssignments
            and TP.SV.customAssignments[trialKey]
        if type(savedGroup) == "table" and type(savedGroup[customMechanicId]) == "table" then
            return "custom", trialKey, customMechanicId
        end
        return nil
    end
    if trialKey == TP.NON_TRIALS_KEY then return nil end

    local zoneId = TP.GetCustomTrialZoneId(trialKey)
    if not zoneId then zoneId = ui:GetSelectedZoneId() end
    local mechanicName = TP.lastMechanicShown
    local savedZone = zoneId and TP.savedAssignments and TP.savedAssignments[zoneId]
    if mechanicName and type(savedZone) == "table" and type(savedZone[mechanicName]) == "table" then
        return "builtIn", zoneId, mechanicName
    end
    return nil
end

local function getActiveAssignmentTargetKey()
    local kind, id, name = getActiveAssignmentTarget()
    if not kind then return nil end
    return tostring(kind) .. "\31" .. tostring(id) .. "\31" .. tostring(name)
end

local function isGroupRefreshPanelActive()
    return isGroupRefreshPanelVisible() and getActiveAssignmentTarget() ~= nil
end

local playerActivationHandled = false
local lastActivatedCharacterId

local function resetForNewSoloSession()
    TP.ClearAllPlayerAssignments()

    local ui = TP.UI
    local currentTrialZoneId = TP.GetCurrentPlayerTrialZoneId()
    local startZoneId = currentTrialZoneId or TP.ZONE_IDS.ASYLUM_SANCTORIUM

    ui.assignmentsManuallyCollapsed = false
    ui.customLastMechanicId = nil
    ui.nonTrialsLastMechanicId = nil
    ui.selectedZoneId = startZoneId
    ui.zoneSelectionSource = "zone"
    ui.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(startZoneId)
    ui.activeTab = "builtIn"
    if TP.SV then
        TP.SV.myAssignmentsTrialKey = ui.myAssignmentsTrialKey
    end

    if ui.panelEnabled == true then
        ui:Toggle()
    elseif ui.CloseCustomAssignmentChildWindows then
        ui:CloseCustomAssignmentChildWindows()
    end
    if ui.HideTransientPopups then
        ui:HideTransientPopups()
    end
    if ui.UpdateCustomTabAppearance then
        ui:UpdateCustomTabAppearance()
    end
end

local function onPlayerActivated(eventCode, isNotUIReload)
    TP.ResetTrialNameCache()
    TP.UI.lastRenderedRoster = nil
    local currentCharacterId = GetCurrentCharacterId()
    if currentCharacterId ~= nil then
        currentCharacterId = tostring(currentCharacterId)
    end

    local characterChanged = currentCharacterId ~= nil
        and lastActivatedCharacterId ~= nil
        and currentCharacterId ~= lastActivatedCharacterId
    local firstLoginActivation = not playerActivationHandled and isNotUIReload == true

    playerActivationHandled = true
    if currentCharacterId ~= nil then
        lastActivatedCharacterId = currentCharacterId
    end

    -- Reset assignments only for a new solo session, not a UI reload or zone transition.
    if firstLoginActivation or characterChanged then
        groupWasPresent = IsUnitGrouped("player")


        if not IsUnitGrouped("player") then
            resetForNewSoloSession()
        end
    end

    TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    TP.UI:RegisterFragment()


    TP.UI:HandlePlayerActivated(true)
    updateGroupEventSubscriptions()
    onGroupChanged()
end

local function onGroupMemberJoined(eventCode, characterName, displayName, isLocalPlayer)


    TP.ClearGroupMemberRoleOverride(displayName, characterName)
    TP.ClearUnresolvedGroupRoleOverrides()
    if isLocalPlayer then
        TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    end
    onGroupChanged()
end

local function onGroupMemberLeft(eventCode, characterName, leaveReason, isLocalPlayer,
    isLeader, displayName)


    TP.ClearUnresolvedGroupRoleOverrides()
    if isLocalPlayer then
        groupWasPresent = true
        TP.ClearGroupRoleOverrides()
        TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    else
        TP.ClearGroupMemberRoleOverride(displayName, characterName)
    end
    onGroupChanged()
end

local function onGroupRoleChanged(eventCode, unitTag, newRole)

    local changed = TP.SetGroupMemberRoleOverride(unitTag, newRole)
    if changed ~= false then

        onGroupChanged()
    end
end

local function onGroupMemberAccountNameUpdated(eventCode, unitTag, accountName)

    TP.ResolveGroupMemberRoleOverride(unitTag, accountName)
    onGroupChanged()
end

local function onGroupUpdate(eventCode)


    onGroupChanged(true)
end

local function onGroupUnitLifecycle(eventCode, unitTag)


    if eventCode == EVENT_UNIT_CREATED then
        TP.ResolveGroupMemberRoleOverride(unitTag, GetUnitDisplayName(unitTag))
    end
    onGroupChanged()
end

local function onGroupConnectionChanged(eventCode, unitTag, isOnline)

    onGroupChanged()
end

local function onTrackedUnitDeathStateChanged(eventCode, unitTag, isDead)

    TP.UI:RefreshDeathIndicator(unitTag, isDead)
end

local GROUP_EVENT_REGISTRATIONS = {
    {id = "TrialPositions_GroupJoined", event = EVENT_GROUP_MEMBER_JOINED,
        callback = onGroupMemberJoined},
    {id = "TrialPositions_GroupLeft", event = EVENT_GROUP_MEMBER_LEFT,
        callback = onGroupMemberLeft},
    {id = "TrialPositions_RoleChanged", event = EVENT_GROUP_MEMBER_ROLE_CHANGED,
        callback = onGroupRoleChanged},
    {id = "TrialPositions_GroupUpdated", event = EVENT_GROUP_UPDATE,
        callback = onGroupUpdate},
    {id = "TrialPositions_GroupUnitCreated", event = EVENT_UNIT_CREATED,
        callback = onGroupUnitLifecycle,
        filterType = REGISTER_FILTER_UNIT_TAG_PREFIX, filterValue = "group"},
    {id = "TrialPositions_GroupUnitDestroyed", event = EVENT_UNIT_DESTROYED,
        callback = onGroupUnitLifecycle,
        filterType = REGISTER_FILTER_UNIT_TAG_PREFIX, filterValue = "group"},
    {id = "TrialPositions_AccountNameUpdated", event = EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED,
        callback = onGroupMemberAccountNameUpdated},
    {id = "TrialPositions_GroupConnectionChanged", event = EVENT_GROUP_MEMBER_CONNECTED_STATUS,
        callback = onGroupConnectionChanged},
    {id = "TrialPositions_GroupDeathStateChanged", event = EVENT_UNIT_DEATH_STATE_CHANGED,
        callback = onTrackedUnitDeathStateChanged, filterType = REGISTER_FILTER_UNIT_TAG_PREFIX,
        filterValue = "group"},
    {id = "TrialPositions_PlayerDeathStateChanged", event = EVENT_UNIT_DEATH_STATE_CHANGED,
        callback = onTrackedUnitDeathStateChanged, filterType = REGISTER_FILTER_UNIT_TAG,
        filterValue = "player"},
}
local registeredGroupEvents = {}
local groupRuntimeActive = false
local groupRuntimeTargetKey = nil
local groupRefreshScheduled = false
local groupRefreshGeneration = 0
local GROUP_REFRESH_UPDATE_ID = "TrialPositions_GroupRefresh"

local function cancelPendingGroupRefresh()

    -- Invalidate callbacks that may still execute after cancellation.
    groupRefreshGeneration = groupRefreshGeneration + 1
    EVENT_MANAGER:UnregisterForUpdate(GROUP_REFRESH_UPDATE_ID)
    groupRefreshScheduled = false
end

updateGroupEventSubscriptions = function()
    local targetKey = isGroupRefreshPanelVisible() and getActiveAssignmentTargetKey() or nil
    local panelActive = targetKey ~= nil
    if targetKey == groupRuntimeTargetKey then return end
    groupRuntimeTargetKey = targetKey
    TP.UI.lastRenderedRoster = nil

    -- Switching active assignments needs a refresh, not new event subscriptions.
    if panelActive == groupRuntimeActive then
        if panelActive then onGroupChanged() end
        return
    end
    groupRuntimeActive = panelActive
    if panelActive then
        TP.ClearGroupRoleOverrides()
        TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    else
        groupWasPresent = false
        cancelPendingGroupRefresh()
    end

    for _, registration in ipairs(GROUP_EVENT_REGISTRATIONS) do

        local shouldRegister = panelActive
        local isRegistered = registeredGroupEvents[registration.id] == true
        if shouldRegister and not isRegistered then
            EVENT_MANAGER:RegisterForEvent(registration.id, registration.event, registration.callback)


            if registration.filterType then
                EVENT_MANAGER:AddFilterForEvent(registration.id, registration.event,
                    registration.filterType, registration.filterValue)
            end
            registeredGroupEvents[registration.id] = true
        elseif not shouldRegister and isRegistered then
            EVENT_MANAGER:UnregisterForEvent(registration.id, registration.event)
            registeredGroupEvents[registration.id] = nil
        end
    end

    if panelActive then


        onGroupChanged()
    end
end

TP.UpdateGroupEventSubscriptions = function()
    updateGroupEventSubscriptions()
end
TP.ScheduleGroupRefresh = function()

    onGroupChanged()
end

-- Skip rebuilding only for a complete roster with unchanged rendered state.
local function roster_unchanged(previous, snapshot, size)
    if not previous or #snapshot.players ~= size or #previous ~= size then return false end
    for i, member in ipairs(snapshot.players) do
        local old = previous[i]
        if member.name ~= old.name or member.unitTag ~= old.unitTag
            or not member.roleId or member.roleId ~= old.roleId
            or member.isOnline ~= old.isOnline then return false end
    end

    for _, label in ipairs(TP.UI.assignmentRowLabels or {}) do
        if label.tpAssignmentUnitTag and label.tpAssignmentIsDead ~= TP.IsGroupMemberDead(label.tpAssignmentUnitTag) then
            return false
        end
    end
    return true
end

local function refreshGroupAssignments()


    TP.InvalidateGroupSnapshot()

    if not isGroupRefreshPanelVisible() then return end
    local targetKind, targetId, targetName = getActiveAssignmentTarget()
    if not targetKind then return end

    local size = GetGroupSize()
    if size == 0 or not IsUnitGrouped("player") then
        -- Clear only after a real group-to-solo transition, not during solo browsing.
        if groupWasPresent and size == 0 and not IsUnitGrouped("player") then
            local savedGroup = targetKind == "custom"
                and TP.SV.customAssignments[targetId]
                or (targetKind == "builtIn" and TP.savedAssignments[targetId])
            local assignments = savedGroup and savedGroup[targetName]
            if type(assignments) == "table" then
                for index, row in pairs(assignments) do
                    if type(index) == "number" and type(row) == "table" then
                        row.name = "@Missing"
                        TP.NormalizeAssignmentRow(row)
                    end
                end
                TP.RefreshAssignmentDraft(targetId, targetName, assignments)
            end
            groupWasPresent = false
            TP.ClearGroupRoleOverrides()
        end
        TP.UI.lastRenderedRoster = nil
        TP.UI:PopulateMechanicList()
        return
    end
    groupWasPresent = true

    local snapshot = TP.GetGroupSnapshot()
    if roster_unchanged(TP.UI.lastRenderedRoster, snapshot, size) then return end
    local rows
    if targetKind == "custom" then
        if not TP.RefreshActiveCustomAssignments(true, targetName) then return end
        rows = TP.SV.customAssignments[targetId][targetName]
    else
        local zoneId, mechanicName = targetId, targetName
        if not TP.GetTrialData(zoneId) then return end
        local savedZone = TP.savedAssignments and TP.savedAssignments[zoneId]
        if type(savedZone) ~= "table" or type(savedZone[mechanicName]) ~= "table" then return end

        if TP.GetMechanicAssignment(zoneId, mechanicName) then
            TP.AssignRoleAssignedMechanic(zoneId, mechanicName, true, true)
        else
            local mechPositions = TP.GetMechanicPositions(zoneId, mechanicName)
            if mechPositions then TP.AssignToPositions(zoneId, mechanicName, mechPositions, true) end
        end
        rows = savedZone[mechanicName]
    end

    TP.RefreshAssignmentDraft(targetId, targetName, rows)
    TP.UI:PopulateMechanicList()
    -- Cache only complete snapshots with no newer refresh pending.
    if not groupRefreshScheduled and #snapshot.players == size then
        TP.UI.lastRenderedRoster = snapshot.players
    end
end

scheduleGroupRefresh = function()
    if groupRefreshScheduled then return end

    groupRefreshScheduled = true
    local scheduledGeneration = groupRefreshGeneration
    EVENT_MANAGER:RegisterForUpdate(GROUP_REFRESH_UPDATE_ID, 150, function()

        -- A stale callback must not clear the state of a newer refresh.
        if scheduledGeneration ~= groupRefreshGeneration then return end
        groupRefreshScheduled = false
        refreshGroupAssignments()
    end, true)
end

onGroupChanged = function(roster_only)
    TP.InvalidateGroupSnapshot()
    if not roster_only then TP.UI.lastRenderedRoster = nil end
    if not isGroupRefreshPanelActive() then return end
    if IsUnitGrouped("player") then groupWasPresent = true end
    if groupRefreshScheduled then return end

    scheduleGroupRefresh()
end

local REQUIRED_ADDON_FUNCTIONS = {
    "SetPreferredPlayerRole",
    "NormalizeAssignmentRow",
    "ResetTrialNameCache",
    "GetTrialDisplayName",
    "SafeIdCounter",
    "TransferChecksum",
    "TransferHexEncode",
    "TransferHexDecode",
    "InvalidateGroupSnapshot",
    "ClearGroupMemberRoleOverride",
    "ClearUnresolvedGroupRoleOverrides",
    "ClearGroupRoleOverrides",
    "SetGroupMemberRoleOverride",
    "ResolveGroupMemberRoleOverride",
    "GetCustomTrialZoneId",
    "GetCustomTrialKeyForZone",
    "ClearAllPlayerAssignments",
    "GetTrialData",
    "GetMechanicAssignmentStrategy",
    "GetMechanicAssignment",
    "AssignKnotAssignments",
    "AssignHoFAssignments",
    "AssignRoleAssignedMechanic",
    "GetMechanicPositions",
    "AssignToPositions",
    "InitializeCustomAssignments",
    "InitializeSettings",
    "OpenSettings",
}

local REQUIRED_UI_METHODS = {
    "Create",
    "Toggle",
    "RegisterFragment",
    "HandlePlayerActivated",
    "RefreshDeathIndicator",
    "PopulateMechanicList",
    "BuildTrialRows",
    "BuildManagementRows",
    "AppendCustomRows",
    "GetSelectedCustomMechanicId",
    "GetSelectedZoneId",
}

local function validateRequiredDependencies()
    assert(type(TP.UI) == "table", "TrialPositions: required UI module did not load; check the manifest load order.")
    for _, name in ipairs(REQUIRED_ADDON_FUNCTIONS) do
        assert(type(TP[name]) == "function",
            "TrialPositions: required function TP." .. name .. " is unavailable; check the manifest load order.")
    end
    for _, name in ipairs(REQUIRED_UI_METHODS) do
        assert(type(TP.UI[name]) == "function",
            "TrialPositions: required UI method TP.UI." .. name .. " is unavailable; check the manifest load order.")
    end
    for _, registration in ipairs(GROUP_EVENT_REGISTRATIONS) do
        assert(registration.event ~= nil,
            "TrialPositions: required ESO event for " .. registration.id .. " is unavailable; check APIVersion.")
        if registration.filterType then
            assert(registration.filterValue ~= nil,
                "TrialPositions: required ESO event filter for " .. registration.id .. " is unavailable; check APIVersion.")
        end
    end
end

local function onAddonLoaded(event, addonName)
    if addonName ~= "TrialPositions" then return end

    validateRequiredDependencies()

    TP.SV = ZO_SavedVars:NewAccountWide("TrialPositions_SavedVars", 1, nil, {
        version = 1,
        savedAssignments = {},
        theme = "dark",
        windowOpacity = 95,
        showAssignmentChatButton = true,
        customThemes = {},
        selectedCustomTheme = nil,
        nextCustomThemeId = 1,
        pendingCustomThemeName = "",
        customTrials = {},
        customMechanics = {},
        customAssignments = {},
        customAssignmentTrash = {},
        nextCustomMechanicId = 1,
        assignmentLayoutVersion = 1,
    }, GetWorldName())

    local legacyPanelPosition = TP.SV.panelPosition
    if type(legacyPanelPosition) == "table"
        and tonumber(legacyPanelPosition.x) == 500
        and tonumber(legacyPanelPosition.y) == 300 then
        TP.SV.panelPosition = nil
    end


    TP.SV.freeAssignments = nil
    if type(TP.SV.customThemes) ~= "table" then TP.SV.customThemes = {} end
    if type(TP.SV.customThemeTrash) ~= "table" then TP.SV.customThemeTrash = {} end
    TP.SV.nextCustomThemeId = TP.SafeIdCounter(TP.SV.nextCustomThemeId)
    if type(TP.SV.pendingCustomThemeName) ~= "string" then TP.SV.pendingCustomThemeName = "" end

    if TP.SV.theme == "pink" then TP.SV.theme = "pinkDark" end
    if TP.SV.theme ~= "custom" and not TP.Themes:IsBuiltIn(TP.SV.theme) then
        TP.SV.theme = "dark"
    end
    if TP.SV.theme == "custom" then
        local selectedExists = false
        for _, preset in ipairs(TP.SV.customThemes) do
            if type(preset) == "table" and preset.id == TP.SV.selectedCustomTheme and type(preset.colors) == "table" then
                selectedExists = true
                break
            end
        end
        if not selectedExists then TP.SV.theme = "dark" end
    end

    TP.SV.mainUIScale = nil
    TP.SV.menuScale = nil
    TP.SV.scaleDefaultsVersion = nil
    TP.SV.menuScaleVersion = nil

    if type(TP.SV.savedAssignments) ~= "table" then TP.SV.savedAssignments = {} end
    TP.savedAssignments = TP.SV.savedAssignments


    local lucentAssignments = TP.savedAssignments[TP.ZONE_IDS.LUCENT_CITADEL]
    if type(lucentAssignments) == "table" then
        local legacyKnotHM = lucentAssignments["Knot (THHT)"]
        if type(lucentAssignments[TP.MECHANIC_KEYS.KNOT_HM]) ~= "table"
            and type(legacyKnotHM) == "table" then
            lucentAssignments[TP.MECHANIC_KEYS.KNOT_HM] = legacyKnotHM
        end
        lucentAssignments["Knot (THHT)"] = nil
        lucentAssignments["Knot (TTHH)"] = nil
    end


    local sunspireAssignments = TP.savedAssignments[TP.ZONE_IDS.SUNSPIRE]
    if type(sunspireAssignments) == "table" then
        sunspireAssignments["Head&Wing"] = nil
    end

    local assignmentLayoutVersion = tonumber(TP.SV.assignmentLayoutVersion) or 1
    if assignmentLayoutVersion < 2 then
        local dreadsailAssignments = TP.savedAssignments[TP.ZONE_IDS.DREADSAIL_REEF]
        local interruptAssignments = type(dreadsailAssignments) == "table"
            and dreadsailAssignments["Interrupts(HM)"] or nil
        if type(interruptAssignments) == "table" then
            for slotIndex = 1, 4 do
                interruptAssignments[slotIndex], interruptAssignments[slotIndex + 4] =
                    interruptAssignments[slotIndex + 4], interruptAssignments[slotIndex]
            end
        end
    end
    if assignmentLayoutVersion < 3 then
        local positions = type(sunspireAssignments) == "table" and sunspireAssignments["Positions(HM)"]
        if type(positions) == "table" then
            -- Keep numbered DPS assignments and locks when prepending the two healers.
            for i = 8, 1, -1 do
                positions[i + 2] = positions[i]
            end
            positions[1], positions[2] = {}, {}
            TP.NormalizeAssignmentRow(positions[1]).position = "Orange 1"
            TP.NormalizeAssignmentRow(positions[2]).position = "Orange 2"
        end
    end
    if assignmentLayoutVersion < 4 then
        local rows = type(sunspireAssignments) == "table" and sunspireAssignments["Head&Wing(HM)"]
        if type(rows) == "table" then
            -- Shift Wing first so moving Head cannot overwrite the first Wing DPS.
            for i = 8, 5, -1 do
                rows[i + 2] = rows[i]
            end
            for i = 4, 1, -1 do
                rows[i + 1] = rows[i]
            end
            rows[1] = TP.NormalizeAssignmentRow({position = "Head"})
            rows[6] = TP.NormalizeAssignmentRow({position = "Wing"})
        end
        TP.SV.assignmentLayoutVersion = 4
    end

    TP.SV.savedAssignments = TP.savedAssignments
    TP.freeAssignments = nil

    TP.UI:Create()
    TP.InitializeCustomAssignments()
    assert(type(TP.RefreshActiveCustomAssignments) == "function",
        "TrialPositions: required custom-assignment initializer did not expose TP.RefreshActiveCustomAssignments.")
    TP.InitializeSettings()
    registerKeybinds()
    registerSlashCommands()

    TP.SetPreferredPlayerRole(GetSelectedLFGRole())

    EVENT_MANAGER:RegisterForEvent("TrialPositions_PlayerActivated", EVENT_PLAYER_ACTIVATED,
        onPlayerActivated)

    updateGroupEventSubscriptions()

    EVENT_MANAGER:UnregisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED, onAddonLoaded)
