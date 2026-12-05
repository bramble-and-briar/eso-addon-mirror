-- Main.lua: entry point; places the hooks at file scope, then waits for the saved variables and the world
local State = ErrorCatcher.State
local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils

-- The scan waits this long after the player is in the world. The first seconds there are when every add-on
-- does its work on arrival and the pool is at its highest (2026-11-24: 66 to 88 MB in six seconds); the scan
-- neither adds to that peak nor has its own cost mixed up with it.
local SCAN_DELAY_MS = 20000
-- The UI's controls are counted for the first time this long after the scan began, clear of it.
local CONTROLS_AFTER_SCAN_MS = 15000
-- The game's add-on list is read early: its lines say who is enabled, which a crash soon after should not lose.
local ADDON_LIST_DELAY_MS = 1500

-- File scope so "/ec" answers even if a later step fails. Guarded: a command reads saved data and game
-- objects, and one that fails says so in the log.
SLASH_COMMANDS["/ec"] = GameUtils.Guard("SlashCommand", function(args)
    ErrorCatcher.SlashCommandActions.HandleCommand(args)
end)
SLASH_COMMANDS["/errorcatcher"] = SLASH_COMMANDS["/ec"]

---What the game says of a few known functions: a closure of this add-on has to read untrusted and the
---game's own trusted, or the trust lines of this log mean nothing.
---@param label string
local function LogTrustProbe(label)
    if not ErrorCatcher.state.trustApi then
        return
    end
    local function Trust(fn)
        return type(fn) == "function" and tostring(GameUtils.IsTrusted(fn)) or "missing"
    end
    local own, dialog = Trust(function() end), Trust(ZO_Dialogs_ShowDialog)
    local strip = Trust(type(ZO_KeybindStrip) == "table" and ZO_KeybindStrip.AddKeybindButtonGroup or nil)
    local hook = Trust(ZO_PreHook)
    -- As it should read it is the same line on every UI load, and left out.
    if own == "false" and dialog == "true" and strip == "true" and hook == "true" then
        return
    end
    Log.Line("trust %s: own closure=%s ZO_Dialogs_ShowDialog=%s ZO_KeybindStrip.AddKeybindButtonGroup=%s ZO_PreHook=%s",
        label, own, dialog, strip, hook)
end

---Place every hook now, while the add-ons after this one have yet to load: a hook they place is then seen.
local function InstallAtFileScope()
    local state = State.Create()
    ErrorCatcher.state = state
    state.trustApi = GameUtils.DetectTrustApi()
    ErrorCatcher.MemoryActions.Begin()
    -- In a pcall of its own: a figure the game does not give leaves the hooks below their turn.
    pcall(ErrorCatcher.FrameActions.Begin)

    Log.Line("v%s loading: trust check %s, stack traces %s, SecurePostHook %s",
        ErrorCatcher.version, state.trustApi and "on" or "unavailable",
        GameUtils.HasTraceback() and "on" or "unavailable", type(SecurePostHook) == "function" and "on" or "missing")
    LogTrustProbe("before hooks")
    -- A followed function that reads untrusted already was wrapped by an add-on that loaded before this one.
    -- Its wrapper ends up inside this add-on's own hook, where no stack trace taken by that hook shows it.
    if GameUtils.IsTrusted(ZO_Dialogs_ShowDialog) == false then
        state.wrappedBeforeLoad.ZO_Dialogs_ShowDialog = true
    end

    local installed = {}
    for _, name in ipairs(ErrorCatcher.HookActions.Install()) do
        installed[#installed + 1] = name
    end
    for _, name in ipairs(ErrorCatcher.ButtonActions.Install()) do
        installed[#installed + 1] = name
    end
    for _, name in ipairs(ErrorCatcher.SessionActions.Install()) do
        installed[#installed + 1] = name
    end
    ErrorCatcher.ErrorActions.Register()
    -- What is followed is the same on every UI load as a rule: its two lines wait for the saved variables,
    -- which say whether the UI load before had them the same.
    state.following[1] = "watching: " .. (#installed > 0 and table.concat(installed, ", ") or "nothing (no hook could be placed)")
    -- What is followed besides: the trail of the last things done, and the calls a merchant takes. Each in
    -- a pcall of its own: one that fails is said and leaves the hooks above, and the other, as they are.
    local also = {}
    for _, actions in ipairs({ "TrailActions", "StoreActions" }) do
        local ok, names = pcall(function()
            return ErrorCatcher[actions].Install()
        end)
        if ok then
            for _, name in ipairs(names) do
                also[#also + 1] = name
            end
        else
            Log.Line("internal error in %s.Install: %s", actions, tostring(names))
        end
    end
    state.following[2] = "also following: " .. (#also > 0 and table.concat(also, ", ") or "nothing")
    LogTrustProbe("after hooks")
    -- Last of all: from here the files and the callbacks of the add-ons that load after this one are followed,
    -- and nothing of this add-on's own start is among them.
    local ok, err = pcall(ErrorCatcher.WhoActions.Begin)
    if not ok then
        Log.Line("internal error in WhoActions.Begin: %s", tostring(err))
    end
end

local function OnAddOnLoaded()
    local state = ErrorCatcher.state
    state.savedVars = ZO_SavedVars:NewAccountWide(
        ErrorCatcher.savedVarsName,
        ErrorCatcher.savedVarsVersion,
        nil,
        state.savedVars
    )
    -- The lines so far are held until the library has loaded, which as a rule comes after this add-on.
    Log.TryFlush()
    GameUtils.Guard("Main.Following", function()
        if Log.ChangedSinceLastLoad("following", state.following) then
            for _, line in ipairs(state.following) do
                Log.Line("%s", line)
            end
        end
    end)()
    -- Each in a guard of its own: one that fails leaves the others their turn.
    GameUtils.Guard("Session.Start", ErrorCatcher.SessionActions.Start)()
    -- Right after the record of the UI load before: the lines say what changed across the way it ended.
    GameUtils.Guard("Load.ReadVersions", ErrorCatcher.LoadActions.ReadVersions)()
    GameUtils.Guard("Memory.Start", ErrorCatcher.MemoryActions.Start)()
    -- Right after the memory at load: what the files of each add-on took of it.
    GameUtils.Guard("Who.Start", ErrorCatcher.WhoActions.Start)()
    GameUtils.Guard("Frame.Start", ErrorCatcher.FrameActions.Start)()
    GameUtils.Guard("Stall.Start", ErrorCatcher.StallActions.Start)()
    GameUtils.Guard("Disk.Start", ErrorCatcher.DiskActions.Start)()
    GameUtils.Guard("Ledger.Start", ErrorCatcher.LedgerActions.Start)()
    GameUtils.Guard("Session.Register", ErrorCatcher.SessionActions.Register)(ErrorCatcher.MemoryActions.Note)
    GameUtils.Guard("Trail.Register", ErrorCatcher.TrailActions.Register)()
    GameUtils.Guard("Store.Register", ErrorCatcher.StoreActions.Register)()
    ErrorCatcher.LoadActions.StartWatch()
    -- In a step of its own: should the game refuse the call in a way pcall cannot catch, nothing else is lost.
    zo_callLater(GameUtils.Guard("Session.RequestSave", ErrorCatcher.SessionActions.RequestSave), 0)
end

local function OnPlayerActivated()
    -- Once per UI load: a zone change activates the player again.
    EVENT_MANAGER:UnregisterForEvent(ErrorCatcher.name, EVENT_PLAYER_ACTIVATED)
    -- Every add-on has loaded by now, the library too if it is there at all.
    EVENT_MANAGER:UnregisterForEvent(ErrorCatcher.name, EVENT_ADD_ON_LOADED)
    Log.Flush()
    GameUtils.Guard("Session.HookExport", ErrorCatcher.SessionActions.HookExport)()
    -- The game's add-on list is read in a step of its own, ahead of the scan that words it.
    zo_callLater(GameUtils.Guard("Load.ReadEnabled", ErrorCatcher.LoadActions.ReadEnabled), ADDON_LIST_DELAY_MS)
    -- What the add-on manager says beyond the list (saved variables on disk, add-ons the game disabled), in a
    -- step after it for the same reason.
    zo_callLater(GameUtils.Guard("Load.WriteOrder", ErrorCatcher.LoadActions.WriteOrder), ADDON_LIST_DELAY_MS + 250)
    zo_callLater(GameUtils.Guard("Session.ReadAddOns", ErrorCatcher.SessionActions.ReadAddOns), ADDON_LIST_DELAY_MS + 500)
    -- The frames of the arrival are summed up just ahead of the scan, whose own steps then count to no figure of theirs.
    zo_callLater(GameUtils.Guard("Frame.WriteArrival", ErrorCatcher.FrameActions.WriteArrival), SCAN_DELAY_MS - 250)
    -- With them the login ends for the shares by add-on: they are worded, and the event manager's own
    -- functions are put back.
    zo_callLater(GameUtils.Guard("Who.WriteLogin", ErrorCatcher.WhoActions.WriteLogin), SCAN_DELAY_MS - 200)
    zo_callLater(GameUtils.Guard("Scan.Start", function()
        ErrorCatcher.ScanActions.Start(false)
    end), SCAN_DELAY_MS)
    zo_callLater(GameUtils.Guard("Controls.Start", ErrorCatcher.ControlActions.Start), SCAN_DELAY_MS + CONTROLS_AFTER_SCAN_MS)
end

InstallAtFileScope()

-- This add-on's own load event attaches its saved variables; every later one is an add-on loading after it.
local ownLoaded = false
-- The first load event of any add-on: every add-on's files have run, and the watch on new globals ends.
local filesOver = false
local onFilesOver = GameUtils.Guard("Who.FilesOver", ErrorCatcher.WhoActions.FilesOver)
local onOtherLoaded = GameUtils.Guard("Load.OnOtherLoaded", ErrorCatcher.LoadActions.OnOtherLoaded)
local onOtherLoadedMemory = GameUtils.Guard("Memory.OnOtherLoaded", ErrorCatcher.MemoryActions.OnOtherLoaded)
local onOtherLoadedFrame = GameUtils.Guard("Frame.OnOtherLoaded", ErrorCatcher.FrameActions.OnOtherLoaded)
EVENT_MANAGER:RegisterForEvent(ErrorCatcher.name, EVENT_ADD_ON_LOADED, function(_eventId, addonName)
    if not filesOver then
        filesOver = true
        onFilesOver()
    end
    if addonName == ErrorCatcher.name then
        ownLoaded = true
        OnAddOnLoaded()
    elseif ownLoaded then
        -- The time and the memory first: the check below reads the game and would count to this add-on's figure.
        onOtherLoadedFrame(addonName)
        onOtherLoadedMemory(addonName)
        onOtherLoaded(addonName)
        -- The library's own handler of its load event runs after this one, so the held lines go out at the
        -- next load event, or a frame after the library's, whichever comes first.
        Log.TryFlush()
        if addonName == "LibConsoleLogger" then
            zo_callLater(Log.TryFlush, 0)
        end
    end
end)
EVENT_MANAGER:RegisterForEvent(ErrorCatcher.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
