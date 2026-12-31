local ACUR = AntiquityCurator

local UI = {}
ACUR.UI = UI

local ROW_TYPE = 1
local ROW_HEIGHT = 34

local URGENCY_COLOR = {
    [ACUR.URGENCY_EXPIRED] = ACUR.COLOR.urgent,
    [ACUR.URGENCY_URGENT]  = ACUR.COLOR.urgent,
    [ACUR.URGENCY_SOON]    = ACUR.COLOR.soon,
    [ACUR.URGENCY_OK]      = ACUR.COLOR.value,
}

-- Where the game has the same word, these tables, the column headers and the
-- tooltip use its string, so it is right in every language the game has. Only
-- what the game does not say is in Localization/.
local REWARD_LABEL = {
    [ACUR.REWARD_FURNISHING]  = GetString("SI_ITEMTYPE", ITEMTYPE_FURNISHING),
    [ACUR.REWARD_TREASURE]    = GetString("SI_SPECIALIZEDITEMTYPE", SPECIALIZED_ITEMTYPE_TREASURE),
    [ACUR.REWARD_MYTHIC]      = GetString("SI_ITEMDISPLAYQUALITY", ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE),
    [ACUR.REWARD_GEAR]        = GetString(SI_ARMORY_EQUIPMENT_LABEL),
    [ACUR.REWARD_MOTIF]       = GetString("SI_ITEMTYPE", ITEMTYPE_RACIAL_STYLE_MOTIF),
    -- Formatted to drop the grammar mark in the French "Recette^f".
    [ACUR.REWARD_RECIPE]      = zo_strformat(GetString("SI_ITEMTYPE", ITEMTYPE_RECIPE)),
    [ACUR.REWARD_COLLECTIBLE] = GetString(SI_ITEM_FORMAT_STR_COLLECTIBLE),
    [ACUR.REWARD_CURRENCY]    = GetString(SI_INVENTORY_MODE_CURRENCY),
    -- The game has many "Other" and "None": these two read right on their own
    -- in every language, and this "None" is feminine, like "reward".
    [ACUR.REWARD_OTHER]       = GetString(SI_GAMEPAD_HOUSING_PERMISSIONS_GUILD_OTHER),
    [ACUR.REWARD_NONE]        = GetString(SI_HOUSE_TOURS_LISTING_TAGS_NONE),
}

local FILTER_LABEL = {
    [ACUR.FILTER_ALL]          = GetString(SI_ANTIQUITY_SCRYABLE_ALL_LEADS_SUBCATEGORY),
    [ACUR.FILTER_CURRENT_ZONE] = GetString(SI_ACUR_FILTER_ZONE),
    [ACUR.FILTER_EXPIRING]     = GetString(SI_ACUR_FILTER_EXPIRING),
    [ACUR.FILTER_FURNISHING]   = GetString("SI_ITEMFILTERTYPE", ITEMFILTERTYPE_FURNISHING),
    -- Plural in French, unlike the reward's own label.
    [ACUR.FILTER_TREASURE]     = GetString("SI_ITEMTYPE", ITEMTYPE_TREASURE),
    [ACUR.FILTER_MOTIFS]       = GetString("SI_ITEMTYPEDISPLAYCATEGORY", ITEM_TYPE_DISPLAY_CATEGORY_STYLE_MOTIF),
    [ACUR.FILTER_FRAGMENTS]    = GetString(SI_ANTIQUITY_FRAGMENTS),
    [ACUR.FILTER_NEVER_DONE]   = GetString(SI_ACUR_FILTER_NEVER),
}

-- The floating window and its list, and the Journal tab's list. Each list is
-- its own LeadList over its own copy of AntiquityCuratorContents; filter,
-- checkbox and sort are shared through the saved variables, search is per list.
local window, windowView, journalView

--------------------------------------------------------------------------------
-- Text for a row
--------------------------------------------------------------------------------

local function ExpiresText(entry, now)
    if entry.noExpiry then
        return ACUR.COLOR.dim .. GetString(SI_ACUR_NO_EXPIRY) .. ACUR.COLOR.r
    end
    local secondsLeft = entry.expiresAt - now
    local urgency = ACUR.Classify.Urgency(secondsLeft, ACUR.db.urgentDays, ACUR.db.soonDays)
    if urgency == ACUR.URGENCY_EXPIRED then
        return ACUR.COLOR.urgent .. GetString(SI_ACUR_EXPIRED) .. ACUR.COLOR.r
    end
    local text = ACUR.Classify.TidySpaces(ZO_FormatTimeLargestTwo(secondsLeft, TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL_HIDE_ZEROES))
    return URGENCY_COLOR[urgency] .. text .. ACUR.COLOR.r
end

local function RewardText(entry)
    local kind = REWARD_LABEL[entry.rewardKind]
    local detail = entry.rewardName
    if entry.rewardKind == ACUR.REWARD_TREASURE and entry.rewardValue > 0 then
        detail = zo_strformat(SI_MONEY_FORMAT, ZO_CommaDelimitNumber(entry.rewardValue))
    end
    if entry.isFragment then
        kind = zo_strformat(SI_ACUR_FRAGMENT_OF, entry.setFound or 0, entry.setTotal or 0, kind)
    end
    if detail == "" then
        return kind
    end
    return ACUR.COLOR.dim .. kind .. ACUR.COLOR.r .. "  " .. detail
end

-- Times recovered against codex entries: "1/3", "4/3" once past the codex.
-- Green while never dug, grey once the codex is complete (only the reward is
-- left to gain), plain while entries are still locked.
local CODEX_COLOR = {
    [ACUR.CODEX_NEW]      = ACUR.COLOR.good,
    [ACUR.CODEX_PARTIAL]  = ACUR.COLOR.value,
    [ACUR.CODEX_COMPLETE] = ACUR.COLOR.dim,
    [ACUR.CODEX_NONE]     = ACUR.COLOR.value,
}

local function DoneText(entry)
    local progress = ACUR.Classify.CodexProgress(entry.numRecovered, entry.loreTotal)
    local text
    if entry.loreTotal > 0 then
        text = zo_strformat(SI_ACUR_CODEX_PROGRESS, entry.numRecovered, entry.loreTotal)
    else
        text = tostring(entry.numRecovered)
    end
    return CODEX_COLOR[progress] .. text .. ACUR.COLOR.r
end

--------------------------------------------------------------------------------
-- The list
--------------------------------------------------------------------------------

-- Languages whose countdown does not fit the Expires column of UI.xml (90): the
-- game writes "33 Tage 12 h" in German for "33d 12h", and "23小时 59分钟" in
-- Chinese for "23h 59m". The room comes from the antiquity name (262), so the
-- two must add up to 352.
local COLUMN_WIDTHS = {
    de = { Name = 236, Expires = 116 },
    zh = { Name = 236, Expires = 116 },
}

-- `parent` holds the columns: a row, or the headers.
local function ApplyColumnWidths(parent)
    local widths = COLUMN_WIDTHS[GetCVar("Language.2")]
    if not widths then return end
    for column, width in pairs(widths) do
        parent:GetNamedChild(column):SetWidth(width)
    end
end

local LeadList = ZO_SortFilterList:Subclass()

function LeadList:New(...)
    return ZO_SortFilterList.New(self, ...)
end

function LeadList:Initialize(control)
    ZO_SortFilterList.Initialize(self, control)

    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "AntiquityCuratorRow", ROW_HEIGHT, function(row, data)
        self:SetupRow(row, data)
    end)
    ZO_ScrollList_EnableHighlight(self.list, "ZO_ThinListHighlight")
    self:SetAlternateRowBackgrounds(true)
    self:SetAutomaticallyColorRows(false)
    self:SetEmptyText(GetString(SI_ACUR_EMPTY))
    ApplyColumnWidths(control:GetNamedChild("Headers"))

    self.masterList = {}
    self.searchText = ""
    self.numHiddenBySkill = 0
    self.summaryLabel = control:GetNamedChild("Summary")
    self.sortFunction = function(a, b)
        return ZO_TableOrderingFunction(a.data, b.data, self.currentSortKey, ACUR.Classify.SORT_KEYS, self.currentSortOrder)
    end
    -- How the search box, a child of this control, finds its list.
    control.view = self

    self:InitializeFilter()
    self:InitializeSkillCheckBox()
    self:ApplySavedState()

    -- Redraws the visible rows, not the data, so the countdowns tick.
    self:SetUpdateInterval(30)
end

function LeadList:InitializeFilter()
    local comboBox = ZO_ComboBox_ObjectFromContainer(self.control:GetNamedChild("Filter"))
    comboBox:SetSortsItems(false)
    comboBox:SetFont("ZoFontWinT1")
    self.filterComboBox = comboBox
    self.filterItems = {}

    local function OnSelected(_, _, item)
        self:SetFilter(item.filterId)
    end

    for _, filterId in ipairs(ACUR.FILTERS) do
        local item = comboBox:CreateItemEntry(FILTER_LABEL[filterId], OnSelected)
        item.filterId = filterId
        comboBox:AddItem(item, ZO_COMBOBOX_SUPPRESS_UPDATE)
        self.filterItems[filterId] = item
    end
end

function LeadList:InitializeSkillCheckBox()
    self.skillCheckBox = self.control:GetNamedChild("HideSkillTooLow")
    ZO_CheckButton_SetLabelText(self.skillCheckBox, GetString(SI_ACUR_HIDE_SKILL_LOW))
    ZO_CheckButton_SetToggleFunction(self.skillCheckBox, function(_, checked)
        UI.SetHideSkillTooLow(checked)
    end)
end

function LeadList:ApplySkillCheckBox()
    ZO_CheckButton_SetCheckState(self.skillCheckBox, ACUR.db.hideSkillTooLow)
end

-- Filter, checkbox and sort live in the saved variables, so the window and the
-- Journal tab agree. Each list re-reads them when it is about to show.
function LeadList:ApplySavedState()
    local filterId = ACUR.db.lastFilter
    if not self.filterItems[filterId] then filterId = ACUR.FILTER_ALL end
    self.filterId = filterId
    local IGNORE_CALLBACK = true
    self.filterComboBox:SelectItem(self.filterItems[filterId], IGNORE_CALLBACK)
    self:ApplySkillCheckBox()

    -- 0.1.0 saved "secondsLeft", which no column uses.
    if not ACUR.Classify.SORT_KEYS[ACUR.db.sortKey] then
        ACUR.db.sortKey = ACUR.defaults.sortKey
    end
    self.sortHeaderGroup:SelectHeaderByKey(ACUR.db.sortKey, true, true,
        ACUR.db.sortAscending and ZO_SORT_ORDER_UP or ZO_SORT_ORDER_DOWN)
    self.currentSortKey = ACUR.db.sortKey
    self.currentSortOrder = ACUR.db.sortAscending
end

function LeadList:IsShown()
    return not self.control:IsControlHidden()
end

-- Rebuilds from the game with the saved filter and sort.
function LeadList:Open()
    self:ApplySavedState()
    self:RefreshData()
end

-- The counts are of every lead held, whatever is filtered out, so an expiring
-- lead the checkbox hides still shows up in them.
function LeadList:RefreshSummary()
    local summary = ACUR.Classify.Summarize(self.masterList, GetTimeStamp(), ACUR.db.urgentDays, ACUR.db.soonDays)
    local text = zo_strformat(SI_ACUR_SUMMARY, summary.total, summary.urgent, summary.soon,
        ACUR.db.urgentDays, ACUR.db.soonDays)
    if self.numHiddenBySkill > 0 then
        text = text .. "  ·  " .. zo_strformat(SI_ACUR_SUMMARY_HIDDEN, self.numHiddenBySkill)
    end
    self.summaryLabel:SetText(text)
end

function LeadList:SetSearch(text)
    self.searchText = text
    self:RefreshFilters()
end

function LeadList:BuildMasterList()
    self.masterList = ACUR.Model.BuildLeads()
end

function LeadList:FilterScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    ZO_ClearNumericallyIndexedTable(scrollData)

    local shown
    shown, self.numHiddenBySkill = ACUR.Classify.SelectEntries(self.masterList, {
        filterId        = self.filterId,
        search          = self.searchText,
        hideSkillTooLow = ACUR.db.hideSkillTooLow,
        context = {
            zoneId   = ACUR.Model.CurrentZoneId(),
            soonDays = ACUR.db.soonDays,
            now      = GetTimeStamp(),
        },
    })
    for _, entry in ipairs(shown) do
        table.insert(scrollData, ZO_ScrollList_CreateDataEntry(ROW_TYPE, entry))
    end
end

function LeadList:SortScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    table.sort(scrollData, self.sortFunction)
end

function LeadList:OnSortHeaderClicked(key, order)
    ACUR.db.sortKey = key
    ACUR.db.sortAscending = order
    ZO_SortFilterList.OnSortHeaderClicked(self, key, order)
end

function LeadList:CommitScrollList()
    ZO_SortFilterList.CommitScrollList(self)
    self:RefreshSummary()
end

function LeadList:SetupRow(row, data)
    local now = GetTimeStamp()
    if not row.view then
        ApplyColumnWidths(row)
    end
    row.data = data
    row.view = self

    row:GetNamedChild("Icon"):SetTexture(data.icon)
    row:GetNamedChild("Name"):SetText(GetAntiquityQualityColor(data.quality):Colorize(data.name))
    row:GetNamedChild("Zone"):SetText(data.zoneName)
    row:GetNamedChild("Expires"):SetText(ExpiresText(data, now))
    row:GetNamedChild("Reward"):SetText(RewardText(data))
    row:GetNamedChild("Done"):SetText(DoneText(data))

    ZO_SortFilterList.SetupRow(self, row, data)
end

function LeadList:SetFilter(filterId)
    self.filterId = filterId
    ACUR.db.lastFilter = filterId
    self:RefreshFilters()
end

--------------------------------------------------------------------------------
-- Tooltip and menu
--------------------------------------------------------------------------------

local function TooltipText(entry)
    local lines = { entry.name }

    if entry.isFragment then
        table.insert(lines, zo_strformat(SI_ACUR_TT_SET, entry.setName, entry.setFound, entry.setTotal))
    end
    if entry.rewardName ~= "" then
        table.insert(lines, zo_strformat(SI_ACUR_TT_REWARD, entry.rewardName))
    end
    -- The game's own words ("Difficulty: Master"), in red when the player's
    -- scrying skill is too low for it, as the journal does.
    local difficulty = GetString("SI_ANTIQUITYDIFFICULTY", entry.difficulty)
    if entry.skillTooLow then
        difficulty = ZO_ERROR_COLOR:Colorize(difficulty .. " " .. GetString(SI_ACUR_TT_SKILL_LOW))
    end
    table.insert(lines, zo_strformat(SI_ANTIQUITY_DIFFICULTY_FORMATTER, difficulty))

    -- Harder antiquities take several successful scrys before the dig site
    -- shows; the game keeps that progress. Only worth a line once started.
    if entry.goalsDone > 0 and entry.goalsDone < entry.goalsTotal then
        table.insert(lines, zo_strformat(SI_ACUR_TT_PROGRESS, entry.goalsDone, entry.goalsTotal))
    end
    if entry.loreTotal > 0 then
        table.insert(lines, zo_strformat(SI_ANTIQUITY_CODEX_ENTRIES_FOUND, entry.loreFound, entry.loreTotal))
    end
    table.insert(lines, zo_strformat(SI_ACUR_TT_RECOVERED, entry.numRecovered))

    return table.concat(lines, "\n")
end

-- Both tooltips go to the left of the row, clear of the list.
local function ShowLeadTooltip(row)
    InitializeTooltip(InformationTooltip, row, RIGHT, -10, 0, LEFT)
    SetTooltipText(InformationTooltip, TooltipText(row.data))
end

-- Whether the character knows the motif, in the words of the game's gamepad
-- tooltip (ZO_Tooltip:LayoutBook in itemtooltips.lua). What the keyboard one
-- says is not in the game's Lua, so this may repeat it. Read on each hover, as
-- learning the motif changes it.
local function AddMotifKnowledge(itemLink)
    if not IsItemLinkBookPartOfCollection(itemLink) then return end
    local text
    if IsItemLinkBookKnown(itemLink) then
        text = GetString(SI_LORE_LIBRARY_IN_LIBRARY)
    else
        text = ZO_SUCCEEDED_TEXT:Colorize(GetString(SI_LORE_LIBRARY_USE_TO_LEARN))
    end
    ItemTooltip:AddVerticalPadding(18)
    ItemTooltip:AddLine(text, "ZoFontGameMedium", ZO_TOOLTIP_DEFAULT_COLOR:UnpackRGB())
end

-- The game's own tooltip for the reward, as its Antiquities tab shows it
-- (ZO_Rewards_Shared_ShowRewardTooltip in rewards_manager.lua), but without the
-- comparison with equipped gear: there is no room for it left of the list.
-- Returns false when there is no reward to show.
local function ShowRewardTooltip(row)
    local entry = row.data
    local rewardType = entry.rewardId ~= 0 and GetRewardType(entry.rewardId)
    if not rewardType then return false end

    local isList = rewardType == REWARD_ENTRY_TYPE_REWARD_LIST or rewardType == REWARD_ENTRY_TYPE_CHOICE
    local tooltip = isList and InformationTooltip or ItemTooltip
    local QUANTITY = 1
    InitializeTooltip(tooltip, row, RIGHT, -10, 0, LEFT)
    tooltip:SetReward(entry.rewardId, QUANTITY)
    if not isList then
        ItemTooltip:HideComparativeTooltips()
        if entry.rewardKind == ACUR.REWARD_MOTIF then
            AddMotifKnowledge(entry.reward.link)
        end
    end
    return true
end

local function TrackOnMap(entry)
    SetTrackedAntiquityId(entry.antiquityId)
    WORLD_MAP_MANAGER:ShowAntiquityOnMap(entry.antiquityId)
end

local function ShowRowMenu(row)
    local entry = row.data
    ClearMenu()
    AddMenuItem(GetString(SI_ACUR_MENU_TRACK), function() TrackOnMap(entry) end)
    if CanScryForAntiquity(entry.antiquityId) == ANTIQUITY_SCRYING_RESULT_SUCCESS then
        AddMenuItem(GetString(SI_ANTIQUITY_SCRY), function() ScryForAntiquity(entry.antiquityId) end)
    end
    if entry.reward.link then
        AddMenuItem(GetString(SI_ITEM_ACTION_LINK_TO_CHAT), function()
            ZO_LinkHandler_InsertLink(zo_strformat(SI_TOOLTIP_ITEM_NAME, entry.reward.link))
        end)
    end
    ShowMenu(row)
end

function UI.Row_OnMouseEnter(row)
    if not row.view then return end
    row.view:Row_OnMouseEnter(row)
    ShowLeadTooltip(row)
end

function UI.Row_OnMouseExit(row)
    if row.view then row.view:Row_OnMouseExit(row) end
    ClearTooltip(InformationTooltip)
end

function UI.Row_OnMouseUp(row, button, upInside)
    if not upInside or not row.data then return end
    if button == MOUSE_BUTTON_INDEX_LEFT then
        TrackOnMap(row.data)
    elseif button == MOUSE_BUTTON_INDEX_RIGHT then
        ShowRowMenu(row)
    end
end

-- The Reward column is a control of its own over the row: the row gets an exit
-- when the mouse enters it, so it highlights the row again.
function UI.Reward_OnMouseEnter(label)
    local row = label:GetParent()
    if not row.view then return end
    row.view:Row_OnMouseEnter(row)
    if not ShowRewardTooltip(row) then
        ShowLeadTooltip(row)
    end
end

function UI.Reward_OnMouseExit(label)
    UI.Row_OnMouseExit(label:GetParent())
    ClearTooltip(ItemTooltip)
end

function UI.Reward_OnMouseUp(label, button, upInside)
    UI.Row_OnMouseUp(label:GetParent(), button, upInside)
end

-- Box -> Search backdrop -> Contents, which carries its list as `view`.
function UI.OnSearchChanged(editBox)
    local contents = editBox:GetParent():GetParent()
    if contents.view then contents.view:SetSearch(editBox:GetText()) end
end

function UI.SettingsButton_OnMouseEnter(button)
    InitializeTooltip(InformationTooltip, button, BOTTOM, 0, -4, TOP)
    SetTooltipText(InformationTooltip, GetString(SI_GAME_MENU_SETTINGS))
end

-- The settings panel is a screen of its own: the Journal closes by itself when
-- it opens, the floating window has to be told.
function UI.OpenSettings()
    UI.HideWindow()
    ACUR.Settings.Open()
end

--------------------------------------------------------------------------------
-- Lists
--------------------------------------------------------------------------------

local function EachView(callback)
    if windowView then callback(windowView) end
    if journalView then callback(journalView) end
end

-- Lead, dig and skill events call this: rebuild whichever list is on screen; a
-- hidden one rebuilds when it next opens.
function UI.Refresh()
    EachView(function(view)
        if view:IsShown() then view:RefreshData() end
    end)
end

-- The checkbox above either list. Both follow it at once, in case the window is
-- open along with the Journal.
function UI.SetHideSkillTooLow(hide)
    ACUR.db.hideSkillTooLow = hide
    EachView(function(view)
        view:ApplySkillCheckBox()
        if view:IsShown() then view:RefreshFilters() end
    end)
end

-- Settings that change colours or buckets, not the data.
function UI.RefreshVisible()
    EachView(function(view)
        if view:IsShown() then
            view:RefreshVisible()
            view:RefreshSummary()
        end
    end)
end

-- Called by Journal.lua once its panel exists.
function UI.CreateJournalView(panel)
    journalView = LeadList:New(panel:GetNamedChild("Contents"))
    return journalView
end

--------------------------------------------------------------------------------
-- Floating window
--------------------------------------------------------------------------------

local function ApplyPosition()
    local saved = ACUR.db.window
    window:ClearAnchors()
    window:SetAnchor(saved.point, GuiRoot, saved.relPoint, saved.x, saved.y)
end

function UI.Initialize()
    window = AntiquityCuratorWindow
    windowView = LeadList:New(window:GetNamedChild("Contents"))

    window:SetMovable(not ACUR.db.lockWindow)
    ApplyPosition()

    -- Lets Escape close it and frees the mouse cursor, like the game's windows.
    SCENE_MANAGER:RegisterTopLevel(window, false)
end

function UI.IsWindowShown()
    return window and not window:IsHidden()
end

function UI.ShowWindow()
    if not window then return end
    windowView:Open()
    SCENE_MANAGER:ShowTopLevel(window)
end

function UI.HideWindow()
    if window then SCENE_MANAGER:HideTopLevel(window) end
end

function UI.ToggleWindow()
    if UI.IsWindowShown() then UI.HideWindow() else UI.ShowWindow() end
end

-- The Journal tab in the keyboard UI when it is on and could be added,
-- otherwise the floating window (gamepad mode, or a game patch broke the tab).
local function UseJournal()
    return ACUR.db.useJournal and ACUR.Journal.IsAvailable() and not IsInGamepadPreferredMode()
end

function UI.Toggle()
    if UseJournal() then
        UI.HideWindow()
        ACUR.Journal.Toggle()
    else
        UI.ToggleWindow()
    end
end

function UI.OnMoveStop()
    local _, point, _, relPoint, x, y = window:GetAnchor(0)
    ACUR.db.window = { point = point, relPoint = relPoint, x = x, y = y }
end

function UI.SetLocked(locked)
    if window then window:SetMovable(not locked) end
end

function UI.ResetPosition()
    ACUR.db.window = { point = CENTER, relPoint = CENTER, x = 0, y = 0 }
    if window then ApplyPosition() end
end
