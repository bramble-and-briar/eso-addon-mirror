LibTimsUtilities = {
    Name = "LibTimsUtilities",
    SettingsName = "LibTimsUtilities_SavedVariables",
    Version = "1.2.0",
    reviewtests = {},
}
local lib = LibTimsUtilities

local function IsValidReport(report)
    if type(report) ~= "string" then return false end
    if report:match("^%d+ | %d+%.%d+%.%d+ | IN PROGRESS$") then return true end
    local passed, total = report:match("^%d+ | %d+%.%d+%.%d+ | (%d+)/(%d+) tests passed$")
    if not passed then
        passed, total = report:match("^%d+ | %d+%.%d+%.%d+ | (%d+)/(%d+) tests passed | COMPLETE$")
    end
    return passed ~= nil and tonumber(total) > 0 and tonumber(passed) <= tonumber(total)
end

local function IsValidUnitTestResults(results)
    if type(results) ~= "table" or type(results.timestamp) ~= "number"
        or results.timestamp <= 0 or results.timestamp % 1 ~= 0
        or type(results.libraryVersion) ~= "string" or results.libraryVersion == ""
        or (results.state ~= "in-progress" and results.state ~= "complete")
        or type(results.tests) ~= "table" then
        return false
    end
    local passed = 0
    local failed = 0
    for index = 1, #results.tests do
        local test = results.tests[index]
        if type(test) ~= "table" or type(test.name) ~= "string" or test.name == ""
            or (test.status ~= "pass" and test.status ~= "fail")
            or (test.status == "fail" and (type(test.detail) ~= "string" or test.detail == ""))
            or (test.status == "pass" and test.detail ~= nil) then
            return false
        end
        if test.status == "pass" then passed = passed + 1 end
        if test.status == "fail" then failed = failed + 1 end
    end
    for index in pairs(results.tests) do
        if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > #results.tests then
            return false
        end
    end
    if results.state == "in-progress" then
        return results.outcome == nil
    end
    local expectedOutcome = passed == #results.tests and "pass" or "fail"
    return #results.tests > 0 and passed + failed == #results.tests
        and results.outcome == expectedOutcome
end

local function InitializeDiagnostics()
    local diagnostics = LibTimsUtilities_Diagnostics
    assert(diagnostics == nil or type(diagnostics) == "table",
        "LibTimsUtilities diagnostics are malformed; preserving the saved value.")
    if diagnostics == nil then
        diagnostics = {}
        LibTimsUtilities_Diagnostics = diagnostics
    end
    assert(diagnostics.releaseSuite == nil or type(diagnostics.releaseSuite) == "table",
        "LibTimsUtilities diagnostics releaseSuite is malformed; preserving the saved value.")
    if diagnostics.releaseSuite == nil then
        diagnostics.releaseSuite = {}
    end
    local report = diagnostics.releaseSuite.testReports
    if report ~= nil and not IsValidReport(report) then
        d("LibTimsUtilities diagnostics releaseSuite.testReports is malformed; preserving it.")
    elseif type(report) == "string" and report:match("| IN PROGRESS$") then
        local reviewId = diagnostics.releaseSuite.testReportsReviewId
        local apiVersion = diagnostics.releaseSuite.testReportsApiVersion
        if type(reviewId) ~= "string" or reviewId == ""
            or type(apiVersion) ~= "number" or apiVersion % 1 ~= 0 or apiVersion < 1 then
            d("LibTimsUtilities IN PROGRESS report metadata is malformed; preserving it.")
        end
    elseif type(report) == "string" and report:match("| COMPLETE$") then
        local reviewId = diagnostics.releaseSuite.testReportsReviewId
        local apiVersion = diagnostics.releaseSuite.testReportsApiVersion
        if type(reviewId) ~= "string" or reviewId == ""
            or type(apiVersion) ~= "number" or apiVersion % 1 ~= 0 or apiVersion < 1 then
            d("LibTimsUtilities COMPLETE report metadata is malformed; preserving it.")
        end
    end
    local details = diagnostics.unitTestResults
    if details ~= nil and not IsValidUnitTestResults(details) then
        d("LibTimsUtilities diagnostics unitTestResults is malformed; preserving it.")
    end
    lib.Diagnostics = diagnostics
    lib.InitializeReviewTestData()
end

local function OnAddonLoaded(eventCode, name)
    if name ~= lib.Name then return end
    EVENT_MANAGER:UnregisterForEvent(lib.Name, eventCode)
    InitializeDiagnostics()
    ZO_CreateStringId("SI_BINDING_NAME_LIBTIMSUTILITIES_DEBUG", "LibTimsUtilities Debug Key")
end

EVENT_MANAGER:RegisterForEvent(lib.Name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
