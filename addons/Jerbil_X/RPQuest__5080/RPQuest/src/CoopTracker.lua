-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.CoopTracker = {}
local CoopTracker = Addon.CoopTracker

local UPDATE_NAME = "RPQuest_CoopTracker_Update"
local LISTENER_GROUP_UPDATE = "RPQuest_CoopTracker_GroupUpdate"
local LISTENER_GROUP_LEFT = "RPQuest_CoopTracker_GroupLeft"
local LISTENER_GROUP_CONN = "RPQuest_CoopTracker_GroupConnected"
local LISTENER_ACTIVATED = "RPQuest_CoopTracker_PlayerActivated"
local LISTENER_ZONE = "RPQuest_CoopTracker_ZoneChanged"

local function HasNonDetachedPartners(quest)
    if type(quest) ~= "table" or type(quest.coopPartners) ~= "table" then
        return false
    end
    for _, p in ipairs(quest.coopPartners) do
        if type(p) == "table" and p.detached ~= true and type(p.accountName) == "string" and p.accountName ~= "" then
            return true
        end
    end
    return false
end

local function IsActivePartnerCopy(quest)
    return type(quest) == "table"
        and quest.isCoopCopy == true
        and quest.coopDetached ~= true
        and type(quest.sharedByAccount) == "string"
        and quest.sharedByAccount ~= ""
end

function CoopTracker:HasActiveCoopSession(quest)
    local q = quest or (Addon.QuestRepository and Addon.QuestRepository:GetActiveQuest())
    if not q or q.completed or q.failed or Addon.QuestRepository:IsOfferedQuest(q) then
        return false
    end
    return HasNonDetachedPartners(q) or IsActivePartnerCopy(q)
end

function CoopTracker:ClearOutOfRangeState()
    self._outOfRangeSince = {}
    self._outOfRangeLabels = {}
    if Addon.Announcements and Addon.Announcements.HideCoopTetherCountdown then
        Addon.Announcements:HideCoopTetherCountdown()
    end
end

function CoopTracker:GetRemainingGraceSeconds()
    if type(self._outOfRangeSince) ~= "table" then
        return nil, nil
    end
    local coopCfg = Addon.Constants.COOP or {}
    local graceSeconds = coopCfg.GRACE_SECONDS or 15
    local now = GetTimeStamp() or 0
    local minRemaining, minKey
    for trackKey, since in pairs(self._outOfRangeSince) do
        local remaining = math.max(0, math.ceil(graceSeconds - (now - since)))
        if minRemaining == nil or remaining < minRemaining or (remaining == minRemaining and trackKey < minKey) then
            minRemaining = remaining
            minKey = trackKey
        end
    end
    if minKey == nil then
        return nil, nil
    end
    local label = (self._outOfRangeLabels and self._outOfRangeLabels[minKey]) or minKey
    return minRemaining, label
end

function CoopTracker:RefreshCountdownUi(now, graceSeconds)
    if type(self._outOfRangeSince) ~= "table" then
        if Addon.Announcements and Addon.Announcements.HideCoopTetherCountdown then
            Addon.Announcements:HideCoopTetherCountdown()
        end
        return
    end
    local minRemaining, minKey
    for trackKey, since in pairs(self._outOfRangeSince) do
        local remaining = math.max(1, math.ceil(graceSeconds - (now - since)))
        if minRemaining == nil or remaining < minRemaining or (remaining == minRemaining and trackKey < minKey) then
            minRemaining = remaining
            minKey = trackKey
        end
    end
    if minKey ~= nil then
        local label = (self._outOfRangeLabels and self._outOfRangeLabels[minKey]) or minKey
        if Addon.Announcements and Addon.Announcements.ShowCoopTetherCountdown then
            Addon.Announcements:ShowCoopTetherCountdown(label, minRemaining)
        end
    elseif Addon.Announcements and Addon.Announcements.HideCoopTetherCountdown then
        Addon.Announcements:HideCoopTetherCountdown()
    end
end

function CoopTracker:Initialize()
    self:ClearOutOfRangeState()
    if self.isInitialized then
        self:UpdatePollingState()
        return
    end
    self._isPolling = false
    self._trackedQuestId = nil

    Addon.QuestRepository:RegisterListener(function(eventType, payload)
        if eventType == "QUEST_RESET" and type(payload) == "table" and self._trackedQuestId == payload.id then
            self:ClearOutOfRangeState()
        end
        self:UpdatePollingState()
    end)

    EVENT_MANAGER:RegisterForEvent(LISTENER_GROUP_UPDATE, EVENT_GROUP_UPDATE, function()
        if self._isPolling then
            self:OnUpdateTick()
        else
            self:UpdatePollingState()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(LISTENER_GROUP_LEFT, EVENT_GROUP_MEMBER_LEFT, function()
        if self._isPolling then
            self:OnUpdateTick()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(LISTENER_GROUP_CONN, EVENT_GROUP_MEMBER_CONNECTED_STATUS, function()
        if self._isPolling then
            self:OnUpdateTick()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(LISTENER_ACTIVATED, EVENT_PLAYER_ACTIVATED, function()
        self:UpdatePollingState()
    end)
    EVENT_MANAGER:RegisterForEvent(LISTENER_ZONE, EVENT_ZONE_CHANGED, function()
        self:UpdatePollingState()
    end)

    self.isInitialized = true
    self:UpdatePollingState()
end

function CoopTracker:UpdatePollingState()
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    local shouldPoll = self:HasActiveCoopSession(activeQuest)
    local activeId = activeQuest and activeQuest.id or nil
    if self._trackedQuestId ~= activeId then
        self._trackedQuestId = activeId
        self:ClearOutOfRangeState()
    end

    if shouldPoll and not self._isPolling then
        local coopCfg = Addon.Constants.COOP or {}
        local interval = coopCfg.POLL_INTERVAL_MS or 1000
        EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, interval, function()
            self:OnUpdateTick()
        end)
        self._isPolling = true
    elseif not shouldPoll then
        if self._isPolling then
            EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
            self._isPolling = false
        end
        self:ClearOutOfRangeState()
    end
end

function CoopTracker:BuildGroupAccountLookup()
    local lookup = {}
    if not IsUnitGrouped("player") then
        return lookup
    end
    local groupSize = tonumber(GetGroupSize()) or 0
    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if type(unitTag) == "string" and unitTag ~= "" and not IsGroupCompanionUnitTag(unitTag) and not AreUnitsEqual(unitTag, "player") then
            local acc = Addon.QuestRepository:NormalizeAccountName(GetUnitDisplayName(unitTag)):lower()
            if acc ~= "" then
                lookup[acc] = unitTag
            end
        end
    end
    return lookup
end

function CoopTracker:IsUnitWithinTether(unitTag, pZone, pX, pZ, maxDistSq)
    if not unitTag or IsGroupMemberInSameInstanceAsPlayer(unitTag) == false then
        return false
    end
    local uZone, uX, uY, uZ = GetUnitWorldPosition(unitTag)
    if not pZone or pZone == 0 or uZone ~= pZone or not pX or not pZ or not uX or not uZ then
        return false
    end
    local dx = pX - uX
    local dz = pZ - uZ
    if ((dx * dx) + (dz * dz)) > maxDistSq then
        return false
    end
    return true, uZone, uX, uY or 0, uZ
end

local function ResolvePartnerLabel(partnerEntry)
    if type(partnerEntry.characterName) == "string" and partnerEntry.characterName ~= "" then
        return partnerEntry.characterName
    end
    return partnerEntry.accountName or "?"
end

local function ResolveHostLabel(quest)
    if type(quest.sharedByCharacterName) == "string" and quest.sharedByCharacterName ~= "" then
        return quest.sharedByCharacterName
    end
    return quest.sharedByAccount or "?"
end

local function SyncPartnerEncounter(quest, partnerEntry, unitTag)
    local cleanChar = Addon.QuestRepository:NormalizeCharacterName(GetUnitName(unitTag))
    local firstEncounter = Addon.QuestRepository:MarkCoopPartnerEncountered(quest.id, partnerEntry.accountName, cleanChar)
    local label = ResolvePartnerLabel(partnerEntry)
    if firstEncounter and Addon.Announcements and Addon.Announcements.ShowAlert then
        Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_COOP_LINK_ACTIVE", label), false)
    end
    return label
end

local function SyncHostEncounter(quest, hostTag)
    local cleanChar = Addon.QuestRepository:NormalizeCharacterName(GetUnitName(hostTag))
    local firstEncounter = Addon.QuestRepository:MarkCoopCopyEncountered(quest.id, cleanChar)
    local hostLabel = ResolveHostLabel(quest)
    if firstEncounter and Addon.Announcements and Addon.Announcements.ShowAlert then
        Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_COOP_LINK_ACTIVE", hostLabel), false)
    end
    return hostLabel
end

function CoopTracker:GetInRangeCoopPositions(quest)
    local q = quest or Addon.QuestRepository:GetActiveQuest()
    if not self:HasActiveCoopSession(q) or not IsUnitGrouped("player") then
        return {}
    end

    local coopCfg = Addon.Constants.COOP or {}
    local maxDist = coopCfg.MAX_DISTANCE_UNITS or 6000
    local maxDistSq = maxDist * maxDist
    local pZone, pX, _, pZ = GetUnitWorldPosition("player")
    if not pZone or pZone == 0 or not pX or not pZ then
        return {}
    end

    local lookup = self:BuildGroupAccountLookup()
    local positions = {}

    if HasNonDetachedPartners(q) then
        for _, p in ipairs(q.coopPartners) do
            if type(p) == "table" and p.detached ~= true then
                local accKey = (p.accountName or ""):lower()
                local unitTag = lookup[accKey]
                if unitTag and IsUnitOnline(unitTag) then
                    local ok, uZone, uX, uY, uZ = self:IsUnitWithinTether(unitTag, pZone, pX, pZ, maxDistSq)
                    if ok then
                        SyncPartnerEncounter(q, p, unitTag)
                        table.insert(positions, {
                            unitTag = unitTag,
                            zoneId = uZone,
                            worldX = uX,
                            worldY = uY,
                            worldZ = uZ,
                        })
                    end
                end
            end
        end
    elseif IsActivePartnerCopy(q) then
        local hostKey = q.sharedByAccount:lower()
        local hostTag = lookup[hostKey]
        if hostTag and IsUnitOnline(hostTag) then
            local hostOk, hZone, hX, _, hZ = self:IsUnitWithinTether(hostTag, pZone, pX, pZ, maxDistSq)
            if hostOk then
                SyncHostEncounter(q, hostTag)
                for _, unitTag in pairs(lookup) do
                    if IsUnitOnline(unitTag) then
                        local ok, uZone, uX, uY, uZ = self:IsUnitWithinTether(unitTag, pZone, pX, pZ, maxDistSq)
                        if not ok and hZone and hX and hZ then
                            ok, uZone, uX, uY, uZ = self:IsUnitWithinTether(unitTag, hZone, hX, hZ, maxDistSq)
                        end
                        if ok then
                            table.insert(positions, {
                                unitTag = unitTag,
                                zoneId = uZone,
                                worldX = uX,
                                worldY = uY,
                                worldZ = uZ,
                            })
                        end
                    end
                end
            end
        end
    end

    return positions
end

function CoopTracker:HasInRangeCoopMember(quest)
    local positions = self:GetInRangeCoopPositions(quest)
    return #positions > 0, positions
end

local function CheckTetherDeadline(tracker, activeQuest, trackKey, displayLabel, now, graceSeconds)
    tracker._outOfRangeLabels = tracker._outOfRangeLabels or {}
    tracker._outOfRangeLabels[trackKey] = displayLabel
    local since = tracker._outOfRangeSince[trackKey]
    if not since then
        tracker._outOfRangeSince[trackKey] = now
        if Addon.Announcements and Addon.Announcements.ShowAlert then
            Addon.Announcements:ShowAlert(
                Addon.Locale:Get("ALERT_COOP_TETHER_WARNING", displayLabel, graceSeconds),
                true
            )
        end
        return false
    end
    if (now - since) >= graceSeconds then
        tracker:ClearOutOfRangeState()
        local failReason = Addon.Locale:Get("ALERT_QUEST_FAILED_COOP_DISTANCE", displayLabel)
        Addon.QuestLifecycle:FinalizeFailedQuest(Addon.QuestRepository, activeQuest)
        if Addon.Announcements and Addon.Announcements.AnnounceQuestFailed then
            Addon.Announcements:AnnounceQuestFailed(activeQuest, nil, failReason)
        end
        return true
    end
    return false
end

function CoopTracker:OnUpdateTick()
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    if not self:HasActiveCoopSession(activeQuest) then
        self:UpdatePollingState()
        return false
    end

    if self._trackedQuestId ~= activeQuest.id then
        self._trackedQuestId = activeQuest.id
        self:ClearOutOfRangeState()
    end

    local coopCfg = Addon.Constants.COOP or {}
    local maxDist = coopCfg.MAX_DISTANCE_UNITS or 6000
    local maxDistSq = maxDist * maxDist
    local graceSeconds = coopCfg.GRACE_SECONDS or 15
    local now = GetTimeStamp() or 0
    local pZone, pX, _, pZ = GetUnitWorldPosition("player")
    local lookup = self:BuildGroupAccountLookup()

    if HasNonDetachedPartners(activeQuest) then
        for _, p in ipairs(activeQuest.coopPartners) do
            if type(p) == "table" and p.detached ~= true then
                local accKey = (p.accountName or ""):lower()
                local unitTag = lookup[accKey]
                local isOnlineInGroup = (unitTag ~= nil) and IsUnitOnline(unitTag)
                local inRange = isOnlineInGroup and self:IsUnitWithinTether(unitTag, pZone, pX, pZ, maxDistSq)

                if p.encountered ~= true then
                    if inRange then
                        SyncPartnerEncounter(activeQuest, p, unitTag)
                        self._outOfRangeSince[accKey] = nil
                        self._outOfRangeLabels[accKey] = nil
                    end
                else
                    local label = isOnlineInGroup and SyncPartnerEncounter(activeQuest, p, unitTag) or ResolvePartnerLabel(p)
                    if not isOnlineInGroup then
                        self._outOfRangeSince[accKey] = nil
                        self._outOfRangeLabels[accKey] = nil
                        if Addon.QuestRepository:DetachCoopPartner(activeQuest.id, p.accountName)
                            and Addon.Announcements and Addon.Announcements.ShowAlert then
                            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_COOP_PARTNER_DETACHED", label), false)
                        end
                    elseif inRange then
                        self._outOfRangeSince[accKey] = nil
                        self._outOfRangeLabels[accKey] = nil
                    else
                        if CheckTetherDeadline(self, activeQuest, accKey, label, now, graceSeconds) then
                            self:UpdatePollingState()
                            return true
                        end
                    end
                end
            end
        end
    elseif IsActivePartnerCopy(activeQuest) then
        local hostKey = activeQuest.sharedByAccount:lower()
        local hostTag = lookup[hostKey]
        local isOnlineInGroup = (hostTag ~= nil) and IsUnitOnline(hostTag)
        local inRange = isOnlineInGroup and self:IsUnitWithinTether(hostTag, pZone, pX, pZ, maxDistSq)

        if activeQuest.coopEncountered ~= true then
            if inRange then
                SyncHostEncounter(activeQuest, hostTag)
                self._outOfRangeSince[hostKey] = nil
                self._outOfRangeLabels[hostKey] = nil
            end
        else
            local hostLabel = isOnlineInGroup and SyncHostEncounter(activeQuest, hostTag) or ResolveHostLabel(activeQuest)
            if not isOnlineInGroup then
                self._outOfRangeSince[hostKey] = nil
                self._outOfRangeLabels[hostKey] = nil
                if Addon.QuestRepository:MarkCoopCopyDetached(activeQuest.id)
                    and Addon.Announcements and Addon.Announcements.ShowAlert then
                    Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_COOP_HOST_DETACHED", hostLabel), false)
                end
            elseif inRange then
                self._outOfRangeSince[hostKey] = nil
                self._outOfRangeLabels[hostKey] = nil
            else
                if CheckTetherDeadline(self, activeQuest, hostKey, hostLabel, now, graceSeconds) then
                    self:UpdatePollingState()
                    return true
                end
            end
        end
    end

    self:RefreshCountdownUi(now, graceSeconds)
    self:UpdatePollingState()
    return false
end
