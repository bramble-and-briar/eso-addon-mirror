local ADDON_NAME = "TAT"
local ADDON_VERSION = "0.1.15"
local MAX_TRACKED = 10
local ROW_HEIGHT = 44
local FRAME_WIDTH = 286

local NAMESPACE = "AlinayanTinyAchievementTracker"
local TAT = { rows = {} }
local AlinayanTinyAchievementTracker = AlinayanTinyAchievementTracker
local STRINGS = AlinayanTinyAchievementTracker.L
AlinayanTinyAchievementTracker.L = nil

ZO_CreateStringId("SI_BINDING_NAME_ALINAYAN_TINY_ACHIEVEMENT_TRACKER_CATEGORY", "TAT - Tiny Achievement Tracker")
ZO_CreateStringId("SI_BINDING_NAME_TAT_TOGGLE_TRACKER", STRINGS.toggleTracker)

local function Say(message)
    d("|cC8A86ATAT|r " .. message)
end

local function GetAchievementLineRoot(achievementId)
    if type(achievementId) ~= "number" then
        return nil
    end
    local firstAchievementId = GetFirstAchievementInLine(achievementId)
    if type(firstAchievementId) == "number" and firstAchievementId > 0 then
        return firstAchievementId
    end
    return achievementId
end

local function SameAchievementLine(firstId, secondId)
    local firstRoot = GetAchievementLineRoot(firstId)
    local secondRoot = GetAchievementLineRoot(secondId)
    return firstRoot ~= nil and secondRoot ~= nil and firstRoot == secondRoot
end

local function IsTracked(achievementId)
    for _, list in ipairs(TAT:GetTrackedStores()) do
        for index, id in ipairs(list or {}) do
            if SameAchievementLine(id, achievementId) then
                return true, index, list
            end
        end
    end
    return false, nil, nil
end

local function NormalizeProfile(profile)
    profile.achievementIds = profile.achievementIds or {}
    profile.accountScopeAchievementIds = profile.accountScopeAchievementIds or {}
    if profile.x == nil then profile.x = 24 end
    if profile.y == nil then profile.y = 170 end
    if profile.enabled == nil then profile.enabled = true end
    if profile.hideWhenEmpty == nil then profile.hideWhenEmpty = false end
    if profile.showCriterion == nil then profile.showCriterion = true end
    return profile
end

local function IsCharacterAchievement(achievementId)
    -- Only explicitly account-wide achievements may enter the shared list.
    return GetAchievementPersistenceLevel(achievementId) ~= ACHIEVEMENT_PERSISTENCE_ACCOUNT
end

local function CopyProfile(source, destination)
    destination.achievementIds = {}
    for _, achievementId in ipairs(source.achievementIds or {}) do
        destination.achievementIds[#destination.achievementIds + 1] = achievementId
    end
    destination.x = source.x
    destination.y = source.y
    destination.enabled = source.enabled
    destination.hideWhenEmpty = source.hideWhenEmpty
    destination.showCriterion = source.showCriterion
end

local function MigrateCharacterPinsToAccountScope()
    local shared = TAT.accountSettings.sharedProfile
    TAT.characterSaved.accountScopeAchievementIds = TAT.characterSaved.accountScopeAchievementIds or {}
    for _, achievementId in ipairs(TAT.characterSaved.achievementIds or {}) do
        local destination = IsCharacterAchievement(achievementId)
            and TAT.characterSaved.accountScopeAchievementIds
            or shared.achievementIds
        local exists = false
        for _, storedId in ipairs(destination) do
            if storedId == achievementId then exists = true break end
        end
        if not exists then destination[#destination + 1] = achievementId end
    end
    TAT.characterSaved.achievementIds = {}
end

local function GetAchievementDisplay(achievementId)
    if type(achievementId) ~= "number" then
        return nil
    end

    local displayAchievementId = achievementId
    local stageProgress = nil
    local firstAchievementId = GetFirstAchievementInLine(achievementId)
    if type(firstAchievementId) == "number" and firstAchievementId > 0 then
        local stageIds, activeAchievementId, activeStageNumber = {}, nil, nil
        local currentAchievementId = firstAchievementId
        local visited = {}
        while type(currentAchievementId) == "number"
            and currentAchievementId > 0
            and not visited[currentAchievementId]
            and #stageIds < 100 do
            visited[currentAchievementId] = true
            local stageName, _, _, _, stageCompleted = GetAchievementInfo(currentAchievementId)
            if stageName then
                stageIds[#stageIds + 1] = currentAchievementId
                if not stageCompleted and not activeAchievementId then
                    activeAchievementId = currentAchievementId
                    activeStageNumber = #stageIds
                end
            end
            currentAchievementId = GetNextAchievementInLine(currentAchievementId)
        end

        if #stageIds > 1 then
            stageProgress = string.format("%d/%d", activeStageNumber or #stageIds, #stageIds)
            displayAchievementId = activeAchievementId or stageIds[#stageIds]
        end
    end

    local name, description, points, icon, completed = GetAchievementInfo(displayAchievementId)
    if not name or name == "" then
        return nil
    end

    name = zo_strformat(name)
    local criterionCount = GetAchievementNumCriteria(displayAchievementId)
    local completedTotal, requiredTotal, activeCriterion = 0, 0, nil

    for criterionIndex = 1, criterionCount do
        local criterion, completedCount, requiredCount = GetAchievementCriterion(displayAchievementId, criterionIndex)
        completedTotal = completedTotal + completedCount
        requiredTotal = requiredTotal + requiredCount
        if not activeCriterion and completedCount < requiredCount then
            activeCriterion = criterion
        end
    end

    return {
        id = GetAchievementLineRoot(achievementId) or achievementId,
        name = name,
        description = description,
        completed = completed,
        completedTotal = completedTotal,
        requiredTotal = requiredTotal,
        criterion = activeCriterion,
        icon = icon,
        stageProgress = stageProgress,
    }
end

local function CreateBackdrop(parent, name, inset)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    control:SetCenterColor(0.035, 0.045, 0.05, 0.50)
    control:SetEdgeColor(0.78, 0.69, 0.49, 0.46)
    control:SetEdgeTexture("EsoUI/Art/Tooltips/UI-Border.dds", 8, 8, inset or 1)
    return control
end

-- Pin scope can be shared. An explicit HUD choice belongs to the character.
function TAT:IsPanelEnabled()
    return self.characterSaved.panelVisibility == "shown"
end

function TAT:SetPanelEnabled(enabled)
    self.characterSaved.panelVisibility = enabled and "shown" or "hidden"
    self.characterSaved.enabled = enabled
    self:Refresh()
    self:UpdateSettingsUI()
end

function TAT:CreateUI()
    local wm = WINDOW_MANAGER
    self.frame = wm:CreateTopLevelWindow(NAMESPACE .. "_Frame")
    self.frame:SetHidden(true)
    self.frame:SetDimensions(FRAME_WIDTH, 32)
    self.frame:SetMovable(true)
    self.frame:SetMouseEnabled(true)
    self.frame:SetClampedToScreen(true)
    self.frame:SetDrawTier(DT_HIGH)
    self.frame:SetDrawLayer(DL_CONTROLS)

    self.backdrop = CreateBackdrop(self.frame, NAMESPACE .. "_FrameBackdrop", 1)
    self.backdrop:SetAnchorFill(self.frame)

    self.header = wm:CreateControl(NAMESPACE .. "_Header", self.frame, CT_CONTROL)
    self.header:SetDimensions(FRAME_WIDTH, 24)
    self.header:SetAnchor(TOPLEFT, self.frame, TOPLEFT, 0, 0)
    self.header:SetMouseEnabled(true)

    local headerBg = wm:CreateControl(nil, self.header, CT_BACKDROP)
    headerBg:SetAnchorFill(self.header)
    headerBg:SetCenterColor(0.07, 0.075, 0.075, 0.24)
    headerBg:SetEdgeColor(0.78, 0.69, 0.49, 0.18)
    headerBg:SetEdgeTexture("EsoUI/Art/Tooltips/UI-Border.dds", 8, 8, 1)

    self.logo = wm:CreateControl(nil, self.header, CT_LABEL)
    self.logo:SetAnchor(LEFT, self.header, LEFT, 9, 0)
    self.logo:SetFont("ZoFontGameSmall")
    self.logo:SetColor(0.78, 0.66, 0.40, 1)
    self.logo:SetText("TAT")

    self.countLabel = wm:CreateControl(nil, self.header, CT_LABEL)
    self.countLabel:SetAnchor(RIGHT, self.header, RIGHT, -9, 0)
    self.countLabel:SetFont("ZoFontGameSmall")
    self.countLabel:SetColor(0.69, 0.67, 0.62, 1)
    self.countLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    self.emptyLabel = wm:CreateControl(nil, self.frame, CT_LABEL)
    self.emptyLabel:SetAnchor(TOPLEFT, self.header, BOTTOMLEFT, 9, 6)
    self.emptyLabel:SetDimensions(FRAME_WIDTH - 18, 19)
    self.emptyLabel:SetFont("ZoFontGameSmall")
    self.emptyLabel:SetColor(0.69, 0.67, 0.62, 1)
    self.emptyLabel:SetText(STRINGS.emptyPanel)

    self.header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.frame:StartMoving()
        end
    end)
    self.header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.frame:StopMovingOrResizing()
            self.saved.x = self.frame:GetLeft() or 24
            self.saved.y = self.frame:GetTop() or 170
        end
    end)

    for index = 1, MAX_TRACKED do
        local row = wm:CreateControl(NAMESPACE .. "_Row" .. index, self.frame, CT_CONTROL)
        row:SetDimensions(FRAME_WIDTH - 2, ROW_HEIGHT)
        row:SetMouseEnabled(true)

        local rowBg = wm:CreateControl(nil, row, CT_BACKDROP)
        rowBg:SetAnchorFill(row)
        rowBg:SetCenterColor(0.045, 0.052, 0.055, 0.24)
        rowBg:SetEdgeColor(0.78, 0.69, 0.49, 0.16)
        rowBg:SetEdgeTexture("EsoUI/Art/Tooltips/UI-Border.dds", 8, 8, 1)

        local removeButton = wm:CreateControl(nil, row, CT_CONTROL)
        removeButton:SetDimensions(18, 18)
        removeButton:SetAnchor(TOPRIGHT, row, TOPRIGHT, -6, 1)
        removeButton:SetMouseEnabled(true)

        local removeLabel = wm:CreateControl(nil, removeButton, CT_LABEL)
        removeLabel:SetAnchor(CENTER, removeButton, CENTER, 0, 0)
        removeLabel:SetFont("ZoFontGameSmall")
        removeLabel:SetColor(0.86, 0.58, 0.42, 1)
        removeLabel:SetText("×")

        local title = wm:CreateControl(nil, row, CT_LABEL)
        title:SetAnchor(TOPLEFT, row, TOPLEFT, 9, 4)
        title:SetDimensions(FRAME_WIDTH - 112, 15)
        title:SetFont("ZoFontGameSmall")
        title:SetColor(0.91, 0.89, 0.83, 1)

        local stageLabel = wm:CreateControl(nil, row, CT_LABEL)
        stageLabel:SetAnchor(LEFT, title, RIGHT, 5, 0)
        stageLabel:SetDimensions(36, 15)
        stageLabel:SetFont("ZoFontGameSmall")
        stageLabel:SetColor(0.53, 0.53, 0.50, 0.78)
        stageLabel:SetHidden(true)

        local progress = wm:CreateControl(nil, row, CT_LABEL)
        progress:SetAnchor(TOPRIGHT, row, TOPRIGHT, -29, 4)
        progress:SetDimensions(44, 15)
        progress:SetFont("ZoFontGameSmall")
        progress:SetColor(0.84, 0.77, 0.60, 1)
        progress:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

        local criterion = wm:CreateControl(nil, row, CT_LABEL)
        criterion:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 0)
        criterion:SetDimensions(FRAME_WIDTH - 22, 14)
        criterion:SetFont("ZoFontGameSmall")
        criterion:SetColor(0.67, 0.66, 0.62, 1)

        local barBg = wm:CreateControl(nil, row, CT_BACKDROP)
        barBg:SetAnchor(TOPLEFT, row, TOPLEFT, 9, 34)
        barBg:SetDimensions(FRAME_WIDTH - 20, 2)
        barBg:SetCenterColor(0.23, 0.24, 0.23, 1)

        local barFill = wm:CreateControl(nil, row, CT_BACKDROP)
        barFill:SetAnchor(TOPLEFT, barBg, TOPLEFT, 0, 0)
        barFill:SetDimensions(1, 2)
        barFill:SetCenterColor(0.78, 0.66, 0.40, 1)

        row.title = title
        row.stageLabel = stageLabel
        row.progress = progress
        row.criterion = criterion
        row.barBg = barBg
        row.barFill = barFill
        row.achievementId = nil
        removeButton:SetHandler("OnMouseUp", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT and row.achievementId then
                self:Remove(row.achievementId)
            end
        end)
        row:SetHandler("OnMouseUp", function(control, button)
            if button == MOUSE_BUTTON_INDEX_RIGHT and control.achievementId then
                self:Remove(control.achievementId)
            elseif button == MOUSE_BUTTON_INDEX_LEFT and control.achievementId then
                local achievements = SYSTEMS:GetObject("achievements")
                if achievements and achievements.ShowAchievement then
                    achievements:ShowAchievement(control.achievementId)
                end
            end
        end)
        self.rows[index] = row
    end

    self.frame:ClearAnchors()
    self.frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.saved.x or 24, self.saved.y or 170)
    self:Refresh()
end

function TAT:GetTrackedIds()
    local ids, seen = {}, {}
    local function append(list)
        for _, achievementId in ipairs(list or {}) do
            local lineRoot = GetAchievementLineRoot(achievementId) or achievementId
            if not seen[lineRoot] then
                ids[#ids + 1] = lineRoot
                seen[lineRoot] = true
            end
        end
    end

    if self.accountSettings and self.accountSettings.scope == "account" then
        append(self.accountSettings.sharedProfile.achievementIds)
        append(self.characterSaved.accountScopeAchievementIds)
    elseif self.saved then
        append(self.saved.achievementIds)
        append(self.characterSaved.accountScopeAchievementIds)
    end
    return ids
end

function TAT:GetTrackedStores()
    local stores = {}
    if self.accountSettings and self.accountSettings.scope == "account" then
        stores[#stores + 1] = self.accountSettings.sharedProfile.achievementIds
        stores[#stores + 1] = self.characterSaved.accountScopeAchievementIds
    elseif self.characterSaved then
        stores[#stores + 1] = self.characterSaved.achievementIds
        stores[#stores + 1] = self.characterSaved.accountScopeAchievementIds
    end
    return stores
end

local function RemoveFromStores(achievementId, stores)
    local removed = false
    for _, list in ipairs(stores) do
        for index = #list, 1, -1 do
            if SameAchievementLine(list[index], achievementId) then
                table.remove(list, index)
                removed = true
            end
        end
    end
    return removed
end

function TAT:Refresh()
    if not self.frame or not self.saved then
        return
    end

    local visibleIds, completedIds = {}, {}
    for _, achievementId in ipairs(self:GetTrackedIds()) do
        local data = GetAchievementDisplay(achievementId)
        if data and not data.completed then
            -- Combined character and account pins can outnumber the available rows.
            if #visibleIds < MAX_TRACKED then visibleIds[#visibleIds + 1] = achievementId end
        elseif data and data.completed then
            completedIds[#completedIds + 1] = achievementId
        end
    end

    for _, achievementId in ipairs(completedIds) do
        RemoveFromStores(achievementId, self:GetTrackedStores())
    end
    self.countLabel:SetText(string.format("%d / %d", #visibleIds, MAX_TRACKED))
    self.emptyLabel:SetHidden(#visibleIds > 0)

    local frameHeight = 24 + (#visibleIds == 0 and 28 or (#visibleIds * ROW_HEIGHT + 1))
    self.frame:SetHeight(frameHeight)
    self.frame:SetHidden(not self:IsPanelEnabled() or (#visibleIds == 0 and self.saved.hideWhenEmpty))
    self.emptyLabel:SetHidden(#visibleIds > 0)

    for index, row in ipairs(self.rows) do
        local achievementId = visibleIds[index]
        if achievementId then
            local data = GetAchievementDisplay(achievementId)
            row.achievementId = achievementId
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, self.header, BOTTOMLEFT, 1, 1 + ((index - 1) * ROW_HEIGHT))
            row.title:SetText(data.name)
            if data.stageProgress then
                row.title:SetWidth(FRAME_WIDTH - 154)
                row.stageLabel:SetText(data.stageProgress)
                row.stageLabel:SetHidden(false)
            else
                row.title:SetWidth(FRAME_WIDTH - 112)
                row.stageLabel:SetText("")
                row.stageLabel:SetHidden(true)
            end
            row.progress:SetText(string.format("%d / %d", data.completedTotal, data.requiredTotal))
            row.criterion:SetText(data.criterion and zo_strformat(data.criterion) or data.description)
            row.criterion:SetHidden(not self.saved.showCriterion)
            local ratio = data.requiredTotal > 0 and zo_clamp(data.completedTotal / data.requiredTotal, 0, 1) or 0
            row.barFill:SetWidth(math.max(1, (FRAME_WIDTH - 20) * ratio))
            row:SetHidden(false)
        else
            row.achievementId = nil
            row:SetHidden(true)
        end
    end
end

function TAT:Add(achievementId)
    achievementId = tonumber(achievementId)
    local data = GetAchievementDisplay(achievementId)
    if not data then
        Say(STRINGS.notFound)
        return false
    end
    if data.completed then
        Say(STRINGS.alreadyComplete)
        return false
    end
    if IsTracked(achievementId) then
        Say(STRINGS.alreadyTracked)
        return false
    end
    if #self:GetTrackedIds() >= MAX_TRACKED then
        Say(string.format(STRINGS.maxTracked, MAX_TRACKED))
        return false
    end

    local destination
    if self.accountSettings.scope == "account" then
        if IsCharacterAchievement(data.id) then
            destination = self.characterSaved.accountScopeAchievementIds
        else
            destination = self.accountSettings.sharedProfile.achievementIds
        end
    else
        destination = self.characterSaved.achievementIds
    end
    destination[#destination + 1] = data.id
    self:Refresh()
    return true
end

function TAT:Remove(achievementId)
    if not RemoveFromStores(achievementId, self:GetTrackedStores()) then return false end
    self:Refresh()
    return true
end

function TAT:SetScope(scope)
    if scope ~= "character" and scope ~= "account" then
        return
    end
    if scope == self.accountSettings.scope then
        return
    end

    if scope == "account" then
        local shared = NormalizeProfile(self.accountSettings.sharedProfile)
        if not shared.initialized then
            CopyProfile(self.characterSaved, shared)
            shared.achievementIds = {}
            shared.initialized = true
        end
        MigrateCharacterPinsToAccountScope()
        self.accountSettings.scope = "account"
        self.saved = shared
    else
        self.accountSettings.scope = "character"
        self.saved = self.characterSaved
    end

    self:Refresh()
    self:UpdateSettingsUI()
end

function TAT:Toggle(achievementId)
    local tracked = IsTracked(achievementId)
    if tracked then
        self:Remove(achievementId)
        Say(STRINGS.untracked)
    elseif self:Add(achievementId) then
        Say(STRINGS.tracked)
    end
end

local function SetupAchievementContextMenu()
    ZO_PostHook(Achievement, "OnClicked", function(achievement, button)
        if button ~= MOUSE_BUTTON_INDEX_RIGHT then
            return
        end
        local achievementId = achievement.achievementId
        -- Some journal rows expose the ID through a getter.
        if not achievementId and achievement.GetId then
            achievementId = achievement:GetId()
        end
        if type(achievementId) ~= "number" or achievementId <= 0 then
            return
        end
        local tracked = IsTracked(achievementId)
        local text = tracked and STRINGS.menuUntrack or STRINGS.menuTrack
        AddMenuItem(text, function()
            TAT:Toggle(achievementId)
        end)
        ShowMenu()
    end)
end
function TAT:CreateSettingsUI()
    if self.settingsFrame then
        return
    end

    local wm = WINDOW_MANAGER
    local frame = wm:CreateTopLevelWindow(NAMESPACE .. "_SettingsFrame")
    frame:SetDimensions(310, 199)
    frame:SetMouseEnabled(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:SetDrawTier(DT_HIGH)
    frame:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    frame:SetHidden(true)

    local background = CreateBackdrop(frame, NAMESPACE .. "_SettingsBackdrop", 1)
    background:SetAnchorFill(frame)
    background:SetCenterColor(0.035, 0.045, 0.05, 0.98)

    local header = wm:CreateControl(nil, frame, CT_CONTROL)
    header:SetDimensions(310, 26)
    header:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    header:SetMouseEnabled(true)
    local title = wm:CreateControl(nil, header, CT_LABEL)
    title:SetAnchor(LEFT, header, LEFT, 10, 0)
    title:SetFont("ZoFontGame")
    title:SetColor(0.86, 0.75, 0.50, 1)
    title:SetText(STRINGS.settingsTitle)
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            frame:StartMoving()
        end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            frame:StopMovingOrResizing()
        end
    end)

    local rows = {}
    local rowText = {
        STRINGS.scopeLabel,
        STRINGS.showPanel,
        STRINGS.hideEmpty,
        STRINGS.showCriterion,
    }
    for index = 1, #rowText do
        local rowIndex = index
        local row = wm:CreateControl(nil, frame, CT_CONTROL)
        row:SetDimensions(290, 28)
        row:SetAnchor(TOPLEFT, frame, TOPLEFT, 10, 34 + ((index - 1) * 31))
        row:SetMouseEnabled(true)
        local label = wm:CreateControl(nil, row, CT_LABEL)
        label:SetAnchor(LEFT, row, LEFT, 5, 0)
        label:SetFont("ZoFontGameSmall")
        label:SetColor(0.90, 0.88, 0.82, 1)
        row.label = label
        row:SetHandler("OnMouseUp", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                if rowIndex == 1 then
                    local scope = self.accountSettings.scope == "account" and "character" or "account"
                    self:SetScope(scope)
                elseif rowIndex == 2 then
                    self:ToggleTracker()
                    return
                elseif rowIndex == 3 then
                    self.saved.hideWhenEmpty = not self.saved.hideWhenEmpty
                else
                    self.saved.showCriterion = not self.saved.showCriterion
                end
                self:Refresh()
                self:UpdateSettingsUI()
            end
        end)
        rows[index] = row
    end

    local close = wm:CreateControl(nil, frame, CT_CONTROL)
    close:SetDimensions(290, 25)
    close:SetAnchor(TOPLEFT, frame, TOPLEFT, 10, 161)
    close:SetMouseEnabled(true)
    local closeLabel = wm:CreateControl(nil, close, CT_LABEL)
    closeLabel:SetAnchor(LEFT, close, LEFT, 5, 0)
    closeLabel:SetFont("ZoFontGameSmall")
    closeLabel:SetColor(0.78, 0.66, 0.40, 1)
    closeLabel:SetText(STRINGS.close)
    close:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            frame:SetHidden(true)
        end
    end)

    self.settingsFrame = frame
    self.settingsRows = rows
    self.settingsRowText = rowText
    self:UpdateSettingsUI()
end

function TAT:UpdateSettingsUI()
    if not self.settingsRows or not self.saved then
        return
    end
    local values = {
        self.accountSettings.scope == "account" and STRINGS.accountWide or STRINGS.currentCharacter,
        self:IsPanelEnabled(),
        self.saved.hideWhenEmpty,
        self.saved.showCriterion,
    }
    for index, row in ipairs(self.settingsRows) do
        local value = values[index]
        if type(value) == "boolean" then
            value = value and STRINGS.on or STRINGS.off
        end
        row.label:SetText(self.settingsRowText[index] .. ": " .. value)
    end
end
function TAT:ToggleSettings()
    if not self.settingsFrame then
        self:CreateSettingsUI()
    end
    self:UpdateSettingsUI()
    self.settingsFrame:SetHidden(not self.settingsFrame:IsHidden())
end

-- OptionalDependsOn sets load order only. Check the installed revision once.
local function HasSupportedLAM()
    local manager = GetAddOnManager()
    for i = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(i) == "LibAddonMenu-2.0" then
            return manager:GetAddOnVersion(i) >= 43
        end
    end
    return false
end

local function RegisterLAMSettings()
    local lam = LibAddonMenu2
    if not lam or not lam.RegisterAddonPanel or not lam.RegisterOptionControls or not HasSupportedLAM() then
        return
    end

    local panelName = NAMESPACE .. "_SettingsPanel"
    lam:RegisterAddonPanel(panelName, {
        type = "panel",
        name = "TAT",
        displayName = STRINGS.addonDisplayName,
        author = "alinayan",
        version = ADDON_VERSION,
    })
    lam:RegisterOptionControls(panelName, {
        {
            type = "dropdown",
            name = STRINGS.scopeLabel,
            tooltip = STRINGS.scopeTooltip,
            choices = { STRINGS.currentCharacter, STRINGS.accountWide },
            choicesValues = { "character", "account" },
            getFunc = function() return TAT.accountSettings.scope end,
            setFunc = function(value) TAT:SetScope(value) end,
        },
        {
            type = "checkbox",
            name = STRINGS.showPanel,
            getFunc = function() return TAT:IsPanelEnabled() end,
            setFunc = function(value)
                TAT:SetPanelEnabled(value)
            end,
        },
        {
            type = "checkbox",
            name = STRINGS.hideEmpty,
            getFunc = function() return TAT.saved.hideWhenEmpty end,
            setFunc = function(value)
                TAT.saved.hideWhenEmpty = value
                TAT:Refresh()
                TAT:UpdateSettingsUI()
            end,
        },
        {
            type = "checkbox",
            name = STRINGS.showCriterion,
            getFunc = function() return TAT.saved.showCriterion end,
            setFunc = function(value)
                TAT.saved.showCriterion = value
                TAT:Refresh()
                TAT:UpdateSettingsUI()
            end,
        },
    })
end

function TAT:ToggleTracker()
    if not self.saved then return end
    self:SetPanelEnabled(not self:IsPanelEnabled())
end

-- Keep the original action ID so existing key assignments survive updates.
function AlinayanTinyAchievementTracker.ToggleTracker()
    TAT:ToggleTracker()
end

local function RegisterCommands()
    if SLASH_COMMANDS["/tat"] then return end
    SLASH_COMMANDS["/tat"] = function(argument)
        argument = zo_strtrim(argument or ""):lower()
        if argument == "show" then
            TAT:SetPanelEnabled(true)
        elseif argument == "hide" then
            TAT:SetPanelEnabled(false)
        elseif argument == "settings" or argument == "config" then
            TAT:ToggleSettings()
        elseif argument == "help" then
            Say(STRINGS.commandHelp)
        else
            TAT:ToggleTracker()
        end
    end
end

local function RefreshAfterAchievementEvent(achievementId)
    if type(achievementId) ~= "number" then
        TAT:Refresh()
        return
    end

    local data = GetAchievementDisplay(achievementId)
    if data and data.completed then
        TAT:Remove(data.id)
    else
        TAT:Refresh()
    end
end

local function OnAchievementUpdated(_, achievementId)
    RefreshAfterAchievementEvent(achievementId)
end

local function OnAchievementAwarded(_, _, _, achievementId)
    RefreshAfterAchievementEvent(achievementId)
end

-- Default is the pre-0.1.15 profile. Leave it intact for worlds not visited yet.
local function LoadWorldSettings()
    local settings = ZO_SavedVars:NewAccountWide("TAT_AccountSavedVariables", 1, nil, {}, GetWorldName())
    if not settings.worldInitialized then
        local defaults = TAT_AccountSavedVariables.Default
        local account = defaults and defaults[GetDisplayName()]
        local legacy = account and account["$AccountWide"]
        local source = legacy and legacy.sharedProfile
        if settings.scope == nil then
            settings.scope = legacy and legacy.scope == "account" and "account" or "character"
        end
        if settings.sharedProfile == nil then
            local profile = {}
            if source then
                CopyProfile(source, profile)
                profile.initialized = source.initialized == true or #profile.achievementIds > 0
            end
            settings.sharedProfile = profile
        end
        settings.worldInitialized = true
    end
    settings.sharedProfile = NormalizeProfile(settings.sharedProfile or {})
    return settings
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(NAMESPACE, EVENT_ADD_ON_LOADED)

    -- Preserve both original saved-variable keys and schema version.
    TAT.characterSaved = NormalizeProfile(ZO_SavedVars:NewCharacterIdSettings("TAT_SavedVariables", 1, nil, {
        achievementIds = {},
        accountScopeAchievementIds = {},
        x = 24,
        y = 170,
        hideWhenEmpty = false,
        showCriterion = true,
    }))
    TAT.accountSettings = LoadWorldSettings()
    if TAT.accountSettings.scope == "account" then
        TAT.saved = TAT.accountSettings.sharedProfile
        if not TAT.saved.initialized then
            CopyProfile(TAT.characterSaved, TAT.saved)
            TAT.saved.achievementIds = {}
            TAT.saved.initialized = true
        end
        MigrateCharacterPinsToAccountScope()
    else
        TAT.accountSettings.scope = "character"
        TAT.saved = TAT.characterSaved
    end
    local character = TAT.characterSaved
    if character.panelVisibility ~= "shown" and character.panelVisibility ~= "hidden" then
        character.panelVisibility = TAT.saved.enabled and "shown" or "hidden"
    end
    TAT:CreateUI()
    TAT:CreateSettingsUI()
    TAT.settingsFrame:SetHidden(true)
    RegisterCommands()
    RegisterLAMSettings()
    SetupAchievementContextMenu()

    EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ACHIEVEMENT_UPDATED, OnAchievementUpdated)
    EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ACHIEVEMENT_AWARDED, OnAchievementAwarded)
    EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ACHIEVEMENTS_UPDATED, function()
        TAT:Refresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
        TAT:Refresh()
    end)

end

EVENT_MANAGER:RegisterForEvent(NAMESPACE, EVENT_ADD_ON_LOADED, OnAddonLoaded)
