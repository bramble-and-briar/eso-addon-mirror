-- TrialPositions.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

function TP.Toggle()
    if TP.UI and TP.UI.Toggle then
        TP.UI:Toggle()
    end
end

local function resolveManifestVersion()
    -- ESO does not expose the manifest's human-readable `## Version` string to
    -- add-on Lua. It does expose the numeric `## AddOnVersion` through the
    -- official AddOnManager API. Current releases encode major * 10000 + minor
    -- * 100 + patch (1.0.1 = 10001). Values below 10000 use the legacy
    -- major * 100 + minor encoding (1.0 = 100).
    if type(GetAddOnManager) ~= "function" then return nil end
    local manager = GetAddOnManager()
    if not manager or type(manager.GetNumAddOns) ~= "function"
        or type(manager.GetAddOnInfo) ~= "function"
        or type(manager.GetAddOnVersion) ~= "function" then
        return nil
    end

    for index = 1, manager:GetNumAddOns() do
        local addonName = manager:GetAddOnInfo(index)
        if addonName == "TrialPositions" then
            local encodedVersion = tonumber(manager:GetAddOnVersion(index))
            if encodedVersion and encodedVersion > 0 then
                if encodedVersion >= 10000 then
                    local major = math.floor(encodedVersion / 10000)
                    local minor = math.floor(encodedVersion / 100) % 100
                    local patch = encodedVersion % 100
                    return string.format("%d.%d.%d", major, minor, patch)
                end

                local major = math.floor(encodedVersion / 100)
                local minor = encodedVersion % 100
                return string.format("%d.%d", major, minor)
            end
            return nil
        end
    end
    return nil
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

local function onPlayerActivated()
    if TP.InvalidateGroupSnapshot then TP.InvalidateGroupSnapshot() end
    if TP.UI and TP.UI.RegisterFragment then
        TP.UI:RegisterFragment()
    end
    if TP.UI and TP.UI.HandlePlayerActivated then
        TP.UI:HandlePlayerActivated()
    end
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end

    -- Show the welcome message once per account/server profile, on first login.
    -- This is deliberately separate from opening the panel, so /tp and the keybind
    -- never produce extra chat messages.
    if TP.SV and TP.SV.welcomeShown ~= true then
        TP.SV.welcomeShown = true
        TP.msg("Welcome to TrialPositions!")
        TP.msg("TrialPositions automatically assigns trial mechanics based on your group roles.")
        TP.msg("Open the panel with /tp, or set a keybind in Settings > Controls > "
            .. "Keybindings > Add-Ons > TrialPositions.")
    end
end

local function triggerGroupRefresh()
    if onGroupChanged then onGroupChanged() end
end

-- Keep event callbacks separate. ESO events can have different argument
-- signatures, even though each of these events requests the same refresh.
local function onGroupMemberJoined(eventCode, characterName)
    triggerGroupRefresh()
end

local function onGroupMemberLeft(eventCode, characterName, leaveReason)
    -- LeaveReason also covers removals initiated by a group kick.
    triggerGroupRefresh()
end

local function onGroupRoleChanged(eventCode, unitTag)
    triggerGroupRefresh()
end

local function onGroupConnectionChanged(eventCode, unitTag, isOnline)
    triggerGroupRefresh()
end

local GROUP_EVENT_REGISTRATIONS = {
    {id = "TrialPositions_GroupJoined", event = EVENT_GROUP_MEMBER_JOINED,
        callback = onGroupMemberJoined, neededWithoutGroup = true},
    {id = "TrialPositions_GroupLeft", event = EVENT_GROUP_MEMBER_LEFT,
        callback = onGroupMemberLeft},
    {id = "TrialPositions_RoleChanged", event = EVENT_GROUP_MEMBER_ROLE_CHANGED,
        callback = onGroupRoleChanged},
    {id = "TrialPositions_GroupConnectionChanged", event = EVENT_GROUP_MEMBER_CONNECTED_STATUS,
        callback = onGroupConnectionChanged},
}
local registeredGroupEvents = {}

updateGroupEventSubscriptions = function()
    local ui = TP.UI
    local panelActive = ui and ui.panelEnabled == true and ui.window ~= nil
        and not ui.window:IsHidden()
    local grouped = type(GetGroupSize) == "function" and GetGroupSize() > 0

    for _, registration in ipairs(GROUP_EVENT_REGISTRATIONS) do
        local shouldRegister = panelActive and (grouped or registration.neededWithoutGroup)
        local isRegistered = registeredGroupEvents[registration.id] == true
        if shouldRegister and not isRegistered and registration.event then
            EVENT_MANAGER:RegisterForEvent(registration.id, registration.event, registration.callback)
            registeredGroupEvents[registration.id] = true
        elseif not shouldRegister and isRegistered then
            EVENT_MANAGER:UnregisterForEvent(registration.id, registration.event)
            registeredGroupEvents[registration.id] = nil
        end
    end
end

TP.UpdateGroupEventSubscriptions = function()
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end
end
TP.ScheduleGroupRefresh = function()
    if onGroupChanged then onGroupChanged() end
end

local function refreshGroupAssignments()
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end
    -- One debounced refresh handles roster changes, role changes and online
    -- state changes. Invalidate once, then let all assignment modules reuse
    -- the same snapshot until the next event burst.
    if TP.InvalidateGroupSnapshot then TP.InvalidateGroupSnapshot() end

    if TP.RefreshActiveCustomAssignments then
        TP.RefreshActiveCustomAssignments(true)
    end

    if not TP.UI or not TP.UI.window or TP.UI.window:IsHidden() then
        return
    end

    if GetGroupSize() == 0 then
        -- Keep the panel available in the overworld and preserve saved
        -- assignments when the group disbands.
        TP.UI:PopulateMechanicList()
        return
    end

    local currentZoneId = TP.UI:GetSelectedZoneId()
    local trialData = TP.GetTrialData(currentZoneId)
    if not trialData then
        TP.UI:PopulateMechanicList()
        return
    end

    local savedZone = TP.savedAssignments and TP.savedAssignments[currentZoneId]
    if not savedZone then
        TP.UI:PopulateMechanicList()
        return
    end

    local currentMechKey = TP.lastMechanicShown
    if not currentMechKey or not savedZone[currentMechKey] then
        for _, mechanicName in ipairs(TP.GetMechanicOrder(currentZoneId) or {}) do
            if savedZone[mechanicName] then
                currentMechKey = mechanicName
                break
            end
        end
    end

    -- Preserve the existing interaction model: only refresh the mechanic that
    -- is currently selected (or the first previously saved mechanic). The data
    -- refresh is silent and the UI is rebuilt once after the assignment update.
    if currentMechKey then
        local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, currentMechKey)
        if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
            TP.AssignKnotAssignments(currentMechKey, true, true)
        elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
            TP.AssignHoFAssignments(true, true)
        elseif TP.GetMechanicAssignment(currentZoneId, currentMechKey) then
            TP.AssignRoleAssignedMechanic(currentZoneId, currentMechKey, true, true)
        else
            local mechPositions = TP.GetMechanicPositions(currentZoneId, currentMechKey)
            if mechPositions then
                TP.AssignToPositions(currentZoneId, currentMechKey, mechPositions)
            end
        end
    end

    -- Custom assignments and the selected built-in mechanic share the same
    -- one-per-burst UI rebuild.
    TP.UI:PopulateMechanicList()
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end
end

local groupRefreshScheduled = false
onGroupChanged = function()
    if TP.InvalidateGroupSnapshot then TP.InvalidateGroupSnapshot() end
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end
    if groupRefreshScheduled then return end

    groupRefreshScheduled = true
    local function runRefresh()
        groupRefreshScheduled = false
        refreshGroupAssignments()
    end

    -- Group membership changes may emit several related events in the same
    -- frame. A short coalescing window avoids duplicate roster scans and UI
    -- rebuilds; the fallback remains synchronous on clients without helper.
    if type(zo_callLater) == "function" then
        zo_callLater(runRefresh, 100)
    else
        runRefresh()
    end
end

local function onAddonLoaded(event, addonName)
    if addonName ~= "TrialPositions" then return end

    TP.version = resolveManifestVersion() or "unknown"

    math.randomseed(GetTimeStamp())
    for _ = 1, 3 do math.random() end

    TP.SV = ZO_SavedVars:NewAccountWide("TrialPositions_SavedVars", 1, nil, {
        version = 1,
        savedAssignments = {},
        welcomeShown = false,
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

    if TP.UI and TP.UI.Create then TP.UI:Create() end
    if TP.InitializeCustomAssignments then TP.InitializeCustomAssignments() end
    if TP.InitializeSettings then TP.InitializeSettings() end
    registerKeybinds()
    registerSlashCommands()

    EVENT_MANAGER:RegisterForEvent("TrialPositions_PlayerActivated", EVENT_PLAYER_ACTIVATED, onPlayerActivated)

    -- Group listeners are active only while the panel is shown. The join event
    -- remains enabled while solo; leave/role/connection listeners are added
    -- only while grouped, avoiding unnecessary background callbacks.
    if updateGroupEventSubscriptions then updateGroupEventSubscriptions() end

    EVENT_MANAGER:UnregisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED, onAddonLoaded)
