-- This addon's tiles in Fury's Command Center (an optional addon): accounts that haven't copied
-- the main's latest snapshot, and when the last snapshot and copy were. The Command Center
-- counts them every few seconds and shows them on its strip and on this addon's card.
-- Without the Command Center installed, nothing here runs.
local AS = FurysAccountSync
if not FurysCommandCenter then return end
local CC = FurysCommandCenter
local ADDON = AS.Theme.MENU_NAME

local function Plural(n, one, many) return n == 1 and one or many end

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
    name = GetString(FURYSACCOUNTSYNC_ACCOUNTS_OUT_OF_SYNC),
    glyph = "EsoUI/Art/MainMenu/menuBar_social_up.dds",
    essential = true,
    order = 10,
    count = function() return #(Behind()), "warn" end,
    line = function()
        local sv = AS.SV()
        if not sv.main then return GetString(FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET) end
        if not sv.snapshot then return GetString(FURYSACCOUNTSYNC_NO_SNAPSHOT_TAKEN_ON_THE_MAIN) end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return GetString(FURYSACCOUNTSYNC_EVERY_OTHER_ACCOUNT_HAS_THE_LATEST) end
            return string.format(GetString(FURYSACCOUNTSYNC_BEHIND_THE_LATEST_SNAPSHOT), #list, Plural(#list, GetString(FURYSACCOUNTSYNC_ACCOUNT_IS), GetString(FURYSACCOUNTSYNC_ACCOUNTS_ARE)))
        end
        if #list == 0 then return GetString(FURYSACCOUNTSYNC_THIS_CHARACTER_HAS_THE_LATEST_SNAPSHOT) end
        return GetString(FURYSACCOUNTSYNC_THIS_CHARACTER_HASN_T_COPIED_THE)
    end,
    tip = function()
        local sv = AS.SV()
        if not (sv.main and sv.snapshot) then return GetString(FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_THAT_DON_T) end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return GetString(FURYSACCOUNTSYNC_ON_EVERY_OTHER_ACCOUNT_AT_LEAST) .. AS.When(sv.snapshot.time) .. GetString(FURYSACCOUNTSYNC_CLICK_TO_OPEN_ACCOUNT_SYNC) end
            local lines = { GetString(FURYSACCOUNTSYNC_NO_CHARACTER_ON_THESE_ACCOUNTS_HAS) .. AS.When(sv.snapshot.time) .. GetString(FURYSACCOUNTSYNC_YET) }
            for _, account in ipairs(list) do lines[#lines + 1] = account end
            lines[#lines + 1] = GetString(FURYSACCOUNTSYNC_EACH_CATCHES_UP_THE_NEXT_TIME)
            return table.concat(lines, "\n")
        end
        if #list == 0 then return GetString(FURYSACCOUNTSYNC_THIS_CHARACTER_COPIED_THE_MAIN_S) end
        return GetString(FURYSACCOUNTSYNC_THE_MAIN_TOOK_A_NEWER_SNAPSHOT) .. AS.When(sv.snapshot.time) .. GetString(FURYSACCOUNTSYNC_THAN_THIS_CHARACTER_COPIED_CLICK_TO)
    end,
    open = function() AS.OpenWindow() end,
})

------------------------------------------------------------------------------
-- D4b: when the last snapshot and the last copy here were, and whether a copy is waiting
------------------------------------------------------------------------------
CC:RegisterTile({
    id = "FurysAccountSync.lastSync",
    addon = ADDON,
    name = GetString(FURYSACCOUNTSYNC_LAST_SYNC),
    glyph = "EsoUI/Art/Miscellaneous/timer_32.dds",
    order = 20,
    count = function() return 0 end,
    line = function()
        local sv = AS.SV()
        if not sv.snapshot then return GetString(FURYSACCOUNTSYNC_NO_SNAPSHOT_YET) end
        if AS.IsMain() then return GetString(FURYSACCOUNTSYNC_LAST_SNAPSHOT) .. AS.When(sv.snapshot.time) end
        local copied = AS.CopiedHere()
        local text = GetString(FURYSACCOUNTSYNC_SNAPSHOT) .. AS.When(sv.snapshot.time) .. GetString(FURYSACCOUNTSYNC_COPIED_HERE) .. AS.When(copied)
        if copied < sv.snapshot.time then text = text .. GetString(FURYSACCOUNTSYNC_A_COPY_IS_WAITING) end
        return text
    end,
    tip = GetString(FURYSACCOUNTSYNC_WHEN_THE_MAIN_LAST_TOOK_A),
    open = function() AS.OpenWindow() end,
})
