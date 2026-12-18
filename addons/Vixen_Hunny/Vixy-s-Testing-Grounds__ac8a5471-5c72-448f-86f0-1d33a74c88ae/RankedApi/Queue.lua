-- RankedApi - Queue via the in-game Group Finder.
--
-- Join:  search Custom listings for "[Ranked] <mode>". If someone else is
--        hosting one, apply to it. Otherwise create our own listing
--        (auto-accept), and wait for an opponent to apply.
-- Match: when the opponent lands in our group (or we land in theirs),
--        we're matched. Our listing is removed. Duel them; the result is
--        recorded and submitted by Core.lua as usual.
-- Leave: remove our listing, or rescind our application.
--
-- Queue state lives in memory only (listings don't outlive the session anyway).

RankedApi = RankedApi or {}
local R = RankedApi

local EVENT_NS     = "RankedApi_Queue"
local TITLE_PREFIX = "[Ranked] "
local APPLY_NOTE   = "RankedApi"

local USER_TYPE_DRAFT   = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT
local USER_TYPE_CREATED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
local USER_TYPE_APPLIED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_APPLIED_TO_GROUP_LISTING

-- state = { mode, status, since, opponent, host }
-- status: "searching" | "creating" | "hosting" | "applied" | "matched"
local state = nil
local pendingSearchId = nil

local ladder = nil          -- { { name, wins, losses, isMe }, ... } sorted, or nil if never refreshed
local ladderUpdated = nil   -- timestamp of last rebuild
local ladderSearchId = nil

local STATUS_TEXT = {
    searching = "Searching",
    creating  = "Creating listing",
    hosting   = "Waiting for opponent",
    applied   = "Applied to listing",
    matched   = "Matched",
}

local function Msg(text) d("[Ranked API] " .. text) end
local function Changed() if R.OnRecordsChanged then R.OnRecordsChanged() end end

local function ListingTitle(mode) return TITLE_PREFIX .. R.GetQueueModeName(mode) end

-- Group Finder calls return GROUP_FINDER_ACTION_RESULT_* values.
local function IsSuccess(result)
    if GROUP_FINDER_ACTION_RESULT_SUCCESS == nil then return true end
    return result == GROUP_FINDER_ACTION_RESULT_SUCCESS
end

local function HasOwnListing() return HasGroupListingForUserType(USER_TYPE_CREATED) end
local function HasApplication() return HasGroupListingForUserType(USER_TYPE_APPLIED) end

function R.GetQueue() return state end
function R.GetQueueStatusText(q) return q and STATUS_TEXT[q.status] or "Not queued" end

---------------------------------------------------------------------------
-- Steps
---------------------------------------------------------------------------
local function CreateListing()
    local ut = USER_TYPE_DRAFT
    SetGroupFinderUserTypeGroupListingCategory(ut, GROUP_FINDER_CATEGORY_CUSTOM)
    UpdateGroupFinderUserTypeGroupListingOptions(ut)
    SetGroupFinderUserTypeGroupListingTitle(ut, ListingTitle(state.mode))
    -- The record in the description feeds other players' in-game ladder.
    local wins, losses = R.GetTotals()
    SetGroupFinderUserTypeGroupListingDescription(ut, string.format(
        "RankedApi %s W%d L%d. First to join is your opponent.", state.mode, wins, losses))
    SetGroupFinderUserTypeGroupListingGroupSize(ut, GetGroupFinderUserTypeGroupSizeIterationBegin(ut))
    SetGroupFinderUserTypeGroupListingAutoAcceptRequests(ut, true)
    state.status = "creating"
    RequestCreateGroupListing()
    Changed()
end

local function StartSearch()
    ladderSearchId = nil -- a queue search takes over; it refreshes the ladder too
    SetGroupFinderFilterCategory(GROUP_FINDER_CATEGORY_CUSTOM)
    local searchId = RequestGroupFinderSearch()
    if not searchId then
        Msg("Group Finder search is on cooldown. Try again in a moment.")
        state = nil
        Changed()
        return
    end
    pendingSearchId = searchId
    state.status = "searching"
    Changed()
end

local function SetMatched(opponent)
    state.status = "matched"
    state.opponent = opponent
    if HasOwnListing() then RequestRemoveGroupListing() end
    Msg(string.format("Matched with %s! Challenge them to a duel.", opponent or "?"))
    Changed()
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------
function R.JoinQueue(mode)
    if state and state.mode == mode then
        Msg("Already queued for " .. R.GetQueueModeName(mode) .. ".")
        return
    end
    if state then R.LeaveQueue() end
    if IsUnitGrouped("player") then
        Msg("Leave your group first; the queue matches you by grouping with your opponent.")
        return
    end
    if HasOwnListing() or HasApplication() then
        Msg("You already have a Group Finder listing or application. Remove it first.")
        return
    end
    state = { mode = mode, since = GetTimeStamp() }
    Msg("Searching Group Finder for " .. R.GetQueueModeName(mode) .. "...")
    StartSearch()
end

function R.LeaveQueue()
    if not state then
        Msg("You are not in a queue.")
        return
    end
    if HasOwnListing() then
        RequestRemoveGroupListing()
    elseif HasApplication() then
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_RESCIND)
    end
    Msg("Left the " .. R.GetQueueModeName(state.mode) .. " queue.")
    state = nil
    pendingSearchId = nil
    Changed()
end

-- Called by Core when a duel finishes: the match is over.
function R.OnQueueDuelFinished()
    if state and state.status == "matched" then
        state = nil
        Changed()
    end
end

---------------------------------------------------------------------------
-- Ladder: built from Group Finder results. Every ranked listing advertises
-- its host's record ("W12 L4" in the description). Self-reported, and only
-- players currently hosting a ranked listing show up. You are always included.
---------------------------------------------------------------------------
function R.GetLadder() return ladder, ladderUpdated end

local function WinRate(e)
    local games = e.wins + e.losses
    return games > 0 and e.wins / games or 0
end

local function BuildLadderFromResults()
    local me = GetDisplayName()
    local byName = {}
    for i = 1, GetGroupFinderSearchNumListings() do
        local title = GetGroupFinderSearchListingTitleByIndex(i) or ""
        if title:sub(1, #TITLE_PREFIX) == TITLE_PREFIX then
            local desc = GetGroupFinderSearchListingDescriptionByIndex(i) or ""
            local w, l = desc:match("W(%d+) L(%d+)")
            local name = GetGroupFinderSearchListingLeaderDisplayNameByIndex(i)
            if w and name and name ~= "" and name ~= me then
                byName[name] = { name = name, wins = tonumber(w), losses = tonumber(l) }
            end
        end
    end
    local myWins, myLosses = R.GetTotals()
    byName[me] = { name = me, wins = myWins, losses = myLosses, isMe = true }

    local list = {}
    for _, e in pairs(byName) do list[#list + 1] = e end
    table.sort(list, function(a, b)
        if a.wins ~= b.wins then return a.wins > b.wins end
        local ra, rb = WinRate(a), WinRate(b)
        if ra ~= rb then return ra > rb end
        return a.name < b.name
    end)
    ladder = list
    ladderUpdated = GetTimeStamp()
    Changed()
end

function R.RefreshLadder()
    if pendingSearchId or ladderSearchId then
        Msg("A Group Finder search is already running.")
        return
    end
    SetGroupFinderFilterCategory(GROUP_FINDER_CATEGORY_CUSTOM)
    local searchId = RequestGroupFinderSearch()
    if not searchId then
        Msg("Group Finder search is on cooldown. Try again in a moment.")
        return
    end
    ladderSearchId = searchId
    Msg("Refreshing ladder...")
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local function OnSearchComplete(_, _result, searchId)
    -- Any search we started (queue or ladder) refreshes the ladder.
    if searchId == ladderSearchId or searchId == pendingSearchId then
        BuildLadderFromResults()
    end
    if searchId == ladderSearchId then
        ladderSearchId = nil
        return
    end
    if not state or state.status ~= "searching" or searchId ~= pendingSearchId then return end
    pendingSearchId = nil

    local me = GetDisplayName()
    local title = ListingTitle(state.mode)
    for i = 1, GetGroupFinderSearchNumListings() do
        local leader = GetGroupFinderSearchListingLeaderDisplayNameByIndex(i)
        if GetGroupFinderSearchListingTitleByIndex(i) == title and leader ~= me then
            local result = RequestApplyToGroupListing(i, APPLY_NOTE)
            if IsSuccess(result) then
                state.status = "applied"
                state.host = leader
                Msg("Found " .. leader .. "'s listing. Applied.")
                Changed()
                return
            end
        end
    end
    -- Nobody hosting: host it ourselves.
    CreateListing()
end

local function OnCreateResult(_, result)
    if not state or state.status ~= "creating" then return end
    if IsSuccess(result) then
        state.status = "hosting"
        Msg("Listed in Group Finder. Waiting for an opponent...")
    else
        Msg("Could not create the Group Finder listing (result " .. tostring(result) .. ").")
        state = nil
    end
    Changed()
end

local function OnApplicationRemoved()
    if state and state.status == "applied" and not HasApplication() and not IsUnitGrouped("player") then
        Msg("Your application ended. Join the queue again to retry.")
        state = nil
        Changed()
    end
end

-- EVENT_GROUP_MEMBER_JOINED(eventCode, memberCharacterName, memberDisplayName, isLocalPlayer)
local function OnGroupMemberJoined(_, _charName, displayName, isLocalPlayer)
    if not state then return end
    if state.status == "hosting" and not isLocalPlayer then
        SetMatched(displayName)
    elseif state.status == "applied" and isLocalPlayer then
        local leader = GetUnitDisplayName(GetGroupLeaderUnitTag())
        SetMatched((leader and leader ~= "") and leader or state.host)
    end
end

function R.InitializeQueue()
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_GROUP_FINDER_SEARCH_COMPLETE, OnSearchComplete)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT, OnCreateResult)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_APPLICATION, OnApplicationRemoved)
    EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_GROUP_MEMBER_JOINED, OnGroupMemberJoined)
end
