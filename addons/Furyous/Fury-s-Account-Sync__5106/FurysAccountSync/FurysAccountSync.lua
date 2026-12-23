-- Fury's Account Sync
-- Makes your other accounts on this PC match your main one: game settings, keybinds, chat look,
-- addon settings and window layout, plus character builds you can load onto any character.
-- The separate Windows tool does the same for addon settings with the game closed, including
-- addons that aren't turned on for an account.
--
-- Saved data lives in one file that every account on this PC shares (SavedVariables are per PC,
-- not per account), so an alt can read the snapshot the main account took.

FurysAccountSync = {
    name        = "FurysAccountSync",
    title       = "Fury's Account Sync",
    version     = "2026.12.22.05",
    toolUrl     = "https://github.com/AlbertHoffpauir/FurysAccountSync",
    SCENE       = "FurysAccountSync_Scene",
}
local AS = FurysAccountSync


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

-- Setting groups never touched: graphics and sound (shared per PC already), account and voice
-- details, debug options and menu buttons that run an action instead of holding a value.
local SKIP_SYSTEM = {
    [SETTING_TYPE_GRAPHICS]        = true,
    [SETTING_TYPE_AUDIO]           = true,
    [SETTING_TYPE_ACCOUNT]         = true,
    [SETTING_TYPE_VOICE]           = true,
    [SETTING_TYPE_DEVELOPER_DEBUG] = true,
    [SETTING_TYPE_CUSTOM]          = true,
}

------------------------------------------------------------------------------
-- Saved data
------------------------------------------------------------------------------
local SV

local function Defaults()
    return {
        main         = nil,     -- "@Account" that snapshots come from
        snapshot     = nil,     -- the main's setup, see AS.TakeSnapshot
        accounts     = {},      -- ["@Account"] = { mode = "off" | "ask" | "auto", applied = time, seen = time,
                                --                  chars = { [characterId] = snapshot time copied }, last = {...},
                                --                  addonsAt = snapshot time (its "seen" time since 1.0.4) addon settings were copied for }
        undo         = {},      -- ["@Account"] = the addon settings the account had before copying, see AddonCopy.lua
        builds       = {},      -- ["Build name"] = build, see Builds.lua
        extra        = {},      -- ["SavedVariableName"] = true: addons the player added to the copy list
        pick         = {},      -- ["SavedVariableName"] = true / false: the player's tick for that addon, see Rules.lua
        what         = {        -- what an alt takes from the snapshot
            keybinds = true,
            chat     = true,
            addons   = false,   -- settings of the addons listed in Rules.lua (ends with a UI reload)
            layout   = false,   -- base game chat window, meters, quest tracker and HUD positions (ends with a UI reload)
            panels   = { gameplay = true, camera = true, interface = true, nameplates = true,
                         social = true, combat = true, accessibility = true },
        },
        autoSnapshot = false,   -- main takes a fresh snapshot at every logout, reload and zone change
        mainChar     = nil,     -- characterId of the main character: automatic snapshots only come from it
        mainCharName = nil,
        mainKeys     = false,   -- the main account's other characters take the main character's keybinds at login
        mainLayout   = false,   -- ... and its chat window, frame rate meter and quest tracker (2026.12.12.03)
        mainSettings = false,   -- ... and its game Settings pages and chat look (2026.12.18.02)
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

function AS.SV() return SV end

function AS.Account() return GetDisplayName() end

function AS.IsMain() return SV.main ~= nil and SV.main == GetDisplayName() end

-- 0.5.7: the main character is the one on the main account whose keybinds the others copy, and the
-- only one an automatic snapshot comes from. Before 0.5.7 every character of the main snapshotted
-- at logout, so a character without your addon keys could wipe them from the snapshot.
-- Snapshots older than 0.5.7 only kept the character's name.
function AS.IsMainChar()
    if SV.mainChar then return SV.mainChar == GetCurrentCharacterId() end
    if SV.snapshot and SV.snapshot.char then return SV.snapshot.char == GetUnitName("player") end
    return true
end

function AS.MainCharName()
    return SV.mainCharName or (SV.snapshot and SV.snapshot.char) or nil
end

local function SetMainChar()
    SV.mainChar = GetCurrentCharacterId()
    SV.mainCharName = GetUnitName("player")
end

function AS.AccountRecord(acct)
    acct = acct or GetDisplayName()
    local rec = SV.accounts[acct]
    if not rec then
        rec = { mode = "off", applied = 0, seen = 0 }
        SV.accounts[acct] = rec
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

------------------------------------------------------------------------------
-- Small helpers
------------------------------------------------------------------------------
function AS.Msg(text, feature, kind)
    -- 2026.12.11: feature and kind ("imp" or "minor") let the Chat messages setting quiet a line.
    AS.Theme.Chat(text, feature, kind)   -- 0.5.4: the shared chat line (LibFury)
end

-- 2026.12.21.07 (one-product review, C6): a line for Fury's Command Center's inbox (an optional addon),
-- for a copy that ran by itself at login while you may not have been reading chat. A click on
-- the line opens this addon's window.
function AS.Inbox(text, level)
    local CC = rawget(_G, "FurysCommandCenter")
    if not (CC and CC.Post) then return end
    CC:Post({ addon = AS.Theme.MENU_NAME, text = text, level = level, open = function() AS.OpenWindow() end })
end

function AS.When(ts)
    if not ts or ts == 0 then return GetString(SI_FURYSACCOUNTSYNC_NEVER) end
    return AS.Theme.DateTime(ts)   -- 1.0.5: "Dec 2 3:05 PM", 12 or 24 hour as picked in Fury's Command Center
end

-- Some action-bar and quickslot calls are protected in some game versions and not in others.
function AS.Call(fnName, ...)
    if IsProtectedFunction(fnName) then
        return CallSecureProtected(fnName, ...)
    end
    return _G[fnName](...)
end

local function TextOf(id)
    if type(id) == "number" then return GetString(id) end
    if type(id) == "string" then return id end
    return ""
end

------------------------------------------------------------------------------
-- Reading the game's Settings pages
------------------------------------------------------------------------------
-- The game keeps every option shown in its Settings menu in ZO_SharedOptions_SettingsData,
-- by page, then setting group, then setting. We read the list from there instead of keeping our own,
-- so new options the game adds are picked up without an update.
local function ForEachSetting(panel, fn)
    local page = ZO_SharedOptions_SettingsData[panel]
    if type(page) ~= "table" then return end
    for system, settings in pairs(page) do
        if type(settings) == "table" then
            for settingId, data in pairs(settings) do
                if type(data) == "table" then
                    local s = data.system or system
                    local i = data.settingId or settingId
                    local language = (s == SETTING_TYPE_UI and i == UI_SETTING_TEXT_LANGUAGE)
                                  or s == SETTING_TYPE_LANGUAGE
                    if type(s) == "number" and type(i) == "number" and not SKIP_SYSTEM[s] and not language then
                        fn(s, i, TextOf(data.text), data)
                    end
                end
            end
        end
    end
end

local function Captureable(value)
    return value ~= nil and value ~= ""
end

-- A setting's value the way the game's Settings menu words it: Off and On for a tickbox, the
-- game's own text for a choice where the game has one. Anything else is shown as it is stored.
local optionData
local function ValueText(system, settingId, value)
    local text = tostring(value)
    if not optionData then
        optionData = {}
        for _, p in ipairs(AS.PANELS) do
            ForEachSetting(p.panel, function(s, i, _, data) optionData[s .. ":" .. i] = data end)
        end
    end
    local data = optionData[system .. ":" .. settingId]
    if not data then return text end
    if data.controlType == OPTIONS_CHECKBOX then
        if text == "1" or text == "true" then return GetString(SI_CHECK_BUTTON_ON) end
        if text == "0" or text == "false" then return GetString(SI_CHECK_BUTTON_OFF) end
    elseif type(data.valueStringPrefix) == "string" then
        local stringId = _G[data.valueStringPrefix .. text]
        if type(stringId) == "number" and GetString(stringId) ~= "" then return GetString(stringId) end
    end
    return text
end

------------------------------------------------------------------------------
-- Keybinds
------------------------------------------------------------------------------
local function Combo(key, m1, m2, m3, m4)
    return key .. ":" .. (m1 or 0) .. ":" .. (m2 or 0) .. ":" .. (m3 or 0) .. ":" .. (m4 or 0)
end

-- Calls fn(layer, category, action, actionName) for every action the player can rebind.
local function ForEachAction(fn)
    for layer = 1, GetNumActionLayers() do
        local _, numCategories = GetActionLayerInfo(layer)
        for category = 1, numCategories do
            local _, numActions = GetActionLayerCategoryInfo(layer, category)
            for action = 1, numActions do
                local actionName, isRebindable, isHidden = GetActionInfo(layer, category, action)
                if isRebindable and not isHidden then
                    fn(layer, category, action, actionName)
                end
            end
        end
    end
end

-- The snapshot keeps the name of every action plus the slots that hold a key. A slot of a listed
-- action that isn't in "binds" is unbound on the main. (Most slots are empty, so listing every one
-- made the saved file ten times bigger.)
local function ReadKeybinds()
    local actions, binds = {}, {}
    ForEachAction(function(layer, category, action, actionName)
        actions[#actions + 1] = actionName
        for binding = 1, GetMaxBindingsPerAction() do
            local key, m1, m2, m3, m4 = GetActionBindingInfo(layer, category, action, binding)
            if key ~= 0 then
                binds[#binds + 1] = { actionName, binding, key, m1, m2, m3, m4 }
            end
        end
    end)
    return actions, binds
end

-- Every slot the snapshot knows about as { actionName, slot, key, m1, m2, m3, m4 }, key 0 = unbound.
-- Snapshots from 0.1.0 and 0.1.1 already stored that list as "keybinds".
local function SnapshotSlots(snap)
    if snap.keybinds then return snap.keybinds end
    local held = {}
    for _, k in ipairs(snap.binds or {}) do held[k[1] .. "#" .. k[2]] = k end
    local list = {}
    for _, actionName in ipairs(snap.actions or {}) do
        for binding = 1, GetMaxBindingsPerAction() do
            list[#list + 1] = held[actionName .. "#" .. binding] or { actionName, binding, 0, 0, 0, 0, 0 }
        end
    end
    return list
end

local function SnapshotKeyCounts(snap)
    if snap.keybinds then
        local bound = 0
        for _, k in ipairs(snap.keybinds) do if k[3] ~= 0 then bound = bound + 1 end end
        return bound
    end
    return #(snap.binds or {})
end

------------------------------------------------------------------------------
-- Chat look (colors, text size, fade). Chat tabs and the window's place are saved per character by
-- the game and are copied by the Windows tool.
------------------------------------------------------------------------------
local function ReadChat()
    local colors = {}
    for category = CHAT_CATEGORY_MIN_VALUE, CHAT_CATEGORY_MAX_VALUE do
        local r, g, b = GetChatCategoryColor(category)
        if r then colors[category] = { r, g, b } end
    end
    return {
        colors   = colors,
        fontSize = KEYBOARD_CHAT_SYSTEM:GetFontSizeFromSetting(),
        minAlpha = KEYBOARD_CHAT_SYSTEM:GetMinAlpha(),
    }
end

------------------------------------------------------------------------------
-- 1.0.4: two times on a snapshot
------------------------------------------------------------------------------
-- snap.time  when the game settings, keybinds and chat look in it last changed. A character has
--            the latest snapshot when it copied at or after this time.
-- snap.seen  when the main last took a snapshot at all, changed or not. Addon settings are not in
--            the snapshot (they are read from the main's own saved settings), so the other
--            accounts look at them again after every play session of the main.
-- Before 1.0.4 an automatic snapshot got a new time at every loading screen even when nothing had
-- changed, so every other account always looked behind.
local function AddonStamp(snap)
    return snap.seen or snap.time
end

local function SameData(a, b)
    if type(a) ~= type(b) then return false end
    -- numbers come back from the saved file with fewer digits (a chat color of 0.78431374 is saved as 0.7843137383)
    if type(a) == "number" then return math.abs(a - b) < 0.0001 end
    if type(a) ~= "table" then return a == b end
    for key, value in pairs(a) do
        if not SameData(value, b[key]) then return false end
    end
    for key in pairs(b) do
        if a[key] == nil then return false end
    end
    return true
end

------------------------------------------------------------------------------
-- Choosing the main account
------------------------------------------------------------------------------
local AskReload   -- the confirm pop-up, defined further down

-- Makes the account you're on the main, after a pop-up. When another account was the main,
-- that account's snapshot is dropped: it describes the old main, not this one.
function AS.MakeMain()
    local me = GetDisplayName()
    if SV.main == me then return end
    local old = SV.main
    local function go()
        SV.main = me
        SetMainChar()
        local dropped = false
        if SV.snapshot and SV.snapshot.by ~= me then
            SV.snapshot = nil
            dropped = true
        end
        if dropped then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACCOUNT_IS_NOW_THE_MAIN_THE_SNAPSHOT_FROM), me, tostring(old)))
        else
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACCOUNT_IS_NOW_THE_MAIN_PRESS_TAKE), me))
        end
        AS.RefreshWindow()
    end
    if not old then
        -- 0.5.5: the first pick asks too (Albert: nothing that sticks happens on one click).
        AskReload(GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN),
            zo_strformat(GetString(SI_FURYSACCOUNTSYNC_MAKE_ACCOUNT_THE_MAIN_ACCOUNT), me),
            GetString(SI_FURYSACCOUNTSYNC_MAKE_IT_THE_MAIN), go)
        return
    end
    AskReload(GetString(SI_FURYSACCOUNTSYNC_CHANGE_THE_MAIN_ACCOUNT),
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS_MAKE_THE_MAIN), old, me),
        GetString(SI_FURYSACCOUNTSYNC_CHANGE_THE_MAIN), go)
end

------------------------------------------------------------------------------
-- Snapshot (main account only)
------------------------------------------------------------------------------
-- auto: the automatic snapshot at logout, reload or zone change. It only runs on the main character.
-- A snapshot you take with the button makes the character you're on the main character.
function AS.TakeSnapshot(quiet, auto)
    if not AS.IsMain() then
        if not quiet then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_ONLY_THE_MAIN_ACCOUNT_TAKES_SNAPSHOTS)) end
        return false
    end
    if auto and not AS.IsMainChar() then return false end
    if not auto then SetMainChar() end
    local actions, binds = ReadKeybinds()
    local snap = {
        by       = GetDisplayName(),
        char     = GetUnitName("player"),
        charId   = GetCurrentCharacterId(),
        time     = GetTimeStamp(),
        settings = {},
        actions  = actions,
        binds    = binds,
        chat     = ReadChat(),
    }
    local count = 0
    for _, p in ipairs(AS.PANELS) do
        local list = {}
        ForEachSetting(p.panel, function(system, settingId, text)
            local value = GetSetting(system, settingId)
            if Captureable(value) then
                list[#list + 1] = { s = system, i = settingId, v = value, t = text }
                count = count + 1
            end
        end)
        snap.settings[p.key] = list
    end
    snap.seen = snap.time
    -- 1.0.4: an automatic snapshot that holds exactly what the last one held keeps that one's time.
    local old = SV.snapshot
    if auto and old and old.by == snap.by and old.charId == snap.charId
       and SameData(old.settings, snap.settings) and SameData(old.actions, snap.actions)
       and SameData(old.binds, snap.binds) and SameData(old.chat, snap.chat) then
        old.seen = snap.time
        return true
    end
    SV.snapshot = snap
    if not quiet then
        if #binds == 1 then
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_SNAPSHOT_TAKEN_N_GAME_SETTINGS_1_KEYBIND), count))
        else
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_SNAPSHOT_TAKEN_N_GAME_SETTINGS_N_KEYBINDS), count, #binds))
        end
        if AS.OtherSyncActive() then AS.Msg(OTHER_SYNC_MAIN_TEXT) end
    end
    AS.RefreshWindow()
    return true
end

------------------------------------------------------------------------------
-- What would change on this account
------------------------------------------------------------------------------
-- Returns a plan: { settings = { {s, i, v, t, old, page} }, unbind = {...}, bind = {...}, steal = {...},
--                   keysMissing = n, chat = bool, chatData = {...}, addons = {...}, layout = {...} }
-- unbind: slots the main has empty. bind: slots that get the main's key. steal: slots outside the
-- snapshot that hold a key the main uses for something else, cleared so the key can move.
-- addons and layout: see AddonCopy.lua. gameOnly leaves those two out.
-- keysOnly: just the keybinds (the main account's other characters, 0.5.7).
-- settingsOnly: just the ticked Settings pages and chat look (the main account's other characters, 2026.12.18.02).
function AS.Plan(gameOnly, skipAddons, keysOnly, settingsOnly)
    local snap = SV.snapshot
    local plan = { settings = {}, unbind = {}, bind = {}, steal = {}, keysMissing = 0, chat = false, addons = {}, layout = {} }
    if not snap then return plan end
    local what = SV.what
    if keysOnly then
        gameOnly = true
        what = { keybinds = true, chat = false, panels = {} }
    elseif settingsOnly then
        gameOnly = true
        what = { keybinds = false, chat = SV.what.chat, panels = SV.what.panels }
    end
    if not gameOnly then
        if what.addons and not skipAddons then plan.addons = AS.AddonPlan() end
        if what.layout then plan.layout = AS.LayoutPlan() end
    end

    for _, p in ipairs(AS.PANELS) do
        if what.panels[p.key] then
            for _, e in ipairs(snap.settings[p.key] or {}) do
                local cur = GetSetting(e.s, e.i)
                if Captureable(cur) and tostring(cur) ~= tostring(e.v) then
                    plan.settings[#plan.settings + 1] = { s = e.s, i = e.i, v = e.v, t = e.t, old = cur, page = p.name }
                end
            end
        end
    end

    if what.keybinds then
        local slots = SnapshotSlots(snap)
        local wanted = {}        -- what the main has in each slot
        for _, k in ipairs(slots) do wanted[k[1] .. "#" .. k[2]] = Combo(k[3], k[4], k[5], k[6], k[7]) end
        local changing = {}      -- slots this plan already clears or rebinds
        for _, k in ipairs(slots) do
            local layer, category, action = GetActionIndicesFromName(k[1])
            if layer and category and action then
                local key, m1, m2, m3, m4 = GetActionBindingInfo(layer, category, action, k[2])
                if key ~= k[3] or m1 ~= (k[4] or 0) or m2 ~= (k[5] or 0) or m3 ~= (k[6] or 0) or m4 ~= (k[7] or 0) then
                    local entry = { layer, category, action, k[2], k[3], k[4] or 0, k[5] or 0, k[6] or 0, k[7] or 0, k[1], had = key }
                    changing[layer .. ":" .. category .. ":" .. action .. ":" .. k[2]] = true
                    if k[3] == 0 or k[3] == nil then
                        plan.unbind[#plan.unbind + 1] = entry
                    else
                        plan.bind[#plan.bind + 1] = entry
                    end
                end
            else
                plan.keysMissing = plan.keysMissing + 1
            end
        end
        -- A key the main uses can be held here by something the snapshot doesn't cover, for example
        -- an addon the main doesn't run. That slot has to be cleared first or the key can't move.
        if #plan.bind > 0 then
            local held = {}
            ForEachAction(function(layer, category, action, actionName)
                for binding = 1, GetMaxBindingsPerAction() do
                    local key, m1, m2, m3, m4 = GetActionBindingInfo(layer, category, action, binding)
                    if key ~= 0 then
                        held[layer .. "|" .. Combo(key, m1, m2, m3, m4)] = { layer, category, action, binding, 0, 0, 0, 0, 0, actionName, had = key }
                    end
                end
            end)
            for _, e in ipairs(plan.bind) do
                local combo = Combo(e[5], e[6], e[7], e[8], e[9])
                local holder = held[e[1] .. "|" .. combo]
                if holder then
                    local slotKey = holder[1] .. ":" .. holder[2] .. ":" .. holder[3] .. ":" .. holder[4]
                    local sameSlot = (holder[2] == e[2] and holder[3] == e[3] and holder[4] == e[4])
                    -- left alone when the main really has this key on both actions
                    if not sameSlot and not changing[slotKey] and wanted[holder[10] .. "#" .. holder[4]] ~= combo then
                        changing[slotKey] = true
                        holder.takenBy = e[10]
                        plan.steal[#plan.steal + 1] = holder
                    end
                end
            end
        end
    end

    if what.chat and snap.chat then
        local c = snap.chat
        local differs = (c.fontSize ~= KEYBOARD_CHAT_SYSTEM:GetFontSizeFromSetting())
                     or (math.abs((c.minAlpha or 0) - KEYBOARD_CHAT_SYSTEM:GetMinAlpha()) > 0.002)   -- saved numbers come back with fewer digits
        for category, rgb in pairs(c.colors or {}) do
            local r, g, b = GetChatCategoryColor(category)
            if r and (math.abs(r - rgb[1]) > 0.002 or math.abs(g - rgb[2]) > 0.002 or math.abs(b - rgb[3]) > 0.002) then
                differs = true
            end
        end
        plan.chat = differs
        plan.chatData = c
    end
    return plan
end

local function KeyCount(plan)
    return #plan.unbind + #plan.bind + #plan.steal
end

-- Addon settings and window layout: the parts that need a UI reload to show.
local function ReloadCount(plan)
    return #plan.addons + #plan.layout
end

function AS.PlanCount(plan)
    return #plan.settings + #plan.unbind + #plan.bind + #plan.steal + (plan.chat and 1 or 0) + ReloadCount(plan)
end

------------------------------------------------------------------------------
-- Describing a plan (used by the preview and by the report after copying)
------------------------------------------------------------------------------
-- Text colors follow the theme (2026.12.19). AS.Theme is made in Fury.lua, which loads after this file,
-- so they are filled in when the addon finishes loading (SetTextColors in OnLoaded).
local C_HEAD, C_TEXT, C_SUB, C_MUTED, C_GOOD, C_WARN = "", "", "", "", "", ""
local function SetTextColors()
    local H = AS.Theme.HEX
    C_HEAD, C_TEXT, C_SUB, C_MUTED, C_GOOD, C_WARN = "|c" .. H.BLUE, "|c" .. H.TEXT, "|c" .. H.SUB, "|c" .. H.MUTED, "|c" .. H.GOOD, "|c" .. H.WARN
end

local function ActionLabel(actionName)
    local stringId = _G["SI_BINDING_NAME_" .. actionName]
    if type(stringId) == "number" and GetString(stringId) ~= "" then return GetString(stringId) end
    return actionName
end

local function KeyLabel(e)
    local label = ActionLabel(e[10])
    if e[4] > 1 then label = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACTION_KEY_N), label, tostring(e[4])) end
    return label
end

local function PlanLines(plan, add)
    local byPage, order = {}, {}
    for _, e in ipairs(plan.settings) do
        if not byPage[e.page] then byPage[e.page] = {}; order[#order + 1] = e.page end
        table.insert(byPage[e.page], e)
    end
    for _, page in ipairs(order) do
        add(C_HEAD .. page .. "|r " .. C_MUTED .. "(" .. #byPage[page] .. ")|r")
        for _, e in ipairs(byPage[page]) do
            local name = (e.t ~= "" and e.t) or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTING_N_N), tostring(e.s), tostring(e.i))
            add("  " .. C_TEXT .. name .. "|r  " .. C_MUTED .. ValueText(e.s, e.i, e.old) .. " > |r" ..
                C_TEXT .. ValueText(e.s, e.i, e.v) .. "|r")
        end
    end
    if KeyCount(plan) > 0 then
        add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_KEYBINDS) .. C_MUTED .. "(" .. KeyCount(plan) .. ")|r")
        local shown = 0
        for _, list in ipairs({ plan.bind, plan.steal, plan.unbind }) do
            for _, e in ipairs(list) do
                if shown < 60 then
                    local keyText = (e[5] and e[5] ~= 0) and ZO_Keybindings_GetBindingStringFromKeys(e[5], e[6], e[7], e[8], e[9]) or GetString(SI_FURYSACCOUNTSYNC_NOT_BOUND)
                    local why = ""
                    if e.takenBy then why = "  " .. C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_USES_ITS_KEY_FOR_ACTION), ActionLabel(e.takenBy)) end
                    add("  " .. C_TEXT .. KeyLabel(e) .. "|r  " .. C_MUTED .. "> |r" .. C_TEXT .. keyText .. "|r" .. why)
                end
                shown = shown + 1
            end
        end
        if shown > 60 then add("  " .. C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_AND_N_MORE), tostring(shown - 60))) end
    end
    if plan.chat then
        add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_CHAT) .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_COLORS_TEXT_SIZE_AND_FADE))
    end
    if #plan.addons > 0 then
        add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS) .. C_MUTED .. "(" .. #plan.addons .. ")|r")
        for _, e in ipairs(plan.addons) do
            local detail = e.added and (GetString(SI_FURYSACCOUNTSYNC_NONE_HERE_YET)) or (e.parts == 1 and (GetString(SI_FURYSACCOUNTSYNC_N1_PART_DIFFERS)) or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_PARTS_DIFFER), tostring(e.parts)))
            local name = e.name
            if e.profile ~= "Default" then name = name .. " (" .. tostring(e.profile) .. ")" end
            add("  " .. C_TEXT .. name .. "|r  " .. C_MUTED .. detail .. "|r")
        end
    end
    if #plan.layout > 0 then
        local names = {}
        for _, part in ipairs(plan.layout) do names[#names + 1] = part.name end
        add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_WINDOW_LAYOUT) .. C_TEXT .. table.concat(names, ", ") .. "|r")
    end
end

------------------------------------------------------------------------------
-- Apply the snapshot to this character
------------------------------------------------------------------------------
-- Keybind changes go to the server one message each. They are sent a few at a time with a short
-- pause, not all at once, so a big first copy can't flood the connection.
local KEY_BATCH    = 4
local KEY_PAUSE_MS = 150

local function SendKeybinds(calls, done)
    local index = 1
    local function step()
        if IsUnitInCombat("player") then
            done(false)
            return
        end
        for _ = 1, KEY_BATCH do
            local c = calls[index]
            if not c then break end
            if c.unbind then
                CallSecureProtected("UnbindKeyFromAction", c[1], c[2], c[3], c[4])
            else
                CallSecureProtected("BindKeyToAction", c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8], c[9])
            end
            index = index + 1
        end
        if index > #calls then
            -- give the last ones a moment to land before checking the result
            zo_callLater(function() done(true) end, 500)
        else
            zo_callLater(step, KEY_PAUSE_MS)
        end
    end
    step()
end

-- Clear first, then bind, so a key moving from one action to another lands where it belongs:
-- slots the main has empty, slots in the way, and the old key of every slot that gets a new one.
local function KeyCalls(plan)
    local calls = {}
    for _, e in ipairs(plan.unbind) do calls[#calls + 1] = { e[1], e[2], e[3], e[4], unbind = true } end
    for _, e in ipairs(plan.steal) do calls[#calls + 1] = { e[1], e[2], e[3], e[4], unbind = true } end
    for _, e in ipairs(plan.bind) do
        if e.had and e.had ~= 0 then calls[#calls + 1] = { e[1], e[2], e[3], e[4], unbind = true } end
    end
    for _, e in ipairs(plan.bind) do calls[#calls + 1] = { e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9] } end
    return calls
end

-- Nothing reloads the UI without asking (0.2.4, Albert): a pop-up says why, with a button
-- to reload and Cancel. yes picks the dialog with that button text. Changing the main asks the same way.
-- 0.5.4: the pop-up is the shared one (LibFury), the same in every Fury addon.
AskReload = function(title, text, yes, onYes, onNo)
    AS.Theme.Confirm(title, text, yes, onYes, onNo)
end

-- Asks to reload the UI so the addons and the base game read what was just copied into their saved data.
local function ReloadSoon(rec, auto)
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THE_ADDON_SETTINGS_ARE_COPIED_TYPE), nil, auto and "imp" or nil)
        return
    end
    -- Set before asking, so the report also shows after a /reloadui you type later.
    rec.reloaded = auto and "auto" or "manual"
    AskReload("Fury's Account Sync",
        GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_S_ADDON_SETTINGS),
        GetString(SI_LIBFURY_THEME_RELOAD_NOW),
        function() ReloadUI("ingame") end,
        function() AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THE_COPIED_ADDON_SETTINGS_LOAD_AT)) end)
end

-- Chat colors, text size and fade.
local function SetChat(plan)
    if plan.chat then
        local c = plan.chatData
        for category, rgb in pairs(c.colors or {}) do
            -- only the colors that differ: a first Apply used to rewrite all ~50 in one frame
            local r, g, b = GetChatCategoryColor(category)
            if math.abs(r - rgb[1]) > 0.002 or math.abs(g - rgb[2]) > 0.002 or math.abs(b - rgb[3]) > 0.002 then
                SetChatCategoryColor(category, rgb[1], rgb[2], rgb[3])
            end
        end
        if c.fontSize then
            SetChatFontSize(c.fontSize)   -- the saved setting; SetFontSize alone only re-fonts the open windows
            KEYBOARD_CHAT_SYSTEM:SetFontSize(c.fontSize)
        end
        if c.minAlpha then KEYBOARD_CHAT_SYSTEM:SetMinAlpha(c.minAlpha) end
    end
end

-- Puts a plan's game settings and chat look on this character, then calls done().
-- 2026.12.21.04: the settings go a batch per frame, so a big first copy doesn't hitch the game.
local SETTING_BATCH = 20

local function SetSettingsAndChat(plan, done)
    local index = 1
    local function step()
        for _ = 1, SETTING_BATCH do
            local e = plan.settings[index]
            if not e then break end
            SetSetting(e.s, e.i, e.v)
            index = index + 1
        end
        if index <= #plan.settings then
            zo_callLater(function() step() end, 0)
            return
        end
        -- The game holds many settings (Auto Loot among them) until its Settings menu closes, and only
        -- then sends them to the server. Without this they looked set but were gone at the next login.
        if #plan.settings > 0 then SendAllCachedSettingMessages() end
        SetChat(plan)
        done()
    end
    step()
end

local function FinishApply(snap, plan, finished, secondTry, auto)
    local after = AS.Plan(true)
    -- Anything that didn't land gets one more go before it is reported.
    if finished and not secondTry and KeyCount(after) > 0 then
        SendKeybinds(KeyCalls(after), function(done) FinishApply(snap, plan, done, true, auto) end)
        return
    end
    AS.busy = false
    local rec = AS.AccountRecord()
    local left = AS.PlanCount(after)
    local keys = KeyCount(plan)
    local addons, layout = 0, 0
    if finished then
        rec.chars[GetCurrentCharacterId()] = snap.time
        rec.applied = snap.time
        -- Addon settings and window layout go last: they are table copies that a UI reload loads.
        local undo = AS.UndoRecord()
        addons = AS.CopyAddons(plan.addons, undo)
        layout = AS.CopyLayout(plan.layout, undo)
        AS.KeepUndo(undo)
        if SV.what.addons then rec.addonsAt = AddonStamp(snap) end
    end
    rec.last = { time = GetTimeStamp(), char = GetUnitName("player"), settings = #plan.settings, keybinds = keys,
                 chat = plan.chat, addons = addons, layout = layout, left = left, finished = finished }

    local summary = string.format(GetString(plan.chat and SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS_N_KEYBINDS_CHAT_LOOK or SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS_N_KEYBINDS), #plan.settings, keys)
    if addons == 1 then
        summary = summary .. GetString(SI_FURYSACCOUNTSYNC_SETTINGS_OF_1_ADDON)
    elseif addons > 1 then
        summary = summary .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTINGS_OF_N_ADDONS), tostring(addons))
    end
    if layout > 0 then summary = summary .. GetString(SI_FURYSACCOUNTSYNC_WINDOW_LAYOUT_2) end
    rec.last.summary = summary
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if finished then
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_SUMMARY), snap.by, summary), nil, auto and "minor" or nil)
        if left == 1 then
            AS.Msg(GetString(SI_FURYSACCOUNTSYNC_N1_THING_DIDN_T_TAKE_OPEN), nil, auto and "imp" or nil)
        elseif left > 1 then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_THINGS_DIDN_T_TAKE_OPEN_FAS), tostring(left)), nil, auto and "imp" or nil)
        end
        if auto then
            if left == 1 then
                AS.Inbox(GetString(SI_FURYSACCOUNTSYNC_N1_THING_DIDN_T_TAKE_OPEN), "warn")
            elseif left > 1 then
                AS.Inbox(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_THINGS_DIDN_T_TAKE_OPEN_FAS), tostring(left)), "warn")
            else
                AS.Inbox(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_SUMMARY), snap.by, summary), "good")
            end
        end
        add(C_GOOD .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_TO_CHARACTER), snap.by, GetUnitName("player"), summary) .. "|r")
    else
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED), nil, auto and "imp" or nil)
        if auto then AS.Inbox(GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED), "warn") end
        add(C_WARN .. GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED_2))
    end
    if plan.keysMissing > 0 then
        AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_BELONG_TO_ADDONS_THAT_AREN), plan.keysMissing), nil, auto and "minor" or nil)
    end
    add("")
    PlanLines(plan, add)
    if left > 0 then
        add("")
        if finished then
            add(C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_STILL_DIFFERENT_AFTER_COPYING_N), tostring(left)))
        else
            add(C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_STILL_TO_COPY_N), tostring(left)))
        end
        PlanLines(after, add)
    end
    add("")
    add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_KEYBINDS_AND_CHAT))
    local report = table.concat(lines, "\n")
    if addons + layout > 0 then
        -- the reload clears the window, so the report is kept and shown again afterwards
        rec.report = report
        ReloadSoon(rec, auto)
    end
    AS.RefreshWindow(report)
end

-- auto: called at login, not from the Apply button. Addon settings are then copied once per account
-- for each snapshot, not again for every character.
function AS.Apply(auto)
    local snap = SV.snapshot
    if not snap then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NO_SNAPSHOT_YET_LOG))
        return false
    end
    if AS.IsMain() then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_ACCOUNT_APPLY))
        return false
    end
    if AS.OtherSyncActive() then
        AS.Msg(OTHER_SYNC_TEXT)
        return false
    end
    if AS.busy then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT))
        return false
    end
    local rec = AS.AccountRecord()
    local addonsDone = (rec.addonsAt or 0) >= AddonStamp(snap)
    local plan = AS.Plan(false, auto and addonsDone)
    local keys = KeyCount(plan)
    if keys > 0 and IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_CAN_T_BE_CHANGED_IN), nil, auto and "imp" or nil)
        return false
    end
    if AS.PlanCount(plan) == 0 then
        rec.chars[GetCurrentCharacterId()] = snap.time
        rec.applied = snap.time
        if SV.what.addons then rec.addonsAt = AddonStamp(snap) end
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_ALREADY_MATCHES_NOTHING_TO_COPY), snap.by))
        AS.RefreshWindow()
        return true
    end

    AS.busy = true
    SetSettingsAndChat(plan, function()
        if keys == 0 then
            FinishApply(snap, plan, true, false, auto)
            return
        end
        local calls = KeyCalls(plan)
        if #calls > 20 then
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_COPYING_KEYBINDS_A_FEW_AT_A), keys,
                zo_ceil(#calls / KEY_BATCH * KEY_PAUSE_MS / 1000)), nil, auto and "minor" or nil)
        end
        SendKeybinds(calls, function(finished) FinishApply(snap, plan, finished, false, auto) end)
    end)
    return true
end

-- The main account's other characters (0.5.7). The game keeps keybinds per character, so a key set on
-- the main character is missing on the others. This gives the character you're on the main
-- character's keybinds, game and addon keys alike. Only keybinds: nothing else is touched.
-- auto: called at login. Quiet when nothing differs.
function AS.CopyKeysHere(auto, after)
    local done = AS.CopyKeysNow(auto, function() if after then after() end end)
    if not done and after then after() end
    return done
end

-- Returns true once the copy is under way; then whenDone runs when it ends. False: nothing started.
function AS.CopyKeysNow(auto, whenDone)
    local snap = SV.snapshot
    if not AS.IsMain() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_WORKS_ON_THE_MAIN_ACCOUNT)) end
        return false
    end
    if not snap then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NO_SNAPSHOT_YET_LOG_2)) end
        return false
    end
    if AS.IsMainChar() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_CHARACTER_THE)) end
        return false
    end
    if AS.busy then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT)) end
        return false
    end
    local rec = AS.AccountRecord()
    local plan = AS.Plan(true, true, true)
    local keys = KeyCount(plan)
    local from = AS.MainCharName() or GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_CHARACTER)
    if keys == 0 then
        rec.chars[GetCurrentCharacterId()] = snap.time
        if not auto then AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_ALREADY_HAS_THE_SAME_KEYBINDS), from)) end
        whenDone()
        return true
    end
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_CAN_T_BE_CHANGED_IN_2), nil, auto and "imp" or nil)
        return false
    end
    AS.busy = true
    local function finish(finished, secondTry)
        local after = AS.Plan(true, true, true)
        if finished and not secondTry and KeyCount(after) > 0 then
            SendKeybinds(KeyCalls(after), function(done) finish(done, true) end)
            return
        end
        AS.busy = false
        if not finished then
            AS.Msg(GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED_3), nil, auto and "imp" or nil)
            whenDone()
            return
        end
        rec.chars[GetCurrentCharacterId()] = snap.time
        if keys == 1 then
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_COPIED_1_KEYBIND_FROM), from), nil, auto and "minor" or nil)
        else
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_COPIED_N_KEYBINDS_FROM), keys, from), nil, auto and "minor" or nil)
        end
        local left = KeyCount(after)
        if left > 0 then
            if left == 1 then
                AS.Msg(GetString(SI_FURYSACCOUNTSYNC_N1_KEYBIND_DIDN_T_TAKE), nil, auto and "imp" or nil)
            else
                AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_N_KEYBINDS_DIDN_T_TAKE), left), nil, auto and "imp" or nil)
            end
        end
        if plan.keysMissing > 0 then
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_BELONG_TO_ADDONS_THAT_AREN), plan.keysMissing), nil, auto and "minor" or nil)
        end
        AS.RefreshWindow()
        whenDone()
    end
    SendKeybinds(KeyCalls(plan), function(finished) finish(finished, false) end)
    return true
end

-- 2026.12.18.02: the main account's other characters take the main character's game settings (the
-- Settings pages ticked under What to copy) and chat colors and text size. The game keeps these per
-- character. No reload needed. auto: called at login, quiet when nothing differs.
function AS.CopySettingsHere(auto)
    local snap = SV.snapshot
    if not AS.IsMain() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_WORKS_ON_THE_MAIN_ACCOUNT)) end
        return false
    end
    if not snap then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NO_SNAPSHOT_YET_LOG_2)) end
        return false
    end
    if AS.IsMainChar() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_CHARACTER_THE_2)) end
        return false
    end
    if AS.busy then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT)) end
        return false
    end
    local plan = AS.Plan(true, true, false, true)
    local from = AS.MainCharName() or GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_CHARACTER)
    local count = #plan.settings
    if count == 0 and not plan.chat then
        if not auto then AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_S_GAME_SETTINGS_ALREADY_MATCH), from)) end
        return true
    end
    SetSettingsAndChat(plan, function()
        local parts = {}
        if count > 0 then parts[#parts + 1] = count == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_GAME_SETTING) or string.format(GetString(SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS), count) end
        if plan.chat then parts[#parts + 1] = GetString(SI_FURYSACCOUNTSYNC_CHAT_LOOK_2) end
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_LIST_FROM_CHARACTER), table.concat(parts, GetString(SI_LIST_AND_SEPARATOR)), from), nil, auto and "minor" or nil)
        AS.RefreshWindow()
    end)
    return true
end

-- 2026.12.12.03: the main account's other characters take the main character's chat window place and
-- size, frame rate and ping meter and quest tracker. The game reads them when the UI loads, so a
-- reload pop-up follows. auto: called at login, quiet when nothing differs.
function AS.CopyLayoutHere(auto)
    if not AS.IsMain() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_WORKS_ON_THE_MAIN_ACCOUNT)) end
        return false
    end
    local from = AS.MainCharName()
    if not from then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NO_MAIN_CHARACTER_YET)) end
        return false
    end
    if AS.IsMainChar() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_CHARACTER_THE_3)) end
        return false
    end
    if AS.busy then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT)) end
        return false
    end
    local list = AS.MainLayoutPlan()
    if #list == 0 then
        if not auto then AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_S_CHAT_WINDOW_AND_METERS), from)) end
        return true
    end
    AS.CopyMainLayout(list)
    local names = {}
    for _, part in ipairs(list) do names[#names + 1] = part.name end
    local what = table.concat(names, ", ")
    AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_LIST_FROM_CHARACTER), what, from), nil, auto and "minor" or nil)
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THEY_SHOW_AFTER_A_RELOADUI_ONCE), nil, auto and "imp" or nil)
        return true
    end
    AskReload("Fury's Account Sync",
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_NOW_HAS_CHARACTER_S), from, what),
        GetString(SI_LIBFURY_THEME_RELOAD_NOW),
        function() ReloadUI("ingame") end,
        function() AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THE_COPIED_WINDOWS_SHOW_AT_YOUR)) end)
    return true
end

-- Puts back the addon settings and window layout this account had before it copied the main's.
function AS.Undo()
    if AS.busy then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT))
        return false
    end
    local undo = AS.UndoInfo()
    if not undo then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NOTHING_TO_UNDO_ON))
        return false
    end
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_UNDO_RELOADS_THE_UI_SO_IT))
        return false
    end
    local since = AS.When(undo.time)
    AskReload(GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES),
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_PUT_BACK_THE_ADDON_SETTINGS_AND_WINDOW_LAYOUT), since),
        GetString(SI_FURYSACCOUNTSYNC_UNDO_AND_RELOAD),
        function()
            AS.UndoAddons()
            local rec = AS.AccountRecord()
            rec.report = nil
            rec.reloaded = "undo"
            ReloadUI("ingame")
        end)
    return true
end

-- Puts back one addon's settings from before the copy, unticks it and reloads, after a pop-up.
function AS.UndoOne(typed)
    if AS.busy then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT))
        return false
    end
    local name = AS.FindUndoName(typed)
    if not name then
        local names = AS.UndoNames()
        if #names == 0 then
            AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NOTHING_TO_UNDO_ON_2))
        else
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_TYPED_ISN_T_ONE_OF_THE_ADDONS), zo_strtrim(typed or ""), table.concat(names, ", ")))
        end
        return false
    end
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_UNDO_RELOADS_THE_UI_SO_IT))
        return false
    end
    AskReload(GetString(SI_FURYSACCOUNTSYNC_UNDO_ONE_ADDON),
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_PUT_BACK_THE_SETTINGS_ADDON_HAD), name),
        GetString(SI_FURYSACCOUNTSYNC_UNDO_THIS_ADDON),
        function()
            AS.UndoOneAddon(name)
            local rec = AS.AccountRecord()
            rec.report = nil
            rec.reloaded = "undoone"
            ReloadUI("ingame")
        end)
    return true
end

-- One line that says what this copy of the addon is set to and how the last copy went, to paste
-- into a comment when something goes wrong. It holds no account or character names.
function AS.ReportLine()
    local rec = AS.AccountRecord()
    local what = SV.what
    local copies = {}
    for _, p in ipairs(AS.PANELS) do
        if what.panels[p.key] then copies[#copies + 1] = p.key end
    end
    if what.keybinds then copies[#copies + 1] = "keybinds" end
    if what.chat then copies[#copies + 1] = "chat" end
    if what.addons then copies[#copies + 1] = "addons" end
    if what.layout then copies[#copies + 1] = "layout" end
    local ticked = {}
    for _, name in ipairs(AS.SortedCopiedNames()) do
        if AS.IsPicked(name) and type(_G[name]) == "table" then ticked[#ticked + 1] = name end
    end
    local last = "none"
    if rec.last then
        last = AS.When(rec.last.time) .. ": " .. tostring(rec.last.summary) .. ", " .. tostring(rec.last.left or 0) .. " left, " ..
            (rec.last.finished and "finished" or "stopped")
    end
    local role = (not SV.main and "no main yet") or (AS.IsMain() and "main") or ("other account, at login " .. tostring(rec.mode))
    return table.concat({
        "Fury's Account Sync " .. AS.version,
        "game " .. tostring(GetAPIVersion()),
        "this account: " .. role,
        "snapshot: " .. (SV.snapshot and AS.When(SV.snapshot.time) or "none"),
        "copies: " .. table.concat(copies, ","),
        GetString(SI_FURYSACCOUNTSYNC_ADDONS_TICKED_AND_RUNNING) .. (#ticked > 0 and table.concat(ticked, ",") or "none"),
        "can undo: " .. (#AS.UndoNames() > 0 and table.concat(AS.UndoNames(), ",") or "none"),
        "not on the list: " .. (#AS.UnlistedAddons() > 0 and table.concat(AS.UnlistedAddons(), ",") or "none"),
        GetString(SI_FURYSACCOUNTSYNC_OTHER_SYNC_ADDON_ACTIVE) .. tostring(AS.OtherSyncActive()),
        "last copy: " .. last,
    }, " | ")
end

------------------------------------------------------------------------------
-- Preview text for the window
------------------------------------------------------------------------------
-- How many accounts other than the main have copied a snapshot at least once.
local function AccountsThatCopied()
    local n = 0
    for account, rec in pairs(SV.accounts) do
        if account ~= SV.main and type(rec) == "table" and (rec.applied or 0) > 0 then n = n + 1 end
    end
    return n
end

-- The setup as numbered steps, each marked Done, Next or Later, for as long as it isn't finished.
-- Returns nil once this account has nothing left to set up.
local function StepsText()
    local snap = SV.snapshot
    local isMain = AS.IsMain()
    local copiedHere = (AS.AccountRecord().applied or 0) > 0
    local done1 = SV.main ~= nil
    local done2 = done1 and snap ~= nil
    local done3
    if isMain then done3 = AccountsThatCopied() > 0 else done3 = copiedHere end
    if done1 and done2 and done3 then return nil end

    local nextShown = false
    local function mark(done)
        if done then return C_GOOD .. GetString(SI_FURYSACCOUNTSYNC_DONE) end
        if not nextShown then
            nextShown = true
            return C_WARN .. GetString(SI_FURYSACCOUNTSYNC_NEXT)
        end
        return C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_LATER)
    end
    local lines = { C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_GETTING_STARTED), "" }
    local function add(text) lines[#lines + 1] = text end

    add(mark(done1) .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N1_CHOOSE_YOUR_MAIN_ACCOUNT))
    if done1 then
        add("            " .. C_SUB .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_IS_ACCOUNT_YOUR_OTHER_ACCOUNTS), SV.main))
    else
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_THAT_IS_THE_ACCOUNT_THE_OTHERS_SHOULD))
    end
    add("")
    add(mark(done2) .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N2_TAKE_A_SNAPSHOT_ON_THE))
    if done2 then
        add("            " .. C_SUB .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_TAKEN_TIME_ON_CHARACTER), AS.When(snap.time), snap.char or "?"))
    elseif isMain then
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_PRESS_TAKE_SNAPSHOT_ABOVE_IT_SAVES))
    elseif done1 then
        add("            " .. C_SUB .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ACCOUNT_TYPE_FAS), SV.main))
    else
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_IT_SAVES_THE_MAIN_S_GAME))
    end
    add("")
    add(mark(done3) .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N3_COPY_IT_ON_YOUR_OTHER))
    if isMain then
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ANOTHER_ACCOUNT_AND))
    elseif done2 then
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_THE_LIST_BELOW_IS_WHAT_WOULD))
    else
        add("            " .. C_SUB .. GetString(SI_FURYSACCOUNTSYNC_ON_EACH_OTHER_ACCOUNT_FAS_LISTS))
    end
    add("")
    add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_LATER_ON_AT_LOGIN_ON_EACH_OTHER_ACCOUNT))
    return table.concat(lines, "\n")
end
AS.StepsText = StepsText

-- On the main: every other account that has logged in with the addon, and where it stands.
function AS.AccountLines(add)
    local snap = SV.snapshot
    local names = {}
    for account in pairs(SV.accounts) do
        -- 1.0.14: hidden accounts are left out in Stealth mode (LibFury)
        if account ~= SV.main and not AS.Theme.HiddenAccount(account) then names[#names + 1] = account end
    end
    if #names == 0 then return end
    table.sort(names)
    add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS) .. C_MUTED .. "(" .. #names .. ")|r")
    for _, account in ipairs(names) do
        local rec = SV.accounts[account]
        local mode = (rec.mode == "auto" and GetString(SI_FURYSACCOUNTSYNC_AUTOMATIC)) or (rec.mode == "ask" and GetString(SI_FURYSACCOUNTSYNC_ASK_ME)) or GetString(SI_FURYSACCOUNTSYNC_OFF)
        local current = 0
        for _, copiedAt in pairs(rec.chars or {}) do
            if copiedAt >= snap.time then current = current + 1 end
        end
        local state
        if (rec.applied or 0) == 0 then
            state = C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_HAS_NEVER_COPIED)
        elseif current > 0 then
            state = C_GOOD .. (current == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_CHARACTER_HAS_THIS_SNAPSHOT) or string.format(GetString(SI_FURYSACCOUNTSYNC_N_CHARACTERS_HAVE_THIS_SNAPSHOT), current))
        else
            state = C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_BEHIND_LAST_COPIED_THE_SNAPSHOT_OF_TIME), AS.When(rec.applied))
        end
        add("  " .. C_TEXT .. account .. "|r  " .. state .. C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN) .. mode .. "|r")
    end
    add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_A_CHARACTER_CATCHES_UP_THE_NEXT))
    add("")
end

-- On the main: what differs between this character and the snapshot, so it is plain when the
-- snapshot is out of date.
local function MainChangeLines(add)
    local plan = AS.Plan(true)
    local keys = #plan.bind + #plan.unbind
    local count = #plan.settings + keys + (plan.chat and 1 or 0)
    if count == 0 then
        add(C_GOOD .. GetString(SI_FURYSACCOUNTSYNC_THE_SNAPSHOT_IS_UP_TO_DATE))
        return
    end
    add(C_WARN .. (count == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_THING_HAS_CHANGED_SINCE_THE_SNAPSHOT) or string.format(GetString(SI_FURYSACCOUNTSYNC_N_THINGS_HAVE_CHANGED_SINCE_THE_SNAPSHOT), count)))
    local shown = 0
    for _, e in ipairs(plan.settings) do
        if shown < 30 then
            local name = (e.t ~= "" and e.t) or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTING_N_N), tostring(e.s), tostring(e.i))
            add("  " .. C_TEXT .. e.page .. ": " .. name .. "|r  " .. C_MUTED .. ValueText(e.s, e.i, e.v) .. " > |r" ..
                C_TEXT .. ValueText(e.s, e.i, e.old) .. "|r")
        end
        shown = shown + 1
    end
    for _, list in ipairs({ plan.bind, plan.unbind }) do
        for _, e in ipairs(list) do
            if shown < 30 then add("  " .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_KEYBIND_2) .. KeyLabel(e) .. "|r") end
            shown = shown + 1
        end
    end
    if plan.chat then
        if shown < 30 then add("  " .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_OR_FADE)) end
        shown = shown + 1
    end
    if shown > 30 then add("  " .. C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_AND_N_MORE), tostring(shown - 30))) end
    add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_THESE_PER_CHARACTER_SO))
end

function AS.PreviewText()
    local snap = SV.snapshot
    local steps = StepsText()
    if not SV.main or not snap then
        return steps
    end
    if AS.IsMain() then
        local n = 0
        for _, p in ipairs(AS.PANELS) do n = n + #(snap.settings[p.key] or {}) end
        local lines = {}
        local function add(text) lines[#lines + 1] = text end
        if AS.OtherSyncActive() then
            add(C_WARN .. OTHER_SYNC_MAIN_TEXT .. "|r")
            add("")
        end
        add(C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_ACCOUNT))
        add("")
        add(C_TEXT .. string.format(GetString(SI_FURYSACCOUNTSYNC_THE_SNAPSHOT_HOLDS_GAME_SETTINGS_KEYBINDS),
            n, SnapshotKeyCounts(snap), AS.When(snap.time), snap.char or "?") .. "|r")
        add("")
        MainChangeLines(add)
        add("")
        AS.AccountLines(add)
        add(C_SUB .. GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_PICK_UP_A_NEW_SNAPSHOT))
        add("")
        add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_AND_WINDOW_LAYOUT_AREN_T_PART))
        if steps then
            add("")
            add(C_WARN .. GetString(SI_FURYSACCOUNTSYNC_NEXT_2) .. C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ANOTHER_ACCOUNT_IT_LISTS))
        end
        return table.concat(lines, "\n")
    end

    local plan = AS.Plan()
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if steps then
        add(steps)
        add("")
    end
    if AS.OtherSyncActive() then
        add(C_WARN .. OTHER_SYNC_TEXT .. "|r")
        add("")
    end
    if AS.PlanCount(plan) == 0 then
        add(C_GOOD .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_ALREADY_MATCHES_ACCOUNT), snap.by) .. "|r")
    else
        local count = AS.PlanCount(plan)
        add(C_HEAD .. (count == 1 and GetString(SI_FURYSACCOUNTSYNC_PRESSING_APPLY_CHANGES_1_THING) or string.format(GetString(SI_FURYSACCOUNTSYNC_PRESSING_APPLY_CHANGES_N_THINGS), count)))
    end
    add("")
    PlanLines(plan, add)
    if plan.keysMissing > 0 then
        add(C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_KEYBINDS_BELONG_TO_ADDONS_NOT_TURNED_ON), tostring(plan.keysMissing)))
    end
    add("")
    add(C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SNAPSHOT_FROM_ACCOUNT_TAKEN), snap.by, snap.char or "?", AS.When(snap.time),
        AS.When(AS.CopiedHere())))
    add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_KEYBINDS_AND_2))
    if #plan.addons > 0 then
        add(GetString(SI_FURYSACCOUNTSYNC_WARNING_COPYING_ADDON_SETTINGS_CAN_BREAK) .. C_WARN .. GetString(SI_FURYSACCOUNTSYNC_SOME_ADDONS_KEEP_THINGS_THAT_BELONG_TO))
    end
    if ReloadCount(plan) > 0 then
        add(C_WARN .. GetString(SI_FURYSACCOUNTSYNC_COPYING_ADDON_SETTINGS_OR_WINDOW_LAYOUT) .. C_MUTED ..
            GetString(SI_FURYSACCOUNTSYNC_WHAT_THIS_ACCOUNT_HAD_BEFORE_CAN))
    end
    if not SV.what.addons then
        add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_AREN_T_COPIED_YET))
    else
        add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_ARE_COPIED_FOR_ADDONS_THAT))
        local unticked = 0
        for _, name in ipairs(AS.SortedCopiedNames()) do
            if not AS.IsPicked(name) and type(_G[name]) == "table" then unticked = unticked + 1 end
        end
        if unticked > 0 then
            add(C_MUTED .. (unticked == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_MORE_ADDON_IS_ON_THE_LIST) or string.format(GetString(SI_FURYSACCOUNTSYNC_N_MORE_ADDONS_ARE_ON_THE_LIST), unticked)))
        end
        local skipped = {}
        for _, name in ipairs(AS.UnlistedAddons()) do
            if not SV.extra[name] then skipped[#skipped + 1] = name end
        end
        if #skipped > 0 then
            add("")
            add(C_WARN .. (#skipped == 1 and GetString(SI_FURYSACCOUNTSYNC_NOT_COPIED_1_RUNNING_ADDON) or string.format(GetString(SI_FURYSACCOUNTSYNC_NOT_COPIED_N_RUNNING_ADDONS), #skipped)))
            add("  " .. C_TEXT .. table.concat(skipped, ", ") .. "|r")
            add(C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THESE_ARE_SAVED_DATA_NAMES_THIS_ADDON))
        end
    end
    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- Login: offer or apply a newer snapshot
------------------------------------------------------------------------------
local function OnFirstActivation()
    local rec = AS.AccountRecord()
    local firstTime = (rec.seen or 0) == 0
    rec.seen = GetTimeStamp()
    local snap = SV.snapshot
    if AS.IsMain() and AS.OtherSyncActive() then AS.Msg(OTHER_SYNC_MAIN_TEXT, nil, "imp") end

    -- One line, the first time an account logs in with this addon: how to open it.
    if firstTime then
        if not SV.main then
            AS.Msg(GetString(SI_FURYSACCOUNTSYNC_WELCOME_TYPE_FAS_TO_SET_IT), nil, "minor")
        elseif not AS.IsMain() and snap then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_MAIN_HAS_A_SETUP_THIS_ACCOUNT_CAN_COPY), SV.main), nil, "minor")
        elseif not AS.IsMain() then
            AS.Msg(GetString(SI_FURYSACCOUNTSYNC_TYPE_FAS_TO_SEE_THE_SETUP), nil, "minor")
        end
    end

    -- Accounts that copied before 1.0.1: remember what they copied (once).
    AS.SeedCopies()

    -- This login is the UI reload that followed a copy or an undo: say how it went.
    local reloaded = rec.reloaded
    rec.reloaded = nil
    if reloaded == "undoone" then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THAT_ADDON_HAS_ITS_OWN_SETTINGS))
        return
    elseif reloaded == "undo" then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_ACCOUNT_S_OWN_ADDON_SETTINGS_ARE_BACK))
        return
    elseif reloaded then
        local last = rec.last
        if last and last.summary then AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_SUMMARY), tostring(SV.main), last.summary), nil, reloaded ~= "manual" and "minor" or nil) end
        if reloaded == "manual" and rec.report then
            AS.OpenWindow()
        end
        return
    end

    -- Older installs knew the main character only by name: remember its id once it logs in.
    if AS.IsMain() and not SV.mainChar and snap and snap.char == GetUnitName("player") then SetMainChar() end
    -- The main account's other characters take the main character's game settings and chat look
    -- (2026.12.18.02), keybinds (0.5.7) and chat window and meters (2026.12.12.03), all off by default.
    -- Settings first (no reload), then keybinds; the window copy last because it may reload.
    if AS.IsMain() and (SV.mainKeys or SV.mainLayout or SV.mainSettings) and snap and not AS.IsMainChar() then
        if AS.OtherSyncActive() then return end
        if SV.mainSettings then AS.CopySettingsHere(true) end
        local function layout() if SV.mainLayout then AS.CopyLayoutHere(true) end end
        if SV.mainKeys then AS.CopyKeysHere(true, layout) else layout() end
        return
    end

    if not snap or AS.IsMain() or not SV.main then return end
    if rec.mode == "off" then return end
    -- Game settings are per character; addon settings are per account.
    local charDone = AS.CopiedHere() >= snap.time
    local addonsDone = not SV.what.addons or (rec.addonsAt or 0) >= AddonStamp(snap)
    if charDone and addonsDone then return end
    if AS.OtherSyncActive() then
        AS.Msg(OTHER_SYNC_TEXT, nil, "imp")
        return
    end
    local plan = AS.Plan(false, addonsDone)
    if AS.PlanCount(plan) == 0 then
        rec.chars[GetCurrentCharacterId()] = snap.time
        rec.applied = snap.time
        if SV.what.addons then rec.addonsAt = AddonStamp(snap) end
    elseif rec.mode == "auto" then
        AS.Apply(true)
    elseif rec.mode == "ask" then
        AS.OpenWindow(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_S_SETUP_IS))
    end
end

------------------------------------------------------------------------------
-- Slash command
------------------------------------------------------------------------------
local function Slash(arg)
    local typed = zo_strtrim(arg or "")
    arg = zo_strlower(typed)
    if arg:sub(1, 5) == "undo " then
        AS.UndoOne(typed:sub(6))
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
        -- 2026.12.21.06 (one-product review, B2): the same words after every Fury command (LibFury): move, options
    elseif arg == "" then
        AS.ToggleWindow()
    else
        if arg ~= "help" then AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_FAS_TYPED_ISN_T_A_COMMAND), arg)) end
        AS.Msg(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), AS.title, AS.version))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_OPEN_THE_WINDOW_ALSO_ON))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_START_THE_START_HERE_GUIDE))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_GUIDE_HOW_IT_WORKS_IN))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_SNAPSHOT_TAKE_A_SNAPSHOT_ON))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_APPLY_COPY_THE_MAIN_S))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_GAME_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_KEYS_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_WINDOWS_ON_THE_MAIN_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_UNDO_PUT_BACK_THIS_ACCOUNT))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_REPORT_MAKE_A_LINE_TO))
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_FAS_SETTINGS_OPEN_THE_SETTINGS))
        AS.Theme.SlashHelp("/fas", "move", "help")
    end
end

------------------------------------------------------------------------------
-- Load
------------------------------------------------------------------------------
local function OnLoaded(_, addonName)
    if addonName ~= AS.name then return end
    EVENT_MANAGER:UnregisterForEvent(AS.name, EVENT_ADD_ON_LOADED)
    SetTextColors()

    local newInstall
    SV, newInstall = AS.Theme.SavedVars("FurysAccountSync_SV")
    -- 1.0.15: the Start here walkthrough opens with the /fas window the first time, on a new install only.
    if newInstall then SV.walkthroughPending = true end
    Merge(SV, Defaults())
    -- 0.1.4 to 0.2.0 had the front and back bar as two choices; they are one again
    if SV.buildParts.front ~= nil or SV.buildParts.back ~= nil then
        SV.buildParts.skills = (SV.buildParts.front == true or SV.buildParts.back == true)
        SV.buildParts.front = nil
        SV.buildParts.back = nil
    end
    -- Before 0.5.0 every listed addon was copied. An install that already copies addon settings
    -- keeps that: every listed addon starts ticked there. New installs start with the starter set.
    if not SV.pickSet then
        SV.pickSet = true
        if SV.what.addons then
            for name in pairs(AS.RULES) do
                if AS.CopyRule(name) then SV.pick[name] = true end
            end
        end
    end
    -- HarvestMap joined the list in 0.5.1. An install that already copies addon settings gets it ticked.
    if not SV.pickHarvest then
        SV.pickHarvest = true
        if SV.what.addons and SV.pick.Harvest_SavedVars == nil then SV.pick.Harvest_SavedVars = true end
    end
    AS.PruneUndo()

    AS.InitWindow()
    AS.InitSettings()

    EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(AS.name, EVENT_PLAYER_ACTIVATED)
        AS.TrimPChatLayouts()   -- 2026.12.22.03
        zo_callLater(OnFirstActivation, 3000)
    end)
    EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_PLAYER_DEACTIVATED, function()
        if SV.autoSnapshot and AS.IsMain() then AS.TakeSnapshot(true, true) end
    end)

    AS.Theme.Slash(Slash, "/furysync", "/fas")   -- 2026.12.08.01: /fas only when it is free
end

EVENT_MANAGER:RegisterForEvent(AS.name, EVENT_ADD_ON_LOADED, OnLoaded)
