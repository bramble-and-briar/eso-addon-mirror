-----------------------------------------------------------------------
-- Tea & Toast - Not My Crown
-- Version 0.1.3 / Testing package 0.1.0 Patch3
-- Console-first, event-driven ESO group leadership helper.
-----------------------------------------------------------------------

local ADDON_NAME = "NotMyCrown"
local DISPLAY_NAME = "Tea & Toast - Not My Crown"
local VERSION = "0.1.3"
local EM = EVENT_MANAGER

NotMyCrown = NotMyCrown or {}
local NMC = NotMyCrown
NMC.version = VERSION

local ACTION_DISABLED = "disabled"
local ACTION_ASK = "ask"
local ACTION_AUTOMATIC = "automatic"
local TARGET_RETURN = "return"
local TARGET_DESIGNATED = "designated"
local TARGET_FIRST = "first"
local BOUNCE_WINDOW_MS = 60000
local REQUEST_WINDOW_MS = 15000
local EVENT_SETTLE_MS = 350

local DEFAULTS = {
    pveAction = ACTION_ASK,
    pvpAction = ACTION_ASK,
    targetMode = TARGET_RETURN,
    designatedPlayer = "",
    paused = false,
    chatConfirmations = true,
}

local ACTION_ITEMS = {
    { name = "Disabled", data = ACTION_DISABLED },
    { name = "Ask First", data = ACTION_ASK },
    { name = "Automatic When Allowed", data = ACTION_AUTOMATIC },
}

local TARGET_ITEMS = {
    { name = "Return Crown", data = TARGET_RETURN },
    { name = "Designated Player", data = TARGET_DESIGNATED },
    { name = "First Available Player", data = TARGET_FIRST },
}

local ACTION_NAMES = {
    [ACTION_DISABLED] = "Disabled",
    [ACTION_ASK] = "Ask First",
    [ACTION_AUTOMATIC] = "Automatic When Allowed",
}

local TARGET_NAMES = {
    [TARGET_RETURN] = "Return Crown",
    [TARGET_DESIGNATED] = "Designated Player",
    [TARGET_FIRST] = "First Available Player",
}

local function NowMilliseconds()
    if GetFrameTimeMilliseconds then return GetFrameTimeMilliseconds() end
    return math.floor((GetFrameTimeSeconds and GetFrameTimeSeconds() or 0) * 1000)
end

local function NormalizeName(value)
    value = tostring(value or "")
    value = value:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    if type(zo_strlower) == "function" then return zo_strlower(value) end
    return value:lower()
end

local function Print(message, force)
    if not force and NMC.SV and not NMC.SV.chatConfirmations then return end
    local text = "|cD6B36A[Not My Crown]|r " .. tostring(message)
    if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then CHAT_SYSTEM:AddMessage(text) else d(text) end
end

local function IsPvP()
    if IsPlayerInAvAWorld and IsPlayerInAvAWorld() then return true end
    if IsActiveWorldBattleground and IsActiveWorldBattleground() then return true end
    if GetMapContentType then
        local contentType = GetMapContentType()
        if contentType == MAP_CONTENT_AVA or contentType == MAP_CONTENT_BATTLEGROUND then return true end
    end
    return false
end

local function IsPromotionProtected()
    if type(IsProtectedFunction) ~= "function" then return true end
    local ok, protected = pcall(IsProtectedFunction, "GroupPromote")
    return not ok or protected ~= false
end

local function SameIdentity(left, right)
    if not left or not right then return false end
    if left.displayName ~= "" and right.displayName ~= "" then
        return NormalizeName(left.displayName) == NormalizeName(right.displayName)
    end
    local characterName = NormalizeName(left.characterName)
    return characterName ~= "" and characterName == NormalizeName(right.characterName)
end

local function IdentityKey(identity)
    if not identity then return "" end
    local displayName = NormalizeName(identity.displayName)
    if displayName ~= "" then return displayName end
    return NormalizeName(identity.characterName)
end

local function DisplayIdentity(identity)
    if not identity then return "unknown player" end
    if identity.displayName and identity.displayName ~= "" then return identity.displayName end
    if identity.characterName and identity.characterName ~= "" then return identity.characterName end
    return "unknown player"
end

function NMC:GetMember(unitTag)
    -- Offline group members still have useful group unit tags even when
    -- DoesUnitExist reports false, so presence is determined by group index.
    if not unitTag or unitTag == "" then return nil end
    return {
        unitTag = unitTag,
        displayName = GetUnitDisplayName(unitTag) or "",
        characterName = GetRawUnitName(unitTag) or GetUnitName(unitTag) or "",
        online = IsUnitOnline(unitTag) == true,
        isPlayer = AreUnitsEqual and AreUnitsEqual(unitTag, "player") or unitTag == "player",
    }
end

function NMC:GetLeader()
    local leaderTag = GetGroupLeaderUnitTag and GetGroupLeaderUnitTag() or nil
    if leaderTag and leaderTag ~= "" then return self:GetMember(leaderTag) end
    local size = GetGroupSize and GetGroupSize() or 0
    for index = 1, size do
        local unitTag = GetGroupUnitTagByIndex(index)
        if unitTag and IsUnitGroupLeader(unitTag) then return self:GetMember(unitTag) end
    end
    return nil
end

function NMC:FindMemberByName(name)
    local wanted = NormalizeName(name)
    if wanted == "" then return nil end
    local size = GetGroupSize and GetGroupSize() or 0
    for index = 1, size do
        local member = self:GetMember(GetGroupUnitTagByIndex(index))
        if member and (NormalizeName(member.displayName) == wanted or NormalizeName(member.characterName) == wanted) then
            return member
        end
    end
    return nil
end

function NMC:FindFirstAvailable()
    local size = GetGroupSize and GetGroupSize() or 0
    for index = 1, size do
        local member = self:GetMember(GetGroupUnitTagByIndex(index))
        if member and not member.isPlayer and member.online then return member end
    end
    return nil
end

function NMC:FindSameMember(identity)
    for index = 1, GetGroupSize() do
        local member = self:GetMember(GetGroupUnitTagByIndex(index))
        if SameIdentity(identity, member) then return member end
    end
end

function NMC:GetAction()
    if not self.SV or self.SV.paused then return ACTION_DISABLED end
    return IsPvP() and self.SV.pvpAction or self.SV.pveAction
end

function NMC:GetOnlineDesignatedMember()
    if not self.SV or self.SV.targetMode ~= TARGET_DESIGNATED then return nil end
    local member = self:FindMemberByName(self.SV.designatedPlayer)
    if member and member.online and not member.isPlayer then return member end
end

function NMC:ResolveTarget(previousLeader)
    local mode = self.SV.targetMode
    if mode == TARGET_RETURN then
        if not previousLeader then return nil, "the previous leader is no longer available" end
        local member = self:FindSameMember(previousLeader)
        if not member then return nil, DisplayIdentity(previousLeader) .. " is no longer in the group" end
        if not member.online then return nil, DisplayIdentity(member) .. " is offline" end
        return member
    elseif mode == TARGET_DESIGNATED then
        if NormalizeName(self.SV.designatedPlayer) == "" then
            return nil, "no designated player has been set"
        end
        local member = self:FindMemberByName(self.SV.designatedPlayer)
        if not member then return nil, self.SV.designatedPlayer .. " is not in the group" end
        if not member.online then return nil, DisplayIdentity(member) .. " is offline" end
        return member
    end
    local member = self:FindFirstAvailable()
    if not member then return nil, "no other online group member is available" end
    return member
end

function NMC:CanPromote(target)
    if not target or target.isPlayer then return false, "the target is invalid" end
    if not target.online then return false, DisplayIdentity(target) .. " is offline" end
    if not IsUnitGroupLeader("player") then return false, "you are no longer group leader" end
    if type(IsGroupModificationAvailable) == "function" and not IsGroupModificationAvailable() then
        return false, "group changes are not currently available"
    end
    return true
end

function NMC:ShowNativePromotion(target, reason)
    if type(ZO_Dialogs_ShowPlatformDialog) ~= "function" then
        Print("ESO's promotion confirmation is unavailable. Open Group > Current Group and promote " .. DisplayIdentity(target) .. ".", true)
        return false
    end
    self.pendingTarget = target
    self.pendingAt = NowMilliseconds()
    self.lastPromptKey = IdentityKey(target)
    self.lastPromptAt = self.pendingAt
    ZO_Dialogs_ShowPlatformDialog("GROUP_PROMOTE_LEADER", target, {
        mainTextParams = { target.characterName, target.displayName },
    })
    if reason == "protected" then
        Print("ESO protects automatic promotion here; confirm the native prompt to pass the crown to " .. DisplayIdentity(target) .. ".", true)
    end
    return true
end

function NMC:RequestPromotion(target, action)
    local allowed, reason = self:CanPromote(target)
    if not allowed then Print("Crown kept: " .. reason .. ".") return false end

    local now = NowMilliseconds()
    if self.lastPromptKey == IdentityKey(target) and now - (self.lastPromptAt or 0) < REQUEST_WINDOW_MS then
        return false
    end

    if action == ACTION_ASK then return self:ShowNativePromotion(target, "ask") end

    if IsPromotionProtected() then
        -- Never attempt a protected call from addon code. The stock dialog's
        -- controller confirmation is ESO's supported secure path.
        return self:ShowNativePromotion(target, "protected")
    end

    self.pendingTarget = target
    self.pendingAt = now
    local ok, errorText = pcall(GroupPromote, target.unitTag)
    if not ok then
        self.pendingTarget = nil
        Print("Automatic promotion was rejected by ESO: " .. tostring(errorText) .. ".", true)
        return false
    end
    Print("Passing the crown to " .. DisplayIdentity(target) .. "...")
    return true
end

function NMC:HandleCrownReceived(previousLeader)
    if (GetGroupSize and GetGroupSize() or 0) < 2 then return end

    local action = self:GetAction()
    if action == ACTION_DISABLED then return end

    if self.SV.targetMode == TARGET_RETURN then
        local former = self:FindSameMember(previousLeader)
        if former and not former.online then
            self.awaitingFormerLeader = former
            Print("Holding the crown for " .. DisplayIdentity(former) .. " until they reconnect.")
            return
        end
    end

    local now = NowMilliseconds()
    if self.lastPassedTarget and SameIdentity(previousLeader, self.lastPassedTarget)
        and now - (self.lastPassAt or 0) < BOUNCE_WINDOW_MS then
        Print("Crown returned too quickly after a pass; bounce safeguard kept it with you.")
        return
    end

    local target, reason = self:ResolveTarget(previousLeader)
    if not target then Print("Crown kept: " .. reason .. ".") return end
    Print("You received the crown from " .. DisplayIdentity(previousLeader) .. ".")
    self:RequestPromotion(target, action)
end

function NMC:EvaluateLeaderChange()
    local currentLeader = self:GetLeader()
    local previousLeader = self.lastLeader
    local designated = self:GetOnlineDesignatedMember()
    local designatedArrived = designated and self.designatedWasOnline == false
    self.designatedWasOnline = designated ~= nil
    self.lastLeader = currentLeader

    if not currentLeader or not currentLeader.isPlayer then self.awaitingFormerLeader = nil end

    if currentLeader and currentLeader.isPlayer then
        local action = self:GetAction()
        if previousLeader and not previousLeader.isPlayer then
            self:HandleCrownReceived(previousLeader)
        elseif self.awaitingFormerLeader then
            local former = self:FindSameMember(self.awaitingFormerLeader)
            if not former or action == ACTION_DISABLED or self.SV.targetMode ~= TARGET_RETURN then
                self.awaitingFormerLeader = nil
            elseif former.online then
                self.awaitingFormerLeader = nil
                self:RequestPromotion(former, action)
            end
        elseif designatedArrived and action ~= ACTION_DISABLED then
            self:RequestPromotion(designated, action)
        end
        return
    end

    if currentLeader and previousLeader and previousLeader.isPlayer then
        if self.pendingTarget and SameIdentity(currentLeader, self.pendingTarget)
            and NowMilliseconds() - (self.pendingAt or 0) <= REQUEST_WINDOW_MS then
            self.lastPassedTarget = currentLeader
            self.lastPassAt = NowMilliseconds()
            Print("Crown passed to " .. DisplayIdentity(currentLeader) .. ".")
        else
            -- A stock group-menu promotion wins immediately over addon intent.
            -- Clear queued state so a manual choice is never countermanded.
            if self.pendingTarget then Print("Manual crown change detected; addon request cleared.") end
        end
        self.pendingTarget = nil
    end
end

function NMC:QueueLeaderCheck()
    self.eventToken = (self.eventToken or 0) + 1
    local token = self.eventToken
    zo_callLater(function()
        if token == self.eventToken then self:EvaluateLeaderChange() end
    end, EVENT_SETTLE_MS)
end

function NMC:RefreshBaseline()
    self.eventToken = (self.eventToken or 0) + 1
    self.lastLeader = self:GetLeader()
    self.designatedWasOnline = self:GetOnlineDesignatedMember() ~= nil
    if not self.lastLeader or not self.lastLeader.isPlayer then self.awaitingFormerLeader = nil end
    if (GetGroupSize and GetGroupSize() or 0) < 2 then
        self.pendingTarget = nil
        self.lastPassedTarget = nil
        self.lastPromptKey = nil
    end
end

function NMC:ResetRouting()
    self.awaitingFormerLeader = nil
    self.pendingTarget = nil
    self:RefreshBaseline()
end

local function DropdownValue(first, second, third)
    local value = third or second or first
    if type(value) == "table" then value = value.data or value.name end
    return value
end

local function AddActionSetting(menu, L, label, key, tooltip)
    menu:AddSetting({
        type = L.ST_DROPDOWN,
        label = label,
        tooltip = tooltip,
        items = ACTION_ITEMS,
        default = ACTION_NAMES[DEFAULTS[key]],
        getFunction = function() return ACTION_NAMES[NMC.SV[key]] or ACTION_NAMES[ACTION_ASK] end,
        setFunction = function(first, second, third)
            local value = DropdownValue(first, second, third)
            if ACTION_NAMES[value] then
                NMC.SV[key] = value
                if NMC:GetAction() == ACTION_DISABLED then NMC:ResetRouting() end
            end
        end,
    })
end

function NMC:CreateSettings()
    local L = LibHarvensAddonSettings
    if not L or self.settingsCreated then return end
    local menu = L:AddAddon(DISPLAY_NAME, {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = function()
            for key, value in pairs(DEFAULTS) do self.SV[key] = value end
            self:ResetRouting()
        end,
    })
    if not menu then return end
    self.settingsCreated = true
    self.menu = menu

    menu:AddSetting({ type = L.ST_SECTION, label = "Crown Behaviour" })
    AddActionSetting(menu, L, "PvE Mode", "pveAction", "Disabled keeps the crown. Ask First opens ESO's promotion confirmation. Automatic promotes directly only if ESO reports GroupPromote as unprotected; otherwise it safely falls back to that confirmation.")
    AddActionSetting(menu, L, "PvP Mode", "pvpAction", "Separate behaviour for Cyrodiil, Imperial City and Battlegrounds.")
    menu:AddSetting({
        type = L.ST_DROPDOWN,
        label = "Crown Recipient",
        tooltip = "Return Crown waits for a disconnected former leader who stayed in group. Designated Player also hands off when that player joins or comes online while you lead. First Available chooses the first other online group member.",
        items = TARGET_ITEMS,
        default = TARGET_NAMES[TARGET_RETURN],
        getFunction = function() return TARGET_NAMES[self.SV.targetMode] or TARGET_NAMES[TARGET_RETURN] end,
        setFunction = function(first, second, third)
            local value = DropdownValue(first, second, third)
            if TARGET_NAMES[value] then
                self.SV.targetMode = value
                self:ResetRouting()
            end
        end,
    })
    menu:AddSetting({
        type = L.ST_EDIT,
        label = "Designated Player",
        tooltip = "Enter the exact PlayStation account name (including @ if shown) or character name. Offline or absent players are never selected.",
        default = "",
        getFunction = function() return self.SV.designatedPlayer or "" end,
        setFunction = function(value)
            self.SV.designatedPlayer = tostring(value or "")
            self:ResetRouting()
        end,
    })
    menu:AddSetting({
        type = L.ST_CHECKBOX,
        label = "Pause Crown Handling",
        tooltip = "Manual override. While paused, leadership events are observed but no pass is requested.",
        default = false,
        getFunction = function() return self.SV.paused == true end,
        setFunction = function(value)
            self.SV.paused = value == true
            self:ResetRouting()
        end,
    })
    menu:AddSetting({
        type = L.ST_CHECKBOX,
        label = "Chat Confirmations",
        tooltip = "Show crown receipt, pass, safeguard and unavailable-recipient messages in chat. Protection warnings always remain visible.",
        default = true,
        getFunction = function() return self.SV.chatConfirmations ~= false end,
        setFunction = function(value) self.SV.chatConfirmations = value == true end,
    })

    menu:AddSetting({ type = L.ST_SECTION, label = "API Status" })
    menu:AddSetting({
        type = L.ST_LABEL,
        label = function()
            if IsPromotionProtected() then
                return "GroupPromote is protected: Automatic mode uses ESO's native confirmation prompt."
            end
            return "GroupPromote is unprotected: Automatic mode can pass without a prompt."
        end,
        tooltip = "This is checked at runtime. The Update 51 API documentation lists GroupPromote but does not publish its protection flag.",
    })
    menu:AddSetting({
        type = L.ST_LABEL,
        label = "Manual Promotion",
        tooltip = "Open Group > Current Group from ESO's main menu. Select an online member, open their options, choose Promote to Leader, and confirm.",
    })

    NotMyCrown_Framework:AddProfileControls(menu)
    NotMyCrown_Framework:AddFooter(menu)
end

function NMC:RegisterRuntimeEvents()
    local function Queue() self:QueueLeaderCheck() end
    EM:RegisterForEvent(ADDON_NAME .. "_Leader", EVENT_LEADER_UPDATE, Queue)
    EM:RegisterForEvent(ADDON_NAME .. "_Group", EVENT_GROUP_UPDATE, Queue)
    EM:RegisterForEvent(ADDON_NAME .. "_Joined", EVENT_GROUP_MEMBER_JOINED, Queue)
    EM:RegisterForEvent(ADDON_NAME .. "_Left", EVENT_GROUP_MEMBER_LEFT, function(_, characterName, _, isLocalPlayer, _, displayName)
        if isLocalPlayer then
            self.awaitingFormerLeader = nil
            self.pendingTarget = nil
            self.lastLeader = nil
            self.lastPassedTarget = nil
            self.lastPromptKey = nil
            self.designatedWasOnline = false
        elseif SameIdentity(self.awaitingFormerLeader, {
            displayName = displayName or "", characterName = characterName or "",
        }) then
            self.awaitingFormerLeader = nil
        end
        Queue()
    end)
    EM:RegisterForEvent(ADDON_NAME .. "_Connected", EVENT_GROUP_MEMBER_CONNECTED_STATUS, Queue)
    EM:RegisterForEvent(ADDON_NAME .. "_Activated", EVENT_PLAYER_ACTIVATED, function()
        zo_callLater(function() self:RefreshBaseline() end, 1000)
    end)
end

function NMC:Initialize()
    self.SV = NotMyCrown_Framework:NewScopedSettings("NotMyCrown_SV", 1, DEFAULTS)
    if self.SV.pveAction == nil then self.SV.pveAction = ACTION_ASK end
    if self.SV.pvpAction == nil then self.SV.pvpAction = ACTION_ASK end
    if self.SV.targetMode == nil then self.SV.targetMode = TARGET_RETURN end
    self:RefreshBaseline()
    self:RegisterRuntimeEvents()
    self:CreateSettings()
    if not LibHarvensAddonSettings then
        EM:RegisterForEvent(ADDON_NAME .. "_WaitForLHAS", EVENT_ADD_ON_LOADED, function(_, loadedName)
            if loadedName == "LibHarvensAddonSettings" then
                EM:UnregisterForEvent(ADDON_NAME .. "_WaitForLHAS", EVENT_ADD_ON_LOADED)
                self:CreateSettings()
            end
        end)
    end
    Print(DISPLAY_NAME .. " " .. VERSION .. " ready. PvE: " .. ACTION_NAMES[self.SV.pveAction] .. "; PvP: " .. ACTION_NAMES[self.SV.pvpAction] .. ".")
end

EM:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, loadedName)
    if loadedName ~= ADDON_NAME then return end
    EM:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    NMC:Initialize()
end)

