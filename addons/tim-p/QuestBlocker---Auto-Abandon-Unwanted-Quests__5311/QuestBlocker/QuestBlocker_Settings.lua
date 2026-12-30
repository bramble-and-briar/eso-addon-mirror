local this = QuestBlocker
local settings = this.Settings

local PANEL_ID = "QuestBlockerSettingsPanel"
-- The expanders, by the name that remembers whether each is closed.
local SECTIONS = {
    account = "QuestBlocker_AccountSection",
    messages = "QuestBlocker_MessageSection",
    character = "QuestBlocker_CharacterSection",
    current = "QuestBlocker_CurrentSection",
    auto = "QuestBlocker_AutoSection",
}
local CURRENT_LIST_CONTROL = "QuestBlocker_CurrentQuestList"
local AUTO_LIST_CONTROL = "QuestBlocker_AutoRefuseList"
local COPY_SOURCE_CONTROL = "QuestBlocker_ProfileCopySource"
local COPY_BUTTON_CONTROL = "QuestBlocker_ProfileCopyButton"
local ROW_HEIGHT = 32
local LIST_VIEWPORT_HEIGHT = 224
local HEADING_ARROW_SIZE = 20
local GROUPED_QUEST_INDENT = 24
-- The group of the quests with no known giver. No giver has this name.
local UNKNOWN_GIVER = "$Unknown"
local copySourceKey

local function GetCopyChoices()
    local labels, keys = {}, {}
    for _, entry in ipairs(this.GetCopySources()) do
        labels[#labels + 1] = entry.label
        keys[#keys + 1] = entry.key
    end
    return labels, keys
end

local function CreateActionButton(parent, label, width, offsetX, callback)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(nil, parent, "ZO_DefaultButton")
    button:SetDimensions(width, 26)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, offsetX, 3)
    button:SetText(label)
    button:SetHandler("OnClicked", callback)
    return button
end

-- The rows of the Auto-Refuse list. By name, each quest has a row { questName, givers }. By giver, each giver has a row
-- { heading, group, isClosed, givers }, and below it, unless it is closed, a row { questName } for each quest. A quest with
-- several givers has a row under each. A row with givers has a Skip conversation tick, which is for those givers.
function settings.BuildListRows(profile, questGivers, sort, closedGivers)
    local names = {}
    for index, name in ipairs(profile.autoRefuse) do names[index] = name end
    table.sort(names)
    local rows = {}
    if sort == "name" then
        for _, name in ipairs(names) do
            rows[#rows + 1] = { questName = name, givers = questGivers[name] or {} }
        end
        return rows
    end
    local givers, questsByGiver, unknown = {}, {}, {}
    for _, name in ipairs(names) do
        local questGiverNames = questGivers[name] or {}
        for _, giver in ipairs(questGiverNames) do
            if questsByGiver[giver] == nil then
                questsByGiver[giver] = {}
                givers[#givers + 1] = giver
            end
            table.insert(questsByGiver[giver], name)
        end
        if #questGiverNames == 0 then unknown[#unknown + 1] = name end
    end
    table.sort(givers)
    local function AddGroup(group, title, quests, rowGivers)
        local isClosed = closedGivers[group] == true
        rows[#rows + 1] = {
            heading = title .. " (" .. #quests .. ")",
            group = group,
            isClosed = isClosed,
            givers = rowGivers,
        }
        if isClosed then return end
        for _, name in ipairs(quests) do rows[#rows + 1] = { questName = name } end
    end
    for _, giver in ipairs(givers) do
        AddGroup(giver, zo_strupper(zo_strformat("<<1>>", giver)), questsByGiver[giver], { giver })
    end
    if #unknown > 0 then AddGroup(UNKNOWN_GIVER, "QUEST GIVER NOT KNOWN YET", unknown, {}) end
    return rows
end

local function GetSkipConversationTooltip(givers)
    if #givers == 0 then
        return "The quest giver isn't known yet. Pick the quest up once more and QuestBlocker will remember them. "
            .. "Until then this can't be changed, and Skip all dialog skips them."
    end
    return "Skip the conversation with the quest giver. This covers all of their quests. Untick it to talk to them "
        .. "normally."
end

-- Ticked unless one of the givers is talked to normally.
local function IsSkipConversationTicked(givers)
    local talkNormally = this.GetSelectedProfile().talkNormally
    for _, giver in ipairs(givers) do
        if talkNormally[giver] then return false end
    end
    return true
end

local function RefreshSkipConversation(row, givers)
    row.givers = givers
    local isKnown = #givers > 0
    ZO_CheckButton_SetCheckState(row.skipConversation, IsSkipConversationTicked(givers))
    ZO_CheckButton_SetEnableState(row.skipConversation, isKnown)
    row.skipConversationLabel:SetColor((isKnown and ZO_SELECTED_TEXT or ZO_DISABLED_TEXT):UnpackRGBA())
end

local function CreateSkipConversation(row)
    local tick = WINDOW_MANAGER:CreateControlFromVirtual(nil, row, "ZO_CheckButton")
    ZO_CheckButton_SetToggleFunction(tick, function(_, isTicked) this.SetSkipConversation(row.givers, isTicked) end)
    local label = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
    label:SetFont("ZoFontGame")
    label:SetText("Skip conversation")
    label:SetAnchor(LEFT, tick, RIGHT, 5, 0)
    label:SetMouseEnabled(true)
    label:SetHandler("OnMouseUp", function(_, button, isInside)
        if isInside and button == MOUSE_BUTTON_INDEX_LEFT then ZO_CheckButton_OnClicked(tick, button) end
    end)
    for _, control in ipairs({ tick, label }) do
        control:SetHandler("OnMouseEnter", function()
            ZO_Tooltips_ShowTextTooltip(tick, TOP, GetSkipConversationTooltip(row.givers))
        end)
        control:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)
    end
    row.skipConversation, row.skipConversationLabel = tick, label
end

-- A giver's heading opens and closes on a click anywhere on its arrow or name.
local function CreateHeadingArrow(row)
    row.arrow = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
    row.arrow:SetDimensions(HEADING_ARROW_SIZE, HEADING_ARROW_SIZE)
    row.arrow:SetAnchor(TOPLEFT, row, TOPLEFT, 2, 5)
    row.arrow:SetMouseEnabled(true)
    for _, control in ipairs({ row.arrow, row.nameLabel }) do
        control:SetHandler("OnMouseUp", function(_, button, isInside)
            if row.group ~= nil and isInside and button == MOUSE_BUTTON_INDEX_LEFT then
                this.ToggleGiverOpen(row.group)
            end
        end)
    end
end

local function CreateListRow(control, index, kind)
    local row = WINDOW_MANAGER:CreateControl(nil, control.scrollChild, CT_CONTROL)
    row:SetDimensions(control.scroll:GetWidth(), ROW_HEIGHT)
    row:SetAnchor(TOPLEFT, control.scrollChild, TOPLEFT, 0, (index - 1) * ROW_HEIGHT)
    row.nameLabel = WINDOW_MANAGER:CreateControl(nil, row, CT_LABEL)
    row.nameLabel:SetFont("ZoFontGame")
    row.nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 4, 4)
    row.nameLabel:SetMouseEnabled(true)
    row.nameLabel:SetHandler("OnMouseEnter", function(label)
        if label:WasTruncated() then ZO_Tooltips_ShowTextTooltip(label, TOP, row.fullText) end
    end)
    row.nameLabel:SetHandler("OnMouseExit", ZO_Tooltips_HideTextTooltip)

    if kind == "current" then
        row.nameLabel:SetDimensions(math.max(100, control.scroll:GetWidth() - 244), 24)
        row.dropNow = CreateActionButton(row, "Drop Now", 92, control.scroll:GetWidth() - 230, function()
            this.DropNow(row.journalIndex, row.questName)
        end)
        row.dropAlways = CreateActionButton(row, "Drop Always", 128, control.scroll:GetWidth() - 132, function()
            this.AddAlways(row.questName)
        end)
    else
        CreateHeadingArrow(row)
        CreateSkipConversation(row)
        row.remove = CreateActionButton(row, "Remove", 92, control.scroll:GetWidth() - 98, function()
            this.RemoveAlways(row.questName)
        end)
    end
    control.rows[index] = row
    return row
end

local function LayoutAutoRefuseRow(row, width, entry)
    local isHeading = entry.heading ~= nil
    local hasTick = entry.givers ~= nil
    -- Under a heading, a quest lines up with the giver's name.
    local indent = (isHeading or not hasTick) and GROUPED_QUEST_INDENT or 0
    -- A heading has no Remove button, so its tick goes in that place and leaves more room for the name.
    local tickLeft = width - (isHeading and 176 or 274)
    local nameRight = hasTick and tickLeft - 8 or width - 106
    row.nameLabel:ClearAnchors()
    row.nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 4 + indent, 4)
    row.nameLabel:SetFont(isHeading and "ZoFontGameBold" or "ZoFontGame")
    row.nameLabel:SetDimensions(math.max(100, nameRight - 4 - indent), 24)
    row.arrow:SetHidden(not isHeading)
    if isHeading then
        row.arrow:SetTexture(entry.isClosed and "EsoUI/Art/Buttons/tree_closed_up.dds"
            or "EsoUI/Art/Buttons/tree_open_up.dds")
    end
    row.skipConversation:SetHidden(not hasTick)
    row.skipConversationLabel:SetHidden(not hasTick)
    row.remove:SetHidden(isHeading)
    row.skipConversation:ClearAnchors()
    row.skipConversation:SetAnchor(TOPLEFT, row, TOPLEFT, tickLeft, 8)
    row.remove:ClearAnchors()
    row.remove:SetAnchor(TOPLEFT, row, TOPLEFT, width - 98, 3)
end

local function LayoutListRow(control, row, kind, entry)
    local width = control.scroll:GetWidth()
    row:SetDimensions(width, ROW_HEIGHT)
    if kind == "current" then
        row.nameLabel:SetDimensions(math.max(100, width - 244), 24)
        row.dropNow:ClearAnchors()
        row.dropNow:SetAnchor(TOPLEFT, row, TOPLEFT, width - 230, 3)
        row.dropAlways:ClearAnchors()
        row.dropAlways:SetAnchor(TOPLEFT, row, TOPLEFT, width - 132, 3)
    else
        LayoutAutoRefuseRow(row, width, entry)
    end
end

local function RefreshListControl(control, kind)
    local entries
    if kind == "current" then
        entries = this.state.activeQuests
    else
        entries = settings.BuildListRows(this.GetSelectedProfile(), this.state.accountWide.questGivers,
            this.state.accountWide.listSort, this.state.accountWide.closedGivers)
    end

    for index, entry in ipairs(entries) do
        local row = control.rows[index] or CreateListRow(control, index, kind)
        LayoutListRow(control, row, kind, entry)
        row.questName = kind == "current" and entry.name or entry.questName
        row.journalIndex = entry.journalIndex
        row.group = entry.group
        row.fullText = entry.heading or row.questName
        row.nameLabel:SetText(row.fullText)
        row:SetHidden(false)
        if kind == "current" then
            row.dropAlways:SetEnabled(not this.ContainsName(entry.name, this.GetSelectedAutoRefuseList()))
        elseif entry.givers ~= nil then
            RefreshSkipConversation(row, entry.givers)
        end
    end
    for index = #entries + 1, #control.rows do
        control.rows[index]:SetHidden(true)
    end
    control.scrollChild:SetWidth(control.scroll:GetWidth())
    control.scrollChild:SetHeight(math.max(1, #entries) * ROW_HEIGHT)
    ZO_Scroll_UpdateScrollBar(control.scroll)
end

local function CreateListControl(control, kind)
    control.rows = {}
    control.scroll = WINDOW_MANAGER:CreateControlFromVirtual(control:GetName() .. "ScrollContainer", control, "ZO_ScrollContainer")
    control.scroll:SetAnchorFill(control)
    control.scrollChild = control.scroll:GetNamedChild("ScrollChild")
    assert(control.scrollChild ~= nil, "QuestBlocker list is missing its ScrollChild")
    control.scrollChild:SetWidth(control.scroll:GetWidth())
    RefreshListControl(control, kind)
end

local function RefreshCurrentList(control)
    RefreshListControl(control, "current")
end

local function RefreshAutoRefuseList(control)
    RefreshListControl(control, "auto")
end

local function RefreshCopyChoices()
    local control = _G[COPY_SOURCE_CONTROL]
    assert(control ~= nil, "QuestBlocker profile-copy dropdown was not created")
    local labels, keys = GetCopyChoices()
    local selectionExists = false
    for _, key in ipairs(keys) do
        if key == copySourceKey then selectionExists = true end
    end
    if not selectionExists then copySourceKey = nil end
    control:UpdateChoices(labels, keys)
end

function settings.RefreshCopySources()
    RefreshCopyChoices()
end

function settings.Refresh()
    CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", settings.panel)
end

local function BuildMessageControls()
    local controls = {}
    local definitions = {
        { category = "enabledChanged", label = "Enabled/Disabled" },
        { category = "questDrop", label = "Quest drop" },
        { category = "error", label = "Error" },
    }
    for _, definition in ipairs(definitions) do
        for _, destination in ipairs({ "hud", "chat" }) do
            local category = definition.category
            local destinationName = destination
            controls[#controls + 1] = {
                type = "checkbox",
                name = "On " .. definition.label .. " - show in " .. destinationName,
                getFunc = function()
                    return this.state.accountWide.messages[category][destinationName]
                end,
                setFunc = function(value)
                    this.SetMessageDestination(category, destinationName, value)
                end,
            }
        end
    end
    return controls
end

-- LibAddonMenu creates every expander closed, and doesn't say when the player opens or closes one.
local function RestoreSection(key, controlName)
    local section = _G[controlName]
    assert(section ~= nil, "QuestBlocker settings expander was not created: " .. controlName)
    if not section.open and not this.state.accountWide.closedSections[key] then
        section.open = true
        section.animation:PlayFromStart()
    end
    -- The title and the strip along the bottom both open and close it.
    for _, toggle in ipairs({ section.label, section.btmToggle }) do
        ZO_PostHookHandler(toggle, "OnMouseUp", function() this.SetSectionOpen(key, section.open) end)
    end
end

local function OnPanelControlsCreated(panel)
    if panel ~= settings.panel then return end
    CALLBACK_MANAGER:UnregisterCallback("LAM-PanelControlsCreated", OnPanelControlsCreated)
    for key, controlName in pairs(SECTIONS) do RestoreSection(key, controlName) end
    assert(_G[COPY_SOURCE_CONTROL] ~= nil and type(_G[COPY_SOURCE_CONTROL].UpdateChoices) == "function",
        "QuestBlocker profile-copy dropdown was not created")
    local copyButton = _G[COPY_BUTTON_CONTROL]
    assert(copyButton ~= nil and copyButton.button ~= nil and _G[COPY_SOURCE_CONTROL].combobox ~= nil,
        "QuestBlocker profile-copy controls are incomplete")
    copyButton.button:ClearAnchors()
    copyButton.button:SetAnchor(LEFT, _G[COPY_SOURCE_CONTROL].combobox, RIGHT, 8, 0)
    for _, controlName in ipairs({ CURRENT_LIST_CONTROL, AUTO_LIST_CONTROL }) do
        local control = _G[controlName]
        assert(control ~= nil and control.scrollChild ~= nil and type(control.rows) == "table",
            "QuestBlocker scrollable list was not initialized: " .. controlName)
    end
end

local function RegisterCopyDialog()
    ZO_Dialogs_RegisterCustomDialog("QUESTBLOCKER_CONFIRM_PROFILE_COPY", {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = "Replace Settings" },
        mainText = {
            text = function(dialog)
                return "Replace the selected Auto-Refuse list, its Skip conversation ticks, Skip all dialog and Skip books "
                    .. "with those of " .. dialog.data.sourceLabel .. "?\nThis cannot be undone."
            end,
        },
        buttons = {
            {
                text = "Replace",
                callback = function(dialog)
                    this.CopyProfile(dialog.data.sourceKey, dialog.data.destination)
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

local function ShowCopyConfirmation()
    if copySourceKey == nil then return end
    local destination = this.GetSelectedAutoRefuseList()
    local source = this.ValidateCopySource(copySourceKey, destination)
    if source == nil then return end
    local label = copySourceKey == "$AccountWide" and "Account-wide"
        or source["$LastCharacterName"] or ("Character " .. tostring(copySourceKey))
    ZO_Dialogs_ShowDialog("QUESTBLOCKER_CONFIRM_PROFILE_COPY", {
        sourceKey = copySourceKey,
        sourceLabel = label,
        destination = destination,
    })
end

function settings.Initialize()
    RegisterCopyDialog()
    settings.panel = LibAddonMenu2:RegisterAddonPanel(PANEL_ID, {
        type = "panel",
        name = this.DisplayName,
        author = "@Tim-P",
        version = this.Version,
        registerForRefresh = true,
    })
    assert(settings.panel ~= nil, "LibAddonMenu did not create the QuestBlocker settings panel")
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", OnPanelControlsCreated)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == settings.panel then this.RefreshActiveQuests() end
    end)

    local copyLabels, copyKeys = GetCopyChoices()
    local controls = {
        {
            type = "submenu",
            name = "Account-wide options",
            reference = SECTIONS.account,
            controls = {
                {
                    type = "checkbox",
                    name = "Currently enabled",
                    getFunc = function() return this.state.accountWide.enabled end,
                    setFunc = function(value) this.SetEnabled(value) end,
                },
                {
                    type = "dropdown",
                    name = "Hold to pause QuestBlocker",
                    tooltip = "Hold this key as you start talking to someone, open a book or pick up a quest. The "
                        .. "conversation or book opens normally, and the quest is kept even if it is on your list.",
                    choices = { "Shift", "Ctrl", "Alt", "None" },
                    choicesValues = { "shift", "ctrl", "alt", "none" },
                    getFunc = function() return this.state.accountWide.pauseKey end,
                    setFunc = function(value) this.SetPauseKey(value) end,
                },
            },
        },
        {
            type = "submenu",
            name = "Messages",
            reference = SECTIONS.messages,
            controls = BuildMessageControls(),
        },
        {
            type = "submenu",
            name = "Per-character options",
            reference = SECTIONS.character,
            controls = {
                {
                    type = "checkbox",
                    name = function()
                        return "Use shared settings rather than " .. GetUnitName("player") .. "'s own"
                    end,
                    tooltip = "Covers the Auto-Refuse list, its Skip conversation ticks, Skip all dialog and Skip books. "
                        .. "When off, this character uses its own.",
                    getFunc = function() return this.state.character.useAccountWideList end,
                    setFunc = function(value) this.SetUseAccountWideList(value) end,
                },
                {
                    type = "dropdown",
                    name = "Copy from",
                    choices = copyLabels,
                    choicesValues = copyKeys,
                    reference = COPY_SOURCE_CONTROL,
                    width = "half",
                    getFunc = function() return copySourceKey end,
                    setFunc = function(value) copySourceKey = value end,
                },
                {
                    type = "button",
                    name = "Go",
                    width = "half",
                    reference = COPY_BUTTON_CONTROL,
                    disabled = function() return copySourceKey == nil end,
                    func = ShowCopyConfirmation,
                },
                {
                    type = "dropdown",
                    name = "Skip all dialog",
                    tooltip = "Skip every conversation, whether or not the quest giver is on your list. PvP only means "
                        .. "Cyrodiil and Imperial City. With None, only the givers of quests on your list are skipped. "
                        .. "A quest giver whose Skip conversation you have unticked still isn't skipped.",
                    choices = { "PvP only", "All", "None" },
                    choicesValues = { "pvp", "all", "none" },
                    getFunc = function() return this.GetSelectedProfile().skipAllDialog end,
                    setFunc = function(value) this.SetSkipAllDialog(value) end,
                },
                {
                    type = "dropdown",
                    name = "Skip books",
                    tooltip = "Close books, notes and letters as soon as you open them in the world. All except quest books "
                        .. "still shows those that start a quest or move one on. You can read collected books in the Lore "
                        .. "Library. To read one straight away, hold the \"Hold to pause QuestBlocker\" key (Shift by "
                        .. "default) as you open it.",
                    choices = { "All", "None", "All except quest books" },
                    choicesValues = { "all", "none", "notQuest" },
                    getFunc = function() return this.GetSelectedProfile().skipBooks end,
                    setFunc = function(value) this.SetSkipBooks(value) end,
                },
            },
        },
        {
            type = "submenu",
            name = "Current quests",
            reference = SECTIONS.current,
            controls = {
                {
                    type = "custom",
                    reference = CURRENT_LIST_CONTROL,
                    minHeight = LIST_VIEWPORT_HEIGHT,
                    maxHeight = LIST_VIEWPORT_HEIGHT,
                    createFunc = function(control) CreateListControl(control, "current") end,
                    refreshFunc = RefreshCurrentList,
                },
            },
        },
        {
            type = "submenu",
            name = "Auto-Refuse list",
            reference = SECTIONS.auto,
            controls = {
                {
                    type = "dropdown",
                    name = "Sort by",
                    choices = { "Name", "Quest giver" },
                    choicesValues = { "name", "giver" },
                    getFunc = function() return this.state.accountWide.listSort end,
                    setFunc = function(value) this.SetListSort(value) end,
                },
                {
                    type = "custom",
                    reference = AUTO_LIST_CONTROL,
                    minHeight = LIST_VIEWPORT_HEIGHT,
                    maxHeight = LIST_VIEWPORT_HEIGHT,
                    createFunc = function(control) CreateListControl(control, "auto") end,
                    refreshFunc = RefreshAutoRefuseList,
                },
            },
        },
    }
    LibAddonMenu2:RegisterOptionControls(PANEL_ID, controls)
end
