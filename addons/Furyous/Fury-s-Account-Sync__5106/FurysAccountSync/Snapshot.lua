-- Fury's Account Sync - the snapshot: reads the game's Settings pages, keybinds and chat look of the main account.

local AS = FurysAccountSync
local I = AS.inner
local SetMainChar, OTHER_SYNC_MAIN_TEXT = I.SetMainChar, I.OTHER_SYNC_MAIN_TEXT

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

local function TextOf(id)
    if type(id) == "number" then return GetString(id) end
    if type(id) == "string" then return id end
    return ""
end

-- Reading the game's Settings pages The game keeps every option shown in its Settings menu in
-- ZO_SharedOptions_SettingsData, by page, then setting group, then setting.
-- only: read just this setting group, also one that is skipped otherwise (the sound page of a profile).
local function OneSetting(system, settingId, data, fn, only)
    if type(data) ~= "table" then return end
    local s = data.system or system
    local i = data.settingId or settingId
    local language = (s == SETTING_TYPE_UI and i == UI_SETTING_TEXT_LANGUAGE)
                  or s == SETTING_TYPE_LANGUAGE
    local wanted = not SKIP_SYSTEM[s]
    if only then wanted = s == only end
    if type(s) == "number" and type(i) == "number" and wanted and not language then
        fn(s, i, TextOf(data.text), data)
    end
end

local function ForEachSetting(panel, fn, only)
    local page = ZO_SharedOptions_SettingsData[panel]
    if type(page) ~= "table" then return end
    for system, settings in pairs(page) do
        for settingId, data in pairs(type(settings) == "table" and settings or {}) do
            OneSetting(system, settingId, data, fn, only)
        end
    end
end

local function Captureable(value)
    return value ~= nil and value ~= ""
end

-- One Settings page as a list of { s = group, i = setting, v = value, t = name }.
local function ReadPage(panel, only)
    local list = {}
    ForEachSetting(panel, function(system, settingId, text)
        local value = GetSetting(system, settingId)
        if Captureable(value) then list[#list + 1] = { s = system, i = settingId, v = value, t = text } end
    end, only)
    return list
end

-- Every page this addon copies, by its key, and how many settings that is.
local function ReadPages()
    local pages, count = {}, 0
    for _, p in ipairs(AS.PANELS) do
        pages[p.key] = ReadPage(p.panel)
        count = count + #pages[p.key]
    end
    return pages, count
end

-- Calls fn(layer, category, action, actionName) for every action the player can rebind.
local function ForEachInCategory(layer, category, fn)
    local _, numActions = GetActionLayerCategoryInfo(layer, category)
    for action = 1, numActions do
        local actionName, isRebindable, isHidden = GetActionInfo(layer, category, action)
        if isRebindable and not isHidden then fn(layer, category, action, actionName) end
    end
end

local function ForEachAction(fn)
    for layer = 1, GetNumActionLayers() do
        local _, numCategories = GetActionLayerInfo(layer)
        for category = 1, numCategories do ForEachInCategory(layer, category, fn) end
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

-- Chat look (colors, text size, fade). Chat tabs and the window's place are saved per character by
-- the game and are copied by the Windows tool.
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

-- Two times on a snapshot
-- snap.time  when the game settings, keybinds and chat look in it last changed. A character has
--            the latest snapshot when it copied at or after this time.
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

-- Makes the account you're on the main, after a pop-up. When another account was the main,
-- that account's snapshot is dropped: it describes the old main, not this one.
function AS.MakeMain()
    local me = GetDisplayName()
    if AS.SV().main == me then return end
    local old = AS.SV().main
    local function go()
        AS.SV().main = me
        SetMainChar()
        local dropped = false
        if AS.SV().snapshot and AS.SV().snapshot.by ~= me then
            AS.SV().snapshot = nil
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
        -- The first pick asks too.
        I.AskReload(GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN),
            zo_strformat(GetString(SI_FURYSACCOUNTSYNC_MAKE_ACCOUNT_THE_MAIN_ACCOUNT), me),
            GetString(SI_FURYSACCOUNTSYNC_MAKE_IT_THE_MAIN), go)
        return
    end
    I.AskReload(GetString(SI_FURYSACCOUNTSYNC_CHANGE_THE_MAIN_ACCOUNT),
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS_MAKE_THE_MAIN), old, me),
        GetString(SI_FURYSACCOUNTSYNC_CHANGE_THE_MAIN), go)
end

-- Snapshot (main account only)
-- auto: the automatic snapshot at logout, reload or zone change. It only runs on the main character.
-- A snapshot you take with the button makes the character you're on the main character.
function AS.TakeSnapshot(quiet, auto)
    if not AS.IsMain() then
        if not quiet then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_ONLY_THE_MAIN_ACCOUNT_TAKES_SNAPSHOTS)) end
        return false
    end
    if auto and not AS.IsMainChar() then return false end
    if I.SyncWaits(quiet) then return false end
    if not auto then SetMainChar() end
    local actions, binds = ReadKeybinds()
    local pages, count = ReadPages()
    local snap = {
        by       = GetDisplayName(),
        char     = GetUnitName("player"),
        charId   = GetCurrentCharacterId(),
        time     = GetTimeStamp(),
        settings = pages,
        actions  = actions,
        binds    = binds,
        chat     = ReadChat(),
    }
    snap.seen = snap.time
    -- An automatic snapshot that holds exactly what the last one held keeps that one's time.
    local old = AS.SV().snapshot
    if auto and old and old.by == snap.by and old.charId == snap.charId
       and SameData(old.settings, snap.settings) and SameData(old.actions, snap.actions)
       and SameData(old.binds, snap.binds) and SameData(old.chat, snap.chat) then
        old.seen = snap.time
        return true
    end
    AS.SV().snapshot = snap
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

I.ForEachSetting, I.Captureable, I.ForEachAction, I.AddonStamp = ForEachSetting, Captureable, ForEachAction, AddonStamp
I.ReadPage, I.ReadPages, I.ReadKeybinds, I.ReadChat, I.SameData = ReadPage, ReadPages, ReadKeybinds, ReadChat, SameData
