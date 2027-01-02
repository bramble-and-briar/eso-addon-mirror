-- Fury's Guild Crier - settings panel (LibAddonMenu-2.0) and rotation reminder. The messages themselves
-- are managed on Communications > Saved messages (CrierTab.lua).

local GT = FurysGuildToolset
local GC = GT.Crier

-- rotation reminder
local TIMER_NAME = "FurysGuildToolset_CrierTimer"

local function ChatBusy()
    return CHAT_SYSTEM:IsTextEntryOpen()
end

-- One reminder at a time: while a reminder is waiting for combat to end or for you to
-- finish typing, the interval timer doesn't queue another one.
local function TryReminder()
    if IsUnitInCombat("player") then
        GC.reminderPending = true          -- OnCombatState tries again when combat ends
        return
    end
    if ChatBusy() then
        GC.reminderPending = true
        zo_callLater(TryReminder, 30000)   -- don't stomp on what you're typing
        return
    end
    GC.reminderPending = false
    GC.sv.timerLastAt = GetTimeStamp()     -- saved, so the next one is on time after logouts and reloads
    if GC.sv.timerAutoLoad then
        GC.Say(GetString(SI_FURYSGUILDTOOLSET_REMINDER_NEXT_ROTATION_MESSAGE_LOADED_INTO), "crier", "imp")
        GC.Post(true)
    else
        if GT.Util.OnScreen("crier") then
            PlaySound(SOUNDS.NEW_NOTIFICATION)
            GT.Theme.Note(GetString(SI_FURYSGUILDTOOLSET_GUILD_CRIER_TIME_FOR_A_GUILD), "info")
        end
        GC.Say(GetString(SI_FURYSGUILDTOOLSET_TIME_FOR_A_GUILD_MESSAGE_USE), "crier", "alert")
    end
end

function GC.FireReminder()
    if GC.reminderPending then return end   -- one is already waiting
    TryReminder()
end

-- The time of the last reminder is saved (sv.timerLastAt, account-wide), so the interval keeps
-- counting through logouts, character switches and /reloadui.
local CHECK_MS = 15000

local function CheckReminder()
    local minutes = tonumber(GC.sv.timerMinutes) or 0
    if minutes <= 0 then return end
    if GetTimeStamp() - (GC.sv.timerLastAt or 0) >= minutes * 60 then
        GC.FireReminder()
    end
end

function GC.StartTimer()
    EVENT_MANAGER:UnregisterForUpdate(TIMER_NAME)
    local minutes = tonumber(GC.sv.timerMinutes) or 0
    if minutes > 0 then
        if not GC.sv.timerLastAt then GC.sv.timerLastAt = GetTimeStamp() end   -- first start: full interval
        EVENT_MANAGER:RegisterForUpdate(TIMER_NAME, CHECK_MS, CheckReminder)
    end
    -- The end of a fight matters only to a reminder held back during it, so the fight listener runs
    -- only while the reminder timer is on.
    GC.WatchCombat(minutes > 0)
end

local function OnCombatState(_, inCombat)
    -- TryReminder handles a busy chat box itself; testing it here left the reminder stuck
    if not inCombat and GC.reminderPending then
        zo_callLater(function() TryReminder() end, 3000)
    end
end

-- panel
local panel

local function GuildChoices()
    local names, values = {}, {}
    for i = 1, 5 do
        local id = GetGuildId(i)
        if id and id ~= 0 then
            names[#names + 1] = GetGuildName(id)
            values[#values + 1] = i
        end
    end
    if #names == 0 then names, values = { GetString(SI_FURYSGUILDTOOLSET_GUILD_1) }, { 1 } end
    return names, values
end

local function OpenMessages()
    GT.sv.commSection = "messages"
    GT.Report:Show("crier")
end

local function ImportNew()
    GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_NEW_MESSAGE_S_IMPORTED), GC.ImportDefaults(nil)))
end

local function ImportTips()
    GC.Say(string.format(GetString(SI_FURYSGUILDTOOLSET_N_NEW_TIP_S_IMPORTED), GC.ImportDefaults("Tips")))
end

local function AddGeneral(o)
    -- General
    local gNames, gValues = GuildChoices()
    o[#o + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_GENERAL),
        tip = GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILD_THE_MESSAGES_GO_TO) }
    o[#o + 1] = {
        type = "dropdown",
        name = GetString(SI_FURYSGUILDTOOLSET_POST_GUILD_MESSAGES_TO_2),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_CHAT_GETS_THE),
        choices = gNames,
        choicesValues = gValues,
        getFunc = function() return GC.sv.guild end,
        setFunc = function(v) GC.sv.guild = v; GC.RefreshHeader() end,
    }
    o[#o + 1] = {
        type = "checkbox",
        name = GetString(SI_FURYSGUILDTOOLSET_CLOSE_THE_MENU_AFTER_CLICKING_A),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_THE_MENU_CLOSES_WHEN_YOU),
        getFunc = function() return GC.sv.closeOnClick end,
        setFunc = function(v) GC.sv.closeOnClick = v end,
    }
    o[#o + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_RESET_MENU_POSITION),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_MOVES_THE_CRIER_POP_OUT_WINDOW),
        width = "half",
        func = function()
            GC.sv.winX, GC.sv.winY = nil, nil
            if GC.window then
                GC.window:ClearAnchors()
                GC.window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
            end
        end,
    }
end

local function AddRotation(o)
    -- Rotation
    o[#o + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_ROTATION_REMINDER),
        tip = GetString(SI_FURYSGUILDTOOLSET_A_REMINDER_NOW_AND_THEN_TO) }
    o[#o + 1] = {
        type = "slider",
        name = GetString(SI_FURYSGUILDTOOLSET_REMIND_ME_EVERY_MINUTES),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_N0_OFF_COUNTS_FROM_THE_LAST),
        min = 0, max = 120, step = 5,
        getFunc = function() return GC.sv.timerMinutes or 0 end,
        setFunc = function(v) GC.sv.timerMinutes = v; GC.StartTimer() end,
    }
    o[#o + 1] = {
        type = "checkbox",
        name = GetString(SI_FURYSGUILDTOOLSET_LOAD_THE_NEXT_MESSAGE_INTO_CHAT),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ON_THE_REMINDER_PUTS_THE_NEXT),
        disabled = function() return (GC.sv.timerMinutes or 0) == 0 end,
        getFunc = function() return GC.sv.timerAutoLoad end,
        setFunc = function(v) GC.sv.timerAutoLoad = v end,
    }
    o[#o + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_RESTART_ROTATION),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_START_THE_ROTATION_OVER_FROM_THE),
        width = "half",
        func = function() GC.ResetRotation(); GC.Say(GetString(SI_FURYSGUILDTOOLSET_ROTATION_RESET)) end,
    }
    o[#o + 1] = GT.Theme.ChatLines("crier", GetString(SI_FURYSGUILDTOOLSET_THE_REMINDER_S_CHAT_LINE))   -- Chat messages levels
end

local function AddDefaults(o)
    -- Defaults
    o[#o + 1] = {
        type = "submenu",
        name = GetString(SI_FURYSGUILDTOOLSET_DEFAULTS_MESSAGES_LUA),
        controls = {
            {
                type = "description",
                text = GetString(SI_FURYSGUILDTOOLSET_MESSAGES_LUA_HOLDS_THE_STARTING_LIST),
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_MESSAGES),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ANY_MESSAGE_FROM_MESSAGES_LUA),
                width = "half",
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_MESSAGES),
                        GetString(SI_FURYSGUILDTOOLSET_ADD_EVERY_MESSAGE_FROM_MESSAGES_LUA), ImportNew)
                end,
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_TIPS),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_ADDS_ONLY_THE_TIPS_FROM_MESSAGES),
                width = "half",
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_IMPORT_NEW_TIPS),
                        GetString(SI_FURYSGUILDTOOLSET_ADD_THE_TIPS_FROM_MESSAGES_LUA), ImportTips)
                end,
            },
            {
                type = "button",
                name = GetString(SI_FURYSGUILDTOOLSET_RESET_TO_MESSAGES_LUA),
                tooltip = GetString(SI_FURYSGUILDTOOLSET_REPLACES_ALL_YOUR_MESSAGES_WITH_THE),
                width = "half",
                warning = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_REPLACES_ALL_YOUR_MESSAGES),
                func = function()
                    GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_RESET_TO_MESSAGES_LUA),
                        GetString(SI_FURYSGUILDTOOLSET_REPLACE_ALL_YOUR_MESSAGES_WITH_THE), GC.ResetToDefaults)
                end,
            },
        },
    }
end

local function BuildOptions()
    local o = {}
    o[#o + 1] = {
        type = "description",
        text = GetString(SI_FURYSGUILDTOOLSET_CR_SETTINGS_INTRO),
    }
    o[#o + 1] = {
        type = "button",
        name = GetString(SI_FURYSGUILDTOOLSET_CR_OPEN_MESSAGES),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_CR_OPEN_MESSAGES_TIP),
        width = "half",
        func = OpenMessages,
    }
    AddGeneral(o)
    AddRotation(o)
    AddDefaults(o)
    return o
end

function GC.WatchCombat(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(GC.name .. "Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    else
        EVENT_MANAGER:UnregisterForEvent(GC.name .. "Combat", EVENT_PLAYER_COMBAT_STATE)
        GC.reminderPending = false
    end
end

function GC.InitSettings()

    local LAM = LibAddonMenu2

    -- Guild names aren't always ready at load, so build the panel once
    -- the player is in the world.
    local function Register()
        EVENT_MANAGER:UnregisterForEvent(GC.name .. "Settings", EVENT_PLAYER_ACTIVATED)
        panel = LAM:RegisterAddonPanel("FurysGuildToolset_CrierPanel", {
            type = "panel",
            name = "Fury's Guild Toolset - " .. GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES),
            displayName = "|c" .. GT.Theme.HEX.VIOLET .. "Fury's Guild Toolset: " .. GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES) .. "|r",
            author = "Furyous",
            version = GT.version,
            website = GT.website,
            registerForRefresh = true,
        })
        -- in boxes, with the big button that opens the settings window first
        LAM:RegisterOptionControls("FurysGuildToolset_CrierPanel",
            GT.Settings:WithDoor("Crier", GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES), GT.Settings:Boxes(BuildOptions())))
        GT.Theme.StylePanel(panel)
    end
    Register()  -- the toolset calls InitSettings once you're in the world, so guild names are ready
end

function GC.OpenSettings()
    GT.Settings:ShowWindow(GetString(SI_FURYSGUILDTOOLSET_SAVED_MESSAGES))
end

-- The Crier's page in the game's settings (Settings > Addons).
function GC.OpenPage()
    if panel then LibAddonMenu2:OpenToPanel(panel) end
end
