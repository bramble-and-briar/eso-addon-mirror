local ACUR = AntiquityCurator

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

local function PrintUsage()
    d("|c9FD3FF/curator|r - open the leads list (Journal tab, or the window)")
    d("|c9FD3FF/curator window|r - toggle the floating window")
    d("|c9FD3FF/curator expiring|r - list leads running out soon in chat")
    d("|c9FD3FF/curator settings|r - open the settings panel")
end

-- Chat summary of what is about to expire, soonest first.
local function PrintExpiring()
    local now = GetTimeStamp()
    local leads = ACUR.Model.BuildLeads()
    table.sort(leads, function(a, b) return a.expiresAt < b.expiresAt end)

    local shown = 0
    for _, entry in ipairs(leads) do
        if entry.expiresAt - now > ACUR.db.soonDays * ACUR.DAY then break end
        local timeLeft = ZO_FormatTimeLargestTwo(math.max(entry.expiresAt - now, 0), TIME_FORMAT_STYLE_DESCRIPTIVE_MINIMAL_HIDE_ZEROES)
        d(zo_strformat(SI_ACUR_CHAT_EXPIRING, entry.name, entry.zoneName, timeLeft))
        shown = shown + 1
    end
    if shown == 0 then
        d(zo_strformat(SI_ACUR_CHAT_NONE_EXPIRING, ACUR.db.soonDays))
    end
end

local function HandleSlash(argumentString)
    local argument = zo_strlower(zo_strtrim(argumentString or ""))

    if argument == "" or argument == "show" or argument == "toggle" then
        ACUR.UI.Toggle()
    elseif argument == "window" then
        ACUR.UI.ToggleWindow()
    elseif argument == "expiring" or argument == "soon" then
        PrintExpiring()
    elseif argument == "settings" or argument == "config" or argument == "options" then
        ACUR.Settings.Open()
    else
        PrintUsage()
    end
end

--------------------------------------------------------------------------------
-- Boot
--------------------------------------------------------------------------------

local function OnAntiquitiesChanged()
    ACUR.UI.Refresh()
end

local function OnAddOnLoaded(_, addOnName)
    if addOnName ~= ACUR.name then return end
    EVENT_MANAGER:UnregisterForEvent(ACUR.name, EVENT_ADD_ON_LOADED)

    ACUR.db = ZO_SavedVars:NewAccountWide("AntiquityCurator_Data", 1, nil, ACUR.defaults)

    ACUR.UI.Initialize()
    -- Guarded: the tab leans on main-menu internals. If a patch breaks them,
    -- say so once and carry on with the floating window.
    local ok, err = pcall(ACUR.Journal.Initialize)
    if not ok then
        d(zo_strformat(SI_ACUR_CHAT_NO_JOURNAL, tostring(err)))
    end
    ACUR.Settings.Initialize()
    ACUR.Reminders.Initialize()

    for _, event in ipairs({
        EVENT_ANTIQUITY_LEAD_ACQUIRED,
        EVENT_ANTIQUITY_UPDATED,
        EVENT_ANTIQUITIES_UPDATED,
        EVENT_ANTIQUITY_DIG_SITES_UPDATED,
    }) do
        EVENT_MANAGER:RegisterForEvent(ACUR.name .. "Refresh", event, OnAntiquitiesChanged)
    end

    SLASH_COMMANDS["/curator"] = HandleSlash
    SLASH_COMMANDS["/acur"] = HandleSlash
end

EVENT_MANAGER:RegisterForEvent(ACUR.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

-- Keybind target, declared in Bindings.xml.
function ACUR.Toggle()
    ACUR.UI.Toggle()
end
