-- =========================================================
-- KwibusRandomThings Module: Kwibus Spaulder (KWS)
-- =========================================================
-- Thin ESO GroupRuntime adapter + 12-row group UI panel
-- powered by KRT:DefineModule, KRT.CreateMovableFrame,
-- KRT.InstanceMonitor, KRT.KWS_RosterStore, and
-- KRT.KWS_Automation.
-- =========================================================

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings
local ADDON_NAME = KRT.name or "KwibusRandomThings"

local PANEL_WIDTH = 320
local PANEL_HEIGHT_FULL = 650
local PANEL_HEIGHT_COMPACT = 540
local POPULATE_DEBOUNCE_KEY = ADDON_NAME .. "_PopulateDropdowns"

local DEFAULTS = {
    enabled = true,
    enableAutoLead = true,
    enableChat = true,
    useCCAGroupAutoInvite = true, -- Auto-accept group invites received after a kick or disband (CCA style)
    debug = false,
    kickingPerson = "",
    actualLead = "",
    kickDelay = 2,
    reinviteDelay = 1, -- Seconds to wait after kicked players leave before sending re-invites
    returnDelay = 2,
    kalPhase = 0, -- 0 idle, 1 waiting for drop, 2 waiting for rebuild/return
    knownAccounts = {},
    profiles = {},
    lastProfile = "",
    offsetX = 150,
    offsetY = 150,
}

-- Shared LAM dropdown choice tables (mutated in place to preserve LAM references)
local KWSChoices = { "Select" }
local KWSValues = { "" }

-- =========================================================
-- Local ESO Helpers (Lazy Global Access for Lua 5.1 Safety)
-- =========================================================

local function IsLocalGrouped()
    return (IsUnitGrouped and IsUnitGrouped("player")) and true or false
end

local function IsLocalGroupLeader()
    return IsLocalGrouped() and ((IsUnitGroupLeader and IsUnitGroupLeader("player")) and true or false)
end

local function GetCurrentGroupMembers()
    local members = {}
    local gs = (GetGroupSize and GetGroupSize()) or 0
    for i = 1, gs do
        local unitTag = GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i)
        if unitTag then
            local displayName = (GetUnitDisplayName and GetUnitDisplayName(unitTag)) or ""
            local rawCharName = (GetUnitName and GetUnitName(unitTag)) or ""
            local charName = (zo_strformat and zo_strformat("<<1>>", rawCharName)) or rawCharName
            local isPlayer = (AreUnitsEqual and AreUnitsEqual(unitTag, "player")) and true or false
            members[#members + 1] = {
                unitTag = unitTag,
                displayName = displayName,
                charName = charName,
                isPlayer = isPlayer,
            }
        end
    end
    return members
end

local function RefreshLAMDropdown(control)
    if not control then return end
    if control.UpdateChoices then
        control:UpdateChoices(KWSChoices, KWSValues)
    end
    if control.UpdateValue then
        control:UpdateValue(false)
    end
end

local function RestoreRoleColor(row)
    if not row or not row.role then return end
    local c = row.roleOriginalColor
    if c then
        row.role:SetColor(c[1], c[2], c[3], c[4])
    else
        row.role:SetColor(1, 1, 1, 1)
    end
end

local function SortGroupMembers(a, b)
    if not a or not b then return false end
    if a.roleWeight ~= b.roleWeight then
        return a.roleWeight < b.roleWeight
    end
    return (a.displayName or "") < (b.displayName or "")
end

-- =========================================================
-- Module Definition
-- =========================================================

local KWS = KRT:DefineModule({
    id = "kws",
    defaults = DEFAULTS,
    store = nil,
    automation = nil,
    frame = nil,
    ui = nil,
    rows = {},
    selectedPlayers = {},
    leadHeader = nil,
    kickerLabel = nil,
    kickerControl = nil,
    kickerComboBox = nil,
    leadLabel = nil,
    leadControl = nil,
    leadComboBox = nil,
    profilesHeader = nil,
    comboBox = nil,
    editBox = nil,
    kickBtn = nil,
    isPopulating = false,
    myDisplayNameLower = "",
    _dialogRegistered = false,
})

KRT.KWS = KWS

-- =========================================================
-- Store & GroupRuntime Adapter
-- =========================================================

function KWS:EnsureStore()
    if not self.store then
        self.store = KRT.KWS_RosterStore.New(function()
            return self:SV()
        end)
    end
    return self.store
end

function KWS:CreateGroupRuntime()
    return {
        nowMs = function()
            return KRT.GetRuntime().nowMs()
        end,
        getMyDisplayName = function()
            return (GetDisplayName and GetDisplayName()) or ""
        end,
        isGrouped = function()
            return IsLocalGrouped()
        end,
        isGroupLeader = function()
            return (IsUnitGroupLeader and IsUnitGroupLeader("player")) and true or false
        end,
        getGroupSize = function()
            return (GetGroupSize and GetGroupSize()) or 0
        end,
        getGroupMembers = function()
            return GetCurrentGroupMembers()
        end,
        groupPromote = function(unitTag)
            if GroupPromote then
                GroupPromote(unitTag)
            end
        end,
        groupKick = function(unitTag)
            if GroupKick then
                GroupKick(unitTag)
            end
        end,
        groupInviteByName = function(name)
            if GroupInviteByName then
                GroupInviteByName(name)
            end
        end,
        acceptGroupInvite = function()
            if AcceptGroupInvite then
                AcceptGroupInvite()
            end
        end,
        notice = function(msg)
            if d then
                d("[Kwibus Spaulder] " .. tostring(msg))
            end
        end,
        warn = function(msg)
            if d then
                d("[Kwibus Spaulder] " .. tostring(msg))
            end
        end,
        setTimer = function(key, delayMs, fn)
            self:SetTimer(key, delayMs, fn)
        end,
        cancelTimer = function(key)
            self:CancelTimer(key)
        end,
        hasTimer = function(key)
            return self:HasTimer(key)
        end,
        startPoll = function(intervalMs, fn)
            self:RegisterUpdate("kalPoll", intervalMs, fn)
        end,
        stopPoll = function()
            self:UnregisterUpdate("kalPoll")
        end,
        hasPoll = function()
            return self:HasUpdate("kalPoll")
        end,
    }
end

function KWS:IsProcessing()
    if not self.automation then return false end
    local st = self.automation:GetState()
    return st and st.isProcessing == true
end

-- =========================================================
-- Shared LAM Dropdown Choices & Profiles
-- =========================================================

function KWS:RebuildGroupRosterChoices()
    local store = self:EnsureStore()
    local choices, values = store:BuildChoices(GetCurrentGroupMembers(), { emptyLabel = "Select" })

    KRT.ClearTable(KWSChoices)
    KRT.ClearTable(KWSValues)

    for i = 1, #choices do
        KWSChoices[i] = choices[i]
        KWSValues[i] = values[i]
    end

    RefreshLAMDropdown(_G["KRT_KWS_Kicker_Dropdown"])
    RefreshLAMDropdown(_G["KRT_KWS_Lead_Dropdown"])
end

function KWS:SaveProfile(profileName)
    local store = self:EnsureStore()
    local savedName = store:SaveProfile(profileName, self.selectedPlayers)
    if not savedName then return nil end

    self:PopulateProfilesDropdown(savedName)
    if self.editBox then
        self.editBox:SetText(savedName)
    end
    return savedName
end

function KWS:RegisterOverwriteDialog()
    if self._dialogRegistered or not ZO_Dialogs_RegisterCustomDialog then return end
    self._dialogRegistered = true

    ZO_Dialogs_RegisterCustomDialog("KWS_CONFIRM_OVERWRITE", {
        title = { text = "Overwrite Profile?" },
        mainText = { text = "A profile named '<<1>>' already exists. Do you want to overwrite it?" },
        buttons = {
            [1] = {
                text = SI_DIALOG_YES,
                callback = function(dialog)
                    if dialog and dialog.data and dialog.data.profileName then
                        self:SaveProfile(dialog.data.profileName)
                    end
                end,
            },
            [2] = {
                text = SI_DIALOG_NO,
            },
        },
    })
end

-- =========================================================
-- In-Game Panel Dropdowns
-- =========================================================

function KWS:PopulateLeadKickerDropdowns(members)
    if not self.kickerComboBox or not self.leadComboBox or not members then return end

    local memberSnapshot = {}
    for i = 1, #members do
        memberSnapshot[i] = {
            displayName = members[i].displayName,
            charName = members[i].charName,
        }
    end

    KRT.DebounceNextFrame(POPULATE_DEBOUNCE_KEY, function()
        if not self.kickerComboBox or not self.leadComboBox then return end
        local store = self:EnsureStore()

        self.isPopulating = true

        self.kickerComboBox:ClearItems()
        self.leadComboBox:ClearItems()

        local choices, values = store:BuildChoices(memberSnapshot, { emptyLabel = "None" })
        local currentKickerLower = string.lower(store:GetKicker())
        local currentLeadLower = string.lower(store:GetActualLead())
        local kickerIndex = 1
        local leadIndex = 1

        for i = 1, #choices do
            local label = choices[i]
            local value = values[i] or ""
            local valueLower = string.lower(value)

            local kickerEntry = self.kickerComboBox:CreateItemEntry(label, function()
                if self.isPopulating then return end
                store:SetKicker(value)
                self:RebuildGroupRosterChoices()
                if value ~= "" and self.automation then
                    self.automation:EnsureLocalKickerWorkflow()
                end
                if self.kickerComboBox and self.kickerComboBox.HideDropdown then
                    self.kickerComboBox:HideDropdown()
                end
            end)
            self.kickerComboBox:AddItem(kickerEntry, ZO_COMBOBOX_SUPPRESS_UPDATE)

            if valueLower ~= "" and valueLower == currentKickerLower then
                kickerIndex = i
            end

            local leadEntry = self.leadComboBox:CreateItemEntry(label, function()
                if self.isPopulating then return end
                store:SetActualLead(value)
                self:RebuildGroupRosterChoices()
                if value ~= "" and self.automation then
                    self.automation:EnsureLocalKickerWorkflow()
                end
                if self.leadComboBox and self.leadComboBox.HideDropdown then
                    self.leadComboBox:HideDropdown()
                end
            end)
            self.leadComboBox:AddItem(leadEntry, ZO_COMBOBOX_SUPPRESS_UPDATE)

            if valueLower ~= "" and valueLower == currentLeadLower then
                leadIndex = i
            end
        end

        self.kickerComboBox:UpdateItems()
        self.leadComboBox:UpdateItems()

        self.kickerComboBox:SelectItemByIndex(kickerIndex, true)
        self.leadComboBox:SelectItemByIndex(leadIndex, true)

        self.isPopulating = false
    end)
end

function KWS:PopulateProfilesDropdown(preferredProfileName)
    if not self.comboBox then return end
    local store = self:EnsureStore()

    self.comboBox:ClearItems()

    local profileNames = store:ListProfileNames()
    if #profileNames == 0 then
        store:SetLastProfile("")
        if self.editBox then
            self.editBox:SetText("")
        end
        return
    end

    local matchedName = store:ResolveSelectedProfile(preferredProfileName)
    local targetEntry = nil

    for i = 1, #profileNames do
        local name = profileNames[i]
        local entry = self.comboBox:CreateItemEntry(name, function()
            store:SetLastProfile(name)
            if self.editBox then
                self.editBox:SetText(name)
            end
            if self.comboBox and self.comboBox.HideDropdown then
                self.comboBox:HideDropdown()
            end
        end)
        if entry then
            self.comboBox:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
            if name == matchedName then
                targetEntry = entry
            end
        end
    end

    self.comboBox:UpdateItems()

    if targetEntry then
        self.comboBox:SelectItem(targetEntry, true)
        store:SetLastProfile(matchedName)
        if self.editBox then
            self.editBox:SetText(matchedName)
        end
    end
end

KWS.UpdateProfileDropdown = KWS.PopulateProfilesDropdown

-- =========================================================
-- UI Creation & Scene Fragment Management
-- =========================================================

function KWS:ShouldShowUI()
    local sv = self:SV()
    if not (sv and sv.enabled) then
        return false
    end
    if sv.debug then
        return true
    end
    local groupSize = IsLocalGrouped() and ((GetGroupSize and GetGroupSize()) or 0) or 0
    return groupSize >= 5
end

function KWS:SyncFragmentVisibility()
    if not self.frame then return end
    self.frame:SyncSceneFragments({ show = self:ShouldShowUI() })
end

KWS.ToggleFragment = KWS.SyncFragmentVisibility

function KWS:EnsureUI()
    if self.frame and self.ui and self.ui.GetNamedChild and self.ui:GetNamedChild("Title") and #self.rows == 12 then
        return self.ui
    end

    if not self.frame or not self.frame:GetControl() then
        self.frame = KRT.CreateMovableFrame({
            name = "KwibusSpaulderUI",
            getSV = function() return self:SV() end,
            svKeys = { x = "offsetX", y = "offsetY" },
            anchorMode = "TOPLEFT",
            defaultX = DEFAULTS.offsetX,
            defaultY = DEFAULTS.offsetY,
            width = PANEL_WIDTH,
            height = PANEL_HEIGHT_FULL,
            alwaysMovable = true,
            sceneFragment = {
                type = "simple",
                scenes = { "groupMenuKeyboard" },
                onStateChange = function(oldState, newState)
                    if (SCENE_FRAGMENT_SHOWN and newState == SCENE_FRAGMENT_SHOWN)
                        or (SCENE_FRAGMENT_SHOWING and newState == SCENE_FRAGMENT_SHOWING) then
                        self:UpdateUI(true)
                    end
                end,
            },
        })
    end

    local win = self.frame and self.frame:GetControl()
    self.ui = win
    if not win then
        return nil
    end

    local WM = WINDOW_MANAGER
    if not WM then
        return win
    end

    if not win:GetNamedChild("Backdrop") then
        local bg = WM:CreateControlFromVirtual("$(parent)Backdrop", win, "ZO_DefaultBackdrop")
        if bg then bg:SetAnchorFill() end
    end

    if not win:GetNamedChild("Title") then
        local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
        if title then
            title:SetFont("ZoFontWinH2")
            title:SetText("Kwibus Spaulder")
            title:SetAnchor(TOP, win, TOP, 0, 10)
        end
    end

    for i = 1, 12 do
        local row = self.rows[i]
        if not row or not (row.cb and row.role and row.nameLabel and row.zoneIcon) then
            row = WM:CreateControl(nil, win, CT_CONTROL)
            row:SetDimensions(300, 26)
            row:SetAnchor(TOPLEFT, win, TOPLEFT, 10, 40 + ((i - 1) * 26))

            local cb = WM:CreateControl(nil, row, CT_BUTTON)
            cb:SetDimensions(20, 20)
            cb:SetAnchor(LEFT, row, LEFT, 5, 0)
            cb:SetNormalTexture("esoui/art/buttons/checkbox_unchecked.dds")
            cb:SetMouseOverTexture("esoui/art/buttons/checkbox_mouseover.dds")
            cb:SetPressedTexture("esoui/art/buttons/checkbox_checked.dds")
            cb:SetDisabledTexture("esoui/art/buttons/checkbox_disabled.dds")
            cb.checked = false

            local role = WM:CreateControl(nil, row, CT_TEXTURE)
            role:SetDimensions(24, 24)
            role:SetAnchor(LEFT, cb, RIGHT, 5, 0)

            local rr, rg, rb, ra = role:GetColor()
            row.roleOriginalColor = { rr, rg, rb, ra }

            local nameLabel = WM:CreateControl(nil, row, CT_LABEL)
            nameLabel:SetFont("ZoFontGame")
            nameLabel:SetAnchor(LEFT, role, RIGHT, 5, 0)
            nameLabel:SetDimensions(190, 24)

            local zoneIcon = WM:CreateControl(nil, row, CT_TEXTURE)
            zoneIcon:SetDimensions(24, 24)
            zoneIcon:SetAnchor(LEFT, nameLabel, RIGHT, 5, 0)

            cb:SetHandler("OnClicked", function(control)
                if row.isSelf or self:IsProcessing() then return end
                control.checked = not control.checked
                if control.checked then
                    control:SetNormalTexture("esoui/art/buttons/checkbox_checked.dds")
                    control:SetMouseOverTexture("esoui/art/buttons/checkbox_checked_mouseover.dds")
                else
                    control:SetNormalTexture("esoui/art/buttons/checkbox_unchecked.dds")
                    control:SetMouseOverTexture("esoui/art/buttons/checkbox_mouseover.dds")
                end
                if row.displayName then
                    self.selectedPlayers[row.displayName] = control.checked
                end
                self:UpdateKickButtonState()
            end)

            row.cb = cb
            row.role = role
            row.nameLabel = nameLabel
            row.zoneIcon = zoneIcon
            self.rows[i] = row
        end
    end

    if not self.kickBtn then
        local kickBtn = WM:CreateControlFromVirtual(nil, win, "ZO_DefaultButton")
        if kickBtn then
            kickBtn:SetAnchor(TOP, win, TOP, 0, 360)
            kickBtn:SetWidth(230)
            kickBtn:SetText("Kick & Re-invite Selected")
            kickBtn:SetHandler("OnClicked", function() self:KickAndReinvite() end)
            self.kickBtn = kickBtn
            self:UpdateKickButtonState()
        end
    end

    if not self.kickerComboBox then
        local leadHeader = WM:CreateControl("$(parent)LeadHeader", win, CT_LABEL)
        if leadHeader then
            leadHeader:SetFont("ZoFontWinH3")
            leadHeader:SetText("Lead Passing Settings")
            leadHeader:SetAnchor(TOPLEFT, win, TOPLEFT, 15, 400)
            self.leadHeader = leadHeader
        end

        local kickerLabel = WM:CreateControl("$(parent)KickerLabel", win, CT_LABEL)
        if kickerLabel then
            kickerLabel:SetFont("ZoFontGame")
            kickerLabel:SetText("Kicker:")
            kickerLabel:SetAnchor(TOPLEFT, leadHeader, BOTTOMLEFT, 0, 8)
            self.kickerLabel = kickerLabel
        end

        local kickerCtrl = WM:CreateControlFromVirtual("KwibusKickerComboBox", win, "ZO_ComboBox")
        if kickerCtrl and kickerLabel then
            kickerCtrl:SetDimensions(210, 24)
            kickerCtrl:SetAnchor(LEFT, kickerLabel, RIGHT, 10, 0)
            self.kickerControl = kickerCtrl
            self.kickerComboBox = ZO_ComboBox_ObjectFromContainer(kickerCtrl)
            if self.kickerComboBox then
                self.kickerComboBox:SetSortsItems(false)
            end
        end

        local leadLabel = WM:CreateControl("$(parent)LeadLabel", win, CT_LABEL)
        if leadLabel and kickerLabel then
            leadLabel:SetFont("ZoFontGame")
            leadLabel:SetText("Lead:")
            leadLabel:SetAnchor(TOPLEFT, kickerLabel, BOTTOMLEFT, 0, 12)
            self.leadLabel = leadLabel
        end

        local leadCtrl = WM:CreateControlFromVirtual("KwibusLeadComboBox", win, "ZO_ComboBox")
        if leadCtrl and leadLabel then
            leadCtrl:SetDimensions(210, 24)
            leadCtrl:SetAnchor(LEFT, leadLabel, RIGHT, 22, 0)
            self.leadControl = leadCtrl
            self.leadComboBox = ZO_ComboBox_ObjectFromContainer(leadCtrl)
            if self.leadComboBox then
                self.leadComboBox:SetSortsItems(false)
            end
        end
    end

    if not self.comboBox then
        local pTitle = WM:CreateControl(nil, win, CT_LABEL)
        if pTitle then
            pTitle:SetFont("ZoFontWinH3")
            pTitle:SetText("Profiles")
            pTitle:SetAnchor(TOPLEFT, win, TOPLEFT, 15, 510)
            self.profilesHeader = pTitle
        end

        local editBg = WM:CreateControlFromVirtual(nil, win, "ZO_EditBackdrop")
        if editBg then
            editBg:SetDimensions(190, 26)
            editBg:SetAnchor(TOPLEFT, pTitle, BOTTOMLEFT, 0, 8)
            self.editBox = WM:CreateControlFromVirtual(nil, editBg, "ZO_DefaultEditForBackdrop")
        end

        local saveBtn = WM:CreateControlFromVirtual(nil, win, "ZO_DefaultButton")
        if saveBtn and editBg then
            saveBtn:SetDimensions(80, 28)
            saveBtn:SetAnchor(LEFT, editBg, RIGHT, 10, 0)
            saveBtn:SetText("Save")
            saveBtn:SetHandler("OnClicked", function()
                if not self.editBox then return end
                local rawName = self.editBox:GetText()
                local pName = type(rawName) == "string" and (rawName:match("^%s*(.-)%s*$") or "") or ""
                if pName == "" then return end

                local store = self:EnsureStore()
                if store:HasProfile(pName) then
                    local canonical = store:FindProfile(pName) or pName
                    if ZO_Dialogs_ShowDialog then
                        ZO_Dialogs_ShowDialog("KWS_CONFIRM_OVERWRITE", { profileName = canonical }, { mainTextParams = { canonical } })
                    else
                        self:SaveProfile(canonical)
                    end
                else
                    self:SaveProfile(pName)
                end
            end)
        end

        local comboCtrl = WM:CreateControlFromVirtual("KwibusProfileComboBox", win, "ZO_ComboBox")
        if comboCtrl and editBg then
            comboCtrl:SetDimensions(130, 26)
            comboCtrl:SetAnchor(TOPLEFT, editBg, BOTTOMLEFT, 0, 15)
            self.comboBox = ZO_ComboBox_ObjectFromContainer(comboCtrl)
            if self.comboBox then
                self.comboBox:SetSortsItems(false)
            end
        end

        local loadBtn = WM:CreateControlFromVirtual(nil, win, "ZO_DefaultButton")
        if loadBtn and comboCtrl then
            loadBtn:SetDimensions(70, 28)
            loadBtn:SetAnchor(LEFT, comboCtrl, RIGHT, 10, 0)
            loadBtn:SetText("Load")
            loadBtn:SetHandler("OnClicked", function()
                local store = self:EnsureStore()
                local selected = self.comboBox and self.comboBox:GetSelectedItemData()
                local pName = (selected and selected.name)
                    or (self.editBox and self.editBox:GetText())
                    or store:GetLastProfile()
                if not pName or pName == "" then return end

                local canonical, loadedSelected = store:LoadProfile(pName)
                if not canonical then return end

                self.selectedPlayers = loadedSelected or {}
                if self.editBox then
                    self.editBox:SetText(canonical)
                end
                if self.comboBox and (not selected or selected.name ~= canonical) then
                    self:PopulateProfilesDropdown(canonical)
                end

                self:RebuildGroupRosterChoices()
                if self.automation then
                    self.automation:EnsureLocalKickerWorkflow()
                end
                self:RefreshRows()
            end)
        end

        local deleteBtn = WM:CreateControlFromVirtual(nil, win, "ZO_DefaultButton")
        if deleteBtn and loadBtn then
            deleteBtn:SetDimensions(70, 28)
            deleteBtn:SetAnchor(LEFT, loadBtn, RIGHT, 10, 0)
            deleteBtn:SetText("Delete")
            deleteBtn:SetHandler("OnClicked", function()
                local store = self:EnsureStore()
                local selected = self.comboBox and self.comboBox:GetSelectedItemData()
                local pName = (selected and selected.name)
                    or (self.editBox and self.editBox:GetText())
                    or store:GetLastProfile()
                if not pName or pName == "" then return end

                local deleted = store:DeleteProfile(pName)
                if deleted then
                    if self.editBox and string.lower(self.editBox:GetText() or "") == string.lower(deleted) then
                        self.editBox:SetText("")
                    end
                    self:PopulateProfilesDropdown()
                end
            end)
        end
    end

    self:PopulateProfilesDropdown()
    return win
end

KWS.CreateUI = KWS.EnsureUI

-- =========================================================
-- Group List & UI Refresh
-- =========================================================

local _refreshMembers = {}

function KWS:PopulateGroupList()
    if not self.ui then
        self:EnsureUI()
    end

    if not self.ui or (self.ui.IsHidden and self.ui:IsHidden()) then return end

    if self.comboBox and (not self.comboBox:GetSelectedItemData() or self.comboBox:GetNumItems() == 0) then
        self:PopulateProfilesDropdown()
    end

    local sv = self:SV()
    local isAutoLeadEnabled = sv.enabled and (sv.enableAutoLead ~= false)

    if self.leadHeader then self.leadHeader:SetHidden(not isAutoLeadEnabled) end
    if self.kickerLabel then self.kickerLabel:SetHidden(not isAutoLeadEnabled) end
    if self.kickerControl then self.kickerControl:SetHidden(not isAutoLeadEnabled) end
    if self.leadLabel then self.leadLabel:SetHidden(not isAutoLeadEnabled) end
    if self.leadControl then self.leadControl:SetHidden(not isAutoLeadEnabled) end

    if self.profilesHeader then
        self.profilesHeader:ClearAnchors()
        if isAutoLeadEnabled then
            self.profilesHeader:SetAnchor(TOPLEFT, self.ui, TOPLEFT, 15, 510)
            if self.frame then
                self.frame:SetDimensions(PANEL_WIDTH, PANEL_HEIGHT_FULL)
            else
                self.ui:SetHeight(PANEL_HEIGHT_FULL)
            end
        else
            self.profilesHeader:SetAnchor(TOPLEFT, self.ui, TOPLEFT, 15, 400)
            if self.frame then
                self.frame:SetDimensions(PANEL_WIDTH, PANEL_HEIGHT_COMPACT)
            else
                self.ui:SetHeight(PANEL_HEIGHT_COMPACT)
            end
        end
    end

    local isProcessing = self:IsProcessing()

    local isGrouped = IsLocalGrouped()
    local groupSize = isGrouped and ((GetGroupSize and GetGroupSize()) or 0) or 1
    local myZoneId = GetUnitZoneIndex and GetUnitZoneIndex("player") or nil
    local members = _refreshMembers

    for i = 1, groupSize do
        local tag = isGrouped and (GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i)) or "player"
        local displayName = (tag and GetUnitDisplayName and GetUnitDisplayName(tag)) or ""
        local rawCharName = (tag and GetUnitName and GetUnitName(tag)) or ""
        local charName = (zo_strformat and zo_strformat("<<1>>", rawCharName)) or rawCharName
        local role = (tag and GetGroupMemberSelectedRole and GetGroupMemberSelectedRole(tag)) or nil
        local unitZoneId = (tag and GetUnitZoneIndex and GetUnitZoneIndex(tag)) or nil
        local roleWeight = 3

        if role == LFG_ROLE_TANK then
            roleWeight = 1
        elseif role == LFG_ROLE_HEAL then
            roleWeight = 2
        elseif role == LFG_ROLE_DPS then
            roleWeight = 3
        end

        local isSelf = (tag and AreUnitsEqual and AreUnitsEqual(tag, "player"))
            or (displayName ~= "" and string.lower(displayName) == self.myDisplayNameLower)

        local member = members[i]
        if not member then
            member = {}
            members[i] = member
        end
        member.tag = tag
        member.displayName = displayName
        member.charName = charName
        member.role = role
        member.roleWeight = roleWeight
        member.inMyZone = (unitZoneId == myZoneId)
        member.isOnline = (tag and IsUnitOnline and IsUnitOnline(tag)) and true or false
        member.isSelf = isSelf
    end

    for j = groupSize + 1, #members do
        members[j] = nil
    end

    table.sort(members, SortGroupMembers)

    if isAutoLeadEnabled then
        self:PopulateLeadKickerDropdowns(members)
    end

    for i = 1, 12 do
        local row = self.rows[i]
        local member = members[i]

        if row and row.cb and row.nameLabel and row.role and row.zoneIcon then
            if member then
                row.displayName = member.displayName
                row.isSelf = member.isSelf
                row.nameLabel:SetText(member.displayName or "")

                if member.isSelf then
                    row.cb:SetEnabled(false)
                    row.cb.checked = false
                    row.cb:SetNormalTexture("esoui/art/buttons/checkbox_disabled.dds")
                    row.cb:SetMouseOverTexture("esoui/art/buttons/checkbox_disabled.dds")
                    row.nameLabel:SetColor(0.5, 0.5, 0.5, 1)
                    if member.displayName and member.displayName ~= "" then
                        self.selectedPlayers[member.displayName] = false
                    end
                else
                    row.cb:SetEnabled(not isProcessing)
                    row.nameLabel:SetColor(1, 1, 1, 1)
                    local isChecked = (member.displayName and self.selectedPlayers[member.displayName]) or false
                    row.cb.checked = isChecked
                    if isChecked then
                        row.cb:SetNormalTexture("esoui/art/buttons/checkbox_checked.dds")
                        row.cb:SetMouseOverTexture("esoui/art/buttons/checkbox_checked_mouseover.dds")
                    else
                        row.cb:SetNormalTexture("esoui/art/buttons/checkbox_unchecked.dds")
                        row.cb:SetMouseOverTexture("esoui/art/buttons/checkbox_mouseover.dds")
                    end
                end

                if member.role == LFG_ROLE_TANK then
                    row.role:SetTexture("esoui/art/lfg/lfg_tank_down.dds")
                    if member.isOnline then
                        row.role:SetColor(1, 0.2, 0.2, 1)
                    else
                        RestoreRoleColor(row)
                    end
                elseif member.role == LFG_ROLE_HEAL then
                    row.role:SetTexture("esoui/art/lfg/lfg_healer_down.dds")
                    if member.isOnline then
                        row.role:SetColor(0.2, 0.6, 1, 1)
                    else
                        RestoreRoleColor(row)
                    end
                elseif member.role == LFG_ROLE_DPS then
                    row.role:SetTexture("esoui/art/lfg/lfg_dps_down.dds")
                    if member.isOnline then
                        row.role:SetColor(0.2, 1, 0.2, 1)
                    else
                        RestoreRoleColor(row)
                    end
                else
                    row.role:SetTexture("esoui/art/lfg/lfg_dps_down.dds")
                    RestoreRoleColor(row)
                end

                if member.inMyZone then
                    row.zoneIcon:SetTexture("esoui/art/buttons/accept_up.dds")
                    row.zoneIcon:SetColor(0.2, 1, 0.2, 1)
                else
                    row.zoneIcon:SetTexture("esoui/art/buttons/decline_up.dds")
                    row.zoneIcon:SetColor(1, 0.2, 0.2, 1)
                end

                row.zoneIcon:SetHidden(false)
                row:SetHidden(false)
            else
                row:SetHidden(true)
                row.displayName = nil
                row.isSelf = false
            end
        end
    end

    self:UpdateKickButtonState()
end

function KWS:HasSelectedKickTargets()
    for i = 1, #self.rows do
        local row = self.rows[i]
        if row and (not row.IsHidden or not row:IsHidden()) and not row.isSelf and row.cb and row.cb.checked then
            return true
        end
    end
    return false
end

function KWS:UpdateKickButtonState()
    if not self.kickBtn then return end
    local enabled = IsLocalGroupLeader() and not self:IsProcessing() and self:HasSelectedKickTargets()
    self.kickBtn:SetEnabled(enabled)
end

KWS.RefreshRows = KWS.PopulateGroupList

function KWS:UpdateUI(refreshProfiles)
    if refreshProfiles then
        self:PopulateProfilesDropdown()
    end
    self:PopulateGroupList()
end

function KWS:RefreshUIState()
    if not self.ui then return end

    local isProcessing = self:IsProcessing()

    self:UpdateKickButtonState()

    for i = 1, #self.rows do
        local row = self.rows[i]
        if row and row.cb and not row.isSelf then
            row.cb:SetEnabled(not isProcessing)
        end
    end

    if self:IsActive() and self.ui.IsHidden and not self.ui:IsHidden() then
        self:PopulateGroupList()
    end
end

-- =========================================================
-- Automation Action Delegation
-- =========================================================

function KWS:KickAndReinvite()
    if not self.automation then
        return false, "not_initialized"
    end
    return self.automation:KickAndReinvite(self.selectedPlayers)
end

function KWS:ExecuteInvites()
    if not self.automation then
        return 0
    end
    return self.automation:ExecuteInvites()
end

-- =========================================================
-- Managed Module Lifecycle
-- =========================================================

function KWS:OnInitialize(sv)
    self.myDisplayNameLower = string.lower((GetDisplayName and GetDisplayName()) or "")
    self.selectedPlayers = {}

    self.store = KRT.KWS_RosterStore.New(function()
        return self:SV()
    end)
    self.store:MigrateFromLegacyKAL(KRT.sv)

    self.automation = KRT.KWS_Automation.New({
        getSV = function() return self:SV() end,
        store = self.store,
        runtime = self:CreateGroupRuntime(),
        onStateChanged = function() self:RefreshUIState() end,
    })
    self.automation:ResetWorkflow()

    self:RegisterOverwriteDialog()
    self:RebuildGroupRosterChoices()
end

function KWS:OnActivate(sv)
    if not self.store or not self.automation then
        self:OnInitialize(sv)
    end

    self.myDisplayNameLower = string.lower((GetDisplayName and GetDisplayName()) or "")

    -- Subscribe to InstanceMonitor for zoning-safe difficulty resets (covers both solo & group veteran difficulty events)
    if KRT.InstanceMonitor and KRT.InstanceMonitor.SubscribeDifficultyReset then
        self:TrackUnsubscriber("diffReset", KRT.InstanceMonitor.SubscribeDifficultyReset(
            "kws",
            function()
                if self.automation then
                    self.automation:OnDifficultyReset()
                end
            end,
            { activationGraceMs = 2500 }
        ))
    end

    local function OnGroupUpdate()
        if not self:IsEnabled() then return end
        self:SyncFragmentVisibility()
        self:UpdateUI()
        if self:SV().enableAutoLead and self.automation then
            self.automation:CheckGroupState()
        end
    end

    local function OnGroupMemberLeft(_, _, reason, isLocalPlayer, isLeader, memberDisplayName)
        if not self:IsEnabled() then return end
        if self.automation then
            self.automation:OnGroupMemberLeft(
                reason,
                isLocalPlayer,
                isLeader,
                memberDisplayName,
                {
                    KICKED = GROUP_LEAVE_REASON_KICKED,
                    DISBANDED = GROUP_LEAVE_REASON_DISBANDED,
                    DISBAND = GROUP_LEAVE_REASON_DISBAND,
                }
            )
        end
        self:SyncFragmentVisibility()
        self:UpdateUI()
    end

    local function OnGroupInviteReceived(_, inviterCharacterName, inviterDisplayName)
        if not self:IsEnabled() then return end
        if self.automation then
            self.automation:OnGroupInviteReceived(inviterCharacterName, inviterDisplayName)
        end
    end

    local function OnPlayerActivated()
        self.myDisplayNameLower = string.lower((GetDisplayName and GetDisplayName()) or "")
        if self.automation then
            self.automation:OnPlayerActivated()
            self.automation:EnsureLocalKickerWorkflow()
        end
        OnGroupUpdate()
    end

    self:RegisterEvent(EVENT_GROUP_MEMBER_JOINED, OnGroupUpdate)
    self:RegisterEvent(EVENT_GROUP_MEMBER_LEFT, OnGroupMemberLeft)
    self:RegisterEvent(EVENT_GROUP_UPDATE, OnGroupUpdate)
    self:RegisterEvent(EVENT_LEADER_UPDATE, OnGroupUpdate)
    self:RegisterEvent(EVENT_GROUP_INVITE_RECEIVED, OnGroupInviteReceived)
    self:RegisterEvent(EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    if EVENT_GROUP_MEMBER_ROLE_CHANGED ~= nil then
        self:RegisterEvent(EVENT_GROUP_MEMBER_ROLE_CHANGED, OnGroupUpdate)
    end

    if CALLBACK_MANAGER and CALLBACK_MANAGER.RegisterCallback then
        local onPanelOpened = function(panel)
            if panel and panel.GetName and panel:GetName() == ADDON_NAME .. "_Panel" then
                self:RebuildGroupRosterChoices()
            end
        end
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", onPanelOpened)
        self:TrackUnsubscriber("lamPanelOpened", function()
            if CALLBACK_MANAGER and CALLBACK_MANAGER.UnregisterCallback then
                CALLBACK_MANAGER:UnregisterCallback("LAM-PanelOpened", onPanelOpened)
            end
        end)
    end

    self:EnsureUI()
    if self.frame then
        self.frame:ApplyAnchor()
        self.frame:SetEnabled(true)
        self:SyncFragmentVisibility()
    end

    self:RebuildGroupRosterChoices()
    if self.automation then
        self.automation:EnsureLocalKickerWorkflow()
    end
    self:UpdateUI()
end

function KWS:OnDeactivate(sv)
    if KRT.CancelDebounce then
        KRT.CancelDebounce(POPULATE_DEBOUNCE_KEY)
    end
    if self.automation then
        self.automation:ResetAll()
    end
    if self.frame then
        self.frame:SetEnabled(false)
    end
end

-- =========================================================
-- Unified LAM-2.0 Settings Submenu
-- =========================================================

function KWS:GetLAMSubmenu()
    return {
        type = "submenu",
        name = "Kwibus Spaulder",
        controls = {
            {
                type = "checkbox",
                name = "Enable Module",
                tooltip = "Master switch for the Spaulder kicking UI and automated lead passing.",
                getFunc = function()
                    return self:IsEnabled()
                end,
                setFunc = function(value)
                    self:SetEnabled(value)
                end,
                default = DEFAULTS.enabled,
                width = "full",
            },
            {
                type = "checkbox",
                name = "Enable Auto Lead Passing",
                tooltip = "Automatically passes lead to the kicker upon instance reset, and returns lead to actual lead once group is rebuilt.",
                getFunc = function()
                    local sv = self:SV()
                    if sv.enableAutoLead == nil then return true else return sv.enableAutoLead end
                end,
                setFunc = function(value)
                    self:SV().enableAutoLead = value
                    if self.automation then
                        if not value then
                            self.automation:ResetWorkflow()
                        else
                            self.automation:EnsureLocalKickerWorkflow()
                        end
                    end
                    self:UpdateUI()
                end,
                default = DEFAULTS.enableAutoLead,
                width = "full",
                disabled = function() return not self:IsEnabled() end,
            },
            {
                type = "checkbox",
                name = "Enable Chat Notifications",
                tooltip = "Show lead-pass and re-invite messages in chat.",
                getFunc = function()
                    local sv = self:SV()
                    if sv.enableChat == nil then return true else return sv.enableChat end
                end,
                setFunc = function(value)
                    self:SV().enableChat = value
                end,
                default = DEFAULTS.enableChat,
                width = "full",
                disabled = function() return not self:IsEnabled() end,
            },
            {
                type = "checkbox",
                name = "Use CCA Group Auto Invite",
                tooltip = "Automatically accept group invites received shortly after being kicked or after the group is disbanded (similar to Combat Alerts).",
                getFunc = function()
                    local sv = self:SV()
                    if sv.useCCAGroupAutoInvite == nil then return true else return sv.useCCAGroupAutoInvite end
                end,
                setFunc = function(value)
                    self:SV().useCCAGroupAutoInvite = value
                end,
                default = DEFAULTS.useCCAGroupAutoInvite,
                width = "full",
                disabled = function() return not self:IsEnabled() end,
            },
            {
                type = "slider",
                name = "Delay: Re-invite Players",
                tooltip = "Seconds to wait after kicked players leave before sending the re-invites. Auto-accept dynamically scales with this setting and accepts 1 second after invites go out.",
                min = 1,
                max = 10,
                step = 1,
                getFunc = function()
                    return self:SV().reinviteDelay or 1
                end,
                setFunc = function(value)
                    self:SV().reinviteDelay = value
                end,
                default = DEFAULTS.reinviteDelay,
                width = "full",
                disabled = function() return not self:IsEnabled() end,
            },
            {
                type = "dropdown",
                name = "Kicking Person (Pick from group or saved)",
                tooltip = "Who should receive lead after difficulty changes? Saves AccountName.",
                choices = KWSChoices,
                choicesValues = KWSValues,
                getFunc = function()
                    return self:EnsureStore():GetKicker()
                end,
                setFunc = function(value)
                    if value and value ~= "" then
                        self:EnsureStore():SetKicker(value)
                        self:RebuildGroupRosterChoices()
                        if self.automation then
                            self.automation:EnsureLocalKickerWorkflow()
                        end
                        self:UpdateUI()
                    end
                end,
                reference = "KRT_KWS_Kicker_Dropdown",
                width = "full",
                disabled = function()
                    local sv = self:SV()
                    return not sv.enabled or not sv.enableAutoLead
                end,
            },
            {
                type = "slider",
                name = "Delay: Pass to Kicker",
                tooltip = "Seconds to wait after difficulty change before passing lead to the kicker.",
                min = 1,
                max = 10,
                step = 1,
                getFunc = function()
                    return self:SV().kickDelay or 2
                end,
                setFunc = function(value)
                    self:SV().kickDelay = value
                end,
                default = DEFAULTS.kickDelay,
                width = "full",
                disabled = function()
                    local sv = self:SV()
                    return not sv.enabled or not sv.enableAutoLead
                end,
            },
            {
                type = "dropdown",
                name = "Actual Lead (Pick from group or saved)",
                tooltip = "Who should receive lead back after reinvites/rebuild? Saves AccountName.",
                choices = KWSChoices,
                choicesValues = KWSValues,
                getFunc = function()
                    return self:EnsureStore():GetActualLead()
                end,
                setFunc = function(value)
                    if value and value ~= "" then
                        self:EnsureStore():SetActualLead(value)
                        self:RebuildGroupRosterChoices()
                        if self.automation then
                            self.automation:EnsureLocalKickerWorkflow()
                        end
                        self:UpdateUI()
                    end
                end,
                reference = "KRT_KWS_Lead_Dropdown",
                width = "full",
                disabled = function()
                    local sv = self:SV()
                    return not sv.enabled or not sv.enableAutoLead
                end,
            },
            {
                type = "slider",
                name = "Delay: Return to Lead",
                tooltip = "Seconds to wait after rebuild before returning lead.",
                min = 1,
                max = 10,
                step = 1,
                getFunc = function()
                    return self:SV().returnDelay or 2
                end,
                setFunc = function(value)
                    self:SV().returnDelay = value
                end,
                default = DEFAULTS.returnDelay,
                width = "full",
                disabled = function()
                    local sv = self:SV()
                    return not sv.enabled or not sv.enableAutoLead
                end,
            },
            {
                type = "button",
                name = "Reset Horizontal Position",
                func = function()
                    if self.frame then
                        self.frame:ResetHorizontal()
                    end
                end,
                width = "half",
                disabled = function()
                    return not self:IsEnabled()
                end,
            },
            {
                type = "button",
                name = "Reset Vertical Position",
                func = function()
                    if self.frame then
                        self.frame:ResetVertical()
                    end
                end,
                width = "half",
                disabled = function()
                    return not self:IsEnabled()
                end,
            },
            {
                type = "checkbox",
                name = "Enable Debug Mode (Force UI Visible)",
                tooltip = "Force UI overlay to show in group menu regardless of group status or group size.",
                getFunc = function()
                    return self:SV().debug or false
                end,
                setFunc = function(value)
                    self:SV().debug = value
                    self:SyncFragmentVisibility()
                    self:UpdateUI()
                end,
                default = DEFAULTS.debug,
                width = "full",
                disabled = function()
                    return not self:IsEnabled()
                end,
            },
            {
                type = "description",
                text = "Both kicking player and actual lead need to have addon installed. When instance difficulty is reset, lead is auto-passed to the kicking player. Once the spaulder kicks and reinvites are complete and the group is full, lead is automatically returned to the actual lead.",
                width = "full",
            },
        },
    }
end
