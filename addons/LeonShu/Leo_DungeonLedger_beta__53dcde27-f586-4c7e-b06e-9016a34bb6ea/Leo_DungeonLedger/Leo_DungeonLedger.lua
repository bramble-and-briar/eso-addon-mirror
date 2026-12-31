local ADDON_NAME = "Leo_DungeonLedger"
local DISPLAY_NAME = "Leo Dungeon Ledger"
local SETTINGS_ID = ADDON_NAME .. "_Settings"
local LEDGER_SCENE_NAME = ADDON_NAME .. "_GamepadScene"
local VERSION = "0.3.0"

-- Candidate data is displayed only after each ID resolves to an in-game name.
local CATALOG_CANDIDATES = {
    {
        zoneId = 1551,
        name = "Naj-Caldeesh",
        questId = 7320,
        achievementCandidates = {
            { id = 4311, kind = "normal clear" },
            { id = 4312, kind = "veteran clear" },
            { id = 4313, kind = "hard mode" },
            { id = 4314, kind = "speedrun" },
            { id = 4315, kind = "no-death" },
            { id = 4317, kind = "trifecta" },
        },
    },
    {
        zoneId = 1552,
        name = "Black Gem Foundry",
        questId = 7323,
        achievementCandidates = {
            { id = 4334, kind = "normal clear" },
            { id = 4335, kind = "veteran clear" },
            { id = 4336, kind = "hard mode" },
            { id = 4337, kind = "speedrun" },
            { id = 4338, kind = "no-death" },
            { id = 4340, kind = "trifecta" },
        },
    },
}

local settingsRegistered = false
local gamepadScreen

local function Print(message)
    local line = "[Leo Dungeon Ledger] " .. tostring(message)
    if type(d) == "function" then
        d(line)
    elseif CHAT_SYSTEM and type(CHAT_SYSTEM.AddMessage) == "function" then
        CHAT_SYSTEM:AddMessage(line)
    end
end

local function HasUsableName(value)
    return type(value) == "string" and value ~= ""
end

local function GetDungeonName(dungeon)
    if type(GetZoneNameById) == "function" then
        local name = GetZoneNameById(dungeon.zoneId)
        if HasUsableName(name) then
            return name
        end
    end
    return dungeon.name
end

local function GetQuestStatus(dungeon)
    if type(GetQuestName) ~= "function" or type(HasCompletedQuest) ~= "function" then
        return "?"
    end

    local questName = GetQuestName(dungeon.questId)
    if not HasUsableName(questName) then
        return "?"
    end

    return HasCompletedQuest(dungeon.questId) == true and "[x]" or "[ ]"
end

local function GetAchievementStatus(achievementId)
    if type(GetAchievementName) ~= "function" or type(IsAchievementComplete) ~= "function" then
        return "?"
    end

    if not HasUsableName(GetAchievementName(achievementId)) then
        return "?"
    end

    return IsAchievementComplete(achievementId) == true and "[x]" or "[ ]"
end

local function GetDungeonAchievementStatus(dungeon, kind)
    for _, candidate in ipairs(dungeon.achievementCandidates) do
        if candidate.kind == kind then
            return GetAchievementStatus(candidate.id)
        end
    end
    return "-"
end

local function GetDungeonProgressText(dungeon)
    return string.format("Q %s   N %s   V %s   HM %s   SR %s   ND %s   TF %s",
        GetQuestStatus(dungeon),
        GetDungeonAchievementStatus(dungeon, "normal clear"),
        GetDungeonAchievementStatus(dungeon, "veteran clear"),
        GetDungeonAchievementStatus(dungeon, "hard mode"),
        GetDungeonAchievementStatus(dungeon, "speedrun"),
        GetDungeonAchievementStatus(dungeon, "no-death"),
        GetDungeonAchievementStatus(dungeon, "trifecta"))
end

local function FindDungeon(zoneId)
    for _, dungeon in ipairs(CATALOG_CANDIDATES) do
        if dungeon.zoneId == zoneId then
            return dungeon
        end
    end
    return nil
end

local function GetCurrentZoneId()
    if type(GetUnitWorldPosition) == "function" then
        local zoneId = GetUnitWorldPosition("player")
        if zoneId then
            return zoneId
        end
    end

    if type(GetUnitZoneIndex) ~= "function" or type(GetZoneId) ~= "function" then
        return nil
    end

    local zoneIndex = GetUnitZoneIndex("player")
    if not zoneIndex then
        return nil
    end
    return GetZoneId(zoneIndex)
end

local function IsLedgerScreenShowing()
    return SCENE_MANAGER
        and type(SCENE_MANAGER.IsShowing) == "function"
        and SCENE_MANAGER:IsShowing(LEDGER_SCENE_NAME) == true
end

local function RefreshTable()
    if not settingsRegistered then
        return
    end

    if gamepadScreen and IsLedgerScreenShowing() then
        gamepadScreen:RefreshList()
    end
end

local function OpenLedgerScreen()
    if not gamepadScreen or not SCENE_MANAGER then
        Print("The gamepad table screen is not ready yet")
        return
    end

    if SCENE_MANAGER:IsShowing(LEDGER_SCENE_NAME) then
        return
    end

    SCENE_MANAGER:Push(LEDGER_SCENE_NAME)
end

local function BuildSettingsOptions()
    return {
        {
            type = "description",
            text = "Open the centered dungeon progress table. Quest progress belongs to this character; achievements are shared by the account.",
        },
        {
            type = "button",
            name = "Open dungeon table",
            func = OpenLedgerScreen,
            width = "full",
        },
    }
end

local LedgerGamepadScreen

if ZO_Gamepad_ParametricList_Screen then
    LedgerGamepadScreen = ZO_Gamepad_ParametricList_Screen:Subclass()

    function LedgerGamepadScreen:New(control, scene)
        return ZO_Gamepad_ParametricList_Screen.New(
            self,
            control,
            ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE,
            true,
            scene
        )
    end

    function LedgerGamepadScreen:SetupList(list)
        list:SetAlignToScreenCenter(true)
        list:AddDataTemplate(
            "ZO_GamepadMenuEntryTemplate",
            ZO_SharedGamepadEntry_OnSetup,
            ZO_GamepadMenuEntryTemplateParametricListFunction
        )
    end

    function LedgerGamepadScreen:RefreshList()
        local list = self:GetMainList()
        if not list then
            return
        end

        list:Clear()
        for _, dungeon in ipairs(CATALOG_CANDIDATES) do
            local entry = ZO_GamepadEntryData:New(GetDungeonName(dungeon))
            entry:AddSubLabels({ GetDungeonProgressText(dungeon) })
            entry:SetSubLabelColors(ZO_NORMAL_TEXT)
            list:AddEntry("ZO_GamepadMenuEntryTemplate", entry)
        end
        list:Commit()
    end

    function LedgerGamepadScreen:OnDeferredInitialize()
        self.headerData = {
            titleText = "Dungeon Ledger",
            messageText = "Q quest | N normal | V veteran | HM hard | SR speed | ND no-death | TF trifecta",
        }
        ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)

        local list = self:GetMainList()
        local listControl = list and list:GetControl() or nil
        local listContainer = listControl and listControl:GetParent() or nil
        if listContainer then
            listContainer:ClearAnchors()
            listContainer:SetAnchor(TOPLEFT, self.control, TOPLEFT, 48, 180)
            listContainer:SetAnchor(BOTTOMRIGHT, self.control, BOTTOMRIGHT, -48, -90)
        end

        self:RefreshList()
    end

    function LedgerGamepadScreen:PerformUpdate()
        self:RefreshList()
        self.dirty = false
    end

    function LedgerGamepadScreen:OnShowing()
        ZO_Gamepad_ParametricList_Screen.OnShowing(self)
        self:RefreshList()
    end
end

function InitializeGamepadScreen(control)
    if gamepadScreen or not LedgerGamepadScreen then
        return
    end

    local screenWidth = math.floor(GuiRoot:GetWidth() * 0.84)
    local screenHeight = math.floor(GuiRoot:GetHeight() * 0.78)
    control:ClearAnchors()
    control:SetDimensions(screenWidth, screenHeight)
    control:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local mask = control:GetNamedChild("Mask")
    local container = mask and mask:GetNamedChild("Container")
    if mask and container then
        mask:ClearAnchors()
        mask:SetAnchorFill(control)
        container:ClearAnchors()
        container:SetAnchorFill(mask)
    end

    local scene = ZO_Scene:New(LEDGER_SCENE_NAME, SCENE_MANAGER)
    if type(scene.SetInputPreferredMode) == "function" then
        scene:SetInputPreferredMode(INPUT_PREFERRED_MODE_ALWAYS_GAMEPAD)
    end

    gamepadScreen = LedgerGamepadScreen:New(control, scene)
    scene:AddFragment(ZO_FadeSceneFragment:New(control))
end

local function IsKnownAchievement(achievementId)
    for _, dungeon in ipairs(CATALOG_CANDIDATES) do
        for _, candidate in ipairs(dungeon.achievementCandidates) do
            if candidate.id == achievementId then
                return true
            end
        end
    end
    return false
end

local function OnAchievementUpdated(_, achievementId)
    if IsKnownAchievement(achievementId) and IsLedgerScreenShowing() then
        RefreshTable()
    end
end

local function OnQuestComplete()
    if IsLedgerScreenShowing() then
        RefreshTable()
    end
end

local function OnQuestRemoved(_, isCompleted, _, _, _, _, questId)
    if not isCompleted then
        return
    end
    for _, dungeon in ipairs(CATALOG_CANDIDATES) do
        if dungeon.questId == questId then
            if IsLedgerScreenShowing() then
                RefreshTable()
            end
            return
        end
    end
end

local function InitializeSettings()
    if not LibAddonMenu2 or type(LibAddonMenu2.RegisterAddonPanel) ~= "function" then
        Print("LibAddonMenu-2.0 is unavailable; the table page was not registered")
        return
    end

    local ok, panelOrError = pcall(function()
        return LibAddonMenu2:RegisterAddonPanel(SETTINGS_ID, {
            type = "panel",
            name = DISPLAY_NAME,
            displayName = DISPLAY_NAME,
            author = "Leo_Kujo",
            version = VERSION,
            registerForRefresh = true,
            registerForDefaults = false,
        })
    end)
    if not ok then
        Print("settings page registration failed: " .. tostring(panelOrError))
        return
    end

    local optionsOk, optionsError = pcall(function()
        LibAddonMenu2:RegisterOptionControls(SETTINGS_ID, BuildSettingsOptions())
    end)
    if not optionsOk then
        Print("table registration failed: " .. tostring(optionsError))
        return
    end

    settingsRegistered = true
end

local function PrintDungeonData(dungeon)
    Print(string.format("%s | Quest %s | HM %s | Speed %s | No-death %s | Trifecta %s",
        GetDungeonName(dungeon),
        GetQuestStatus(dungeon),
        GetDungeonAchievementStatus(dungeon, "hard mode"),
        GetDungeonAchievementStatus(dungeon, "speedrun"),
        GetDungeonAchievementStatus(dungeon, "no-death"),
        GetDungeonAchievementStatus(dungeon, "trifecta")))
end

local function DumpCurrentZone()
    local zoneId = GetCurrentZoneId()
    if not zoneId then
        Print("Could not read the current zone ID")
        return
    end

    local zoneName = type(GetZoneNameById) == "function" and GetZoneNameById(zoneId) or "unknown"
    Print(string.format("Current zone: %s (zone %d)", tostring(zoneName), zoneId))

    local dungeon = FindDungeon(zoneId)
    if dungeon then
        PrintDungeonData(dungeon)
    else
        Print("No candidate record for this zone yet")
    end
end

local function DumpAllCandidates()
    for _, dungeon in ipairs(CATALOG_CANDIDATES) do
        PrintDungeonData(dungeon)
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    local gamepadControl = _G[ADDON_NAME .. "_Gamepad"]
    if gamepadControl then
        InitializeGamepadScreen(gamepadControl)
    else
        Print("gamepad screen control was not created from the add-on XML")
    end
    InitializeSettings()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACHIEVEMENT_UPDATED, OnAchievementUpdated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_COMPLETE, OnQuestComplete)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_REMOVED, OnQuestRemoved)

    SLASH_COMMANDS["/leodungdata"] = DumpCurrentZone
    SLASH_COMMANDS["/leodungcatalog"] = DumpAllCandidates
    Print("Settings > Add-ons > Leo Dungeon Ledger opens the progress table.")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
