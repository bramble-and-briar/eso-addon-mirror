local ME = AllinOne
local TL = {}
ME.TitleLoop = TL
TL.share = {}
local Shared = TL.share

--------------------------------------------------
-- Config
--------------------------------------------------
TL.name = "AllinOne_TitleLoop"
TL.updateNamespace = "AllinOne_TitleLoop_Rotation"

TL.timerValues = { 1, 5, 10, 15, 30, 60 }
TL.specialTitleNames = {
    random = "Random Favorite Title",
    cycle = "Cycle Favorite Title",
}
TL.loopDefaults = {
    favorites = {},
    enabled = false,
    timerIndex = 4,
    timerUnit = "minutes",
    mode = "cycle",
}
TL.charDefaults = {
    titleLoop = TL.loopDefaults,
    titleLoopUseCharacter = true,
}

TL.savedVars = nil
TL.hookState = {}
TL.firstActivationHandled = false
TL.currentDropdown = nil
TL.favoritePrefix = "|t24:24:EsoUI/Art/Collections/Favorite_StarOnly.dds|t "

function Shared.IsTable(value)
    return type(value) == "table"
end

function Shared.SafeTitleName(titleInfo)
    if not titleInfo then
        return ""
    end

    return tostring(titleInfo.name or "")
end

--------------------------------------------------
-- Normalize Settings
--------------------------------------------------
function TL:NormalizeSettings()
    local saved = self.savedVars
    if not Shared.IsTable(saved) then
        return
    end

    if not Shared.IsTable(saved.favorites) then
        saved.favorites = {}
    end

    if type(saved.enabled) ~= "boolean" then
        saved.enabled = false
    end

    local timerIndex = tonumber(saved.timerIndex) or self.loopDefaults.timerIndex
    timerIndex = zo_clamp and zo_clamp(timerIndex, 1, #self.timerValues)
        or math.max(1, math.min(#self.timerValues, timerIndex))
    saved.timerIndex = timerIndex

    if saved.timerUnit ~= "seconds"
        and saved.timerUnit ~= "minutes"
    then

        saved.timerUnit = "minutes"
    end

    if saved.mode ~= "cycle" and saved.mode ~= "random" then
        saved.mode = "cycle"
    end
end

--------------------------------------------------
-- Timer
--------------------------------------------------
function TL:GetTimerValue()
    if not self.savedVars then
        return self.timerValues[self.loopDefaults.timerIndex]
    end

    return self.timerValues[self.savedVars.timerIndex]
        or self.timerValues[self.loopDefaults.timerIndex]
end

function TL:GetTimerUnit()
    if not self.savedVars then
        return self.loopDefaults.timerUnit
    end

    return self.savedVars.timerUnit == "seconds"
        and "seconds"
        or "minutes"
end

function TL:GetTimerSuffix()
    return self:GetTimerUnit() == "seconds" and "s" or "m"
end

function TL:GetTimerText()
    return string.format(
        "%d%s",
        self:GetTimerValue(),
        self:GetTimerSuffix()
    )
end

function TL:GetTimerIntervalMs()
    local multiplier = self:GetTimerUnit() == "seconds"
        and 1000
        or 60 * 1000

    return self:GetTimerValue() * multiplier
end

--------------------------------------------------
-- Rotation
--------------------------------------------------
function TL:SelectTitleInternal(titleIndex)
    if titleIndex == nil or type(SelectTitle) ~= "function" then
        return false
    end

    SelectTitle(titleIndex)
    return true
end

function TL:SelectNextFavorite()
    local favorites = self:GetFavoriteTitles()

    if #favorites < 2 then
        self:RestartRotationTimer()
        return false
    end

    local nextTitle

    if self.savedVars.mode == "random" then
        nextTitle = self:ChooseRandomTitle(favorites)
    else
        nextTitle = self:ChooseCycleTitle(favorites)
    end

    if not nextTitle
        or nextTitle.index == nil
        or not self:SelectTitleInternal(nextTitle.index)
    then
        self:RestartRotationTimer()
        return false
    end

    self:RestartRotationTimer()
    return true
end

function TL:UnregisterRotationTimer()
    if EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForUpdate(
            self.updateNamespace
        )
    end
end

function TL:RestartRotationTimer()
    self:UnregisterRotationTimer()

    if not self.savedVars
        or not self.savedVars.enabled
        or self:GetFavoriteCount() < 2
        or not EVENT_MANAGER
    then
        return
    end

    EVENT_MANAGER:RegisterForUpdate(
        self.updateNamespace,
        self:GetTimerIntervalMs(),
        function()
            TL:SelectNextFavorite()
        end
    )
end

function TL:StopRotation()
    if not self.savedVars then
        return
    end

    self.savedVars.enabled = false
    self:UnregisterRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end

function TL:ActivateRotationMode(mode, dropdown)
    if not self.savedVars
        or (mode ~= "cycle" and mode ~= "random")
    then
        return false
    end

    local favorites = self:GetFavoriteTitles()

    if #favorites == 0 then
        self.savedVars.enabled = false
        self:UnregisterRotationTimer()
        self:ScheduleSelectedDisplayRefresh(dropdown)
        return false
    end

    self.savedVars.mode = mode
    self.savedVars.enabled = true

    local nextTitle

    if #favorites == 1 then
        nextTitle = favorites[1]
    elseif mode == "random" then
        nextTitle = self:ChooseRandomTitle(favorites)
    else
        nextTitle = self:ChooseCycleTitle(favorites)
    end

    if nextTitle and nextTitle.index ~= nil then
        self:SelectTitleInternal(nextTitle.index)
    end

    self:RestartRotationTimer()
    self:ScheduleSelectedDisplayRefresh(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return nextTitle ~= nil
end

function TL:CycleTimer()
    if not self.savedVars then
        return
    end

    local nextIndex = self.savedVars.timerIndex + 1

    if nextIndex > #self.timerValues then
        nextIndex = 1
    end

    self.savedVars.timerIndex = nextIndex
    self:RestartRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end

function TL:ToggleTimerUnit()
    if not self.savedVars then
        return
    end

    self.savedVars.timerUnit = self:GetTimerUnit() == "seconds"
        and "minutes"
        or "seconds"

    self:RestartRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end

--------------------------------------------------
-- Hooks
--------------------------------------------------
function TL:InstallHooks()
    if type(SecurePostHook) ~= "function" then
        return false
    end

    if not self.hookState.setCurrentTitleDropdown
        and ZO_GamepadStats
        and type(ZO_GamepadStats.SetCurrentTitleDropdown)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            "SetCurrentTitleDropdown",
            function(statsObject, dropdown)
                TL:AttachToDropdown(dropdown)
            end
        )

        self.hookState.setCurrentTitleDropdown = ok
    end

    if not self.hookState.titleRefresh
        and ZO_Stats_Common
        and type(ZO_Stats_Common.UpdateTitleDropdownTitles)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_Stats_Common,
            "UpdateTitleDropdownTitles",
            function(statsObject, dropdown)
                TL:AttachToDropdown(dropdown)
            end
        )

        self.hookState.titleRefresh = ok
    end

    if not self.hookState.activateTitleDropdown
        and ZO_GamepadStats
        and type(ZO_GamepadStats.ActivateTitleDropdown)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            "ActivateTitleDropdown",
            function(statsObject)
                local dropdown = statsObject
                    and statsObject.currentTitleDropdown

                if TL:AttachToDropdown(dropdown) then
                    TL:RefreshDropdownKeybinds(dropdown)
                end
            end
        )

        self.hookState.activateTitleDropdown = ok
    end

    if not self.hookState.titleRow
        and type(ZO_GamepadStatTitleRow_Setup)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            "ZO_GamepadStatTitleRow_Setup",
            function(control)
                TL:AttachToDropdown(
                    control and control.dropdown
                )
            end
        )

        self.hookState.titleRow = ok
    end

    return self.hookState.setCurrentTitleDropdown == true
        or self.hookState.titleRefresh == true
        or self.hookState.activateTitleDropdown == true
        or self.hookState.titleRow == true
end

function TL:ScheduleHookRetries()
    local delays = { 0, 100, 500, 1000 }

    for index = 1, #delays do
        zo_callLater(function()
            TL:InstallHooks()
        end, delays[index])
    end
end

function TL:OnPlayerActivated()
    self:ScheduleHookRetries()

    if self.firstActivationHandled then
        return
    end

    self.firstActivationHandled = true
    self:RestartRotationTimer()
end

function TL:OnTitleUpdated()

    self:RestartRotationTimer()
    self:ScheduleSelectedDisplayRefresh(self.currentDropdown)
end

--------------------------------------------------
-- Take Me There
--------------------------------------------------
local STATS_SCENE = "gamepad_stats_root"

function TL:SelectTitleRow()
    local stats = GAMEPAD_STATS
    if not (stats and stats.mainList and stats.titleEntry) then
        return
    end

    local index = stats.mainList:GetIndexForData(nil, stats.titleEntry)

    if index then
        stats.mainList:SetSelectedIndex(index)
    end
end

function TL:HookStatsScene()
    if self.statsSceneHooked or not SCENE_MANAGER then
        return
    end

    local scene = SCENE_MANAGER:GetScene(STATS_SCENE)
    if not scene then
        return
    end

    self.statsSceneHooked = true

    scene:RegisterCallback("StateChange", function(oldState, newState)
        if newState ~= SCENE_SHOWN or not TL.pendingTitleRow then
            return
        end

        TL.pendingTitleRow = false
        zo_callLater(function()
            TL:SelectTitleRow()
        end, 50)
    end)
end

function TL:TakeMeThere()
    self:HookStatsScene()
    self.pendingTitleRow = true

    if MAIN_MENU_GAMEPAD and type(MAIN_MENU_GAMEPAD.ShowScene) == "function" then
        MAIN_MENU_GAMEPAD:ShowScene(STATS_SCENE)
    else
        SCENE_MANAGER:Show(STATS_SCENE)
    end
end

--------------------------------------------------
-- Menu
--------------------------------------------------
function TL:GetOptions()
    return {
        {
            type          = "submenu",
            name          = "Title Loop",
            icon          = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_character.dds",
            tooltip       = function()
                return "Cycles through your favorite titles on a timer.\n\nWorks from the title list on your Character screen. "
                    .. AllinOne:TipName("Take Me There") .. " opens it for you.\n\n" .. TL:SavedTip()
            end,
            options       = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = ME.CHARACTER_SETTINGS_TIP,
                    getFunc = function() return TL:UsesCharacterSettings() end,
                    setFunc = function(val) TL:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "button",
                    name    = "Take Me There",
                    tooltip = "Opens the title list on your Character screen. From there you can:\n" .. AllinOne:Bullets({
                               "Favorite titles",
                               "Set the Timer",
                               "Pick Cycle Favorite Title or Random Favorite Title to start the loop",
                           }),
                    func    = function() TL:TakeMeThere() end,
                },
            },
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
local function CopyTable(value)
    if not Shared.IsTable(value) then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = CopyTable(v) end
    return copy
end

function TL:UsesCharacterSettings()
    return ME.charVariables == nil or ME.charVariables.titleLoopUseCharacter ~= false
end

function TL:SavedTip()
    if self:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function TL:Store()
    local charVars = ME.charVariables
    if not Shared.IsTable(charVars.titleLoop) then
        charVars.titleLoop = {}
    end
    if self:UsesCharacterSettings() then return charVars.titleLoop end
    local account = ME.savedVariables
    if not Shared.IsTable(account.titleLoop) then
        account.titleLoop = CopyTable(charVars.titleLoop)
    end
    return account.titleLoop
end

function TL:SetUseCharacterSettings(value)
    local charVars = ME.charVariables
    if not charVars then return end
    value = value == true
    if self:UsesCharacterSettings() == value then return end
    self:UnregisterRotationTimer()
    charVars.titleLoopUseCharacter = value
    self.savedVars = self:Store()
    self:NormalizeSettings()
    self:RestartRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

function TL:Init()
    self.savedVars = self:Store()

    self:NormalizeSettings()
    self:InstallHooks()
    self:ScheduleHookRetries()

    EVENT_MANAGER:RegisterForEvent(self.name .. "_TitleUpdate", EVENT_TITLE_UPDATE, function()
        TL:OnTitleUpdated()
    end)
    if REGISTER_FILTER_UNIT_TAG then
        EVENT_MANAGER:AddFilterForEvent(self.name .. "_TitleUpdate", EVENT_TITLE_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    end
end

function TL:OnReset()
    local saved = self.savedVars
    if not Shared.IsTable(saved) then
        return
    end

    self:StopRotation()

    saved.favorites  = {}
    saved.enabled    = false
    saved.timerIndex = self.loopDefaults.timerIndex
    saved.timerUnit  = self.loopDefaults.timerUnit
    saved.mode       = self.loopDefaults.mode

    self:NormalizeSettings()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end
