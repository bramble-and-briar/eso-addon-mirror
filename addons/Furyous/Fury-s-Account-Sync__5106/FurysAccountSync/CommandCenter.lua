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
    name = "Accounts out of sync",
    glyph = "EsoUI/Art/MainMenu/menuBar_social_up.dds",
    essential = true,
    order = 10,
    count = function() return #(Behind()), "warn" end,
    line = function()
        local sv = AS.SV()
        if not sv.main then return "No main account chosen yet" end
        if not sv.snapshot then return "No snapshot taken on the main yet" end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return "Every other account has the latest snapshot" end
            return string.format("%d %s behind the latest snapshot", #list, Plural(#list, "account is", "accounts are"))
        end
        if #list == 0 then return "This character has the latest snapshot" end
        return "This character hasn't copied the latest snapshot"
    end,
    tip = function()
        local sv = AS.SV()
        if not (sv.main and sv.snapshot) then return "Your other accounts that don't match the main yet. Click to open Account Sync and set it up." end
        local list = Behind()
        if AS.IsMain() then
            if #list == 0 then return "On every other account, at least one character copied the main's latest snapshot (taken " .. AS.When(sv.snapshot.time) .. "). Click to open Account Sync." end
            local lines = { "No character on these accounts has copied the snapshot of " .. AS.When(sv.snapshot.time) .. " yet:" }
            for _, account in ipairs(list) do lines[#lines + 1] = account end
            lines[#lines + 1] = "Each catches up the next time it logs in, if its At login is Ask me or Automatic. Click to open Account Sync."
            return table.concat(lines, "\n")
        end
        if #list == 0 then return "This character copied the main's latest snapshot. Click to open Account Sync." end
        return "The main took a newer snapshot (" .. AS.When(sv.snapshot.time) .. ") than this character copied. Click to open Account Sync and see what would change."
    end,
    open = function() AS.OpenWindow() end,
})

------------------------------------------------------------------------------
-- D4b: when the last snapshot and the last copy here were, and whether a copy is waiting
------------------------------------------------------------------------------
CC:RegisterTile({
    id = "FurysAccountSync.lastSync",
    addon = ADDON,
    name = "Last sync",
    glyph = "EsoUI/Art/Miscellaneous/timer_32.dds",
    order = 20,
    count = function() return 0 end,
    line = function()
        local sv = AS.SV()
        if not sv.snapshot then return "No snapshot yet" end
        if AS.IsMain() then return "Last snapshot " .. AS.When(sv.snapshot.time) end
        local copied = AS.CopiedHere()
        local text = "Snapshot " .. AS.When(sv.snapshot.time) .. ", copied here " .. AS.When(copied)
        if copied < sv.snapshot.time then text = text .. ": a copy is waiting" end
        return text
    end,
    tip = "When the main last took a snapshot of its setup, and when this character last copied one. Click to open Account Sync.",
    open = function() AS.OpenWindow() end,
})
