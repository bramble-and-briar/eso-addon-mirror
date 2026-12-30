local L = RaidTools.L
-- Inspired by RdK Group Tool by Sordrak (@s0rdrak).
local ZO_SavedVars = RaidTools.SavedVars
local EVENT_MANAGER = RaidTools.Events("SkillTimers", "SkillTimers")
local ST = RaidTools.SkillTimers

local function onLoaded(_, addonName)
    if addonName ~= ST.name then return end
    EVENT_MANAGER:UnregisterForEvent(ST.name .. "Load", EVENT_ADD_ON_LOADED)
    ST.sv = ZO_SavedVars:NewAccountWide("SkillTimersSaved", 1, nil, ST.defaults)
    ST.UI.Init()
    ST.Tracker.Register()
    ST.InitSettings()
    -- /skt = test, /skt scan = list long effects with their ids
    SLASH_COMMANDS["/skt"] = function(args)
        local command = string.lower(string.match(args or "", "^%s*(%S*)"))
        if command == "scan" then
            ST.Tracker.ToggleScan()
        elseif command == "" or command == "test" then
            ST.UI.Test()
        else
            d(L("Skill Timers: /skt (тест), /skt scan"))
        end
    end
end

EVENT_MANAGER:RegisterForEvent(ST.name .. "Load", EVENT_ADD_ON_LOADED, onLoaded)
