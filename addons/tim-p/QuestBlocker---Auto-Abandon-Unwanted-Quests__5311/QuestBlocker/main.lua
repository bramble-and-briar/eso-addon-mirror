QuestBlocker = {
    Name = "QuestBlocker",
    DisplayName = "QuestBlocker",
    SettingsName = "QuestBlocker_SavedVariables",
    Version = "1.1.0",
}
local this = QuestBlocker

local SCHEMA_VERSION = 1
local MESSAGE_DEFAULTS = {
    enabledChanged = { hud = true, chat = true },
    questDrop = { hud = false, chat = true },
    error = { hud = true, chat = true },
}
local ACCOUNT_DEFAULTS = {
    enabled = true,
    messages = {
        enabledChanged = { hud = true, chat = true },
        questDrop = { hud = false, chat = true },
        error = { hud = true, chat = true },
    },
    autoRefuse = {},
    talkNormally = {},
    skipAllDialog = "none",
    skipBooks = "none",
    questGivers = {},
    listSort = "giver",
    pauseKey = "shift",
    closedSections = {},
    closedGivers = {},
}
local CHARACTER_DEFAULTS = {
    useAccountWideList = true,
    autoRefuse = {},
    talkNormally = {},
    skipAllDialog = "none",
    skipBooks = "none",
}
-- The settings that switch together between shared and per character, and that Copy from replaces together.
local SWITCHED_FIELDS = { "autoRefuse", "talkNormally", "skipAllDialog", "skipBooks" }
local SKIP_ALL_DIALOG_MODES = { none = true, pvp = true, all = true }
local SKIP_BOOKS_MODES = { none = true, all = true, notQuest = true }
local LIST_SORTS = { name = true, giver = true }
local PAUSE_KEYS = { shift = true, ctrl = true, alt = true, none = true }
local MESSAGE_CATEGORIES = {
    enabledChanged = true,
    questDrop = true,
    error = true,
}

this.state = {
    loaded = false,
    activeQuests = {},
    pendingDrops = {},
    diagnosticsReady = false,
}
this.Settings = {}

local function IsInteger(value)
    return type(value) == "number" and value == math.floor(value)
end

local function ValidateNameList(list, context)
    assert(type(list) == "table", context .. " must be a table")
    local seen = {}
    local count = 0
    for key, name in pairs(list) do
        assert(IsInteger(key) and key >= 1, context .. " must be a dense array")
        assert(type(name) == "string" and name ~= "", context .. " contains an invalid name")
        assert(not seen[name], context .. " contains a duplicate name")
        seen[name] = true
        count = count + 1
    end
    assert(count == #list, context .. " must be a dense array")
    for index = 1, #list do
        assert(list[index] ~= nil, context .. " must be a dense array")
    end
end

-- A set holds { name = true }: talkNormally the unticked givers, closedSections the closed settings expanders, and
-- closedGivers the closed givers in the Auto-Refuse list.
local function ValidateNameSet(set, context)
    assert(type(set) == "table", context .. " must be a table")
    for name, value in pairs(set) do
        assert(type(name) == "string" and name ~= "" and value == true, context .. " contains an invalid entry")
    end
end

local function ValidateQuestGivers(questGivers, context)
    assert(type(questGivers) == "table", context .. " must be a table")
    for questName, givers in pairs(questGivers) do
        assert(type(questName) == "string" and questName ~= "", context .. " contains an invalid quest name")
        ValidateNameList(givers, context .. "." .. questName)
    end
end

local function ValidateProfile(profile, isAccountWide, context)
    assert(type(profile) == "table", context .. " must be a table")
    assert(IsInteger(profile.version) and profile.version == SCHEMA_VERSION,
        context .. " has a missing or unsupported schema version; saved data was preserved")
    if profile["$LastCharacterName"] ~= nil then
        assert(type(profile["$LastCharacterName"]) == "string",
            context .. ".$LastCharacterName must be a string")
    end
    if isAccountWide then
        assert(profile.enabled == nil or type(profile.enabled) == "boolean",
            context .. ".enabled must be a boolean")
        assert(profile.useAccountWideList == nil,
            context .. " contains a character-only list setting")
        assert(profile.listSort == nil or LIST_SORTS[profile.listSort], context .. ".listSort is unknown")
        assert(profile.pauseKey == nil or PAUSE_KEYS[profile.pauseKey],
            context .. ".pauseKey is unknown")
        if profile.questGivers ~= nil then
            ValidateQuestGivers(profile.questGivers, context .. ".questGivers")
        end
        if profile.closedSections ~= nil then
            ValidateNameSet(profile.closedSections, context .. ".closedSections")
        end
        if profile.closedGivers ~= nil then
            ValidateNameSet(profile.closedGivers, context .. ".closedGivers")
        end
        if profile.messages ~= nil then
            assert(type(profile.messages) == "table", context .. ".messages must be a table")
            for category, destinations in pairs(profile.messages) do
                assert(MESSAGE_CATEGORIES[category], context .. ".messages has an unknown category")
                assert(type(destinations) == "table",
                    context .. ".messages." .. category .. " must be a table")
                assert(destinations.hud == nil or type(destinations.hud) == "boolean",
                    context .. ".messages." .. category .. ".hud must be a boolean")
                assert(destinations.chat == nil or type(destinations.chat) == "boolean",
                    context .. ".messages." .. category .. ".chat must be a boolean")
                for key in pairs(destinations) do
                    assert(key == "hud" or key == "chat",
                        context .. ".messages." .. category .. " has an unknown destination")
                end
            end
        end
    else
        assert(profile.enabled == nil and profile.messages == nil
            and profile.questGivers == nil and profile.listSort == nil and profile.pauseKey == nil
            and profile.closedSections == nil and profile.closedGivers == nil,
            context .. " contains account-wide settings")
        assert(profile.useAccountWideList == nil or type(profile.useAccountWideList) == "boolean",
            context .. ".useAccountWideList must be a boolean")
    end
    if profile.autoRefuse ~= nil then
        ValidateNameList(profile.autoRefuse, context .. ".autoRefuse")
    end
    if profile.talkNormally ~= nil then
        ValidateNameSet(profile.talkNormally, context .. ".talkNormally")
    end
    assert(profile.skipAllDialog == nil or SKIP_ALL_DIALOG_MODES[profile.skipAllDialog],
        context .. ".skipAllDialog is unknown")
    assert(profile.skipBooks == nil or SKIP_BOOKS_MODES[profile.skipBooks], context .. ".skipBooks is unknown")
end

local function NormalizeProfile(profile, isAccountWide)
    if isAccountWide then
        if profile.enabled == nil then profile.enabled = ACCOUNT_DEFAULTS.enabled end
        if profile.messages == nil then profile.messages = {} end
        for category, defaults in pairs(MESSAGE_DEFAULTS) do
            if profile.messages[category] == nil then profile.messages[category] = {} end
            local destinations = profile.messages[category]
            if destinations.hud == nil then destinations.hud = defaults.hud end
            if destinations.chat == nil then destinations.chat = defaults.chat end
        end
        if profile.questGivers == nil then profile.questGivers = {} end
        if profile.listSort == nil then profile.listSort = ACCOUNT_DEFAULTS.listSort end
        if profile.pauseKey == nil then profile.pauseKey = ACCOUNT_DEFAULTS.pauseKey end
        if profile.closedSections == nil then profile.closedSections = {} end
        if profile.closedGivers == nil then profile.closedGivers = {} end
    else
        if profile.useAccountWideList == nil then
            profile.useAccountWideList = CHARACTER_DEFAULTS.useAccountWideList
        end
    end
    if profile.autoRefuse == nil then profile.autoRefuse = {} end
    if profile.talkNormally == nil then profile.talkNormally = {} end
    if profile.skipAllDialog == nil then profile.skipAllDialog = "none" end
    if profile.skipBooks == nil then profile.skipBooks = "none" end
end

local function ValidateSavedVariablesRoot(root)
    if root == nil then return end
    assert(type(root) == "table", "QuestBlocker_SavedVariables must be a table; saved data was preserved")
    for serverName, serverData in pairs(root) do
        assert(type(serverName) == "string" and type(serverData) == "table",
            "QuestBlocker_SavedVariables contains an invalid server profile; saved data was preserved")
        for accountName, accountData in pairs(serverData) do
            assert(type(accountName) == "string" and type(accountData) == "table",
                "QuestBlocker_SavedVariables contains an invalid account profile; saved data was preserved")
            for profileKey, profile in pairs(accountData) do
                assert(profileKey == "$AccountWide" or type(profileKey) == "string"
                    or (IsInteger(profileKey) and profileKey > 0),
                    "QuestBlocker_SavedVariables contains an invalid profile key; saved data was preserved")
                ValidateProfile(profile, profileKey == "$AccountWide",
                    "QuestBlocker_SavedVariables." .. serverName .. "." .. accountName .. "." .. tostring(profileKey))
            end
        end
    end
end

-- talkNormally once held the names of quests. Whatever isn't the name of a giver has no meaning now.
local function DropUnknownGivers(talkNormally, questGivers)
    local known = {}
    for _, givers in pairs(questGivers) do
        for _, giver in ipairs(givers) do known[giver] = true end
    end
    for name in pairs(talkNormally) do
        if not known[name] then talkNormally[name] = nil end
    end
end

local function NormalizeCurrentAccountProfiles(root, accountName)
    if root == nil or root.Default == nil or root.Default[accountName] == nil then return end
    local profiles = root.Default[accountName]
    local accountWide = profiles["$AccountWide"]
    for profileKey, profile in pairs(profiles) do
        NormalizeProfile(profile, profileKey == "$AccountWide")
        DropUnknownGivers(profile.talkNormally, accountWide and accountWide.questGivers or {})
    end
end

local function IsValidTestReport(report)
    if type(report) ~= "string" then return false end
    local timestamp, version, result = report:match("^(%d+) | ([^|]+) | (.+)$")
    if not timestamp or tonumber(timestamp) <= 0 or version == "" then return false end
    if result == "IN PROGRESS" then return true end
    result = result:gsub(" | COMPLETE$", "")
    local passed, total = result:match("^(%d+)/(%d+) tests passed$")
    return passed ~= nil and tonumber(total) > 0 and tonumber(passed) <= tonumber(total)
end

local function IsValidUnitSuite(result)
    if type(result) ~= "table" or type(result.reviewId) ~= "string" or result.reviewId == ""
        or not IsInteger(result.passed) or result.passed < 0
        or not IsInteger(result.total) or result.total < 1 or result.passed > result.total
        or type(result.failures) ~= "table" or result.nextStepNumber ~= nil then
        return false
    end
    local count = 0
    for key, failure in pairs(result.failures) do
        if not IsInteger(key) or key < 1 or type(failure) ~= "string" or failure == "" then
            return false
        end
        count = count + 1
    end
    return count == #result.failures and count <= result.total - result.passed
end

local function ReportMalformedDiagnostic(field)
    d("[" .. this.DisplayName .. "] Diagnostics releaseSuite." .. field
        .. " is malformed; preserving it. Exit ESO, back up SavedVariables, and repair this field before retrying.")
end

local function EnsureEmptyDiagnosticTable(parent, field, name)
    if parent[field] == nil then parent[field] = {} end
    if type(parent[field]) ~= "table" or next(parent[field]) ~= nil then
        ReportMalformedDiagnostic(name)
        return false
    end
    return true
end

local function InitializeDiagnostics()
    local diagnostics = QuestBlocker_Diagnostics
    if diagnostics == nil then
        diagnostics = {}
        QuestBlocker_Diagnostics = diagnostics
    elseif type(diagnostics) ~= "table" then
        d("[" .. this.DisplayName .. "] Diagnostics data is malformed; preserving it.")
        return
    end
    if diagnostics.releaseSuite == nil then
        diagnostics.releaseSuite = {}
    elseif type(diagnostics.releaseSuite) ~= "table" then
        d("[" .. this.DisplayName .. "] Release-suite diagnostics are malformed; preserving them.")
        return
    end
    local report = diagnostics.releaseSuite.testReports
    if report ~= nil and not IsValidTestReport(report) then
        d("[" .. this.DisplayName .. "] The saved Release Test Suite report is malformed; replacing it.")
        diagnostics.releaseSuite.testReports = nil
    end
    local suite = diagnostics.releaseSuite
    if suite.unitSuite ~= nil and not IsValidUnitSuite(suite.unitSuite) then
        ReportMalformedDiagnostic("unitSuite")
        return
    end
    if suite.testReportsReviewId ~= nil
        and (type(suite.testReportsReviewId) ~= "string" or suite.testReportsReviewId == "") then
        ReportMalformedDiagnostic("testReportsReviewId")
        return
    end
    if suite.testReportsApiVersion ~= nil
        and (not IsInteger(suite.testReportsApiVersion) or suite.testReportsApiVersion < 1) then
        ReportMalformedDiagnostic("testReportsApiVersion")
        return
    end
    if suite.testEntries == nil then suite.testEntries = {} end
    if type(suite.testEntries) ~= "table" then
        ReportMalformedDiagnostic("testEntries")
        return
    end
    if not EnsureEmptyDiagnosticTable(suite.testEntries, "guidedTestLists", "testEntries.guidedTestLists")
        or not EnsureEmptyDiagnosticTable(suite.testEntries, "uiTriggers", "testEntries.uiTriggers")
        or not EnsureEmptyDiagnosticTable(suite, "guidedTestLists", "guidedTestLists") then
        return
    end
    this.state.diagnostics = diagnostics
    this.state.diagnosticsReady = true
end

local function ValidateDependencies()
    assert(type(LibTimsUtilities) == "table", "LibTimsUtilities>=10100 did not load")
    assert(type(LibTimsUtilities.RegisterAddon) == "function", "LibTimsUtilities.RegisterAddon is unavailable")
    assert(type(LibTimsUtilities.UserWarning) == "function", "LibTimsUtilities.UserWarning is unavailable")
    assert(type(LibAddonMenu2) == "table", "LibAddonMenu-2.0>=43 did not load")
    assert(type(LibAddonMenu2.RegisterAddonPanel) == "function", "LibAddonMenu2.RegisterAddonPanel is unavailable")
    assert(type(LibAddonMenu2.RegisterOptionControls) == "function",
        "LibAddonMenu2.RegisterOptionControls is unavailable")
    assert(type(LibAddonMenu2.OpenToPanel) == "function", "LibAddonMenu2.OpenToPanel is unavailable")
    assert(type(ZO_SavedVars) == "table", "ESO SavedVariables API is unavailable")
    assert(type(ZO_SavedVars.NewAccountWide) == "function"
        and type(ZO_SavedVars.NewCharacterIdSettings) == "function",
        "ESO SavedVariables constructors are unavailable")
    assert(type(GetDisplayName) == "function", "ESO account-name API is unavailable")
    assert(type(GetCurrentCharacterId) == "function", "ESO character-ID API is unavailable")
    assert(type(CALLBACK_MANAGER) == "table" and type(CALLBACK_MANAGER.RegisterCallback) == "function"
        and type(CALLBACK_MANAGER.UnregisterCallback) == "function"
        and type(CALLBACK_MANAGER.FireCallbacks) == "function",
        "ESO callback manager APIs are unavailable")
    assert(type(GetUnitName) == "function" and type(ZO_PreHook) == "function"
        and type(ZO_PostHookHandler) == "function"
        and type(AcceptOfferedQuest) == "function" and type(AcceptSharedQuest) == "function"
        and type(GetOfferedQuestShareInfo) == "function" and type(GetOfferedQuestInfo) == "function"
        and type(GetChatterOption) == "function" and type(GetChatterFarewell) == "function"
        and type(SelectChatterOption) == "function" and type(ResetChatter) == "function"
        and type(CompleteQuest) == "function" and type(EndInteraction) == "function"
        and type(GetInteractionType) == "function" and type(IsUnderArrest) == "function"
        and type(IsInCyrodiil) == "function" and type(IsInImperialCity) == "function"
        and type(IsShiftKeyDown) == "function" and type(IsControlKeyDown) == "function"
        and type(IsAltKeyDown) == "function",
        "Required ESO conversation APIs are unavailable")
    assert(type(LORE_READER) == "table" and type(LORE_READER.Show) == "function"
        and type(SCENE_MANAGER) == "table" and type(GetLoreBookOverrideImageFromBookId) == "function"
        and type(GetGameTimeMilliseconds) == "function",
        "Required ESO book APIs are unavailable")
    assert(type(IsValidQuestIndex) == "function" and type(GetJournalQuestName) == "function"
        and type(MAX_JOURNAL_QUESTS) == "number" and MAX_JOURNAL_QUESTS > 0
        and type(CanAbandonJournalQuest) == "function"
        and type(AbandonQuest) == "function",
        "Required ESO quest APIs are unavailable")
end

local function GetAccountName()
    local accountName = GetDisplayName()
    assert(type(accountName) == "string" and accountName ~= "",
        "ESO account-name API returned an invalid name")
    return accountName
end

function this.ValidateSavedVariablesRoot(root)
    ValidateSavedVariablesRoot(root)
end

function this.PrepareSavedVariables()
    local root = _G[this.SettingsName]
    ValidateSavedVariablesRoot(root)
    NormalizeCurrentAccountProfiles(root, GetAccountName())
end

function this.ContainsName(name, list)
    for index = 1, #list do
        if list[index] == name then return true end
    end
    return false
end

function this.SelectProfile(account, character)
    if character.useAccountWideList then return account end
    return character
end

function this.GetSelectedProfile()
    return this.SelectProfile(this.state.accountWide, this.state.character)
end

function this.GetSelectedAutoRefuseList()
    return this.GetSelectedProfile().autoRefuse
end

function this.ShouldAutoRefuse(name, account, character)
    return account.enabled and this.ContainsName(name, this.SelectProfile(account, character).autoRefuse)
end

function this.GetSavedAccountProfiles()
    local root = _G[this.SettingsName]
    assert(type(root) == "table" and type(root.Default) == "table",
        "QuestBlocker saved profile namespace is unavailable")
    local profiles = root.Default[GetAccountName()]
    assert(type(profiles) == "table", "QuestBlocker current account profiles are unavailable")
    return profiles
end

function this.GetCopySources()
    local destination = this.GetSelectedAutoRefuseList()
    local entries = {}
    for key, profile in pairs(this.GetSavedAccountProfiles()) do
        if profile.autoRefuse ~= destination then
            local label = key == "$AccountWide" and "Account-wide"
                or profile["$LastCharacterName"] or ("Character " .. tostring(key))
            entries[#entries + 1] = { key = key, label = label }
        end
    end
    table.sort(entries, function(left, right)
        if left.label == right.label then return tostring(left.key) < tostring(right.key) end
        return left.label < right.label
    end)
    return entries
end

function this.ValidateCopySource(sourceKey, destination)
    assert(type(sourceKey) == "string" or (IsInteger(sourceKey) and sourceKey > 0),
        "Profile source key is invalid")
    local source = this.GetSavedAccountProfiles()[sourceKey]
    if type(source) ~= "table" or type(source.autoRefuse) ~= "table" then
        this.ReportError("The selected source profile is no longer available.")
        return nil
    end
    if destination ~= this.GetSelectedAutoRefuseList() then
        this.ReportError("The selected destination profile has changed.")
        return nil
    end
    if source.autoRefuse == destination then
        this.ReportError("Choose a different source profile.")
        return nil
    end
    ValidateProfile(source, sourceKey == "$AccountWide", "QuestBlocker copy source")
    ValidateNameList(destination, "QuestBlocker copy destination")
    return source
end

function this.SendMessage(category, message)
    assert(MESSAGE_CATEGORIES[category], "Unknown QuestBlocker message category")
    assert(type(message) == "string" and message ~= "", "QuestBlocker message must be non-empty")
    local destinations = this.state.accountWide.messages[category]
    local chatMessage = destinations.chat and message or nil
    local hudAlert = destinations.hud and message or nil
    if chatMessage ~= nil or hudAlert ~= nil then
        LibTimsUtilities.UserWarning(this.state.messageToken, chatMessage, hudAlert, true)
    end
end

function this.ReportError(message)
    this.SendMessage("error", message)
end

function this.SetEnabled(enabled)
    assert(type(enabled) == "boolean", "Enabled state must be a boolean")
    if this.state.accountWide.enabled == enabled then return end
    this.state.accountWide.enabled = enabled
    if not enabled then this.state.pendingDrops = {} end
    this.Books.Refresh()
    this.SendMessage("enabledChanged", this.DisplayName .. (enabled and " enabled." or " disabled."))
    this.Settings.Refresh()
end

function this.SetUseAccountWideList(useAccountWideList)
    assert(type(useAccountWideList) == "boolean", "List-scope setting must be a boolean")
    this.state.character.useAccountWideList = useAccountWideList
    this.Books.Refresh()
    this.Settings.RefreshCopySources()
    this.Settings.Refresh()
end

function this.SetMessageDestination(category, destination, enabled)
    assert(MESSAGE_CATEGORIES[category], "Unknown QuestBlocker message category")
    assert(destination == "hud" or destination == "chat", "Unknown QuestBlocker message destination")
    assert(type(enabled) == "boolean", "Message destination state must be a boolean")
    this.state.accountWide.messages[category][destination] = enabled
end

function this.AddAlways(name)
    assert(type(name) == "string" and name ~= "", "Quest name must be non-empty")
    local list = this.GetSelectedAutoRefuseList()
    if this.ContainsName(name, list) then return false end
    list[#list + 1] = name
    this.Settings.RefreshCopySources()
    this.Settings.Refresh()
    return true
end

function this.RemoveAlways(name)
    assert(type(name) == "string" and name ~= "", "Quest name must be non-empty")
    local list = this.GetSelectedAutoRefuseList()
    for index = #list, 1, -1 do
        if list[index] == name then
            table.remove(list, index)
            this.Settings.RefreshCopySources()
            this.Settings.Refresh()
            return true
        end
    end
    return false
end

-- The setting belongs to the givers, so it covers every quest of theirs, also those that are listed or learned later.
function this.SetSkipConversation(givers, skip)
    assert(type(skip) == "boolean", "Skip conversation must be a boolean")
    assert(#givers > 0, "Skip conversation needs a known quest giver")
    local talkNormally = this.GetSelectedProfile().talkNormally
    for _, giver in ipairs(givers) do talkNormally[giver] = not skip and true or nil end
    this.Settings.Refresh()
end

function this.SetSkipAllDialog(mode)
    assert(SKIP_ALL_DIALOG_MODES[mode], "Unknown Skip all dialog setting")
    this.GetSelectedProfile().skipAllDialog = mode
end

function this.SetSkipBooks(mode)
    assert(SKIP_BOOKS_MODES[mode], "Unknown Skip books setting")
    this.GetSelectedProfile().skipBooks = mode
    this.Books.Refresh()
end

function this.SetListSort(sort)
    assert(LIST_SORTS[sort], "Unknown Auto-Refuse list order")
    this.state.accountWide.listSort = sort
    this.Settings.Refresh()
end

function this.SetPauseKey(key)
    assert(PAUSE_KEYS[key], "Unknown Hold to pause QuestBlocker key")
    this.state.accountWide.pauseKey = key
end

function this.SetSectionOpen(section, isOpen)
    assert(type(isOpen) == "boolean", "Settings expander state must be a boolean")
    this.state.accountWide.closedSections[section] = not isOpen and true or nil
end

function this.ToggleGiverOpen(giver)
    assert(type(giver) == "string" and giver ~= "", "Quest giver must be non-empty")
    local closedGivers = this.state.accountWide.closedGivers
    closedGivers[giver] = not closedGivers[giver] and true or nil
    this.Settings.Refresh()
end

-- destination is the selected Auto-Refuse list. It identifies the profile, as the game wraps the profiles themselves.
function this.CopyProfile(sourceKey, destination)
    local source = this.ValidateCopySource(sourceKey, destination)
    if source == nil then return false end
    local profile = this.GetSelectedProfile()
    for _, field in ipairs(SWITCHED_FIELDS) do
        local value = source[field]
        profile[field] = type(value) == "table" and ZO_DeepTableCopy(value) or value
    end
    this.Books.Refresh()
    this.Settings.RefreshCopySources()
    this.Settings.Refresh()
    return true
end

function this.RefreshActiveQuests()
    local active = {}
    for journalIndex = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(journalIndex) then
            local name = GetJournalQuestName(journalIndex)
            if type(name) == "string" and name ~= "" then
                active[#active + 1] = { name = name, journalIndex = journalIndex }
            else
                this.ReportError("An active quest name is unavailable; it was omitted from the list.")
            end
        end
    end
    table.sort(active, function(left, right)
        if left.name == right.name then return left.journalIndex < right.journalIndex end
        return left.name < right.name
    end)
    this.state.activeQuests = active
    if this.state.loaded then this.Settings.Refresh() end
    return true
end

function this.HandleQuestAdded(_, journalIndex, eventQuestName)
    if type(journalIndex) ~= "number" or not IsValidQuestIndex(journalIndex) then
        this.ReportError("The newly acquired quest index is unavailable; no quest was abandoned.")
        this.RefreshActiveQuests()
        return
    end
    if type(eventQuestName) ~= "string" or eventQuestName == "" then
        this.ReportError("The newly acquired quest name is unavailable; no quest was abandoned.")
        this.RefreshActiveQuests()
        return
    end
    local journalName = GetJournalQuestName(journalIndex)
    if type(journalName) ~= "string" or journalName == "" or journalName ~= eventQuestName then
        this.ReportError("The newly acquired quest name could not be verified; no quest was abandoned.")
        this.RefreshActiveQuests()
        return
    end
    this.Conversations.OnJournalChanged()
    this.Conversations.LearnGiver(journalName)
    if this.ShouldAutoRefuse(journalName, this.state.accountWide, this.state.character)
        and not this.Conversations.IsPaused() then
        if this.state.conversation ~= nil then
            this.state.pendingDrops[journalIndex] = journalName
        elseif not CanAbandonJournalQuest(journalIndex) then
            this.ReportError("A quest cannot be abandoned: " .. journalName)
        else
            AbandonQuest(journalIndex)
            this.SendMessage("questDrop", journalName .. " was abandoned because it is on the Auto-Refuse list.")
        end
    end
    this.RefreshActiveQuests()
end

function this.DropNow(journalIndex, expectedName)
    if type(journalIndex) ~= "number" or not IsValidQuestIndex(journalIndex) then
        this.ReportError("That quest is no longer active.")
        return false
    end
    if type(expectedName) ~= "string" or expectedName == "" then
        this.ReportError("The selected quest name is unavailable.")
        return false
    end
    local journalName = GetJournalQuestName(journalIndex)
    if type(journalName) ~= "string" or journalName == "" or journalName ~= expectedName then
        this.ReportError("The selected quest changed; refresh the settings panel and try again.")
        return false
    end
    if not CanAbandonJournalQuest(journalIndex) then
        this.ReportError("That quest cannot be abandoned.")
        return false
    end
    AbandonQuest(journalIndex)
    this.SendMessage("questDrop", journalName .. " was abandoned.")
    this.RefreshActiveQuests()
    return true
end

function this.ToggleEnabled()
    this.SetEnabled(not this.state.accountWide.enabled)
end

function this.NextQuest()
    if not this.state.accountWide.enabled then return end
    FOCUSED_QUEST_TRACKER:AssistNext()
end

local function GetPreviousQuestIndex(currentQuestIndex)
    local quests = QUEST_JOURNAL_MANAGER.quests
    for index = 1, #quests do
        if quests[index].questIndex == currentQuestIndex then
            local previous = index == 1 and #quests or index - 1
            return quests[previous].questIndex
        end
    end
end

function this.PreviousQuest()
    if not this.state.accountWide.enabled then return end
    local tracker = FOCUSED_QUEST_TRACKER
    local assisted = tracker.assistedData
    if not assisted then return end
    local previousQuestIndex = GetPreviousQuestIndex(assisted.arg1)
    if previousQuestIndex and tracker:BeginTracking(TRACK_TYPE_QUEST, previousQuestIndex) then
        CALLBACK_MANAGER:FireCallbacks("QuestTrackerUpdatedOnScreen")
    end
end

function this.OpenSettings()
    LibAddonMenu2:OpenToPanel(this.Settings.panel)
end

local function OnQuestRemoved(_, _, journalIndex)
    -- The other quests keep their journal slots, so only a drop waiting for this slot is out of date.
    this.state.pendingDrops[journalIndex] = nil
    this.Conversations.OnJournalChanged()
    this.RefreshActiveQuests()
end

local function OnChatterEnd()
    this.Conversations.OnEnded()
    if next(this.state.pendingDrops) == nil then return end
    local pending = this.state.pendingDrops
    this.state.pendingDrops = {}
    local indices = {}
    for journalIndex in pairs(pending) do indices[#indices + 1] = journalIndex end
    table.sort(indices, function(left, right) return left > right end)
    for _, journalIndex in ipairs(indices) do
        local name = pending[journalIndex]
        if this.ShouldAutoRefuse(name, this.state.accountWide, this.state.character) then
            if not IsValidQuestIndex(journalIndex) or GetJournalQuestName(journalIndex) ~= name then
                this.ReportError("A queued quest could not be verified; no quest was abandoned.")
            elseif not CanAbandonJournalQuest(journalIndex) then
                this.ReportError("A queued quest cannot be abandoned: " .. name)
            else
                AbandonQuest(journalIndex)
                this.SendMessage("questDrop", name .. " was abandoned because it is on the Auto-Refuse list.")
            end
        end
    end
    this.RefreshActiveQuests()
end

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= this.Name then return end
    EVENT_MANAGER:UnregisterForEvent(this.Name, eventCode)
    ValidateDependencies()
    this.PrepareSavedVariables()
    this.state.accountWide = ZO_SavedVars:NewAccountWide(
        this.SettingsName, SCHEMA_VERSION, nil, ACCOUNT_DEFAULTS)
    this.state.character = ZO_SavedVars:NewCharacterIdSettings(
        this.SettingsName, SCHEMA_VERSION, nil, CHARACTER_DEFAULTS)
    ValidateProfile(this.state.accountWide, true, "QuestBlocker account profile")
    ValidateProfile(this.state.character, false, "QuestBlocker character profile")
    NormalizeProfile(this.state.accountWide, true)
    NormalizeProfile(this.state.character, false)
    this.state.messageToken = LibTimsUtilities.RegisterAddon(this.DisplayName, function() return false end)
    assert(this.state.messageToken ~= nil, "LibTimsUtilities.RegisterAddon returned no token")
    InitializeDiagnostics()
    ZO_CreateStringId("SI_BINDING_NAME_QuestBlocker_PreviousQuest", "Previous Quest")
    ZO_CreateStringId("SI_BINDING_NAME_QuestBlocker_NextQuest", "Next Quest")
    ZO_CreateStringId("SI_BINDING_NAME_QuestBlocker_ToggleEnabled", "Toggle Enabled")
    ZO_CreateStringId("SI_BINDING_NAME_QuestBlocker_OpenSettings", "Open Settings")
    ZO_CreateStringId("SI_BINDING_NAME_QuestBlocker_Debug", "Debug Key")
    this.Settings.Initialize()
    this.Conversations.Initialize()
    this.Books.Refresh()
    this.state.loaded = true
    this.RefreshActiveQuests()
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_QUEST_ADDED, this.HandleQuestAdded)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_QUEST_REMOVED, OnQuestRemoved)
    EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_CHATTER_END, OnChatterEnd)
end

EVENT_MANAGER:RegisterForEvent(this.Name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
