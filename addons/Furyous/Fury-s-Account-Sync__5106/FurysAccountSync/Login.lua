-- Fury's Account Sync - login (offers or takes a newer snapshot), the slash command and the start of the addon.

local AS = FurysAccountSync
local I = AS.inner
local SetMainChar, OTHER_SYNC_MAIN_TEXT, OTHER_SYNC_TEXT = I.SetMainChar, I.OTHER_SYNC_MAIN_TEXT, I.OTHER_SYNC_TEXT
local AddonStamp = I.AddonStamp

local function Defaults()
    return {
        main         = nil,     -- "@Account" that snapshots come from
        snapshot     = nil,     -- the main's setup, see AS.TakeSnapshot
        accounts     = {},      -- ["@Account"] = { mode = "off" | "ask" | "auto", applied = time, seen = time,
                                --                  chars = { [characterId] = snapshot time copied }, last = {...},
                                --                  addonsAt = snapshot time (its "seen" time since 1.0.4) addon settings were copied for }
        undo         = {},      -- ["@Account"] = the addon settings the account had before copying, see AddonCopy.lua
        profiles     = {},      -- ["Profile name"] = the game's own settings under that name, see Profiles.lua
        profilesOn   = {},      -- [characterId] = the profile that character is on and its normal setup
        profileParts = { settings = true, keybinds = true, chat = true, layout = false, sound = false },   -- what Save keeps
        builds       = {},      -- ["Build name"] = build, see Builds.lua
        extra        = {},      -- ["SavedVariableName"] = true: addons the player added to the copy list
        pick         = {},      -- ["SavedVariableName"] = true / false: the player's tick for that addon, see Rules.lua
        what         = {        -- what an alt takes from the snapshot
            keybinds = true,
            chat     = true,
            addons   = false,   -- settings of the addons listed in Rules.lua (ends with a UI reload)
            guildList = false,  -- Guild Toolset's "Guilds to get alerts from" (off: each account keeps its own)
            layout   = false,   -- base game chat window, meters, quest tracker and HUD positions (ends with a UI reload)
            panels   = { gameplay = true, camera = true, interface = true, nameplates = true,
                         social = true, combat = true, accessibility = true },
        },
        autoSnapshot = false,   -- main takes a fresh snapshot at every logout, reload and zone change
        mainChar     = nil,     -- characterId of the main character: automatic snapshots only come from it
        mainCharName = nil,
        mainKeys     = false,   -- the main account's other characters take the main character's keybinds at login
        mainLayout   = false,   -- ... and its chat window, frame rate meter and quest tracker
        mainSettings = false,   -- ... and its game Settings pages and chat look
        builds_on    = false,   -- Character builds section
        buildParts   = { skills = true, cp = true, quick = true, gear = false },   -- what Load build puts on the character
    }
end

-- Fills in anything missing from older saved data without touching what is there.
local function Merge(into, from)
    for k, v in pairs(from) do
        if into[k] == nil then
            into[k] = v
        elseif type(v) == "table" and type(into[k]) == "table" then
            Merge(into[k], v)
        end
    end
end
local function SetTextColors()
    local H = AS.Theme.HEX
    I.C_HEAD, I.C_TEXT, I.C_SUB = "|c" .. H.BLUE, "|c" .. H.TEXT, "|c" .. H.SUB
    I.C_MUTED, I.C_GOOD, I.C_WARN = "|c" .. H.MUTED, "|c" .. H.GOOD, "|c" .. H.WARN
end

-- Whether this character would save or copy something by itself at login.
local function SyncsByItself()
    local sv = AS.SV()
    if AS.IsMain() and AS.IsMainChar() then return sv.autoSnapshot end
    if not sv.main or not sv.snapshot then return false end
    if AS.IsMain() then return sv.mainKeys or sv.mainLayout or sv.mainSettings end
    return AS.AccountRecord().mode ~= "off"
end

-- Login: offer or apply a newer snapshot
local function OnFirstActivation()
    local rec = AS.AccountRecord()
    local firstTime = (rec.seen or 0) == 0
    rec.seen = GetTimeStamp()
    local snap = AS.SV().snapshot
    AS.DropGoneProfiles()
    AS.AddWindowSpots()
    if AS.IsMain() and AS.OtherSyncActive() then AS.Msg(OTHER_SYNC_MAIN_TEXT, nil, "imp") end

    -- The first time an account logs in with this addon: LibFury's small welcome pop-up with a button that opens
    -- the window. A LibFury from before the pop-up writes the text as one chat line.
    if firstTime then
        local text
        if not AS.SV().main then
            text = GetString(SI_FURYSACCOUNTSYNC_WELCOME_TYPE_FAS_TO_SET_IT)
        elseif not AS.IsMain() and snap then
            text = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_MAIN_HAS_A_SETUP_THIS_ACCOUNT_CAN_COPY), AS.SV().main)
        elseif not AS.IsMain() then
            text = GetString(SI_FURYSACCOUNTSYNC_TYPE_FAS_TO_SEE_THE_SETUP)
        end
        if text then LibFury:QueueWelcome(AS.Theme, AS.Theme.MENU_NAME, text) end
    end

    -- Accounts that copied before remember what they copied (once).
    AS.SeedCopies()

    -- This login is the UI reload that followed a copy or an undo: say how it went.
    local reloaded = rec.reloaded
    rec.reloaded = nil
    if reloaded == "profile" then
        AS.SayProfile()
        return
    elseif reloaded == "undoone" then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THAT_ADDON_HAS_ITS_OWN_SETTINGS))
        return
    elseif reloaded == "undo" then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_ACCOUNT_S_OWN_ADDON_SETTINGS_ARE_BACK))
        return
    elseif reloaded then
        local last = rec.last
        if last and last.summary then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_SUMMARY), tostring(AS.SV().main), last.summary), nil,
                reloaded ~= "manual" and "minor" or nil)
        end
        if reloaded == "manual" and rec.report then
            AS.OpenWindow()
        end
        return
    end

    -- While a profile is on, nothing is copied. A character that is behind catches up at its next login.
    if I.SyncWaits(true) then
        if AS.ProfileHere() or SyncsByItself() then AS.Msg(I.WaitText(), nil, "minor") end
        return
    end

    -- Older installs knew the main character only by name: remember its id once it logs in.
    if AS.IsMain() and not AS.SV().mainChar and snap and snap.char == GetUnitName("player") then
        SetMainChar()
    end
    -- The main account's other characters take the main character's game settings and chat look,
    --  keybinds and chat window and meters, all off by default.
    -- Settings first (no reload), then keybinds; the window copy last because it may reload.
    if AS.IsMain() and (AS.SV().mainKeys or AS.SV().mainLayout or AS.SV().mainSettings) and snap and not AS.IsMainChar() then
        if AS.OtherSyncActive() then return end
        if AS.SV().mainSettings then AS.CopySettingsHere(true) end
        local function layout() if AS.SV().mainLayout then AS.CopyLayoutHere(true) end end
        if AS.SV().mainKeys then AS.CopyKeysHere(true, layout) else layout() end
        return
    end

    if not snap or AS.IsMain() or not AS.SV().main then return end
    if rec.mode == "off" then return end
    -- Game settings are per character; addon settings are per account.
    local charDone = AS.CopiedHere() >= snap.time
    local addonsDone = not AS.SV().what.addons or (rec.addonsAt or 0) >= AddonStamp(snap)
    if charDone and addonsDone then return end
    if AS.OtherSyncActive() then
        AS.Msg(OTHER_SYNC_TEXT, nil, "imp")
        return
    end
    local plan = AS.Plan(false, addonsDone)
    if AS.PlanCount(plan) == 0 then
        rec.chars[GetCurrentCharacterId()] = snap.time
        rec.applied = snap.time
        if AS.SV().what.addons then rec.addonsAt = AddonStamp(snap) end
    elseif rec.mode == "auto" then
        AS.Apply(true)
    elseif rec.mode == "ask" then
        AS.OpenWindow(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_S_SETUP_IS))
    end
end

-- Slash command
local function Slash(arg)
    local typed = zo_strtrim(arg or "")
    arg = zo_strlower(typed)
    if arg:sub(1, 5) == "undo " then
        AS.UndoOne(typed:sub(6))
    elseif arg:sub(1, 8) == "profile " then
        AS.SwitchByName(typed:sub(9))
    elseif arg == "normal" then
        AS.BackToNormal()
    elseif arg == "report" then
        AS.ShowReportBox()
    elseif arg == "snapshot" then
        AS.TakeSnapshot()
    elseif arg == "apply" then
        AS.Apply()
    elseif arg == "game" then
        AS.CopySettingsHere()
    elseif arg == "keys" then
        AS.CopyKeysHere()
    elseif arg == "windows" then
        AS.CopyLayoutHere()
    elseif arg == "undo" then
        AS.Undo()
    elseif arg == "settings" then
        AS.OpenSettings()
    elseif arg == "start" then
        AS.ShowWalkthrough()
    elseif arg == "guide" then
        AS.ShowStart()
    elseif AS.Theme.SlashWord(arg) then
        -- The same words after every Fury command (LibFury): move, options
    elseif arg == "" then
        AS.ToggleWindow()
    else
        if arg ~= "help" then
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_FAS_TYPED_ISN_T_A_COMMAND), arg))
        end
        AS.Msg(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), AS.title, AS.version))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_OPEN_THE_WINDOW_ALSO_ON))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_START_THE_START_HERE_GUIDE))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_GUIDE_HOW_IT_WORKS_IN))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_SNAPSHOT_TAKE_A_SNAPSHOT_ON))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_APPLY_COPY_THE_MAIN_S))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_GAME_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_KEYS_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_WINDOWS_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_PROFILE_NAME))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_NORMAL))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_UNDO_PUT_BACK_THIS_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_REPORT_MAKE_A_LINE_TO))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_SETTINGS_OPEN_THE_SETTINGS))
        AS.Theme.SlashHelp("/fas", "move", "help")
    end
end

-- Load
local function OnLoaded(_, addonName)
    if addonName ~= AS.name then return end
    EVENT_MANAGER:UnregisterForEvent(AS.name, EVENT_ADD_ON_LOADED)
    SetTextColors()

    local newInstall
    I.SV, newInstall = AS.Theme.SavedVars("FurysAccountSync_SV")
    -- The Start here walkthrough opens with the /fas window the first time, on a new install only.
    if newInstall then AS.SV().walkthroughPending = true end
    AS.Theme.KeepGuide(newInstall)
    Merge(I.SV, Defaults())
    -- 0.1.4 to 0.2.0 had the front and back bar as two choices; they are one again
    if AS.SV().buildParts.front ~= nil or AS.SV().buildParts.back ~= nil then
        AS.SV().buildParts.skills = (AS.SV().buildParts.front == true or AS.SV().buildParts.back == true)
        AS.SV().buildParts.front = nil
        AS.SV().buildParts.back = nil
    end
    -- Before 0.5.0 every listed addon was copied. An install that already copies addon settings
    -- keeps that: every listed addon starts ticked there. New installs start with the starter set.
    if not AS.SV().pickSet then
        AS.SV().pickSet = true
        for name in pairs(AS.SV().what.addons and AS.RULES or {}) do
            if AS.CopyRule(name) then AS.SV().pick[name] = true end
        end
    end
    -- HarvestMap joined the list in 0.5.1. An install that already copies addon settings gets it ticked.
    if not AS.SV().pickHarvest then
        AS.SV().pickHarvest = true
        if AS.SV().what.addons and AS.SV().pick.Harvest_SavedVars == nil then
            AS.SV().pick.Harvest_SavedVars = true
        end
    end
    AS.PruneUndo()

    AS.InitWindow()
    AS.InitSettings()

    EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(AS.name, EVENT_PLAYER_ACTIVATED)
        AS.TrimPChatLayouts()
        zo_callLater(OnFirstActivation, 3000)
    end)
    EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_PLAYER_DEACTIVATED, function()
        if AS.SV().autoSnapshot and AS.IsMain() then AS.TakeSnapshot(true, true) end
    end)

    AS.Theme.Slash(Slash, "/furysync", "/fas")   -- /fas only when it is free
end

EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_ADD_ON_LOADED, OnLoaded)
