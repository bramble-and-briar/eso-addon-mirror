local PvPUA = PvPUAPatch
local U = PvPUA.util
local SAVED_ACCOUNT_TIP = U.SAVED_ACCOUNT_TIP
local EA_FONT_CHOICES = U.EA_FONT_CHOICES
local PI = PvPUA.playerIcon

--------------------------------------------------
-- Reset All
--------------------------------------------------
local function CopyDefaults(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            target[k] = {}
            CopyDefaults(target[k], v)
        else
            target[k] = v
        end
    end
end

local function RawSaved(sv)
    local mt = getmetatable(sv)
    local raw = mt and mt.__index
    if type(raw) == "table" then return raw end
    return sv
end

local function ClearSaved(sv, keep)
    local raw = RawSaved(sv)
    local keys = {}
    for k in pairs(raw) do
        if not keep[k] then keys[#keys + 1] = k end
    end
    for i = 1, #keys do
        raw[keys[i]] = nil
    end
end

local RESET_KEEP_ACCOUNT = { version = true, lastSeenVersion = true }
local RESET_KEEP_CHARACTER = { version = true, iconMigrated = true, groupFramesCleared = true }

function PvPUA:ResetAllSettings()
    if self.savedVariables then
        ClearSaved(self.savedVariables, RESET_KEEP_ACCOUNT)
        CopyDefaults(self.savedVariables, PvPUA.defaults)
    end
    if self.charVariables then
        ClearSaved(self.charVariables, RESET_KEEP_CHARACTER)
        CopyDefaults(self.charVariables, PvPUA.charDefaults)
    end
    self:InvalidateFontCache()
    self:ApplyPosition()
    self:ApplyScale()
    self:RefreshBackdropColors()
    self:UpdateHUDScenes()
    self:HKClear()
    for i = 1, #PvPUA.effectAlertDefs do
        self:EAApplyMetrics(PvPUA.effectAlertDefs[i].key)
        self:EAApplyPosition(PvPUA.effectAlertDefs[i].key)
        self:EARefresh(PvPUA.effectAlertDefs[i].key)
    end
    self:EAApplyCombatListener()
    pcall(PI.OnMyStyleChanged)
    pcall(PI.RefreshGroupFrameIcons)
    self:ApplyBackdropOpacity()
    self:RefreshBackdropColors()
    self:RefreshRankLabel()
    self:ApplyCreditVisibility()
    self:ApplyBarLayout(true)
    self:EndSettingsPreviews()
    if self.AIStop then pcall(self.AIStop, self) end
    if self.AIKickStop then pcall(self.AIKickStop, self) end
    local potion = self.Potion
    if potion then
        potion:InvalidateFont()
        potion:ApplyPosition()
        potion:RefreshDisplay()
    end
end

--------------------------------------------------
-- Menu
--------------------------------------------------
function PvPUA:SettingsMenu()
    return { type = "submenu",
          name = "Settings",
          icon = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds",
          tooltip = SAVED_ACCOUNT_TIP,
          options = {
        -- Patch: upstream's Font Size, Opacity, Highlight / Slider Color and Remember Last Page styled its
        -- own settings window; the settings are in LibHarvensAddonSettings now (PvPUA_AddonSettings.lua).
        -- Patch: repeating error sound while a queue is marked STUCK ("Campaign Queue: Stuck Mark" in PvPUA.lua).
        { type = "toggle", name = "Stuck Alarm", preset = "YES_NO",
          default = PvPUA.defaults.stuckAlarm,
          tooltip = "When a campaign queue breaks (\"The destination is full.\" and the like), its row in the queue window turns red and reads STUCK. With this on, an error sound also plays every 3 seconds while the row reads STUCK, until you queue again, the queue moves, or you log out.",
          getFunc = function() return self.savedVariables.stuckAlarm ~= false end,
          setFunc = function(v) self.savedVariables.stuckAlarm = v == true end },
        { type = "button", name = "|cFF3333Reset All|r",
          buttonText = "Reset All",
          details = "Resets all categories to default.",
          confirm = function() return "Reset every " .. PVPUA_MENU_TITLE_COLORED .. " setting to its default? This can't be undone." end,
          func = function() self:ResetAllSettings() end },
          } }
end
