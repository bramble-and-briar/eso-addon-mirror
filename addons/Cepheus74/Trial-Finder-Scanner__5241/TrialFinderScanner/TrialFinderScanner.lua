local ADDON_NAME = "TrialFinderScanner"
local ADDON_DISPLAY_NAME = "Trial Finder Scanner"
local ADDON_VERSION = "0.51.49"

local TFS = {}

local UPDATE_POLL_NAME = ADDON_NAME .. "_AutoScanPoll"
local SEARCH_TIMEOUT_NAME = ADDON_NAME .. "_SearchTimeout"
local ALERT_HIDE_NAME = ADDON_NAME .. "_HideAlert"
local UNLOCK_CHECKBOX_REF = ADDON_NAME .. "_UnlockAlertCheckbox"

local ARENA_ZONE_IDS = {
    [677] = true,  -- Maelstrom Arena
    [635] = true,  -- Dragonstar Arena
    [1082] = true, -- Blackrose Prison
    [1227] = true, -- Vateshran Hollows
    [1436] = true, -- Endless Archive
}

local DEFAULTS = {
    enabled = true,

    -- Scan scope
    scanNormal = true,
    scanVeteran = true,
    clearSecondaryFilters = true,
    resetAdditionalFilters = true,

    -- Role & listing matching filters
    watchTank = true,
    watchHealer = true,
    watchDPS = true,
    watchAnyRole = true,
    includeUnenforcedRoles = true,
    includeInviteCodeGroups = false,
    includeVOIPGroups = true,
    includeLockedEntitlements = false,
    includeAlreadyApplied = false,
    autoAcceptOnly = false,
    maxChampionPoints = 0,
    playstyleFilter = 0,
    titleKeyword = "",

    -- Auto-Scan settings
    autoScanEnabled = false,
    autoScanMessages = true,
    scanIntervalSeconds = 30,
    pauseWhileInCombat = true,
    pauseWhileInGroupFinderUI = true,
    scanOnLogin = false,

    -- Auto-Disable conditions
    autoDisableWhenGrouped = true,
    autoDisableOnGroupSize = 12,
    autoDisableInTrialZone = true,
    autoDisableInDungeonZone = false,
    autoDisableInArenaZone = false,
    autoDisableInBattlegroundZone = false,
    autoDisableOnMatchFound = false,
    autoDisableAfterScans = 0,

    -- Alerts & Output
    chatAlert = true,
    screenAlert = true,
    maxScreenAlertLines = 0,
    playSound = true,
    alertCooldownSeconds = 180,
    alertDurationSeconds = 6,
    alertOffsetX = 0,
    alertOffsetY = -180,
    alertUnlocked = false,

    -- Debug
    debug = false,
}

TFS.state = {
    isScanning = false,
    isManualScan = false,
    alertActive = false,
    pendingDifficulties = {},
    currentDifficulty = nil,
    collectedListings = {},
    unmatchedByDifficulty = {},
    seenAlertTimestamps = {},
    scansCompletedThisSession = 0,
    lastScanTime = 0,
    savedFilterSnapshot = nil,
}

--------------------------------------------------------------------------------
-- Logging & Debug Utilities
--------------------------------------------------------------------------------

local function ChatPrint(msg)
    CHAT_ROUTER:AddSystemMessage(string.format("|c4FC3F7[TFS]|r %s", tostring(msg)))
end

function TFS:AutoScanPrint(msg)
    if self.sv and self.sv.autoScanMessages then
        ChatPrint(string.format("|c81D4FA[Auto-Scan]|r %s", tostring(msg)))
    end
end

function TFS:Debug(fmt, ...)
    if not (self.sv and self.sv.debug) then return end
    local msg = select("#", ...) > 0 and string.format(fmt, ...) or tostring(fmt)
    ChatPrint(string.format("|cFFD54F[DEBUG %.2f]|r %s", GetFrameTimeSeconds(), msg))
end

local function SafeCall(obj, methodName, ...)
    if obj and type(obj[methodName]) == "function" then
        local ok, r1, r2, r3 = pcall(obj[methodName], obj, ...)
        if ok then
            return r1, r2, r3
        else
            TFS:Debug("Error calling %s: %s", tostring(methodName), tostring(r1))
        end
    end
    return nil
end

local function GetDifficultyName(diff)
    if diff == DUNGEON_DIFFICULTY_NORMAL then return "Normal" end
    if diff == DUNGEON_DIFFICULTY_VETERAN then return "Veteran" end
    return tostring(diff)
end

local function GetRoleLabelName(roleType)
    if roleType == LFG_ROLE_TANK then return "Tank" end
    if roleType == LFG_ROLE_HEAL then return "Healer" end
    if roleType == LFG_ROLE_DPS then return "DPS" end
    return "Any"
end

function TFS:GetTitleKeyword()
    if not self.sv or type(self.sv.titleKeyword) ~= "string" then
        return ""
    end
    return zo_strtrim(self.sv.titleKeyword)
end

function TFS:SetTitleKeyword(val)
    if not self.sv then
        self:Debug("SetTitleKeyword skipped: SavedVariables not initialized.")
        return false
    end

    local cleaned = type(val) == "string" and zo_strtrim(val) or ""
    if self.sv.titleKeyword == cleaned then
        return true
    end

    self.sv.titleKeyword = cleaned
    self:Debug("SavedVariables titleKeyword updated to '%s'", cleaned)
    self:RefreshSettingsUI()
    return true
end

function TFS:ClearTitleKeyword()
    if not self.sv then
        ChatPrint("SavedVariables are not ready yet.")
        return
    end

    if self:GetTitleKeyword() == "" then
        self.sv.titleKeyword = ""
        self:RefreshSettingsUI()
        ChatPrint("Keyword filter is already empty.")
        return
    end

    if self:SetTitleKeyword("") then
        ChatPrint("Title/trial/description keyword filter cleared.")
    end
end

--------------------------------------------------------------------------------
-- Movable Screen Alert Frame
--------------------------------------------------------------------------------

function TFS:RefreshSettingsUI()
    local unlockCtrl = _G[UNLOCK_CHECKBOX_REF]
    if unlockCtrl and type(unlockCtrl.UpdateValue) == "function" then
        unlockCtrl:UpdateValue()
    end
    if CALLBACK_MANAGER and self.panel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", self.panel)
    end
end

local function ConfigureAlertEditButton(btn, text, width)
    btn:SetDimensions(width or 76, 22)
    btn:SetNormalFontColor(0.31, 0.76, 0.97, 1)
    btn:SetMouseOverFontColor(1, 0.84, 0.31, 1)
    btn:SetPressedFontColor(0.51, 0.78, 0.52, 1)
    btn:SetFont("ZoFontGameSmall")
    btn:SetText(text)
    btn:SetHidden(true)
end

function TFS:InitializeAlertFrame()
    if self.alertFrame then return end

    local tlw = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_AlertFrame")
    tlw:SetDimensions(820, 72)
    tlw:SetClampedToScreen(true)
    tlw:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl("$(parent)BG", tlw, CT_BACKDROP)
    bg:SetAnchorFill(tlw)
    bg:SetCenterColor(0.05, 0.07, 0.10, 0.85)
    bg:SetEdgeColor(0.31, 0.76, 0.97, 0.85)
    bg:SetEdgeTexture("", 1, 1, 0)
    bg:SetHidden(true)
    tlw.bg = bg

    local dragTag = WINDOW_MANAGER:CreateControl("$(parent)DragTag", tlw, CT_LABEL)
    dragTag:SetAnchor(TOPLEFT, tlw, TOPLEFT, 6, -20)
    dragTag:SetFont("ZoFontGameSmall")
    dragTag:SetColor(0.31, 0.76, 0.97, 1)
    dragTag:SetText("TFS Alert - Drag to Move")
    dragTag:SetHidden(true)
    tlw.dragTag = dragTag

    local lockBtn = WINDOW_MANAGER:CreateControl("$(parent)LockBtn", tlw, CT_BUTTON)
    lockBtn:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -4, -22)
    ConfigureAlertEditButton(lockBtn, "[Lock]", 64)
    lockBtn:SetHandler("OnClicked", function()
        self:SetAlertUnlocked(false)
        ChatPrint("Screen alert locked in place.")
    end)
    tlw.lockBtn = lockBtn

    local alignVBtn = WINDOW_MANAGER:CreateControl("$(parent)AlignVBtn", tlw, CT_BUTTON)
    alignVBtn:SetAnchor(RIGHT, lockBtn, LEFT, -4, 0)
    ConfigureAlertEditButton(alignVBtn, "[align V]", 76)
    alignVBtn:SetHandler("OnClicked", function()
        self:AlignAlertVertical()
    end)
    tlw.alignVBtn = alignVBtn

    local alignHBtn = WINDOW_MANAGER:CreateControl("$(parent)AlignHBtn", tlw, CT_BUTTON)
    alignHBtn:SetAnchor(RIGHT, alignVBtn, LEFT, -4, 0)
    ConfigureAlertEditButton(alignHBtn, "[align H]", 76)
    alignHBtn:SetHandler("OnClicked", function()
        self:AlignAlertHorizontal()
    end)
    tlw.alignHBtn = alignHBtn

    local label = WINDOW_MANAGER:CreateControl("$(parent)Label", tlw, CT_LABEL)
    label:SetAnchor(TOPLEFT, tlw, TOPLEFT, 16, 8)
    label:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, -16, -8)
    label:SetFont("ZoFontWinH3")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 1, 1, 1)
    tlw.label = label

    tlw:SetHandler("OnMoveStop", function(control)
        self:SaveAlertPositionFromControl(control)
    end)

    self.alertFrame = tlw
    self:ApplyAlertPosition()
    self:SetAlertUnlocked(self.sv and self.sv.alertUnlocked or false)
end

function TFS:SaveAlertPositionFromControl(control)
    if not control or not self.sv then return end
    local centerX, centerY = control:GetCenter()
    local guiCenterX, guiCenterY = GuiRoot:GetCenter()
    if centerX and centerY and guiCenterX and guiCenterY then
        self.sv.alertOffsetX = math.floor((centerX - guiCenterX) + 0.5)
        self.sv.alertOffsetY = math.floor((centerY - guiCenterY) + 0.5)
        self:Debug("Saved alert position: X=%d, Y=%d", self.sv.alertOffsetX, self.sv.alertOffsetY)
    end
end

function TFS:AlignAlertHorizontal()
    if not self.sv then return end
    self.sv.alertOffsetX = 0
    self:ApplyAlertPosition()
    self:Debug("Aligned alert horizontally (X=0, Y=%d)", self.sv.alertOffsetY or 0)
    ChatPrint("Screen alert aligned horizontally.")
end

function TFS:AlignAlertVertical()
    if not self.sv then return end
    self.sv.alertOffsetY = 0
    self:ApplyAlertPosition()
    self:Debug("Aligned alert vertically (X=%d, Y=0)", self.sv.alertOffsetX or 0)
    ChatPrint("Screen alert aligned vertically.")
end

function TFS:ApplyAlertPosition()
    if not self.alertFrame or not self.sv then return end
    self.alertFrame:ClearAnchors()
    self.alertFrame:SetAnchor(CENTER, GuiRoot, CENTER, self.sv.alertOffsetX or 0, self.sv.alertOffsetY or -180)
end

function TFS:ResetAlertPosition()
    if not self.sv then return end
    self.sv.alertOffsetX = DEFAULTS.alertOffsetX
    self.sv.alertOffsetY = DEFAULTS.alertOffsetY
    self:ApplyAlertPosition()
    ChatPrint("Screen alert position reset to default.")
end

function TFS:SetAlertUnlocked(unlocked)
    if not self.alertFrame then return end
    local isUnlocked = unlocked and true or false
    if self.sv then
        self.sv.alertUnlocked = isUnlocked
    end

    self.alertFrame:SetMovable(isUnlocked)
    self.alertFrame:SetMouseEnabled(isUnlocked)
    self.alertFrame.bg:SetHidden(not isUnlocked)
    self.alertFrame.dragTag:SetHidden(not isUnlocked)
    if self.alertFrame.lockBtn then
        self.alertFrame.lockBtn:SetHidden(not isUnlocked)
        self.alertFrame.lockBtn:SetText(isUnlocked and "[Lock]" or "[Locked]")
    end
    if self.alertFrame.alignHBtn then
        self.alertFrame.alignHBtn:SetHidden(not isUnlocked)
    end
    if self.alertFrame.alignVBtn then
        self.alertFrame.alignVBtn:SetHidden(not isUnlocked)
    end

    if isUnlocked then
        EVENT_MANAGER:UnregisterForUpdate(ALERT_HIDE_NAME)
        self.alertFrame:SetDimensions(820, 72)
        if self.alertFrame.label:GetText() == "" then
            self.alertFrame.label:SetText("|cFFD54F[Veteran - Sunspire]|r |cFFFFFFSample Trial Group|r - LF: |c81C784Tank, DPS|r")
        end
        self:ApplyAlertPosition()
        self.alertFrame:SetHidden(false)
    elseif not self.state.alertActive then
        self.alertFrame:SetHidden(true)
    end

    self:RefreshSettingsUI()
end

function TFS:ResizeAlertForLines(lineCount)
    if not self.alertFrame then return end
    local count = math.max(1, lineCount or 1)
    local lineHeight = 28
    local padding = 20
    local totalHeight = math.min(620, math.max(64, (count * lineHeight) + padding))
    self.alertFrame:SetDimensions(840, totalHeight)
end

function TFS:ShowScreenAlert(text, lineCount)
    if not self.alertFrame then
        self:InitializeAlertFrame()
    end

    self:ResizeAlertForLines(lineCount)
    self.alertFrame.label:SetText(text)
    self:ApplyAlertPosition()
    self.alertFrame:SetHidden(false)
    self.state.alertActive = true

    EVENT_MANAGER:UnregisterForUpdate(ALERT_HIDE_NAME)
    local durationMs = math.max(2, (self.sv and self.sv.alertDurationSeconds) or 6) * 1000
    EVENT_MANAGER:RegisterForUpdate(ALERT_HIDE_NAME, durationMs, function()
        EVENT_MANAGER:UnregisterForUpdate(ALERT_HIDE_NAME)
        self.state.alertActive = false
        if self.alertFrame and not (self.sv and self.sv.alertUnlocked) then
            self.alertFrame:SetHidden(true)
        end
    end)
end

--------------------------------------------------------------------------------
-- Filter Snapshot & Restoration
--------------------------------------------------------------------------------

function TFS:CaptureCurrentFilterState()
    if type(GetGroupFinderFilterCategory) ~= "function" then return nil end

    local snapshot = {
        category = GetGroupFinderFilterCategory(),
        primary = {},
        secondary = {},
    }

    if type(GetGroupFinderFilterNumPrimaryOptions) == "function" then
        local numPrimary = GetGroupFinderFilterNumPrimaryOptions()
        for i = 1, numPrimary do
            local _, isSet = GetGroupFinderFilterPrimaryOptionByIndex(i)
            snapshot.primary[i] = isSet
        end
    end

    if type(GetGroupFinderFilterNumSecondaryOptions) == "function" then
        local numSecondary = GetGroupFinderFilterNumSecondaryOptions()
        for i = 1, numSecondary do
            local _, isSet = GetGroupFinderFilterSecondaryOptionByIndex(i)
            snapshot.secondary[i] = isSet
        end
    end

    self:Debug("Captured filter snapshot: category=%s, primary=%d, secondary=%d",
        tostring(snapshot.category), #snapshot.primary, #snapshot.secondary)
    return snapshot
end

function TFS:RestoreFilterState(snapshot)
    if not snapshot then return end
    if type(SetGroupFinderFilterCategory) == "function" and snapshot.category ~= nil then
        SetGroupFinderFilterCategory(snapshot.category)
    end
    if type(SetGroupFinderFilterPrimaryOptionByIndex) == "function" then
        for i, isSet in pairs(snapshot.primary) do
            SetGroupFinderFilterPrimaryOptionByIndex(i, isSet)
        end
    end
    if type(SetGroupFinderFilterSecondaryOptionByIndex) == "function" then
        for i, isSet in pairs(snapshot.secondary) do
            SetGroupFinderFilterSecondaryOptionByIndex(i, isSet)
        end
    end
    self:Debug("Restored previous Group Finder filter snapshot.")
end

--------------------------------------------------------------------------------
-- Zone & Auto-Disable Checks
--------------------------------------------------------------------------------

local function GetPlayerZoneIdSafe()
    if type(GetZoneId) == "function" and type(GetUnitZoneIndex) == "function" then
        local zoneIndex = GetUnitZoneIndex("player")
        if zoneIndex then
            return GetZoneId(zoneIndex)
        end
    end
    return nil
end

function TFS:IsInTrialZone()
    if type(IsPlayerInRaid) == "function" and IsPlayerInRaid() then
        return true
    end
    if type(IsPlayerInRaidStagingArea) == "function" and IsPlayerInRaidStagingArea() then
        return true
    end
    if type(IsUnitInDungeon) == "function" and IsUnitInDungeon("player") and GetGroupSize() > 4 then
        return true
    end
    return false
end

function TFS:IsInArenaZone()
    local zoneId = GetPlayerZoneIdSafe()
    if zoneId and ARENA_ZONE_IDS[zoneId] then
        return true
    end
    if type(GetZoneNameById) == "function" and zoneId then
        local zoneName = string.lower(GetZoneNameById(zoneId))
        if string.find(zoneName, "arena", 1, true) or string.find(zoneName, "prison", 1, true) or string.find(zoneName, "hollows", 1, true) or string.find(zoneName, "archive", 1, true) then
            return true
        end
    end
    return false
end

function TFS:IsInDungeonZone()
    if self:IsInTrialZone() or self:IsInArenaZone() then
        return false
    end
    if type(IsUnitInDungeon) == "function" and IsUnitInDungeon("player") then
        return true
    end
    return false
end

function TFS:IsInBattlegroundZone()
    if type(GetCurrentBattlegroundId) == "function" and GetCurrentBattlegroundId() ~= 0 then
        return true
    end
    if type(IsActiveWorldBattleground) == "function" and IsActiveWorldBattleground() then
        return true
    end
    return false
end

function TFS:DisableAddon(reason)
    if not self.sv then return end
    if not self.sv.enabled and not self.sv.autoScanEnabled then return end
    self.sv.enabled = false
    self.sv.autoScanEnabled = false
    self:CancelActiveScan("Disabled: " .. tostring(reason))
    self:UpdateAutoScanTimer()
    ChatPrint(string.format("|cFF8A65Auto-Disabled|r (%s). Use |cFFFFFF/tfs toggle|r or |cFFFFFF/tfs auto|r to re-enable.", tostring(reason)))
end

function TFS:EvaluateAutoDisable(foundMatchThisCycle)
    if not self.sv then return true end
    if not self.sv.enabled then return true end

    if self.sv.autoDisableWhenGrouped then
        local threshold = self.sv.autoDisableOnGroupSize or 1
        local groupSize = IsUnitGrouped("player") and GetGroupSize() or 0
        if groupSize >= threshold then
            self:DisableAddon(string.format("In group (%d/%d members)", groupSize, threshold))
            return true
        end
    end

    if self.sv.autoDisableInTrialZone and self:IsInTrialZone() then
        self:DisableAddon("Entered active trial instance")
        return true
    end

    if self.sv.autoDisableInDungeonZone and self:IsInDungeonZone() then
        self:DisableAddon("Entered active dungeon instance")
        return true
    end

    if self.sv.autoDisableInArenaZone and self:IsInArenaZone() then
        self:DisableAddon("Entered active arena instance")
        return true
    end

    if self.sv.autoDisableInBattlegroundZone and self:IsInBattlegroundZone() then
        self:DisableAddon("Entered active battleground")
        return true
    end

    if foundMatchThisCycle and self.sv.autoDisableOnMatchFound then
        self:DisableAddon("Matching trial listing found")
        return true
    end

    if (self.sv.autoDisableAfterScans or 0) > 0 and self.state.scansCompletedThisSession >= self.sv.autoDisableAfterScans then
        self:DisableAddon(string.format("Reached scan limit (%d scans)", self.sv.autoDisableAfterScans))
        return true
    end

    return false
end

--------------------------------------------------------------------------------
-- Listing Role & Eligibility Inspection
--------------------------------------------------------------------------------

function TFS:QueryRoleCounts(data, roleType)
    if data and type(data.GetRoleStatusCount) == "function" then
        local ok, desired, attained = pcall(data.GetRoleStatusCount, data, roleType)
        if ok and type(desired) == "number" then
            return desired, attained or 0, true
        end
    end

    if type(GetGroupFinderSearchListingRoleStatusCount) == "function" then
        local listingIndex = SafeCall(data, "GetListingIndex")
        if type(listingIndex) == "number" then
            local ok, desired, attained = pcall(GetGroupFinderSearchListingRoleStatusCount, listingIndex, roleType)
            if ok and type(desired) == "number" then
                return desired, attained or 0, true
            end
        end
    end

    local desired = SafeCall(data, "GetDesiredRoleCount", roleType)
    if type(desired) == "number" then
        return desired, 0, false
    end

    return 0, 0, false
end

function TFS:InspectListingOpenRoles(data)
    local openRoles = {
        [LFG_ROLE_TANK] = 0,
        [LFG_ROLE_HEAL] = 0,
        [LFG_ROLE_DPS] = 0,
        [LFG_ROLE_INVALID] = 0,
    }

    local enforcesRoles = SafeCall(data, "DoesGroupEnforceRoles")
    if enforcesRoles == nil then
        enforcesRoles = true
    end

    local roleTypes = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS, LFG_ROLE_INVALID }
    local anyRoleHasOpenSlot = false

    for _, roleType in ipairs(roleTypes) do
        local desired, attained, hasAttained = self:QueryRoleCounts(data, roleType)
        local openCount = hasAttained and math.max(0, desired - attained) or math.max(0, desired)
        openRoles[roleType] = openCount
        if openCount > 0 then
            anyRoleHasOpenSlot = true
        end
        self:Debug("Role %s -> desired=%s, attained=%s, open=%d",
            GetRoleLabelName(roleType), tostring(desired), tostring(attained), openCount)
    end

    local numRoles = SafeCall(data, "GetNumRoles")
    if type(numRoles) == "number" and numRoles > 0 and not anyRoleHasOpenSlot then
        local assignedSum = openRoles[LFG_ROLE_TANK] + openRoles[LFG_ROLE_HEAL] + openRoles[LFG_ROLE_DPS]
        if assignedSum == 0 and enforcesRoles then
            openRoles[LFG_ROLE_INVALID] = numRoles
        end
    end

    return openRoles, enforcesRoles
end

function TFS:FormatOpenRolesOnly(openRoles)
    if not self.sv then return "" end
    local roles = {}
    if self.sv.watchTank and (openRoles[LFG_ROLE_TANK] or 0) > 0 then
        table.insert(roles, GetRoleLabelName(LFG_ROLE_TANK))
    end
    if self.sv.watchHealer and (openRoles[LFG_ROLE_HEAL] or 0) > 0 then
        table.insert(roles, GetRoleLabelName(LFG_ROLE_HEAL))
    end
    if self.sv.watchDPS and (openRoles[LFG_ROLE_DPS] or 0) > 0 then
        table.insert(roles, GetRoleLabelName(LFG_ROLE_DPS))
    end
    if self.sv.watchAnyRole and (openRoles[LFG_ROLE_INVALID] or 0) > 0 then
        table.insert(roles, GetRoleLabelName(LFG_ROLE_INVALID))
    end

    return table.concat(roles, ", ")
end

function TFS:EvaluateListing(data, difficulty)
    if not self.sv then return nil end

    local title = SafeCall(data, "GetTitle") or "(Untitled)"
    local owner = SafeCall(data, "GetOwnerDisplayName") or "Unknown"
    local trialName = SafeCall(data, "GetSecondaryOptionText") or "Unknown Trial"
    local diffText = SafeCall(data, "GetPrimaryOptionText") or GetDifficultyName(difficulty)
    local description = SafeCall(data, "GetDescription") or ""
    local joinability = SafeCall(data, "GetJoinabilityResult")
    local isApplied = SafeCall(data, "IsActiveApplication") or false
    local requiresCode = SafeCall(data, "DoesGroupRequireInviteCode") or false
    local requiresVOIP = SafeCall(data, "DoesGroupRequireVOIP") or false
    local autoAccept = SafeCall(data, "DoesGroupAutoAcceptRequests") or false
    local requiresCP = SafeCall(data, "DoesGroupRequireChampion") or false
    local cpRequired = SafeCall(data, "GetChampionPoints") or 0
    local playstyle = SafeCall(data, "GetPlaystyle")

    if isApplied and not self.sv.includeAlreadyApplied then
        self:Debug("Skip [%s]: already applied", title)
        return nil
    end

    local isJoinable = (joinability == nil)
        or (joinability == GROUP_FINDER_ACTION_RESULT_SUCCESS)
        or (self.sv.includeLockedEntitlements and joinability == GROUP_FINDER_ACTION_RESULT_FAILED_ENTITLEMENT_REQUIREMENT)

    if not isJoinable then
        self:Debug("Skip [%s]: joinability=%s", title, tostring(joinability))
        return nil
    end

    if requiresCode and not self.sv.includeInviteCodeGroups then
        self:Debug("Skip [%s]: requires invite code", title)
        return nil
    end
    if requiresVOIP and not self.sv.includeVOIPGroups then
        self:Debug("Skip [%s]: requires VOIP", title)
        return nil
    end
    if self.sv.autoAcceptOnly and not autoAccept then
        self:Debug("Skip [%s]: not auto-accept", title)
        return nil
    end
    if requiresCP and (self.sv.maxChampionPoints or 0) > 0 and cpRequired > self.sv.maxChampionPoints then
        self:Debug("Skip [%s]: CP %d > max %d", title, cpRequired, self.sv.maxChampionPoints)
        return nil
    end
    if (self.sv.playstyleFilter or 0) > 0 and playstyle ~= self.sv.playstyleFilter then
        self:Debug("Skip [%s]: playstyle %s ~= %s", title, tostring(playstyle), tostring(self.sv.playstyleFilter))
        return nil
    end

local kw = self:GetTitleKeyword()
    if kw ~= "" then
        local haystack = string.lower(title) .. "\n" .. string.lower(trialName)
        local matchedAny = false

        for token in string.gmatch(kw, "([^,]+)") do
            local term = zo_strtrim(string.lower(token))
            if term ~= "" and string.find(haystack, term, 1, true) then
                matchedAny = true
                break
            end
        end

        if not matchedAny then
            self:Debug("Skip [%s]: none of keywords '%s' matched", title, kw)
            return nil
        end
    end

    local openRoles, enforcesRoles = self:InspectListingOpenRoles(data)
    if not enforcesRoles and not self.sv.includeUnenforcedRoles then
        self:Debug("Skip [%s]: unenforced roles disabled", title)
        return nil
    end

    local openRolesText = self:FormatOpenRolesOnly(openRoles)
    if openRolesText == "" then
        self:Debug("Skip [%s]: no matching open roles", title)
        return nil
    end

    local uniqueKey = string.format("%s|%s|%s|%s", owner, tostring(difficulty), trialName, title)

    return {
        key = uniqueKey,
        title = title,
        trialName = trialName,
        difficulty = difficulty,
        diffText = diffText,
        openRolesText = openRolesText,
    }
end

--------------------------------------------------------------------------------
-- Multi-Pass Group Finder Search Execution
--------------------------------------------------------------------------------

function TFS:GetPrimaryDifficultyOptionIndex(difficulty)
    local targetLabel = string.lower(GetDifficultyName(difficulty))
    if type(GetGroupFinderFilterNumPrimaryOptions) == "function" and type(GetGroupFinderFilterPrimaryOptionByIndex) == "function" then
        local numPrimary = GetGroupFinderFilterNumPrimaryOptions()
        for i = 1, numPrimary do
            local optionName = GetGroupFinderFilterPrimaryOptionByIndex(i)
            if type(optionName) == "string" and string.lower(optionName) == targetLabel then
                return i
            end
        end
    end
    if difficulty == DUNGEON_DIFFICULTY_NORMAL then return 1 end
    if difficulty == DUNGEON_DIFFICULTY_VETERAN then return 2 end
    return difficulty
end

function TFS:PrepareTrialSearchFilters(difficulty)
    if not self.sv then return end

    if self.sv.resetAdditionalFilters and type(UpdateGroupFinderFilterOptions) == "function" then
        UpdateGroupFinderFilterOptions(true)
    end

    if type(SetGroupFinderFilterCategory) == "function" then
        SetGroupFinderFilterCategory(GROUP_FINDER_CATEGORY_TRIAL)
    end

    local primaryIndex = self:GetPrimaryDifficultyOptionIndex(difficulty)
    if type(SetGroupFinderFilterPrimaryOptionByIndex) == "function" and primaryIndex then
        SetGroupFinderFilterPrimaryOptionByIndex(primaryIndex, true)
    end

    if self.sv.clearSecondaryFilters and type(GetGroupFinderFilterNumSecondaryOptions) == "function" and type(SetGroupFinderFilterSecondaryOptionByIndex) == "function" then
        local numSecondary = GetGroupFinderFilterNumSecondaryOptions()
        for i = 1, numSecondary do
            local _, isSet = GetGroupFinderFilterSecondaryOptionByIndex(i)
            if isSet then
                SetGroupFinderFilterSecondaryOptionByIndex(i, false)
            end
        end
    end

    self:Debug("Prepared Trial filters for difficulty=%s (optionIndex=%s, clearSecondary=%s, resetAdditional=%s)",
        GetDifficultyName(difficulty), tostring(primaryIndex), tostring(self.sv.clearSecondaryFilters), tostring(self.sv.resetAdditionalFilters))
end

function TFS:CancelActiveScan(reason)
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMEOUT_NAME)
    if self.state.isScanning then
        local wasManual = self.state.isManualScan
        self:Debug("Cancelling active scan: %s", tostring(reason))
        if type(RequestSetGroupFinderExpectingUpdates) == "function" then
            RequestSetGroupFinderExpectingUpdates(false)
        end
        self:RestoreFilterState(self.state.savedFilterSnapshot)
        self.state.savedFilterSnapshot = nil
        self.state.isScanning = false
        self.state.isManualScan = false
        self.state.pendingDifficulties = {}
        self.state.currentDifficulty = nil
        if not wasManual then
            self:AutoScanPrint(string.format("Stopped early (%s).", tostring(reason)))
        end
    end
end

function TFS:StartNextDifficultyPass()
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMEOUT_NAME)

    local nextDiff = table.remove(self.state.pendingDifficulties, 1)
    if not nextDiff then
        self:FinishScanCycle()
        return
    end

    self.state.currentDifficulty = nextDiff
    self:PrepareTrialSearchFilters(nextDiff)

    if type(RequestSetGroupFinderExpectingUpdates) == "function" then
        RequestSetGroupFinderExpectingUpdates(true)
    end

    EVENT_MANAGER:RegisterForUpdate(SEARCH_TIMEOUT_NAME, 8000, function()
        EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMEOUT_NAME)
        self:Debug("Search timed out for difficulty=%s; moving to next pass.", GetDifficultyName(nextDiff))
        self:StartNextDifficultyPass()
    end)

    if GROUP_FINDER_SEARCH_MANAGER and type(GROUP_FINDER_SEARCH_MANAGER.ExecuteSearch) == "function" then
        self:Debug("Calling GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch() for %s", GetDifficultyName(nextDiff))
        GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch()
    else
        self:CancelActiveScan("GROUP_FINDER_SEARCH_MANAGER unavailable")
    end
end

function TFS:ProcessCompletedSearchResults(sourceTag)
    if not self.state.isScanning then return end

    local searchState = SafeCall(GROUP_FINDER_SEARCH_MANAGER, "GetSearchState")
    self:Debug("Search results processing from %s (difficulty=%s, state=%s)",
        tostring(sourceTag), GetDifficultyName(self.state.currentDifficulty), tostring(searchState))

    if ZO_GROUP_FINDER_SEARCH_STATES and searchState ~= nil and searchState ~= ZO_GROUP_FINDER_SEARCH_STATES.COMPLETE then
        return
    end

    EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMEOUT_NAME)

    local diff = self.state.currentDifficulty
    local results = SafeCall(GROUP_FINDER_SEARCH_MANAGER, "GetSearchResults") or {}
    self:Debug("Raw results count for %s: %d", GetDifficultyName(diff), #results)

    for _, entryData in ipairs(results) do
        local match = self:EvaluateListing(entryData, diff)
        if match then
            self.state.collectedListings[match.key] = match
        else
            local diffKey = diff or "Unknown"
            self.state.unmatchedByDifficulty[diffKey] = (self.state.unmatchedByDifficulty[diffKey] or 0) + 1
        end
    end

    self:StartNextDifficultyPass()
end

function TFS:FormatNonMatchingSummary()
    local parts = {}
    local orderedDiffs = { DUNGEON_DIFFICULTY_VETERAN, DUNGEON_DIFFICULTY_NORMAL }
    local seen = {}

    for _, diff in ipairs(orderedDiffs) do
        local count = self.state.unmatchedByDifficulty[diff] or 0
        if count > 0 then
            seen[diff] = true
            table.insert(parts, string.format("%d %s", count, GetDifficultyName(diff)))
        end
    end

    for diffKey, count in pairs(self.state.unmatchedByDifficulty) do
        if not seen[diffKey] and (count or 0) > 0 then
            table.insert(parts, string.format("%d %s", count, GetDifficultyName(diffKey)))
        end
    end

    return table.concat(parts, ", ")
end

function TFS:FinishScanCycle()
    if type(RequestSetGroupFinderExpectingUpdates) == "function" then
        RequestSetGroupFinderExpectingUpdates(false)
    end

    self:RestoreFilterState(self.state.savedFilterSnapshot)
    self.state.savedFilterSnapshot = nil
    self.state.isScanning = false
    self.state.currentDifficulty = nil
    self.state.lastScanTime = GetTimeStamp()
    self.state.scansCompletedThisSession = self.state.scansCompletedThisSession + 1

    local wasManual = self.state.isManualScan
    self.state.isManualScan = false

    local matches = {}
    for _, item in pairs(self.state.collectedListings) do
        table.insert(matches, item)
    end
    table.sort(matches, function(a, b)
        if a.difficulty ~= b.difficulty then
            return a.difficulty > b.difficulty
        end
        if a.trialName ~= b.trialName then
            return a.trialName < b.trialName
        end
        return a.title < b.title
    end)

    local otherSummary = self:FormatNonMatchingSummary()

    self:Debug("Scan cycle #%d complete. Matching: %d | Non-matching: %s",
        self.state.scansCompletedThisSession, #matches, otherSummary ~= "" and otherSummary or "none")

    if not wasManual then
        if #matches == 1 then
            self:AutoScanPrint("Finished scanning — found 1 matching open trial group.")
        elseif #matches > 1 then
            self:AutoScanPrint(string.format("Finished scanning — found %d matching open trial groups.", #matches))
        elseif otherSummary ~= "" then
            self:AutoScanPrint(string.format("Finished scanning — no matching open trials found (%s non-matching).", otherSummary))
        else
            self:AutoScanPrint("Finished scanning — no matching open trial groups right now.")
        end
    end

    self:NotifyMatches(matches, wasManual)
    self.state.unmatchedByDifficulty = {}
    self:EvaluateAutoDisable(#matches > 0)
end

function TFS:TriggerScan(isManual)
    if not self.sv then return end
    if not self.sv.enabled and not isManual then
        self:Debug("Scan skipped: addon disabled.")
        return
    end

    if self.state.isScanning then
        self:Debug("Scan skipped: scan already in progress.")
        return
    end

    if not isManual then
        if self:EvaluateAutoDisable(false) then
            return
        end
        if self.sv.pauseWhileInCombat and IsUnitInCombat("player") then
            self:AutoScanPrint("Skipped this cycle while you are in combat.")
            self:Debug("Auto-scan paused: player in combat.")
            return
        end
        if self.sv.pauseWhileInGroupFinderUI and GROUP_FINDER_KEYBOARD_FRAGMENT and GROUP_FINDER_KEYBOARD_FRAGMENT:IsShowing() then
            self:AutoScanPrint("Skipped this cycle while Group Finder is open.")
            self:Debug("Auto-scan paused: Group Finder UI is currently open.")
            return
        end
    end

    local queue = {}
    local diffs = {}
    if self.sv.scanVeteran then
        table.insert(queue, DUNGEON_DIFFICULTY_VETERAN)
        table.insert(diffs, "Veteran")
    end
    if self.sv.scanNormal then
        table.insert(queue, DUNGEON_DIFFICULTY_NORMAL)
        table.insert(diffs, "Normal")
    end

    if #queue == 0 then
        if isManual then
            ChatPrint("Enable at least Normal or Veteran scanning in settings.")
        else
            self:AutoScanPrint("Paused — enable Normal or Veteran trials in settings to scan.")
        end
        return
    end

    self.state.isScanning = true
    self.state.isManualScan = isManual and true or false
    self.state.pendingDifficulties = queue
    self.state.collectedListings = {}
    self.state.unmatchedByDifficulty = {}
    self.state.savedFilterSnapshot = self:CaptureCurrentFilterState()

    local kw = self:GetTitleKeyword()
    if isManual then
        local kwText = kw ~= "" and string.format("|c81C784'%s'|r", kw) or "|cBDBDBDnone|r"
        ChatPrint(string.format("Scanning Group Finder for open |cFFD54F%s|r Trial groups (Keyword filter: %s)...",
            table.concat(diffs, " & "), kwText))
    else
        local kwNote = kw ~= "" and string.format(" (keyword: |c81C784%s|r)", kw) or ""
        self:AutoScanPrint(string.format("Starting scan for open |cFFD54F%s|r trials%s...",
            table.concat(diffs, " & "), kwNote))
    end

    self:StartNextDifficultyPass()
end

--------------------------------------------------------------------------------
-- Notifications
--------------------------------------------------------------------------------

function TFS:NotifyMatches(matches, isManual)
    if not self.sv then return end
    if #matches == 0 then
        if isManual then
            ChatPrint("No matching open Trial groups found.")
        end
        return
    end

    local now = GetTimeStamp()
    local newMatches = {}

    for _, m in ipairs(matches) do
        local lastSeen = self.state.seenAlertTimestamps[m.key] or 0
        if isManual or (now - lastSeen) >= (self.sv.alertCooldownSeconds or 180) then
            self.state.seenAlertTimestamps[m.key] = now
            table.insert(newMatches, m)
        end
    end

    if #newMatches == 0 then
        self:Debug("All %d matches are within alert cooldown (%ds).", #matches, self.sv.alertCooldownSeconds)
        return
    end

    if self.sv.playSound then
        local soundId = SOUNDS.NEW_NOTIFICATION
            or SOUNDS.QUEST_ACCEPTED
            or SOUNDS.BATTLEGROUND_MEDAL_RECEIVED
            or SOUNDS.DEFAULT_CLICK

        if soundId then
            PlaySound(soundId)
        else
            self:Debug("PlaySound skipped: no valid SOUNDS constant found.")
        end
    end

    if self.sv.screenAlert then
        local lines = {}
        local limit = self.sv.maxScreenAlertLines or 0
        local total = #newMatches
        local displayCount = (limit > 0 and total > limit) and limit or total

        for i = 1, displayCount do
            local m = newMatches[i]
            table.insert(lines, string.format("|cFFD54F[%s - %s]|r |cFFFFFF%s|r - Looking For: |c81C784%s|r",
                m.diffText, m.trialName, m.title, m.openRolesText))
        end

        if total > displayCount then
            table.insert(lines, string.format("|cBDBDBD(+%d more match(es) - see chat for full list)|r", total - displayCount))
        end

        self:ShowScreenAlert(table.concat(lines, "\n"), #lines)
    end

    if self.sv.chatAlert or isManual then
        for _, m in ipairs(newMatches) do
            ChatPrint(string.format("|cFFD54F[%s - %s]|r |cFFFFFF%s|r - Looking For: |c81C784%s|r",
                m.diffText, m.trialName, m.title, m.openRolesText))
        end
    end
end

--------------------------------------------------------------------------------
-- Auto-Scan Timer Management
--------------------------------------------------------------------------------

function TFS:UpdateAutoScanTimer()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_POLL_NAME)

    if self.sv and self.sv.enabled and self.sv.autoScanEnabled then
        local intervalMs = math.max(10, self.sv.scanIntervalSeconds or 30) * 1000
        self:Debug("Auto-scan timer active: every %d seconds.", intervalMs / 1000)
        EVENT_MANAGER:RegisterForUpdate(UPDATE_POLL_NAME, intervalMs, function()
            self:TriggerScan(false)
        end)
    else
        self:Debug("Auto-scan timer stopped.")
    end
end

--------------------------------------------------------------------------------
-- LibAddonMenu-2.0 Settings Panel
--------------------------------------------------------------------------------

function TFS:BuildSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then
        self:Debug("LibAddonMenu-2.0 not loaded; use /tfs slash commands.")
        return
    end

    local panelData = {
        type = "panel",
        name = ADDON_DISPLAY_NAME,
        displayName = "|c4FC3F7Trial Finder Scanner|r",
        author = "AI / PE Cepheus74",
        version = ADDON_VERSION,
        slashCommand = "/tfssettings",
        registerForRefresh = true,
        registerForDefaults = true,
    }

    self.panel = LAM:RegisterAddonPanel(ADDON_NAME .. "Panel", panelData)

    local optionsData = {
        { type = "header", name = "GENERAL & SCANNING" },
        { type = "checkbox", name = "Enable Addon", tooltip = "Master toggle for Trial Finder Scanner.", getFunc = function() return self.sv.enabled end, setFunc = function(val) self.sv.enabled = val self:UpdateAutoScanTimer() end, default = DEFAULTS.enabled },
        { type = "button", name = "Scan Now", tooltip = "Immediately scan Normal and/or Veteran trials in Group Finder.", func = function() self:TriggerScan(true) end, width = "half" },
        { type = "button", name = "Clear Alert Cooldowns", tooltip = "Reset seen listing cooldowns so existing open listings alert again.", func = function() ZO_ClearTable(self.state.seenAlertTimestamps) ChatPrint("Alert cooldown cache cleared.") end, width = "half" },
        { type = "checkbox", name = "Enable Auto-Scan", getFunc = function() return self.sv.autoScanEnabled end, setFunc = function(val) self.sv.autoScanEnabled = val self:UpdateAutoScanTimer() end, default = DEFAULTS.autoScanEnabled },
        { type = "checkbox", name = "Show Auto-Scan Start & Finish Messages", tooltip = "Prints friendly status messages in chat whenever an automatic scan starts and finishes, even when debug logging is off.", getFunc = function() return self.sv.autoScanMessages end, setFunc = function(val) self.sv.autoScanMessages = val end, default = DEFAULTS.autoScanMessages },
        { type = "slider", name = "Auto-Scan Interval (Seconds)", min = 30, max = 300, step = 5, getFunc = function() return self.sv.scanIntervalSeconds end, setFunc = function(val) self.sv.scanIntervalSeconds = val self:UpdateAutoScanTimer() end, default = DEFAULTS.scanIntervalSeconds },
        { type = "checkbox", name = "Pause Auto-Scan in Combat", getFunc = function() return self.sv.pauseWhileInCombat end, setFunc = function(val) self.sv.pauseWhileInCombat = val end, default = DEFAULTS.pauseWhileInCombat },
        { type = "checkbox", name = "Pause Auto-Scan While Group Finder Window is Open", tooltip = "Prevents background scans from changing dropdowns while you are actively browsing Group Finder.", getFunc = function() return self.sv.pauseWhileInGroupFinderUI end, setFunc = function(val) self.sv.pauseWhileInGroupFinderUI = val end, default = DEFAULTS.pauseWhileInGroupFinderUI },
        { type = "checkbox", name = "Run Scan on Login / ReloadUI", getFunc = function() return self.sv.scanOnLogin end, setFunc = function(val) self.sv.scanOnLogin = val end, default = DEFAULTS.scanOnLogin },

        { type = "header", name = "Search Scope (All Open Groups)" },
        { type = "checkbox", name = "Scan Veteran Trials", getFunc = function() return self.sv.scanVeteran end, setFunc = function(val) self.sv.scanVeteran = val end, default = DEFAULTS.scanVeteran },
        { type = "checkbox", name = "Scan Normal Trials", getFunc = function() return self.sv.scanNormal end, setFunc = function(val) self.sv.scanNormal = val end, default = DEFAULTS.scanNormal },
        { type = "checkbox", name = "Clear Specific Trial Sub-Filters", tooltip = "Clears individual trial dropdown selections before searching so ALL trials are returned.", getFunc = function() return self.sv.clearSecondaryFilters end, setFunc = function(val) self.sv.clearSecondaryFilters = val end, default = DEFAULTS.clearSecondaryFilters },
        { type = "checkbox", name = "Reset Additional Role Filters", tooltip = "Resets 'Only Show Groups For My Role' before scanning so groups looking for any role appear.", getFunc = function() return self.sv.resetAdditionalFilters end, setFunc = function(val) self.sv.resetAdditionalFilters = val end, default = DEFAULTS.resetAdditionalFilters },

        { type = "header", name = "Roles & Listing Filters" },
        { type = "checkbox", name = "Looking for Tank", getFunc = function() return self.sv.watchTank end, setFunc = function(val) self.sv.watchTank = val end, default = DEFAULTS.watchTank },
        { type = "checkbox", name = "Looking for Healer", getFunc = function() return self.sv.watchHealer end, setFunc = function(val) self.sv.watchHealer = val end, default = DEFAULTS.watchHealer },
        { type = "checkbox", name = "Looking for DPS", getFunc = function() return self.sv.watchDPS end, setFunc = function(val) self.sv.watchDPS = val end, default = DEFAULTS.watchDPS },
        { type = "checkbox", name = "Looking for Any / Flexible Slot", getFunc = function() return self.sv.watchAnyRole end, setFunc = function(val) self.sv.watchAnyRole = val end, default = DEFAULTS.watchAnyRole },
        { type = "checkbox", name = "Include Unenforced-Role Listings", tooltip = "Include open trial listings that do not enforce specific role counts.", getFunc = function() return self.sv.includeUnenforcedRoles end, setFunc = function(val) self.sv.includeUnenforcedRoles = val end, default = DEFAULTS.includeUnenforcedRoles },
        { type = "checkbox", name = "Auto-Accept Listings Only", getFunc = function() return self.sv.autoAcceptOnly end, setFunc = function(val) self.sv.autoAcceptOnly = val end, default = DEFAULTS.autoAcceptOnly },
        { type = "checkbox", name = "Include Invite-Code Listings", getFunc = function() return self.sv.includeInviteCodeGroups end, setFunc = function(val) self.sv.includeInviteCodeGroups = val end, default = DEFAULTS.includeInviteCodeGroups },
        { type = "checkbox", name = "Include VOIP-Required Listings", getFunc = function() return self.sv.includeVOIPGroups end, setFunc = function(val) self.sv.includeVOIPGroups = val end, default = DEFAULTS.includeVOIPGroups },
        { type = "checkbox", name = "Include Locked DLC/Chapter Trials", getFunc = function() return self.sv.includeLockedEntitlements end, setFunc = function(val) self.sv.includeLockedEntitlements = val end, default = DEFAULTS.includeLockedEntitlements },
        { type = "checkbox", name = "Include Already-Applied Listings", getFunc = function() return self.sv.includeAlreadyApplied end, setFunc = function(val) self.sv.includeAlreadyApplied = val end, default = DEFAULTS.includeAlreadyApplied },
        { type = "slider", name = "Max Required Champion Points (0 = Any)", min = 0, max = 3600, step = 50, getFunc = function() return self.sv.maxChampionPoints end, setFunc = function(val) self.sv.maxChampionPoints = val end, default = DEFAULTS.maxChampionPoints },
        {
            type = "editbox",
            name = "Title / Trial / Description Keyword Filter",
            tooltip = "Optional filter (e.g. 'LC', 'HM', 'plunder', 'farm'). Leave blank for all.",
            getFunc = function() return self:GetTitleKeyword() end,
            setFunc = function(val) self:SetTitleKeyword(val) end,
            default = DEFAULTS.titleKeyword,
            width = "half",
        },
        {
            type = "button",
            name = "Clear Keyword",
            tooltip = "Clear the saved keyword filter so all matching trials are scanned.",
            func = function() self:ClearTitleKeyword() end,
            width = "half",
        },

        { type = "header", name = "Auto-Disable Features" },
        { type = "checkbox", name = "Auto-Disable When Grouped", getFunc = function() return self.sv.autoDisableWhenGrouped end, setFunc = function(val) self.sv.autoDisableWhenGrouped = val end, default = DEFAULTS.autoDisableWhenGrouped },
        { type = "slider", name = "Group Size Threshold for Auto-Disable", tooltip = "Disable once your group reaches this size (1 = any group, 12 = full trial).", min = 1, max = 12, step = 1, getFunc = function() return self.sv.autoDisableOnGroupSize end, setFunc = function(val) self.sv.autoDisableOnGroupSize = val end, default = DEFAULTS.autoDisableOnGroupSize },
        { type = "checkbox", name = "Auto-Disable in Trial Zone", tooltip = "Automatically disable scanning when inside a trial instance.", getFunc = function() return self.sv.autoDisableInTrialZone end, setFunc = function(val) self.sv.autoDisableInTrialZone = val self:EvaluateAutoDisable(false) end, default = DEFAULTS.autoDisableInTrialZone },
        { type = "checkbox", name = "Auto-Disable in Dungeon Zone", tooltip = "Automatically disable scanning when inside a 4-player dungeon instance.", getFunc = function() return self.sv.autoDisableInDungeonZone end, setFunc = function(val) self.sv.autoDisableInDungeonZone = val self:EvaluateAutoDisable(false) end, default = DEFAULTS.autoDisableInDungeonZone },
        { type = "checkbox", name = "Auto-Disable in Arena Zone", tooltip = "Automatically disable scanning when inside an arena instance (solo, group, or endless).", getFunc = function() return self.sv.autoDisableInArenaZone end, setFunc = function(val) self.sv.autoDisableInArenaZone = val self:EvaluateAutoDisable(false) end, default = DEFAULTS.autoDisableInArenaZone },
        { type = "checkbox", name = "Auto-Disable in Battleground Zone", tooltip = "Automatically disable scanning when inside a battleground match.", getFunc = function() return self.sv.autoDisableInBattlegroundZone end, setFunc = function(val) self.sv.autoDisableInBattlegroundZone = val self:EvaluateAutoDisable(false) end, default = DEFAULTS.autoDisableInBattlegroundZone },
        { type = "checkbox", name = "Auto-Disable When a Matching Group is Found", getFunc = function() return self.sv.autoDisableOnMatchFound end, setFunc = function(val) self.sv.autoDisableOnMatchFound = val end, default = DEFAULTS.autoDisableOnMatchFound },
        { type = "slider", name = "Auto-Disable After N Scans (0 = Unlimited)", min = 0, max = 100, step = 1, getFunc = function() return self.sv.autoDisableAfterScans end, setFunc = function(val) self.sv.autoDisableAfterScans = val end, default = DEFAULTS.autoDisableAfterScans },

        { type = "header", name = "Alerts & Debug" },
        { type = "checkbox", name = "Chat Notifications", getFunc = function() return self.sv.chatAlert end, setFunc = function(val) self.sv.chatAlert = val end, default = DEFAULTS.chatAlert },
        { type = "checkbox", name = "On-Screen Alert Banner", getFunc = function() return self.sv.screenAlert end, setFunc = function(val) self.sv.screenAlert = val end, default = DEFAULTS.screenAlert },
        { type = "slider", name = "Max On-Screen Alert Lines (0 = All)", tooltip = "0 displays all matched listings on screen; set a number to cap lines on the banner.", min = 0, max = 20, step = 1, getFunc = function() return self.sv.maxScreenAlertLines end, setFunc = function(val) self.sv.maxScreenAlertLines = val end, default = DEFAULTS.maxScreenAlertLines },
        { type = "checkbox", name = "Unlock Alert Banner to Move", reference = UNLOCK_CHECKBOX_REF, tooltip = "Shows the alert banner with a border and Lock button so you can drag it anywhere on screen.", getFunc = function() return self.sv.alertUnlocked end, setFunc = function(val) self:SetAlertUnlocked(val) end, default = DEFAULTS.alertUnlocked },
        { type = "button", name = "Reset Alert Position", tooltip = "Move the alert banner back to its default position.", func = function() self:ResetAlertPosition() end, width = "half" },
        { type = "slider", name = "Alert Display Duration (Seconds)", min = 2, max = 20, step = 1, getFunc = function() return self.sv.alertDurationSeconds end, setFunc = function(val) self.sv.alertDurationSeconds = val end, default = DEFAULTS.alertDurationSeconds },
        { type = "checkbox", name = "Play Alert Sound", getFunc = function() return self.sv.playSound end, setFunc = function(val) self.sv.playSound = val end, default = DEFAULTS.playSound },
        { type = "slider", name = "Per-Listing Alert Cooldown (Seconds)", min = 0, max = 900, step = 15, getFunc = function() return self.sv.alertCooldownSeconds end, setFunc = function(val) self.sv.alertCooldownSeconds = val end, default = DEFAULTS.alertCooldownSeconds },
        { type = "checkbox", name = "Enable Debug Logging", tooltip = "Prints detailed filter states, search callbacks, raw counts, and skip reasons to chat.", getFunc = function() return self.sv.debug end, setFunc = function(val) self.sv.debug = val end, default = DEFAULTS.debug },
    }

    LAM:RegisterOptionControls(ADDON_NAME .. "Panel", optionsData)
end

--------------------------------------------------------------------------------
-- Slash Commands
--------------------------------------------------------------------------------

function TFS:RegisterSlashCommands()
    SLASH_COMMANDS["/tfs"] = function(rawArgs)
        local args = zo_strtrim(string.lower(rawArgs or ""))

        if args == "" or args == "scan" then
            self:TriggerScan(true)
        elseif args == "toggle" then
            if self.sv then
                self.sv.enabled = not self.sv.enabled
                self:UpdateAutoScanTimer()
                ChatPrint("Addon enabled: " .. tostring(self.sv.enabled))
            end
        elseif args == "auto" then
            if self.sv then
                self.sv.autoScanEnabled = not self.sv.autoScanEnabled
                if self.sv.autoScanEnabled then self.sv.enabled = true end
                self:UpdateAutoScanTimer()
                ChatPrint("Auto-scan enabled: " .. tostring(self.sv.autoScanEnabled))
            end
        elseif args == "debug" then
            if self.sv then
                self.sv.debug = not self.sv.debug
                ChatPrint("Debug logging: " .. tostring(self.sv.debug))
            end
        elseif args == "status" then
            if self.sv then
                ChatPrint(string.format("Enabled=%s | AutoScan=%s (%ds) | Scanning=%s | ScansThisSession=%d | Debug=%s",
                    tostring(self.sv.enabled), tostring(self.sv.autoScanEnabled), self.sv.scanIntervalSeconds,
                    tostring(self.state.isScanning), self.state.scansCompletedThisSession, tostring(self.sv.debug)))
            end
        elseif args == "settings" and LibAddonMenu2 then
            LibAddonMenu2:OpenToPanel(self.panel)
        else
            ChatPrint("Commands: |cFFFFFF/tfs scan|r, |cFFFFFF/tfs toggle|r, |cFFFFFF/tfs auto|r, |cFFFFFF/tfs debug|r, |cFFFFFF/tfs status|r, |cFFFFFF/tfssettings|r")
        end
    end
end

--------------------------------------------------------------------------------
-- Initialization & Event Hooks
--------------------------------------------------------------------------------

function TFS:Initialize()
    self.sv = ZO_SavedVars:NewAccountWide("TrialFinderScannerSV", 1, GetWorldName(), DEFAULTS)
    self:InitializeAlertFrame()

    if GROUP_FINDER_SEARCH_MANAGER and type(GROUP_FINDER_SEARCH_MANAGER.RegisterCallback) == "function" then
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnGroupFinderSearchResultsReady", function()
            self:ProcessCompletedSearchResults("OnGroupFinderSearchResultsReady")
        end)
        GROUP_FINDER_SEARCH_MANAGER:RegisterCallback("OnSearchStateChanged", function(newState)
            self:Debug("OnSearchStateChanged -> %s", tostring(newState))
            if not ZO_GROUP_FINDER_SEARCH_STATES or newState == ZO_GROUP_FINDER_SEARCH_STATES.COMPLETE then
                self:ProcessCompletedSearchResults("OnSearchStateChanged")
            end
        end)
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_MEMBER_JOINED, function() self:EvaluateAutoDisable(false) end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_GROUP_UPDATE, function() self:EvaluateAutoDisable(false) end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        self.state.scansCompletedThisSession = 0
        self:EvaluateAutoDisable(false)
        self:UpdateAutoScanTimer()
        if self.sv and self.sv.enabled and self.sv.scanOnLogin then
            zo_callLater(function() self:TriggerScan(false) end, 2500)
        end
    end)

    self:RegisterSlashCommands()
    self:BuildSettingsMenu()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    TFS:Initialize()
end)
