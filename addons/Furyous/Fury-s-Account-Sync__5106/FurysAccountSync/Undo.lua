-- Fury's Account Sync - Undo: puts back the addon settings an account had before it copied.

local AS = FurysAccountSync
local I = AS.inner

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
    I.AskReload(GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES),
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
            AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_TYPED_ISN_T_ONE_OF_THE_ADDONS), zo_strtrim(typed or ""),
                table.concat(names, ", ")))
        end
        return false
    end
    if IsUnitInCombat("player") then
        AS.Msg(GetString(SI_FURYSACCOUNTSYNC_UNDO_RELOADS_THE_UI_SO_IT))
        return false
    end
    I.AskReload(GetString(SI_FURYSACCOUNTSYNC_UNDO_ONE_ADDON),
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
