--[[
    Arena - Matchmaker

    Uses the game's Group Finder as a global lobby:
      * Search the Custom category for 2-player listings with "Arena" in the title.
        Listings whose description carries an Arena tag are Arena lobbies.
      * Seek: apply to the best lobby (closest rating in Ranked), sending our own tag
        as the application note.
      * Host: if nobody suitable is waiting, open our own 2-player listing and approve
        the best Arena applicant.
      * Two hosts that see each other merge: the one who queued later removes its
        listing and applies to the older one, so two players can't wait on each other.

    The Group Finder's filters and search results are shared with the game's own Group
    Finder window. We save the player's filters before each search and restore them
    afterwards, and hand the window fresh results of its own the next time it opens.
]]

local A = ArenaAddon
local MM = {}
A.MM = MM

local EM = EVENT_MANAGER
local NS = "ArenaAddon_MM"

local IDLE, SEARCHING, APPLYING, HOSTING = "idle", "searching", "applying", "hosting"
MM.IDLE, MM.SEARCHING, MM.APPLYING, MM.HOSTING = IDLE, SEARCHING, APPLYING, HOSTING

local SEEK_SEARCH_INTERVAL = 8      -- seconds between searches while looking for a host
local HOST_SEARCH_INTERVAL = 20     -- while hosting: look for older hosts to merge with
local BROWSE_SEARCH_INTERVAL = 30   -- refresh the lobby list while the Arena page is open
local SEARCH_TIMEOUT = 15
local APPLY_TIMEOUT = 30            -- give up on a host that doesn't answer
local APPLICATION_GONE_GRACE = 6    -- our application vanished: wait this long for the group to form
local APPROVE_TIMEOUT = 25          -- the approved player never joined
local CREATE_TIMEOUT = 20
local MAX_CREATE_FAILURES = 3
local TRIED_COOLDOWN = 120          -- don't apply to the same host again for a while
local RECENT_WINDOW = 120           -- a group with someone we matched this recently is an Arena match
local QUEUE_RESUME_WINDOW = 300     -- after a reload, resume a queue saved this recently

local CREATED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
local APPLIED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_APPLIED_TO_GROUP_LISTING
local DRAFT = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT
local SUCCESS = GROUP_FINDER_ACTION_RESULT_SUCCESS

MM.state = IDLE
MM.mode = nil
MM.queuedAt = 0          -- unix time, sent in our tag; decides which of two hosts is older
MM.queueStarted = 0      -- client seconds, for the queue timer and the rating window
MM.lobby = {}            -- Arena lobbies from the latest search
MM.lobbyTime = 0
MM.lastSearch = -1000
MM.tried = {}            -- [@name] = client seconds when we gave up on that host
MM.recent = {}           -- [@name] = { info, role, at } for players we applied to / approved
MM.createFailures = 0

local function Now()
    return GetGameTimeMilliseconds() / 1000
end

-- Group Finder results that mean "stop trying" rather than "try someone else".
local FATAL = {}
for _, name in ipairs({
    "GROUP_FINDER_ACTION_RESULT_FAILED_ACCOUNT_TYPE_BLOCKS_APPLICATION",
    "GROUP_FINDER_ACTION_RESULT_FAILED_ACCOUNT_TYPE_BLOCKS_CREATION",
    "GROUP_FINDER_ACTION_RESULT_FAILED_NOT_ENABLED",
    "GROUP_FINDER_ACTION_RESULT_FAILED_DISABLED_IN_ZONE",
    "GROUP_FINDER_ACTION_RESULT_FAILED_QUEUED",
    "GROUP_FINDER_ACTION_RESULT_FAILED_PLATFORM_RESTRICTIONS",
    "GROUP_FINDER_ACTION_RESULT_FAILED_SOLO_REQUIREMENT",
}) do
    local value = _G[name]
    if value ~= nil then
        FATAL[value] = true
    end
end

function MM.ResultText(result)
    if result == nil then
        return "unknown error"
    end
    local text = GetString("SI_GROUPFINDERACTIONRESULT", result)
    if not text or text == "" then
        text = "error " .. tostring(result)
    end
    return text
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

function MM.SetState(state)
    if MM.state == state then
        return
    end
    A.Debug("Queue: " .. MM.state .. " -> " .. state)
    MM.state = state
    A.UI.OnQueueChanged()
end

function MM.IsQueued()
    return MM.state ~= IDLE
end

function MM.QueueTime()
    if MM.state == IDLE then
        return 0
    end
    return Now() - MM.queueStarted
end

-- Ranked: allowed rating gap, widening the longer we wait. Unranked: nil (anyone).
function MM.RatingWindow()
    if MM.mode ~= A.MODE_RANKED then
        return nil
    end
    return math.min(200 + 100 * math.floor(MM.QueueTime() / 30), 1000)
end

function MM.CountLobbies(mode)
    local count = 0
    for _, listing in ipairs(MM.lobby) do
        if not listing.isMine and (mode == nil or listing.mode == mode) then
            count = count + 1
        end
    end
    return count
end

function MM.StatusText()
    if MM.state == SEARCHING then
        return MM.pendingSwitch and "Joining an older lobby..." or "Looking for an opponent..."
    elseif MM.state == APPLYING then
        return "Joining " .. ((MM.apply and MM.apply.displayName) or "a lobby") .. "..."
    elseif MM.state == HOSTING then
        if MM.approved then
            return MM.approved.displayName .. " is joining..."
        end
        return MM.hostConfirmed and "Waiting for a challenger..." or "Opening your lobby..."
    end
    return "Not in queue"
end

function MM.DetailText()
    local parts = {}
    local window = MM.RatingWindow()
    if window then
        parts[#parts + 1] = string.format("Rating %d, matching \194\177%d", A.sv.rating, window)
    else
        parts[#parts + 1] = "Any opponent"
    end
    local lobbies = MM.CountLobbies(MM.mode)
    parts[#parts + 1] = string.format("%d other lobb%s open", lobbies, lobbies == 1 and "y" or "ies")
    return table.concat(parts, "  \194\183  ")
end

---------------------------------------------------------------------------
-- Queue checks
---------------------------------------------------------------------------

function MM.CanQueueHere()
    if IsPlayerInAvAWorld() then
        return false, "Arena can't be used in Cyrodiil or the Imperial City."
    elseif IsActiveWorldBattleground() then
        return false, "Arena can't be used inside a battleground."
    elseif GetCurrentZoneHouseId() ~= 0 then
        return false, "Leave your house first: duels aren't allowed in houses."
    elseif IsUnitInDungeon("player") then
        return false, "Leave the dungeon first: queue from an overland zone."
    end
    return true
end

function MM.CanQueue()
    local ok, why = MM.CanQueueHere()
    if not ok then
        return false, why
    end
    if GetGroupSize() > 0 then
        return false, "Leave your group first: Arena matches are 1v1."
    end
    local status = GetActivityFinderStatus()
    if status == ACTIVITY_FINDER_STATUS_QUEUED or status == ACTIVITY_FINDER_STATUS_READY_CHECK then
        return false, "Leave the Activity Finder queue first."
    end
    if HasGroupListingForUserType(CREATED) and not MM.OwnsArenaListing() then
        return false, "Remove your Group Finder listing first."
    end
    if HasGroupListingForUserType(APPLIED) then
        return false, "Withdraw your Group Finder application first."
    end
    local reason = GetGroupFinderStatusReason()
    if FATAL[reason] then
        return false, MM.ResultText(reason)
    end
    if GetDuelInfo() ~= DUEL_STATE_IDLE then
        return false, "Finish your current duel first."
    end
    return true
end

function MM.OwnsArenaListing()
    if not HasGroupListingForUserType(CREATED) then
        return false
    end
    return A.Protocol.Decode(GetGroupFinderUserTypeGroupListingDescription(CREATED)) ~= nil
end

---------------------------------------------------------------------------
-- Start / stop
---------------------------------------------------------------------------

local function ResetQueueData()
    MM.mode = nil
    MM.apply = nil
    MM.approved = nil
    MM.pendingSwitch = nil
    MM.hostConfirmed = false
    MM.searchWanted = nil
    MM.tried = {}
    MM.recent = {}
    MM.createFailures = 0
    A.sv.queue = nil
end

function MM.StartQueue(mode)
    if not A.MODES[mode] then
        return
    end
    if A.Match.IsActive() then
        A.Alert("Finish your current Arena match first.")
        return
    end
    if MM.state ~= IDLE then
        if MM.mode == mode then
            A.Print("You're already in the " .. A.ModeName(mode) .. " queue.")
            return
        end
        MM.StopQueue(nil, true)
    end
    local ok, why = MM.CanQueue()
    if not ok then
        A.Alert(why)
        return
    end

    ResetQueueData()
    MM.mode = mode
    MM.queuedAt = GetTimeStamp()
    MM.queueStarted = Now()
    A.sv.queue = { mode = mode, queuedAt = MM.queuedAt, at = MM.queuedAt }
    MM.SetState(SEARCHING)
    A.PlaySound(SOUNDS.LFG_SEARCH_STARTED)
    A.Print(string.format("Joined the %s queue (%s).", A.ModeName(mode), A.MODES[mode].format))
    if not MM.RequestSearch("queue") then
        MM.lastSearch = Now() - SEEK_SEARCH_INTERVAL + 2
    end
end

function MM.StopQueue(message, silent)
    if MM.state == IDLE then
        return
    end
    if MM.state == APPLYING and HasGroupListingForUserType(APPLIED) then
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_RESCIND)
    end
    if MM.creating then
        MM.cancelCreate = true          -- the listing is still being created; remove it when it arrives
    elseif MM.OwnsArenaListing() then
        MM.removingOwn = true
        RequestRemoveGroupListing()
    end
    ResetQueueData()
    MM.SetState(IDLE)
    if not silent then
        A.Print(message or "You left the Arena queue.")
    end
end

---------------------------------------------------------------------------
-- Searching (shares filters with the game's Group Finder window)
---------------------------------------------------------------------------

local function SaveFilters()
    local ok, saved = pcall(function()
        local f = {
            category = GetGroupFinderFilterCategory(),
            search = GetGroupFinderGroupFilterSearchString(),
            sizes = GetGroupFinderFilterGroupSizes(),
            playstyles = GetGroupFinderFilterPlaystyles(),
            champion = DoesGroupFinderFilterRequireChampion(),
            voip = DoesGroupFinderFilterRequireVOIP(),
            inviteCode = DoesGroupFinderFilterRequireInviteCode(),
            autoAccept = DoesGroupFinderFilterAutoAcceptRequests(),
            enforceRoles = DoesGroupFinderFilterRequireEnforceRoles(),
            championPoints = GetGroupFinderFilterChampionPoints(),
            primary = {},
            secondary = {},
        }
        f.numPrimary = GetGroupFinderFilterNumPrimaryOptions()
        for i = 1, f.numPrimary do
            local _, isSet = GetGroupFinderFilterPrimaryOptionByIndex(i)
            f.primary[i] = isSet and true or false
        end
        f.numSecondary = GetGroupFinderFilterNumSecondaryOptions()
        for i = 1, f.numSecondary do
            local _, isSet = GetGroupFinderFilterSecondaryOptionByIndex(i)
            f.secondary[i] = isSet and true or false
        end
        return f
    end)
    if ok then
        return saved
    end
    A.Debug("Couldn't read the Group Finder filters: " .. tostring(saved))
    return nil
end

local function RestoreOptions(count, saved, getter, setter)
    -- Turn the saved selections on first (single-choice options swap by themselves), then clear the rest.
    for pass = 1, 2 do
        local wanted = (pass == 1)
        for i = 1, count do
            if saved[i] == wanted then
                local _, isSet = getter(i)
                if (isSet and true or false) ~= wanted then
                    setter(i, wanted)
                end
            end
        end
    end
end

local function RestoreFilters(f)
    local ok, err = pcall(function()
        ResetGroupFinderFilterOptionsToDefault()
        if not f then
            return
        end
        SetGroupFinderFilterCategory(f.category)
        if f.numPrimary == GetGroupFinderFilterNumPrimaryOptions() then
            RestoreOptions(f.numPrimary, f.primary, GetGroupFinderFilterPrimaryOptionByIndex, SetGroupFinderFilterPrimaryOptionByIndex)
        end
        if f.numSecondary == GetGroupFinderFilterNumSecondaryOptions() then
            RestoreOptions(f.numSecondary, f.secondary, GetGroupFinderFilterSecondaryOptionByIndex, SetGroupFinderFilterSecondaryOptionByIndex)
        end
        SetGroupFinderGroupFilterSearchString(f.search or "")
        SetGroupFinderFilterGroupSizeFlags(f.sizes)
        SetGroupFinderFilterPlaystyleFlags(f.playstyles)
        SetGroupFinderFilterRequiresChampion(f.champion)
        SetGroupFinderFilterRequiresVOIP(f.voip)
        SetGroupFinderFilterRequiresInviteCode(f.inviteCode)
        SetGroupFinderFilterAutoAcceptRequests(f.autoAccept)
        SetGroupFinderFilterEnforceRoles(f.enforceRoles)
        SetGroupFinderFilterChampionPoints(f.championPoints)
    end)
    if not ok then
        A.Debug("Couldn't restore the Group Finder filters: " .. tostring(err))
    end
end

function MM.IsGroupFinderWindowShowing()
    return GROUP_FINDER_KEYBOARD_FRAGMENT ~= nil and GROUP_FINDER_KEYBOARD_FRAGMENT:IsShowing()
end

local function RefreshGroupFinderWindow()
    if GROUP_FINDER_SEARCH_MANAGER then
        GROUP_FINDER_SEARCH_MANAGER:ExecuteSearch()
    end
end

-- Our search replaced the shared results: give the Group Finder window its own back.
local function HandBackSharedResults()
    if MM.IsGroupFinderWindowShowing() then
        MM.resultsBorrowed = false
        zo_callLater(RefreshGroupFinderWindow, 100)
    else
        MM.resultsBorrowed = true
    end
end

function MM.RequestSearch(purpose)
    if MM.search then
        return false
    end
    if IsGroupFinderSearchOnCooldown() then
        MM.searchWanted = purpose or "retry"
        return false
    end
    local saved = SaveFilters()
    local ok, err = pcall(function()
        ResetGroupFinderFilterOptionsToDefault()
        SetGroupFinderFilterCategory(GROUP_FINDER_CATEGORY_CUSTOM)
        SetGroupFinderGroupFilterSearchString(A.SEARCH_STRING)
        SetGroupFinderFilterGroupSizeFlags(GROUP_FINDER_SIZE_SMALL)
    end)
    local searchId
    if ok then
        searchId = RequestGroupFinderSearch()
    else
        A.Debug("Couldn't set the Arena search filters: " .. tostring(err))
    end
    if not searchId then
        RestoreFilters(saved)
        MM.searchWanted = purpose or "retry"
        return false
    end
    MM.search = { id = searchId, saved = saved, purpose = purpose, started = Now() }
    MM.searchWanted = nil
    MM.lastSearch = Now()
    A.Debug("Searching the lobby (" .. tostring(purpose) .. ")")
    return true
end

function MM.ReadListings()
    local me = GetDisplayName()
    local list = {}
    for i = 1, GetGroupFinderSearchNumListings() do
        local info = A.Protocol.Decode(GetGroupFinderSearchListingDescriptionByIndex(i))
        if info then
            info.index = i
            info.displayName = GetGroupFinderSearchListingLeaderDisplayNameByIndex(i) or ""
            info.characterName = A.CleanName(GetGroupFinderSearchListingLeaderCharacterNameByIndex(i))
            info.joinable = GetGroupFinderSearchListingJoinabilityResult(i) == SUCCESS
            info.appliedTo = IsGroupFinderSearchListingActiveApplication(i)
            info.isMine = info.displayName == me
            list[#list + 1] = info
        end
    end
    table.sort(list, function(a, b)
        return a.queuedAt < b.queuedAt
    end)
    return list
end

-- Index of a host's Arena listing in the current search results.
function MM.FindListingIndex(displayName)
    for i = 1, GetGroupFinderSearchNumListings() do
        if GetGroupFinderSearchListingLeaderDisplayNameByIndex(i) == displayName
            and A.Protocol.Decode(GetGroupFinderSearchListingDescriptionByIndex(i)) then
            return i
        end
    end
    return nil
end

local function OnSearchComplete(_, result, searchId)
    local s = MM.search
    if not s or s.id ~= searchId then
        return
    end
    MM.search = nil
    local listings
    if result == SUCCESS then
        local ok, list = pcall(MM.ReadListings)
        if ok then
            listings = list
        else
            A.Debug("Couldn't read the lobby: " .. tostring(list))
        end
    else
        A.Debug("Lobby search failed: " .. MM.ResultText(result))
    end
    RestoreFilters(s.saved)

    if listings then
        MM.lobby = listings
        MM.lobbyTime = GetTimeStamp()
        A.Ladder.ObserveLobby(listings)
        MM.ConsiderListings(listings)   -- may apply right away, while the result indices are ours
        A.UI.OnLobbyUpdated()
    end
    HandBackSharedResults()
end

local function OnSearchCooldown(_, cooldownMs)
    if cooldownMs == 0 and MM.searchWanted then
        local purpose = MM.searchWanted
        MM.searchWanted = nil
        zo_callLater(function()
            MM.RequestSearch(purpose)
        end, 250)
    end
end

---------------------------------------------------------------------------
-- Picking an opponent
---------------------------------------------------------------------------

local function IsOlder(listing, myQueuedAt, myName)
    if listing.queuedAt ~= myQueuedAt then
        return listing.queuedAt < myQueuedAt
    end
    return A.ByteLess(listing.displayName, myName)    -- both hosts must reach the same answer
end

function MM.PickBestListing(listings)
    local me = GetDisplayName()
    local now = Now()
    local window = MM.RatingWindow()
    local myRating = A.sv.rating
    local best, bestScore
    for _, l in ipairs(listings) do
        local tried = MM.tried[l.displayName]
        local usable = l.mode == MM.mode
            and not l.isMine
            and not l.appliedTo
            and l.displayName ~= ""
            and not (tried and now - tried < TRIED_COOLDOWN)
            and not IsIgnored(l.displayName)
        local gap = math.abs(l.rating - myRating)
        if usable and window and gap > window then
            usable = false
        end
        if usable and MM.state == HOSTING and not IsOlder(l, MM.queuedAt, me) then
            usable = false      -- the newer host moves; we stay put
        end
        if usable then
            local score = window and gap or 0
            if not l.joinable then
                score = score + 100000   -- still worth a try, but only as a last resort
            end
            if not best or score < bestScore or (score == bestScore and l.queuedAt < best.queuedAt) then
                best, bestScore = l, score
            end
        end
    end
    return best
end

function MM.ConsiderListings(listings)
    if MM.pendingSwitch then
        return
    end
    if MM.state == SEARCHING then
        -- Try the best few lobbies; a failed application marks that host as tried.
        for _ = 1, 3 do
            local best = MM.PickBestListing(listings)
            if not best then
                break
            end
            if MM.ApplyTo(best) or MM.state ~= SEARCHING then
                return
            end
        end
        -- Nobody suitable is waiting: open our own lobby.
        MM.StartHosting()
    elseif MM.state == HOSTING and MM.hostConfirmed and not MM.approved then
        local best = MM.PickBestListing(listings)
        if best then
            MM.SwitchToOlderHost(best)
        end
    end
end

---------------------------------------------------------------------------
-- Seeking: apply to a host
---------------------------------------------------------------------------

function MM.ApplyTo(listing)
    local note = A.Protocol.MyTag(MM.mode, MM.queuedAt)
    local result = RequestApplyToGroupListing(listing.index, note)
    if result == SUCCESS then
        MM.apply = { displayName = listing.displayName, info = listing, at = Now() }
        MM.recent[listing.displayName] = { info = listing, role = "seeker", at = Now() }
        MM.SetState(APPLYING)
        A.Debug("Applied to " .. listing.displayName .. " (" .. listing.rating .. ")")
        return true
    end
    MM.tried[listing.displayName] = Now()
    A.Debug("Couldn't apply to " .. listing.displayName .. ": " .. MM.ResultText(result))
    if FATAL[result] then
        MM.StopQueue("Arena queue stopped: " .. MM.ResultText(result))
    end
    return false
end

function MM.GiveUpApplication(reason)
    if MM.state ~= APPLYING then
        return
    end
    local target = MM.apply and MM.apply.displayName
    if target then
        MM.tried[target] = Now()
    end
    if HasGroupListingForUserType(APPLIED) then
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_RESCIND)
    end
    A.Debug("Gave up on " .. tostring(target) .. " (" .. tostring(reason) .. ")")
    MM.apply = nil
    MM.SetState(SEARCHING)
    MM.lastSearch = Now() - SEEK_SEARCH_INTERVAL + 2     -- search again in a couple of seconds
end

local function OnApplyResult(_, result)
    if MM.state ~= APPLYING or result == SUCCESS then
        return
    end
    if FATAL[result] then
        MM.StopQueue("Arena queue stopped: " .. MM.ResultText(result))
    else
        MM.GiveUpApplication(MM.ResultText(result))
    end
end

-- Only failures arrive here (an approved applicant simply joins the group).
local function OnResolveResult(_, response)
    if MM.state == APPLYING then
        -- A rescind is always one we sent ourselves, possibly for an earlier application.
        if response ~= RESOLVE_GROUP_LISTING_APPLICATION_RESPONSE_RESCINDED then
            MM.GiveUpApplication("declined (" .. tostring(response) .. ")")
        end
    elseif MM.state == HOSTING and MM.approved then
        if response == RESOLVE_GROUP_LISTING_APPLICATION_RESPONSE_FAILED_ACCEPTED_APPLICATION_TIMED_OUT then
            A.Debug(MM.approved.displayName .. " couldn't be added to the group.")
            MM.tried[MM.approved.displayName] = Now()
            MM.approved = nil
        end
        MM.ProcessApplications()
    end
end

local function OnApplicationRemoved()
    if MM.state == APPLYING and MM.apply and not MM.apply.goneAt then
        MM.apply.goneAt = Now()
    elseif MM.state == HOSTING then
        MM.ProcessApplications()
    end
end

-- Fallback in case the game sends a normal group invite for an accepted application.
local function OnGroupInviteReceived(_, inviterCharacterName, inviterDisplayName)
    if MM.state == APPLYING and MM.apply and inviterDisplayName == MM.apply.displayName then
        A.Debug("Accepting the group invite from our Arena host.")
        AcceptGroupInvite()
    end
end

---------------------------------------------------------------------------
-- Hosting: our own listing
---------------------------------------------------------------------------

function MM.StartHosting()
    local tag = A.Protocol.MyTag(MM.mode, MM.queuedAt)
    local title = A.Protocol.PickTitle(MM.mode)
    local description = A.Protocol.Description(MM.mode, tag)
    local ok, err = pcall(function()
        UpdateGroupFinderUserTypeGroupListingOptions(DRAFT)
        SetGroupFinderUserTypeGroupListingCategory(DRAFT, GROUP_FINDER_CATEGORY_CUSTOM)
        SetGroupFinderUserTypeGroupListingGroupSize(DRAFT, GROUP_FINDER_SIZE_SMALL)
        SetGroupFinderUserTypeGroupListingTitle(DRAFT, title)
        SetGroupFinderUserTypeGroupListingDescription(DRAFT, description)
        SetGroupFinderUserTypeGroupListingPlaystyle(DRAFT, GROUP_FINDER_PLAYSTYLE_STANDARD)
        SetGroupFinderUserTypeGroupListingRequiresChampion(DRAFT, false)
        SetGroupFinderUserTypeGroupListingRequiresVOIP(DRAFT, false)
        SetGroupFinderUserTypeGroupListingRequiresInviteCode(DRAFT, false)
        SetGroupFinderUserTypeGroupListingAutoAcceptRequests(DRAFT, false)
        SetGroupFinderUserTypeGroupListingEnforceRoles(DRAFT, false)
    end)
    if not ok then
        MM.StopQueue("Couldn't prepare an Arena lobby: " .. tostring(err))
        return
    end
    MM.hostConfirmed = false
    MM.creating = Now()
    MM.cancelCreate = nil
    MM.SetState(HOSTING)
    A.Debug("Opening a lobby: " .. title)
    RequestCreateGroupListing()
end

local function OnCreateResult(_, result)
    if not MM.creating then
        return      -- not ours (the player made a listing in the Group Finder window)
    end
    MM.creating = nil
    local cancelled = MM.cancelCreate
    MM.cancelCreate = nil

    if result == SUCCESS then
        if cancelled or MM.state ~= HOSTING then
            MM.removingOwn = true
            RequestRemoveGroupListing()
            return
        end
        MM.hostConfirmed = true
        MM.hostSince = Now()
        MM.createFailures = 0
        MM.lastSearch = Now()
        A.Debug("Lobby is open.")
        A.UI.OnQueueChanged()
        MM.ProcessApplications()
        return
    end

    if cancelled or MM.state ~= HOSTING then
        return
    end
    MM.createFailures = MM.createFailures + 1
    if FATAL[result] or MM.createFailures >= MAX_CREATE_FAILURES then
        MM.StopQueue("Couldn't open an Arena lobby: " .. MM.ResultText(result))
    else
        A.Debug("Couldn't open a lobby (" .. MM.ResultText(result) .. "), trying again.")
        MM.SetState(SEARCHING)
        MM.lastSearch = Now()
    end
end

-- Approve the best Arena applicant; reject anyone who isn't an Arena player for this mode.
function MM.ProcessApplications()
    if MM.state ~= HOSTING or not MM.hostConfirmed then
        return
    end
    if MM.approved and Now() - MM.approved.at < APPROVE_TIMEOUT then
        return
    end
    MM.approved = nil

    local window = MM.RatingWindow()
    local myRating = A.sv.rating
    local reject = {}
    local best, bestGap
    local charId = GetNextGroupListingApplicationCharacterId(nil)
    local guard = 0
    while charId and guard < 50 do
        guard = guard + 1
        local displayName, characterName, classId = GetGroupListingApplicationInfoByCharacterId(charId)
        local info = A.Protocol.Decode(GetGroupListingApplicationNoteByCharacterId(charId))
        if not info or info.mode ~= MM.mode or IsIgnored(displayName) then
            reject[#reject + 1] = charId
        else
            info.charId = charId
            info.displayName = displayName
            info.characterName = A.CleanName(characterName)
            info.classId = classId
            A.Ladder.Observe(displayName, info, "lobby")
            local gap = math.abs(info.rating - myRating)
            if window and gap > window then
                reject[#reject + 1] = charId
            elseif not best or gap < bestGap then
                best, bestGap = info, gap
            end
        end
        charId = GetNextGroupListingApplicationCharacterId(charId)
    end

    for _, id in ipairs(reject) do
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_REJECT, id)
    end
    if best then
        A.Debug("Approving " .. best.displayName .. " (" .. best.rating .. ")")
        MM.approved = { displayName = best.displayName, info = best, at = Now() }
        MM.recent[best.displayName] = { info = best, role = "host", at = Now() }
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_APPROVE, best.charId)
        A.PlaySound(SOUNDS.GROUP_FINDER_APPLICATION_NOTIFICATION)
        A.UI.OnQueueChanged()
    end
end

local function OnApplicationsChanged()
    MM.ProcessApplications()
end

-- We're hosting but found an older host: close our lobby and join theirs.
function MM.SwitchToOlderHost(listing)
    A.Debug("Older lobby found (" .. listing.displayName .. "), joining it instead.")
    MM.pendingSwitch = listing
    MM.hostConfirmed = false
    MM.removingOwn = true
    MM.SetState(SEARCHING)
    RequestRemoveGroupListing()
end

local function OnRemoveListingResult(_, reason)
    local ours = MM.removingOwn
    MM.removingOwn = false

    if MM.pendingSwitch then
        local target = MM.pendingSwitch
        MM.pendingSwitch = nil
        if MM.state ~= SEARCHING then
            return
        end
        local index = MM.FindListingIndex(target.displayName)
        if index then
            target.index = index
            if MM.ApplyTo(target) then
                return
            end
        end
        MM.RequestSearch("switch")
        return
    end

    if ours or MM.state ~= HOSTING then
        return
    end
    MM.hostConfirmed = false
    if reason == REMOVE_GROUP_LISTING_REASON_REMOVED_BECAUSE_LISTING_FULLFILLED then
        return      -- the group filled up; the match starts when the opponent shows up in the group
    elseif reason == REMOVE_GROUP_LISTING_REASON_REMOVED_BY_QUEUE then
        MM.StopQueue("You joined another queue, so you left the Arena queue.")
    elseif reason == REMOVE_GROUP_LISTING_REASON_REMOVED_BECAUSE_DISABLED_IN_ZONE then
        MM.StopQueue("Group Finder is disabled here, so you left the Arena queue.")
    else
        A.Debug("Our lobby was removed (" .. tostring(reason) .. "), reopening.")
        MM.SetState(SEARCHING)
        MM.RequestSearch("relist")
    end
end

---------------------------------------------------------------------------
-- Group formed -> match
---------------------------------------------------------------------------

function MM.FindOtherMember()
    local me = GetDisplayName()
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then
            local name = GetUnitDisplayName(tag)
            if name and name ~= "" and name ~= me then
                return { unitTag = tag, displayName = name, characterName = A.CleanName(GetUnitName(tag)) }
            end
        end
    end
    return nil
end

function MM.CheckGroupFormed()
    if MM.state == IDLE then
        return
    end
    local size = GetGroupSize()
    if size == 0 then
        return
    end
    local other = MM.FindOtherMember()
    if not other then
        return      -- member data not ready yet; the tick tries again
    end
    local recent = MM.recent[other.displayName]
    if size == 2 and recent and Now() - recent.at < RECENT_WINDOW then
        MM.BeginMatch(recent.role, recent.info, other)
    elseif not recent then
        MM.StopQueue("You joined a group, so you left the Arena queue.")
    end
end

function MM.BeginMatch(role, info, other)
    local mode = MM.mode or info.mode
    A.Debug("Match formed as " .. role .. " vs " .. other.displayName)
    if HasGroupListingForUserType(CREATED) then
        MM.removingOwn = true
        RequestRemoveGroupListing()
    end
    local myQueuedAt = MM.queuedAt
    ResetQueueData()
    MM.SetState(IDLE)
    A.Match.Start({
        mode = mode,
        role = role,
        queuedAt = myQueuedAt,
        opponent = {
            queuedAt = info.queuedAt,       -- from their tag; together with ours it makes the match id
            displayName = other.displayName,
            characterName = (other.characterName ~= "" and other.characterName) or info.characterName or "",
            rating = info.rating or A.Rating.START,
            wins = info.wins or 0,
            losses = info.losses or 0,
            classId = info.classId,
        },
    })
end

local function OnGroupChanged()
    zo_callLater(MM.CheckGroupFormed, 300)
end

local function OnActivityFinderStatus(_, status)
    if MM.state ~= IDLE and (status == ACTIVITY_FINDER_STATUS_QUEUED or status == ACTIVITY_FINDER_STATUS_READY_CHECK) then
        MM.StopQueue("You joined the Activity Finder, so you left the Arena queue.")
    end
end

---------------------------------------------------------------------------
-- Tick
---------------------------------------------------------------------------

function MM.OnTick()
    local now = Now()

    if MM.search and now - MM.search.started > SEARCH_TIMEOUT then
        A.Debug("Lobby search timed out.")
        RestoreFilters(MM.search.saved)
        MM.search = nil
    end

    if MM.state == IDLE then
        if A.UI.IsPanelShowing() and not MM.search and now - MM.lastSearch >= BROWSE_SEARCH_INTERVAL then
            MM.RequestSearch("browse")
        end
        return
    end

    if A.sv.queue then
        A.sv.queue.at = GetTimeStamp()
    end

    MM.CheckGroupFormed()
    if MM.state == IDLE then
        return
    end

    if MM.state == SEARCHING then
        if not MM.pendingSwitch and not MM.search and now - MM.lastSearch >= SEEK_SEARCH_INTERVAL then
            MM.RequestSearch("seek")
        end
    elseif MM.state == APPLYING then
        local a = MM.apply
        if not a or now - a.at > APPLY_TIMEOUT then
            MM.GiveUpApplication("no answer")
        elseif GetGroupSize() == 0 and now - a.at > 3 and not HasGroupListingForUserType(APPLIED) then
            a.goneAt = a.goneAt or now
            if now - a.goneAt > APPLICATION_GONE_GRACE then
                MM.GiveUpApplication("application gone")
            end
        end
    elseif MM.state == HOSTING then
        if MM.creating then
            if now - MM.creating > CREATE_TIMEOUT then
                MM.creating = nil
                MM.StopQueue("The Group Finder didn't answer, so you left the Arena queue. Try again in a moment.")
            end
            return
        end
        local approved = MM.approved
        if approved and now - approved.at > APPROVE_TIMEOUT then
            A.Debug(approved.displayName .. " never joined.")
            MM.tried[approved.displayName] = now
            MM.approved = nil
            approved = nil
            MM.ProcessApplications()
        end
        if not HasGroupListingForUserType(CREATED) and not MM.removingOwn and not approved and GetGroupSize() == 0
            and now - (MM.hostSince or 0) > 5 then
            A.Debug("Our lobby disappeared, starting over.")
            MM.hostConfirmed = false
            MM.SetState(SEARCHING)
            MM.RequestSearch("relist")
            return
        end
        if MM.hostConfirmed and not MM.search and now - MM.lastSearch >= HOST_SEARCH_INTERVAL then
            MM.RequestSearch("host")
        end
    end

    if MM.searchWanted and not MM.search and not IsGroupFinderSearchOnCooldown() then
        MM.RequestSearch(MM.searchWanted)
    end
end

function MM.OnPanelShown()
    if not MM.search and Now() - MM.lastSearch > 10 then
        MM.RequestSearch("browse")
    end
end

function MM.OnZoneChanged()
    if MM.state == IDLE then
        return
    end
    local ok, why = MM.CanQueueHere()
    if not ok then
        MM.StopQueue("You left the Arena queue. " .. why)
    end
end

---------------------------------------------------------------------------
-- After /reloadui: pick up a lobby or queue that survived the reload
---------------------------------------------------------------------------

function MM.ResumeAfterReload()
    local saved = A.sv.queue
    -- Only pick a queue back up after a quick /reloadui, not after logging back in hours later.
    local recent = type(saved) == "table" and A.MODES[saved.mode] ~= nil
        and GetTimeStamp() - (saved.at or 0) < QUEUE_RESUME_WINDOW

    if A.Match.IsActive() then
        if MM.OwnsArenaListing() then
            MM.removingOwn = true
            RequestRemoveGroupListing()
        end
        A.sv.queue = nil
        return
    end

    if HasGroupListingForUserType(CREATED) then
        local info = A.Protocol.Decode(GetGroupFinderUserTypeGroupListingDescription(CREATED))
        if info then
            if GetGroupSize() > 0 or not recent then
                MM.removingOwn = true
                RequestRemoveGroupListing()
                A.sv.queue = nil
                if not recent then
                    A.Print("Closed your old Arena lobby. Queue again when you're ready.")
                end
                return
            end
            MM.mode = info.mode
            MM.queuedAt = info.queuedAt
            MM.queueStarted = Now() - math.max(0, GetTimeStamp() - info.queuedAt)
            MM.hostConfirmed = true
            MM.hostSince = Now()
            MM.lastSearch = Now()
            A.sv.queue = { mode = info.mode, queuedAt = info.queuedAt, at = GetTimeStamp() }
            MM.SetState(HOSTING)
            A.Print("Your " .. A.ModeName(info.mode) .. " lobby is still open.")
            MM.ProcessApplications()
        end
        return
    end

    local rescinded = false
    if HasGroupListingForUserType(APPLIED)
        and A.Protocol.Decode(GetGroupFinderUserTypeGroupListingDescription(APPLIED)) then
        RequestResolveGroupListingApplication(RESOLVE_GROUP_LISTING_APPLICATION_REQUEST_RESCIND)
        rescinded = true
    end

    A.sv.queue = nil
    if recent and GetGroupSize() == 0 then
        A.Print("Rejoining the " .. A.ModeName(saved.mode) .. " queue after the reload.")
        -- Give the withdrawn application a moment to clear before queueing again.
        zo_callLater(function()
            if MM.state == IDLE and not A.Match.IsActive() then
                MM.StartQueue(saved.mode)
            end
        end, rescinded and 2500 or 100)
    end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function MM.Init()
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_SEARCH_COMPLETE, OnSearchComplete)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_SEARCH_COOLDOWN_UPDATE, OnSearchCooldown)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT, OnCreateResult)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_RESULT, OnRemoveListingResult)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_APPLICATION_RECEIVED, OnApplicationsChanged)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_UPDATE_APPLICATIONS, OnApplicationsChanged)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_APPLY_TO_GROUP_LISTING_RESULT, OnApplyResult)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_RESOLVE_GROUP_LISTING_APPLICATION_RESULT, OnResolveResult)
    EM:RegisterForEvent(NS, EVENT_GROUP_FINDER_REMOVE_GROUP_LISTING_APPLICATION, OnApplicationRemoved)
    EM:RegisterForEvent(NS, EVENT_GROUP_MEMBER_JOINED, OnGroupChanged)
    EM:RegisterForEvent(NS, EVENT_GROUP_UPDATE, OnGroupChanged)
    EM:RegisterForEvent(NS, EVENT_GROUP_INVITE_RECEIVED, OnGroupInviteReceived)
    EM:RegisterForEvent(NS, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, OnActivityFinderStatus)
    EM:RegisterForUpdate(NS .. "Tick", 1000, MM.OnTick)

    if GROUP_FINDER_KEYBOARD_FRAGMENT then
        GROUP_FINDER_KEYBOARD_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWN and MM.resultsBorrowed then
                MM.resultsBorrowed = false
                zo_callLater(RefreshGroupFinderWindow, 100)
            end
        end)
    end
end
