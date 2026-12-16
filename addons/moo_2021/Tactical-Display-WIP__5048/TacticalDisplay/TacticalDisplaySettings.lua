TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Settings = TacticalDisplay.Settings or {}
local _Settings = TacticalDisplay.Settings

local _Base = TacticalDisplay.Base
local _Data = TacticalDisplay.Data
local _Inspector = TacticalDisplay.Inspector
local _Notice = TacticalDisplay.Notice
local _Panel = TacticalDisplay.Panel
local _Refresh = TacticalDisplay.Refresh

local _LibAddonMenu2 = LibAddonMenu2

local _CountTable = TacticalDisplay.Utilities.CountTable
local _FillDefaults = TacticalDisplay.Utilities.FillDefaults

local _config
local _defaults = {
    enabled = true,
    debugLog = false,
    minDamage = 400,
    testMode = false,
    signatureTTL = 600,
    noticeEnabled = true,
    panelEnabled = true,
    panelActiveDuration = 2,
    panelVisibleDuration = 60,
    refreshEnabled = true,
}

local SAVED_VARS_VERSION = 3

local function ApplySettings()
    if _config.enabled then
        _Base.Enable()
    else
        _Base.Disable()
    end

    if _config.enabled then
        _Data.Enable()
    else
        _Data.Disable()
    end

    if _config.enabled and _config.noticeEnabled then
        _Notice.Enable()
    else
        _Notice.Disable()
    end

    if _config.enabled and _config.panelEnabled then
        _Panel.Enable()
    else
        _Panel.Disable()
    end

    if _config.enabled and _config.refreshEnabled then
        _Refresh.Enable()
    else
        _Refresh.Disable()
    end
end

local function RebuildDBAndApply()
    _Base.RebuildDB()

    -- apply DoT changes
    if _config.enabled then
        _Data.Disable()
        _Data.Enable()
    end
end

local function UpdateParameters()
    _Base.UpdateParameters(_config.debugLog)
    _Data.UpdateParameters(_config.debugLog, _config.minDamage, _config.testMode, _config.signatureTTL)
    _Notice.UpdateParameters(_config.debugLog)
    _Panel.UpdateParameters(_config.panelActiveDuration, _config.panelVisibleDuration)
    _Refresh.UpdateParameters(_config.debugLog)
end

local function CreateSettingsUI()
    _LibAddonMenu2:RegisterAddonPanel("TacticalDisplayOptions", {
        type = "panel",
        name = "Tactical Display",
        displayName = "Tactical Display",
        author = "moo",
        registerForRefresh = true,
        registerForDefaults = true,
    })

    _LibAddonMenu2:RegisterOptionControls("TacticalDisplayOptions", {
        {
            type = "checkbox",
            name = "Enable Combat Tracking",
            getFunc = function()
                return _config.enabled
            end,
            setFunc = function(enabled)
                _config.enabled = enabled
                ApplySettings()
            end,
        },
        {
            type = "submenu",
            name = "Combat Details",
            disabled = function()
                return not _config.enabled
            end,
            controls = {
                {
                    type = "slider",
                    name = "Minimum damage to track",
                    min = 0,
                    max = 2000,
                    disabled = function()
                        return not _config.enabled
                    end,
                    getFunc = function()
                        return _config.minDamage
                    end,
                    setFunc = function(value)
                        _config.minDamage = value
                        UpdateParameters()
                    end,
                },
                {
                    type = "slider",
                    name = "How long to keep signatures, in received attacks",
                    min = 20,
                    max = 2000,
                    disabled = function()
                        return not _config.enabled
                    end,
                    getFunc = function()
                        return _config.signatureTTL
                    end,
                    setFunc = function(value)
                        _config.signatureTTL = value
                        UpdateParameters()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Opponents Panel",
            disabled = function()
                return not _config.enabled
            end,
            controls = {
                {
                    type = "checkbox",
                    name = "Enable Panel",
                    getFunc = function()
                        return _config.panelEnabled
                    end,
                    setFunc = function(enabled)
                        _config.panelEnabled = enabled
                        ApplySettings()
                    end,
                },
                {
                    type = "slider",
                    name = "How long to highlight recent opponents, in seconds",
                    min = 2,
                    max = 30,
                    disabled = function()
                        return not _config.panelEnabled
                    end,
                    getFunc = function()
                        return _config.panelActiveDuration
                    end,
                    setFunc = function(value)
                        _config.panelActiveDuration = value
                        UpdateParameters()
                    end,
                },
                {
                    type = "slider",
                    name = "How long to keep recent opponents, in seconds",
                    min = 30,
                    max = 600,
                    disabled = function()
                        return not _config.panelEnabled
                    end,
                    getFunc = function()
                        return _config.panelVisibleDuration
                    end,
                    setFunc = function(value)
                        _config.panelVisibleDuration = value
                        UpdateParameters()
                    end,
                },
                {
                    type = "button",
                    name = "Reset panel layout",
                    disabled = function()
                        return not _config.panelEnabled
                    end,
                    func = function()
                        _Panel.ResetLayout()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Threat Notice",
            disabled = function()
                return not _config.enabled
            end,
            controls = {
                {
                    type = "checkbox",
                    name = "Flash screen on Corrosive Armor / Onslaught",
                    getFunc = function()
                        return _config.noticeEnabled
                    end,
                    setFunc = function(enabled)
                        _config.noticeEnabled = enabled
                        ApplySettings()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Auto Refresh Opponents",
            disabled = function()
                return not _config.enabled or not _config.panelEnabled
            end,
            controls = {
                {
                    type = "checkbox",
                    name = "Pin BG opponents when opening scoreboard",
                    getFunc = function()
                        return _config.refreshEnabled
                    end,
                    setFunc = function(enabled)
                        _config.refreshEnabled = enabled
                        ApplySettings()
                    end,
                },
            },
        },
        {
            type = "submenu",
            name = "Debug Functions",
            disabled = function()
                return not _config.enabled
            end,
            controls = {
                {
                    type = "checkbox",
                    name = "Enable Logging to Chat",
                    getFunc = function()
                        return _config.debugLog
                    end,
                    setFunc = function(enabled)
                        _config.debugLog = enabled
                        UpdateParameters()
                    end,
                },
                {
                    type = "checkbox",
                    name = "Enable Test Mode for development",
                    getFunc = function()
                        return _config.testMode
                    end,
                    setFunc = function(enabled)
                        _config.testMode = enabled
                        UpdateParameters()
                        ApplySettings()
                    end,
                },
                {
                    type = "button",
                    name = "Inspect opponents",
                    func = function()
                        _Inspector.Show()
                    end,
                },
                {
                    type = "description",
                    name = "Game database",
                    title = "Game database",
                    text = function()
                        local numHiddenAbilities = _CountTable(_Base.HIDDEN_ABILITIES)
                        local numTrackedDoTs = _CountTable(_Base.TRACKED_DOT_ABILITIES)
                        local numSignatureAbilities = _CountTable(_Base.SIGNATURE_ABILITIES)
                        local numMeasurablePlayerAbilities = _CountTable(_Base.MEASURABLE_PLAYER_ABILITIES)
                        return ("Hidden abilities: %d\nTracked DoTs: %d\nSignature ablities: %d\nMeasurable abilities: %d")
                            :format(numHiddenAbilities, numTrackedDoTs, numSignatureAbilities,
                                numMeasurablePlayerAbilities)
                    end,
                    width = "full",
                },
                {
                    type = "button",
                    name = "Rebuild game database",
                    func = function()
                        RebuildDBAndApply()
                    end,
                },
            },
        },
    })
end

function _Settings.CreateSavedVars()
    local savedVars = ZO_SavedVars:NewAccountWide("TacticalDisplaySavedVariables", SAVED_VARS_VERSION, nil, {})
    return savedVars, savedVars.settings and savedVars.settings.debugLog
end

function _Settings.Initialize(savedVars, debug)
    savedVars.settings = savedVars.settings or _defaults
    _config = savedVars.settings
    _FillDefaults(_config, _defaults)

    CreateSettingsUI()
    UpdateParameters()
    ApplySettings()
end
