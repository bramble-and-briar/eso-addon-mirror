KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

KRT.KWS_RosterStore = {}
KRT.KWS_Automation = {}

-- =========================================================
-- Pure Lua Helpers (Zero ESO Globals Required)
-- =========================================================

local function Trim(str)
    if type(str) ~= "string" then return "" end
    return str:match("^%s*(.-)%s*$") or ""
end

local function Lower(str)
    if type(str) ~= "string" then return "" end
    return string.lower(str)
end

local function StripEsoGrammarSuffix(str)
    if type(str) ~= "string" then return "" end
    local stripped = str:gsub("%^.*$", "")
    return stripped
end

local function NormalizeAccountName(name)
    local cleaned = Trim(name)
    if cleaned == "" then return "" end
    local lower = Lower(cleaned)
    if lower == "none" or lower == "select" then
        return ""
    end
    return cleaned
end

local function LocalDeepCopy(value, seen)
    if type(value) ~= "table" then
        return value
    end
    seen = seen or {}
    if seen[value] then
        return seen[value]
    end
    local copy = {}
    seen[value] = copy
    for k, v in pairs(value) do
        copy[LocalDeepCopy(k, seen)] = LocalDeepCopy(v, seen)
    end
    return copy
end

local function DeepCopy(value)
    if type(KRT.DeepCopy) == "function" then
        return KRT.DeepCopy(value)
    end
    return LocalDeepCopy(value)
end

local function SortCaseInsensitive(a, b)
    local la = Lower(a)
    local lb = Lower(b)
    if la ~= lb then
        return la < lb
    end
    return tostring(a) < tostring(b)
end

-- =========================================================
-- KWS_RosterStore: Single Source of Truth on SavedVariables
-- =========================================================

function KRT.KWS_RosterStore.New(getSV)
    local store = {}

    local function GetSV()
        local sv = type(getSV) == "function" and getSV() or getSV
        if type(sv) ~= "table" then
            return nil
        end
        return sv
    end

    function store:MigrateFromLegacyKAL(rootSV)
        local sv = GetSV()
        if not sv then return nil end

        if type(sv.profiles) ~= "table" then
            sv.profiles = {}
        end
        if type(sv.knownAccounts) ~= "table" then
            sv.knownAccounts = {}
        end

        if type(rootSV) == "table" and type(rootSV.kal) == "table" and rootSV.kal ~= sv then
            local old = rootSV.kal

            if (sv.kickingPerson == nil or NormalizeAccountName(sv.kickingPerson) == "") and old.kickingPerson ~= nil then
                local migratedKicker = NormalizeAccountName(old.kickingPerson)
                if migratedKicker ~= "" then
                    sv.kickingPerson = migratedKicker
                end
            end

            if (sv.actualLead == nil or NormalizeAccountName(sv.actualLead) == "") and old.actualLead ~= nil then
                local migratedLead = NormalizeAccountName(old.actualLead)
                if migratedLead ~= "" then
                    sv.actualLead = migratedLead
                end
            end

            if sv.kickDelay == nil and old.kickDelay ~= nil then
                sv.kickDelay = old.kickDelay
            end

            if sv.returnDelay == nil and old.returnDelay ~= nil then
                sv.returnDelay = old.returnDelay
            end

            if sv.enableChat == nil and old.enableChat ~= nil then
                sv.enableChat = old.enableChat
            end

            if sv.enableAutoLead == nil and old.enabled ~= nil then
                sv.enableAutoLead = old.enabled
            end

            if sv.debug == nil and old.debug ~= nil then
                sv.debug = old.debug
            end

            if type(old.knownAccounts) == "table" then
                for acc, val in pairs(old.knownAccounts) do
                    if val then
                        local cleaned = NormalizeAccountName(acc)
                        if cleaned ~= "" and sv.knownAccounts[cleaned] == nil then
                            sv.knownAccounts[cleaned] = val
                        end
                    end
                end
            end

            if next(sv.profiles) == nil and type(old.profiles) == "table" then
                sv.profiles = DeepCopy(old.profiles)
            end

            if (sv.lastProfile == nil or Trim(sv.lastProfile) == "") and type(old.lastProfile) == "string" then
                local migratedProfile = Trim(old.lastProfile)
                if migratedProfile ~= "" then
                    sv.lastProfile = migratedProfile
                end
            end
        end

        if sv.useCCAGroupAutoInvite == nil then
            sv.useCCAGroupAutoInvite = true
        end
        if sv.reinviteDelay == nil then
            sv.reinviteDelay = 1
        end

        self:RememberAccount(sv.kickingPerson)
        self:RememberAccount(sv.actualLead)

        if type(rootSV) == "table" then
            rootSV.kal = sv
        end

        return sv
    end

    function store:RememberAccount(name)
        local sv = GetSV()
        if not sv then return false end

        local cleaned = NormalizeAccountName(name)
        if cleaned == "" then return false end

        if type(sv.knownAccounts) ~= "table" then
            sv.knownAccounts = {}
        end
        sv.knownAccounts[cleaned] = true
        return true
    end

    function store:GetKicker()
        local sv = GetSV()
        if not sv then return "" end
        return NormalizeAccountName(sv.kickingPerson)
    end

    function store:SetKicker(name)
        local sv = GetSV()
        if not sv then return "" end

        local cleaned = NormalizeAccountName(name)
        sv.kickingPerson = cleaned
        if cleaned ~= "" then
            self:RememberAccount(cleaned)
        end
        return cleaned
    end

    function store:GetActualLead()
        local sv = GetSV()
        if not sv then return "" end
        return NormalizeAccountName(sv.actualLead)
    end

    function store:SetActualLead(name)
        local sv = GetSV()
        if not sv then return "" end

        local cleaned = NormalizeAccountName(name)
        sv.actualLead = cleaned
        if cleaned ~= "" then
            self:RememberAccount(cleaned)
        end
        return cleaned
    end

    function store:GetLastProfile()
        local sv = GetSV()
        if not sv then return "" end
        return Trim(sv.lastProfile)
    end

    function store:SetLastProfile(name)
        local sv = GetSV()
        if not sv then return "" end

        local cleaned = Trim(name)
        sv.lastProfile = cleaned
        return cleaned
    end

    function store:BuildChoices(groupMembers, opts)
        opts = type(opts) == "table" and opts or {}
        local emptyLabel = opts.emptyLabel or "Select"

        local choices = { emptyLabel }
        local values = { "" }
        local addedLower = {}

        if type(groupMembers) == "table" then
            for i = 1, #groupMembers do
                local m = groupMembers[i]
                local name = ""
                if type(m) == "table" then
                    name = NormalizeAccountName(m.displayName)
                    if name == "" then
                        name = NormalizeAccountName(StripEsoGrammarSuffix(m.charName))
                    end
                elseif type(m) == "string" then
                    name = NormalizeAccountName(m)
                end

                if name ~= "" then
                    local key = Lower(name)
                    if not addedLower[key] then
                        addedLower[key] = true
                        choices[#choices + 1] = name
                        values[#values + 1] = name
                        self:RememberAccount(name)
                    end
                end
            end
        end

        local sv = GetSV()
        if sv and type(sv.knownAccounts) == "table" then
            local savedNames = {}
            for acc, flag in pairs(sv.knownAccounts) do
                if flag then
                    local cleaned = NormalizeAccountName(acc)
                    if cleaned ~= "" and not addedLower[Lower(cleaned)] then
                        savedNames[#savedNames + 1] = cleaned
                    end
                end
            end

            table.sort(savedNames, SortCaseInsensitive)

            for i = 1, #savedNames do
                local acc = savedNames[i]
                local key = Lower(acc)
                if not addedLower[key] then
                    addedLower[key] = true
                    choices[#choices + 1] = acc .. " (Saved)"
                    values[#values + 1] = acc
                end
            end
        end

        local kicker = self:GetKicker()
        if kicker ~= "" and not addedLower[Lower(kicker)] then
            addedLower[Lower(kicker)] = true
            choices[#choices + 1] = kicker .. " (Saved)"
            values[#values + 1] = kicker
        end

        local actualLead = self:GetActualLead()
        if actualLead ~= "" and not addedLower[Lower(actualLead)] then
            addedLower[Lower(actualLead)] = true
            choices[#choices + 1] = actualLead .. " (Saved)"
            values[#values + 1] = actualLead
        end

        return choices, values
    end

    function store:ListProfileNames()
        local sv = GetSV()
        local names = {}
        if sv and type(sv.profiles) == "table" then
            for pName, _ in pairs(sv.profiles) do
                if type(pName) == "string" and pName ~= "" then
                    names[#names + 1] = pName
                end
            end
        end
        table.sort(names, SortCaseInsensitive)
        return names
    end

    function store:FindProfile(name)
        local sv = GetSV()
        if not (sv and type(sv.profiles) == "table") then return nil, nil end
        if type(name) ~= "string" then return nil, nil end

        if name ~= "" and sv.profiles[name] ~= nil then
            return name, sv.profiles[name]
        end

        local trimmed = Trim(name)
        if trimmed == "" then return nil, nil end

        if sv.profiles[trimmed] ~= nil then
            return trimmed, sv.profiles[trimmed]
        end

        local targetLower = Lower(trimmed)
        local sortedNames = self:ListProfileNames()
        for i = 1, #sortedNames do
            local k = sortedNames[i]
            if Lower(Trim(k)) == targetLower then
                return k, sv.profiles[k]
            end
        end

        return nil, nil
    end

    function store:HasProfile(name)
        local canonical = self:FindProfile(name)
        return canonical ~= nil
    end

    function store:SaveProfile(name, selectedPlayers)
        local sv = GetSV()
        if not sv then return nil end

        local cleaned = Trim(name)
        if cleaned == "" then return nil end

        if type(sv.profiles) ~= "table" then
            sv.profiles = {}
        end

        sv.profiles[cleaned] = {
            selectedPlayers = DeepCopy(type(selectedPlayers) == "table" and selectedPlayers or {}),
            kicker = self:GetKicker(),
            lead = self:GetActualLead(),
        }
        sv.lastProfile = cleaned
        return cleaned
    end

    function store:LoadProfile(name)
        local sv = GetSV()
        if not sv then return nil end

        local canonical, profData = self:FindProfile(name)
        if not canonical or type(profData) ~= "table" then
            return nil
        end

        sv.lastProfile = canonical

        local selected
        if type(profData.selectedPlayers) == "table" then
            selected = DeepCopy(profData.selectedPlayers)
        else
            -- Legacy flat map format: { ["@Account"] = true, ... }
            selected = DeepCopy(profData)
        end

        if type(profData.kicker) == "string" then
            local profKicker = NormalizeAccountName(profData.kicker)
            if profKicker ~= "" then
                self:SetKicker(profKicker)
            end
        end

        if type(profData.lead) == "string" then
            local profLead = NormalizeAccountName(profData.lead)
            if profLead ~= "" then
                self:SetActualLead(profLead)
            end
        end

        return canonical, selected, self:GetKicker(), self:GetActualLead()
    end

    function store:DeleteProfile(name)
        local sv = GetSV()
        if not (sv and type(sv.profiles) == "table") then return nil end

        local canonical = self:FindProfile(name)
        if not canonical then return nil end

        sv.profiles[canonical] = nil

        if Lower(Trim(sv.lastProfile)) == Lower(Trim(canonical)) then
            sv.lastProfile = ""
        end

        return canonical
    end

    function store:ResolveSelectedProfile(preferredName)
        local names = self:ListProfileNames()
        if #names == 0 then
            return ""
        end

        if type(preferredName) == "string" and Trim(preferredName) ~= "" then
            local preferredMatch = self:FindProfile(preferredName)
            if preferredMatch then
                return preferredMatch
            end
        end

        local lastProfile = self:GetLastProfile()
        if lastProfile ~= "" then
            local lastMatch = self:FindProfile(lastProfile)
            if lastMatch then
                return lastMatch
            end
        end

        return names[1]
    end

    return store
end

-- =========================================================
-- KWS_Automation: Raid Lead-Pass, Kick/Re-invite & Auto-Accept
-- =========================================================

local POLL_INTERVAL_MS = 1000
local INVITE_TIMEOUT_MS = 5000
local AUTO_INVITE_ALLOWANCE_MS = 15000
local ZONING_GRACE_MS = 2500
local MIN_REINVITE_DELAY_SEC = 0.2
local RAID_GROUP_THRESHOLD = 6

KRT.KWS_Automation.POLL_INTERVAL_MS = POLL_INTERVAL_MS
KRT.KWS_Automation.INVITE_TIMEOUT_MS = INVITE_TIMEOUT_MS
KRT.KWS_Automation.AUTO_INVITE_ALLOWANCE_MS = AUTO_INVITE_ALLOWANCE_MS
KRT.KWS_Automation.ZONING_GRACE_MS = ZONING_GRACE_MS

function KRT.KWS_Automation.New(deps)
    deps = type(deps) == "table" and deps or {}

    local getSV = deps.getSV
    local store = deps.store or KRT.KWS_RosterStore.New(getSV)
    local runtime = deps.runtime or {}
    local onStateChanged = deps.onStateChanged

    local auto = {}

    local state = {
        -- Auto lead pass workflow state
        phase = 0, -- 0 idle, 1 waiting for drop, 2 waiting for rebuild/return
        preKickGroupSize = 0,
        lowestObservedGroupSize = 0,
        lastObservedGroupSize = -1,
        leadPassInProgress = false,
        kickDone = false,
        returnDone = false,
        waitingForDrop = false,
        waitingForRebuild = false,

        -- Difficulty / zoning guard state
        lastDifficultyKey = nil,
        isZoning = false,
        lastActivationTime = nil,

        -- Kick & re-invite workflow state
        isProcessing = false,
        pendingInvites = {},
        pendingKickSet = {},
        pendingKicksCount = 0,

        -- CCA-style auto-accept invite state
        autoAcceptActive = false,
        autoAcceptUntilMs = 0,
        autoAcceptLeader = "",
    }

    local function GetSV()
        local sv = type(getSV) == "function" and getSV() or getSV
        if type(sv) ~= "table" then
            return nil
        end
        return sv
    end

    local function NowMs()
        if type(runtime.nowMs) == "function" then
            return tonumber(runtime.nowMs()) or 0
        end
        return 0
    end

    local function NotifyStateChanged()
        if type(onStateChanged) == "function" then
            onStateChanged(auto:GetState())
        end
    end

    local function Notice(msg)
        local sv = GetSV()
        if sv and sv.enabled and sv.enableChat and type(runtime.notice) == "function" then
            runtime.notice(msg)
        end
    end

    local function Warn(msg)
        if type(runtime.warn) == "function" then
            runtime.warn(msg)
        elseif type(runtime.notice) == "function" then
            runtime.notice(msg)
        end
    end

    local function SetTimer(key, delayMs, fn)
        if type(runtime.setTimer) == "function" then
            runtime.setTimer(key, delayMs, fn)
        end
    end

    local function CancelTimer(key)
        if type(runtime.cancelTimer) == "function" then
            runtime.cancelTimer(key)
        end
    end

    local function HasTimer(key)
        if type(runtime.hasTimer) == "function" then
            return runtime.hasTimer(key) and true or false
        end
        return false
    end

    local function HasPoll()
        if type(runtime.hasPoll) == "function" then
            return runtime.hasPoll() and true or false
        end
        return false
    end

    local function StopPoll()
        if type(runtime.stopPoll) == "function" then
            runtime.stopPoll()
        end
    end

    local function IsGrouped()
        if type(runtime.isGrouped) == "function" then
            return runtime.isGrouped() and true or false
        end
        return false
    end

    local function IsGroupLeader()
        if type(runtime.isGroupLeader) == "function" then
            return runtime.isGroupLeader() and true or false
        end
        return false
    end

    local function GetGroupSize()
        if type(runtime.getGroupSize) == "function" then
            return tonumber(runtime.getGroupSize()) or 0
        end
        return 0
    end

    local function GetGroupMembers()
        if type(runtime.getGroupMembers) == "function" then
            local members = runtime.getGroupMembers()
            if type(members) == "table" then
                return members
            end
        end
        return {}
    end

    local function GetMyDisplayName()
        if type(runtime.getMyDisplayName) == "function" then
            return Trim(runtime.getMyDisplayName())
        end
        return ""
    end

    local function SetPhase(phase)
        state.phase = phase
        state.waitingForDrop = (phase == 1)
        state.waitingForRebuild = (phase == 2)
        local sv = GetSV()
        if sv then
            sv.kalPhase = phase
        end
    end

    local function FindGroupUnitTagByName(targetName)
        local cleaned = Trim(targetName)
        if cleaned == "" then return nil end
        local targetLower = Lower(cleaned)

        local members = GetGroupMembers()
        for i = 1, #members do
            local m = members[i]
            if type(m) == "table" and m.unitTag then
                local accLower = Lower(Trim(m.displayName))
                if accLower ~= "" and accLower == targetLower then
                    return m.unitTag
                end

                local charLower = Lower(StripEsoGrammarSuffix(Trim(m.charName)))
                if charLower ~= "" and charLower == targetLower then
                    return m.unitTag
                end
            end
        end
        return nil
    end

    local function PassLeadTo(targetName)
        if not IsGroupLeader() then
            return false, "I am not the group leader"
        end

        local currentSize = GetGroupSize()
        if currentSize <= RAID_GROUP_THRESHOLD then
            return false, "Group size is 6 or less"
        end

        local cleaned = Trim(targetName)
        if cleaned == "" then
            return false, "Target name is empty"
        end

        local unitTag = FindGroupUnitTagByName(cleaned)
        if not unitTag then
            return false, "Target not found in current group"
        end

        if type(runtime.groupPromote) == "function" then
            runtime.groupPromote(unitTag)
        end
        return true, nil
    end

    local function ResetWorkflowState()
        CancelTimer("kickPass")
        CancelTimer("returnPass")
        StopPoll()

        SetPhase(0)
        state.preKickGroupSize = 0
        state.lowestObservedGroupSize = 0
        state.lastObservedGroupSize = -1
        state.leadPassInProgress = false
        state.kickDone = false
        state.returnDone = false
        state.waitingForDrop = false
        state.waitingForRebuild = false
    end

    local function ArmPhase(phase, targetSize, observedSize)
        CancelTimer("kickPass")
        CancelTimer("returnPass")

        SetPhase(phase)
        state.preKickGroupSize = targetSize
        state.lowestObservedGroupSize = observedSize
        state.lastObservedGroupSize = observedSize
        state.leadPassInProgress = true
    end

    local PollWorkflow

    local function StartPoll()
        if HasPoll() then return end
        if type(runtime.startPoll) == "function" then
            runtime.startPoll(POLL_INTERVAL_MS, PollWorkflow)
        end
    end

    local function ScheduleKickPass(delayMs, kicker)
        if GetGroupSize() <= RAID_GROUP_THRESHOLD then return false end
        if HasTimer("kickPass") then return false end

        state.leadPassInProgress = true
        state.kickDone = false

        SetTimer("kickPass", math.max(0, tonumber(delayMs) or 0), function()
            local sv = GetSV()
            if not (sv and sv.enabled and sv.enableAutoLead) then
                state.leadPassInProgress = false
                NotifyStateChanged()
                return
            end
            if GetGroupSize() <= RAID_GROUP_THRESHOLD then
                state.leadPassInProgress = false
                NotifyStateChanged()
                return
            end

            local ok = PassLeadTo(kicker)
            if ok then
                state.kickDone = true
                Notice("Passed lead to Kicking Person: " .. tostring(kicker))
            else
                Notice("Could not pass lead to Kicking Person (" .. tostring(kicker) .. ").")
            end
            state.leadPassInProgress = false
            NotifyStateChanged()
        end)

        NotifyStateChanged()
        return true
    end

    local function ScheduleReturnPass(delayMs)
        if GetGroupSize() <= RAID_GROUP_THRESHOLD then return false end
        if HasTimer("returnPass") then return false end

        state.leadPassInProgress = true
        state.returnDone = false

        SetTimer("returnPass", math.max(0, tonumber(delayMs) or 0), function()
            local sv = GetSV()
            if not (sv and sv.enabled and sv.enableAutoLead) then return end

            local nowSize = GetGroupSize()
            local requiredSize = state.preKickGroupSize or 0
            if state.phase ~= 2 then return end
            if nowSize <= RAID_GROUP_THRESHOLD or requiredSize <= RAID_GROUP_THRESHOLD or nowSize < requiredSize then
                return
            end

            local actualLead = store:GetActualLead()
            if actualLead == "" then return end

            if Lower(actualLead) == Lower(GetMyDisplayName()) then
                auto:ResetWorkflow()
                return
            end

            local ok = PassLeadTo(actualLead)
            if ok then
                state.returnDone = true
                Notice("Passed lead back to Actual Lead: " .. tostring(actualLead))
            else
                Notice("Could not pass lead back to Actual Lead (" .. tostring(actualLead) .. ").")
            end
            auto:ResetWorkflow()
        end)

        NotifyStateChanged()
        return true
    end

    function auto:IsLocalPlayerConfiguredKicker()
        local kicker = store:GetKicker()
        if kicker == "" then return false end
        local myName = GetMyDisplayName()
        if myName == "" then return false end
        return Lower(kicker) == Lower(myName)
    end

    function auto:ResetWorkflow()
        ResetWorkflowState()
        NotifyStateChanged()
    end

    function auto:ResetAll()
        ResetWorkflowState()

        CancelTimer("inviteTimeout")
        CancelTimer("reinviteDelay")
        CancelTimer("autoAccept")

        state.isProcessing = false
        state.pendingInvites = {}
        state.pendingKickSet = {}
        state.pendingKicksCount = 0
        state.autoAcceptActive = false
        state.autoAcceptUntilMs = 0
        state.autoAcceptLeader = ""

        NotifyStateChanged()
    end

    function auto:EnsureLocalKickerWorkflow()
        local sv = GetSV()
        if not (sv and sv.enabled and sv.enableAutoLead) then return false end
        if state.phase ~= 0 then return false end
        if not IsGroupLeader() then return false end
        if not self:IsLocalPlayerConfiguredKicker() then return false end

        local actualLead = store:GetActualLead()
        if actualLead == "" then return false end

        local currentSize = GetGroupSize()
        if currentSize <= RAID_GROUP_THRESHOLD then return false end

        ArmPhase(1, currentSize, currentSize)
        StartPoll()
        NotifyStateChanged()
        return true
    end

    PollWorkflow = function()
        local sv = GetSV()
        if not (sv and sv.enabled and sv.enableAutoLead) then
            StopPoll()
            return
        end

        auto:EnsureLocalKickerWorkflow()

        if state.phase == 0 then
            StopPoll()
            return
        end

        local currentSize = GetGroupSize()
        state.lastObservedGroupSize = currentSize

        if (state.preKickGroupSize or 0) <= RAID_GROUP_THRESHOLD or not IsGrouped() then
            auto:ResetWorkflow()
            return
        end

        if state.phase == 1 then
            if state.preKickGroupSize > RAID_GROUP_THRESHOLD and currentSize < state.preKickGroupSize then
                state.lowestObservedGroupSize = currentSize
                SetPhase(2)
                NotifyStateChanged()
            end
            return
        end

        if state.phase == 2 then
            if state.lowestObservedGroupSize == 0 or currentSize < state.lowestObservedGroupSize then
                state.lowestObservedGroupSize = currentSize
            end

            if state.preKickGroupSize > RAID_GROUP_THRESHOLD and currentSize >= state.preKickGroupSize then
                local returnDelayMs = (tonumber(sv.returnDelay) or 2) * 1000
                ScheduleReturnPass(returnDelayMs)
            elseif HasTimer("returnPass") then
                CancelTimer("returnPass")
            end
        end
    end

    function auto:CheckGroupState()
        local sv = GetSV()
        if not (sv and sv.enabled and sv.enableAutoLead) then return end

        local currentSize = GetGroupSize()
        if not IsGrouped() or currentSize <= 1 then
            if state.phase ~= 0 or state.leadPassInProgress or HasPoll() or HasTimer("kickPass") or HasTimer("returnPass") then
                self:ResetWorkflow()
            end
            return
        end

        if state.phase == 0 and currentSize <= RAID_GROUP_THRESHOLD then
            return
        end

        state.lastObservedGroupSize = currentSize
        self:EnsureLocalKickerWorkflow()

        if state.phase ~= 0 then
            StartPoll()
            PollWorkflow()
        end
    end

    function auto:OnPlayerDeactivated()
        state.isZoning = true
    end

    function auto:OnPlayerActivated()
        state.isZoning = false
        state.lastActivationTime = NowMs()
    end

    function auto:SetDifficultyKey(key)
        state.lastDifficultyKey = key
    end

    function auto:OnDifficultyChanged(newKey)
        local sv = GetSV()
        if not (sv and sv.enabled and sv.enableAutoLead) then return false end
        if newKey == nil then return false end

        if state.isZoning or (state.lastActivationTime ~= nil and (NowMs() - state.lastActivationTime) < ZONING_GRACE_MS) then
            state.lastDifficultyKey = newKey
            return false
        end

        local prevKey = state.lastDifficultyKey
        state.lastDifficultyKey = newKey
        if prevKey == nil or prevKey == newKey then return false end

        return self:OnDifficultyReset()
    end

    function auto:OnDifficultyReset()
        local sv = GetSV()
        if not (sv and sv.enabled and sv.enableAutoLead) then return false end

        local currentSize = GetGroupSize()
        if currentSize <= RAID_GROUP_THRESHOLD then return false end

        state.lastObservedGroupSize = currentSize
        state.preKickGroupSize = currentSize

        if self:IsLocalPlayerConfiguredKicker() then
            ArmPhase(1, currentSize, currentSize)
            StartPoll()
            PollWorkflow()
            NotifyStateChanged()
            return true
        end

        local kicker = store:GetKicker()
        if kicker == "" then return false end
        if not IsGroupLeader() then return false end

        local kickDelayMs = (tonumber(sv.kickDelay) or 2) * 1000
        return ScheduleKickPass(kickDelayMs, kicker)
    end

    function auto:ExecuteInvites()
        CancelTimer("inviteTimeout")
        CancelTimer("reinviteDelay")

        local invites = state.pendingInvites
        state.pendingInvites = {}
        state.pendingKickSet = {}
        state.pendingKicksCount = 0
        state.isProcessing = false

        local sentCount = 0
        if invites and #invites > 0 then
            for i = 1, #invites do
                local name = invites[i]
                if type(name) == "string" and name ~= "" then
                    if type(runtime.groupInviteByName) == "function" then
                        runtime.groupInviteByName(name)
                    end
                    sentCount = sentCount + 1
                end
            end
            if sentCount > 0 then
                Notice("Re-invited " .. tostring(sentCount) .. " players.")
            end
        end

        NotifyStateChanged()
        return sentCount
    end

    function auto:KickAndReinvite(selectedPlayers)
        if state.isProcessing then
            return false, "already_processing"
        end

        if not (IsGrouped() and IsGroupLeader()) then
            Warn("You must be the group leader to kick players!")
            return false, "not_leader"
        end

        if type(selectedPlayers) ~= "table" then
            return false, "no_targets"
        end

        local selectedLookup = {}
        for name, isSelected in pairs(selectedPlayers) do
            if isSelected and type(name) == "string" then
                local key = Lower(Trim(name))
                if key ~= "" then
                    selectedLookup[key] = true
                end
            end
        end

        local myLower = Lower(GetMyDisplayName())
        local members = GetGroupMembers()
        local targets = {}
        for i = 1, #members do
            local m = members[i]
            if type(m) == "table" and m.unitTag then
                local displayName = Trim(m.displayName)
                local displayLower = Lower(displayName)
                local isSelf = (m.isPlayer == true) or (myLower ~= "" and displayLower == myLower)
                if not isSelf and displayName ~= "" and selectedLookup[displayLower] then
                    targets[#targets + 1] = {
                        unitTag = m.unitTag,
                        displayName = displayName,
                    }
                end
            end
        end

        if #targets == 0 then
            return false, "no_targets"
        end

        local sv = GetSV()
        local groupSize = GetGroupSize()
        if groupSize == 0 then
            groupSize = #members
        end

        -- Arm auto lead workflow if configured (only for raid groups > 6 players)
        if sv and sv.enabled and sv.enableAutoLead and self:IsLocalPlayerConfiguredKicker() then
            if groupSize > RAID_GROUP_THRESHOLD then
                if (state.preKickGroupSize or 0) <= RAID_GROUP_THRESHOLD then
                    state.preKickGroupSize = groupSize
                end
                ArmPhase(1, state.preKickGroupSize, groupSize)
                StartPoll()
            end
        end

        state.isProcessing = true
        state.pendingInvites = {}
        state.pendingKickSet = {}
        state.pendingKicksCount = 0

        for i = 1, #targets do
            local target = targets[i]
            state.pendingInvites[#state.pendingInvites + 1] = target.displayName
            state.pendingKickSet[Lower(target.displayName)] = true
            state.pendingKicksCount = state.pendingKicksCount + 1
            if type(runtime.groupKick) == "function" then
                runtime.groupKick(target.unitTag)
            end
        end

        CancelTimer("inviteTimeout")
        SetTimer("inviteTimeout", INVITE_TIMEOUT_MS, function()
            if state.isProcessing and state.pendingKicksCount > 0 then
                Warn("Kick confirmation timeout reached. Forcing invites.")
                auto:ExecuteInvites()
            end
        end)

        NotifyStateChanged()
        return true, state.pendingKicksCount
    end

    local function ComputeAutoInviteAllowanceMs(sv)
        local reinviteDelay = tonumber(sv and sv.reinviteDelay) or 1
        local kickDelay = tonumber(sv and sv.kickDelay) or 2
        local configuredDelay = math.max(reinviteDelay, kickDelay)
        return math.max(AUTO_INVITE_ALLOWANCE_MS, (configuredDelay + 10) * 1000)
    end

    local function ArmAutoAccept(sv, leaderName)
        local allowanceMs = ComputeAutoInviteAllowanceMs(sv)
        state.autoAcceptActive = true
        state.autoAcceptUntilMs = NowMs() + allowanceMs
        state.autoAcceptLeader = Trim(leaderName)

        CancelTimer("autoAccept")
        SetTimer("autoAccept", allowanceMs, function()
            state.autoAcceptActive = false
            state.autoAcceptUntilMs = 0
            state.autoAcceptLeader = ""
            NotifyStateChanged()
        end)
        NotifyStateChanged()
    end

    local function MatchesLeaveReason(reason, reasonConstants)
        local isKicked = false
        local isDisbanded = false

        if type(reasonConstants) == "table" then
            if reasonConstants.KICKED ~= nil and reason == reasonConstants.KICKED then
                isKicked = true
            end
            if reasonConstants.DISBANDED ~= nil and reason == reasonConstants.DISBANDED then
                isDisbanded = true
            elseif reasonConstants.DISBAND ~= nil and reason == reasonConstants.DISBAND then
                isDisbanded = true
            end
            return isKicked, isDisbanded
        end

        if GROUP_LEAVE_REASON_KICKED ~= nil and reason == GROUP_LEAVE_REASON_KICKED then
            isKicked = true
        elseif reason == "KICKED" then
            isKicked = true
        end

        if GROUP_LEAVE_REASON_DISBAND ~= nil and reason == GROUP_LEAVE_REASON_DISBAND then
            isDisbanded = true
        elseif reason == "DISBANDED" or reason == "DISBAND" then
            isDisbanded = true
        end

        return isKicked, isDisbanded
    end

    function auto:OnGroupMemberLeft(reason, isLocalPlayer, isLeader, memberDisplayName, reasonConstants)
        local sv = GetSV()
        if not (sv and sv.enabled) then return end

        -- CCA-style auto-accept tracking after kick or disband
        if sv.useCCAGroupAutoInvite ~= false then
            local isKicked, isDisbanded = MatchesLeaveReason(reason, reasonConstants)
            if isLocalPlayer and (isKicked or isDisbanded) then
                ArmAutoAccept(sv, "")
            elseif (not isLocalPlayer) and isLeader and isDisbanded then
                ArmAutoAccept(sv, memberDisplayName or "")
            end
        end

        -- Track pending kicks during Kick & Re-invite
        if state.isProcessing and (not isLocalPlayer) and state.pendingKicksCount > 0 then
            local memberKey = Lower(Trim(memberDisplayName))
            if memberKey ~= "" and state.pendingKickSet[memberKey] then
                state.pendingKickSet[memberKey] = nil
                state.pendingKicksCount = math.max(0, state.pendingKicksCount - 1)

                if state.pendingKicksCount <= 0 then
                    CancelTimer("inviteTimeout")
                    local delaySec = math.max(MIN_REINVITE_DELAY_SEC, tonumber(sv.reinviteDelay) or 1)
                    local reinviteDelayMs = math.floor(delaySec * 1000 + 0.5)
                    SetTimer("reinviteDelay", reinviteDelayMs, function()
                        auto:ExecuteInvites()
                    end)
                end

                NotifyStateChanged()
            end
        end

        if sv.enableAutoLead then
            self:CheckGroupState()
        end
    end

    function auto:OnGroupInviteReceived(inviterCharacterName, inviterDisplayName)
        local sv = GetSV()
        if not (sv and sv.enabled and (sv.useCCAGroupAutoInvite ~= false)) then
            return false
        end
        if not state.autoAcceptActive then
            return false
        end

        if NowMs() > state.autoAcceptUntilMs then
            state.autoAcceptActive = false
            state.autoAcceptUntilMs = 0
            state.autoAcceptLeader = ""
            CancelTimer("autoAccept")
            NotifyStateChanged()
            return false
        end

        if state.autoAcceptLeader ~= "" then
            local inviterLower = Lower(Trim(inviterDisplayName))
            if inviterLower == "" or inviterLower ~= Lower(state.autoAcceptLeader) then
                return false
            end
        end

        state.autoAcceptActive = false
        state.autoAcceptUntilMs = 0
        state.autoAcceptLeader = ""
        CancelTimer("autoAccept")

        if type(runtime.acceptGroupInvite) == "function" then
            runtime.acceptGroupInvite()
        end

        local sender = Trim(inviterDisplayName)
        if sender == "" then
            sender = Trim(inviterCharacterName)
        end
        if sender == "" then
            sender = "leader"
        end
        Notice("Auto-accepted group invite from " .. tostring(sender) .. ".")
        NotifyStateChanged()
        return true
    end

    function auto:GetState()
        return {
            phase = state.phase,
            isProcessing = state.isProcessing,
            pendingKicksCount = state.pendingKicksCount,
            pendingInvitesCount = #state.pendingInvites,
            autoAcceptActive = state.autoAcceptActive,
            hasPoll = HasPoll(),
        }
    end

    return auto
end
