LibTimsUtilities = {
    Name = "LibTimsUtilities",
    SettingsName = "LibTimsUtilities_SavedVariables",
    Version = "1.1.0",
    reviewtests = {},
}
local lib = LibTimsUtilities

local function IsValidReport(report)
    if type(report) ~= "string" then return false end
    if report:match("^%d+ | %d+%.%d+%.%d+ | IN PROGRESS$") then return true end
    local passed, total = report:match("^%d+ | %d+%.%d+%.%d+ | (%d+)/(%d+) tests passed$")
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
    if type(diagnostics) ~= "table" then
        if diagnostics ~= nil then
            d("LibTimsUtilities diagnostics are malformed; replacing the diagnostics value.")
        end
        diagnostics = {}
        LibTimsUtilities_Diagnostics = diagnostics
    end
    if type(diagnostics.releaseSuite) ~= "table" then
        if diagnostics.releaseSuite ~= nil then
            d("LibTimsUtilities diagnostics releaseSuite is malformed; replacing that field.")
        end
        diagnostics.releaseSuite = {}
    end
    local report = diagnostics.releaseSuite.testReports
    if report ~= nil and not IsValidReport(report) then
        d("LibTimsUtilities diagnostics releaseSuite.testReports is malformed; removing that field.")
        diagnostics.releaseSuite.testReports = nil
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
