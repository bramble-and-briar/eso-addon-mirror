-- TrialPositions.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local RELEASE_VERSION = "2.5.0"
local DISPLAY_VERSION = RELEASE_VERSION:gsub("^(%d+%.%d+)%.0(.*)$", "%1%2")
local BUILD_CHANNEL = "Stable"
if RELEASE_VERSION:match(" Beta$") then
    BUILD_CHANNEL = "Private Beta"
elseif RELEASE_VERSION:match(" RC$") then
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
    "GetGroupMemberByName",
    "GetAssignmentPlayerStatus",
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
    "RefreshAssignmentRows",
    "UpdateAssignmentLabel",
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
    assert(type(TP.GroupRuntime) == "table" and type(TP.GroupRuntime.ValidateEvents) == "function"
        and type(TP.GroupRuntime.OnPlayerActivated) == "function" and type(TP.GroupRuntime.IsActive) == "function",
        "TrialPositions: group runtime module did not load; check the manifest load order.")
    TP.GroupRuntime.ValidateEvents()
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
        TP.GroupRuntime.OnPlayerActivated)

    TP.UpdateGroupEventSubscriptions()

    EVENT_MANAGER:UnregisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent("TrialPositions", EVENT_ADD_ON_LOADED, onAddonLoaded)
