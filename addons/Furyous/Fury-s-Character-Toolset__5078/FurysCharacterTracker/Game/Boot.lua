-- Starting up in game: the saved data, the first read, the windows, key bindings and /fct.
local CT = FurysCharacterTracker
local U = CT.Util
local X = CT.TEXT


-- Windows -----------------------------------------------------------------------------------

-- Every window of the addon, with its size. On a screen with less room than a window needs, for
-- example a 4:3 monitor, it shrinks to fit so the close button stays on the screen.
local function Windows()
    return { { FurysCharacterTracker_Window, 1420, 784 }, { FurysCharacterTracker_Timers, 1000, 620 }, { FurysCharacterTracker_Details, 1000, 720 },
             { FurysCharacterTracker_Brag, 960, 758 }, { FurysCharacterTracker_Text, 820, 520 } }
end
CT.Windows = Windows

function CT.FitWindows()
    local screenWidth, screenHeight = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    for _, window in ipairs(Windows()) do
        window[1]:SetScale(math.min(1, (screenWidth - 20) / window[2], (screenHeight - 20) / window[3]))
    end
end

-- The window you open or click comes to the front. 1.9.28: LibFury keeps one order for every
-- Fury window, so it is in front of the other addons' windows too.
function CT.Raise(control)
    CT.Theme.OnTop(control)
end

-- Redraws whatever is open, after a read or a change.
function CT.Refresh()
    CT.Window:RefreshIfShown()
    CT.Timers:RefreshIfShown()
end

-- Switches of the Start here page and the settings page (listed in Data/Text.lua).
function CT.SetSwitch(switch, on)
    CT.sv[switch.field] = on
    if switch.alerts then CT.Alerts:Restart() end
end

-- Export --------------------------------------------------------------------------------------
-- The game only writes saved data on a reload or logout, so save and reload in one go.
-- AutoExport.ps1 (Windows tools, turned on with "Turn On Auto Export.cmd") sees the new request and writes the CSV.
function CT.RequestExport()
    CT.Roster:BuildExportRows()
    CT.sv.exportRequestedAt = GetTimeStamp()
    CT.sv.exportPending = true
    ReloadUI("ingame")
end

-- Every way to export asks first (the button, the settings, /fct export): nothing reloads the UI
-- without a warning and a way to cancel.
local function ExportConfirmed() CT.RequestExport() end

-- 1.5.8: the pop-up is the shared one (LibFury), the same in every Fury addon.
function CT.ConfirmExport()
    CT.Theme.Confirm(X.EXPORT_TITLE, X.EXPORT_BODY, GetString(SI_FURYSCHARACTERTRACKER_EXPORT_AND_RELOAD), ExportConfirmed)
end

-- 1.5.8: in game, chat lines go through the shared chat line (LibFury). Core/Util.lua keeps
-- its own plain version for the offline viewer, which has no theme.
function U.Print(fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    CT.Theme.Chat(text)
end

-- 2026.12.11: a chat line the Chat messages setting can quiet. feature = the settings box
-- ("alerts") or nil for the addon's own level; kind "imp" (important) or "minor".
function U.Tell(feature, kind, fmt, ...)
    local text = select("#", ...) > 0 and string.format(fmt, ...) or fmt
    CT.Theme.Chat(text, feature, kind)
end

-- /fct --------------------------------------------------------------------------------------------

local function ReadNow()
    if CT.Scan:Run() then
        U.Print(GetString(SI_FURYSCHARACTERTRACKER_UPDATED), CT.Scan.CurrentName())
    else
        U.Print(GetString(SI_FURYSCHARACTERTRACKER_IS_TURNED_OFF_IN_CHARACTER_TRACKER), CT.Scan.CurrentName())
    end
end
CT.ReadNow = ReadNow

local function Slash(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "" or arg == "show" then
        CT.Window:Toggle()
    elseif CT.VIEW_BY_ID[arg] then
        CT.Window:Show(arg)
    elseif arg == "todo" or arg == "needs" then
        -- 1.7.0: the Todo List is gone; the Daily tab shows the same things.
        CT.Window:Show("daily")
    elseif arg == "brag" then
        CT.Brag:Toggle()
    elseif arg == "unread" or arg:match("^unread %d+$") then
        CT.Roster:PrintToDo(tonumber(arg:match("%d+")) or 7)
    elseif arg == "scan" then
        ReadNow()
    elseif arg == "export" then
        CT.ConfirmExport()
    elseif arg == "settings" then
        CT.Settings:Open()
    elseif arg == "start" then
        CT.Walkthrough:Show()
    elseif arg == "guide" or arg == "help" then
        CT.Details:ShowStart()
    elseif arg == "tools" then
        RequestOpenUnsafeURL(CT.toolsUrl)
    elseif arg == "alerts on" or arg == "alerts off" then
        CT.Alerts:Set(arg == "alerts on")
    elseif arg == "research" then
        CT.Research:Print()
    elseif arg == "timers" then
        CT.Timers:Toggle()
    elseif arg == "ids" then
        CT.Scan:PrintIds()
    elseif CT.Theme.SlashWord(arg) then
        -- 2026.12.21.07 (one-product review, B2): the same words after every Fury command (LibFury): move, options
    else
        U.Print(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), CT.displayName, CT.version)
        for _, line in ipairs(X.HELP) do U.Print(line) end
        CT.Theme.SlashHelp("/fct", "move", "help")
    end
end

-- Startup -------------------------------------------------------------------------------------

local OnPlayerActivated   -- below; registered from OnAddOnLoaded

local function OnAddOnLoaded(_, addonName)
    if addonName ~= CT.name then return end
    EVENT_MANAGER:UnregisterForEvent(CT.name, EVENT_ADD_ON_LOADED)
    CT.live = true

    -- Account-wide, split per megaserver: NA and EU are different rosters.
    CT.sv = ZO_SavedVars:NewAccountWide("FuryCT_SV", 1, nil, CT.defaults, GetWorldName())
    CT.Theme.UseSaved(CT.sv)   -- keeps the "Command Center isn't installed" panel's choice (LibFury)
    CT.home = { world = GetWorldName(), account = GetDisplayName() }
    CT.view = CT.home

    -- 2026.12.21.15 (Albert): Stealth mode (LibFury) hides the characters of a hidden account too,
    -- by the names this file keeps for every account on this PC. Runs only for hidden accounts.
    LibFury:AddCharacterSource(function(account)
        local names = {}
        for _, accounts in pairs(FuryCT_SV or {}) do
            for name, profile in pairs(type(accounts) == "table" and accounts or {}) do
                local data = type(profile) == "table" and profile["$AccountWide"]
                if string.lower(name) == account and type(data) == "table" and type(data.characters) == "table" then
                    for _, c in pairs(data.characters) do
                        if type(c) == "table" and type(c.name) == "string" then names[#names + 1] = c.name end
                    end
                end
            end
        end
        return names
    end)

    -- A brand-new install has nothing saved by any account on this PC. Everything starts turned
    -- off there, and the Start here walkthrough opens with the board the first time. Anyone who already
    -- used the addon keeps their settings exactly as they were.
    local sv = CT.sv
    local isNewInstall = sv.dataVersion == nil and #CT.Accounts() == 0
    if isNewInstall then
        sv.alertResearch, sv.alertRiding, sv.loginNotice = false, false, false
    elseif sv.dataVersion == nil then
        sv.startShown = true
    end
    CT.UpgradeProfile(sv, isNewInstall)
    CT.UpgradeAll()

    local T = CT.Theme
    CT.Window:Initialize()
    T.Window(FurysCharacterTracker_Window, { bg = "BG" })
    T.Window(FurysCharacterTracker_Timers, { bg = "BG" })
    T.Window(FurysCharacterTracker_Text, { bg = "BG" })
    T.SkinAll(FurysCharacterTracker_Text)   -- 1.9.10: its text box in the Fury Night look
    T.Window(FurysCharacterTracker_Details, { bg = "BG", bar = 66 })
    T.Window(FurysCharacterTracker_Brag, { bg = "BG", bar = 92, center = true, font = T.Font("$(ANTIQUE_FONT)|36|soft-shadow-thick") })
    -- 1.9.20 (Albert: the board showed through the card in his screenshot): the brag card is made
    -- for screenshots, so its middle is solid. The edges still fade like every Fury window.
    -- Its whole card also draws above the board: a window's text draws over another window's
    -- background on the same tier, which is how the board's rows showed through.
    local pr, pg, pb = T.PANEL:UnpackRGB()
    FurysCharacterTracker_BragBG:SetCenterColor(pr, pg, pb, 1)
    FurysCharacterTracker_Brag:SetDrawTier(DT_HIGH)
    -- 1.5.6: every close button says what it does, the same words in every Fury addon.
    for _, win in ipairs({ FurysCharacterTracker_Window, FurysCharacterTracker_Timers,
                           FurysCharacterTracker_Text, FurysCharacterTracker_Details, FurysCharacterTracker_Brag }) do
        T.CloseTip(win:GetNamedChild("Close"))
    end
    CT.FitWindows()
    EVENT_MANAGER:RegisterForEvent(CT.name, EVENT_SCREEN_RESIZED, CT.FitWindows)
    -- Another account picked on the board: every open window shows that account.
    CT.viewListeners[#CT.viewListeners + 1] = function()
        CT.Window:Refresh()
        CT.Brag:RefreshIfShown()
        CT.Timers:RefreshIfShown()
    end
    -- 1.9.24: Stealth mode turned on or off (LibFury): back to your own account if the board shows
    -- a hidden one, and every open window drawn again.
    T.OnStealth(function()
        if CT.view ~= CT.home and T.HiddenAccount(CT.view and CT.view.account) then
            CT.SetView(CT.home)
        else
            for _, listener in ipairs(CT.viewListeners) do listener() end
        end
    end)
    CT.Settings:Build()
    CT.Theme.Slash(Slash, "/furyct", "/fct")   -- 2026.12.08.01: /fct only when it is free
    EVENT_MANAGER:RegisterForEvent(CT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

function OnPlayerActivated()
    -- Every zone change fires this; one full read per login or /reloadui is plenty,
    -- the game events each tracked thing listens for catch progress made after that.
    EVENT_MANAGER:UnregisterForEvent(CT.name, EVENT_PLAYER_ACTIVATED)
    CT.Scan:Start()
    if CT.sv.loginNotice ~= false then CT.Alerts:LoginNotice() end
    CT.Alerts:Start()
    if CT.sv.openAtLogin then CT.Window:Show() end
    zo_callLater(function() CT.Window:Warm() end, 30000)   -- 2026.12.11.08: board cells ready before the first open
    if CT.sv.exportPending then
        CT.sv.exportPending = false
        local rows = #CT.sv.exportRows - 1
        if rows == 1 then U.Print(X.EXPORT_SAVED_ONE) else U.Print(X.EXPORT_SAVED, rows) end
    end
end

EVENT_MANAGER:RegisterForEvent(CT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
