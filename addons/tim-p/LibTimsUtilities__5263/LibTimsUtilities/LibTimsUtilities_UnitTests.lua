local lib = LibTimsUtilities
local reviewtests = lib.reviewtests

local first, second

local function Describe(value)
    local text = tostring(value)
    if #text > 200 then return text:sub(1, 200) .. "..." end
    return text
end

local function Expect(actual, expected, description)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", description, Describe(expected), Describe(actual)), 2)
    end
end

local function TestRegistrations()
    if not first then
        first = lib.RegisterAddon("LibTimsUtilities test one", function() return false end)
        second = lib.RegisterAddon("LibTimsUtilities test two", function() return true end)
    end
    return first, second
end

local function Capture(operation)
    local clock = 10000
    lib.Messages.BeginMessageCapture(function() return clock end)
    local ok, failure = pcall(operation, function(value) clock = value end)
    local messages = lib.Messages.EndMessageCapture()
    if not ok then error(failure, 0) end
    return messages
end

local function TestDuplicates()
    local a, b = TestRegistrations()
    local messages = Capture(function(setClock)
        lib.Messages.UserMessage(a, "synthetic duplicate", "first")
        setClock(10499)
        lib.Messages.UserMessage(b, "synthetic duplicate", "second")
        setClock(10500)
        lib.Messages.UserMessage(b, "synthetic duplicate", "third")
    end)
    Expect(#messages, 3, "Duplicate message count")
    Expect(not messages[1].suppressed, true, "First message not suppressed")
    Expect(messages[2].suppressed, true, "Duplicate at 499 ms suppressed")
    Expect(not messages[3].suppressed, true, "Message at 500 ms not suppressed")
    Expect(messages[3].hud, "third", "Message at 500 ms HUD")
    return true
end

local function TestBurst()
    local a = TestRegistrations()
    local messages = Capture(function(setClock)
        for index = 1, 7 do
            setClock(10000 + index)
            lib.Messages.UserMessage(a, "synthetic chat " .. index, "synthetic HUD " .. index)
        end
        setClock(13007)
        lib.Messages.UserMessage(a, "synthetic reset", "synthetic reset HUD")
    end)
    Expect(#messages, 8, "Burst message count")
    for index = 1, 5 do
        Expect(messages[index].chat, "synthetic chat " .. index, "Burst chat " .. index)
        Expect(messages[index].hud, "synthetic HUD " .. index, "Burst HUD " .. index)
    end
    Expect(messages[6].chat, "synthetic chat 6", "Sixth burst chat")
    Expect(messages[6].hud, "...check chat for more!", "Sixth burst HUD")
    Expect(messages[7].chat, "synthetic chat 7", "Seventh burst chat")
    Expect(messages[7].hud, nil, "Seventh burst HUD")
    Expect(messages[8].chat, "synthetic reset", "Reset chat")
    Expect(messages[8].hud, "synthetic reset HUD", "Reset HUD")
    return true
end

local function TestRestrictedDestinations()
    local a = TestRegistrations()
    local hud = Capture(function(setClock)
        for index = 1, 7 do
            setClock(10000 + index)
            lib.Messages.UserWarning(a, nil, "synthetic restricted HUD " .. index, true)
        end
    end)
    local chat = Capture(function(setClock)
        for index = 1, 7 do
            setClock(10000 + index)
            lib.Messages.UserWarning(a, "synthetic restricted chat " .. index, nil, true)
        end
    end)
    local keys = Capture(function(setClock)
        lib.Messages.UserWarning(a, nil, "synthetic one", true)
        setClock(10001)
        lib.Messages.UserWarning(a, nil, "synthetic two", true)
        setClock(10002)
        lib.Messages.UserWarning(a, nil, "synthetic two", true)
    end)
    local mixed = Capture(function(setClock)
        for index = 1, 7 do
            setClock(10000 + index)
            lib.Messages.UserWarning(a, "synthetic mixed chat " .. index, "synthetic mixed HUD " .. index, true)
        end
        setClock(10008)
        lib.Messages.UserWarning(a, "synthetic mixed chat 7", "synthetic mixed HUD 7", true)
    end)
    Expect(#hud, 6, "Restricted HUD message count")
    Expect(hud[6].chat, nil, "Restricted HUD sixth chat")
    Expect(hud[6].hud, "synthetic restricted HUD 6", "Restricted HUD sixth alert")
    Expect(#chat, 7, "Restricted chat message count")
    Expect(chat[6].hud, nil, "Restricted chat sixth HUD")
    Expect(chat[7].hud, nil, "Restricted chat seventh HUD")
    Expect(chat[7].chat, "synthetic restricted chat 7", "Restricted chat seventh message")
    Expect(#keys, 3, "Restricted duplicate-key count")
    Expect(not keys[2].suppressed, true, "Different HUD not suppressed")
    Expect(keys[3].suppressed, true, "Repeated HUD suppressed")
    Expect(#mixed, 8, "Mixed destination message count")
    Expect(mixed[6].chat, "synthetic mixed chat 6", "Mixed sixth chat")
    Expect(mixed[6].hud, "...check chat for more!", "Mixed sixth HUD")
    Expect(mixed[7].chat, "synthetic mixed chat 7", "Mixed seventh chat")
    Expect(mixed[7].hud, nil, "Mixed seventh HUD")
    Expect(mixed[8].suppressed, true, "Mixed duplicate suppressed")
    return true
end

local function TestFormatting()
    Expect(lib.Text.FormatTime(61), "1m 1s", "FormatTime(61)")
    Expect(lib.Text.FormatBigNumber(1000000), "1m", "FormatBigNumber(1000000)")
    Expect(lib.Text.FormatBigNumber(1500000), "1.5m", "FormatBigNumber(1500000)")
    Expect(lib.Text.FormatBigNumber(1050000), "1.05m", "FormatBigNumber(1050000)")
    Expect(lib.Text.FormatBigNumber(999960), "1m", "FormatBigNumber(999960)")
    Expect(select("#", lib.Text.FormatBigNumber(1000000)), 1, "FormatBigNumber result count")
    Expect(lib.Text.Clean(" \t caf\195\169|\1 "), "caf\195\169|", "Clean")
    Expect(lib.Text.Shorten("caf\195\169s", 4), "caf\195\169", "Shorten to 4 characters")
    Expect(lib.Geometry.Clamp(12, 5, 10), 5, "Clamp(12, 5, 10)")
    return true
end

local function TestPerformance()
    local started = GetGameTimeMilliseconds()
    for index = 1, 1000 do
        local actualType = type(lib.Text.FormatTime(index))
        if actualType ~= "string" then
            error("FormatTime result type at " .. index .. ": expected string, got " .. actualType, 2)
        end
    end
    local elapsed = GetGameTimeMilliseconds() - started
    if elapsed > 100 then error("Formatting performance: expected at most 100 ms, got " .. elapsed .. " ms", 2) end
    return true
end

local tests = {
    { name = "shared duplicate filtering", run = TestDuplicates },
    { name = "shared burst filtering", run = TestBurst },
    { name = "restricted destinations", run = TestRestrictedDestinations },
    { name = "formatting and geometry", run = TestFormatting },
    { name = "formatting performance", run = TestPerformance },
}

function lib.RunReleaseUnitTests()
    local diagnostics = lib.Diagnostics
    local timestamp = GetTimeStamp()
    local details = { timestamp = timestamp, libraryVersion = lib.Version, state = "in-progress", tests = {} }
    diagnostics.unitTestResults = details
    local passed, failures = 0, {}
    for _, test in ipairs(tests) do
        local testOk, result = pcall(test.run)
        local entry = { name = test.name, status = "pass" }
        if testOk and result == true then
            passed = passed + 1
        else
            entry.status = "fail"
            entry.detail = testOk and ("Test returned " .. Describe(result)) or tostring(result)
            if #entry.detail > 1024 then entry.detail = entry.detail:sub(1, 1024) .. "..." end
            failures[#failures + 1] = entry.detail
            d("LibTimsUtilities release test failed: " .. test.name .. " (" .. entry.detail .. ")")
        end
        details.tests[#details.tests + 1] = entry
    end
    details.state = "complete"
    details.outcome = passed == #tests and "pass" or "fail"
    d("LibTimsUtilities release suite: " .. passed .. "/" .. #tests .. " tests passed")
    return passed, #tests, failures
end

local function ValidateReviewId(reviewId)
    assert(type(reviewId) == "string" and reviewId ~= "", "reviewId must be a non-empty string")
end

function reviewtests.writeReviewProgress(reviewId, apiVersion, passed, total)
    ValidateReviewId(reviewId)
    assert(type(apiVersion) == "number" and apiVersion % 1 == 0 and apiVersion > 0,
        "apiVersion must be a positive integer")
    assert(type(passed) == "number" and passed % 1 == 0 and passed >= 0,
        "passed must be a non-negative integer")
    assert(type(total) == "number" and total % 1 == 0 and total > 0 and passed <= total,
        "total must be a positive integer no smaller than passed")
    local releaseSuite = lib.Diagnostics.releaseSuite
    assert(releaseSuite.testReportsReviewId == reviewId,
        "Review progress ID does not match the active report")
    assert(type(releaseSuite.testReports) == "string"
        and releaseSuite.testReports:match("| IN PROGRESS$"),
        "Review progress is not in progress")
    assert(releaseSuite.testReportsApiVersion == apiVersion,
        "Review progress API version does not match the active report")
    releaseSuite.testReports = string.format("%d | %s | %d/%d tests passed | COMPLETE",
        GetTimeStamp(), lib.Version, passed, total)
end

function reviewtests.beginReviewProgress(reviewId, apiVersion)
    ValidateReviewId(reviewId)
    assert(type(apiVersion) == "number" and apiVersion % 1 == 0 and apiVersion > 0,
        "apiVersion must be a positive integer")
    local releaseSuite = lib.Diagnostics.releaseSuite
    releaseSuite.testReportsReviewId = reviewId
    releaseSuite.testReportsApiVersion = apiVersion
    releaseSuite.testReports = string.format("%d | %s | IN PROGRESS", GetTimeStamp(), lib.Version)
end

function reviewtests.TriggerUnitTests(reviewId)
    ValidateReviewId(reviewId)
    local remote = reviewtests.remote
    assert(type(remote) == "table" and type(remote.advanceTestEntry) == "function",
        "Review-test remote is unavailable")

    local ok, passed, total, failures = pcall(lib.RunReleaseUnitTests)
    if not ok then
        failures = { "Unit suite execution error: " .. tostring(passed) }
        passed, total = 0, #tests
    end
    local result = {
        reviewId = reviewId,
        passed = passed,
        total = total,
        failures = failures,
    }
    lib.Diagnostics.releaseSuite.unitSuite = result
    if reviewtests.remote == remote then
        remote.advanceTestEntry("unitTests")
    end
    return result
end
