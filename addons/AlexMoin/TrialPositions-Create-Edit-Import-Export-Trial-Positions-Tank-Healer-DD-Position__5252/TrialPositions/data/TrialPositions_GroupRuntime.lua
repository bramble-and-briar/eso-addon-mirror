-- TrialPositions_GroupRuntime.lua
-- Visible-panel event subscriptions and coalesced roster refresh.

local TP = TrialPositions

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
    onGroupChanged(true) -- Activation may change context even with the same roster.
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
    onGroupChanged()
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
    onGroupChanged(true)
end

-- Distinguish an unchanged roster from a pure connection-state change.
-- Incomplete snapshots and unresolved roles stay conservative. If only
-- connection changed, the existing row updater also reads live death status.
local function compareRoster(previous, snapshot, size)
    if not previous or #snapshot.players ~= size or #previous ~= size then return nil end
    local connectionChanged = false
    for i, member in ipairs(snapshot.players) do
        local old = previous[i]
        if member.name ~= old.name or member.unitTag ~= old.unitTag
            or not member.roleId or member.roleId ~= old.roleId then return nil end
        if member.isOnline ~= old.isOnline then connectionChanged = true end
    end
    if connectionChanged then return "connection" end
    for _, label in ipairs(TP.UI.assignmentRowLabels or {}) do
        if label.tpAssignmentUnitTag and label.tpAssignmentIsDead ~= TP.IsGroupMemberDead(label.tpAssignmentUnitTag) then
            return nil
        end
    end
    return "unchanged"
end

-- A connection change only affects candidate priority, not an already filled
-- valid layout. Verify that every existing row is still normalized, unique,
-- bound to the current view and valid for its role. Otherwise use the full
-- assignment model (in particular, online-first filling of empty slots).
local function canRefreshConnectionOnly(kind, targetId, targetName, rows, snapshot)
    if type(rows) ~= "table" or #rows == 0 then return false end
    local labels = TP.UI.assignmentRowLabels
    if not labels or #labels ~= #rows then return false end
    local mechanic, positions
    if kind == "custom" then
        mechanic = TP.Custom.Model.findMechanic(targetId, targetName)
        positions = mechanic and mechanic.positions
    else
        positions = TP.GetMechanicPositions(targetId, targetName)
    end
    if type(positions) ~= "table" or #positions ~= #rows then return false end
    local seen = {}
    for i, row in ipairs(rows) do
        if type(row) ~= "table" then return false end
        local member = snapshot.byName[row.name]
        local label = labels[i]
        local binding = label and label.tpBinding
        if not member or not member.roleId or seen[row.name]
            or type(row.manual) ~= "boolean" or type(row.locked) ~= "boolean"
            or row.override ~= nil or (row.manual and not row.locked)
            or not label or label.tpAssignmentPlayerName ~= row.name or not binding
            or (kind == "custom" and binding.assignment ~= row)
            or (kind == "builtIn" and binding.entry ~= row)
            or row.assignedRole ~= member.role then return false end
        if kind == "custom" then
            local definition = positions[i]
            if type(definition) ~= "table" or TP.Custom.Model.normalizeRequiredRole(definition.role) ~= definition.role
                or row.position ~= definition.name or row.role ~= definition.role then return false end
            if not row.locked and not row.manual and definition.role ~= "any"
                and definition.role ~= member.role then return false end
        else
            if row.position ~= positions[i] then return false end
            if not row.locked and not row.manual
                and TP.GetRequiredRoleForPosition(targetId, targetName, i) ~= member.roleId then return false end
        end
        seen[row.name] = true
    end
    return true
end

local function activeRows(kind, targetId, targetName)
    local savedGroup = kind == "custom" and TP.SV.customAssignments[targetId]
        or (kind == "builtIn" and TP.savedAssignments[targetId])
    return type(savedGroup) == "table" and savedGroup[targetName] or nil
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
    local change = compareRoster(TP.UI.lastRenderedRoster, snapshot, size)
    if change == "unchanged" then return end
    if change == "connection" then
        local existing = activeRows(targetKind, targetId, targetName)
        if canRefreshConnectionOnly(targetKind, targetId, targetName, existing, snapshot)
            and TP.UI:RefreshAssignmentRows(targetKind, targetId, targetName, existing) then
            if targetKind == "custom" then TP.lastCustomMechanicShown = targetName end
            TP.RefreshAssignmentDraft(targetId, targetName, existing)
            if not groupRefreshScheduled then TP.UI.lastRenderedRoster = snapshot.players end
            return
        end
    end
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
    if not TP.UI:RefreshAssignmentRows(targetKind, targetId, targetName, rows) then
        TP.UI:PopulateMechanicList()
    end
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

onGroupChanged = function(forceRefresh)
    TP.InvalidateGroupSnapshot()
    if forceRefresh then TP.UI.lastRenderedRoster = nil end
    if not isGroupRefreshPanelActive() then return end
    if IsUnitGrouped("player") then groupWasPresent = true end
    if groupRefreshScheduled then return end

    scheduleGroupRefresh()
end

TP.GroupRuntime = {}
TP.GroupRuntime.OnPlayerActivated = onPlayerActivated
function TP.GroupRuntime.IsActive() return groupRuntimeActive end
function TP.GroupRuntime.ValidateEvents()
    for _, registration in ipairs(GROUP_EVENT_REGISTRATIONS) do
        assert(registration.event ~= nil,
            "TrialPositions: required ESO event for " .. registration.id .. " is unavailable; check APIVersion.")
        if registration.filterType then
            assert(registration.filterValue ~= nil,
                "TrialPositions: required ESO event filter for " .. registration.id .. " is unavailable; check APIVersion.")
        end
    end
end
