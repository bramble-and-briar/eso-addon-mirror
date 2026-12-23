-- This addon's tiles in Fury's Command Center (an optional addon): accounts that haven't copied
-- the main's latest snapshot, and when the last snapshot and copy were. The Command Center
-- counts them every few seconds and shows them on its strip and on this addon's card.
-- Without the Command Center installed, nothing here runs.
local AS = FurysAccountSync
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local ADDON = AS.Theme.MENU_NAME

------------------------------------------------------------------------------
-- D4a: accounts out of sync. On the main: the other accounts where no character has copied the
-- latest snapshot. On another account: this character, when it hasn't copied it yet.
------------------------------------------------------------------------------
local function Behind()
    local sv = AS.SV()
    local snap = sv.snapshot
    local list = {}
    if not (sv.main and snap) then return list end
    if AS.IsMain() then
        for account, rec in pairs(sv.accounts) do
            -- 1.0.14: hidden accounts are left out in Stealth mode (LibFury)
            if account ~= sv.main and type(rec) == "table" and not AS.Theme.HiddenAccount(account) then
                local current = false
                for _, copiedAt in pairs(rec.chars or {}) do
                    if copiedAt >= snap.time then current = true end
                end
                if not current then list[#list + 1] = account end
            end
        end
        table.sort(list)
    elseif AS.CopiedHere() < snap.time then
        list[1] = GetDisplayName()
    end
    return list
end

CC:RegisterTile({
    id = "FurysAccountSync.outOfSync",
    addon = ADDON,
    name = GetString(SI_FURYSACCOUNTSYNC_ACCOUNTS_OUT_OF_SYNC),
    glyph = "EsoUI/Art/MainMenu/menuBar_social_up.dds",
    essential = true,
    order = 10,
    count = function() return #(Behind()), "warn" end,
    line = function()
        local sv = AS.SV()
        if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET) end
        if not sv.snapshot then return GetString(SI_FURYSACCOUNTSYNC_NO_SNAPSHOT_TAKEN_ON_THE_MAIN) end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return GetString(SI_FURYSACCOUNTSYNC_EVERY_OTHER_ACCOUNT_HAS_THE_LATEST) end
            if #list == 1 then return GetString(SI_FURYSACCOUNTSYNC_ACCOUNTS_BEHIND_N1) end
            return string.format(GetString(SI_FURYSACCOUNTSYNC_ACCOUNTS_BEHIND_N), #list)
        end
        if #list == 0 then return GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_HAS_THE_LATEST_SNAPSHOT) end
        return GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_HASN_T_COPIED_THE)
    end,
    tip = function()
        local sv = AS.SV()
        if not (sv.main and sv.snapshot) then return GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_THAT_DON_T) end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ON_EVERY_OTHER_ACCOUNT_AT_LEAST_ONE_CHARACTER), AS.When(sv.snapshot.time)) end
            local lines = { zo_strformat(GetString(SI_FURYSACCOUNTSYNC_NO_CHARACTER_ON_THESE_ACCOUNTS_HAS_COPIED), AS.When(sv.snapshot.time)) }
            for _, account in ipairs(list) do lines[#lines + 1] = account end
            lines[#lines + 1] = GetString(SI_FURYSACCOUNTSYNC_EACH_CATCHES_UP_THE_NEXT_TIME)
            return table.concat(lines, "\n")
        end
        if #list == 0 then return GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_COPIED_THE_MAIN_S) end
        return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_TOOK_A_NEWER_SNAPSHOT_THAN), AS.When(sv.snapshot.time))
    end,
    open = function() AS.OpenWindow() end,
})

------------------------------------------------------------------------------
-- D4b: when the last snapshot and the last copy here were, and whether a copy is waiting
------------------------------------------------------------------------------
CC:RegisterTile({
    id = "FurysAccountSync.lastSync",
    addon = ADDON,
    name = GetString(SI_FURYSACCOUNTSYNC_LAST_SYNC),
    glyph = "EsoUI/Art/Miscellaneous/timer_32.dds",
    order = 20,
    count = function() return 0 end,
    line = function()
        local sv = AS.SV()
        if not sv.snapshot then return GetString(SI_FURYSACCOUNTSYNC_NO_SNAPSHOT_YET) end
        if AS.IsMain() then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_LAST_SNAPSHOT_TIME), AS.When(sv.snapshot.time)) end
        local copied = AS.CopiedHere()
        local id = copied < sv.snapshot.time and SI_FURYSACCOUNTSYNC_SNAPSHOT_TIME_COPIED_HERE_A_COPY_IS_WAITING or SI_FURYSACCOUNTSYNC_SNAPSHOT_TIME_COPIED_HERE
        return zo_strformat(GetString(id), AS.When(sv.snapshot.time), AS.When(copied))
    end,
    tip = GetString(SI_FURYSACCOUNTSYNC_WHEN_THE_MAIN_LAST_TOOK_A),
    open = function() AS.OpenWindow() end,
})
