local ME = AllinOne
local AR = {}
ME.Antiquity = AR
AR.featureName = "Antiquities"
AR.share = {}
local Shared = AR.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.SUBMENU_ICON   = "EsoUI/Art/Journal/Gamepad/GP_journal_tabIcon_antiquities.dds"
Shared.POPUP_ICON     = "EsoUI/Art/Journal/Gamepad/GP_journal_tabIcon_antiquities.dds"

Shared.CHECK_DELAY_MS = 3000
Shared.WAIT_MS        = 1000

Shared.POPUP_WIDTH    = 640
Shared.POPUP_HEIGHT   = 170
local POPUP_Y        = -335
Shared.POPUP_ICON_SIZE = 40
Shared.POPUP_GAP      = 10
Shared.POPUP_PAD      = 44
Shared.POPUP_PAD_Y    = 20
Shared.POPUP_LINE_GAP = 10
Shared.POPUP_CORNER   = 14

Shared.MOVE_SPEED  = 500
Shared.SCALE_SPEED = 40
Shared.SIZE_MIN    = 50
Shared.SIZE_MAX    = 200

Shared.TIMER_NAME = ME.name .. "_AntiquityTimer"
Shared.WAIT_NAME  = ME.name .. "_AntiquityWait"
Shared.TICK_NAME  = ME.name .. "_AntiquityTick"
Shared.TICK_MS    = 100

Shared.EYE_FALLBACK_ID = 8006
Shared.EYE_CONFIRM_MS  = 1200
Shared.EYE_RETRY_MS    = 1000
Shared.EYE_SAFETY_MS   = 5000
Shared.EYE_RETRY_NAME  = ME.name .. "_AntiquityEyeRetry"
Shared.EYE_SAFETY_NAME = ME.name .. "_AntiquityEyeSafety"
Shared.EYE_EVENT_NAME  = ME.name .. "_AntiquityEye"

Shared.EYE_WAIT_REASONS = {
    "COLLECTIBLE_USAGE_BLOCK_REASON_IN_COMBAT",
    "COLLECTIBLE_USAGE_BLOCK_REASON_MOUNT_IN_COMBAT",
    "COLLECTIBLE_USAGE_BLOCK_REASON_ON_MOUNT",
    "COLLECTIBLE_USAGE_BLOCK_REASON_IN_WATER",
    "COLLECTIBLE_USAGE_BLOCK_REASON_IN_AIR",
    "COLLECTIBLE_USAGE_BLOCK_REASON_DEAD",
    "COLLECTIBLE_USAGE_BLOCK_REASON_COLLECTIBLE_ALREADY_QUEUED",
    "COLLECTIBLE_USAGE_BLOCK_REASON_BLOCKED_BY_EFFECT",
}

Shared.JOURNAL_SCENE    = "gamepad_antiquity_journal"
Shared.TRAVEL_WINDOW_MS = 30000
local JOURNAL_DELAY_MS = 1500

AR.defaults = {
    antiquityEnabled      = false,
    antiquityCheckLogin   = true,
    antiquityCheckZone    = false,
    antiquityCheckTimer   = false,
    antiquityTimerMinutes = 30,
    antiquityDays         = 5,
    antiquityHours        = 0,
    antiquityPopupSeconds = 10,
    antiquityPopupSize    = 120,
    antiquityBackgroundOpacity = 100,
    antiquityStretch      = 100,
    antiquityPosX         = 0,
    antiquityPosY         = POPUP_Y,
    antiquityAutoEye      = false,
    antiquityEyeStill     = true,
    antiquityVendorMarks  = false,
    antiquityShowMissing  = false,
}

AR.charDefaults = {
    antiquityUseCharacter = false,
}

AR.checkChoices = {
    { name = "Login",       value = "login" },
    { name = "Zone Change", value = "zone"  },
    { name = "Timer",       value = "timer" },
}

local CHECK_KEYS = {
    login = "antiquityCheckLogin",
    zone  = "antiquityCheckZone",
    timer = "antiquityCheckTimer",
}

AR.dirty        = true
AR.pageOptions  = nil
AR.pending      = nil
AR.popupShowing = false
AR.preview      = false
AR.activated    = false
AR.lastZoneId   = nil
AR.travelLead   = nil
AR.journalLead  = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local charFilled = false

local function CharSettings()
    local cv = ME.charVariables
    if not cv then return nil end
    if type(cv.antiquityCharSettings) ~= "table" then cv.antiquityCharSettings = {} end
    local settings = cv.antiquityCharSettings
    if not settings.seeded then
        local account = ME.savedVariables
        for key, value in pairs(AR.defaults) do
            local current = account and account[key]
            if current == nil then current = value end
            settings[key] = current
        end
        settings.seeded = true
        charFilled = true
    elseif not charFilled then
        for key, value in pairs(AR.defaults) do
            if settings[key] == nil then settings[key] = value end
        end
        charFilled = true
    end
    return settings
end

local EYE_KEYS = { antiquityAutoEye = true, antiquityEyeStill = true }
local MARK_KEYS = { antiquityVendorMarks = true, antiquityShowMissing = true }

local function KeyGroup(key)
    if EYE_KEYS[key] then return "eye" end
    if MARK_KEYS[key] then return "marks" end
    return "reminder"
end

function AR:UsesCharacterSettings(group)
    local cv = ME.charVariables
    if not cv then return false end
    if group == "eye" then
        if cv.antiquityEyeUseCharacter == nil then cv.antiquityEyeUseCharacter = cv.antiquityUseCharacter == true end
        return cv.antiquityEyeUseCharacter == true
    end
    if group == "marks" then
        return cv.antiquityMarksUseCharacter == true
    end
    return cv.antiquityUseCharacter == true
end

local function Store(key)
    if AR:UsesCharacterSettings(KeyGroup(key)) then
        return CharSettings() or ME.savedVariables
    end
    return ME.savedVariables
end

local settingsProxy = setmetatable({}, {
    __index    = function(_, key) return Store(key)[key] end,
    __newindex = function(_, key, value) Store(key)[key] = value end,
})

function Shared.SV()
    return settingsProxy
end

local function SavedTip(group)
    if AR:UsesCharacterSettings(group) then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

local function Plural(count, one, many)
    if count == 1 then return "1 " .. one end
    return count .. " " .. many
end

function Shared.LimitSeconds()
    local sv = Shared.SV()
    local days = tonumber(sv.antiquityDays) or 0
    local hours = tonumber(sv.antiquityHours) or 0
    return days * 86400 + hours * 3600
end

function Shared.LimitText()
    local sv = Shared.SV()
    local days = tonumber(sv.antiquityDays) or 0
    local hours = tonumber(sv.antiquityHours) or 0
    if days > 0 and hours > 0 then
        return Plural(days, "day", "days") .. " " .. Plural(hours, "hour", "hours")
    elseif days > 0 then
        return Plural(days, "day", "days")
    end
    return Plural(hours, "hour", "hours")
end

function Shared.ShortTime(seconds)
    if type(ZO_FormatAntiquityLeadTime) == "function" then
        return ZO_FormatAntiquityLeadTime(seconds)
    end
    return ZO_FormatTimeLargestTwo(seconds, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL_HIDE_ZEROES)
end

function Shared.LongTime(seconds)
    return ZO_FormatTimeLargestTwo(seconds, TIME_FORMAT_STYLE_DESCRIPTIVE)
end

function Shared.AccentColor()
    return ME:AccentRGB()
end

local function RefreshPanelPages()
    AR.dirty = true
    local panel = ME.settingsPanel
    if panel and panel.RefreshPages then panel:RefreshPages() end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
local function IsOff()
    return not Shared.SV().antiquityEnabled
end

function AR:SetEnabled(value)
    Shared.SV().antiquityEnabled = value
    if not value then
        self.pending = nil
        EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)
        self.preview = false
        self:HidePopup()
    end
    self:ApplyTimer()
end

function AR:SetUseMarksCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    if self:UsesCharacterSettings("marks") == value then return end
    cv.antiquityMarksUseCharacter = value
    self:RefreshLeadMarks()
    RefreshPanelPages()
end

function AR:SetUseEyeCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    if self:UsesCharacterSettings("eye") == value then return end
    cv.antiquityEyeUseCharacter = value
    self:RefreshEye()
    RefreshPanelPages()
end

function AR:SetUseCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    self:UsesCharacterSettings("eye")
    if (cv.antiquityUseCharacter == true) == value then return end
    cv.antiquityUseCharacter = value
    if not Shared.SV().antiquityEnabled then
        self.pending = nil
        EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)
        self.preview = false
        self:HidePopup()
    end
    self:ApplyTimer()
    self:ApplyPosition()
    self:ApplyPopupSize()
    self:RefreshPreview()
    self:RefreshEye()
    RefreshPanelPages()
end

function AR:SettingOptions()
    if self.settingOptions then return self.settingOptions end
    local defaults = self.defaults

    self.settingOptions = {
        {
            type    = "submenu",
            name    = "Lead Reminder",
            tooltip = function()
                return "Shows a pop-up when your " .. ME:GameIcon("lead") .. "leads are about to expire.\n\n"
                    .. "To stop the pop-up for one antiquity, highlight it in Expiring Leads and press " .. Shared.BlockKey() .. ".\n\n"
                    .. SavedTip("reminder")
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP .. "\n\n" .. AllinOne:DefaultTip("Off"),
                    getFunc = function() return AR:UsesCharacterSettings("reminder") end,
                    setFunc = function(val) AR:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = defaults.antiquityEnabled,
                    tooltip = function()
                        return "Shows a pop-up when your " .. ME:GameIcon("lead") .. "leads are about to expire, so you can dig them up in time.\n\n" .. ME:DefaultTip("No")
                    end,
                    getFunc = function() return Shared.SV().antiquityEnabled end,
                    setFunc = function(val) AR:SetEnabled(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = AllinOne:MoveTip(),
                    disabled   = IsOff,
                    func       = function() AR:StartMove() end,
                },
                {
                    type     = "checklist",
                    name     = "Check When",
                    choices  = self.checkChoices,
                    default  = { "login" },
                    details  = "When it checks your leads:\n" .. ME:Bullets({
                        "Login: when you log in",
                        "Zone Change: after each loading screen",
                        "Timer: every few minutes while you play, set in " .. ME:TipName("Check Every"),
                    }) .. "\n\n" .. ME:DefaultTip("Login"),
                    disabled = IsOff,
                    getFunc = function()
                        local sv = Shared.SV()
                        local values = {}
                        for i = 1, #AR.checkChoices do
                            local value = AR.checkChoices[i].value
                            if sv[CHECK_KEYS[value]] then values[#values + 1] = value end
                        end
                        return values
                    end,
                    setFunc = function(values)
                        local sv = Shared.SV()
                        local set = {}
                        if type(values) == "table" then
                            for i = 1, #values do set[values[i]] = true end
                        end
                        for value, key in pairs(CHECK_KEYS) do
                            sv[key] = set[value] == true
                        end
                        AR:ApplyTimer()
                    end,
                },
                {
                    type    = "slider",
                    name    = "Days",
                    min     = 0, max = 30, step = 1,
                    default = defaults.antiquityDays,
                    tooltip = "Leads with less time left than your " .. ME:TipName("Days") .. " and " .. ME:TipName("Hours") .. " show up in Expiring Leads and in the pop-up.\n\n"
                           .. AllinOne:DefaultTip(defaults.antiquityDays),
                    getFunc = function() return Shared.SV().antiquityDays end,
                    setFunc = function(val)
                        Shared.SV().antiquityDays = val
                        RefreshPanelPages()
                        AR:RefreshPreview()
                    end,
                },
                {
                    type    = "slider",
                    name    = "Hours",
                    min     = 0, max = 23, step = 1,
                    default = defaults.antiquityHours,
                    tooltip = "Leads with less time left than your " .. ME:TipName("Days") .. " and " .. ME:TipName("Hours") .. " show up in Expiring Leads and in the pop-up.\n\n"
                           .. AllinOne:DefaultTip(defaults.antiquityHours),
                    getFunc = function() return Shared.SV().antiquityHours end,
                    setFunc = function(val)
                        Shared.SV().antiquityHours = val
                        RefreshPanelPages()
                        AR:RefreshPreview()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Check Every",
                    min      = 5, max = 120, step = 5,
                    default  = defaults.antiquityTimerMinutes,
                    tooltip  = "How often it checks your leads while you play, in minutes.\n\n"
                            .. "Only used when Timer is ticked in " .. ME:TipName("Check When") .. ".\n\n"
                            .. AllinOne:DefaultTip(defaults.antiquityTimerMinutes),
                    disabled = function() return IsOff() or not Shared.SV().antiquityCheckTimer end,
                    getFunc  = function() return Shared.SV().antiquityTimerMinutes end,
                    setFunc  = function(val)
                        Shared.SV().antiquityTimerMinutes = val
                        AR:ApplyTimer()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Pop-Up Duration",
                    min      = 10, max = 30, step = 1,
                    default  = defaults.antiquityPopupSeconds,
                    tooltip  = "How many seconds the pop-up stays on screen.\n\n"
                            .. AllinOne:DefaultTip(defaults.antiquityPopupSeconds),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().antiquityPopupSeconds end,
                    setFunc  = function(val)
                        Shared.SV().antiquityPopupSeconds = val
                        AR:RefreshPreview()
                    end,
                },
                ME:BackgroundOpacityOption({
                    default  = defaults.antiquityBackgroundOpacity,
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().antiquityBackgroundOpacity end,
                    setFunc  = function(val)
                        Shared.SV().antiquityBackgroundOpacity = val
                        AR:ApplyPopupBox()
                    end,
                }),
            },
        },
        {
            type    = "submenu",
            name    = "Antiquarian's Eye",
            tooltip = function()
                return "Uses your " .. ME:GameIcon("eye") .. "Antiquarian's Eye for you.\n\n" .. SavedTip("eye")
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP .. "\n\n" .. AllinOne:DefaultTip("Off"),
                    getFunc = function() return AR:UsesCharacterSettings("eye") end,
                    setFunc = function(val) AR:SetUseEyeCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Auto Use",
                    preset  = "YES_NO",
                    default = defaults.antiquityAutoEye,
                    tooltip = "When you're tracking a lead, uses your Antiquarian's Eye for you and hides the game's prompt to use it.\n\n" .. ME:DefaultTip("No"),
                    sampleIcon = function()
                        local icon = GetCollectibleIcon(Shared.EyeId())
                        if type(icon) == "string" and icon ~= "" then return icon, 96 end
                    end,
                    getFunc = function() return Shared.SV().antiquityAutoEye end,
                    setFunc = function(val)
                        Shared.SV().antiquityAutoEye = val
                        AR:RefreshEye()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Wait Until Still",
                    preset   = "YES_NO",
                    default  = defaults.antiquityEyeStill,
                    tooltip  = "Only uses your Antiquarian's Eye while you're standing still, so you don't miss where it points.\n\n" .. ME:DefaultTip("Yes"),
                    disabled = function() return not Shared.SV().antiquityAutoEye end,
                    getFunc  = function() return Shared.SV().antiquityEyeStill end,
                    setFunc  = function(val)
                        Shared.SV().antiquityEyeStill = val
                        AR:TryEye()
                    end,
                },
            },
        },
        {
            type    = "submenu",
            name    = "Lead Marks",
            tooltip = function()
                return "Marks " .. ME:GameIcon("lead") .. "leads so you don't buy or chase ones you don't need.\n\n" .. SavedTip("marks")
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP .. "\n\n" .. AllinOne:DefaultTip("Off"),
                    getFunc = function() return AR:UsesCharacterSettings("marks") end,
                    setFunc = function(val) AR:SetUseMarksCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Vendor Marks",
                    preset  = "YES_NO",
                    default = defaults.antiquityVendorMarks,
                    tooltip = function()
                        return "Marks leads when you shop for them at a merchant:\n" .. ME:Bullets({
                                zo_iconFormat(Shared.MARK_OWNED_ICON, 32, 32) .. " You already have this lead",
                                "|c" .. ZO_SUCCEEDED_TEXT:ToHex() .. zo_iconFormatInheritColor(Shared.MARK_DUG_ICON, 32, 32) .. "|r You've already dug this one up",
                            })
                            .. "\n\nA lead can have both.\n\n" .. ME:DefaultTip("No")
                    end,
                    getFunc = function() return Shared.SV().antiquityVendorMarks end,
                    setFunc = function(val) Shared.SV().antiquityVendorMarks = val end,
                },
                {
                    type    = "toggle",
                    name    = "Show Missing",
                    preset  = "YES_NO",
                    default = defaults.antiquityShowMissing,
                    tooltip = function()
                        return "Adds a Show Missing button to your Antiquities list in the Journal, on " .. ME:Button("RS")
                            .. ". It shows only the antiquities you've never found, so you know which leads to go after.\n\n" .. ME:DefaultTip("No")
                    end,
                    getFunc = function() return Shared.SV().antiquityShowMissing end,
                    setFunc = function(val)
                        Shared.SV().antiquityShowMissing = val
                        AR:RefreshLeadMarks()
                    end,
                },
            },
        },
    }
    return self.settingOptions
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AR:Init()
    self:InstallHooks()
    self:InstallJournalHook()
    EVENT_MANAGER:RegisterForEvent(ME.name .. "_AntiquityTravel", EVENT_PLAYER_DEACTIVATED, Shared.OnPlayerDeactivated)
    self:ApplyTimer()
    self:RefreshEye()
    self:InstallLeadMarks()
end

local function CurrentZoneId()
    local zoneId = GetZoneId(GetUnitZoneIndex("player")) or 0
    local parentId = GetParentZoneId(zoneId)
    if parentId and parentId ~= 0 then return parentId end
    return zoneId
end

function AR:OnPlayerActivated(initial)
    self:RefreshEye()
    local sv = Shared.SV()
    local zoneId = CurrentZoneId()
    local changed = self.lastZoneId ~= nil and zoneId ~= self.lastZoneId
    self.lastZoneId = zoneId

    local travelId = self:TakeTravelLead()
    if travelId then
        zo_callLater(function() AR:OpenJournal(travelId) end, JOURNAL_DELAY_MS)
        return
    end

    if not self.activated then
        self.activated = true
        if initial ~= false and sv.antiquityCheckLogin then self:ScheduleCheck() end
    elseif changed and sv.antiquityCheckZone then
        self:ScheduleCheck()
    end
end

function AR:ResetSkipKeys()
    local keys = {}
    for key in pairs(self.defaults) do
        if self:UsesCharacterSettings(KeyGroup(key)) then keys[#keys + 1] = key end
    end
    return keys
end

function AR:OnReset()
    zo_callLater(function() AR:RefreshEye() end, 0)
    self.pending = nil
    EVENT_MANAGER:UnregisterForUpdate(Shared.WAIT_NAME)
    local settings = CharSettings()
    if settings then
        for key, value in pairs(self.defaults) do
            if self:UsesCharacterSettings(KeyGroup(key)) then settings[key] = value end
        end
    end
    self.preview = false
    self:HidePopup()
    self:ApplyTimer()
    self:ApplyPosition()
    self:ApplyPopupSize()
    RefreshPanelPages()
end

AR.charTables = { "antiquityCharSettings", "antiquityEyeUseCharacter", "antiquityMarksUseCharacter" }
