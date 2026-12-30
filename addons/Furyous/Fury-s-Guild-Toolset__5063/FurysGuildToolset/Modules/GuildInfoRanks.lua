-- Guild info tab, the ranks: their names, icons, order and permissions. See GuildInfo.lua.

local GT = FurysGuildToolset
local U = GT.Util
local GI = GT.GuildInfo
local I = GI.inner
local DIM, WARN, Can, PermName = I.DIM, I.WARN, I.Can, I.PermName

local RANK_DIALOG = "FURYSGUILDTOOLSET_RANKNAME"

-- View: Ranks and permissions

-- The ranks as the game has them, in order (1 = guild master).
function GI:ReadRanks(guildId)
    local ranks = {}
    for i = 1, GetNumGuildRanks(guildId) do
        local r = { id = GetGuildRankId(guildId, i), index = i, custom = GetGuildRankCustomName(guildId, i),
            name = GetFinalGuildRankName(guildId, i), icon = GetGuildRankIconIndex(guildId, i), perms = {}, members = 0 }
        for p = GUILD_PERMISSION_ITERATION_BEGIN, GUILD_PERMISSION_ITERATION_END do
            r.perms[p] = DoesGuildRankHavePermission(guildId, i, p)
        end
        ranks[i] = r
    end
    for m = 1, GetNumGuildMembers(guildId) do
        local _, _, rankIndex = GetGuildMemberInfo(guildId, m)
        if ranks[rankIndex] then ranks[rankIndex].members = ranks[rankIndex].members + 1 end
    end
    return ranks
end

-- Turning a permission on also turns on what it needs, and View Gold goes with the bank history
-- permissions, as in the game (ZO_GuildRank_Shared:SetPermission).
local function SetPermission(r, permission, on, added)
    if on and not r.perms[permission] and added then added[#added + 1] = permission end
    r.perms[permission] = on
    if on then
        for i = 1, GetNumGuildPermissionDependencies(permission) do
            local need = GetGuildPermissionDependency(permission, i)
            if need >= GUILD_PERMISSION_ITERATION_BEGIN and need <= GUILD_PERMISSION_ITERATION_END then
                SetPermission(r, need, true, added)
            end
        end
    end
    if permission == GUILD_PERMISSION_BANK_VIEW_GOLD then
        r.perms[GUILD_PERMISSION_BANK_VIEW_WITHDRAW_HISTORY] = on
        r.perms[GUILD_PERMISSION_BANK_VIEW_DEPOSIT_HISTORY] = on
    end
end

-- A permission that something else this rank has needs (so it can't be turned off first).
local function NeededBy(r, permission)
    for i = 1, GetNumGuildPermissionRequisites(permission) do
        local other = GetGuildPermissionRequisite(permission, i)
        if r.perms[other] then return other end
    end
    return nil
end

local function PermissionBits(r)
    local bits = 0
    for p = GUILD_PERMISSION_ITERATION_BEGIN, GUILD_PERMISSION_ITERATION_END do
        bits = ComposeGuildRankPermissions(bits, p, r.perms[p] == true)
    end
    return bits
end

-- Saves every rank at once, in order (the game's ranks screen does the same).
function GI:SaveRanks(guildId, ranks, what)
    if not Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_EDIT), U.GuildName(guildId))
        return
    end
    if self.rankSave then U.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_2)) return end
    self:Listen()
    InitializePendingGuildRanks(guildId)
    for _, r in ipairs(ranks) do AddPendingGuildRank(r.id, r.custom or "", PermissionBits(r), r.icon) end
    if SavePendingGuildRanks() then
        local job = { guildId = guildId, what = what }
        self.rankSave = job
        zo_callLater(function()
            if self.rankSave == job then   -- this save, not a newer one for the same guild
                self.rankSave = nil
                U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT_2), U.GuildName(guildId))
                GT.Report:RefreshIfShown()
            end
        end, 15000)
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DIDN_T_TAKE_THE_2), U.GuildName(guildId))
    end
end

function GI:AskToggle(guildId, rankId, permission, on)
    local ranks = self:ReadRanks(guildId)
    local target
    for _, r in ipairs(ranks) do if r.id == rankId then target = r end end
    if not target then U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_RANK_IS_GONE)) return end
    local added = {}
    SetPermission(target, permission, on, added)
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_FOR_IN), on and (GetString(SI_LIBFURY_TURN_ON))
        or GetString(SI_LIBFURY_TURN_OFF), PermName(permission), target.name, U.GuildName(guildId))
    if #added > 1 then
        local names = {}
        for i = 2, #added do names[#names + 1] = PermName(added[i]) end
        text = text .. string.format(GetString(SI_FURYSGUILDTOOLSET_IT_NEEDS_THESE_SO_THEY_ARE_TURNED_ON), table.concat(names, ", "))
    end
    if permission == GUILD_PERMISSION_BANK_VIEW_GOLD then
        text = text .. GetString(SI_FURYSGUILDTOOLSET_THE_BANK_HISTORY_PERMISSIONS_GO_WITH)
    end
    text = text .. GetString(SI_FURYSGUILDTOOLSET_EVERYONE_AT_THIS_RANK_GETS_THE)
    GT.Theme.Confirm(on and (GetString(SI_FURYSGUILDTOOLSET_TURN_PERMISSION_ON)) or GetString(SI_FURYSGUILDTOOLSET_TURN_PERMISSION_OFF),
        text, on and (GetString(SI_LIBFURY_TURN_ON)) or GetString(SI_LIBFURY_TURN_OFF), function()
        self:SaveRanks(guildId, ranks,
            string.format(GetString(on and SI_FURYSGUILDTOOLSET_PERMISSION_ON_FOR_RANK or SI_FURYSGUILDTOOLSET_PERMISSION_OFF_FOR_RANK),
                PermName(permission), target.name))
    end)
end

-- A text box pop-up for a rank name (the game's own dialog parts).
function GI:AskRankName(title, body, initial, onName)
    if not self.rankDialog then
        self.rankDialog = true
        ZO_Dialogs_RegisterCustomDialog(RANK_DIALOG, {
            title = { text = "<<1>>" },
            mainText = { text = "<<1>>" },
            editBox = { defaultText = GetString(SI_FURYSGUILDTOOLSET_RANK_NAME), maxInputCharacters = MAX_GUILD_RANK_NAME_LENGTH },
            buttons = {
                { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = function(dialog)
                    local name = zo_strtrim(ZO_Dialogs_GetEditBoxText(dialog) or "")
                    if name ~= "" then dialog.data.onName(name) end
                end },
                { text = SI_DIALOG_CANCEL },
            },
        })
    end
    ZO_Dialogs_ShowDialog(RANK_DIALOG, { onName = onName },
        { titleParams = { title }, mainTextParams = { body }, initialEditText = initial or "" })
end

local function FindRank(ranks, rankId)
    for i, r in ipairs(ranks) do if r.id == rankId then return r, i end end
    return nil
end

function GI:RankEditEntries(guildId, rankId)
    local entries = {}
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    if not r then return entries end
    local isGM = IsGuildRankGuildMaster(guildId, i)
    entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_RENAME), callback = function()
        self:AskRankName(GetString(SI_FURYSGUILDTOOLSET_RENAME_RANK),
            string.format(GetString(SI_FURYSGUILDTOOLSET_A_NEW_NAME_FOR_RANK_IN), r.name, U.GuildName(guildId)), r.name, function(name)
            local fresh = self:ReadRanks(guildId)
            local rank = FindRank(fresh, rankId)
            if not rank then return end
            local old = rank.name
            rank.custom = (name == GetDefaultGuildRankName(guildId, rank.index)) and "" or name
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_RENAME_RANK_2),
                string.format(GetString(SI_FURYSGUILDTOOLSET_RENAME_TO_IN), old, name, U.GuildName(guildId)),
                GetString(SI_FURYSGUILDTOOLSET_RENAME_2), function()
                self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_IS_NOW_NAME), old, name))
            end)
        end)
    end }
    -- A second menu opened from a menu item's click closed again at once. The icons are a submenu now.
    entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CHANGE_ICON), entries = self:IconEntries(guildId, rankId) }
    if not isGM and i > 2 then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MOVE_UP_ASKS_FIRST),
            callback = function() self:AskMove(guildId, rankId, -1) end }
    end
    if not isGM and i < #ranks then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MOVE_DOWN_ASKS_FIRST),
            callback = function() self:AskMove(guildId, rankId, 1) end }
    end
    if #ranks < MAX_GUILD_RANKS then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_A_RANK_BELOW),
            callback = function() self:AskAddRank(guildId, rankId) end }
    end
    if not isGM then
        entries[#entries + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DELETE_RANK_ASKS_FIRST),
            callback = function() self:AskDelete(guildId, rankId) end }
    end
    return entries
end

function GI:IconEntries(guildId, rankId)
    local entries = {}
    local ranks = self:ReadRanks(guildId)
    local r = FindRank(ranks, rankId)
    if not r then return entries end
    for icon = 1, GetNumGuildRankIcons() do
        local used
        for _, other in ipairs(ranks) do
            if other.icon == icon and other.id ~= rankId then
                used = other.name
            end
        end
        local label = string.format("|t28:28:%s|t  %s%s", GetGuildRankLargeIcon(icon), icon == r.icon
            and (GetString(SI_FURYSGUILDTOOLSET_THIS_RANK_S_ICON)) or string.format(GetString(SI_FURYSGUILDTOOLSET_ICON_N), icon),
            used and (" " .. DIM .. "(" .. used .. ")|r") or "")
        entries[#entries + 1] = { label = label, callback = function()
            if icon == r.icon then return end
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CHANGE_RANK_ICON),
                string.format(GetString(SI_FURYSGUILDTOOLSET_GIVE_IN_THIS_ICON), r.name, U.GuildName(guildId), GetGuildRankLargeIcon(icon)),
                GetString(SI_FURYSGUILDTOOLSET_CHANGE), function()
                local fresh = self:ReadRanks(guildId)
                local rank = FindRank(fresh, rankId)
                if not rank then return end
                rank.icon = icon
                self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HAS_A_NEW_ICON), r.name))
            end)
        end }
    end
    return entries
end

-- Ranks without a name of their own are named by their place, so a move keeps the names you see.
local function KeepNames(ranks)
    for _, r in ipairs(ranks) do
        if r.custom == "" then r.custom = r.name end
    end
end

function GI:AskMove(guildId, rankId, step)
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    local j = i and i + step
    if not r or j < 2 or j > #ranks then return end
    local other = ranks[j]
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_MOVE_RANK),
        string.format(GetString(SI_FURYSGUILDTOOLSET_MOVE_IN_MEMBERS_KEEP_THEIR_RANK),
        r.name, step < 0 and (GetString(SI_FURYSGUILDTOOLSET_ABOVE)) or GetString(SI_FURYSGUILDTOOLSET_BELOW), other.name,
                U.GuildName(guildId)),
            GetString(SI_FURYSGUILDTOOLSET_MOVE), function()
        local fresh = self:ReadRanks(guildId)
        local a, ai = FindRank(fresh, rankId)
        if not a or not fresh[ai + step] or ai + step < 2 then return end
        KeepNames(fresh)
        fresh[ai], fresh[ai + step] = fresh[ai + step], fresh[ai]
        self:SaveRanks(guildId, fresh,
            string.format(GetString(SI_FURYSGUILDTOOLSET_MOVED), a.name, step < 0 and (GetString(SI_FURYSGUILDTOOLSET_UP))
                or GetString(SI_FURYSGUILDTOOLSET_DOWN)))
    end)
end

function GI:AskAddRank(guildId, belowId)
    local ranks = self:ReadRanks(guildId)
    local below = FindRank(ranks, belowId)
    if not below then return end
    self:AskRankName(GetString(SI_FURYSGUILDTOOLSET_ADD_RANK),
        string.format(GetString(SI_FURYSGUILDTOOLSET_THE_NEW_RANK_GOES_BELOW_IN), below.name, U.GuildName(guildId)), "", function(name)
        local fresh = self:ReadRanks(guildId)
        local b, bi = FindRank(fresh, belowId)
        if not b or #fresh >= MAX_GUILD_RANKS then return end
        local usedIds, usedIcons = {}, {}
        for _, r in ipairs(fresh) do usedIds[r.id], usedIcons[r.icon] = true, true end
        local id, icon = 1, 1
        while usedIds[id] and id < 255 do id = id + 1 end
        while usedIcons[icon] and icon < GetNumGuildRankIcons() do icon = icon + 1 end
        local perms = {}
        for p, on in pairs(b.perms) do perms[p] = on end
        if IsGuildRankGuildMaster(guildId, bi) then
            perms = {}   -- never copy the guild master's rights
        end
        KeepNames(fresh)
        table.insert(fresh, bi + 1, { id = id, custom = name, name = name, icon = icon, perms = perms })
        GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_RANK_2),
            string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_THE_RANK_BELOW_IN), name, b.name, U.GuildName(guildId),
            IsGuildRankGuildMaster(guildId, bi) and (GetString(SI_FURYSGUILDTOOLSET_IT_STARTS_WITH_NO_PERMISSIONS))
                    or string.format(GetString(SI_FURYSGUILDTOOLSET_IT_STARTS_WITH_THE_PERMISSIONS_OF_RANK), b.name)),
                GetString(SI_FURYSGUILDTOOLSET_ADD), function()
            self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_ADDED), name))
        end)
    end)
end

function GI:AskDelete(guildId, rankId)
    local ranks = self:ReadRanks(guildId)
    local r, i = FindRank(ranks, rankId)
    if not r or IsGuildRankGuildMaster(guildId, i) then return end
    if r.members > 0 then
        U.Print(GetString(r.members == 1 and SI_FURYSGUILDTOOLSET_STILL_HAS_PROMOTE_OR_DEMOTE_1_MEMBER
            or SI_FURYSGUILDTOOLSET_STILL_HAS_PROMOTE_OR_DEMOTE_N_MEMBERS),
            r.name, r.members)
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_RANK),
        string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_THE_RANK_IN_NOBODY_HOLDS), r.name, U.GuildName(guildId)),
        GetString(SI_LIBFURY_W_DELETE), function()
        local fresh = self:ReadRanks(guildId)
        local _, fi = FindRank(fresh, rankId)
        if not fi or fresh[fi].members > 0 then return end
        KeepNames(fresh)
        table.remove(fresh, fi)
        self:SaveRanks(guildId, fresh, string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_DELETED), r.name))
    end)
end

-- A Rank drop-down, then one row per permission with a check box. Click a row (or right-click it) to
-- turn that permission on or off for the rank; it asks first.
local BOX_ON = "|t24:24:EsoUI/Art/Buttons/checkbox_checked.dds|t"
local BOX_OFF = "|t24:24:EsoUI/Art/Buttons/checkbox_unchecked.dds|t"
local BOX_ON_LOCKED = "|t24:24:EsoUI/Art/Buttons/checkbox_checked_disabled.dds|t"
local BOX_OFF_LOCKED = "|t24:24:EsoUI/Art/Buttons/checkbox_disabled.dds|t"

-- The rank picked in the Rank drop-down: the saved one while it still exists, else the rank
-- under the guild master (the one most often changed), else the guild master.
function GI:PickedRank(guildId, ranks)
    for _, r in ipairs(ranks) do if r.id == self.sv.rankId then return r end end
    return ranks[2] or ranks[1]
end

GI.RANK_COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_ON_5), width = 60, tip = GetString(SI_FURYSGUILDTOOLSET_TICKED_THIS_RANK_HAS_THE_PERMISSION) },
    { title = GetString(SI_FURYSGUILDTOOLSET_PERMISSION), width = 340 },
    { title = GetString(SI_FURYSGUILDTOOLSET_AREA), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_THE_GAME_S_GROUP_FOR_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 420, tip = GetString(SI_FURYSGUILDTOOLSET_WHY_A_BOX_CAN_T_BE) },
}

-- The permission's own words plus what the game says about it (what it needs, what it does).
local function PermissionTip(permission)
    local tip = PermName(permission)
    local more = ZO_GuildRanks_Shared.GetToolTipInfoForPermission(permission)
    if more and more ~= "" then tip = tip .. "\n" .. more end
    return tip
end

-- Can this box be changed? Returns true, or false and the reason.
function GI:CanToggle(guildId, r, permission)
    if not Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        return false, GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_EDIT_RANKS)
    end
    if IsGuildRankGuildMaster(guildId, r.index) then
        return false, GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MASTER_ALWAYS_HAS_EVERY)
    end
    if not CanEditGuildRankPermission(r.id, permission) then
        return false, GetString(SI_FURYSGUILDTOOLSET_THE_GAME_DOESN_T_LET_THIS)
    end
    local blocker = r.perms[permission] and NeededBy(r, permission)
    if blocker then
        return false, string.format(GetString(SI_FURYSGUILDTOOLSET_NEEDED_BY_PERMISSION_TURN_THAT_OFF), PermName(blocker))
    end
    return true
end

function GI:RankRows()
    local guildId = self:Guild()
    if not guildId then return {} end
    local ranks = self:ReadRanks(guildId)
    local r = self:PickedRank(guildId, ranks)
    if not r then return {} end
    local area = self.sv.area or "all"
    local search = zo_strlower(zo_strtrim(self.sv.search or ""))
    local rows = {}
    local function Row(permission, category)
        local on = r.perms[permission] == true
        local ok, why = self:CanToggle(guildId, r, permission)
        local note = why or ""
        if ok and not on and GetNumGuildPermissionDependencies(permission) > 0 then
            local needs = {}
            for i = 1,
                    GetNumGuildPermissionDependencies(permission) do needs[#needs + 1] = PermName(GetGuildPermissionDependency(permission,
                        i)) end
            note = string.format(GetString(SI_FURYSGUILDTOOLSET_TURNS_ON_PERMISSIONS_TOO), table.concat(needs, ", "))
        end
        local box = ok and (on and BOX_ON or BOX_OFF) or (on and BOX_ON_LOCKED or BOX_OFF_LOCKED)
        local row = { cells = { box, on and PermName(permission) or (DIM .. PermName(permission) .. "|r"), category.header, DIM .. note
            .. "|r" },
            tooltip = PermissionTip(permission)
                .. (ok
                    and string.format(GetString(on and SI_FURYSGUILDTOOLSET_CLICK_TO_TURN_IT_OFF_FOR_RANK
                            or SI_FURYSGUILDTOOLSET_CLICK_TO_TURN_IT_ON_FOR_RANK),
                        r.name)
                    or "") }
        if ok then
            row.OnClick = function() self:AskToggle(guildId, r.id, permission, not on) end
            GT.Report.AddMenu(row,
                { { label = string.format(GetString(on and SI_FURYSGUILDTOOLSET_TURN_OFF_FOR_RANK_ASKS_FIRST
                        or SI_FURYSGUILDTOOLSET_TURN_ON_FOR_RANK_ASKS_FIRST),
                    r.name),
                fn = function() self:AskToggle(guildId, r.id, permission, not on) end } })
        end
        return row
    end
    for c, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do
        for _, permission in ipairs((area == "all" or area == c) and category.permissions or {}) do
            if search == "" or zo_strlower(PermName(permission)):find(search, 1, true) then
                rows[#rows + 1] = Row(permission, category)
            end
        end
    end
    return rows
end

function GI:RanksFooter()
    local guildId = self:Guild()
    local footer = {}
    if not guildId then return footer end
    local ranks = self:ReadRanks(guildId)
    local picked = self:PickedRank(guildId, ranks)
    local choices = {}
    for _, r in ipairs(ranks) do
        choices[#choices + 1] = { id = r.id, label = r.name,
            text = string.format("|t24:24:%s|t %s %s(%d)|r", GetGuildRankLargeIcon(r.icon), r.name, DIM, r.members) }
    end
    if #choices > 0 then
        -- The game's rank order (top rank first), not A to Z: the order is what ranks mean.
        local button = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANK_3), choices, picked and picked.id,
            GetString(SI_FURYSGUILDTOOLSET_THE_RANK_WHOSE_PERMISSIONS_YOU_SEE),
            function(id) self.sv.rankId = id end)
        footer[#footer + 1] = button
    end
    local areas = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL) } }
    for c, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do areas[#areas + 1] = { id = c, label = category.header } end
    footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), areas, self.sv.area or "all",
        GetString(SI_FURYSGUILDTOOLSET_ALL_PERMISSIONS_OR_ONE_AREA_OF),
        function(id) self.sv.area = id end)
    if picked and Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_RANK), menu = true,
            tip = GetString(SI_FURYSGUILDTOOLSET_FOR_THE_RANK_PICKED_RENAME_IT),
            fn = function(button)
                ClearMenu()
                for _, entry in ipairs(self:RankEditEntries(guildId, picked.id)) do
                    if entry.entries then
                        AddCustomSubMenuItem(entry.label, entry.entries)
                    else
                        AddCustomMenuItem(entry.label, entry.callback)
                    end
                end
                ShowMenu(button)
            end }
    end
    return footer
end

function GI:RanksSummary(guildId)
    local ranks = self:ReadRanks(guildId)
    local r = self:PickedRank(guildId, ranks)
    local parts = {}
    if r then
        parts[#parts + 1] = string.format(GetString(r.members == 1 and SI_FURYSGUILDTOOLSET_RANK_OF_1_MEMBER
                or SI_FURYSGUILDTOOLSET_RANK_OF_N_MEMBERS),
            GetGuildRankLargeIcon(r.icon), r.name, r.members,
            r.index, #ranks)
    end
    if Can(guildId, GUILD_PERMISSION_PERMISSION_EDIT) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_CLICK_A_PERMISSION_TO_TURN_IT)
    else
        parts[#parts + 1] = WARN
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_READ_ONLY_YOUR_RANK_NEEDS_EDIT_GUILD_PERMISSIONS), U.GuildName(guildId))
    end
    if self.rankSave then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SAVING) end
    return table.concat(parts, "  ")
end

-- Export: every rank against every permission (the whole picture, for a spreadsheet).
function GI:RanksExportLines()
    local guildId = self:Guild()
    if not guildId then return {} end
    local ranks = self:ReadRanks(guildId)
    local head = { "Permission" }
    local count = { "Members at rank" }
    for _, r in ipairs(ranks) do head[#head + 1] = r.name; count[#count + 1] = tostring(r.members) end
    local lines = { table.concat(head, "\t"), table.concat(count, "\t") }
    for _, category in ipairs(GUILD_RANKS_MANAGER:GetPermissionsLayout()) do
        for _, permission in ipairs(category.permissions) do
            local cells = { category.header .. ": " .. PermName(permission) }
            for _, r in ipairs(ranks) do cells[#cells + 1] = r.perms[permission] and "Yes" or "No" end
            lines[#lines + 1] = table.concat(cells, "\t")
        end
    end
    return lines
end
