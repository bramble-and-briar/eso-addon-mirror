local NF = Notefinder
local SCENE_NAME = "notefinderGamepad"
local ENTRY_TEMPLATE = "ZO_GamepadMenuEntryTemplate"

local SETTINGS = {
    {
        key = "alerts", label = "Alerts",
        help = "Shows a message when a member note changes.",
    },
    {
        key = "tagEdits", label = "Tag My Note Edits",
        help = "Adds your name, the date and a check code to the end of each member note you edit, "
            .. "for example [@Name 01-31 x7k2]. Other officers with Notefinder then see that you made the edit."
            .. "\n\nEveryone who can read member notes will see the tag.",
    },
}

-- Both Notefinder scenes use the same standard gamepad layout.
function NF.CreateGamepadScene(name, control)
    local scene = ZO_Scene:New(name, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_FadeSceneFragment:New(control))
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    return scene
end

local Screen = ZO_Gamepad_ParametricList_Screen:Subclass()
local screen, guildFilter

local function GetFilterName()
    return guildFilter and GetGuildName(guildFilter) or "All Guilds"
end

-- Steps through "all guilds", then each guild that has logged changes.
local function NextGuildFilter()
    local ids, seen = {}, {}
    for _, entry in ipairs(NF.sv.log) do
        if not seen[entry.guildId] then
            seen[entry.guildId] = true
            ids[#ids + 1] = entry.guildId
        end
    end
    table.sort(ids)
    if not guildFilter then
        guildFilter = ids[1]
        return
    end
    for i, id in ipairs(ids) do
        if id == guildFilter then
            guildFilter = ids[i + 1]
            return
        end
    end
    guildFilter = nil
end

function Screen:InitializeKeybindStripDescriptors()
    self.keybindStripDescriptor = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = function()
                local data = self:GetMainList():GetTargetData()
                return data and data.change and "Possible Editors" or GetString(SI_GAMEPAD_SELECT_OPTION)
            end,
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = function()
                local data = self:GetMainList():GetTargetData()
                return data ~= nil and (data.setting ~= nil or data.change.possible ~= nil)
            end,
            callback = function()
                local data = self:GetMainList():GetTargetData()
                if data.setting then
                    NF.ToggleSetting(data.setting.key)
                else
                    self.keepSelection = true -- come back to the same change
                    NF.ShowEditors(data.change)
                end
            end,
        },
        {
            name = function() return "Guild: " .. GetFilterName() end,
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = function()
                NextGuildFilter()
                self.selectFirstChange = true
                self:Update()
                self:RefreshKeybinds()
            end,
        },
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON)
    ZO_Gamepad_AddListTriggerKeybindDescriptors(self.keybindStripDescriptor, self:GetMainList())
end

function Screen:PerformUpdate()
    self.dirty = false
    local list = self:GetMainList()
    local previous = list:GetTargetData()
    local previousItem = previous and (previous.setting or previous.change)
    local selectIndex, firstChangeIndex
    local index = 0

    list:Clear()
    local function Add(data, header)
        index = index + 1
        if header then
            data:SetHeader(header)
            list:AddEntryWithHeader(ENTRY_TEMPLATE, data)
        else
            list:AddEntry(ENTRY_TEMPLATE, data)
        end
        if previousItem and (data.setting == previousItem or data.change == previousItem) then
            selectIndex = index
        end
    end

    for i, setting in ipairs(SETTINGS) do
        local data = ZO_GamepadEntryData:New(setting.label .. ": " .. (NF.sv[setting.key] and "On" or "Off"))
        data.setting = setting
        Add(data, i == 1 and "Settings" or nil)
    end
    for i = #NF.sv.log, 1, -1 do
        local change = NF.sv.log[i]
        if not guildFilter or change.guildId == guildFilter then
            local data = ZO_GamepadEntryData:New(change.member)
            data.change = change
            data:AddSubLabel(change.guildName)
            data:AddSubLabel((NF.FormatTime(change.time)))
            Add(data, not firstChangeIndex and "Note Changes" or nil)
            firstChangeIndex = firstChangeIndex or index
        end
    end
    list:Commit()

    if self.selectFirstChange then
        selectIndex = firstChangeIndex or 1
        self.selectFirstChange = false
    end
    list:SetSelectedIndexWithoutAnimation(selectIndex or 1)

    self.headerData = { titleText = "Notefinder" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
    self:ShowDetails(list:GetTargetData())
end

function Screen:ShowDetails(data)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    if not data then return end
    if data.setting then
        GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(
            GAMEPAD_LEFT_TOOLTIP, data.setting.label, data.setting.help)
        return
    end

    local change = data.change
    local before = change.before or "(not known: this member had not been scanned yet)"
    GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(GAMEPAD_LEFT_TOOLTIP, change.member,
        "Guild: " .. change.guildName,
        "Time: " .. NF.TimeText(change),
        "Edited by: " .. NF.EditorText(change),
        "BEFORE\n" .. (before == "" and "(empty)" or before),
        "AFTER\n" .. (change.after == "" and "(empty)" or change.after))
end

function Screen:OnTargetChanged(_, targetData)
    if self:IsShowing() then
        self:ShowDetails(targetData)
    end
end

function Screen:OnShowing()
    self.selectFirstChange = not self.keepSelection
    self.keepSelection = false
    self:PerformUpdate()
end

function Screen:OnHiding()
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
end

function NF.RefreshScreen()
    if screen then screen:Update() end
end

function NF.ShowScreen()
    SCENE_MANAGER:Push(SCENE_NAME)
end

-- Adds "Guild Note Changes" under Guilds in the Social part of the main menu.
local function AddMenuEntry()
    local data = {
        name = "Guild Note Changes",
        icon = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_guilds.dds",
        scene = SCENE_NAME,
    }
    local menuEntry = ZO_GamepadEntryData:New(data.name, data.icon)
    menuEntry:SetIconTintOnSelection(true)
    menuEntry:SetIconDisabledTintOnSelection(true)
    menuEntry.data = data
    menuEntry.id = NF.name

    for _, mainEntry in ipairs(ZO_MENU_ENTRIES) do
        for i, subEntry in ipairs(mainEntry.subMenu or {}) do
            if subEntry.data.scene == "gamepad_guild_hub" then
                table.insert(mainEntry.subMenu, i + 1, menuEntry)
                return
            end
        end
    end
    table.insert(ZO_MENU_ENTRIES, menuEntry)
end

function NF.InitScreen()
    local control = NotefinderGamepadScreen
    local scene = NF.CreateGamepadScene(SCENE_NAME, control)
    screen = Screen:New(control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, nil, scene)
    NF.InitEditorsScreen()
    AddMenuEntry()
end
