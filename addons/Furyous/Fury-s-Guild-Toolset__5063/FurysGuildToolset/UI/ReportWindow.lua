-- One window, one tab per module. A module registers a tab with:
--   GT.Report:RegisterTab({
--       id = "bank",
--       title = function() return "Bank (3)" end,     -- string or function
--       tip = "What this tab shows",                   -- optional hover text for the tab button
--       GetSummary = function() return "..." end,      -- optional line under the tabs
--       OnSummaryClicked = function() end,             -- optional: a click on that line (2026.12.13.26)
--       summaryClickTip = "..." or function,          -- optional: its hover words
--       GetOffText = function() return GT:FeatureOffText(on, "Name") end,  -- optional: shown while the feature is off
--       about = { "line", ... },                       -- optional (1.27.0): what the tab is for, listed while it has no rows
--       about = { lines } or function, aboutTitle = "..." or function,  -- optional: shown while the tab has no rows
--       emptyText = "..." or function,                 -- optional (1.27.0): the top line's note while it has no rows
--       hidden = true,                                 -- optional (1.27.0): no tab button
--       GetRows = function() return { { text=, tooltip=, actions={ {label=, fn=}, ... } } } end,
--       footer = { { label = "Dismiss all", tip = "Hover text", fn = function() end, main = true/nil }, ... },  -- optional
--           2026.12.11.08: filter = true puts a drop-down (arrow) on the left; menu = true gives an action
--           button that opens a menu the arrow too. The rest sit on the right, Export / copy last.
--       searchable = true,                             -- optional: shows the search box, tab.searchText holds it
--       searchable = "rows",                           -- 2026.12.11.08: the window itself keeps the rows whose text has it
--       sectionBar = control or function,              -- optional (2026.12.13.10): section buttons under the tabs (+ UpdateSectionBar)
--       topBar = control or function,                  -- optional (1.23.0): controls in the title row, shown only on this tab
--       subBar = control or function, UpdateSubBar = function() end,  -- optional (1.34.21): a bar above the footer buttons
--       UpdateTopBar = function() end,                 -- optional: refreshes them (may hide them)
--       GetExportLines = function() return { "header", "row", ... } end,  -- optional: adds an Export button
--   })
-- Rows can have up to six action buttons ({ label =, tip =, fn = }). Every button
-- (tabs, footer, row actions, column headers) shows its tip on hover.
-- A tab can instead show aligned columns with clickable (sortable) headers:
--       columns = { { title = "Member", width = 200, sort = "name", tip = "optional" }, ... },  -- up to 12; head = "icon" shows that in the heading instead of the title
--       sortKey = function() return "name", false end,   -- current sort key, descending?
--       OnSort = function(key) end,                       -- header clicked
--   and its rows return cells = { "text", ... } instead of text, plus up to four actions
--   (1.34.61: and optionally sortKeys = { [column] = number or text } to sort a cell by something
--   other than what it shows, such as a time behind "3.5h ago")
--   (buttons on the right, 86 px each; leave that much room after the columns).
-- Any row can set OnRightClick = function(control) end for a right-click menu.
-- Report.AddMenu(row, items) gives a row a menu of all its actions (see below).

local GT = FurysGuildToolset
local Report = {}
GT.Report = Report

local ROW_TYPE = 1
local COLUMN_ROW_TYPE = 2
local MAX_COLUMNS = 12   -- 1.34.51: was 8; the Members tab shows the game roster's columns too
local COLUMN_GAP = 8
local MIN_WIDTH, MIN_HEIGHT = 1200, 600   -- 1.34.58: the old fixed size is now the smallest
local FADED_ALPHA = 0.6   -- rows marked faded (offline members) draw their text a bit dimmer
local ROW_HEIGHT = 32
-- 1.34.43: a tab with wrapRows = true (Start here) gives a row as many lines as its longest cell
-- needs, up to WRAP_MAX_LINES, instead of cutting the text off with "...". Each line count has
-- its own row type, because a scroll list row type has one fixed height.
local COLUMN_ROW_HEIGHT = 28
local WRAP_LINE_HEIGHT = 24
local WRAP_MAX_LINES = 4
local WRAP_ROW_TYPE = {}   -- [lines] = row type, for 2..WRAP_MAX_LINES
for lines = 2, WRAP_MAX_LINES do WRAP_ROW_TYPE[lines] = 10 + lines end
local FOOTER_GAP = 6
local MAX_FOOTER_BUTTONS = 9   -- 1.15.0: 7 for the Events tab; 2026.12.11.08: 8 (Recruit Applications)
-- 2026.12.13.03: 9, Events has View + 7 + Export / copy (with 8, Copy for Discord was dropped)
local EXPORT_PART_CHARS = 20000
local REFRESH_DELAY_MS = 100   -- 1.27.0: redraw requests from events are collected and done once
local TITLES_EVERY_MS = 2000   -- 2026.12.23.05: the other tabs' titles are worked out this often at most
local SEARCH_DELAY_MS = 250    -- 1.27.0: the list is searched once you pause typing
local SEARCH_TIMER = "FurysGuildToolset_ReportSearchWait"
-- The copy window's hint for exports; Copy for Discord sets its own (Report.exportHint).
local EXPORT_HINT = GetString(SI_FURYSGUILDTOOLSET_ONE_LINE_PER_ROW_THE_MARKS)

Report.tabs = {}
Report.tabButtons = {}
Report.footerButtons = {}

-- 2026.12.11.13 (Albert): a footer button with action.glow gets a soft light that slowly fades
-- in and out around it (Anniversaries while someone on its list is online). One small game
-- animation, made the first time it's needed, and stopped whenever the button stops asking for
-- it, another tab's button takes its place, or the window closes.
local GLOW_MS = 1300
local function Glow(button, on)
    local glow = button.furyGlow
    if not glow then
        if not on then return end
        glow = WINDOW_MANAGER:CreateControl("$(parent)Glow", button, CT_BACKDROP)
        glow:SetAnchor(TOPLEFT, button, TOPLEFT, -3, -3)
        glow:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, 3, 3)
        glow:SetEdgeTexture("", 1, 1, 2, 0)
        glow:SetCenterColor(0, 0, 0, 0)
        if GT.Theme.ESO then
            glow:SetEdgeColor(ZO_HIGHLIGHT_TEXT:UnpackRGBA())   -- 2026.12.19: the game's highlight in the ESO theme
        else
            glow:SetEdgeColor(0.87, 0.84, 1, 1)
        end
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, glow, 0)
        fade:SetAlphaValues(0.1, 0.9)
        fade:SetDuration(GLOW_MS)
        fade:SetEasingFunction(ZO_EaseInOutQuadratic)
        timeline:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
        button.furyGlow, button.furyGlowAnim = glow, timeline
    end
    on = on == true
    if button.furyGlowOn == on then return end
    button.furyGlowOn = on
    glow:SetHidden(not on)
    if on then button.furyGlowAnim:PlayFromStart() else button.furyGlowAnim:Stop() end
end

local function Resolve(value)
    if type(value) == "function" then return value() end
    return value
end

-- One redraw asks for the same list several times (a tab's button, its top line and its
-- rows). Report:Cached(key, build) builds it once per redraw (1.27.0). Outside a redraw, or
-- in a later frame, it just calls build, so nothing can go stale.
function Report:Cached(key, build)
    if not self.frame or self.frameTime ~= GetFrameTimeMilliseconds() then return build() end
    local value = self.frame[key]
    if value == nil then
        value = build()
        self.frame[key] = value
    end
    return value
end

-- Hover text --------------------------------------------------------------------

-- 1.34.48: the Fury Night tip box (LibFury) in place of the game's tooltip.
function Report.ShowTip(control, text)
    GT.Theme.ShowTip(control, text)
end

function Report.HideTip()
    GT.Theme.HideTip()
end

-- Hover text for a right-click menu item: shown to the right of the menu so it never covers
-- the other items (1.34.7).
function Report.ShowMenuTip(control, text)
    if not text or text == "" then return end
    GT.Theme.ShowTipAt(nil, text, LEFT, ZO_Menu, RIGHT, 12, 0)
end

-- Gives a control hover text. tip can be a string, a function, or nil for none.
-- Pooled controls are reused, so the handlers read the tip stored on the control.
function Report.SetTip(control, tip)
    control.furyTip = tip
    if not control.furyTipHooked then
        control.furyTipHooked = true
        control:SetHandler("OnMouseEnter", function(self) Report.ShowTip(self, Resolve(self.furyTip)) end)
        control:SetHandler("OnMouseExit", Report.HideTip)
    end
end

-- 1.34.76: the chosen line of a picker menu (guild, rank, view, period, week) gets a ticked box
-- in front and the others an empty one, so it never shows by its violet color alone.
function Report.Pick(label, chosen)
    return GT.Theme.Pick(label, chosen)   -- 2026.12.11.09: the tick marks come from LibFury
end

-- 2026.12.11.07: a footer button that picks one of several choices from a menu.
-- choices = { { id, label, tip? } }; onPick(id) is called with the one clicked.
-- 2026.12.11.08: every drop-down on every tab is one of these (filter = true: arrow, left side).
-- c.text, when given, is what the menu line shows (e.g. with a count); label is the button's.
-- 2026.12.11.09: the menu, the ticks and the button's words come from LibFury (T.ShowChoices,
-- T.PickText), the same as in every Fury addon. multi = true lets several lines be ticked:
-- current is then the first choice's id ("All") or a set { [id] = true }, and onPick gets the
-- new one. Report.Shown(value, id, allId) answers "is this one shown?" for both kinds.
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

-- 2026.12.21.07 (profiler: History tab first open took 1 s): GuildShown/OneGuild run once per
-- log entry (20,000 a draw), and each built a fresh guild id list. Guilds can't change inside
-- one frame, so the list is read once per frame here (read-only, never handed out).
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
        if (type(value) == "table" and value[id]) or value == id then names[#names + 1] = GT.Util.GuildName(id) end
    end
    if #names == 0 then return all or GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS) end
    return table.concat(names, ", ")
end

-- All guilds first, then your guilds A to Z (2026.12.11.08, Albert: All first, then A to Z).
function Report.GuildChoices()
    local list = {}
    for _, id in ipairs(GT.Util.GetGuildIds()) do list[#list + 1] = { id = id, label = GT.Util.GuildName(id) } end
    table.sort(list, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    table.insert(list, 1, { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS) })
    return list
end

-- The small arrow on drop-downs and menu buttons (the same art as the column sort arrows).
Report.ARROW = "  |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds|t"

-- Row menus ---------------------------------------------------------------------
-- Rows have no buttons: every action for a row lives in its right-click menu, and the line at
-- the top of the tab says so. items = { { label =, fn = function(control) end }, ... }
-- 1.34.76: the menus come from LibCustomMenu (votan). An item with submenu = function() return
-- { { label =, callback =, disabled = }, ... } end opens a list beside the menu when the mouse
-- is over it (Set rank, Give raffle tickets); before, it closed the menu and opened a second one.
-- divider = true draws a line above an item, and the Kick items always have a line above them.
Report.MENU_HINT = GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_ROW_FOR_OPTIONS)

function Report.AddMenu(row, items)
    if #items == 0 then return row end
    -- 2026.12.23.05 (full review D3): the tooltip may be a function, worked out when the mouse
    -- comes over the row instead of for every row on every redraw.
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
        -- 1.34.24: an item with expand = function() return { items } end is worked out only
        -- when the menu opens (the Kick items), not for every row on every redraw. They go
        -- last in the menu, away from the everyday items.
        local shown, last = {}, {}
        for _, item in ipairs(items) do
            if item.expand and item.inPlace then
                -- 2026.12.13.05: inPlace items are also worked out when the menu opens, but keep
                -- their place in the menu (Events: the "Set account: name" suggestions).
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
            -- 1.34.7: an item's tip shows beside the menu while the mouse is over it.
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

-- 2026.12.22.01 (ESO Profiler: the History tab spent most of a second building a menu for every
-- one of its 2,000 rows): the same as AddMenu, but the items are worked out only when the menu
-- opens. hasItems says whether there will be any (no "Right-click" line without them). The
-- row's tooltip may be a function, worked out when the mouse comes over the row.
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

-- Whisper and Mail items for a menu. Nothing is sent until you press Enter or Send.
-- 1.34.24 (Albert): also Kick and Kick and blacklist, on member names in every tab.
-- opts (optional): guildId = only that guild (nil or 0: any of your guilds they are in),
-- note = blacklist note to start with, onDone = after a kick, noRemove = leave them out
-- (tabs that have their own Kick items).
function Report.ContactItems(displayName, opts)
    if not displayName or displayName == "" then return {} end
    -- 2026.12.07.02 (Albert): your own name gets the items that work on yourself (Copy, Bank
    -- report). Whisper, mail, travel, kick and blacklist can't be done to yourself.
    if displayName == GetDisplayName() then
        return { Report.CopyItem(displayName), GT.BankReport.MenuItem(displayName, opts and opts.guildId) }
    end
    local items = {
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_WHISPER_NAME), displayName), tip = GetString(SI_FURYSGUILDTOOLSET_STARTS_A_WHISPER_TO_THEM_IN), fn = function() GT.Actions.Warn(displayName, "", "", "whisper") end },
        { label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), displayName), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_AN_EMPTY_MAIL_TO_THEM), fn = function() GT.Actions.Warn(displayName, "", "", "mail") end },
        Report.CopyItem(displayName),
        Report.TravelItem(displayName),
        Report.HouseItem(displayName),
        GT.BankReport.MenuItem(displayName, opts and opts.guildId),   -- 2026.12.07.01
    }
    if not (opts and opts.noRemove) then
        items[#items + 1] = { expand = function() return Report.RemoveItems(displayName, opts) end }
    end
    return items
end

-- Kick and Kick and blacklist for a menu (1.34.24). Kick shows for guilds where they are still
-- a member, you may remove members, and their rank is below yours (the game won't let you
-- remove anyone at or above your rank). Kick and blacklist also needs the blacklist permission,
-- and (Albert) shows for people who already left too: then it only blacklists them. It is left
-- out where they are on that guild's blacklist already. Both open the usual confirm window
-- first, so nothing happens from the menu alone.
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
            if theirs then
                -- A member: both need the right to remove them.
                if canRemove then found[#found + 1] = { id = guildId, member = true, blacklist = canBlacklist } end
            elseif canBlacklist then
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
            items[#items + 1] = { label = several and string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD_ASKS_FIRST), guild) or GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVES_FROM_A_WINDOW_ASKS_FIRST), displayName, guild),
                fn = function() GT.Actions.Kick(gid, displayName, false, nil, onDone) end }
        end
        if f.blacklist and f.member then
            items[#items + 1] = { label = several and string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_FROM_GUILD_ASKS_FIRST), guild) or GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVES_FROM_AND_ADDS_THEM_TO), displayName, guild),
                fn = function() GT.Actions.Kick(gid, displayName, true, Note(), onDone) end }
        elseif f.blacklist then
            -- 2026.12.11.06 (Albert): not a member there, so it only blacklists; always names the guild.
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD_ASKS_FIRST), guild),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_IS_NOT_IN_ANY_MORE_SO), displayName, guild),
                fn = function() GT.Actions.ConfirmBlacklist(gid, displayName, Note(), onDone) end }
        end
    end
    return items
end

-- "Set rank..." for a menu (1.34.52, Albert: "I need a set rank setting in the events tab when I
-- right click members name"). One line for each guild where they are a member below your rank
-- and your rank may promote or demote. It opens the same rank list as the Members tab, which
-- asks before anything changes.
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
        items[#items + 1] = { label = (#found > 1) and string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_IN_GUILD), guild) or GetString(SI_FURYSGUILDTOOLSET_SET_RANK),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PICK_A_NEW_RANK_FOR_IN), displayName, guild,
                GetFinalGuildRankName(gid, U.GetMemberRank(gid, displayName))),
            submenu = function() return GT.Actions.RankEntries(gid, displayName, onDone) end }
    end
    return items
end

-- "Travel to @name" and "Visit @name's Primary Residence" (1.34.7, Albert). Same as the game's
-- own Travel to Player and Visit Primary Residence: nothing happens until you pick one, and the
-- game shows its loading screen (or says why it can't go, for example they are offline).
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

-- "Copy @name" for a right-click menu (1.14.0).
function Report.CopyItem(text)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_TEXT), text), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_NAME_SELECTED_IN_A), fn = function() Report:ShowCopy(text) end }
end

-- Addons can't write to the clipboard: the text goes in the export window, selected, and the
-- player presses Ctrl+C.
function Report:ShowCopy(text)
    self.exportParts = { text }
    self.exportIndex = 1
    self.exportTitle = GetString(SI_LIBFURY_W_COPY)
    self.exportTitles = nil
    self.exportHint = nil
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
    FurysGuildToolset_ExportTextBox:TakeFocus()
    FurysGuildToolset_ExportTextBox:SelectAll()
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_IS_SELECTED_PRESS_CTRL_C_TO), text)
end

function Report:RegisterTab(def)
    table.insert(self.tabs, def)
end

function Report:GetTab(id)
    for _, tab in ipairs(self.tabs) do
        if tab.id == id then return tab end
    end
end

function Report:Initialize()
    -- 1.34.78: Stealth mode turned on or off (LibFury): the open window is drawn again.
    GT.Theme.OnStealth(function() self:RefreshIfShown() end)
    self.control = FurysGuildToolset_Report
    self.list = FurysGuildToolset_ReportList
    self.summary = FurysGuildToolset_ReportSummary
    self.search = FurysGuildToolset_ReportSearch
    self.searchBox = FurysGuildToolset_ReportSearchBox
    -- 1.31.1: the version sits in the title itself, the same way in every Fury addon (LibFury).
    GT.Theme.SetTitle(FurysGuildToolset_Report, "Fury's Guild Toolset", GT.version)
    FurysGuildToolset_ReportVersion:SetText("")
    -- 1.27.0: a top line too long for the window ends in "..." and shows in full on hover.
    self.summary:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    self.summary:SetMouseEnabled(true)
    Report.SetTip(self.summary, function()
        if self.summary:WasTruncated() then return self.summary:GetText() end
        -- 2026.12.13.26: a tab whose top line can be clicked says what a click does.
        local tab = self:GetTab(self.currentTab)
        return tab and Resolve(tab.summaryClickTip) or nil
    end)
    -- 2026.12.13.26 (History "N automatic actions to review"): optional tab.OnSummaryClicked.
    self.summary:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local tab = self:GetTab(self.currentTab)
        if tab and tab.OnSummaryClicked then tab.OnSummaryClicked() end
    end)
    -- Fury Night look for every window (colors and fonts are set here, not in the XML).
    local T = GT.Theme
    T.Window(FurysGuildToolset_Report, { bg = "BG" })
    T.Window(FurysGuildToolset_Export, { bg = "BG" })
    T.Window(FurysGuildToolset_EventsInput, { bg = "BG" })
    T.Window(FurysGuildToolset_AutoAlert, { bg = "BG", plain = true, font = GT.Theme.Font("$(ANTIQUE_FONT)|34|soft-shadow-thick") })
    T.Window(FurysGuildToolset_RemoveDialog, { bg = "BG", plain = true, font = T.FONT_SECTION })
    -- 1.34.48: the small windows get the same title bar, in a smaller size.
    T.Window(FurysGuildToolset_DatePicker, { bg = "BG", small = true })
    T.Window(FurysGuildToolset_EventsMailTemplate, { bg = "BG", small = true })   -- 2026.12.13.01
    T.Window(FurysGuildToolset_EventsMailRemind, { bg = "BG", small = true })
    -- 1.34.48: Fury Night buttons and text boxes in the windows made in XML.
    for _, name in ipairs({ "ExportPrev", "ExportNext", "ExportSelectAll", "AutoAlertOpen", "AutoAlertDismiss",
                            "EventsInputCancel", "EventsInputTemplate", "EventsInputTime",
                            "RemoveDialogMail", "RemoveDialogCancel" }) do
        T.SkinButton(_G["FurysGuildToolset_" .. name])
    end
    -- 1.34.64: the raffle draw show makes and skins its own buttons (Raffle:ShowSetup).
    T.SkinButton(FurysGuildToolset_EventsInputOK, "main")
    T.SkinButton(FurysGuildToolset_RemoveDialogConfirm, "danger")
    T.SkinEdit(FurysGuildToolset_ExportText, FurysGuildToolset_ExportTextBox)
    T.SkinEdit(FurysGuildToolset_EventsInputText, FurysGuildToolset_EventsInputTextBox)
    T.SkinEdit(FurysGuildToolset_EventsInputLine, FurysGuildToolset_EventsInputLineBox)
    T.SkinEdit(FurysGuildToolset_RemoveDialogReason, FurysGuildToolset_RemoveDialogReasonBox)
    -- 1.34.72: the Recruiting bar draws its own floating-panel look (Recruit:UpdateBar, T.Hud), so it
    -- is no longer skinned as a window here (1.34.71 removed its BG and this line then failed).
    -- Search box: lighter than the window, violet edge, bright text, so it's easy to find.
    -- It sits in the title bar, so it has to draw above the theme's title glow (DL_BACKGROUND),
    -- which otherwise covers it. Solid black with a violet edge and bright text (Albert).
    self.search:SetDrawLayer(DL_CONTROLS)
    self.search:SetDrawLevel(1)
    self.searchBox:SetDrawLayer(DL_CONTROLS)
    self.searchBox:SetDrawLevel(2)
    FurysGuildToolset_ReportSearchClear:SetDrawLayer(DL_CONTROLS)
    FurysGuildToolset_ReportSearchClear:SetDrawLevel(3)
    FurysGuildToolset_ReportSearchClear:SetDrawLevel(6)   -- 1.34.50: above the flat field drawn by SkinEdit
    T.SkinEdit(self.search, self.searchBox, T.VIOLET)   -- always violet, so it's easy to find (Albert)
    -- 1.34.50: the hint lines of the text windows hung under the title, which the title bar moves
    -- to the right, so long hints ran past the window's right edge. They now start at the left
    -- margin and wrap inside the window.
    for _, hint in ipairs({ FurysGuildToolset_EventsInputHint, FurysGuildToolset_ExportHint }) do
        local win = hint:GetParent()
        hint:ClearAnchors()
        hint:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 58)
        hint:SetWidth(win:GetWidth() - 32)
    end
    FurysGuildToolset_ExportTextBox:SetMaxInputChars(EXPORT_PART_CHARS + 2000)
    -- Without these the edit box drops line breaks and everything runs together.
    FurysGuildToolset_ExportTextBox:SetMultiLine(true)
    FurysGuildToolset_ExportTextBox:SetNewLineEnabled(true)
    -- Registering with the scene manager makes Esc close these windows
    -- and handles the mouse cursor for us.
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_Report, false)
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_Export, false)
    FurysGuildToolset_Report:SetHandler("OnHide", function()
        GT.Theme.HideTip()
        -- 2026.12.11.13: no footer glow runs while the window is closed (the next draw starts it again)
        for _, button in ipairs(self.footerButtons or {}) do Glow(button, false) end
        self:LeaveTab()
        if self.panelTab then self.panelTab.SetPanelShown(false); self.panelTab = nil end
    end)

    ZO_ScrollList_AddDataType(self.list, ROW_TYPE, "FurysGuildToolset_ReportRow", ROW_HEIGHT, function(control, data)
        GT.ThemeRow(control, "FurysGuildToolset_ReportRow")
        self:SetupRow(control, data)
    end)
    ZO_ScrollList_AddDataType(self.list, COLUMN_ROW_TYPE, "FurysGuildToolset_ReportColumnRow", COLUMN_ROW_HEIGHT, function(control, data)
        GT.ThemeRow(control, "FurysGuildToolset_ReportColumnRow")
        self:SetupColumnRow(control, data)
    end)
    for lines = 2, WRAP_MAX_LINES do
        ZO_ScrollList_AddDataType(self.list, WRAP_ROW_TYPE[lines], "FurysGuildToolset_ReportColumnRow",
            COLUMN_ROW_HEIGHT + (lines - 1) * WRAP_LINE_HEIGHT, function(control, data)
            GT.ThemeRow(control, "FurysGuildToolset_ReportColumnRow")
            self:SetupColumnRow(control, data)
        end)
    end
    -- 2026.12.22.01 (ESO Profiler: the first open spent 0.2 s making its first 22 rows): the
    -- rows are made ahead of time, four at a time, once you stand idle after login
    -- (LibFury.Prebuild), then handed back to the list. Report:Show finishes it first.
    -- 2026.12.22.03 (ESO Profiler after a /reloadui: 4 rows a step took about 55 ms): one row a step.
    local pool = ZO_ScrollList_GetDataTypeTable(self.list, COLUMN_ROW_TYPE).pool
    local warmKeys, steps = {}, {}
    for _ = 1, 24 do
        steps[#steps + 1] = function()
            local row, key = pool:AcquireObject()
            row:SetHidden(true)
            warmKeys[#warmKeys + 1] = key
        end
    end
    steps[#steps + 1] = function()
        for _, key in ipairs(warmKeys) do pool:ReleaseObject(key) end
        warmKeys = {}
    end
    -- 2026.12.23.04: made ahead only when this character opened the report in the last 7 days.
    self.finishWarm = LibFury.Prebuild(steps, "FurysGuildToolset.report")
    -- Hide a row's hover text as soon as the list scrolls. Left anchored to a row that is moving
    -- (or being reused for another line), the tooltip could trip the game's
    -- "Too many anchors processed" error. Hovering the row again shows it.
    ZO_PostHookHandler(self.list.scrollbar, "OnValueChanged", function()
        GT.Theme.HideTip()
        if self.hoverRow then
            self.hoverRow:GetNamedChild("Highlight"):SetHidden(true)
            self.hoverRow = nil
        end
    end)

    -- Column headers: clickable labels, created once and reused by every column tab.
    self.header = FurysGuildToolset_ReportHeader
    self.headerLabels = {}
    for i = 1, MAX_COLUMNS do
        local label = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportHeaderCol" .. i, self.header, CT_LABEL)
        label:SetFont(GT.Theme.FONT_HEADER)
        GT.Theme.Paint(label, GT.Theme.BLUE)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMouseEnabled(true)
        label:SetHidden(true)
        -- 1.34.48: a header you can sort by turns white under the mouse.
        label:SetHandler("OnMouseEnter", function(control)
            if control.furySortable then GT.Theme.Paint(control, GT.Theme.TEXT) end
        end, "FuryNight")
        label:SetHandler("OnMouseExit", function(control)
            if control.furyColor then GT.Theme.Paint(control, control.furyColor) end
        end, "FuryNight")
        self.headerLabels[i] = label
    end

    -- Tab order (1.27.0, Albert): grouped by job. With seven tabs to a row, the top row is
    -- people and trade and the bottom row is the bank and the Crier. 2026.12.17.05: Guild first.
    -- A tab not listed here
    -- comes after these, in the order its module loads.
    local FIRST = {
        guild = 0, members = 1, inactive = 2, recruit = 3, events = 4, raffle = 5, trader = 6, sales = 7,
        bank = 8, watchlist = 11, auto = 12, log = 13, crier = 14,
    }
    for i, tab in ipairs(self.tabs) do tab.loadOrder = i end
    table.sort(self.tabs, function(a, b)
        local fa, fb = FIRST[a.id] or 100, FIRST[b.id] or 100
        if fa ~= fb then return fa < fb end
        return a.loadOrder < b.loadOrder
    end)

    -- 1.6.4: more than 9 tabs go on two rows, so the titles fit (the window grows by one row).
    local shownTabs = 0
    for _, tab in ipairs(self.tabs) do
        if not tab.hidden then shownTabs = shownTabs + 1 end
    end
    local rows = shownTabs > 9 and 2 or 1
    local perRow = math.ceil(shownTabs / rows)
    self.tabPerRow = perRow
    self.minHeight = MIN_HEIGHT + 32 * (rows - 1)
    local width = self:TabWidth()
    FurysGuildToolset_ReportTabs:SetHeight(32 * rows)
    GT.Theme.TabLine("FurysGuildToolset_ReportTabsLine", FurysGuildToolset_ReportTabs)
    if rows > 1 then FurysGuildToolset_Report:SetHeight(self.minHeight) end
    -- tabButtons[i] belongs to tabs[i]; a hidden tab has none.
    local previous
    local slot = 0
    for i, tab in ipairs(self.tabs) do
        if not tab.hidden then
            slot = slot + 1
            -- 1.31.1: Fury tabs (LibFury): words with a violet line under the tab you are on.
            local button = GT.Theme.Tab("FurysGuildToolset_ReportTab" .. i, FurysGuildToolset_ReportTabs)
            button:SetDimensions(width, 28)
            if (slot - 1) % perRow ~= 0 then
                button:SetAnchor(TOPLEFT, previous, TOPRIGHT, 4, 0)
            else
                button:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, TOPLEFT, 0, 2 + 32 * math.floor((slot - 1) / perRow))
            end
            button:SetHandler("OnClicked", function() self:SelectTab(tab.id) end)
            -- 1.27.0: the tip of a tab whose feature is turned off says so.
            Report.SetTip(button, function()
                local tip = Resolve(tab.tip)
                local offText = tab.GetOffText and tab.GetOffText()
                if offText then tip = (tip and (tip .. "\n") or "") .. "|c" .. GT.Theme.HEX.ORANGE .. offText .. "|r" end
                return tip
            end)
            self.tabButtons[i] = button
            previous = button
        end
    end

    -- 1.27.0: Start here has its button in the title row, next to the version, so the tab rows
    -- keep their width. Above the title glow, like the search box. 1.34.82: it opens the
    -- first-time walkthrough (Modules/Setup.lua) instead of a page in this window.
    do
        local start = GT.Theme.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_ReportStart", FurysGuildToolset_Report, "ZO_DefaultButton"))
        start:SetDimensions(124, 28)
        start:SetAnchor(LEFT, FurysGuildToolset_ReportTitle, RIGHT, GT.Theme.StartOffset(FurysGuildToolset_Report), 0)
        start:SetText(GetString(SI_LIBFURY_START_HERE))
        start:SetHandler("OnClicked", function() GT:GetModule("setup"):ShowWalkthrough() end)
        Report.SetTip(start, GetString(SI_FURYSGUILDTOOLSET_A_SHORT_GUIDE_TO_GET_YOU))
        self.startButton = start
    end
    -- The other Fury addons, one click each, in the title bar (LibFury).
    -- 352: room for the widest thing a tab puts left of the gear (the Events tab's Invite by code bar).
    GT.Theme.TitleIcons(FurysGuildToolset_Report, FurysGuildToolset_ReportSettings, self.startButton, 352)

    previous = nil
    for i = 1, MAX_FOOTER_BUTTONS do
        local button = GT.Theme.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysGuildToolset_ReportFooter" .. i, FurysGuildToolset_ReportFooter, "ZO_DefaultButton"))
        button:SetDimensions(180, 28)   -- 1.7.0: wider, for labels like "Winners for Discord"
        if previous then
            button:SetAnchor(LEFT, previous, RIGHT, FOOTER_GAP, 0)
        else
            button:SetAnchor(LEFT, FurysGuildToolset_ReportFooter, LEFT, 0, 0)
        end
        button:SetHidden(true)
        self.footerButtons[i] = button
        previous = button
    end

    local pos = GT.sv.window
    if pos then
        self.control:ClearAnchors()
        self.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    end

    -- 1.34.58 (Albert): drag any edge or corner to resize; the size is remembered.
    -- 1.34.60: the grips live in the shared Theme (T.Resizable), the same in every Fury addon.
    self.resize = GT.Theme.Resizable(self.control, {
        minW = MIN_WIDTH, minH = self.minHeight or MIN_HEIGHT,
        get = function() return GT.sv.windowSize end,
        save = function(w, h) GT.sv.windowSize = { w = w, h = h } end,
        moved = Report.SavePosition,
        onSize = function()
            Report:ApplyWidth()
            Report:Refresh()
        end,
    })
    self.resize:Fit()

    -- Reopen on the tab you last used.
    local first
    for _, tab in ipairs(self.tabs) do
        if not tab.hidden then first = tab.id; break end
    end
    self.currentTab = (GT.sv.lastTab and self:GetTab(GT.sv.lastTab)) and GT.sv.lastTab or first   -- an old "hoppers" falls back to first
end

function Report.SavePosition()
    local control = FurysGuildToolset_Report
    GT.sv.window = { x = control:GetLeft(), y = control:GetTop() }
end

-- 1.34.58 (Albert: "can you make guild tools wider?"): the window can be resized by dragging
-- any edge or corner. It is never smaller than it used to be (1200 x 600, taller with two tab
-- rows) and never bigger than the screen. Rows, headers, tabs and the footer follow its width;
-- the extra room is shared out over the columns, and a taller window shows more rows.
-- The size is saved in GT.sv.windowSize; without one the window opens at the old size.
function Report:ContentWidth()
    return self.control:GetWidth() - 40   -- 16 px each side, as before (1160 in a 1200 window)
end

function Report:TabWidth()
    local perRow = self.tabPerRow or 1
    return math.min(180, math.floor((self:ContentWidth() - 4 * (perRow - 1)) / perRow))
end

-- Everything that was 1160 wide follows the window.
function Report:ApplyWidth()
    local width = self:ContentWidth()
    FurysGuildToolset_ReportTabs:SetWidth(width)
    FurysGuildToolset_ReportSummary:SetWidth(width)
    FurysGuildToolset_ReportHeader:SetWidth(width)
    FurysGuildToolset_ReportFooter:SetWidth(width)
    local tabWidth = self:TabWidth()
    for _, button in pairs(self.tabButtons) do button:SetWidth(tabWidth) end
end

-- Fury Night row fills: every other row striped, the row you right-clicked stays lit.
function Report:PaintRow(control, data)
    control:GetNamedChild("Stripe"):SetHidden(data.furyStripe ~= true)
    control:GetNamedChild("Selected"):SetHidden(data ~= self.selectedData)
end

-- 1.34.48: a row's buttons get the Fury Night look.
-- 1.34.74: a button gets its look, its click and its hover tip the first time it shows an action,
-- not every button of every row when the window first opens (most rows show none, their actions
-- are in the right-click menu). The click reads the action the button shows now, so a redraw no
-- longer hands each button a new function.
local function RowButtonClicked(button)
    if button.furyAction then button.furyAction.fn(button) end
end

local function ShowRowAction(button, action)
    if not button.furySkin then GT.Theme.SkinButton(button) end
    if not button.furyClickHooked then
        button.furyClickHooked = true
        button:SetHandler("OnClicked", RowButtonClicked)
    end
    button.furyAction = action
    button:SetText(action.label)
    Report.SetTip(button, action.tip)
    button:SetHidden(false)
end

local function HideRowAction(button)
    button.furyAction = nil
    if button.furyTipHooked then button.furyTip = nil end
    button:SetHidden(true)
end

-- 1.34.48: how dates, times and gold are shown on screen, the same in every Fury addon
-- (LibFury): "2026-12-02 15:05" becomes "Dec 2 3:05 PM" (or 15:05 with a 24-hour clock)
-- and "12,345g" becomes the amount in gold with the coin. Only what is drawn changes: exports,
-- chat lines and mails keep their own text.
local MONTH_NAMES = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function ClockText(hour, minute)
    hour = tonumber(hour)
    if GT.Theme.Clock24() then return string.format("%02d:%s", hour, minute) end
    local shown = hour % 12
    if shown == 0 then shown = 12 end
    return shown .. ":" .. minute .. (hour < 12 and " AM" or " PM")
end

local function LongDate(year, month, day, hour, minute)
    local text = (MONTH_NAMES[tonumber(month)] or month) .. " " .. tonumber(day)
    if year ~= os.date("%Y") then text = text .. ", " .. year end
    return text .. " " .. ClockText(hour, minute)
end

local function ShortDate(before, month, day, hour, minute)
    local name = MONTH_NAMES[tonumber(month)]
    if not name then return nil end
    return before .. name .. " " .. tonumber(day) .. " " .. ClockText(hour, minute)
end

function Report.Pretty(text)
    if type(text) ~= "string" or text == "" then return text end
    text = GT.Theme.Scrub(text)   -- 1.34.78: hidden accounts read "Hidden" in Stealth mode (LibFury)
    if text:find("%d%d%-%d%d %d%d:%d%d") then
        text = text:gsub("(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)", LongDate)
        text = text:gsub("^(%d%d)%-(%d%d) (%d%d):(%d%d)", function(m, d, h, mi) return ShortDate("", m, d, h, mi) end)
        text = text:gsub("(|c%x%x%x%x%x%x)(%d%d)%-(%d%d) (%d%d):(%d%d)", ShortDate)
        text = text:gsub("([^%d%-])(%d%d)%-(%d%d) (%d%d):(%d%d)", ShortDate)
    end
    return text
end

-- A cell that is only a gold amount ("12,345g", colored or not) is drawn in gold with the coin.
local function PrettyCell(text)
    if type(text) ~= "string" or text == "" then return text end
    -- 2026.12.21: the amount may carry the marks of the game's language (LibFury.English reads it)
    local english = LibFury.English(text)
    if english:find("^%-?[%d,]+g$") then
        return "|c" .. GT.Theme.HEX.GOLD .. text:sub(1, -2) .. "|r " .. GT.Theme.COIN
    end
    if english:find("^|c%x%x%x%x%x%x%-?[%d,]+g|r$") then return text:sub(1, -4) .. "|r " .. GT.Theme.COIN end
    return Report.Pretty(text)
end

-- True for a cell that is a number: "12", "1,234", "12,345g", "45%", "1.2M", "-3".
local function IsNumberCell(text)
    local plain = LibFury.English(tostring(text)):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("^%s*[%-%+]?%d[%d,%.]*[gkM%%]?%s*$") ~= nil
end

-- Which columns hold only numbers: those are drawn right-aligned, so the digits line up.
local function NumberColumns(rows, columns)
    local right = {}
    for i = 1, #columns do
        local seen = false
        right[i] = true
        for _, row in ipairs(rows) do
            local cell = row.cells and row.cells[i]
            if cell and cell ~= "" and cell ~= "-" then
                seen = true
                if not IsNumberCell(cell) then right[i] = false; break end
            end
        end
        if not seen then right[i] = false end
    end
    return right
end

function Report:SetupRow(control, data)
    self:PaintRow(control, data)
    control:SetWidth(self:ContentWidth())
    local label = control:GetNamedChild("Text")
    label:SetText(Report.Pretty(data.text or ""))
    -- The text gets whatever width the buttons leave (86 px per button); rows without
    -- buttons (Members, History) get the full width.
    local buttons = data.actions and #data.actions or 0
    local extra = self:ContentWidth() - 1160
    label:SetWidth(buttons > 0 and (1144 + extra - buttons * 86) or (1140 + extra))
    for i = 1, 6 do
        local button = control:GetNamedChild("Action" .. i)
        local action = data.actions and data.actions[i]
        if action then ShowRowAction(button, action) else HideRowAction(button) end
    end
end

-- 1.34.57 (Albert: "numbers are wider" in the header font): the columns share out their room by
-- what they hold. Each column is measured (its widest cell and its heading, in their fonts);
-- a column too narrow for its text borrows the room another column has to spare, so the
-- window keeps its width. Only number columns grow (Albert: long names may stay cut, "focus on
-- numbers"); icon columns keep their width. Only as many rows as FIT_ROWS are measured.
local FIT_ROWS = 400
-- A cell that reads as a number once icons and colors are left out: "2160", "1,234g", "3d 4h".
local function LooksNumeric(text)
    local plain = tostring(text or ""):gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return plain:find("%d") ~= nil and plain:find("%a%a") == nil
end
local function PlainWidth(measure, text)
    text = tostring(text or "")
    local icons = 0
    text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    -- 2026.12.23.05 (full review E7): GetStringWidth is in pixels, columns are in UI units
    return measure:GetStringWidth(text) / GetUIGlobalScale() + icons
end

-- 1.34.58: in a window wider than the old 1200, the extra room is shared out over the columns
-- in proportion to their widths (icon columns keep theirs).
function Report:SpreadColumns(columns)
    local extra = self:ContentWidth() - 1160
    if extra <= 0 then return columns end
    local total = 0
    for _, column in ipairs(columns) do
        if column.head == nil and column.width >= 48 then total = total + column.width end
    end
    if total == 0 then return columns end
    local spread = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if column.head == nil and column.width >= 48 then
            copy.width = column.width + zo_floor(extra * column.width / total)
        end
        spread[i] = copy
    end
    return spread
end

function Report:FitColumns(rows, columns, right)
    if not self.measure then
        self.measure = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasure", FurysGuildToolset_Report, CT_LABEL)
        self.measure:SetHidden(true)
    end
    if not self.measureHead then
        self.measureHead = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasureHead", FurysGuildToolset_Report, CT_LABEL)
        self.measureHead:SetFont(GT.Theme.FONT_HEADER)
        self.measureHead:SetHidden(true)
    end
    self.measure:SetFont(GT.Theme.Font(LibFury.FONT_18))
    local need, fixed, grows = {}, {}, {}
    for i, column in ipairs(columns) do
        fixed[i] = column.head ~= nil or column.width < 48
        grows[i] = true
        -- the heading needs room for the sort arrow too
        need[i] = column.head and 0 or (PlainWidth(self.measureHead, column.title or "") + 20)
    end
    -- 2026.12.22.01 (ESO Profiler): a text seen before in this list is not measured again
    local widthOf, numeric = {}, {}
    for r, row in ipairs(rows) do
        if r > FIT_ROWS then break end
        if row.cells then
            for i in ipairs(columns) do
                local cell = row.cells[i]
                if cell and cell ~= "" and cell ~= "-" then
                    local width = widthOf[cell]
                    if not width then
                        width = PlainWidth(self.measure, PrettyCell(cell)) + 8
                        widthOf[cell], numeric[cell] = width, LooksNumeric(cell)
                    end
                    if not numeric[cell] then grows[i] = false end
                    if width > need[i] then need[i] = width end
                end
            end
        end
    end
    local short, spare = 0, 0
    for i, column in ipairs(columns) do
        if not fixed[i] then
            local room = column.width - ((right and right[i]) and 10 or 0)
            if need[i] > room then
                if grows[i] then short = short + (need[i] - room) end
            else spare = spare + (room - need[i]) end
        end
    end
    if short == 0 or spare == 0 then return columns end
    local give = zo_min(short, spare)
    local fitted = {}
    for i, column in ipairs(columns) do
        local copy = {}
        for k, v in pairs(column) do copy[k] = v end
        if not fixed[i] then
            local room = column.width - ((right and right[i]) and 10 or 0)
            if need[i] > room then
                if grows[i] then copy.width = column.width + math.floor((need[i] - room) * give / short) end
            else
                copy.width = column.width - math.floor((room - need[i]) * give / spare)
            end
        end
        fitted[i] = copy
    end
    return fitted
end

-- 1.34.43: how many lines a row of a wrapRows tab needs: its widest cell against its column
-- width, measured with a hidden label in the rows' font (colour codes left out).
function Report:CountLines(row, columns)
    if not self.measure then
        self.measure = WINDOW_MANAGER:CreateControl("FurysGuildToolset_ReportMeasure", FurysGuildToolset_Report, CT_LABEL)
        self.measure:SetFont(GT.Theme.Font(LibFury.FONT_18))
        self.measure:SetHidden(true)
    end
    local lines = 1
    for i, column in ipairs(columns) do
        local text = row.cells and row.cells[i]
        if text and text ~= "" then
            local plain = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            -- Words wrap whole, so a line holds a bit less than the full column width.
            local needed = math.ceil(self.measure:GetStringWidth(plain) / GetUIGlobalScale() / (column.width * 0.9))
            if needed > lines then lines = needed end
        end
    end
    return zo_min(lines, WRAP_MAX_LINES)
end

-- Lays the column labels out left to right using the widths in data.columns.
function Report:SetupColumnRow(control, data)
    self:PaintRow(control, data)
    control:SetWidth(self:ContentWidth())
    -- 1.34.43: rows of a wrapRows tab can be several lines high (data.furyLines).
    local height = COLUMN_ROW_HEIGHT + ((data.furyLines or 1) - 1) * WRAP_LINE_HEIGHT
    control:SetHeight(height)
    local x = 6
    for i = 1, MAX_COLUMNS do
        local label = control:GetNamedChild("Col" .. i)
        local column = data.columns[i]
        if column then
            label:ClearAnchors()
            label:SetAnchor(LEFT, control, LEFT, x, 0)
            local right = data.furyRight and data.furyRight[i]
            label:SetDimensions(right and (column.width - 10) or column.width, height)
            label:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            local cell = PrettyCell(data.cells[i] or "")
            -- A picked row has a ticked box in front of its first wide column (not color alone).
            if data.furySelected and i == data.furyTickColumn then cell = GT.Theme.SELECT_ON .. cell end
            label:SetText(cell)
            label:SetAlpha(data.faded and FADED_ALPHA or 1)
            label:SetHidden(false)
            x = x + column.width + COLUMN_GAP
        else
            label:SetHidden(true)
        end
    end
    -- Buttons fill from the right: with three actions, Action2..Action4 are used.
    local actions = data.actions or {}
    local offset = 4 - #actions
    for i = 1, 4 do
        local button = control:GetNamedChild("Action" .. i)
        local action = actions[i - offset]
        if action then ShowRowAction(button, action) else HideRowAction(button) end
    end
end

-- 1.34.48: the game's own sort arrows, in the header's color.
local SORT_DOWN = " |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds:inheritcolor|t"
local SORT_UP = " |t14:14:EsoUI/Art/Miscellaneous/list_sortUp.dds:inheritcolor|t"

-- 1.34.50 (Albert: the Raffle tab's columns couldn't be sorted): every list with column headers
-- can be sorted by any column. A tab that sorts its own columns (sort = "key" and OnSort) keeps
-- doing so. For every other column the window sorts the rows it was given by what the cell
-- says: numbers as numbers (1,000g, #12, 6.1%), dates as dates, the rest as text. The order is
-- only how the list is shown, is forgotten at a reload, and is left alone in lists that are
-- split into sections (a row without cells, or a heading row).
local function CellKey(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t[^|]*|t", "")
    text = zo_strtrim(text)
    if text == "" then return 2, "" end
    if text:find("^%d%d%d%d%-%d%d%-%d%d") then return 1, text end
    local month = text:match("^(%d%d)%-%d%d %d")
    if month then
        -- "12-02 15:16" has no year: a month later than next month was last year.
        local nowMonth = tonumber(os.date("%m"))
        return 1, ((tonumber(month) > nowMonth + 1) and "0" or "1") .. text
    end
    local number, suffix = LibFury.English(text):gsub(",", ""):match("^[#]?(%-?%d+%.?%d*)([kM]?)")
    if number then return 0, tonumber(number) * (suffix == "M" and 1000000 or suffix == "k" and 1000 or 1) end
    return 1, zo_strlower(text)
end

local function CanSortRows(tab, rows, columns)
    if not columns or tab.wrapRows or tab.noSort or #rows < 2 then return false end
    for _, row in ipairs(rows) do
        if not row.cells or row.noLine then return false end
    end
    return true
end

local function SortRows(rows, index, descending)
    local keyed = {}
    for i, row in ipairs(rows) do
        local kind, key = CellKey(row.cells[index])
        -- 1.34.61: a row can give a column its own sort value (a time for "3.5h ago", a level
        -- for WARN / DEMOTE / KICK) in row.sortKeys[column].
        local own = row.sortKeys and row.sortKeys[index]
        if own ~= nil and kind ~= 2 then kind, key = (type(own) == "number") and 0 or 1, own end
        keyed[i] = { row = row, kind = kind, key = key, at = i }
    end
    table.sort(keyed, function(a, b)
        -- Empty cells always go last, whichever way the column is sorted.
        if (a.kind == 2) ~= (b.kind == 2) then return b.kind == 2 end
        if a.kind ~= b.kind then
            if descending then return a.kind > b.kind end
            return a.kind < b.kind
        end
        if a.key == b.key then return a.at < b.at end
        if descending then return a.key > b.key end
        return a.key < b.key
    end)
    -- A list of its own: the tab's rows stay in the tab's order.
    local sorted = {}
    for i, entry in ipairs(keyed) do sorted[i] = entry.row end
    return sorted
end

function Report:LayoutHeader(tab, columns, right, canSort)
    local key, descending = nil, false
    if tab.sortKey then key, descending = tab.sortKey() end
    local own = canSort and tab.furySort or nil   -- the window's own sort is on: it wins over the tab's
    local x = 6
    for i, label in ipairs(self.headerLabels) do
        local column = columns and columns[i]
        if column then
            -- The column the list is sorted by is violet with an arrow; the others stay blue.
            local tabSorts = column.sort ~= nil and tab.OnSort ~= nil
            local windowSorts = canSort and not tabSorts and column.title ~= ""
            local sorted, down
            if own then
                sorted, down = own.index == i, own.desc
            else
                sorted, down = column.sort ~= nil and column.sort == key, descending
            end
            local arrow = sorted and (down and SORT_DOWN or SORT_UP) or ""
            local alignRight = right and right[i]
            label.furyColor = sorted and GT.Theme.VIOLET or GT.Theme.BLUE
            label.furySortable = tabSorts or windowSorts
            GT.Theme.Paint(label, label.furyColor)
            label:ClearAnchors()
            label:SetAnchor(LEFT, self.header, LEFT, x, 0)
            label:SetDimensions(alignRight and (column.width - 10) or column.width, 24)
            label:SetHorizontalAlignment(alignRight and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
            -- 1.34.51: a narrow icon column has an icon for a heading; sorted, the arrow takes its place.
            if column.head then
                label:SetText(sorted and zo_strtrim(arrow) or column.head)
            else
                label:SetText(column.title .. arrow)
            end
            label:SetHandler("OnMouseUp", function(_, button, upInside)
                if not upInside then return end
                if tabSorts then
                    tab.furySort = nil
                    tab.OnSort(column.sort)
                    self:Refresh()
                elseif windowSorts then
                    local now = tab.furySort
                    tab.furySort = { index = i, desc = (now ~= nil and now.index == i) and not now.desc or false }
                    self:Refresh()
                end
            end)
            local sortTip = (tabSorts or windowSorts)
                and string.format(GetString(SI_FURYSGUILDTOOLSET_CLICK_TO_SORT_BY_COLUMN), GT.Util.Lower(column.title)) or nil
            Report.SetTip(label, column.tip and (sortTip and (column.tip .. "\n" .. sortTip) or column.tip) or sortTip)
            label:SetHidden(false)
            x = x + column.width + COLUMN_GAP
        else
            label:SetHidden(true)
        end
    end
end

function Report.OnRowMouseEnter(control)
    control:GetNamedChild("Highlight"):SetHidden(false)
    Report.hoverRow = control
    GT.Theme.HideTip()
    local data = ZO_ScrollList_GetData(control)
    local tip = data and Resolve(data.tooltip)
    if tip then
        -- Anchored to the list (which never moves) at the row's current height, not to the
        -- row itself: rows move and get reused while the list scrolls, and a tooltip tied
        -- to one could trip the game's "Too many anchors processed" error.
        local list = Report.list
        GT.Theme.ShowTipAt(nil, Report.Pretty(tip), BOTTOM, list, TOP, 0, control:GetTop() - list:GetTop() - 4)
    elseif data and data.cells then
        -- 1.34.48: a row with no tip of its own shows, in full, the cells that end in "...".
        local cut = {}
        for i = 1, MAX_COLUMNS do
            local label = control:GetNamedChild("Col" .. i)
            if label and not label:IsHidden() and label:WasTruncated() then
                cut[#cut + 1] = "|c" .. GT.Theme.HEX.BLUE .. data.columns[i].title .. ":|r " .. label:GetText()
            end
        end
        if #cut > 0 then
            GT.Theme.ShowTipAt(nil, table.concat(cut, "\n"), BOTTOM, Report.list, TOP, 0, control:GetTop() - Report.list:GetTop() - 4)
        end
    end
end

-- Rows can offer a right-click menu with data.OnRightClick(control). A row can also set
-- OnClick = function(control) end for a left click (1.27.0: the switches on the Start here
-- page); whatever it does is in that row's right-click menu too.
function Report.OnRowMouseUp(control, button, upInside)
    if not upInside then return end
    if button == MOUSE_BUTTON_INDEX_LEFT then
        local data = ZO_ScrollList_GetData(control)
        -- 2026.12.11.09: Ctrl-click and Shift-click pick rows on a tab with selectable = true.
        local tab = Report:GetTab(Report.currentTab)
        if data and data.key and tab and tab.selectable and tab.selection
            and tab.selection:Click(data.key, Report.selOrder) then
            GT.Theme.HideTip()
            Report:Refresh()
            return
        end
        if data and data.OnClick then
            GT.Theme.HideTip()
            data.OnClick(control)
        end
        return
    end
    if button ~= MOUSE_BUTTON_INDEX_RIGHT then return end
    local data = ZO_ScrollList_GetData(control)
    if data and data.OnRightClick then
        GT.Theme.HideTip()
        Report.selectedData = data
        ZO_ScrollList_RefreshVisible(Report.list)
        data.OnRightClick(control)
    end
end

function Report.OnRowMouseExit(control)
    control:GetNamedChild("Highlight"):SetHidden(true)
    if Report.hoverRow == control then Report.hoverRow = nil end
    GT.Theme.HideTip()
end

-- A tab can have OnLeave: called when you switch to another tab or close the window while it is shown.
function Report:LeaveTab()
    local tab = self:GetTab(self.currentTab)
    if tab and tab.OnLeave then tab.OnLeave() end
end

function Report:SelectTab(id)
    if id ~= self.currentTab and not self.control:IsHidden() then self:LeaveTab() end
    self.currentTab = id
    GT.sv.lastTab = id
    self.selectedData = nil
    self:Refresh()
end

-- Footer button shown on a tab whose feature is turned off. 1.34.82: it opens that feature's
-- settings page (the game's settings menu can open a page, not one box on it).
local function SetUpButton(tabId)
    local setup = GT:GetModule("setup")
    return { label = GetString(SI_FURYSGUILDTOOLSET_SET_UP), width = 110,
        tip = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_SETTINGS_PAGE_WHERE_YOU_TURN), setup:SettingsPageForTab(tabId)) end,
        fn = function() setup:OpenSettingsForTab(tabId) end }
end

function Report:Refresh()
    if not self.control or self.control:IsHidden() then return end
    -- 2026.12.22.01: see the row warm-up above. 2026.12.22.02: only once the window shows, so a
    -- refresh while it is closed no longer builds every warm-up row in one frame.
    if self.finishWarm then self.finishWarm() end
    self.refreshPending = false
    -- Lists built during this redraw are shared through Report:Cached.
    self.frame = {}
    self.frameTime = GetFrameTimeMilliseconds()

    -- 2026.12.23.05 (full review D1: every redraw worked out the titles of all 13 tabs, which
    -- reads every roster and builds three lists just for the counts). The tab you are on always
    -- gets its title; the others at most every 2 seconds, and once more 2 seconds after the last
    -- redraw so no count stays old.
    local allTitles = self.titlesTab ~= self.currentTab or not self.titlesAt
        or self.frameTime - self.titlesAt >= TITLES_EVERY_MS
    if allTitles then
        self.titlesTab, self.titlesAt = self.currentTab, self.frameTime
    elseif not self.titlesLater then
        self.titlesLater = true
        zo_callLater(function()
            self.titlesLater = false
            if not self.control or self.control:IsHidden() then return end
            self.frame = {}
            self.frameTime = GetFrameTimeMilliseconds()
            self.titlesTab, self.titlesAt = self.currentTab, self.frameTime
            self:SetTabTitles(true)
        end, TITLES_EVERY_MS)
    end
    self:SetTabTitles(allTitles)

    local tab = self:GetTab(self.currentTab)
    if not tab then return end

    -- A tab can show its own panel (the Crier menu) instead of the row list.
    if self.panelTab and self.panelTab ~= tab then
        self.panelTab.SetPanelShown(false)
        self.panelTab = nil
    end
    local usesPanel = tab.SetPanelShown and tab.SetPanelShown(true, self.list) or false
    if usesPanel then self.panelTab = tab end
    self.list:SetHidden(usesPanel)

    -- 1.34.21: a tab can have a bar of its own. 1.34.22 (Albert: every tab has its menus at the
    -- bottom): it sits just above the footer buttons, and the list ends above it.
    local subBar
    for _, other in ipairs(self.tabs) do
        if other.subBar then
            local bar = Resolve(other.subBar)
            if other == tab then subBar = bar else bar:SetHidden(true) end
        end
    end
    local listBottom = -56
    if subBar then
        subBar:ClearAnchors()
        subBar:SetAnchor(BOTTOMLEFT, FurysGuildToolset_ReportFooter, TOPLEFT, 0, -4)
        subBar:SetWidth(self:ContentWidth())   -- 1.34.58: follows the window
        subBar:SetHidden(false)
        if tab.UpdateSubBar then tab.UpdateSubBar() end
        listBottom = listBottom - subBar:GetHeight() - 4
    end

    local rows = usesPanel and {} or (tab.GetRows() or {})
    if tab.searchable == "rows" then rows = Report.SearchRows(rows, tab.searchText) end
    local columns = (not usesPanel) and Resolve(tab.columns) or nil
    local offText = tab.GetOffText and tab.GetOffText()
    local isEmpty = #rows == 0 and not usesPanel

    local summary = tab.GetSummary and tab.GetSummary() or ""
    for _, row in ipairs(rows) do
        if row.OnRightClick and not tab.noMenuHint then
            summary = (summary ~= "" and (summary .. "  ") or "") .. Report.MENU_HINT
            break
        end
    end
    if tab.selectable and #rows > 0 then
        summary = (summary ~= "" and (summary .. "  ") or "") .. GetString(SI_FURYSGUILDTOOLSET_CTRL_CLICK_OR_SHIFT_CLICK_PICKS)
    end
    if offText then
        summary = "|c" .. GT.Theme.HEX.ORANGE .. offText .. "|r" .. (summary ~= "" and ("  " .. summary) or "")
    elseif isEmpty then
        summary = (summary ~= "" and (summary .. "  ") or "") .. (Resolve(tab.emptyText) or GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW))
    end
    self.summary:SetText(GT.Theme.Scrub(summary))
    -- 2026.12.11.03: the top line can be several lines (Bank tab: one per guild, then limits).
    local _, breaks = summary:gsub("\n", "")
    self.summary:SetHeight(20 * (breaks + 1))

    -- 1.27.0: a tab with nothing to list says what it is for instead of staying blank.
    if isEmpty and tab.about then
        columns = nil
        -- 1.34.19: a tab can put its own title and lines here (the Raffle tab shows the raffle).
        rows = { { text = "|c" .. GT.Theme.HEX.BLUE .. (Resolve(tab.aboutTitle) or GetString(SI_FURYSGUILDTOOLSET_WHAT_THIS_TAB_IS_FOR)) .. "|r" } }
        for _, line in ipairs(Resolve(tab.about)) do rows[#rows + 1] = { text = "|c" .. GT.Theme.HEX.SUB .. line .. "|r" } end
        if offText then
            rows[#rows + 1] = { text = GetString(SI_FURYSGUILDTOOLSET_IT_ISN_T_RUNNING_YET_CLICK) }
        end
    end

    self.header:SetHidden(columns == nil)
    self.list:ClearAnchors()
    self.list:SetAnchor(TOPLEFT, columns and self.header or self.summary, BOTTOMLEFT, 0, columns and 2 or 6)
    self.list:SetAnchor(BOTTOMRIGHT, self.control, BOTTOMRIGHT, -16, listBottom)
    local canSort = CanSortRows(tab, rows, columns)
    if canSort and tab.furySort and columns[tab.furySort.index] then
        rows = SortRows(rows, tab.furySort.index, tab.furySort.desc)
    end
    local right = columns and NumberColumns(rows, columns) or nil
    if columns then columns = self:SpreadColumns(columns) end
    if columns and not tab.wrapRows then columns = self:FitColumns(rows, columns, right) end
    if columns then self:LayoutHeader(tab, columns, right, canSort) end
    -- 1.34.48: an empty tab with nothing to explain shows the glyph and a line, not a blank page.
    if not self.empty then self.empty = GT.Theme.EmptyState("FurysGuildToolset_ReportEmpty", self.list) end
    GT.Theme.ShowEmpty(self.empty, (isEmpty and not tab.about) and (offText or Resolve(tab.emptyText) or GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW)) or nil)
    ZO_ScrollList_Clear(self.list)
    local dataList = ZO_ScrollList_GetDataList(self.list)
    -- 2026.12.11.09: rows picked with Ctrl-click / Shift-click (tab.selectable, row.key, row.sel).
    self.selOrder = {}
    local picked = 0
    if tab.selectable and columns then
        tab.selection = tab.selection or GT.Theme.Selection()
        tab.selInfo = tab.selInfo or {}
        local tick = 1
        for i, column in ipairs(columns) do
            if column.width >= 100 then tick = i break end
        end
        for _, row in ipairs(rows) do
            if row.key then
                self.selOrder[#self.selOrder + 1] = row.key
                row.furySelected = tab.selection:Has(row.key)
                row.furyTickColumn = tick
                if row.furySelected then tab.selInfo[row.key] = row.sel or true end
            end
        end
        for key in pairs(tab.selInfo) do
            if not tab.selection:Has(key) then tab.selInfo[key] = nil end
        end
        picked = tab.selection:Count()
    end
    for i, row in ipairs(rows) do
        row.furyStripe = (i % 2 == 0)
        if columns then
            row.columns = columns
            row.furyRight = right
            row.furyLines = tab.wrapRows and self:CountLines(row, columns) or 1
            local rowType = row.furyLines > 1 and WRAP_ROW_TYPE[row.furyLines] or COLUMN_ROW_TYPE
            dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(rowType, row)
        else
            dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, row)
        end
    end
    ZO_ScrollList_Commit(self.list)

    self.search:SetHidden(not tab.searchable)
    if tab.searchable and self.searchBox:GetText() ~= (tab.searchText or "") then
        self.searchBox:SetText(tab.searchText or "")
    end
    -- 2026.12.13.10: a tab can have section buttons under the tabs (Communications: Saved messages /
    -- Guild mail); the summary line moves down under them.
    local section
    for _, other in ipairs(self.tabs) do
        local bar = other.sectionBar and Resolve(other.sectionBar)
        if bar then
            if other == tab then section = bar else bar:SetHidden(true) end
        end
    end
    self.summary:ClearAnchors()
    if section then
        section:ClearAnchors()
        section:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, BOTTOMLEFT, 0, 8)
        section:SetHidden(false)
        self.summary:SetAnchor(TOPLEFT, section, BOTTOMLEFT, 0, 8)
        if tab.UpdateSectionBar then tab.UpdateSectionBar() end
    else
        self.summary:SetAnchor(TOPLEFT, FurysGuildToolset_ReportTabs, BOTTOMLEFT, 0, 6)
    end
    for _, other in ipairs(self.tabs) do
        local bar = Resolve(other.topBar)
        if bar then bar:SetHidden(other ~= tab) end
    end
    if tab.UpdateTopBar then tab.UpdateTopBar() end

    local footer = {}
    -- 1.27.0: while the feature is off, Set up comes first. Export / copy always keeps its place,
    -- so a tab with a full row of its own buttons loses its last one instead.
    -- 2026.12.11.08 (Albert: one way to filter on every tab): drop-downs (filter = true) first,
    -- on the left; Set up and the tab's actions after them, on the right, Export / copy last.
    local own = Resolve(tab.footer) or {}
    for _, action in ipairs(own) do
        if action.filter and #footer < MAX_FOOTER_BUTTONS - 1 then footer[#footer + 1] = action end
    end
    local filters = #footer
    if offText then footer[#footer + 1] = SetUpButton(tab.id) end
    if picked > 0 then footer[#footer + 1] = Report.SelectionButton(tab, picked) end
    for _, action in ipairs(own) do
        if not action.filter and #footer < MAX_FOOTER_BUTTONS - 1 then footer[#footer + 1] = action end
    end
    if not tab.noExport then
        footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_EXPORT_COPY), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THIS_TAB_AS_COMMA_SEPARATED),
            fn = function() self:ShowExport(self:GetExportLines(tab)) end }
    end
    -- 1.34.20: the row always fits the window. When the buttons' widths add up to more than the
    -- window has room for, each button shrinks to its label (plus padding), and if that's still
    -- too wide, all of them shrink evenly (Albert: Export / copy ran past the edge on the Raffle tab).
    -- 1.34.50 (Albert: "Rehearse draw sho"): a button is never narrower than its text plus
    -- 14 pixels of room on each side, whatever width the tab asked for.
    local widths, snugs, total = {}, {}, 0
    for i, action in ipairs(footer) do
        local button = self.footerButtons[i]
        -- 2026.12.09.08: action.main draws it as a main (light violet) button, e.g. Anniversaries.
        GT.Theme.SkinButton(button, action.main and "main" or nil)
        button:SetText(Report.FooterText(action))
        local label = button:GetLabelControl()
        snugs[i] = math.max(80, label and (label:GetTextWidth() + 28) or 0)
        widths[i] = math.max(action.width or 180, snugs[i])
        total = total + widths[i]
    end
    local room = self.control:GetWidth() - 32 - FOOTER_GAP * math.max(0, #footer - 1)
    if room > 0 and total > room then
        total = 0
        for i in ipairs(footer) do
            widths[i] = snugs[i]
            total = total + widths[i]
        end
        if total > room then
            for i in ipairs(widths) do widths[i] = math.floor(widths[i] * room / total) end
        end
    end
    for i, button in ipairs(self.footerButtons) do
        local action = footer[i]
        -- A tab with drop-downs puts its actions on the right; one without keeps them in a row
        -- from the left, as before.
        button:ClearAnchors()
        if i == 1 then
            button:SetAnchor(LEFT, FurysGuildToolset_ReportFooter, LEFT, 0, 0)
        elseif filters == 0 or i <= filters or not action then
            button:SetAnchor(LEFT, self.footerButtons[i - 1], RIGHT, FOOTER_GAP, 0)
        elseif i == #footer then
            button:SetAnchor(RIGHT, FurysGuildToolset_ReportFooter, RIGHT, 0, 0)
        end
        if action then
            button:SetText(Report.FooterText(action))
            button:SetWidth(widths[i])
            button:SetHandler("OnClicked", function(control) action.fn(control) end)
            Report.SetTip(button, action.tip)
            button:SetHidden(false)
        else
            button:SetHidden(true)
        end
        Glow(button, action and action.glow)
    end
    if filters > 0 then
        for i = #footer - 1, filters + 1, -1 do
            self.footerButtons[i]:SetAnchor(RIGHT, self.footerButtons[i + 1], LEFT, -FOOTER_GAP, 0)
        end
    end
end

-- 2026.12.11.09: the "3 selected" button, shown while rows are picked. Its menu holds what the
-- tab can do to all of them at once (tab.GetBulkItems(list), list = each picked row's sel) and
-- Clear selection. Every bulk action asks first.
function Report.SelectionButton(tab, count)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SELECTED), count), menu = true, main = true,
        tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_YOU_CAN_DO_TO_EVERY),
        fn = function(button)
            local list = {}
            for _, key in ipairs(tab.selection:List()) do
                if tab.selInfo[key] ~= nil then list[#list + 1] = tab.selInfo[key] end
            end
            ClearMenu()
            for _, item in ipairs(tab.GetBulkItems and tab.GetBulkItems(list) or {}) do
                if item.divider then AddCustomMenuItem("-") end
                if item.submenu then
                    AddCustomSubMenuItem(item.label, item.submenu)
                else
                    AddCustomMenuItem(item.label, function() item.fn(list) end)
                end
            end
            AddCustomMenuItem("-")
            AddCustomMenuItem(GetString(SI_FURYSGUILDTOOLSET_CLEAR_SELECTION), function() Report:ClearSelection(tab) end)
            ShowMenu(button)
        end }
end

function Report:ClearSelection(tab)
    tab = tab or self:GetTab(self.currentTab)
    if tab and tab.selection then
        tab.selection:Clear()
        tab.selInfo = {}
    end
    self:RefreshIfShown()
end

-- Runs a roster action on several people, one at a time (2026.12.11.09). each(entry) does one
-- and returns true when it was done; the tab is told how many at the end. 1.5 s apart, so the
-- game's limit on roster changes is respected.
Report.BULK_GAP_MS = 1500
function Report:RunBulk(tab, what, list, each)
    if self.bulkJob and not self.bulkJob.finished then
        GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WORKING_ON_THE_LAST_BATCH))
        return
    end
    if #list == 0 then return end
    local done = 0
    local job
    job = GT.Theme.Paced(list, function(entry, index, count)
        if each(entry) then done = done + 1 end
        if count > 3 and index < count and index % 5 == 0 then GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_OF), what, index, count) end
    end, Report.BULK_GAP_MS, function(count)
        job.finished = true
        GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_OF_DONE_2), what, done, count)
        Report:ClearSelection(tab)
    end)
    self.bulkJob = job
end

-- "@a, @b, @c and 4 more" for a confirm window.
function Report.NameList(list, most)
    most = most or 12
    local names = {}
    for i, entry in ipairs(list) do
        if i > most then break end
        names[#names + 1] = entry.name
    end
    local text = table.concat(names, ", ")
    if #list > most then text = string.format(GetString(SI_FURYSGUILDTOOLSET_NAMES_AND_N_MORE), text, #list - most) end
    return text
end

-- Copy names: one per line, for every tab with picked rows.
function Report.CopyNamesItem(list)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_COPY_NAMES), #list), fn = function()
        local names = {}
        for _, entry in ipairs(list) do names[#names + 1] = entry.name end
        Report:ShowTextParts({ table.concat(names, "\n") }, GetString(SI_FURYSGUILDTOOLSET_NAMES), GetString(SI_FURYSGUILDTOOLSET_ONE_NAME_PER_LINE_PRESS_SELECT))
    end }
end

-- A footer button's text: drop-downs and menu buttons end in the arrow.
function Report.FooterText(action)
    if action.filter or action.menu then return action.label .. Report.ARROW end
    return action.label
end

-- 2026.12.11.04: the Bank hoppers tab is part of the Bad Guys tab (id "watchlist") now.
-- 2026.12.11.05: Auto is a History category and Member sales a Trader view now.
local TAB_ALIAS = { hoppers = "watchlist", auto = "log", sales = "trader" }

function Report:Show(tabId)
    if self.finishWarm then self.finishWarm() end   -- 2026.12.22.01: rows made ahead are handed back first
    if tabId == "auto" then
        GT.HistoryTab:ShowAuto()
    elseif tabId == "sales" then
        GT:GetModule("trader").sv.filter.view = "members"
    end
    tabId = TAB_ALIAS[tabId] or tabId
    if tabId and self:GetTab(tabId) then
        if tabId ~= self.currentTab and not self.control:IsHidden() then self:LeaveTab() end
        self.currentTab = tabId
        GT.sv.lastTab = tabId
    end
    if self.control:IsHidden() then
        self.resize:Fit()   -- 1.34.58: the UI scale may have changed the screen size
        SCENE_MANAGER:ShowTopLevel(self.control)
    end
    self:Refresh()
    -- 1.34.82: a new install's first open shows the Start here walkthrough on top, once.
    if GT.sv.walkthroughPending then GT:GetModule("setup"):ShowWalkthrough() end
end

function Report:Hide()
    SCENE_MANAGER:HideTopLevel(self.control)
    GT.Theme.HideTip()
end

function Report:Toggle()
    if self.control:IsHidden() then self:Show() else self:Hide() end
end

-- Asked for by events (history, roster, bank, mail...). A catch-up or a rescan can ask
-- hundreds of times in a row, so the requests are collected and the window is redrawn once,
-- a moment later (1.27.0). Your own clicks call Report:Refresh, which redraws at once.
-- 1.34.53 (Albert: "when I right click the menu choices disappear too quickly"): a redraw
-- closes an open right-click menu, and on the Events tab the group and guild status events ask
-- for one all the time. While a menu is open the redraw now waits, and is done once when the
-- menu closes.
local MENU_WAIT_MS = 250

function Report:RedrawWhenMenuCloses()
    -- Nothing to do if a click redrew the window in the meantime.
    if not self.refreshPending then return end
    if not ZO_Menu:IsHidden() then
        zo_callLater(function() self:RedrawWhenMenuCloses() end, MENU_WAIT_MS)
        return
    end
    self.refreshPending = false
    self:Refresh()
end

local function TabTitle(tab)
    -- 1.27.0: a tab whose feature is turned off has a dimmed title.
    local title = Resolve(tab.title)
    if tab.GetOffText and tab.GetOffText() then title = "|c" .. GT.Theme.HEX.MUTED .. title .. "|r" end
    return title
end

-- Writes the tab buttons: every title (all), or only the title of the tab that is open.
function Report:SetTabTitles(all)
    for i, tab in ipairs(self.tabs) do
        local button = self.tabButtons[i]
        if button then
            if all or tab.id == self.currentTab then button:SetText(TabTitle(tab)) end
            GT.Theme.TabActive(button, tab.id == self.currentTab)
        end
    end
end

function Report:RefreshIfShown()
    if not self.control or self.control:IsHidden() then return end
    if self.refreshPending then return end
    self.refreshPending = true
    zo_callLater(function() self:RedrawWhenMenuCloses() end, REFRESH_DELAY_MS)
end

-- The settings gear opens the settings of the tab you're on (1.31.0); tabs without settings
-- of their own open the main page.
function Report.OpenSettings()
    GT:GetModule("setup"):OpenSettingsForTab(Report.currentTab)
end

function Report.SettingsTip(control)
    Report.ShowTip(control, string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_SETTINGS_PAGE_FOR_THIS_TAB), GT:GetModule("setup"):SettingsPageForTab(Report.currentTab)))
end

function Report.OnSearchChanged(editBox)
    -- The X is always there; it's brighter while there's something to clear.
    FurysGuildToolset_ReportSearchClear:SetAlpha((editBox:GetText() or "") == "" and 0.5 or 1)
    local tab = Report:GetTab(Report.currentTab)
    if not tab or not tab.searchable then return end
    local text = editBox:GetText() or ""
    if text == (tab.searchText or "") then return end
    tab.searchText = text
    if tab.OnSearchChanged then tab.OnSearchChanged(text) end
    -- 1.27.0: search once you pause typing, not on every letter (the History log can hold
    -- thousands of events). Emptying the box shows everything again at once.
    EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMER)
    if text == "" then
        Report:Refresh()
        return
    end
    EVENT_MANAGER:RegisterForUpdate(SEARCH_TIMER, SEARCH_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(SEARCH_TIMER)
        Report:Refresh()
    end)
end

-- The X in the search box: empties it (the list updates through OnSearchChanged).
function Report.ClearSearch()
    Report.searchBox:SetText("")
    Report.searchBox:LoseFocus()
    Report.HideTip()
end

-- Export ---------------------------------------------------------------------
-- The game's edit boxes hold a limited amount of text, so big exports are split into
-- parts on line boundaries. Each part keeps the header line so it pastes on its own.

-- Removes color codes and icons and turns item/guild links into their plain names.
-- 2026.12.21.15: icons (|t...|t) are taken out too; the copy box showed their raw codes.
local function PlainText(text)
    text = tostring(text or "")
    text = text:gsub("|H[^|]*|h(.-)|h", "%1")
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t[^|]*|t", "")
    text = text:gsub("[\r\n\t]+", " ")
    return zo_strtrim(text)
end

-- 2026.12.21.15: one row's cells as tab-separated columns (shown with " | " in the box, copied
-- with tabs). A cell that held only an icon is left out, so no empty column is made for it.
local function PlainCells(cells)
    local out = {}
    for _, cell in ipairs(cells) do
        local text = PlainText(cell)
        if text ~= "" or tostring(cell) == "" then out[#out + 1] = text end
    end
    return table.concat(out, "\t")
end

-- 2026.12.11.08 (Albert: a search box on every list tab): for tabs with searchable = "rows",
-- keeps the rows whose text or cells hold what was typed. Headings drop out while searching.
function Report.SearchRows(rows, text)
    return GT.Theme.SearchRows(rows, text)   -- 2026.12.11.09: LibFury does the search
end

-- Exactly what the current tab shows: its name, the summary line, then one line per row.
function Report:GetVisibleLines(tab)
    local lines = { PlainText(Resolve(tab.title)) .. " - " .. os.date("%Y-%m-%d %H:%M") }
    -- 2026.12.13.26: a tab can leave its click hint out of the copy (History's "to review" line).
    local getSummary = tab.GetExportSummary or tab.GetSummary
    local summary = getSummary and PlainText(getSummary()) or ""
    if summary ~= "" then lines[#lines + 1] = summary end
    local rows = tab.GetRows() or {}
    if #rows == 0 then lines[#lines + 1] = GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_REVIEW) end
    for _, row in ipairs(rows) do lines[#lines + 1] = row.text and PlainText(row.text) or PlainCells(row.cells or {}) end
    return lines
end

-- Tabs with GetExportLines export tab-separated columns (shown as CSV by ShowExport) (they list the same rows the tab shows);
-- the rest export the visible row text.
function Report:GetExportLines(tab)
    -- 1.34.79: while Stealth mode hides gold, Export / copy gives what the tab shows (gold as •••),
    -- not the tab's own export with the plain numbers
    if tab.GetExportLines and not LibFury:HidesGold() then return tab.GetExportLines() end
    return self:GetVisibleLines(tab)
end

-- The game's edit box drops tab characters, so exports are shown as CSV: commas between
-- columns, and a field that holds a comma or a quote is wrapped in quotes ("" for a quote).
-- Tabs build their lines tab-separated; this turns each one into a CSV line.
-- 1.34.54 (Albert picked this): the copied text has tabs between the columns, so Excel and Google
-- Sheets split it into columns by themselves. The game's text box does not draw a tab at all, so
-- the box you see shows " | " there instead, and the text with the real tabs sits in a second,
-- unseen text box. Select all selects that one for Ctrl+C; the text you see turns violet while
-- it holds the selection.
local SEP_SHOWN = " | "
local function ShownLine(line)
    return (tostring(line):gsub("\t", SEP_SHOWN))
end

local copyBox
local function CopyBox(name, win, shown, maxChars)
    if copyBox then return copyBox end
    local T = GT.Theme
    copyBox = WINDOW_MANAGER:CreateControl(name, win, CT_EDITBOX)
    copyBox:SetFont(GT.Theme.Font(LibFury.FONT_18))
    copyBox:SetDimensions(1, 1)
    copyBox:SetAlpha(0)
    copyBox:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    copyBox:SetMultiLine(true)
    copyBox:SetNewLineEnabled(true)
    copyBox:SetMaxInputChars(maxChars)
    copyBox:SetHandler("OnFocusGained", function() T.Paint(shown, T.VIOLET) end)
    copyBox:SetHandler("OnFocusLost", function() T.Paint(shown, T.TEXT) end)
    copyBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    return copyBox
end

function Report:ShowExport(tabLines)
    -- Two texts for each part: the one shown (" | " between columns) and the one copied (tabs).
    local shownHeader, copyHeader = ShownLine(tabLines[1] or ""), tabLines[1] or ""
    local parts, copyParts = {}, {}
    local shown, copy, size = { shownHeader }, { copyHeader }, #shownHeader
    for i = 2, #tabLines do
        local line = ShownLine(tabLines[i])
        if size + #line + 1 > EXPORT_PART_CHARS and #shown > 1 then
            parts[#parts + 1] = table.concat(shown, "\n")
            copyParts[#copyParts + 1] = table.concat(copy, "\n")
            shown, copy, size = { shownHeader }, { copyHeader }, #shownHeader
        end
        shown[#shown + 1] = line
        copy[#copy + 1] = tabLines[i]
        size = size + #line + 1
    end
    parts[#parts + 1] = table.concat(shown, "\n")
    copyParts[#copyParts + 1] = table.concat(copy, "\n")
    self.exportParts = parts
    -- Kept with the parts they belong to: other copy windows set exportParts alone.
    self.exportCopy = { parts = parts, copy = copyParts }
    self.exportIndex = 1
    self.exportTitle = nil
    self.exportTitles = nil
    self.exportHint = nil
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
end

-- 2026.12.07.01: a copy window for text made elsewhere (the Bank report), already cut into parts.
-- Each part is shown with " | " where its text has tabs, and copied with the tabs.
function Report:ShowTextParts(copyParts, title, hint)
    local parts = {}
    for i, text in ipairs(copyParts) do parts[i] = ShownLine(text) end
    self.exportParts = parts
    self.exportCopy = { parts = parts, copy = copyParts }
    self.exportIndex = 1
    self.exportTitle = title
    self.exportTitles = nil
    self.exportHint = hint
    GT.Util.ShowOnTop(FurysGuildToolset_Export)
    self:ShowExportPart(0)
end

function Report:ShowExportPart(delta)
    local parts = self.exportParts or { "" }
    self.exportIndex = zo_clamp((self.exportIndex or 1) + delta, 1, #parts)
    FurysGuildToolset_ExportTextBox:SetText(GT.Theme.Scrub(parts[self.exportIndex]))
    -- 1.25.4: a title per part when exportTitles is set (the Events sheet examples).
    FurysGuildToolset_ExportTitle:SetText(self.exportTitles and self.exportTitles[self.exportIndex] or self.exportTitle or GetString(SI_FURYSGUILDTOOLSET_EXPORT))
    FurysGuildToolset_ExportHint:SetText(self.exportHint or EXPORT_HINT)
    FurysGuildToolset_ExportPart:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_PART_OF), self.exportIndex, #parts))
    FurysGuildToolset_ExportPrev:SetHidden(#parts <= 1)
    FurysGuildToolset_ExportNext:SetHidden(#parts <= 1)
    FurysGuildToolset_ExportPart:SetHidden(#parts <= 1)
end

-- Addons can't write to the clipboard, so select the text and let the player press Ctrl+C.
function Report:CopyExport()
    local box = FurysGuildToolset_ExportTextBox
    local index = self.exportIndex or 1
    local kept = self.exportCopy
    if kept and kept.parts == self.exportParts and kept.copy[index] then
        box = CopyBox("FurysGuildToolset_ExportCopyBox", FurysGuildToolset_Export, FurysGuildToolset_ExportTextBox, EXPORT_PART_CHARS + 2000)
        box:SetText(GT.Theme.Scrub(kept.copy[index]))
    end
    box:TakeFocus()
    box:SelectAll()
    GT.Util.Print(GetString(SI_FURYSGUILDTOOLSET_PART_IS_SELECTED_PRESS_CTRL_C), self.exportIndex or 1)
end

function Report:HideExport()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_Export)
end
