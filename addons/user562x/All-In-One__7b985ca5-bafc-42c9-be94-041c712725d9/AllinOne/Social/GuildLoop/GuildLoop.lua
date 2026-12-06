local ME = AllinOne
local GL = {}
ME.GuildLoop = GL
GL.share = {}
local Shared = GL.share

--------------------------------------------------
-- Config
--------------------------------------------------
GL.name = "AllinOne_GuildLoop"
GL.updateNamespace = "AllinOne_GuildLoop_Rotation"

GL.timerValues = { 1, 5, 10, 15, 30, 60 }
GL.specialGuildNames = {
    cycle = "Cycle Favorite Guild",
}
GL.loopDefaults = {
    favorites = {},
    enabled = false,
    timerIndex = 4,
    timerUnit = "minutes",
}
GL.charDefaults = {
    guildLoop = GL.loopDefaults,
    guildLoopUseCharacter = true,
}

GL.savedVars = nil
GL.hookState = {}
GL.firstActivationHandled = false
GL.currentDropdown = nil
GL.favoritePrefix = "|t24:24:EsoUI/Art/Collections/Favorite_StarOnly.dds|t "

function Shared.IsTable(value)
    return type(value) == "table"
end

--------------------------------------------------
-- Normalize Settings
--------------------------------------------------
function GL:NormalizeSettings()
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
end

--------------------------------------------------
-- Timer
--------------------------------------------------
function GL:GetTimerValue()
    if not self.savedVars then
        return self.timerValues[self.loopDefaults.timerIndex]
    end

    return self.timerValues[self.savedVars.timerIndex]
        or self.timerValues[self.loopDefaults.timerIndex]
end

function GL:GetTimerUnit()
    if not self.savedVars then
        return self.loopDefaults.timerUnit
    end

    return self.savedVars.timerUnit == "seconds"
        and "seconds"
        or "minutes"
end

function GL:GetTimerSuffix()
    return self:GetTimerUnit() == "seconds" and "s" or "m"
end

function GL:GetTimerText()
    return string.format(
        "%d%s",
        self:GetTimerValue(),
        self:GetTimerSuffix()
    )
end

function GL:GetTimerIntervalMs()
    local multiplier = self:GetTimerUnit() == "seconds"
        and 1000
        or 60 * 1000

    return self:GetTimerValue() * multiplier
end

function GL:CycleTimer()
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

function GL:ToggleTimerUnit()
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
-- Rotation
--------------------------------------------------
function GL:ChooseCycleGuild(favoriteGuilds)
    local currentGuildId = self:GetCurrentGuildId()

    if currentGuildId == nil or currentGuildId == 0 then
        return favoriteGuilds[1]
    end

    for index = 1, #favoriteGuilds do
        if favoriteGuilds[index].guildId == currentGuildId then
            local nextIndex = index + 1

            if nextIndex > #favoriteGuilds then
                nextIndex = 1
            end

            return favoriteGuilds[nextIndex]
        end
    end

    return favoriteGuilds[1]
end

function GL:SelectGuildInternal(guildId)
    if guildId == nil or type(SetRepresentedGuildId) ~= "function" then
        return false
    end

    SetRepresentedGuildId(guildId)
    return true
end

function GL:SelectNextFavorite()
    local favorites = self:GetFavoriteGuilds()

    if #favorites < 2 then
        self:RestartRotationTimer()
        return false
    end

    local nextGuild = self:ChooseCycleGuild(favorites)

    if not nextGuild
        or nextGuild.guildId == nil
        or not self:SelectGuildInternal(nextGuild.guildId)
    then
        self:RestartRotationTimer()
        return false
    end

    self:ScheduleSelectedDisplayRefresh(self.currentDropdown)
    self:RestartRotationTimer()
    return true
end

function GL:UnregisterRotationTimer()
    if EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForUpdate(
            self.updateNamespace
        )
    end
end

function GL:RestartRotationTimer()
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
            GL:SelectNextFavorite()
        end
    )
end

function GL:StopRotation()
    if not self.savedVars then
        return
    end

    self.savedVars.enabled = false
    self:UnregisterRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end

function GL:ActivateRotation(dropdown)
    if not self.savedVars then
        return false
    end

    local favorites = self:GetFavoriteGuilds()

    if #favorites == 0 then
        self.savedVars.enabled = false
        self:UnregisterRotationTimer()
        self:ScheduleSelectedDisplayRefresh(dropdown)
        return false
    end

    self.savedVars.enabled = true

    local nextGuild

    if #favorites == 1 then
        nextGuild = favorites[1]
    else
        nextGuild = self:ChooseCycleGuild(favorites)
    end

    if nextGuild and nextGuild.guildId ~= nil then
        self:SelectGuildInternal(nextGuild.guildId)
    end

    self:RestartRotationTimer()
    self:ScheduleSelectedDisplayRefresh(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return nextGuild ~= nil
end

--------------------------------------------------
-- Hooks
--------------------------------------------------
function GL:InstallHooks()
    if type(SecurePostHook) ~= "function" then
        return false
    end

    if not self.hookState.setCurrentGuildDropdown
        and ZO_GamepadStats
        and type(ZO_GamepadStats.SetCurrentGuildDropdown)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            "SetCurrentGuildDropdown",
            function(statsObject, dropdown)
                GL:AttachToDropdown(dropdown)
            end
        )

        self.hookState.setCurrentGuildDropdown = ok
    end

    if not self.hookState.guildRefresh
        and ZO_Stats_Common
        and type(ZO_Stats_Common.UpdateGuildDropdownGuilds)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_Stats_Common,
            "UpdateGuildDropdownGuilds",
            function(statsObject, dropdown)
                GL:AttachToDropdown(dropdown)
            end
        )

        self.hookState.guildRefresh = ok
    end

    if not self.hookState.activateGuildDropdown
        and ZO_GamepadStats
        and type(ZO_GamepadStats.ActivateGuildDropdown)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            "ActivateGuildDropdown",
            function(statsObject)
                local dropdown = statsObject
                    and statsObject.currentGuildDropdown

                if GL:AttachToDropdown(dropdown) then
                    GL:RefreshDropdownKeybinds(dropdown)
                end
            end
        )

        self.hookState.activateGuildDropdown = ok
    end

    if not self.hookState.guildRow
        and type(ZO_GamepadStatGuildRow_Setup)
            == "function"
    then
        local ok = pcall(
            SecurePostHook,
            "ZO_GamepadStatGuildRow_Setup",
            function(control)
                GL:AttachToDropdown(
                    control and control.dropdown
                )
            end
        )

        self.hookState.guildRow = ok
    end

    return self.hookState.setCurrentGuildDropdown == true
        or self.hookState.guildRefresh == true
        or self.hookState.activateGuildDropdown == true
        or self.hookState.guildRow == true
end

function GL:ScheduleHookRetries()
    local delays = { 0, 100, 500, 1000 }

    for index = 1, #delays do
        zo_callLater(function()
            GL:InstallHooks()
        end, delays[index])
    end
end

function GL:OnPlayerActivated()
    self:ScheduleHookRetries()

    if self.firstActivationHandled then
        return
    end

    self.firstActivationHandled = true
    self:RestartRotationTimer()
end

--------------------------------------------------
-- Take Me There
--------------------------------------------------
local STATS_SCENE = "gamepad_stats_root"

function GL:SelectGuildRow()
    local stats = GAMEPAD_STATS
    if not (stats and stats.mainList and stats.guildEntry) then
        return
    end

    local index = stats.mainList:GetIndexForData(nil, stats.guildEntry)

    if index then
        stats.mainList:SetSelectedIndex(index)
    end
end

function GL:HookStatsScene()
    if self.statsSceneHooked or not SCENE_MANAGER then
        return
    end

    local scene = SCENE_MANAGER:GetScene(STATS_SCENE)
    if not scene then
        return
    end

    self.statsSceneHooked = true

    scene:RegisterCallback("StateChange", function(oldState, newState)
        if newState ~= SCENE_SHOWN or not GL.pendingGuildRow then
            return
        end

        GL.pendingGuildRow = false
        zo_callLater(function()
            GL:SelectGuildRow()
        end, 50)
    end)
end

function GL:TakeMeThere()
    self:HookStatsScene()
    self.pendingGuildRow = true

    if MAIN_MENU_GAMEPAD and type(MAIN_MENU_GAMEPAD.ShowScene) == "function" then
        MAIN_MENU_GAMEPAD:ShowScene(STATS_SCENE)
    else
        SCENE_MANAGER:Show(STATS_SCENE)
    end
end

--------------------------------------------------
-- Menu
--------------------------------------------------
function GL:GetOptions()
    return {
        {
            type          = "submenu",
            name          = "Guild Loop",
            icon          = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_guilds.dds",
            tooltip       = function()
                return "Cycles through your favorite guilds on a timer.\n\nWorks from the guild list on your Character screen. "
                    .. AllinOne:TipName("Take Me There") .. " opens it for you.\n\n" .. GL:SavedTip()
            end,
            options       = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = ME.CHARACTER_SETTINGS_TIP,
                    getFunc = function() return GL:UsesCharacterSettings() end,
                    setFunc = function(val) GL:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "button",
                    name    = "Take Me There",
                    tooltip = "Opens the guild list on your Character screen. From there you can:\n" .. AllinOne:Bullets({
                               "Favorite guilds",
                               "Set the Timer",
                               "Pick Cycle Favorite Guild to start the loop",
                           }),
                    func    = function() GL:TakeMeThere() end,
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

function GL:UsesCharacterSettings()
    return ME.charVariables == nil or ME.charVariables.guildLoopUseCharacter ~= false
end

function GL:SavedTip()
    if self:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function GL:Store()
    local charVars = ME.charVariables
    if not Shared.IsTable(charVars.guildLoop) then
        charVars.guildLoop = {}
    end
    if self:UsesCharacterSettings() then return charVars.guildLoop end
    local account = ME.savedVariables
    if not Shared.IsTable(account.guildLoop) then
        account.guildLoop = CopyTable(charVars.guildLoop)
    end
    return account.guildLoop
end

function GL:SetUseCharacterSettings(value)
    local charVars = ME.charVariables
    if not charVars then return end
    value = value == true
    if self:UsesCharacterSettings() == value then return end
    self:UnregisterRotationTimer()
    charVars.guildLoopUseCharacter = value
    self.savedVars = self:Store()
    self:NormalizeSettings()
    self:RestartRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

function GL:Init()
    self.savedVars = self:Store()

    self:NormalizeSettings()
    self:InstallHooks()
    self:ScheduleHookRetries()
end

function GL:OnReset()
    local saved = self.savedVars
    if not Shared.IsTable(saved) then
        return
    end

    self:StopRotation()

    saved.favorites  = {}
    saved.enabled    = false
    saved.timerIndex = self.loopDefaults.timerIndex
    saved.timerUnit  = self.loopDefaults.timerUnit

    self:NormalizeSettings()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end
