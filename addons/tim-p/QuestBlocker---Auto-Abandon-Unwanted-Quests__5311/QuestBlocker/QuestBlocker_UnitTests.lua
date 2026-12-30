local this = QuestBlocker
this.reviewtests = {}
local reviewtests = this.reviewtests

local function TestExactQuestMatching()
    local list = { "A Quest", "Quest .*", "Localized Quest" }
    assert(this.ContainsName("A Quest", list))
    assert(this.ContainsName("Quest .*", list))
    assert(not this.ContainsName("Quest Anything", list))
    assert(not this.ContainsName("a Quest", list))
end

local function TestAutoRefuseSelection()
    local account = { enabled = true, autoRefuse = { "Shared Quest" } }
    local character = { useAccountWideList = true, autoRefuse = { "Character Quest" } }
    assert(this.ShouldAutoRefuse("Shared Quest", account, character))
    assert(not this.ShouldAutoRefuse("Character Quest", account, character))
    character.useAccountWideList = false
    assert(this.ShouldAutoRefuse("Character Quest", account, character))
    assert(not this.ShouldAutoRefuse("Shared Quest", account, character))
    account.enabled = false
    assert(not this.ShouldAutoRefuse("Character Quest", account, character))
end

local function TestSavedQuestListValidation()
    local profile = { version = 1, useAccountWideList = false, autoRefuse = { "Quest" } }
    local root = { Default = { SyntheticAccount = { [1] = profile } } }
    this.ValidateSavedVariablesRoot(root)
    profile.autoRefuse[2] = "Quest"
    assert(not pcall(this.ValidateSavedVariablesRoot, root))
end

local function TestPauseKeyValidation()
    local profile = { version = 1 }
    local root = { Default = { SyntheticAccount = { ["$AccountWide"] = profile } } }
    for _, key in ipairs({ "shift", "ctrl", "alt", "none" }) do
        profile.pauseKey = key
        this.ValidateSavedVariablesRoot(root)
    end
    profile.pauseKey = "space"
    assert(not pcall(this.ValidateSavedVariablesRoot, root))
end

local function TestSkippedGivers()
    local account = {
        enabled = true,
        autoRefuse = { "Ticked", "Unticked" },
        talkNormally = { Both = true, Former = true },
        skipAllDialog = "none",
        questGivers = { Ticked = { "One", "Both" }, Unticked = { "Both" }, Unlisted = { "Other", "Former" } },
    }
    local character = { useAccountWideList = true, autoRefuse = {}, talkNormally = {}, skipAllDialog = "all" }
    local function Skips(speaker, isPvp)
        return this.Conversations.ShouldSkip(speaker, account, character, isPvp)
    end
    assert(Skips("One", false) and not Skips("Both", false) and not Skips("Other", true) and not Skips(nil, true))
    account.skipAllDialog = "pvp"
    assert(Skips("Other", true) and not Skips("Other", false) and not Skips("Both", true))
    account.skipAllDialog = "all"
    assert(Skips("Other", false) and Skips(nil, false) and not Skips("Both", false) and not Skips("Former", false))
    character.useAccountWideList = false
    assert(Skips("Both", false))
    account.enabled = false
    assert(not Skips("One", false) and not Skips("Other", true))
end

local function TestConversationChoices()
    local function Choose(page, picked)
        local action, index = this.Conversations.ChooseAction(page, picked or {})
        return index and (action .. index) or action
    end
    local talk = { kind = CHATTER_START_TALK, key = "talk" }
    local oldTalk = { kind = CHATTER_TALK_CHOICE, key = "old", chosenBefore = true }
    local red = { kind = CHATTER_START_TALK, key = "red", isRed = true }
    local quest = { kind = CHATTER_START_NEW_QUEST_BESTOWAL, key = "quest", chosenBefore = true }
    local handIn = { kind = CHATTER_START_COMPLETE_QUEST, key = "hand-in" }
    local shop = { kind = CHATTER_START_SHOP, key = "shop" }
    local boat = { kind = CHATTER_TALK_CHOICE, key = "boat", isTravel = true }
    local bounty = { kind = CHATTER_TALK_CHOICE_PAY_BOUNTY, key = "bounty" }
    assert(Choose({ choices = { talk, shop, quest, handIn } }) == "pick4")
    assert(Choose({ choices = { talk, shop, quest } }, { quest = true }) == "pick3")
    assert(Choose({ choices = { talk, shop } }) == "leave")
    assert(Choose({ choices = { talk, boat } }) == "leave" and Choose({ choices = { boat, quest } }) == "pick2")
    assert(Choose({ choices = { oldTalk, bounty, talk } }) == "pick3")
    assert(Choose({ choices = { oldTalk, talk } }, { talk = true }) == "pick1")
    assert(Choose({ choices = { talk, bounty } }, { talk = true }) == "leave")
    assert(Choose({ choices = { talk } }, { talk = true }) == "close")
    assert(Choose({ choices = { talk }, canGoBack = true }, { talk = true }) == "start")
    assert(Choose({ choices = { handIn, quest, red } }) == "leave")
    assert(Choose({ choices = { quest }, isFarewellRed = true }) == "leave")
    assert(Choose({ choices = { quest }, isWaiting = true }) == "leave")
    assert(Choose({ choices = {} }) == "close")
end

local function TestSkippedBooks()
    local account = { enabled = true, skipBooks = "all" }
    local character = { useAccountWideList = true, skipBooks = "notQuest" }
    assert(this.Books.GetMode(account, character) == "all")
    character.useAccountWideList = false
    assert(this.Books.GetMode(account, character) == "notQuest")
    account.enabled = false
    assert(this.Books.GetMode(account, character) == "none")
    local IsQuestBook = this.Books.IsQuestBook
    assert(IsQuestBook("notQuest", 5000, 3000) and IsQuestBook("notQuest", 5000, 7000))
    assert(not IsQuestBook("notQuest", 5000, 2999) and not IsQuestBook("notQuest", 5000, 7001))
    assert(not IsQuestBook("notQuest", 5000, nil) and not IsQuestBook("all", 5000, 5000))
end

local function TestAutoRefuseRows()
    local profile = { autoRefuse = { "D", "A", "B", "E" }, talkNormally = { Two = true } }
    local questGivers = { A = { "Two", "One" }, B = { "Two" }, D = { "Two" }, Unlisted = { "Zed" } }
    local closedGivers = {}
    local function Rows(sort)
        local parts = {}
        for _, row in ipairs(this.Settings.BuildListRows(profile, questGivers, sort, closedGivers)) do
            parts[#parts + 1] = (row.heading and ("[" .. row.heading .. "]") or row.questName)
                .. (row.givers and (":" .. table.concat(row.givers, "+")) or "")
        end
        return table.concat(parts, " ")
    end
    assert(Rows("name") == "A:Two+One B:Two D:Two E:")
    assert(Rows("giver") == "[ONE (1)]:One A [TWO (3)]:Two A B D [QUEST GIVER NOT KNOWN YET (1)]: E")
    closedGivers.Two = true
    assert(Rows("giver") == "[ONE (1)]:One A [TWO (3)]:Two [QUEST GIVER NOT KNOWN YET (1)]: E")
    assert(Rows("name") == "A:Two+One B:Two D:Two E:")
end

function this.GetReleaseTests()
    return {
        { name = "Exact quest-name matching", run = TestExactQuestMatching },
        { name = "Auto-Refuse profile selection", run = TestAutoRefuseSelection },
        { name = "Saved quest-list validation", run = TestSavedQuestListValidation },
        { name = "Hold to pause QuestBlocker choices", run = TestPauseKeyValidation },
        { name = "Which quest givers are skipped", run = TestSkippedGivers },
        { name = "Choices in a skipped conversation", run = TestConversationChoices },
        { name = "Which books are skipped", run = TestSkippedBooks },
        { name = "Auto-Refuse list by name and by quest giver", run = TestAutoRefuseRows },
    }
end

local function RunTests()
    local tests = this.GetReleaseTests()
    assert(type(tests) == "table" and #tests > 0, "Release Test Suite must contain tests")
    local passed = 0
    local failures = {}
    for _, test in ipairs(tests) do
        local ok, detail = pcall(test.run)
        if ok then
            passed = passed + 1
            d("[" .. this.DisplayName .. "] PASS: " .. test.name)
        else
            d("[" .. this.DisplayName .. "] FAIL: " .. test.name .. " - " .. tostring(detail))
            failures[#failures + 1] = test.name .. ": " .. tostring(detail)
        end
    end
    d("[" .. this.DisplayName .. "] Release Test Suite: " .. tostring(passed) .. "/" .. tostring(#tests) .. " tests passed.")
    return passed, #tests, failures
end

function this.RunReleaseTestSuite()
    if not this.state.diagnosticsReady then
        d("[" .. this.DisplayName .. "] Release Test Suite cannot run because diagnostics data is malformed.")
        return false, 0, 0
    end
    local suite = this.state.diagnostics.releaseSuite
    if suite.testReportsReviewId ~= nil and type(suite.testReports) == "string"
        and suite.testReports:match(" | IN PROGRESS$") then
        d("[" .. this.DisplayName .. "] The standalone suite replaces the unfinished Test Project review.")
    end
    suite.testReportsReviewId = nil
    suite.testReportsApiVersion = nil
    suite.testReports = GetTimeStamp() .. " | " .. this.Version .. " | IN PROGRESS"
    local passed, total = RunTests()
    suite.testReports = GetTimeStamp() .. " | " .. this.Version
        .. " | " .. tostring(passed) .. "/" .. tostring(total) .. " tests passed"
    return passed == total, passed, total
end

local function ValidateReviewId(reviewId)
    assert(type(reviewId) == "string" and reviewId ~= "", "reviewId must be a non-empty string")
end

local function ValidateApiVersion(apiVersion)
    assert(type(apiVersion) == "number" and apiVersion % 1 == 0 and apiVersion > 0,
        "apiVersion must be a positive integer")
end

function reviewtests.SetRemote(remote)
    assert(type(remote) == "table" and type(remote.advanceTestEntry) == "function",
        "review-test remote must provide advanceTestEntry")
    reviewtests.remote = remote
end

function reviewtests.beginReviewProgress(reviewId, apiVersion)
    ValidateReviewId(reviewId)
    ValidateApiVersion(apiVersion)
    assert(this.state.diagnosticsReady, "Release-suite diagnostics are unavailable")
    local suite = this.state.diagnostics.releaseSuite
    assert(suite.testReportsReviewId ~= reviewId
        and (suite.unitSuite == nil or suite.unitSuite.reviewId ~= reviewId),
        "reviewId must not match retained review data")
    suite.testReportsReviewId = reviewId
    suite.testReportsApiVersion = apiVersion
    suite.testReports = GetTimeStamp() .. " | " .. this.Version .. " | IN PROGRESS"
end

function reviewtests.TriggerUnitTests(reviewId)
    ValidateReviewId(reviewId)
    assert(this.state.diagnosticsReady, "Release-suite diagnostics are unavailable")
    local suite = this.state.diagnostics.releaseSuite
    if suite.testReportsReviewId ~= reviewId then return end
    assert(type(suite.testReports) == "string" and suite.testReports:match(" | IN PROGRESS$"),
        "Review progress is not in progress")
    local remote = reviewtests.remote
    assert(type(remote) == "table" and type(remote.advanceTestEntry) == "function",
        "Review-test remote is unavailable")
    local passed, total, failures = RunTests()
    if suite.testReportsReviewId ~= reviewId or reviewtests.remote ~= remote then return end
    suite.unitSuite = { reviewId = reviewId, passed = passed, total = total, failures = failures }
    remote.advanceTestEntry("unitTests")
end

function reviewtests.writeReviewProgress(reviewId, apiVersion, passed, total)
    ValidateReviewId(reviewId)
    ValidateApiVersion(apiVersion)
    assert(this.state.diagnosticsReady, "Release-suite diagnostics are unavailable")
    local suite = this.state.diagnostics.releaseSuite
    assert(suite.testReportsReviewId == reviewId and suite.testReportsApiVersion == apiVersion,
        "Review progress metadata does not match the active report")
    assert(type(suite.testReports) == "string" and suite.testReports:match(" | IN PROGRESS$"),
        "Review progress is not in progress")
    local result = suite.unitSuite
    assert(type(result) == "table" and result.reviewId == reviewId
        and result.passed + #result.failures == result.total,
        "The active review has no complete unit-suite outcome")
    local expectedPassed = result.passed == result.total and #result.failures == 0 and 1 or 0
    assert(total == 1 and passed == expectedPassed, "Review progress counts do not match the unit suite")
    suite.testReports = GetTimeStamp() .. " | " .. this.Version
        .. " | " .. tostring(passed) .. "/" .. tostring(total) .. " tests passed | COMPLETE"
end

function this.Debug()
    this.RunReleaseTestSuite()
end
