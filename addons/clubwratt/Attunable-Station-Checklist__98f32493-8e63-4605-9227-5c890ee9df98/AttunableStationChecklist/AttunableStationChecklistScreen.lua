-- AttunableStationChecklistScreen.lua: the one screen. The stock gamepad list screen (as Shopping List builds
-- its own), one list: the open sets under their zones, the done ones last.
local ASC = AttunableStationChecklist
local Stations, Travel, Trip = ASC.Stations, ASC.Travel, ASC.Trip
local Screen = {}

local SCENE_NAME = "attunableStationChecklistGamepad"
local CONTROL_NAME = "AttunableStationChecklist_GamepadTopLevel"
local TEMPLATE = "ZO_GamepadMenuEntryTemplate"
local TEMPLATE_WITH_HEADER = TEMPLATE .. "WithHeader"

local sitesBySet = ASC.ListUtils.SitesBySet(ASC.Data.SITES)

local tableZones = {}
for _, row in ipairs(ASC.Data.SITES) do
    tableZones[row[2]] = true
end

---The zone the player is in, or the one around it from inside a delve or a dungeon.
---@return integer
local function CurrentZoneId()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    return tableZones[zoneId] and zoneId or GetParentZoneId(zoneId)
end

local function ZoneName(zoneId)
    return zo_strformat(SI_ZONE_NAME, GetZoneNameById(zoneId))
end

---Where to go for a row, in one line.
---@param site AscSite|nil
---@return string
local function PlaceText(site)
    if not site then
        return "Location not known to this add-on"
    elseif site.nodeIndex == 0 then
        return site.name
    elseif Travel.IsKnown(site.nodeIndex) then
        return Travel.NodeName(site.nodeIndex)
    end
    return Travel.NodeName(site.nodeIndex) .. " (not discovered)"
end

local ChecklistScreen = ZO_Gamepad_ParametricList_Screen:Subclass()

function ChecklistScreen:Initialize(control, scene)
    local ACTIVATE_ON_SHOW = true
    ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, ACTIVATE_ON_SHOW, scene)
    self.headerData = { titleText = "Attunable Stations", data1HeaderText = "Left to attune" }
    self.closedHouses = {} -- houses nobody shows in Home Tours, found out since the screen opened, by id
end

---The set and the site under the cursor; nil on the hint row and on an empty list.
---@return AscSet|nil set
---@return AscSite|nil site
function ChecklistScreen:Target()
    local target = self:GetMainList():GetTargetData()
    if target then
        return target.set, target.site
    end
    return nil, nil
end

---Where Travel goes for the row under the cursor, worked out once a row.
---@return AscTrip|nil
function ChecklistScreen:Trip()
    local _, site = self:Target()
    if site ~= self.tripSite then
        self.tripSite, self.trip = site, site and Trip.For(site, self.closedHouses)
    end
    return self.trip
end

function ChecklistScreen:InitializeKeybindStripDescriptors()
    local function CanTravel()
        return self:Trip() ~= nil
    end
    local function OnNobodyHome(houseId)
        self.closedHouses[houseId] = true
        self.tripSite = nil
        self:OnTargetChanged(self:GetMainList(), self:GetMainList():GetTargetData())
        self:RefreshKeybinds()
    end
    self.keybindStripDescriptor =
    {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = function()
                local trip = self:Trip()
                if trip then
                    return Trip.ButtonText(trip)
                end
                return GetString(SI_QUEST_TRACKER_MENU_SHOW_ON_MAP)
            end,
            keybind = "UI_SHORTCUT_PRIMARY",
            visible = function() return select(2, self:Target()) ~= nil end,
            callback = ASC.Guard(function()
                local trip = self:Trip()
                if trip then
                    Travel.Mark((select(2, self:Target())))
                    Trip.Go(trip, OnNobodyHome)
                else
                    Travel.ShowOnMap((select(2, self:Target())))
                end
            end),
        },
        {
            name = GetString(SI_QUEST_TRACKER_MENU_SHOW_ON_MAP),
            keybind = "UI_SHORTCUT_SECONDARY",
            visible = CanTravel,
            callback = ASC.Guard(function() Travel.ShowOnMap((select(2, self:Target()))) end),
        },
        {
            name = function()
                local set = self:Target()
                return set and set.manual and "Mark Not Done" or "Mark Done"
            end,
            keybind = "UI_SHORTCUT_TERTIARY",
            -- What the game says is done needs no mark and takes none off.
            visible = function()
                local set = self:Target()
                return set ~= nil and (set.manual or not set.done)
            end,
            callback = ASC.Guard(function()
                local set = self:Target()
                Stations.SetManual(set.id, not set.manual)
                self:Rebuild()
                self:RefreshKeybinds()
            end),
        },
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
    }
end

---@param group AscGroup
---@return string
local function GroupTitle(group)
    if group.kind == "zone" then
        return zo_strformat("<<1>> (<<2>>)", group.name, #group.rows)
    end
    return zo_strformat(group.kind == "done" and "Done (<<1>>)" or "Unknown location (<<1>>)", #group.rows)
end

---Read the state afresh and fill the list and the header.
function ChecklistScreen:Rebuild()
    local sets, carried = Stations.Sets()
    local groups, left = ASC.ListUtils.Build(sets, sitesBySet, {
        currentZoneId = CurrentZoneId(),
        isKnown = Travel.IsKnown,
        zoneName = ZoneName,
        ways = ASC.Data.WAYS,
    })

    local list = self:GetMainList()
    list:Clear()
    local unread = Stations.Unread()
    if unread ~= "" then
        local entry = ZO_GamepadEntryData:New("Open your Grand Master stations")
        entry:AddSubLabel("Not read yet: " .. unread)
        entry:SetShowUnselectedSublabels(true)
        list:AddEntry(TEMPLATE, entry)
    end
    for _, group in ipairs(groups) do
        for index, row in ipairs(group.rows) do
            local entry = ZO_GamepadEntryData:New(row.set.name)
            entry.set, entry.site = row.set, row.site
            entry:SetShowUnselectedSublabels(true)
            if group.kind == "done" then
                entry:SetNameColors(ZO_DISABLED_TEXT, ZO_DISABLED_TEXT)
            else
                entry:AddSubLabel(PlaceText(row.site))
                if row.set.mask ~= 0 then
                    entry:AddSubLabel("Still open: " .. Stations.Missing(row.set.mask))
                end
            end
            if index == 1 then
                entry:SetHeader(GroupTitle(group))
            end
            list:AddEntry(index == 1 and TEMPLATE_WITH_HEADER or TEMPLATE, entry)
        end
    end
    list:Commit()

    self.headerData.data1Text = zo_strformat("<<1>> of <<2>>", left, #sets)
    self.headerData.data2HeaderText = carried > 0 and "Attuned stations carried" or nil
    self.headerData.data2Text = carried > 0 and tostring(carried) or nil
    ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
end

function ChecklistScreen:PerformUpdate()
    self.dirty = false
end

function ChecklistScreen:OnShowing()
    ZO_Gamepad_ParametricList_Screen.OnShowing(self)
    self.tripSite, self.closedHouses = nil, {}
    self:Rebuild()
    -- The zone the player is in now is at the top.
    self:GetMainList():SetFirstIndexSelected()
end

function ChecklistScreen:OnHide()
    ZO_Gamepad_ParametricList_Screen.OnHide(self)
    Trip.Cancel()
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
end

---What the tooltip beside the list says about a set, a paragraph each: its sites, the way there, what is open.
---@param set AscSet
---@param site AscSite|nil
---@param trip AscTrip|nil
---@return string[]
local function Details(set, site, trip)
    local lines = {}
    for _, other in ipairs(sitesBySet[set.id] or {}) do
        lines[#lines + 1] = zo_strformat("<<1>>, <<2>>", other.name, ZoneName(other.zoneId))
    end
    local paragraphs = { #lines > 0 and table.concat(lines, "\n") or PlaceText(nil) }
    if site then
        paragraphs[#paragraphs + 1] = ASC.Data.WAYS[site.zoneId]
    end
    if trip then
        paragraphs[#paragraphs + 1] = Trip.Reason(trip, ZoneName(site.zoneId))
    end
    if set.manual then
        paragraphs[#paragraphs + 1] = "Marked done by hand."
    elseif not set.done then
        paragraphs[#paragraphs + 1] = "Still open: " .. Stations.Missing(set.mask)
    end
    return paragraphs
end

local HINT = {
    "The game shows what a Grand Master station holds only while that station is open. Open each of your four once, in your own home, and this list remembers it.",
    "Until then every set counts as open for the crafts not read yet.",
}

function ChecklistScreen:OnTargetChanged(_, targetData)
    GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
    if targetData then
        local title = targetData.set and targetData.set.name or targetData.text
        local paragraphs = targetData.set and Details(targetData.set, targetData.site, self:Trip()) or HINT
        GAMEPAD_TOOLTIPS:LayoutTitleAndMultiSectionDescriptionTooltip(GAMEPAD_LEFT_TOOLTIP, title, unpack(paragraphs))
    end
end

local function CreateScreen()
    local control = _G[CONTROL_NAME]
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    Screen.object = ChecklistScreen:New(control, scene)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(control))
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
end

---Open the checklist.
function Screen.Open()
    if not IsInGamepadPreferredMode() then
        ASC.Alert("The checklist needs gamepad mode.")
        return
    end
    if not Screen.object then
        CreateScreen()
    end
    SCENE_MANAGER:Push(SCENE_NAME)
end

ASC.Screen = Screen
