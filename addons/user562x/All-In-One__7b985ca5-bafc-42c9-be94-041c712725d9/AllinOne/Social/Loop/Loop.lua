local ME = AllinOne
local Loop = {}
ME.Loop = Loop

--------------------------------------------------
-- Config
--------------------------------------------------
local STATS_SCENE = "gamepad_stats_root"
local TIMER_VALUES = { 1, 5, 10, 15, 30, 60 }
Loop.FAVORITE_PREFIX = "|t24:24:EsoUI/Art/Collections/Favorite_StarOnly.dds|t "

function Loop.IsTable(value)
    return type(value) == "table"
end

local function CopyTable(value)
    if not Loop.IsTable(value) then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = CopyTable(v) end
    return copy
end

--------------------------------------------------
-- New Loop
--------------------------------------------------
function Loop.New(def)
    local loop = setmetatable(def, { __index = Loop })
    loop.name = ME.name .. "_" .. def.key
    loop.updateNamespace = ME.name .. "_" .. def.key .. "_Rotation"
    loop.timerValues = TIMER_VALUES
    loop.favoritePrefix = Loop.FAVORITE_PREFIX
    loop.savedVars = nil
    loop.hookState = {}
    loop.firstActivationHandled = false
    loop.currentDropdown = nil
    loop.charDefaults = {
        [def.saveKey] = def.loopDefaults,
        [def.saveKey .. "UseCharacter"] = true,
    }
    return loop
end

--------------------------------------------------
-- Normalize Settings
--------------------------------------------------
function Loop:NormalizeSettings()
    local saved = self.savedVars
    if not Loop.IsTable(saved) then
        return
    end

    if not Loop.IsTable(saved.favorites) then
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

    if self.loopDefaults.mode ~= nil and not self:IsMode(saved.mode) then
        saved.mode = "cycle"
    end
end

function Loop:IsMode(mode)
    for i = 1, #self.modes do
        if self.modes[i] == mode then return true end
    end
    return false
end

--------------------------------------------------
-- Timer
--------------------------------------------------
function Loop:GetTimerValue()
    if not self.savedVars then
        return self.timerValues[self.loopDefaults.timerIndex]
    end

    return self.timerValues[self.savedVars.timerIndex]
        or self.timerValues[self.loopDefaults.timerIndex]
end

function Loop:GetTimerUnit()
    if not self.savedVars then
        return self.loopDefaults.timerUnit
    end

    return self.savedVars.timerUnit == "seconds"
        and "seconds"
        or "minutes"
end

function Loop:GetTimerSuffix()
    return self:GetTimerUnit() == "seconds" and "s" or "m"
end

function Loop:GetTimerText()
    return string.format(
        "%d%s",
        self:GetTimerValue(),
        self:GetTimerSuffix()
    )
end

function Loop:GetTimerIntervalMs()
    local multiplier = self:GetTimerUnit() == "seconds"
        and 1000
        or 60 * 1000

    return self:GetTimerValue() * multiplier
end

function Loop:CycleTimer()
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

function Loop:ToggleTimerUnit()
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
function Loop:ChooseCycle(favorites)
    local current = self:GetCurrentKey(favorites)

    if current == nil then
        return favorites[1]
    end

    for index = 1, #favorites do
        if self:CompareKey(favorites[index]) == current then
            local nextIndex = index + 1

            if nextIndex > #favorites then
                nextIndex = 1
            end

            return favorites[nextIndex]
        end
    end

    return favorites[1]
end

function Loop:ChooseRandom(favorites)
    local current = self:GetCurrentKey(favorites)
    local candidates = {}

    for index = 1, #favorites do
        local entry = favorites[index]

        if self:CompareKey(entry) ~= current then
            candidates[#candidates + 1] = entry
        end
    end

    if #candidates == 0 then
        return nil
    end

    return candidates[math.random(1, #candidates)]
end

function Loop:ChooseNext(favorites, mode)
    if mode == "random" then
        return self:ChooseRandom(favorites)
    end
    return self:ChooseCycle(favorites)
end

function Loop:SelectNextFavorite()
    local favorites = self:GetFavoriteItems()

    if #favorites < 2 then
        self:RestartRotationTimer()
        return false
    end

    local nextItem = self:ChooseNext(favorites, self.savedVars.mode)

    if not nextItem or not self:SelectItem(nextItem) then
        self:RestartRotationTimer()
        return false
    end

    if self.refreshAfterSelect then
        self:ScheduleSelectedDisplayRefresh(self.currentDropdown)
    end
    self:RestartRotationTimer()
    return true
end

function Loop:UnregisterRotationTimer()
    if EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForUpdate(
            self.updateNamespace
        )
    end
end

function Loop:RestartRotationTimer()
    self:UnregisterRotationTimer()

    if not self.savedVars
        or not self.savedVars.enabled
        or self:GetFavoriteCount() < 2
        or not EVENT_MANAGER
    then
        return
    end

    local loop = self
    EVENT_MANAGER:RegisterForUpdate(
        self.updateNamespace,
        self:GetTimerIntervalMs(),
        function()
            loop:SelectNextFavorite()
        end
    )
end

function Loop:StopRotation()
    if not self.savedVars then
        return
    end

    self.savedVars.enabled = false
    self:UnregisterRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end

function Loop:ActivateRotationMode(mode, dropdown)
    if not self.savedVars or not self:IsMode(mode) then
        return false
    end

    local favorites = self:GetFavoriteItems()

    if #favorites == 0 then
        self.savedVars.enabled = false
        self:UnregisterRotationTimer()
        self:ScheduleSelectedDisplayRefresh(dropdown)
        return false
    end

    if self.loopDefaults.mode ~= nil then
        self.savedVars.mode = mode
    end
    self.savedVars.enabled = true

    local nextItem

    if #favorites == 1 then
        nextItem = favorites[1]
    else
        nextItem = self:ChooseNext(favorites, mode)
    end

    if nextItem then
        self:SelectItem(nextItem)
    end

    self:RestartRotationTimer()
    self:ScheduleSelectedDisplayRefresh(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return nextItem ~= nil
end

--------------------------------------------------
-- Hooks
--------------------------------------------------
function Loop:InstallHooks()
    if type(SecurePostHook) ~= "function" then
        return false
    end

    local loop = self
    local kind = self.kind
    local state = self.hookState
    local setCurrent = "SetCurrent" .. kind .. "Dropdown"
    local update = "Update" .. kind .. "Dropdown" .. kind .. "s"
    local activate = "Activate" .. kind .. "Dropdown"
    local current = "current" .. kind .. "Dropdown"
    local rowSetup = "ZO_GamepadStat" .. kind .. "Row_Setup"

    if not state.setCurrent
        and ZO_GamepadStats
        and type(ZO_GamepadStats[setCurrent]) == "function"
    then
        state.setCurrent = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            setCurrent,
            function(statsObject, dropdown)
                loop:AttachToDropdown(dropdown)
            end
        )
    end

    if not state.refresh
        and ZO_Stats_Common
        and type(ZO_Stats_Common[update]) == "function"
    then
        state.refresh = pcall(
            SecurePostHook,
            ZO_Stats_Common,
            update,
            function(statsObject, dropdown)
                loop:AttachToDropdown(dropdown)
            end
        )
    end

    if not state.activate
        and ZO_GamepadStats
        and type(ZO_GamepadStats[activate]) == "function"
    then
        state.activate = pcall(
            SecurePostHook,
            ZO_GamepadStats,
            activate,
            function(statsObject)
                local dropdown = statsObject
                    and statsObject[current]

                if loop:AttachToDropdown(dropdown) then
                    loop:RefreshDropdownKeybinds(dropdown)
                end
            end
        )
    end

    if not state.row
        and type(_G[rowSetup]) == "function"
    then
        state.row = pcall(
            SecurePostHook,
            rowSetup,
            function(control)
                loop:AttachToDropdown(
                    control and control.dropdown
                )
            end
        )
    end

    return state.setCurrent == true
        or state.refresh == true
        or state.activate == true
        or state.row == true
end

function Loop:ScheduleHookRetries()
    local loop = self
    local delays = { 0, 100, 500, 1000 }

    for index = 1, #delays do
        zo_callLater(function()
            loop:InstallHooks()
        end, delays[index])
    end
end

function Loop:OnPlayerActivated()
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
function Loop:SelectStatsRow()
    local stats = GAMEPAD_STATS
    local entry = stats and stats[self.statsEntry]
    if not (stats and stats.mainList and entry) then
        return
    end

    local index = stats.mainList:GetIndexForData(nil, entry)

    if index then
        stats.mainList:SetSelectedIndex(index)
    end
end

function Loop:HookStatsScene()
    if self.statsSceneHooked or not SCENE_MANAGER then
        return
    end

    local scene = SCENE_MANAGER:GetScene(STATS_SCENE)
    if not scene then
        return
    end

    self.statsSceneHooked = true

    local loop = self
    scene:RegisterCallback("StateChange", function(oldState, newState)
        if newState ~= SCENE_SHOWN or not loop.pendingStatsRow then
            return
        end

        loop.pendingStatsRow = false
        zo_callLater(function()
            loop:SelectStatsRow()
        end, 50)
    end)
end

function Loop:TakeMeThere()
    self:HookStatsScene()
    self.pendingStatsRow = true

    if MAIN_MENU_GAMEPAD and type(MAIN_MENU_GAMEPAD.ShowScene) == "function" then
        MAIN_MENU_GAMEPAD:ShowScene(STATS_SCENE)
    else
        SCENE_MANAGER:Show(STATS_SCENE)
    end
end

--------------------------------------------------
-- Menu
--------------------------------------------------
function Loop:SectionOptions()
    local loop = self
    local menu = self.menu
    return {
        { type = "header", name = menu.name },
        {
            type    = "toggle",
            name    = "Character Settings",
            tooltip = "Lets this character have its own " .. menu.name .. " settings.\n" .. AllinOne:Bullets({
                "On: only this character uses them",
                "Off: shared by all your characters",
            }) .. "\n\n" .. ME:DefaultTip("On"),
            getFunc = function() return loop:UsesCharacterSettings() end,
            setFunc = function(val) loop:SetUseCharacterSettings(val) end,
        },
        {
            type    = "button",
            name    = "Take Me There",
            tooltip = function()
                return "Opens the " .. menu.list .. " on your Character screen. From there:\n" .. AllinOne:Bullets({
                    AllinOne:ActionButton("UI_SHORTCUT_SECONDARY", "X") .. " Favorite the ones you want",
                    AllinOne:ActionButton("UI_SHORTCUT_TERTIARY", "Y") .. " Timer: how often it changes, and " .. AllinOne:ActionButton("UI_SHORTCUT_QUINARY") .. " switches seconds and minutes",
                    menu.bullets[3],
                })
            end,
            func    = function() loop:TakeMeThere() end,
        },
    }
end

function Loop:GetOptions()
    if not self.ownsPage then return {} end
    local titles, guilds = ME.TitleLoop, ME.GuildLoop
    local options = {}
    for _, loop in ipairs({ titles, guilds }) do
        if loop then
            local section = loop:SectionOptions()
            for i = 1, #section do options[#options + 1] = section[i] end
        end
    end
    return {
        {
            type    = "submenu",
            name    = "Title & Guild Loop",
            tooltip = function()
                return "Swaps your title and guild on a timer, going through your favorites.\n\nYou set it up in the title and guild lists on your Character screen. "
                    .. AllinOne:TipName("Take Me There") .. " opens them for you.\n\n"
                    .. AllinOne:Bullets({
                        AllinOne:TipName("Title Loop") .. ": " .. titles:SavedTip(),
                        AllinOne:TipName("Guild Loop") .. ": " .. guilds:SavedTip(),
                    })
            end,
            options = options,
        },
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function Loop:UsesCharacterSettings()
    return ME.charVariables == nil or ME.charVariables[self.saveKey .. "UseCharacter"] ~= false
end

function Loop:SavedTip()
    if self:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function Loop:Store()
    local key = self.saveKey
    local charVars = ME.charVariables
    if not Loop.IsTable(charVars[key]) then
        charVars[key] = {}
    end
    if self:UsesCharacterSettings() then return charVars[key] end
    local account = ME.savedVariables
    if not Loop.IsTable(account[key]) then
        account[key] = CopyTable(charVars[key])
    end
    return account[key]
end

function Loop:SetUseCharacterSettings(value)
    local charVars = ME.charVariables
    if not charVars then return end
    value = value == true
    if self:UsesCharacterSettings() == value then return end
    self:UnregisterRotationTimer()
    charVars[self.saveKey .. "UseCharacter"] = value
    self.savedVars = self:Store()
    self:NormalizeSettings()
    self:RestartRotationTimer()
    self:RefreshDropdownKeybinds(self.currentDropdown)
    local panel = ME.settingsPanel
    if panel and panel.Refresh then panel:Refresh() end
end

function Loop:Init()
    self.savedVars = self:Store()

    self:NormalizeSettings()
    self:InstallHooks()
    self:ScheduleHookRetries()

    if self.InitExtra then self:InitExtra() end
end

function Loop:OnReset()
    local saved = self.savedVars
    if not Loop.IsTable(saved) then
        return
    end

    self:StopRotation()

    saved.favorites  = {}
    saved.enabled    = false
    saved.timerIndex = self.loopDefaults.timerIndex
    saved.timerUnit  = self.loopDefaults.timerUnit
    if self.loopDefaults.mode ~= nil then
        saved.mode = self.loopDefaults.mode
    end

    self:NormalizeSettings()
    self:RefreshDropdownKeybinds(self.currentDropdown)
end
