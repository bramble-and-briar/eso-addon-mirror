-- Fury's Account Sync - the main account's other characters: they take the main character's keybinds, settings and windows.

local AS = FurysAccountSync
local I = AS.inner
local KeyCount, SendKeybinds, KeyCalls, SetSettingsAndChat = I.KeyCount, I.SendKeybinds, I.KeyCalls, I.SetSettingsAndChat

-- Whether this character can take the main character's things now; says why not, unless it runs by itself.
local function MayCopy(snap, auto, onMainCharacter)
    if I.SyncWaits(auto) then return false end
    if not AS.IsMain() then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THIS_WORKS_ON_THE_MAIN_ACCOUNT)) end
        return false
    end
    if not snap then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THERE_IS_NO_SNAPSHOT_YET_LOG_2)) end
        return false
    end
    if AS.IsMainChar() then
        if not auto then AS.Msg(GetString(onMainCharacter)) end
        return false
    end
    if AS.busy then
        if not auto then AS.Msg(GetString(SI_FURYSACCOUNTSYNC_STILL_COPYING_GIVE_IT_A_MOMENT)) end
        return false
    end
    return true
end

-- The main account's other characters. The game keeps keybinds per character, so a key set on the main
-- character is missing on the others. This gives the character you're on the main character's
-- keybinds, game and addon keys alike. Only keybinds: nothing else is touched.
function AS.CopyKeysHere(auto, after)
    local done = AS.CopyKeysNow(auto, function() if after then after() end end)
    if not done and after then after() end
    return done
end

-- Returns true once the copy is under way; then whenDone runs when it ends. False: nothing started.
function AS.CopyKeysNow(auto, whenDone)
    local snap = AS.SV().snapshot
    if not MayCopy(snap, auto, SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_CHARACTER_THE) then return false end
    local rec = AS.AccountRecord()
    local plan = AS.Plan(true, true, true)
    local keys = KeyCount(plan)
    local from = AS.MainCharName() or GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_CHARACTER)
    if keys == 0 then
        rec.chars[GetCurrentCharacterId()] = snap.time
        if not auto then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_ALREADY_HAS_THE_SAME_KEYBINDS), from))
        end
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
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_BELONG_TO_ADDONS_THAT_AREN), plan.keysMissing), nil, auto
                and "minor"
                or nil)
        end
        AS.RefreshWindow()
        whenDone()
    end
    SendKeybinds(KeyCalls(plan), function(finished) finish(finished, false) end)
    return true
end

-- The main account's other characters take the main character's game settings (the Settings pages
-- ticked under What to copy) and chat colors and text size. The game keeps these per character. No
-- reload needed. auto: called at login, quiet when nothing differs.
function AS.CopySettingsHere(auto)
    local snap = AS.SV().snapshot
    if not MayCopy(snap, auto, SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_CHARACTER_THE_2) then return false end
    local plan = AS.Plan(true, true, false, true)
    local from = AS.MainCharName() or GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_CHARACTER)
    local count = #plan.settings
    if count == 0 and not plan.chat then
        if not auto then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_S_GAME_SETTINGS_ALREADY_MATCH), from))
        end
        return true
    end
    SetSettingsAndChat(plan, function()
        local parts = {}
        if count > 0 then
            parts[#parts + 1] = count == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_GAME_SETTING)
                or string.format(GetString(SI_FURYSACCOUNTSYNC_N_GAME_SETTINGS), count)
        end
        if plan.chat then parts[#parts + 1] = GetString(SI_FURYSACCOUNTSYNC_CHAT_LOOK_2) end
        AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_COPIED_LIST_FROM_CHARACTER),
            table.concat(parts, GetString(SI_LIST_AND_SEPARATOR)),
                from),
            nil, auto and "minor" or nil)
        AS.RefreshWindow()
    end)
    return true
end

-- The main account's other characters take the main character's chat window place and size, frame rate
-- and ping meter and quest tracker. The game reads them when the UI loads, so a reload pop-up follows.
-- auto: called at login, quiet when nothing differs.
function AS.CopyLayoutHere(auto)
    if I.SyncWaits(auto) then return false end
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
        if not auto then
            AS.Msg(zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_S_CHAT_WINDOW_AND_METERS), from))
        end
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
    I.AskReload("Fury's Account Sync",
        zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_NOW_HAS_CHARACTER_S), from, what),
        GetString(SI_LIBFURY_THEME_RELOAD_NOW),
        function() ReloadUI("ingame") end,
        function() AS.Msg(GetString(SI_FURYSACCOUNTSYNC_THE_COPIED_WINDOWS_SHOW_AT_YOUR)) end)
    return true
end
