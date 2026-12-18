-- RankedApi - Gamepad records screen.
-- A parametric-list scene with three sections:
--   Queue   : join a queue / leave the current queue
--   Ladder  : ranked players seen in Group Finder (+ link to the website ladder)
--   Matches : saved duels, newest first
--   A (primary)  : join / leave / submit, depending on the selected entry (needs /rankedkey)
--   B (back)     : close

RankedApi = RankedApi or {}
local R = RankedApi

local SCENE_NAME = "rankedApiGamepad"
local ENTRY_TEMPLATE = "ZO_GamepadMenuEntryTemplate"
local ICON_WIN  = "EsoUI/Art/Icons/Mapkey/mapkey_duel.dds"
local ICON_LOSS = "EsoUI/Art/Icons/Mapkey/mapkey_duel.dds"
local ICON_QUEUE = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_groupFinder.dds" -- same icon the game's Group Finder uses
-- Sorts right after Group Finder (100) and before Timed Activities (200)
-- in ZO_ACTIVITY_FINDER_SORT_PRIORITY.
local ACTIVITY_FINDER_PRIORITY = 150

local RankedGamepad = ZO_Gamepad_ParametricList_Screen:Subclass()

function RankedGamepad:New(...)
    local obj = ZO_Object.New(self)
    obj:Initialize(...)
    return obj
end

function RankedGamepad:Initialize(control)
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    self.scene = scene

    ZO_Gamepad_ParametricList_Screen.Initialize(self, control,
        ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, true, scene)

    self.headerData = {
        titleText = "Ranked Records",
        data1HeaderText = "Wins",
        data2HeaderText = "Losses",
        data3HeaderText = "Code",
    }
end

function RankedGamepad:SetupList(list)
    list:AddDataTemplate(ENTRY_TEMPLATE, ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction)
    list:AddDataTemplateWithHeader(ENTRY_TEMPLATE, ZO_SharedGamepadEntry_OnSetup,
        ZO_GamepadMenuEntryTemplateParametricListFunction, nil, "ZO_GamepadMenuEntryHeaderTemplate")
    list:SetOnSelectedDataChangedCallback(function(_, selectedData)
        self:RefreshTooltip(selectedData)
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybindStripDescriptor)
    end)
end

function RankedGamepad:InitializeKeybindStripDescriptors()
    self.keybindStripDescriptor = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = function()
                local data = self:GetMainList():GetTargetData()
                if not data then return "" end
                if data.queueMode then return "Join Queue" end
                if data.leaveQueue then return "Leave Queue" end
                if data.refreshLadder then return "Refresh" end
                if data.openLadder then return "Open" end
                return (data.record and data.record.sent) and "Resubmit" or "Submit"
            end,
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = function()
                local data = self:GetMainList():GetTargetData()
                return data ~= nil and data.ladderEntry == nil -- ladder rows have no action
            end,
            enabled = function()
                local data = self:GetMainList():GetTargetData()
                -- Only submitting a match needs the code.
                return not (data and data.record) or R.HasCode()
            end,
            callback = function()
                local data = self:GetMainList():GetTargetData()
                if not data then return end
                if data.queueMode then
                    R.JoinQueue(data.queueMode)
                elseif data.leaveQueue then
                    R.LeaveQueue()
                elseif data.refreshLadder then
                    R.RefreshLadder()
                elseif data.openLadder then
                    R.OpenLadderWebsite()
                elseif data.record then
                    R.SubmitRecord(data.record)
                end
            end,
        },
    }
    ZO_Gamepad_AddBackNavigationKeybindDescriptors(self.keybindStripDescriptor,
        GAME_NAVIGATION_TYPE_BUTTON)
end

function RankedGamepad:GetSelectedRecord()
    local data = self:GetMainList():GetTargetData()
    return data and data.record
end

local function FormatTitle(rec)
    return string.format("%s  %s",
        rec.won and "|c55ff55WIN|r" or "|cff5555LOSS|r", rec.opponent)
end

local function FormatDetails(rec)
    local zoneName = (rec.zone and rec.zone ~= 0) and GetZoneNameById(rec.zone) or "Unknown"
    return table.concat({
        string.format("Opponent: %s", rec.opponent),
        string.format("Result: %s (%d - %d)", rec.won and "Win" or "Loss", rec.myScore, rec.oppScore),
        string.format("Zone: %s", zoneName),
        string.format("Date: %s", GetDateStringFromTimestamp(rec.ended)),
        string.format("Submitted: %s", rec.sent and "Browser opened" or "Not sent"),
    }, "\n")
end

local function FormatQueueDetails(data)
    local q = R.GetQueue()
    local lines = {}
    if q then
        lines[#lines + 1] = string.format("Queued for: %s", R.GetQueueModeName(q.mode))
        lines[#lines + 1] = string.format("Status: %s", R.GetQueueStatusText(q))
        if q.opponent then lines[#lines + 1] = string.format("Opponent: %s", q.opponent) end
        lines[#lines + 1] = string.format("Since: %s", GetDateStringFromTimestamp(q.since))
    else
        lines[#lines + 1] = "Not queued."
        lines[#lines + 1] = "Uses the Group Finder (Custom). Leave your group first."
    end
    if data.queueMode and q then
        lines[#lines + 1] = "Joining this queue will leave your current one."
    end
    return table.concat(lines, "\n")
end

local function FormatLadderDetails(data)
    local _, updated = R.GetLadder()
    local lines = {}
    local e = data.ladderEntry
    if e then
        local games = e.wins + e.losses
        lines[#lines + 1] = string.format("#%d  %s%s", data.rank, e.name, e.isMe and " (you)" or "")
        lines[#lines + 1] = string.format("Record: %d W / %d L", e.wins, e.losses)
        lines[#lines + 1] = string.format("Win rate: %d%%", games > 0 and zo_round(100 * e.wins / games) or 0)
    elseif data.openLadder then
        lines[#lines + 1] = "Opens the full, server-verified ladder on the website."
    else
        lines[#lines + 1] = "Lists players currently hosting a ranked Group Finder listing."
    end
    if not data.openLadder then
        lines[#lines + 1] = "Records shown here are self-reported by each player's add-on."
        lines[#lines + 1] = updated and ("Updated: " .. GetDateStringFromTimestamp(updated)) or "Not refreshed yet."
    end
    return table.concat(lines, "\n")
end

function RankedGamepad:RefreshTooltip(selectedData)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    if not selectedData then return end
    if selectedData.ladderEntry or selectedData.refreshLadder or selectedData.openLadder then
        GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_TOOLTIP, FormatLadderDetails(selectedData))
    elseif selectedData.record then
        GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_TOOLTIP, FormatDetails(selectedData.record))
    elseif selectedData.queueMode or selectedData.leaveQueue then
        GAMEPAD_TOOLTIPS:LayoutTextBlockTooltip(GAMEPAD_LEFT_TOOLTIP, FormatQueueDetails(selectedData))
    end
end

function RankedGamepad:RefreshHeader()
    local wins, losses = R.GetTotals()
    self.headerData.data1Text = tostring(wins)
    self.headerData.data2Text = tostring(losses)
    self.headerData.data3Text = R.HasCode() and "Set" or "Not set"
    local q = R.GetQueue()
    self.headerData.data4HeaderText = "Queue"
    self.headerData.data4Text = q and R.GetQueueStatusText(q) or "None"
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

-- Adds an entry; the first entry of each section gets a header.
local function AddSectionEntry(list, entry, header, isFirst)
    if isFirst then
        entry:SetHeader(header)
        list:AddEntryWithHeader(ENTRY_TEMPLATE, entry)
    else
        list:AddEntry(ENTRY_TEMPLATE, entry)
    end
end

function RankedGamepad:RefreshList()
    local list = self:GetMainList()
    list:Clear()

    -- Queue section
    local q = R.GetQueue()
    local first = true
    if q then
        local leave = ZO_GamepadEntryData:New("Leave " .. R.GetQueueModeName(q.mode), ICON_QUEUE)
        leave:SetIconTintOnSelection(true)
        leave.leaveQueue = true
        AddSectionEntry(list, leave, "Queue", first)
        first = false
    end
    for _, mode in ipairs(R.QUEUE_MODES) do
        if not (q and q.mode == mode.id) then
            local join = ZO_GamepadEntryData:New("Join " .. mode.name, ICON_QUEUE)
            join:SetIconTintOnSelection(true)
            join.queueMode = mode.id
            AddSectionEntry(list, join, "Queue", first)
            first = false
        end
    end

    -- Ladder section
    local refresh = ZO_GamepadEntryData:New("Refresh Ladder", ICON_QUEUE)
    refresh:SetIconTintOnSelection(true)
    refresh.refreshLadder = true
    AddSectionEntry(list, refresh, "Ladder", true)

    local ladder = R.GetLadder()
    if ladder then
        for rank, e in ipairs(ladder) do
            local text = string.format("#%d  %s%s  %d-%d", rank,
                e.isMe and "|cffd700" or "", e.name .. (e.isMe and "|r" or ""), e.wins, e.losses)
            local row = ZO_GamepadEntryData:New(text)
            row.ladderEntry = e
            row.rank = rank
            list:AddEntry(ENTRY_TEMPLATE, row)
        end
    end

    local open = ZO_GamepadEntryData:New("Open Full Ladder (Browser)", ICON_QUEUE)
    open:SetIconTintOnSelection(true)
    open.openLadder = true
    list:AddEntry(ENTRY_TEMPLATE, open)

    -- Matches section
    local records = R.GetRecords()
    first = true
    for i = #records, 1, -1 do
        local rec = records[i]
        local entry = ZO_GamepadEntryData:New(FormatTitle(rec), rec.won and ICON_WIN or ICON_LOSS)
        entry:SetIconTintOnSelection(true)
        entry.record = rec
        AddSectionEntry(list, entry, "Matches", first)
        first = false
    end
    list:Commit()
end

function RankedGamepad:PerformUpdate()
    self.dirty = false
    self:RefreshList()
    self:RefreshHeader()
    self:RefreshTooltip(self:GetMainList():GetTargetData())
    KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybindStripDescriptor)
end

function RankedGamepad:OnShowing()
    self:PerformUpdate()
end

function RankedGamepad:OnHide()
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
end

---------------------------------------------------------------------------
-- Hooks used by Core.lua
---------------------------------------------------------------------------
-- Adds a "Ranked" entry to the gamepad Activity Finder list (Group menu, next to
-- Group Finder). Selecting it pushes our scene; Back returns to the list.
-- Uses the game's own ActivityFinderRoot_Gamepad:AddCategory, which isn't a
-- documented add-on API, so it's skipped if it's missing.
local function AddActivityFinderTab()
    local root = ZO_ACTIVITY_FINDER_ROOT_GAMEPAD
    if not (root and root.AddCategory) then return end
    root:AddCategory({
        name = "Ranked",
        menuIcon = ICON_QUEUE,
        disabledMenuIcon = ICON_QUEUE,
        sceneName = SCENE_NAME,
        tooltipDescription = "Join the ranked duel queue and view your match history.",
    }, ACTIVITY_FINDER_PRIORITY)
end

function R.InitializeGamepad()
    R.gamepad = RankedGamepad:New(RankedApi_GamepadTopLevel)
    AddActivityFinderTab()
    R.OnRecordsChanged = function()
        if R.gamepad and R.gamepad.scene:IsShowing() then
            R.gamepad:PerformUpdate()
        end
    end
end

function R.ShowGamepad()
    if R.gamepad then SCENE_MANAGER:Push(SCENE_NAME) end
end
