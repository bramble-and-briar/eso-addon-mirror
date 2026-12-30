-----------------------------------------------------------
-- Environment
-- Describes the build this copy of the add-on belongs to.
--
-- This file is the playground build. It loads for the test accounts and
-- sends shares to the playground web service. scripts/export-public.sh
-- replaces it with release-assets/BattleScrolls/environment.lua, which
-- describes the public release and the live web service.
--
-- The manifest loads it before every other code file. Each of them starts
-- with: if not BattleScrollsEnvironment.enabled then return end
-----------------------------------------------------------

local TEST_ACCOUNTS = {
    ["@Semigroup"] = true,
    ["@Semigroup1329"] = true,
    ["@ShellingPlace71"] = true,
    ["@WiIdWhim"] = true,
    ["@HEROni"] = true,
    ["@Jehlina89"] = true,
    ["@D14 Diabolos"] = true,
    ["@PumaDAsceDE"] = true,
    ["@InVictus2321"] = true,
    ["@Kyle_Pragmatic"] = true,
}

---@class BattleScrollsEnvironment
---@field enabled boolean Whether the add-on loads for this account
---@field addonName string Manifest name, as EVENT_ADD_ON_LOADED reports it
---@field shareOrigin string Origin of the web service that receives shares and serves the privacy notice
---@field debugUploads boolean Whether shares carry a debug block (network/debugblock.lua); the web service has to accept them
---@field crutchMarkTrial boolean Whether the trial of a marker fix for Crutch Alerts runs (crutch_marks.lua)
local environment = {
    enabled = TEST_ACCOUNTS[GetDisplayName()] == true,
    addonName = "ESOSemisDebugPlayground",
    shareOrigin = "https://bs-playground.sheludchenkov.com",
    debugUploads = true,
    crutchMarkTrial = true,
}

BattleScrollsEnvironment = environment
