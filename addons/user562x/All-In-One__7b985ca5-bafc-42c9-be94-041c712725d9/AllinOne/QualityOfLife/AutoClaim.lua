local ME = AllinOne
local QoL = ME.QualityOfLife
local Shared = QoL.share

--------------------------------------------------
-- Config
--------------------------------------------------
QoL.claimChoices = {
    { name = "Tome Points",     value = "tome"      },
    { name = "Golden Pursuits", value = "golden"    },
    { name = "PvP Veterancy",   value = "veterancy" },
}

local CLAIM_KEYS = { tome = "qolClaimTome", golden = "qolClaimGolden", veterancy = "qolClaimVeterancy" }

Shared.CLAIM_EVENTS = {
    "EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED",
    "EVENT_TIMED_ACTIVITIES_UPDATED",
    "EVENT_TIMED_ACTIVITY_SYSTEM_STATUS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_ACTIVITY_PROGRESS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_CAMPAIGNS_UPDATED",
    "EVENT_PROMOTIONAL_EVENTS_REWARDS_CLAIMED",
    "EVENT_REWARD_TRACK_PROGRESS_GAINED",
    "EVENT_REWARD_TRACK_UPDATE_RECEIVED",
}

--------------------------------------------------
-- Auto Claim
--------------------------------------------------
local ClaimSoon

local function Claim(key, waitMs, confirm, text, name, ...)
    local now = GetFrameTimeMilliseconds()
    local untilMs = Shared.claimWait[key]
    if untilMs and now < untilMs then return false end
    Shared.claimWait[key] = now + waitMs
    if not ME:CallGame(name, ...) then return false end
    zo_callLater(function()
        if confirm() then ME:Chat(ME:ChatPrefix(Shared.CLAIM_FEATURE) .. text) end
    end, Shared.CLAIM_CHECK_MS)
    return true
end

local function IsClaimed(flags)
    return ZO_FlagHelpers.MaskHasFlag(flags or 0, PROMOTIONAL_EVENTS_REWARD_FLAG_CLAIMED)
end

local function CleanName(name)
    if type(name) ~= "string" or name == "" then return nil end
    return zo_strformat("<<1>>", name)
end

local function OffersChoice(rewardId, depth)
    if type(rewardId) ~= "number" or rewardId == 0 or not GetRewardType then return false end
    local rewardType = GetRewardType(rewardId)
    if rewardType == REWARD_ENTRY_TYPE_CHOICE then return true end
    depth = depth or 0
    if rewardType == REWARD_ENTRY_TYPE_REWARD_LIST and depth < 3 and GetNumRewardListEntries then
        for i = 1, GetNumRewardListEntries(rewardId) do
            if OffersChoice(GetRewardListEntryInfo(rewardId, i), depth + 1) then return true end
        end
    end
    return false
end

local function Ready(threshold, progress, flags, rewardId)
    if type(rewardId) ~= "number" or rewardId == 0 then return false end
    if (threshold or 0) <= 0 or (progress or 0) < threshold then return false end
    if IsClaimed(flags) then return false end
    return not OffersChoice(rewardId)
end

local function ClearTomeBanner()
    local csa = CENTER_SCREEN_ANNOUNCE
    local bannerType = rawget(_G, "CENTER_SCREEN_ANNOUNCE_TYPE_TIMED_ACTIVITY_COMPLETED")
    if csa and csa.ClearActiveLinesByType and bannerType then
        pcall(csa.ClearActiveLinesByType, csa, bannerType)
    end
end

local function TomeIndex(id)
    if not GetTimedActivityId then return id end
    for index = 1, GetNumTimedActivities() do
        if GetTimedActivityId(index) == id then return index end
    end
    return nil
end

local function CanClaimTome(index)
    if GetTimedActivityCurrencyRewardInfo(index) ~= CURT_TOME_POINTS then return false end
    local total = GetTimedActivityTotalNumTimesClaimable(index) or 0
    if total > 0 and (GetTimedActivityNumTimesClaimed(index) or 0) >= total then return false end
    local maxProgress = GetTimedActivityMaxProgress(index) or 0
    return maxProgress > 0 and (GetTimedActivityProgress(index) or 0) >= maxProgress
end

local function ClaimTomePoints()
    if not (IsTimedActivitySystemAvailable and IsTimedActivitySystemAvailable()) or not CURT_TOME_POINTS then return end
    for index = 1, GetNumTimedActivities() do
        if CanClaimTome(index) then
            local id = GetTimedActivityId and GetTimedActivityId(index) or index
            local claimed = GetTimedActivityNumTimesClaimed(index) or 0
            local total = GetTimedActivityTotalNumTimesClaimable(index) or 0
            local count = total > 1 and (" (" .. (claimed + 1) .. "/" .. total .. ")") or ""
            local text = Shared.CurrencyIcon(CURT_TOME_POINTS)
                .. (CleanName(GetTimedActivityName(index)) or "Tamriel Tomes activity") .. count .. "."
            local fired = Claim("tome" .. tostring(id), Shared.CLAIM_WAIT_MS, function()
                local now = TomeIndex(id)
                local done = now ~= nil and (GetTimedActivityNumTimesClaimed(now) or 0) > claimed
                if done then
                    ClearTomeBanner()
                    ClaimSoon()
                end
                return done
            end, text, "ClaimTimedActivityReward", index)
            if fired then return end
        end
    end
end

local function ClaimCampaign(campaignKey)
    if not ShouldPromotionalEventCampaignBeVisible(campaignKey) then return end
    local name = Id64ToString and Id64ToString(campaignKey) or tostring(campaignKey)

    for activityIndex = 1, GetNumPromotionalEventCampaignActivities(campaignKey) do
        local _, activityName, _, threshold, rewardId = GetPromotionalEventCampaignActivityInfo(campaignKey, activityIndex)
        local progress, flags = GetPromotionalEventCampaignActivityProgress(campaignKey, activityIndex)
        if Ready(threshold, progress, flags, rewardId) then
            local text = ME:Icon(Shared.GOLDEN_ICON) .. (CleanName(activityName) or "Golden Pursuits activity") .. "."
            Claim(name .. "a" .. activityIndex, Shared.CLAIM_WAIT_MS, function()
                local _, nowFlags = GetPromotionalEventCampaignActivityProgress(campaignKey, activityIndex)
                return IsClaimed(nowFlags)
            end, text, "TryClaimPromotionalEventActivityReward", campaignKey, activityIndex)
        end
    end

    local completed, capstoneFlags = GetPromotionalEventCampaignProgress(campaignKey)
    for milestoneIndex = 1, GetNumPromotionalEventCampaignMilestoneRewards(campaignKey) do
        local threshold, rewardId = GetPromotionalEventCampaignMilestoneInfo(campaignKey, milestoneIndex)
        local flags = GetPromotionalEventCampaignMilestoneRewardFlags(campaignKey, milestoneIndex)
        if Ready(threshold, completed, flags, rewardId) then
            Claim(name .. "m" .. milestoneIndex, Shared.CLAIM_WAIT_MS, function()
                return IsClaimed(GetPromotionalEventCampaignMilestoneRewardFlags(campaignKey, milestoneIndex))
            end, ME:Icon(Shared.GOLDEN_ICON) .. "Milestone.", "TryClaimPromotionalEventMilestoneReward", campaignKey, milestoneIndex)
        end
    end

    local _, _, _, threshold, rewardId = GetPromotionalEventCampaignInfo(campaignKey)
    if Ready(threshold, completed, capstoneFlags, rewardId) then
        Claim(name .. "c", Shared.CLAIM_WAIT_MS, function()
            local _, nowFlags = GetPromotionalEventCampaignProgress(campaignKey)
            return IsClaimed(nowFlags)
        end, ME:Icon(Shared.GOLDEN_ICON) .. "Final reward.", "TryClaimPromotionalEventCapstoneReward", campaignKey)
    end
end

local function ClaimGoldenPursuits()
    if not GetNumActivePromotionalEventCampaigns then return end
    if IsPromotionalEventSystemLocked and IsPromotionalEventSystemLocked() then return end
    for campaignIndex = 1, GetNumActivePromotionalEventCampaigns() do
        ClaimCampaign(GetActivePromotionalEventCampaignKey(campaignIndex))
    end
end

local function VeterancyMark(trackType, trackId, trackIndex)
    local tier = 0
    if GetInfoForRewardTrack then
        local _, currentTier = GetInfoForRewardTrack(trackType, trackIndex)
        tier = currentTier or 0
    end
    return tostring(trackId) .. ":" .. tostring(tier)
end

local function ClaimVeterancy()
    if not (IsVeterancySeasonActive and IsVeterancySeasonActive()) or not REWARD_TRACK_TYPE_AVA_VETERANCY then return end
    local trackType = REWARD_TRACK_TYPE_AVA_VETERANCY
    local trackId = GetActiveReferenceTrackIdsForRewardTrackType(trackType)
    if not trackId or trackId == 0 then return end
    local trackIndex = GetReferenceTrackIndex(trackType, trackId)
    if not trackIndex then return end
    if not HasUnclaimedRewardTrackRewards(trackType, trackIndex) then
        Shared.vetBlocked = nil
        return
    end
    if Shared.vetBlocked == VeterancyMark(trackType, trackId, trackIndex) then return end
    Claim("veterancy", Shared.REWARD_WAIT_MS, function()
        local done = not HasUnclaimedRewardTrackRewards(trackType, trackIndex)
        if done then
            Shared.vetBlocked = nil
        else
            Shared.vetBlocked = VeterancyMark(trackType, trackId, trackIndex)
        end
        return done
    end, ME:Icon(Shared.VETERAN_ICON) .. "PvP Veterancy rewards.", "ClaimAllRewardTrackRewards", trackType, trackIndex)
end

function QoL:ClaimAll()
    EVENT_MANAGER:UnregisterForUpdate(Shared.CLAIM_SOON)
    if not Shared.active then return end
    local sv = Shared.SV()
    if sv.qolClaimTome then pcall(ClaimTomePoints) end
    if sv.qolClaimGolden then pcall(ClaimGoldenPursuits) end
    if sv.qolClaimVeterancy then pcall(ClaimVeterancy) end
end

ClaimSoon = function()
    EVENT_MANAGER:UnregisterForUpdate(Shared.CLAIM_SOON)
    EVENT_MANAGER:RegisterForUpdate(Shared.CLAIM_SOON, Shared.CLAIM_DELAY_MS, function() QoL:ClaimAll() end)
end

function QoL:WatchClaims(on)
    if on and not Shared.claimWatch then
        for i = 1, #Shared.CLAIM_EVENTS do
            local event = rawget(_G, Shared.CLAIM_EVENTS[i])
            if event then EVENT_MANAGER:RegisterForEvent(Shared.CLAIM_NAME .. i, event, ClaimSoon) end
        end
        Shared.claimWatch = true
    elseif not on and Shared.claimWatch then
        for i = 1, #Shared.CLAIM_EVENTS do
            local event = rawget(_G, Shared.CLAIM_EVENTS[i])
            if event then EVENT_MANAGER:UnregisterForEvent(Shared.CLAIM_NAME .. i, event) end
        end
        EVENT_MANAGER:UnregisterForUpdate(Shared.CLAIM_SOON)
        Shared.claimWatch = false
    end
    if on then ClaimSoon() end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function QoL:ClaimOptions()
    return {
        {
            type    = "checklist",
            name    = "Rewards",
            choices = self.claimChoices,
            default = Shared.ChecklistDefault(self.claimChoices, CLAIM_KEYS),
            details = function()
                return "Claims these rewards for you as soon as they're ready:\n" .. ME:Bullets({
                       ME:GameIcon("tomes") .. "Tome Points: finished Tamriel Tomes activities",
                       ME:GameIcon("golden") .. "Golden Pursuits: finished activities, milestones and the final reward",
                       ME:GameIcon("veteran") .. "PvP Veterancy: your veterancy rank rewards",
                   }) .. "\n\nGolden Pursuits rewards where you pick an item are left for you. If a PvP Veterancy claim fails, it tries again at your next rank.\n\n"
                   .. ME:DefaultTip("None")
            end,
            getFunc = function() return Shared.ChecklistGet(QoL.claimChoices, CLAIM_KEYS) end,
            setFunc = function(values)
                Shared.ChecklistSet(values, CLAIM_KEYS)
                Shared.vetBlocked = nil
                QoL:Refresh()
            end,
        },
    }
end
