-- Gamepad scene listing who could have edited one note.
local NF = Notefinder
local SCENE_NAME = "notefinderEditorsGamepad"
local ENTRY_TEMPLATE = "ZO_GamepadMenuEntryTemplate"

local Screen = ZO_Gamepad_ParametricList_Screen:Subclass()
local screen

function Screen:InitializeKeybindStripDescriptors()
    self.keybindStripDescriptor = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON)
    ZO_Gamepad_AddListTriggerKeybindDescriptors(self.keybindStripDescriptor, self:GetMainList())
end

function Screen:PerformUpdate()
    self.dirty = false
    local change = self.change
    local list = self:GetMainList()
    list:Clear()

    local lastHeader
    for _, editor in ipairs(change and change.possible or {}) do
        local data = ZO_GamepadEntryData:New(editor.name)
        data.editor = editor
        data:AddSubLabel(editor.rank)
        -- Saved with everyone online first, so each header appears once.
        local header = editor.lastOn and "Logged Off Since" or "Online"
        if header ~= lastHeader then
            lastHeader = header
            data:SetHeader(header)
            list:AddEntryWithHeader(ENTRY_TEMPLATE, data)
        else
            list:AddEntry(ENTRY_TEMPLATE, data)
        end
    end
    list:Commit()
    if lastHeader then
        list:SetSelectedIndexWithoutAnimation(1)
    end

    self.headerData = { titleText = "Possible Editors" }
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
    self:ShowDetails(list:GetTargetData())
end

function Screen:ShowDetails(data)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    local change = self.change
    if not change then return end

    local lines = {}
    if data then
        lines[#lines + 1] = "Rank: " .. data.editor.rank
        lines[#lines + 1] = NF.EditorStatusText(change, data.editor)
    end
    lines[#lines + 1] = string.format("NOTE CHANGED\nGuild: %s\nMember: %s\nTime: %s",
        change.guildName, change.member, NF.TimeText(change))
    lines[#lines + 1] = "These members could have edited the note. ESO does not report who did."
    if (change.notListed or 0) > 0 then
        lines[#lines + 1] = string.format("%d more possible editor(s) are not listed.", change.notListed)
    end
    if (change.othersCount or 0) > 0 then
        lines[#lines + 1] = string.format(
            "%d other(s) with permission looked offline, but may have been set to appear offline.", change.othersCount)
    end
    GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(
        GAMEPAD_LEFT_TOOLTIP, data and data.editor.name or "Nobody Seen Online", unpack(lines))
end

function Screen:OnTargetChanged(_, targetData)
    if self:IsShowing() then
        self:ShowDetails(targetData)
    end
end

function Screen:OnShowing()
    self:PerformUpdate()
end

function Screen:OnHiding()
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
end

function NF.ShowEditors(change)
    screen.change = change
    SCENE_MANAGER:Push(SCENE_NAME)
end

function NF.InitEditorsScreen()
    local control = NotefinderEditorsGamepadScreen
    local scene = NF.CreateGamepadScene(SCENE_NAME, control)
    screen = Screen:New(control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, nil, scene)
    screen:GetMainList():SetNoItemText("Nobody with permission was seen online.")
end
