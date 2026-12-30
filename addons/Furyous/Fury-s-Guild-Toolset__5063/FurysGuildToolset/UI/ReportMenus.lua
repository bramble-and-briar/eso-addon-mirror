-- The report window: drop-downs and right-click menus every tab uses. See ReportWindow.lua.

local GT = FurysGuildToolset
local Report = GT.Report
local I = Report.inner
local Resolve = I.Resolve

-- The chosen line of a picker menu (guild, rank, view, period, week) gets a ticked box in front and
-- the others an empty one, so it never shows by its violet color alone.
function Report.Pick(label, chosen)
    return GT.Theme.Pick(label, chosen)   -- the tick marks come from LibFury
end

-- A footer button that picks one of several choices from a menu.
-- choices = { { id, label, tip? } }; onPick(id) is called with the one clicked.
-- Every drop-down on every tab is one of these (filter = true: arrow, left side).
function Report.ChoiceButton(prefix, choices, current, tip, onPick, multi)
    local T = GT.Theme
    local allId = choices[1].id
    local opts = { multi = multi, allId = allId }
    if multi then
        local clean = T.CleanPick(choices, current, allId)
        -- A saved pick that is no longer offered (a guild you left) goes back to All.
        if type(current) == "table" and type(clean) ~= "table" then onPick(clean) end
        current = clean
    end
    local shownTip = tip
    if multi then
        shownTip = function()
            local text = type(tip) == "function" and tip() or tip
            return (text and (text .. "\n") or "") .. T.MULTI_HINT
        end
    end
    return { label = prefix .. T.PickText(choices, current, allId), tip = shownTip, filter = true, fn = function(button)
        T.ShowChoices(button, choices, current, function(value)
            onPick(value)
            Report:Refresh()
        end, opts)
    end }
end

function Report.Shown(value, id, allId)
    return GT.Theme.IsPicked(value, id, allId)
end

-- GuildShown/OneGuild run once per log entry (up to 40,000 a draw), and each built a fresh guild id list.
-- Guilds can't change inside one frame, so the list is read once per frame here (read-only, never
-- handed out).
local frameIds, frameIdsAt = nil, -1
local function GuildIdsNow()
    local now = GetFrameTimeMilliseconds()
    if frameIdsAt ~= now then frameIds, frameIdsAt = GT.Util.GetGuildIds(), now end
    return frameIds
end

-- "Guild: All guilds", one of your guilds, or (multi) several of them. id 0 = all.
function Report.GuildChoiceButton(current, tip, onPick, multi)
    return Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), Report.GuildChoices(), current or 0, tip, onPick, multi)
end

-- Is this guild shown under a saved guild pick (0, one id, or a set of ids)? A pick that names
-- only guilds you are no longer in counts as All.
function Report.GuildShown(value, guildId)
    if type(value) == "table" then
        if value[guildId] then return true end
        for _, id in ipairs(GuildIdsNow()) do
            if value[id] then return false end
        end
        return true
    end
    return Report.OneGuild(value) == nil or value == guildId
end

-- The one guild picked, or nil for All guilds and for several.
function Report.OneGuild(value)
    local found, count = nil, 0
    for _, id in ipairs(GuildIdsNow()) do
        if (type(value) == "table" and value[id]) or value == id then
            found, count = id, count + 1
        end
    end
    if count == 1 then return found end
    return nil
end

-- The guilds shown under a saved pick, in the game's order.
function Report.GuildsShown(value)
    local list = {}
    for _, id in ipairs(GT.Util.GetGuildIds()) do
        if Report.GuildShown(value, id) then list[#list + 1] = id end
    end
    return list
end

-- "nUber", "nUber, Other" or "All guilds", for a tab's top line.
function Report.GuildsText(value, all)
    local names = {}
    for _, id in ipairs(GT.Util.GetGuildIds()) do
        if (type(value) == "table" and value[id]) or value == id then
            names[#names + 1] = GT.Util.GuildName(id)
        end
    end
    if #names == 0 then return all or GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS) end
    return table.concat(names, ", ")
end

-- All guilds first, then your guilds A to Z.
function Report.GuildChoices()
    local list = {}
    for _, id in ipairs(GT.Util.GetGuildIds()) do list[#list + 1] = { id = id, label = GT.Util.GuildName(id) } end
    table.sort(list, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    table.insert(list, 1, { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS) })
    return list
end

-- The small arrow on drop-downs and menu buttons (the same art as the column sort arrows).
Report.ARROW = "  |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds|t"

-- Row menus
-- Rows have no buttons: every action for a row lives in its right-click menu, and the line at
-- the top of the tab says so. items = { { label =, fn = function(control) end }, ...
Report.MENU_HINT = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_ROW_FOR_OPTIONS)

function Report.AddMenu(row, items)
    if #items == 0 then return row end
    -- The tooltip may be a function, worked out when the mouse comes over the row instead of for every
    -- row on every redraw.
    local tip, right = row.tooltip, GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
    if type(tip) == "function" then
        row.tooltip = function()
            local text = tip()
            return (text and (text .. "\n") or "") .. right
        end
    else
        row.tooltip = (tip and (tip .. "\n") or "") .. right
    end
    row.OnRightClick = function(control)
        ClearMenu()
        -- An item with expand = function() return { items } end is worked out only when the menu opens
        -- (the Kick items), not for every row on every redraw. They go last in the menu, away from the
        -- everyday items.
        local shown, last = {}, {}
        for _, item in ipairs(items) do
            if item.expand and item.inPlace then
                -- InPlace items are also worked out when the menu opens, but keep their place in the
                -- menu (Events: the "Set account: name" suggestions).
                for _, sub in ipairs(item.expand()) do shown[#shown + 1] = sub end
            elseif item.expand then
                for _, sub in ipairs(item.expand()) do last[#last + 1] = sub end
            else
                shown[#shown + 1] = item
            end
        end
        local dividerAt = #last > 0 and #shown + 1 or nil
        for _, item in ipairs(last) do shown[#shown + 1] = item end
        for i, item in ipairs(shown) do
            if (i == dividerAt or item.divider) and i > 1 then AddCustomMenuItem("-") end
            -- An item's tip shows beside the menu while the mouse is over it.
            local onEnter, onExit
            if item.tip then
                onEnter = function(itemControl) Report.ShowMenuTip(itemControl, Resolve(item.tip)) end
                onExit = Report.HideTip
            end
            if item.submenu then
                AddCustomSubMenuItem(item.label, item.submenu)
            else
                AddCustomMenuItem(item.label, function()
                    Report.HideTip()
                    item.fn(control)
                end, nil, nil, nil, nil, nil, nil, nil, onEnter, onExit)
            end
        end
        ShowMenu(control)
    end
    return row
end

-- The same as AddMenu, but the items are worked out only when the menu opens. hasItems says whether
-- there will be any (no "Right-click" line without them). The row's tooltip may be a function, worked
-- out when the mouse comes over the row.
function Report.AddLazyMenu(row, itemsFn, hasItems)
    if not hasItems then return row end
    local tip, right = row.tooltip, GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_FOR_OPTIONS)
    if type(tip) == "function" then
        row.tooltip = function()
            local text = tip()
            return (text and (text .. "\n") or "") .. right
        end
    else
        row.tooltip = (tip and (tip .. "\n") or "") .. right
    end
    row.OnRightClick = function(control)
        local menu = Report.AddMenu({}, itemsFn())
        if menu.OnRightClick then menu.OnRightClick(control) end
    end
    return row
end

-- Whisper and Mail items for a menu. Nothing is sent until you press Enter or Send. Also Kick and Kick
-- and blacklist, on member names in every tab.
function Report.ContactItems(displayName, opts)
    if not displayName or displayName == "" then return {} end
    -- Your own name gets the items that work on yourself (Copy, Bank report). Whisper, mail, travel,
    -- kick and blacklist can't be done to yourself.
    if displayName == GetDisplayName() then
        return { Report.CopyItem(displayName), GT.BankReport.MenuItem(displayName, opts and opts.guildId) }
    end
    local items = {
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), displayName),
            tip = GetString(SI_FURYSGUILDTOOLSET_STARTS_A_WHISPER_TO_THEM_IN),
            fn = function() GT.Actions.Warn(displayName, "", "", "whisper") end },
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), displayName),
            tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_AN_EMPTY_MAIL_TO_THEM),
            fn = function() GT.Actions.Warn(displayName, "", "", "mail") end },
        Report.CopyItem(displayName),
        Report.TravelItem(displayName),
        Report.HouseItem(displayName),
        GT.BankReport.MenuItem(displayName, opts and opts.guildId),
    }
    if not (opts and opts.noRemove) then
        items[#items + 1] = { expand = function() return Report.RemoveItems(displayName, opts) end }
    end
    return items
end

-- Kick and Kick and blacklist for a menu. Kick shows for guilds where they are still a member, you may
-- remove members, and their rank is below yours (the game won't let you remove anyone at or above your
-- rank).
local function OnBlacklist(guildId, displayName)
    local wanted = zo_strlower(displayName)
    for i = 1, GetNumGuildBlacklistEntries(guildId) do
        local accountName = GetGuildBlacklistInfoAt(guildId, i)
        if accountName and zo_strlower(accountName) == wanted then return true end
    end
    return false
end

function Report.RemoveItems(displayName, opts)
    opts = opts or {}
    local me = GetDisplayName()
    if not displayName or displayName == "" or displayName == me then return {} end
    local U = GT.Util
    local ids = (opts.guildId and opts.guildId ~= 0) and { opts.guildId } or U.GetGuildIds()
    -- Each guild: kick = they are a member you can remove; blacklist = you can blacklist them.
    local found = {}
    for _, guildId in ipairs(ids) do
        if U.IsPlayerInGuild(guildId) then
            local theirs = U.GetMemberRank(guildId, displayName)
            local mine = U.GetMemberRank(guildId, me)
            local canRemove = theirs and mine and theirs > mine and U.HasPermission(guildId, GUILD_PERMISSION_REMOVE)
            local canBlacklist = U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) and not OnBlacklist(guildId, displayName)
            -- A member: both need the right to remove them.
            if theirs and canRemove then
                found[#found + 1] = { id = guildId, member = true, blacklist = canBlacklist }
            elseif not theirs and canBlacklist then
                found[#found + 1] = { id = guildId, member = false, blacklist = true }
            end
        end
    end
    local onDone = opts.onDone or function() Report:RefreshIfShown() end
    local items = {}
    for _, f in ipairs(found) do
        local gid = f.id
        local guild = U.GuildName(gid)
        local several = #found > 1
        local function Note() return opts.note or GT:GetModule("members"):G(gid).removeNote end
        if f.member then
            items[#items + 1] = { label = several and string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD_ASKS_FIRST), guild)
                or GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVES_FROM_A_WINDOW_ASKS_FIRST), displayName, guild),
                fn = function() GT.Actions.Kick(gid, displayName, false, nil, onDone) end }
        end
        if f.blacklist and f.member then
            items[#items + 1] = { label = several
                and string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_FROM_GUILD_ASKS_FIRST), guild)
                or GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVES_FROM_AND_ADDS_THEM_TO), displayName, guild),
                fn = function() GT.Actions.Kick(gid, displayName, true, Note(), onDone) end }
        elseif f.blacklist then
            -- Not a member there, so it only blacklists; always names the guild.
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD_ASKS_FIRST), guild),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_IS_NOT_IN_ANY_MORE_SO), displayName, guild),
                fn = function() GT.Actions.ConfirmBlacklist(gid, displayName, Note(), onDone) end }
        end
    end
    return items
end

-- "Set rank..." for a menu. One line for each guild where they are a member below your rank and your
-- rank may promote or demote. It opens the same rank list as the Members tab, which asks before
-- anything changes.
function Report.RankItems(displayName, opts)
    opts = opts or {}
    local me = GetDisplayName()
    if not displayName or displayName == "" or displayName == me then return {} end
    local U = GT.Util
    local found = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if U.IsPlayerInGuild(guildId) then
            local theirs = U.GetMemberRank(guildId, displayName)
            local mine = U.GetMemberRank(guildId, me)
            if theirs and mine and theirs > mine
                and (U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE) or U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE)) then
                found[#found + 1] = guildId
            end
        end
    end
    local onDone = opts.onDone or function() Report:RefreshIfShown() end
    local items = {}
    for _, guildId in ipairs(found) do
        local gid = guildId
        local guild = U.GuildName(gid)
        items[#items + 1] = { label = (#found > 1) and string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_IN_GUILD), guild)
            or GetString(SI_FURYSGUILDTOOLSET_SET_RANK),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PICK_A_NEW_RANK_FOR_IN), displayName, guild,
                GetFinalGuildRankName(gid, U.GetMemberRank(gid, displayName))),
            submenu = function() return GT.Actions.RankEntries(gid, displayName, onDone) end }
    end
    return items
end

-- "Travel to @name" and "Visit @name's Primary Residence". Same as the game's own Travel to Player and
-- Visit Primary Residence: nothing happens until you pick one, and the game shows its loading screen
-- (or says why it can't go, for example they are offline).
local function JumpToPlayer(displayName)
    for _, guildId in ipairs(GT.Util.GetGuildIds()) do
        if GT.Util.IsMember(guildId, displayName) then
            JumpToGuildMember(displayName)
            return
        end
    end
    if IsFriend(displayName) then
        JumpToFriend(displayName)
        return
    end
    for i = 1, GetGroupSize() do
        if GetUnitDisplayName(GetGroupUnitTagByIndex(i)) == displayName then
            JumpToGroupMember(displayName)
            return
        end
    end
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_YOU_CAN_ONLY_TRAVEL_TO_GUILDMATES), displayName)
end

function Report.TravelItem(displayName)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_TRAVEL_TO_NAME), displayName),
        tip = GetString(SI_FURYSGUILDTOOLSET_JUMPS_TO_THEM_LIKE_THE_GAME),
        fn = function() JumpToPlayer(displayName) end }
end

function Report.HouseItem(displayName)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_VISIT_NAME_S_PRIMARY_RESIDENCE), displayName),
        tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_YOU_TO_THEIR_PRIMARY_HOUSE),
        fn = function() JumpToHouse(displayName) end }
end

-- "Copy @name" for a right-click menu.
function Report.CopyItem(text)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), text),
        tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_NAME_SELECTED_IN_A), fn = function() Report:ShowCopy(text) end }
end
