-- TrialPositions.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

-- Single source for the runtime release identity. The canonical SemVer value
-- determines the shorter project display label and the feedback build channel.
-- Keep the manifest's ## Version and ## AddOnVersion mapped to this release.
local RELEASE_VERSION = "2.2.0"
local DISPLAY_VERSION = RELEASE_VERSION:gsub("^(%d+%.%d+)%.0(%-.*)$", "%1%2")
DISPLAY_VERSION = DISPLAY_VERSION:gsub("^(%d+%.%d+)%.0$", "%1")
local BUILD_CHANNEL = "Stable"
if RELEASE_VERSION:match("%-beta%.%d+$") then
    BUILD_CHANNEL = "Private Beta"
elseif RELEASE_VERSION:match("%-rc%.%d+$") then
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

local function isGroupRefreshPanelVisible()
    local ui = TP.UI
    return ui and ui.panelEnabled == true and ui.window ~= nil and not ui.window:IsHidden()
end

-- Group/role tracking is needed only for the assignment the user is currently
-- viewing. The built-in tab can show many saved assignments at once when no
-- mechanic is selected, but that overview is intentionally passive.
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

local function onPlayerActivated()
    -- This listener is active only while a selected assignment is visible.
    -- Without a target, the panel remains a passive overview.
    TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    TP.UI:RegisterFragment()
    -- Update zone selection now, then re-evaluate whether that trial still
    -- has an explicitly selected assignment target.
    TP.UI:HandlePlayerActivated(true)
    updateGroupEventSubscriptions()
    if isGroupRefreshPanelActive() then
        onGroupChanged()
    else
        TP.InvalidateGroupSnapshot()
    end
end

local function triggerGroupRefresh()
    -- Group listeners exist only while one assignment is selected in the
    -- visible main panel.
    if isGroupRefreshPanelActive() then
        onGroupChanged()
    else
        TP.InvalidateGroupSnapshot()
    end
end

-- Keep event callbacks separate. ESO events can have different argument
-- signatures, even though each of these events requests the same refresh.
local function onGroupMemberJoined(eventCode, characterName, displayName, isLocalPlayer)
    -- A returning member may reuse a previous account/character identity.
    -- Drop only that member's event override; the next role event can set it again.
    TP.ClearGroupMemberRoleOverride(displayName, characterName)
    TP.ClearUnresolvedGroupRoleOverrides()
    if isLocalPlayer then
        TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    end
    triggerGroupRefresh()
end

local function onGroupMemberLeft(eventCode, characterName, leaveReason, isLocalPlayer,
    isLeader, displayName)
    -- Remove cached role data for the departing member so a later roster slot
    -- cannot inherit it. When the local player leaves, no remote overrides remain relevant.
    TP.ClearUnresolvedGroupRoleOverrides()
    if isLocalPlayer then
        TP.ClearGroupRoleOverrides()
        TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    else
        TP.ClearGroupMemberRoleOverride(displayName, characterName)
    end
    triggerGroupRefresh()
end

local function onGroupRoleChanged(eventCode, unitTag, newRole)
    -- The event normally supplies a unit tag and its new role. Cache that value
    -- before scheduling the refresh so a temporarily stale role query cannot
    -- undo the change in the next group snapshot.
    local changed = TP.SetGroupMemberRoleOverride(unitTag, newRole)
    if changed ~= false then
        -- Some client/event transitions have been observed without a usable
        -- unit tag. The event is still a valid signal that role state changed:
        -- invalidate and rebuild from the roster instead of silently ignoring it.
        triggerGroupRefresh()
    end
end

local function onGroupMemberAccountNameUpdated(eventCode, unitTag, accountName)
    -- This event resolves the stable account identity for a group unit after
    -- zone/roster initialization. Promote any pending role event from the
    -- temporary unit tag before the next snapshot is built. Even without a
    -- pending override, the roster identity itself has changed and the visible
    -- list should be rebuilt once for the complete account-name event burst.
    TP.ResolveGroupMemberRoleOverride(unitTag, accountName)
    triggerGroupRefresh()
end

local function onGroupUpdate(eventCode)
    -- ZOS fires GROUP_UPDATE when the group data is fully rebuilt. Treat it as
    -- a roster synchronization boundary and coalesce it with role/member events.
    triggerGroupRefresh()
end

local function onGroupUnitLifecycle(eventCode, unitTag)
    -- A newly created group unit tag can make a pending role override resolvable.
    -- A destroyed tag must never promote identity data: it is leaving the roster.
    if eventCode == EVENT_UNIT_CREATED then
        TP.ResolveGroupMemberRoleOverride(unitTag, GetUnitDisplayName(unitTag))
    end
    triggerGroupRefresh()
end

local function onPlayerPreferredRoleChanged()
    -- ZOS fires this after UpdateSelectedLFGRole has committed the local role.
    -- Refresh only when the effective local role actually changed; a matching
    -- group-role event may already have populated the same value and scheduled
    -- the shared refresh.
    local changed = TP.SetPreferredPlayerRole(GetSelectedLFGRole())
    if changed and isGroupRefreshPanelActive() then triggerGroupRefresh() end
end

local function onGroupConnectionChanged(eventCode, unitTag, isOnline)
    -- Connection state affects which unassigned, role-confirmed players should
    -- fill vacancies. The ordinary refresh retains every valid current
    -- assignment, so an online/offline transition never reshuffles occupants.
    -- onGroupChanged invalidates the snapshot before scheduling the refresh.
    onGroupChanged()
end

local function onTrackedUnitDeathStateChanged(eventCode, unitTag, isDead)
    -- ESO's event filters restrict this callback to group units or the player.
    -- The event already supplies the new state, so no additional game-state
    -- query or full assignment refresh is needed here.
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
local preferredRoleCallbackSource = nil
local groupRuntimeActive = false
local groupRuntimeTargetKey = nil
local groupRefreshScheduled = false
local groupRefreshGeneration = 0
local GROUP_REFRESH_UPDATE_ID = "TrialPositions_GroupRefresh"

local function cancelPendingGroupRefresh()
    -- Invalidate callbacks already queued by the client before clearing state.
    -- Unregistering prevents future calls; the generation check also makes a
    -- late callback harmless after a quick close/reopen transition.
    groupRefreshGeneration = groupRefreshGeneration + 1
    EVENT_MANAGER:UnregisterForUpdate(GROUP_REFRESH_UPDATE_ID)
    groupRefreshScheduled = false
end

-- PREFERRED_ROLES is an ESOUI-internal callback object, not a supported
-- add-on API. Use it only as an optional bridge for immediate local-role updates.
-- The selected role is also read through the supported game API on activation.
local function updatePreferredRoleCallback(panelActive)
    local manager = PREFERRED_ROLES
    if panelActive then
        if preferredRoleCallbackSource == manager then return end
        if preferredRoleCallbackSource then
            preferredRoleCallbackSource:UnregisterCallback("LFGRoleChanged", onPlayerPreferredRoleChanged)
            preferredRoleCallbackSource = nil
        end
        if type(manager) == "table"
            and type(manager.RegisterCallback) == "function"
            and type(manager.UnregisterCallback) == "function" then
            manager:RegisterCallback("LFGRoleChanged", onPlayerPreferredRoleChanged)
            preferredRoleCallbackSource = manager
        end
    elseif preferredRoleCallbackSource then
        preferredRoleCallbackSource:UnregisterCallback("LFGRoleChanged", onPlayerPreferredRoleChanged)
        preferredRoleCallbackSource = nil
    end
end

updateGroupEventSubscriptions = function()
    local targetKey = isGroupRefreshPanelVisible() and getActiveAssignmentTargetKey() or nil
    local panelActive = targetKey ~= nil
    local targetChanged = targetKey ~= groupRuntimeTargetKey

    if targetChanged then
        local wasActive = groupRuntimeActive
        groupRuntimeTargetKey = targetKey
        groupRuntimeActive = panelActive
        if panelActive and not wasActive then
            -- Entering assignment-tracking mode starts with live ESO role data.
            TP.ClearGroupRoleOverrides()
            TP.SetPreferredPlayerRole(GetSelectedLFGRole())
        elseif not panelActive and wasActive then
            cancelPendingGroupRefresh()
        end
    end

    for _, registration in ipairs(GROUP_EVENT_REGISTRATIONS) do
        -- Group, role, connection and death listeners are kept only while a
        -- specific assignment is selected in the visible panel. The separate
        -- lightweight PLAYER_ACTIVATED listener remains active so automatic
        -- trial detection continues while the panel is hidden or passive.
        local shouldRegister = panelActive
        local isRegistered = registeredGroupEvents[registration.id] == true
        if shouldRegister and not isRegistered then
            EVENT_MANAGER:RegisterForEvent(registration.id, registration.event, registration.callback)
            -- Filter death-state notifications in ESO's event layer so the Lua
            -- callback only receives group units, not every NPC/player in the zone.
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

    updatePreferredRoleCallback(panelActive)

    if targetChanged and panelActive then
        -- A newly selected assignment gets one fresh snapshot. Re-rendering
        -- that same assignment must not schedule another refresh.
        onGroupChanged()
    end
end

TP.UpdateGroupEventSubscriptions = function()
    updateGroupEventSubscriptions()
end
TP.ScheduleGroupRefresh = function()
    -- A window open without a selected assignment is a passive overview.
    if isGroupRefreshPanelActive() then onGroupChanged() end
end

local function refreshGroupAssignments()
    -- One coalesced refresh updates only the explicitly selected assignment.
    -- The unselected overview and all other saved mechanics remain untouched.
    TP.InvalidateGroupSnapshot()

    if not isGroupRefreshPanelActive() then return end
    local targetKind, targetId, targetName = getActiveAssignmentTarget()
    if not targetKind then return end

    if GetGroupSize() == 0 then
        -- Keep the selected assignment visible and preserve its saved players
        -- when the group disbands; no role-based reassignment is possible.
        TP.UI:PopulateMechanicList()
        return
    end

    if targetKind == "custom" then
        TP.RefreshActiveCustomAssignments(true, targetName)
    else
        local zoneId, mechanicName = targetId, targetName
        if not TP.GetTrialData(zoneId) then return end
        local savedZone = TP.savedAssignments and TP.savedAssignments[zoneId]
        if type(savedZone) ~= "table" or type(savedZone[mechanicName]) ~= "table" then return end

        local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechanicName)
        if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
            TP.AssignKnotAssignments(mechanicName, true, true)
        elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
            TP.AssignHoFAssignments(true, true)
        elseif TP.GetMechanicAssignment(zoneId, mechanicName) then
            TP.AssignRoleAssignedMechanic(zoneId, mechanicName, true, true)
        else
            local mechPositions = TP.GetMechanicPositions(zoneId, mechanicName)
            if mechPositions then TP.AssignToPositions(zoneId, mechanicName, mechPositions) end
        end
    end

    -- Both assignment types share one UI rebuild after their targeted pass.
    TP.UI:PopulateMechanicList()
end

scheduleGroupRefresh = function()
    if groupRefreshScheduled then return end

    groupRefreshScheduled = true
    local scheduledGeneration = groupRefreshGeneration
    EVENT_MANAGER:RegisterForUpdate(GROUP_REFRESH_UPDATE_ID, 150, function()
        -- Ignore callbacks from a previous activation if ESO had already queued
        -- one while the panel was being hidden or its target was changing.
        if scheduledGeneration ~= groupRefreshGeneration then return end
        -- Make the scheduled callback one-shot; this is never a polling loop.
        EVENT_MANAGER:UnregisterForUpdate(GROUP_REFRESH_UPDATE_ID)
        groupRefreshScheduled = false

        if not isGroupRefreshPanelActive() then return end
        refreshGroupAssignments()
    end)
end

onGroupChanged = function()
    if not isGroupRefreshPanelActive() then return end
    TP.InvalidateGroupSnapshot()

    -- Keep one timer pending for the full event burst. Role events are cached
    -- immediately, so the callback can use the newest role even if more events
    -- arrive before the timer fires. Presentation-only events share this timer.
    scheduleGroupRefresh()
end

local REQUIRED_ADDON_FUNCTIONS = {
    "SetPreferredPlayerRole",
    "InvalidateGroupSnapshot",
    "ClearGroupMemberRoleOverride",
    "ClearUnresolvedGroupRoleOverrides",
    "ClearGroupRoleOverrides",
    "SetGroupMemberRoleOverride",
    "ResolveGroupMemberRoleOverride",
    "GetCustomTrialZoneId",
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
        windowOpacity = 90,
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

    -- Earlier 1.0 builds initialized every profile at the fixed 500,300
    -- position. Treat that legacy default as "never positioned by the user"
    -- so the panel opens centered once instead of preserving the old offset.
    -- Real positions saved after dragging are retained.
    local legacyPanelPosition = TP.SV.panelPosition
    if type(legacyPanelPosition) == "table"
        and tonumber(legacyPanelPosition.x) == 500
        and tonumber(legacyPanelPosition.y) == 300 then
        TP.SV.panelPosition = nil
    end

    -- Remove obsolete assignment metadata from older saved profiles.
    TP.SV.freeAssignments = nil
    if type(TP.SV.customThemes) ~= "table" then TP.SV.customThemes = {} end
    TP.SV.nextCustomThemeId = math.max(1, tonumber(TP.SV.nextCustomThemeId) or 1)
    if type(TP.SV.pendingCustomThemeName) ~= "string" then TP.SV.pendingCustomThemeName = "" end
    -- Migrate the former built-in "pink" key to its renamed Pink-dark theme.
    if TP.SV.theme == "pink" then TP.SV.theme = "pinkDark" end
    if TP.SV.theme ~= "dark" and TP.SV.theme ~= "light" and TP.SV.theme ~= "pinkDark"
        and TP.SV.theme ~= "pinkLight" and TP.SV.theme ~= "dominionYellow"
        and TP.SV.theme ~= "covenantBlue" and TP.SV.theme ~= "pactRed"
        and TP.SV.theme ~= "custom" then
        TP.SV.theme = "dark"
    end
    if TP.SV.theme == "custom" then
        local selectedExists = false
        for _, preset in ipairs(TP.SV.customThemes) do
            if preset and preset.id == TP.SV.selectedCustomTheme and type(preset.colors) == "table" then
                selectedExists = true
                break
            end
        end
        if not selectedExists then TP.SV.theme = "dark" end
    end
    TP.SV.windowOpacity = math.max(10, math.min(100, math.floor((tonumber(TP.SV.windowOpacity) or 90) + 0.5)))

    -- Retire the old manual scaling preferences. The UI now uses a fixed 100%
    -- scale for the main panel and every menu; remove obsolete saved values so
    -- they cannot affect future layouts or reappear in settings.
    TP.SV.mainUIScale = nil
    TP.SV.menuScale = nil
    TP.SV.scaleDefaultsVersion = nil
    TP.SV.menuScaleVersion = nil

    if type(TP.SV.savedAssignments) ~= "table" then TP.SV.savedAssignments = {} end
    TP.savedAssignments = TP.SV.savedAssignments

    -- Retire the unused Lucent Citadel Knot variant and preserve the renamed HM data.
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

    -- Sunspire Head&Wing was retired; remove only its obsolete saved assignment.
    local sunspireAssignments = TP.savedAssignments[TP.ZONE_IDS.SUNSPIRE]
    if type(sunspireAssignments) == "table" then
        sunspireAssignments["Head&Wing"] = nil
    end

    -- Dreadsail Reef Interrupts(HM) is now displayed Dome-first, Interrupt-second.
    -- Older saved data stored the opposite order (I.* slots first, D.* slots second),
    -- so swap the two four-slot blocks exactly once to preserve player duties.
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
        TP.SV.assignmentLayoutVersion = 2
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

    -- Initialize the local role before the first panel activation. The
    -- PREFERRED_ROLES callback is subscribed only for a visible selected assignment.
    TP.SetPreferredPlayerRole(GetSelectedLFGRole())

    -- Keep only this lightweight lifecycle event active at all times. It tracks
    -- zone changes and selected-role initialization without maintaining group
    -- roster listeners or running periodic work while the panel is unused.
    EVENT_MANAGER:RegisterForEvent("TrialPositions_PlayerActivated", EVENT_PLAYER_ACTIVATED,
        onPlayerActivated)

    -- Group/role/connection/death listeners are registered only for a visible
    -- selected assignment. The first activation reads live group state.
    updateGroupEventSubscriptions()

    EVENT_MANAGER:UnregisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED, onAddonLoaded)
