-- Fury's Account Sync - Apply: puts the snapshot on the character you're on, a few keybinds and settings at a time.

local AS = FurysAccountSync
local I = AS.inner
local OTHER_SYNC_TEXT, AddonStamp, KeyCount = I.OTHER_SYNC_TEXT, I.AddonStamp, I.KeyCount

-- Apply the snapshot to this character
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

-- Nothing reloads the UI without asking: a pop-up says why, with a button to reload and Cancel. yes
-- picks the dialog with that button text. Changing the main asks the same way. The pop-up is the
-- shared one (LibFury), the same in every Fury addon.
function I.AskReload(title, text, yes, onYes, onNo)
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
    I.AskReload("Fury's Account Sync",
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

-- Puts a plan's game settings and chat look on this character, then calls done(). The settings go a
-- batch per frame, so a big first copy doesn't hitch the game.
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

-- What was copied, in one line.
local function Summary(plan, keys, addons, layout)
    local summary = string.format(GetString(plan.chat and SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS_N_KEYBINDS_CHAT_LOOK
            or SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS_N_KEYBINDS),
        #plan.settings, keys)
    if addons == 1 then
        summary = summary .. GetString(SI_FURYSACCOUNTSYNC_SETTINGS_OF_1_ADDON)
    elseif addons > 1 then
        summary = summary .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTINGS_OF_N_ADDONS), tostring(addons))
    end
    if layout > 0 then summary = summary .. GetString(SI_FURYSACCOUNTSYNC_WINDOW_LAYOUT_2) end
    return summary
end

-- Says how a finished copy went, in chat and (when it ran by itself) in the inbox.
local function TellCopied(snap, auto, left, summary)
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
        if AS.SV().what.addons then rec.addonsAt = AddonStamp(snap) end
    end
    rec.last = { time = GetTimeStamp(), char = GetUnitName("player"), settings = #plan.settings, keybinds = keys,
                 chat = plan.chat, addons = addons, layout = layout, left = left, finished = finished }

    local summary = Summary(plan, keys, addons, layout)
    rec.last.summary = summary
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if finished then
        TellCopied(snap, auto, left, summary)
        add(I.C_GOOD .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_FROM_ACCOUNT_TO_CHARACTER),
            snap.by, GetUnitName("player"), summary) .. "|r")
    else
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED), nil, auto and "imp" or nil)
        if auto then
            AS.Inbox(GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED), "warn")
        end
        add(I.C_WARN .. GetString(SI_FURYSACCOUNTSYNC_COMBAT_STARTED_SO_THE_KEYBINDS_STOPPED_2))
    end
    if plan.keysMissing > 0 then
        AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_BELONG_TO_ADDONS_THAT_AREN), plan.keysMissing), nil, auto and "minor"
            or nil)
    end
    add("")
    I.PlanLines(plan, add)
    if left > 0 then
        add("")
        if finished then
            add(I.C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_STILL_DIFFERENT_AFTER_COPYING_N), tostring(left)))
        else
            add(I.C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_STILL_TO_COPY_N), tostring(left)))
        end
        I.PlanLines(after, add)
    end
    add("")
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_KEYBINDS_AND_CHAT))
    local report = table.concat(lines, "\n")
    if addons + layout > 0 then
        -- The reload clears the window, so the report is kept and shown again afterwards. Kept as
        -- lines: one long saved string can pass the game's limit for a saved string.
        rec.report = lines
        ReloadSoon(rec, auto)
    end
    AS.RefreshWindow(report)
end

-- auto: called at login, not from the Apply button. Addon settings are then copied once per account
-- for each snapshot, not again for every character.
function AS.Apply(auto)
    if I.SyncWaits(auto) then return false end
    local snap = AS.SV().snapshot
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
        if AS.SV().what.addons then rec.addonsAt = AddonStamp(snap) end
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

I.SendKeybinds, I.KeyCalls, I.SetSettingsAndChat = SendKeybinds, KeyCalls, SetSettingsAndChat
