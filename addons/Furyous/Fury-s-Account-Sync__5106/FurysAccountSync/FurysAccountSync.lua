-- Fury's Account Sync
-- Makes your other accounts on this PC match your main one: game settings, keybinds, chat look,
-- addon settings and window layout, plus character builds you can load onto any character.
-- The separate Windows tool does the same for addon settings with the game closed, including
-- addons that aren't turned on for an account.

FurysAccountSync = {
    name        = "FurysAccountSync",
    title       = "Fury's Account Sync",
    version     = "2027.01.01.02",
    toolUrl     = "https://github.com/AlbertHoffpauir/FurysAccountSync",
    SCENE       = "FurysAccountSync_Scene",
}
local AS = FurysAccountSync
AS.inner = {}   -- what this addon's own files share
local I = AS.inner

-- The game Settings pages this addon copies. Video and Audio are left out on purpose: they are kept
-- in UserSettings.txt, which every account on the same PC already shares.
AS.PANELS = {
    { key = "gameplay",      panel = SETTING_PANEL_GAMEPLAY },
    { key = "camera",        panel = SETTING_PANEL_CAMERA },
    { key = "interface",     panel = SETTING_PANEL_INTERFACE },
    { key = "nameplates",    panel = SETTING_PANEL_NAMEPLATES },
    { key = "social",        panel = SETTING_PANEL_SOCIAL },
    { key = "combat",        panel = SETTING_PANEL_COMBAT },
    { key = "accessibility", panel = SETTING_PANEL_ACCESSIBILITY },
}
-- Page names are the game's own (SI_SETTINGSYSTEMPANEL*), as on the game's Settings menu.
for _, p in ipairs(AS.PANELS) do p.name = GetString("SI_SETTINGSYSTEMPANEL", p.panel) end

function AS.SV() return I.SV end

function AS.Account() return GetDisplayName() end

function AS.IsMain() return I.SV.main ~= nil and I.SV.main == GetDisplayName() end

-- The main character is the one on the main account whose keybinds the others copy, and the only one
-- an automatic snapshot comes from. Before 0.5.7 every character of the main snapshotted at logout, so
-- a character without your addon keys could wipe them from the snapshot.
function AS.IsMainChar()
    if I.SV.mainChar then return I.SV.mainChar == GetCurrentCharacterId() end
    if I.SV.snapshot and I.SV.snapshot.char then return I.SV.snapshot.char == GetUnitName("player") end
    return true
end

function AS.MainCharName()
    return I.SV.mainCharName or (I.SV.snapshot and I.SV.snapshot.char) or nil
end

local function SetMainChar()
    I.SV.mainChar = GetCurrentCharacterId()
    I.SV.mainCharName = GetUnitName("player")
end

function AS.AccountRecord(acct)
    acct = acct or GetDisplayName()
    local rec = I.SV.accounts[acct]
    if not rec then
        rec = { mode = "off", applied = 0, seen = 0 }
        I.SV.accounts[acct] = rec
    end
    if not rec.chars then rec.chars = {} end
    return rec
end

-- The game keeps settings, keybinds and chat colors per character, so each character copies the
-- snapshot once. This is the time of the snapshot this character last copied (0 = never).
function AS.CopiedHere()
    return AS.AccountRecord().chars[GetCurrentCharacterId()] or 0
end

-- Synced Account Settings (another addon) puts its own saved settings and every keybind back a few
-- seconds after each login, which undoes whatever is copied here. True while it is doing that on
-- this account.
function AS.OtherSyncActive()
    local other = AccountSettings
    return type(other) == "table" and type(other.sv) == "table" and other.sv.sync == true and other.sv.tracked == true
end

local OTHER_SYNC_MAIN_TEXT = GetString(SI_FURYSACCOUNTSYNC_SYNCED_ACCOUNT_SETTINGS_IS_SYNCING_THIS_ACCOUNT)

local OTHER_SYNC_TEXT = GetString(SI_FURYSACCOUNTSYNC_SYNCED_ACCOUNT_SETTINGS_IS_TURNED_ON_FOR_THIS)

-- Small helpers
function AS.Msg(text, feature, kind)
    -- Feature and kind ("imp" or "minor") let the Chat messages setting quiet a line.
    AS.Theme.Chat(text, feature, kind)   -- the shared chat line (LibFury)
end

-- A line for Fury's Command Center's inbox (an optional addon), for a copy that ran by itself at login
-- while you may not have been reading chat. A click on the line opens this addon's window.
function AS.Inbox(text, level)
    local CC = rawget(_G, "FurysCommandCenter")
    if not (CC and CC.Post) then return end
    CC:Post({ addon = AS.Theme.MENU_NAME, text = text, level = level, open = function() AS.OpenWindow() end })
end

function AS.When(ts)
    if not ts or ts == 0 then return GetString(SI_FURYSACCOUNTSYNC_NEVER) end
    return AS.Theme.DateTime(ts)   -- "Dec 2 3:05 PM", 12 or 24 hour as picked in Fury's Command Center
end

-- Some action-bar and quickslot calls are protected in some game versions and not in others.
function AS.Call(fnName, ...)
    if IsProtectedFunction(fnName) then
        return CallSecureProtected(fnName, ...)
    end
    return _G[fnName](...)
end

I.SetMainChar, I.OTHER_SYNC_MAIN_TEXT, I.OTHER_SYNC_TEXT = SetMainChar, OTHER_SYNC_MAIN_TEXT, OTHER_SYNC_TEXT
