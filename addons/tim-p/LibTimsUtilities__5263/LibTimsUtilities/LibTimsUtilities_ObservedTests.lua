local lib = LibTimsUtilities
local reviewtests = lib.reviewtests
local first, second, duplicateDebugFirst, duplicateQuietFirst, duplicateDebug, duplicateQuiet, registrations
local debugFirst, debugSecond
local running = false
local generation = 0
local completionCallback
local capturedOutputs
local chatHooked, hudHooked = false, false
local activeAttempt

local tests = {
    {
        id = "messaging",
        name = "Messaging",
        watchTag = "[LTU-MSG]",
        instructions = "Check chat and HUD are readable and do not overlap.",
        expectedChat = {
            "|cFFFFFFLTU Test A: |r1 - Normal chat [LTU-MSG]",
            "|cFFEB3BLTU Test A: |r3 - Warning chat [LTU-MSG]",
            "|cFF5252LTU Test A: |r6 - Error chat [LTU-MSG]",
            "|c4FC3F7LTU Test A (DEBUG):|r 8 - Debug chat [LTU-MSG]",
            "|cFFFFFF11 - Normal chat: |rDuplicate [LTU-MSG]",
            "|cFF980013 - Orange duplicate: |r[DUPLICATE BLOCKED] Duplicate [LTU-MSG]",
            "|cFFFFFF16 - Normal chat: |rDuplicate [LTU-MSG]",
            "|c888888[18 - Grey duplicate Dupe Suppressed]:|r Duplicate [LTU-MSG]",
        },
        expectedHud = {
            { text = "|cFFFFFF2 - Small white [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFFEB3B4 - Small yellow [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFFFFFF5 - Small white [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFF52527 - Small red [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cff0000(DEBUG)|cFFFFFF9 - Small white, red DEBUG [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFFFFFF10 - Medium white [LTU-MSG]|r", category = CSA_CATEGORY_MAJOR_TEXT },
            { text = "|cFFFFFF12 - Small white [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFF9800[DUP] 14 - Small orange [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
            { text = "|cFFFFFF15 - Large white [LTU-MSG]|r", category = CSA_CATEGORY_LARGE_TEXT },
            { text = "|cFFFFFF17 - Small white [LTU-MSG]|r", category = CSA_CATEGORY_SMALL_TEXT },
        },
        stopOnFailure = false,
        steps = {
            { 0, function()
                lib.UserMessage(first, "1 - Normal chat [LTU-MSG]", "2 - Small white [LTU-MSG]")
                lib.UserWarning(first, "3 - Warning chat [LTU-MSG]", "4 - Small yellow [LTU-MSG]")
            end },
            { 1500, function() lib.ShowAlertSmall("|cFFFFFF5 - Small white [LTU-MSG]|r") end },
            { 3000, function() lib.ShowAlertSmall("|cFFFFFFWait...|r") end },
            { 4501, function()
                lib.UserError(first, "6 - Error chat [LTU-MSG]", "7 - Small red [LTU-MSG]")
                lib.DebugMessage(first, "8 - Debug chat [LTU-MSG]", "9 - Small white, red DEBUG [LTU-MSG]")
                lib.DebugMessage(second, "19 - SHOULD NOT APPEAR: other debug chat [LTU-MSG]",
                    "20 - SHOULD NOT APPEAR: other debug HUD [LTU-MSG]")
                debugFirst = false
                lib.DebugMessage(first, "21 - SHOULD NOT APPEAR: disabled debug chat [LTU-MSG]",
                    "22 - SHOULD NOT APPEAR: disabled debug HUD [LTU-MSG]")
            end },
            { 6001, function() lib.ShowAlertMedium("|cFFFFFF10 - Medium white [LTU-MSG]|r") end },
            { 7501, function() lib.ShowAlertSmall("|cFFFFFFWait...|r") end },
            { 9002, function()
                lib.UserMessage(duplicateDebugFirst, "Duplicate [LTU-MSG]", "12 - Small white [LTU-MSG]")
                lib.UserMessage(duplicateDebug, "Duplicate [LTU-MSG]", "14 - Small orange [LTU-MSG]")
            end },
            { 10502, function() lib.ShowAlertLarge("|cFFFFFF15 - Large white [LTU-MSG]|r") end },
            { 12002, function() lib.ShowAlertSmall("|cFFFFFFWait...|r") end },
            { 13503, function()
                lib.UserMessage(duplicateQuietFirst, "Duplicate [LTU-MSG]", "17 - Small white [LTU-MSG]")
                lib.UserMessage(duplicateQuiet, "Duplicate [LTU-MSG]", "23 - SHOULD NOT APPEAR: duplicate HUD [LTU-MSG]")
            end },
        },
        markerAt = 15003,
    },
}

local function IsValidReviewResult(result)
    if type(result) ~= "table" or type(result.reviewId) ~= "string" or result.reviewId == ""
        or type(result.passed) ~= "number" or result.passed % 1 ~= 0 or result.passed < 0
        or type(result.total) ~= "number" or result.total % 1 ~= 0 or result.total < 1
        or result.passed > result.total or type(result.failures) ~= "table" then
        return false
    end
    for index = 1, #result.failures do
        if type(result.failures[index]) ~= "string" or result.failures[index] == "" then return false end
    end
    for index in pairs(result.failures) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #result.failures then
            return false
        end
    end
    return #result.failures <= result.total - result.passed
end

local function ReviewTestEntries()
    return {
        guidedTestLists = {
            {
                id = "messaging",
                label = tests[1].name,
                guidedTests = {
                    {
                        stepNumber = 1,
                        label = tests[1].instructions,
                        actions = { "run", "pass", "fail" },
                    },
                    {
                        stepNumber = 2,
                        label = "In the picker, select an icon and change its colour. Did both actions work as expected?",
                        actions = { "pass", "fail" },
                        triggerId = "picker",
                    },
                },
            },
        },
        uiTriggers = {
            { id = "picker", label = "Open picker" },
        },
    }
end

function lib.InitializeReviewTestData()
    local releaseSuite = lib.Diagnostics.releaseSuite
    releaseSuite.testEntries = ReviewTestEntries()
    if type(releaseSuite.guidedTestLists) ~= "table" then
        if releaseSuite.guidedTestLists ~= nil then
            d("LibTimsUtilities diagnostics guidedTestLists are malformed; replacing that field.")
        end
        releaseSuite.guidedTestLists = {}
    else
        for id, result in pairs(releaseSuite.guidedTestLists) do
            if type(id) ~= "string" or id == "" or not IsValidReviewResult(result) then
                d("LibTimsUtilities diagnostics contain a malformed guided test result; preserving it.")
            end
        end
    end
    if releaseSuite.unitSuite ~= nil and not IsValidReviewResult(releaseSuite.unitSuite) then
        d("LibTimsUtilities diagnostics unitSuite is malformed; preserving it.")
    end
    if releaseSuite.testReportsReviewId ~= nil
        and (type(releaseSuite.testReportsReviewId) ~= "string" or releaseSuite.testReportsReviewId == "") then
        d("LibTimsUtilities diagnostics testReportsReviewId is malformed; preserving it.")
    end
    if releaseSuite.testReportsApiVersion ~= nil
        and (type(releaseSuite.testReportsApiVersion) ~= "number"
            or releaseSuite.testReportsApiVersion % 1 ~= 0 or releaseSuite.testReportsApiVersion < 1) then
        d("LibTimsUtilities diagnostics testReportsApiVersion is malformed; preserving it.")
    end
end

function reviewtests.SetRemote(remote)
    assert(type(remote) == "table" and type(remote.advanceTestEntry) == "function",
        "Review-test remote must provide advanceTestEntry")
    if reviewtests.remote ~= remote then
        activeAttempt = nil
        capturedOutputs = nil
    end
    reviewtests.remote = remote
end

local function IsObservedMessage(text)
    return capturedOutputs ~= nil and type(text) == "string"
        and (text:find(capturedOutputs.watchTag, 1, true) ~= nil or text == "|c00FF00TEST OVER|r")
end

local function InstallObservationHooks()
    if not chatHooked then
        local original = ZO_PreHook(CHAT_ROUTER, "AddDebugMessage", function(_, text)
            if capturedOutputs and IsObservedMessage(text) then
                capturedOutputs.chat[#capturedOutputs.chat + 1] = text
            end
        end)
        assert(type(original) == "function", "Chat output hook is unavailable")
        chatHooked = true
    end
    if not hudHooked then
        local original = ZO_PreHook(CENTER_SCREEN_ANNOUNCE, "DisplayMessage", function(_, params)
            if capturedOutputs then
                local text = params:GetMainText()
                if IsObservedMessage(text) then
                    capturedOutputs.hud[#capturedOutputs.hud + 1] = {
                        text = text,
                        category = params:GetCategory(),
                    }
                end
            end
        end)
        assert(type(original) == "function", "HUD output hook is unavailable")
        hudHooked = true
    end
end

local function CompareOutputs(test, actual)
    for _, channel in ipairs({ "chat", "hud" }) do
        local expected = channel == "chat" and test.expectedChat or test.expectedHud
        if channel == "hud" then
            expected = { unpack(expected) }
            expected[#expected + 1] = {
                text = "|c00FF00TEST OVER|r",
                category = CSA_CATEGORY_SMALL_TEXT,
            }
        end
        local received = actual[channel]
        for position = 1, math.max(#expected, #received) do
            local want, got = expected[position], received[position]
            if channel == "hud" then
                if want and got and want.text == got.text and want.category == got.category then
                    want, got = nil, nil
                else
                    want = want and string.format("%s (category %s)", want.text, tostring(want.category)) or nil
                    got = got and string.format("%s (category %s)", got.text, tostring(got.category)) or nil
                end
            end
            if want ~= got then
                return string.format("%s item %d: expected %q; got %q",
                    channel, position, tostring(want), tostring(got))
            end
        end
    end
end

local function ValidateReviewId(reviewId)
    assert(type(reviewId) == "string" and reviewId ~= "", "reviewId must be a non-empty string")
end

local function FindGuidedTest(guidedTestId)
    for _, list in ipairs(lib.Diagnostics.releaseSuite.testEntries.guidedTestLists) do
        for _, step in ipairs(list.guidedTests) do
            if guidedTestId == list.id .. "." .. step.stepNumber then return list, step end
        end
    end
end

local function IsActiveAttempt(attempt)
    return activeAttempt == attempt and reviewtests.remote == attempt.remote
end

local function SaveGuidedResult(attempt, passed, failure)
    local results = lib.Diagnostics.releaseSuite.guidedTestLists
    local result = results[attempt.listId]
    assert(result.reviewId == attempt.reviewId, "Guided result review ID changed during a run")
    if passed then
        result.passed = result.passed + 1
    else
        result.failures[#result.failures + 1] = failure
    end
    attempt.recorded = true
    activeAttempt = nil
    attempt.remote.advanceTestEntry(attempt.guidedTestId)
end

function reviewtests.TriggerUI(triggerId)
    assert(type(triggerId) == "string" and triggerId ~= "", "triggerId must be a non-empty string")
    assert(triggerId == "picker", "Unknown review UI trigger: " .. triggerId)
    lib.IconPicker.Open(
        GuiRoot,
        "Private picker test",
        "esoui/art/icons/item_generic_coinbag.dds",
        { 0.2, 0.6, 1, 1 },
        function(icon) d("LibTimsUtilities picker selected: " .. tostring(icon)) end,
        function() d("LibTimsUtilities picker cancelled") end
    )
end

function reviewtests.TriggerTestStep(reviewId, guidedTestId)
    ValidateReviewId(reviewId)
    assert(type(guidedTestId) == "string" and guidedTestId ~= "",
        "guidedTestId must be a non-empty string")
    local list, step = FindGuidedTest(guidedTestId)
    assert(list ~= nil and step ~= nil, "Unknown guided test: " .. guidedTestId)
    local remote = reviewtests.remote
    assert(type(remote) == "table" and type(remote.advanceTestEntry) == "function",
        "Review-test remote is unavailable")

    if activeAttempt then
        local previous = activeAttempt
        activeAttempt = nil
        if previous.state == "running" then lib.CancelObservedTest() end
    end

    local results = lib.Diagnostics.releaseSuite.guidedTestLists
    if step.stepNumber == 1 then
        results[list.id] = { reviewId = reviewId, passed = 0, total = #list.guidedTests, failures = {} }
    elseif not results[list.id] or results[list.id].reviewId ~= reviewId then
        results[list.id] = { reviewId = reviewId, passed = 0, total = #list.guidedTests, failures = {} }
    end

    local attempt = {
        reviewId = reviewId,
        guidedTestId = guidedTestId,
        listId = list.id,
        remote = remote,
        state = step.triggerId and "opening-trigger" or "running",
    }
    activeAttempt = attempt
    if step.triggerId then
        local ok, failure = pcall(reviewtests.TriggerUI, step.triggerId)
        if not ok then
            attempt.state = "automatic-failure"
            return reviewtests.onFail(reviewId, guidedTestId, "UI trigger failed: " .. tostring(failure))
        end
        attempt.state = "ready"
        return true
    end
    InstallObservationHooks()
    capturedOutputs = { chat = {}, hud = {}, watchTag = tests[1].watchTag }

    local function OnComplete(ok, reason, metadata)
        if not IsActiveAttempt(attempt) or attempt.recorded then return end
        local outputs = capturedOutputs
        capturedOutputs = nil
        if not ok then
            attempt.state = "automatic-failure"
            reviewtests.onFail(reviewId, guidedTestId, "Test error: " .. tostring(reason))
            return
        end
        if type(metadata) ~= "table" or type(metadata.rateLimitHit) ~= "boolean" then
            attempt.state = "automatic-failure"
            reviewtests.onFail(reviewId, guidedTestId, "Test returned invalid rate-limit diagnostics.")
            return
        end
        if metadata.rateLimitHit then
            attempt.state = "automatic-failure"
            reviewtests.onFail(reviewId, guidedTestId, "Rate limit hit")
            return
        end
        local mismatch = CompareOutputs(tests[1], outputs or { chat = {}, hud = {} })
        if mismatch then
            attempt.state = "automatic-failure"
            reviewtests.onFail(reviewId, guidedTestId, mismatch)
            return
        end
        attempt.state = "ready"
    end

    local ok, failure = pcall(lib.RunObservedTest, "messaging", OnComplete)
    if not ok and IsActiveAttempt(attempt) then
        capturedOutputs = nil
        attempt.state = "automatic-failure"
        reviewtests.onFail(reviewId, guidedTestId, "Test error: " .. tostring(failure))
        return false, tostring(failure)
    end
    return true
end

function reviewtests.onPass(reviewId, guidedTestId)
    ValidateReviewId(reviewId)
    assert(type(guidedTestId) == "string" and guidedTestId ~= "",
        "guidedTestId must be a non-empty string")
    local attempt = activeAttempt
    if not attempt or not IsActiveAttempt(attempt)
        or attempt.reviewId ~= reviewId or attempt.guidedTestId ~= guidedTestId then
        return false, "The guided test attempt is no longer active."
    end
    if attempt.state == "running" then
        return false, "The automatic check is still running."
    end
    if attempt.state ~= "ready" then
        return false, "The automatic check did not pass."
    end
    SaveGuidedResult(attempt, true)
    return true
end

function reviewtests.onFail(reviewId, guidedTestId, text)
    ValidateReviewId(reviewId)
    assert(type(guidedTestId) == "string" and guidedTestId ~= "",
        "guidedTestId must be a non-empty string")
    assert(type(text) == "string", "Failure text must be a string")
    local attempt = activeAttempt
    if not attempt or not IsActiveAttempt(attempt)
        or attempt.reviewId ~= reviewId or attempt.guidedTestId ~= guidedTestId then
        return false, "The guided test attempt is no longer active."
    end
    local cancelRun = attempt.state == "running"
    attempt.recorded = true
    activeAttempt = nil
    capturedOutputs = nil
    if cancelRun then lib.CancelObservedTest() end
    local failure = text ~= "" and text or "Failed without details."
    SaveGuidedResult(attempt, false, failure)
    return true
end

function lib.GetObservedTestDefinitions()
    local definitions = {}
    for index, test in ipairs(tests) do
        local expectedChat, expectedHud = {}, {}
        for position, text in ipairs(test.expectedChat) do expectedChat[position] = text end
        for position, alert in ipairs(test.expectedHud) do
            expectedHud[position] = { text = alert.text, category = alert.category }
        end
        expectedHud[#expectedHud + 1] = {
            text = "|c00FF00TEST OVER|r", category = CSA_CATEGORY_SMALL_TEXT,
        }
        definitions[index] = {
            id = test.id,
            name = test.name,
            instructions = test.instructions,
            stopOnFailure = test.stopOnFailure,
            watchTag = test.watchTag,
            expectedChat = expectedChat,
            expectedHud = expectedHud,
        }
    end
    definitions[#definitions + 1] = {
        id = "picker",
        name = "Picker",
        instructions = "In the picker, select an icon and change its colour. Did both actions work as expected?",
        stopOnFailure = false,
        manual = true,
    }
    return definitions
end

function lib.RunObservedTest(id, onComplete)
    assert(type(onComplete) == "function", "Observed test requires a completion callback")
    assert(not running, "An observed test is already running")
    local selected
    for _, test in ipairs(tests) do
        if test.id == id then selected = test; break end
    end
    assert(selected ~= nil, "Unknown observed test: " .. tostring(id))
    if not first then
        first = lib.RegisterAddon("LTU Test A", function() return debugFirst end)
        second = lib.RegisterAddon("LTU Test B", function() return debugSecond end)
        duplicateDebugFirst = lib.RegisterAddon("11 - Normal chat", function() return false end)
        duplicateDebug = lib.RegisterAddon("13 - Orange duplicate", function() return true end)
        duplicateQuietFirst = lib.RegisterAddon("16 - Normal chat", function() return false end)
        duplicateQuiet = lib.RegisterAddon("18 - Grey duplicate", function() return false end)
        registrations = { first, second, duplicateDebugFirst, duplicateDebug, duplicateQuietFirst, duplicateQuiet }
    end
    local function RateLimitHits()
        local total = 0
        for _, token in ipairs(registrations) do total = total + lib.GetRateLimitHitCount(token) end
        return total
    end
    local rateLimitHits = RateLimitHits()
    debugFirst, debugSecond = true, false
    generation = generation + 1
    local current = generation
    running = true
    completionCallback = onComplete
    local function Schedule(delay, operation, complete)
        zo_callLater(function()
            if not running or generation ~= current then return end
            local ok, failure = pcall(operation)
            if not ok then
                running = false
                completionCallback = nil
                generation = generation + 1
                onComplete(false, tostring(failure))
            elseif complete then
                running = false
                completionCallback = nil
                local currentHits = RateLimitHits()
                onComplete(true, nil, { rateLimitHit = currentHits > rateLimitHits })
            end
        end, delay)
    end
    local function Start()
        local function ScheduleStep(position, previousTime)
            local step = selected.steps[position]
            if not step then
                Schedule(selected.markerAt - previousTime,
                    function() lib.ShowAlertSmall("|c00FF00TEST OVER|r") end, true)
                return
            end
            Schedule(step[1] - previousTime, function()
                step[2]()
                ScheduleStep(position + 1, step[1])
            end, false)
        end
        ScheduleStep(1, 0)
    end
    local ok, failure = pcall(Start)
    if not ok then
        running = false
        completionCallback = nil
        generation = generation + 1
        error(failure, 0)
    end
end

function lib.CancelObservedTest()
    local callback = completionCallback
    generation = generation + 1
    running = false
    completionCallback = nil
    if callback then callback(false, "Observed test cancelled") end
end
