-- Bank report (2026.12.07.01, Albert): everything one member did at one guild bank, for the
-- fallout after a guild bank robbery. Right-click a member in any tab > Bank report, or
-- /gt report @name. One window: when they joined (and who invited them), when they left or were
-- kicked, totals (items taken and put back, gold, deposits, the time span), every event or the
-- items added up, and two copies: Copy report (tabs, local time and UTC, plain numbers) for a ZOS
-- ticket, other guild leaders or a spreadsheet, and Copy for Discord (items added up, Discord
-- time codes, parts under Discord's 2,000 characters).
--
-- It reads the History log, or LibHistoire when the log is turned off. Nothing is built or
-- registered until the first report opens, and nothing runs while the window is closed. Your own
-- account name is never written into the copied text.

local GT = FurysGuildToolset
local U = GT.Util

local BR = {}
GT.BankReport = BR

local NAME = "FurysGuildToolset_BankReport"
local W, H = 1280, 770
local PAD = 22
local ROWS, ROW_H = 14, 26
local LIST_TOP = 300
local DISCORD_MAX = 1900      -- Discord allows 2,000 characters in one message; leave room

local ITEM_TYPES = { item_out = true, item_in = true }
local BANK_TYPES = { item_out = true, item_in = true, gold_out = true, gold_in = true }

local WHAT = {
    item_out = "Item taken", item_in = "Item deposited", gold_out = "Gold taken", gold_in = "Gold deposited",
    join = "Joined", app_ok = "Application accepted", invite = "Invited", leave = "Left", kick = "Kicked",
    promote = "Promoted", demote = "Demoted", bl_add = "Blacklisted", bl_remove = "Off the blacklist",
}

local COVERS = {
    { id = "joined", label = "Since they joined" },
    { id = "7", label = "Last 7 days", days = 7 },
    { id = "30", label = "Last 30 days", days = 30 },
    { id = "90", label = "Last 90 days", days = 90 },
    { id = "all", label = "Everything there is" },
    { id = "custom", label = "Pick dates..." },
}

local function T() return GT.Theme end

local function Lower(name) return zo_strlower(name or "") end

local function ItemName(link)
    if not link or link == "" then return "?" end
    local name = GetItemLinkName(link)
    if not name or name == "" then return link end
    return zo_strformat("<<t:1>>", name)
end

local function Clean(value)
    return (tostring(value or ""):gsub("[\t\n]", " "))
end

local function Num(n) return ZO_CommaDelimitNumber(n or 0) end

-- Seconds your clock is ahead of UTC at ts (summer time included).
local function UtcOffset(ts)
    local here = os.date("*t", ts)
    local utc = os.date("!*t", ts)
    utc.isdst = here.isdst
    return os.time(here) - os.time(utc)
end

local function ZoneText(ts)
    local off = UtcOffset(ts)
    if off == 0 then return "UTC" end
    local sign = off > 0 and "+" or "-"
    off = math.abs(off)
    local h, m = math.floor(off / 3600), math.floor((off % 3600) / 60)
    if m > 0 then return string.format("UTC%s%d:%02d", sign, h, m) end
    return string.format("UTC%s%d", sign, h)
end

local function LocalStamp(ts) return os.date("%Y-%m-%d %H:%M", ts) end
local function UtcStamp(ts) return os.date("!%Y-%m-%d %H:%M", ts) end

local function Span(seconds)
    seconds = math.max(0, seconds or 0)
    local d = math.floor(seconds / 86400)
    local h = math.floor((seconds % 86400) / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if d > 0 then return string.format("%d d %d h", d, h) end
    if h > 0 then return string.format("%d h %d min", h, m) end
    return string.format("%d min", m)
end

------------------------------------------------------------------------------
-- Reading the member's events
------------------------------------------------------------------------------

local function IsTheirs(e, name)
    if BANK_TYPES[e.t] or e.t == "join" or e.t == "leave" then return Lower(e.who) == name end
    if e.t == "app_ok" or e.t == "invite" or e.t == "kick" or e.t == "promote" or e.t == "demote"
        or e.t == "bl_add" or e.t == "bl_remove" then
        return Lower(e.target) == name
    end
    return false
end

local function SortEvents(list)
    table.sort(list, function(a, b)
        if a.ts ~= b.ts then return a.ts < b.ts end
        return (a.id or 0) < (b.id or 0)
    end)
end

-- The guilds a name has events in (from a list of entries), newest bank event first.
local function GuildsOf(entries, name)
    local last, any = {}, {}
    for _, e in ipairs(entries) do
        if IsTheirs(e, name) then
            any[e.g] = math.max(any[e.g] or 0, e.ts)
            if BANK_TYPES[e.t] then last[e.g] = math.max(last[e.g] or 0, e.ts) end
        end
    end
    local list = {}
    for g in pairs(any) do list[#list + 1] = g end
    table.sort(list, function(a, b)
        local la, lb = last[a] or 0, last[b] or 0
        if la ~= lb then return la > lb end
        return any[a] > any[b]
    end)
    return list
end

local function LogModule() return GT:GetModule("log") end

local function LogOn()
    local log = LogModule()
    return log and log.sv and log.sv.enabled
end

-- Reads one guild's roster, bank item and bank gold history from LibHistoire (the History log is
-- off). Rows come in as LibHistoire hands them over; done() runs once all three are read.
function BR:ReadLibHistoire(guildId, done)
    local key = tostring(guildId)
    local cache = self.lhCache and self.lhCache[key]
    if cache and (cache.loading or GetTimeStamp() - cache.at < 120) then
        if not cache.loading then done() end
        return
    end
    self.lhCache = self.lhCache or {}
    cache = { loading = true, at = GetTimeStamp(), list = {}, notes = {} }
    self.lhCache[key] = cache
    if not LibHistoire:IsReady() then
        cache.loading, cache.notes[1], cache.at = false, "LibHistoire is still starting: try again in a moment.", 0
        done()
        return
    end
    local categories = { GUILD_HISTORY_EVENT_CATEGORY_ROSTER, GUILD_HISTORY_EVENT_CATEGORY_BANKED_ITEM,
                         GUILD_HISTORY_EVENT_CATEGORY_BANKED_CURRENCY }
    local left = #categories
    local function OneDone()
        left = left - 1
        if left == 0 then
            cache.loading, cache.at = false, GetTimeStamp()
            done()
        end
    end
    for _, category in ipairs(categories) do
        local processor = LibHistoire:CreateGuildHistoryProcessor(guildId, category, GT.name)
        if not processor then
            cache.notes[#cache.notes + 1] = "LibHistoire has nothing saved for this guild yet."
            OneDone()
        else
            local started = processor:StartIteratingTimeRange(0, GetTimeStamp() + 1, function(event)
                local e = GT.EventLog.ToEntry(guildId, category, GT.History.CopyEventInfo(event))
                if e then cache.list[#cache.list + 1] = e end
            end, function() OneDone() end)
            if not started then
                cache.notes[#cache.notes + 1] = "LibHistoire is busy: close and open the report again."
                OneDone()
            end
        end
    end
end

-- Every entry the report can use: the History log's, or what LibHistoire read for this guild.
function BR:Entries(guildId)
    if LogOn() then return LogModule().entries or {} end
    local cache = self.lhCache and self.lhCache[tostring(guildId)]
    return cache and cache.list or {}
end

-- Put back: each withdrawal matched with later deposits of the same item by the same member
-- within the guild's put back time (History log setting), oldest withdrawal first. The same
-- rule as the History tab and Bank alerts.
local function Returns(list, guildId)
    local log = LogModule()
    local hours = (log and log.sv) and GT:GuildSettings(log, guildId).returnHours or 72
    local groups = {}
    for _, e in ipairs(list) do
        if ITEM_TYPES[e.t] and e.link then
            local key = U.ItemKey(e.link)
            groups[key] = groups[key] or {}
            table.insert(groups[key], e)
        end
    end
    local byEntry = {}
    for _, group in pairs(groups) do
        table.sort(group, function(a, b)
            if a.ts ~= b.ts then return a.ts < b.ts end
            if a.t ~= b.t then return a.t == "item_out" end
            return (a.id or 0) < (b.id or 0)
        end)
        local open = {}
        for _, e in ipairs(group) do
            if e.t == "item_out" then
                local r = { taken = e.qty or 1, returned = 0 }
                byEntry[e] = r
                open[#open + 1] = { ts = e.ts, r = r }
            else
                local left = e.qty or 1
                for _, o in ipairs(open) do
                    if left == 0 then break end
                    local need = o.r.taken - o.r.returned
                    if need > 0 and e.ts - o.ts <= hours * 3600 then
                        local give = math.min(need, left)
                        o.r.returned = o.r.returned + give
                        left = left - give
                    end
                end
            end
        end
    end
    return byEntry
end

-- Works out everything the window and the copies show.
function BR:Build()
    local name, guildId = self.name, self.guildId
    local key = Lower(name)
    local mine, oldest = {}, nil
    for _, e in ipairs(self:Entries(guildId)) do
        if e.g == guildId then
            if not oldest or e.ts < oldest then oldest = e.ts end
            if IsTheirs(e, key) then mine[#mine + 1] = e end
        end
    end
    SortEvents(mine)

    local r = { name = name, guildId = guildId, guild = U.GuildName(guildId), oldest = oldest, all = mine }
    -- The last join; who invited them (the last invite before it); the last leave or kick after it.
    for _, e in ipairs(mine) do
        if e.t == "join" or e.t == "app_ok" then r.join = e end
    end
    for _, e in ipairs(mine) do
        if e.t == "invite" and (not r.join or e.ts <= r.join.ts) then r.invite = e end
        if (e.t == "leave" or e.t == "kick") and (not r.join or e.ts >= r.join.ts) then r.left = e end
        if (e.t == "promote" or e.t == "demote") and e.rank then r.rankSeen = e.rank end
    end
    if U.IsPlayerInGuild(guildId) and U.IsMember(guildId, name) then
        r.member = true
        r.rank = GetFinalGuildRankName(guildId, U.GetMemberRank(guildId, name))
    else
        r.rank = r.rankSeen
    end

    -- The period the report covers.
    local now = GetTimeStamp()
    local covers = self.covers
    local from, to = 0, now + 1
    if covers == "joined" then
        if r.join then from = r.join.ts else covers = "all" end
    elseif covers == "custom" then
        from, to = self.from or (now - 7 * 86400), self.to or now
    else
        for _, c in ipairs(COVERS) do
            if c.id == covers and c.days then from = now - c.days * 86400 end
        end
    end
    r.covers, r.from, r.to = covers, from, to
    if covers == "joined" then
        r.coversText = string.format("since they joined (%s to %s)", T().Date(from), T().Date(math.min(r.left and r.left.ts or now, now)))
    elseif covers == "all" then
        r.coversText = oldest and string.format("everything there is (from %s)", T().Date(oldest)) or "everything there is"
    elseif covers == "custom" then
        r.coversText = string.format("%s to %s", T().DateTime(from), T().DateTime(to))
    else
        for _, c in ipairs(COVERS) do if c.id == covers then r.coversText = zo_strlower(c.label) end end
    end

    -- Rows in the period, with put back worked out over all their item events.
    local back = Returns(mine, guildId)
    local rows = {}
    local s = { stacks = 0, items = 0, wholeBack = 0, partBack = 0, itemsBack = 0, goldOut = 0, goldOutCount = 0,
                inStacks = 0, inItems = 0, goldIn = 0 }
    for _, e in ipairs(mine) do
        if e.ts >= from and e.ts < to then
            rows[#rows + 1] = e
            if e.t == "item_out" then
                local b = back[e]
                s.stacks, s.items = s.stacks + 1, s.items + (e.qty or 1)
                if b and b.returned > 0 then
                    s.itemsBack = s.itemsBack + b.returned
                    if b.returned >= b.taken then s.wholeBack = s.wholeBack + 1 else s.partBack = s.partBack + 1 end
                end
            elseif e.t == "item_in" then
                s.inStacks, s.inItems = s.inStacks + 1, s.inItems + (e.qty or 1)
            elseif e.t == "gold_out" then
                s.goldOut, s.goldOutCount = s.goldOut + (e.amount or 0), s.goldOutCount + 1
            elseif e.t == "gold_in" then
                s.goldIn = s.goldIn + (e.amount or 0)
            end
            if e.t == "item_out" or e.t == "gold_out" then
                s.first = s.first or e.ts
                s.last = e.ts
            end
        end
    end
    r.rows, r.sums, r.back = rows, s, back

    -- By item: what they took, added up by item, most first. Gold on top.
    local byItem, order = {}, {}
    for _, e in ipairs(rows) do
        if e.t == "item_out" then
            local k = U.ItemKey(e.link or "")
            local it = byItem[k]
            if not it then
                it = { link = e.link, name = ItemName(e.link), stacks = 0, taken = 0, back = 0 }
                byItem[k] = it
                order[#order + 1] = it
            end
            local b = back[e]
            it.stacks, it.taken = it.stacks + 1, it.taken + (e.qty or 1)
            it.back = it.back + (b and b.returned or 0)
        end
    end
    table.sort(order, function(a, b)
        if a.taken ~= b.taken then return a.taken > b.taken end
        return a.name < b.name
    end)
    r.items = order
    return r
end

-- "not put back", "put back whole" or "put back 3 of 20" for a withdrawal.
local function BackText(r, e)
    local b = r.back[e]
    if not b or b.returned == 0 then return "not put back", "no" end
    if b.returned >= b.taken then return "put back whole", "yes" end
    return string.format("put back %d of %d", b.returned, b.taken), string.format("%d of %d", b.returned, b.taken)
end

-- What a row is about: the item, the gold, or the other person (invited by, kicked by).
local function Detail(e)
    if ITEM_TYPES[e.t] then return ItemName(e.link) end
    if e.t == "gold_out" or e.t == "gold_in" then return "Gold" end
    if e.t == "invite" then return "by " .. (e.who ~= "" and e.who or "?") end
    if e.t == "app_ok" or e.t == "kick" or e.t == "bl_add" or e.t == "bl_remove" then
        return "by " .. ((e.who and e.who ~= "") and e.who or "?")
    end
    if e.t == "promote" or e.t == "demote" then
        return string.format("to %s by %s", e.rank or "?", (e.who and e.who ~= "") and e.who or "?")
    end
    return ""
end

local function Count(e)
    if ITEM_TYPES[e.t] then return e.qty or 1 end
    if e.t == "gold_out" or e.t == "gold_in" then return e.amount or 0 end
    return nil
end

------------------------------------------------------------------------------
-- Copy texts
------------------------------------------------------------------------------

local function JoinText(r, stamp)
    if not r.join then
        return r.oldest and ("not in the history there is (it goes back to " .. stamp(r.oldest) .. ")") or "not in the history there is"
    end
    local how = ""
    if r.join.t == "app_ok" and r.join.who ~= "" then how = ", application accepted by " .. r.join.who
    elseif r.invite and r.invite.who ~= "" then how = ", invited by " .. r.invite.who end
    return stamp(r.join.ts) .. how
end

local function LeftText(r, stamp)
    if not r.left then return r.member and "still a member" or "not in the history there is" end
    if r.left.t == "kick" then return stamp(r.left.ts) .. ", kicked by " .. ((r.left.who ~= "") and r.left.who or "?") end
    return stamp(r.left.ts) .. ", left on their own"
end

-- Copy report: tab-separated lines (the export window shows " | " between the columns).
function BR:ReportLines(r)
    local zone = ZoneText(GetTimeStamp())
    local function Both(ts) return LocalStamp(ts) .. " " .. zone .. " (" .. UtcStamp(ts) .. " UTC)" end
    local s = r.sums
    local lines = {
        "Guild bank report\t" .. Clean(r.name) .. "\t" .. Clean(r.guild),
        "Guild\t" .. Clean(r.guild),
        "Member\t" .. Clean(r.name) .. (r.rank and ("\trank: " .. Clean(r.rank)) or ""),
        "Joined\t" .. Clean(JoinText(r, Both)),
        "Left\t" .. Clean(LeftText(r, Both)),
        "Covers\t" .. Clean(LocalStamp(r.from > 0 and r.from or (r.oldest or 0))) .. " to " .. Clean(LocalStamp(math.min(r.to, GetTimeStamp()))) .. " " .. zone,
        string.format("Items taken\t%d stacks\t%d items\tput back whole: %d\tpartly: %d", s.stacks, s.items, s.wholeBack, s.partBack),
        string.format("Gold taken\t%d\t%d withdrawals", s.goldOut, s.goldOutCount),
        string.format("Deposited\t%d stacks\t%d items\t%d gold", s.inStacks, s.inItems, s.goldIn),
        "",
        string.format("Time (%s)\tTime (UTC)\tWhat\tItem or detail\tCount\tPut back", zone),
    }
    for _, e in ipairs(r.rows) do
        local _, short = "", ""
        if e.t == "item_out" then _, short = BackText(r, e) end
        local count = Count(e)
        lines[#lines + 1] = table.concat({ LocalStamp(e.ts), UtcStamp(e.ts), WHAT[e.t] or e.t, Clean(Detail(e)),
            count and tostring(count) or "", short }, "\t")
    end
    if #r.rows == 0 then lines[#lines + 1] = "Nothing in this period." end
    return lines
end

-- Copy for Discord: a few lines on top, then the items added up in a code block. Parts stay
-- under Discord's 2,000 characters; each part is a whole message.
function BR:DiscordParts(r)
    local s = r.sums
    local function Code(ts, style) return string.format("<t:%d:%s>", ts, style) end
    local head = { string.format("**Guild bank report: %s**", r.guild) }
    local who = "Member: " .. r.name
    local bits = {}
    if r.join then
        local by = ""
        if r.join.t == "app_ok" and r.join.who ~= "" then by = ", application accepted by " .. r.join.who
        elseif r.invite and r.invite.who ~= "" then by = ", invited by " .. r.invite.who end
        bits[#bits + 1] = "joined " .. Code(r.join.ts, "D") .. by
    end
    if r.left then
        bits[#bits + 1] = (r.left.t == "kick" and "kicked " or "left ") .. Code(r.left.ts, "f")
    end
    if #bits > 0 then who = who .. " (" .. table.concat(bits, "; ") .. ")" end
    head[#head + 1] = who
    if s.stacks > 0 or s.goldOut > 0 then
        local took = {}
        if s.stacks > 0 then took[#took + 1] = string.format("%d stacks (%s items)", s.stacks, Num(s.items)) end
        if s.goldOut > 0 then took[#took + 1] = Num(s.goldOut) .. " gold" end
        local when = ""
        if s.first and s.last then
            if s.last - s.first < 86400 then
                when = string.format(" between %s and %s on %s", Code(s.first, "t"), Code(s.last, "t"), Code(s.first, "D"))
            else
                when = string.format(" between %s and %s", Code(s.first, "f"), Code(s.last, "f"))
            end
        end
        local putBack = (s.wholeBack + s.partBack == 0) and "nothing"
            or string.format("%s of %s items", Num(s.itemsBack), Num(s.items))
        head[#head + 1] = "Took " .. table.concat(took, " and ") .. when .. ". Put back: " .. putBack .. "."
    else
        head[#head + 1] = "Took nothing from the bank in this period."
    end
    if s.inStacks > 0 or s.goldIn > 0 then
        head[#head + 1] = string.format("Deposited: %d stacks (%s items), %s gold.", s.inStacks, Num(s.inItems), Num(s.goldIn))
    end

    local rows = {}
    if s.goldOut > 0 then rows[#rows + 1] = "Gold\t" .. Num(s.goldOut) end
    for _, it in ipairs(r.items) do
        rows[#rows + 1] = Clean(it.name) .. "\t" .. Num(it.taken) .. (it.back > 0 and ("\t(" .. Num(it.back) .. " put back)") or "")
    end

    local parts = {}
    local first = table.concat(head, "\n")
    if #rows == 0 then return { first } end
    local cur, size = { first, "```", "Item\tCount" }, #first + 15
    for _, line in ipairs(rows) do
        if size + #line + 5 > DISCORD_MAX and #cur > 1 then
            cur[#cur + 1] = "```"
            parts[#parts + 1] = table.concat(cur, "\n")
            cur, size = { "```", "Item\tCount" }, 15
        end
        cur[#cur + 1] = line
        size = size + #line + 1
    end
    cur[#cur + 1] = "```"
    parts[#parts + 1] = table.concat(cur, "\n")
    return parts
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------

local function Label(name, parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T().FONT_BODY)
    label:SetColor((color or T().TEXT):UnpackRGBA())
    return label
end

local COLS = {
    events = { { "Time", 190 }, { "What", 190 }, { "Item or detail", 0 }, { "Count", 130, true }, { "Put back", 200 } },
    items  = { { "Item", 0 }, { "Stacks", 110, true }, { "Taken", 130, true }, { "Put back", 130, true }, { "Kept", 130, true } },
}

function BR:BuildWindow()
    local Th = T()
    local win = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    win:SetDimensions(W, H)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 8)
    Th.Window(win)
    SCENE_MANAGER:RegisterTopLevel(win, false)   -- 2026.12.07.05 (Albert): Esc closes it, like the other windows
    self.win, self.title = win, title

    local x = Th.Button("$(parent)X", win, "X", function() self:Close() end, "Closes the report.")
    x:SetDimensions(36, 28)
    x:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 10)

    local inner = W - 2 * PAD
    self.factsL = Label("$(parent)FactsL", win)
    self.factsL:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 62)
    self.factsL:SetWidth(inner / 2 - 10)
    self.factsR = Label("$(parent)FactsR", win)
    self.factsR:SetAnchor(TOPLEFT, win, TOPLEFT, PAD + inner / 2 + 10, 62)
    self.factsR:SetWidth(inner / 2 - 10)

    -- Four boxes: items taken, put back, gold taken, deposited.
    self.stats = {}
    local boxW = (inner - 3 * 12) / 4
    for i = 1, 4 do
        local left = PAD + (i - 1) * (boxW + 12)
        local edge = Th.Rect("$(parent)StatEdge" .. i, win, Th.EDGE, DL_BACKGROUND, 3)
        edge:SetAnchor(TOPLEFT, win, TOPLEFT, left, 150)
        edge:SetDimensions(boxW, 84)
        local fill = Th.Rect("$(parent)StatFill" .. i, win, Th.VOID, DL_BACKGROUND, 4)
        fill:SetAnchor(TOPLEFT, edge, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, edge, BOTTOMRIGHT, -1, -1)
        local a = Label("$(parent)StatA" .. i, win, Th.FONT_SMALL, Th.SUB)
        a:SetAnchor(TOPLEFT, edge, TOPLEFT, 12, 6)
        local b = Label("$(parent)StatB" .. i, win, Th.FONT_NUMBER, Th.TEXT)
        b:SetAnchor(TOPLEFT, a, BOTTOMLEFT, 0, 0)
        local c = Label("$(parent)StatC" .. i, win, Th.FONT_SMALL, Th.MUTED)
        c:SetAnchor(TOPLEFT, b, BOTTOMLEFT, 0, 0)
        self.stats[i] = { a = a, b = b, c = c }
    end

    self.span = Label("$(parent)Span", win, Th.FONT_BODY, Th.SUB)
    self.span:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, 244)
    self.span:SetWidth(inner)

    -- Column headers and rows.
    self.heads = {}
    for i = 1, 5 do
        local h = Label("$(parent)Head" .. i, win, Th.FONT_HEADER, Th.BLUE)
        self.heads[i] = h
    end
    local line = Th.Rect("$(parent)HeadLine", win, Th.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP - 2)
    line:SetDimensions(inner, 1)

    local list = WINDOW_MANAGER:CreateControl("$(parent)List", win, CT_CONTROL)
    list:SetAnchor(TOPLEFT, win, TOPLEFT, PAD, LIST_TOP)
    list:SetDimensions(inner, ROWS * ROW_H)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(-delta * 3) end)
    self.list = list
    self.rows = {}
    for i = 1, ROWS do
        local row = WINDOW_MANAGER:CreateControl("$(parent)Row" .. i, list, CT_CONTROL)
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_H)
        row:SetDimensions(inner - 14, ROW_H)
        row:SetMouseEnabled(true)
        if i % 2 == 0 then
            local stripe = Th.Rect("$(parent)Stripe", row, Th.STRIPE, DL_BACKGROUND, 1)
            stripe:SetAnchorFill(row)
        end
        local hl = Th.Rect("$(parent)Highlight", row, Th.HOVER, DL_BACKGROUND, 2)
        hl:SetAnchorFill(row)
        hl:SetHidden(true)
        row.cells = {}
        for c = 1, 5 do
            local cell = Label("$(parent)Cell" .. c, row, Th.FONT_BODY, Th.TEXT)
            cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            cell:SetMaxLineCount(1)
            cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            row.cells[c] = cell
        end
        row:SetHandler("OnMouseEnter", function(control)
            Th.RowHover(control, true)
            if control.tip then GT.Report.ShowTip(control, control.tip) end
        end)
        row:SetHandler("OnMouseExit", function(control)
            Th.RowHover(control, false)
            GT.Report.HideTip()
        end)
        row:SetHandler("OnMouseWheel", function(_, delta) self:Scroll(-delta * 3) end)
        self.rows[i] = row
    end
    local track = Th.Rect("$(parent)Track", list, Th.STRIPE, DL_BACKGROUND, 1)
    track:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    track:SetDimensions(6, ROWS * ROW_H)
    local thumb = Th.Rect("$(parent)Thumb", list, Th.EDGE, DL_CONTROLS, 2)
    thumb:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    thumb:SetWidth(6)
    self.track, self.thumb = track, thumb

    self.status = Label("$(parent)Status", win, Th.FONT_SMALL, Th.MUTED)
    self.status:SetAnchor(TOPLEFT, list, BOTTOMLEFT, 0, 8)
    self.status:SetWidth(inner)

    -- Footer buttons.
    local function Btn(key, text, onClick, tip, width)
        local b = Th.Button("$(parent)" .. key, win, text, onClick, tip)
        b:SetWidth(width or 170)
        self[key] = b
        return b
    end
    local covers = Btn("CoversBtn", "Covers", function(c) self:CoversMenu(c) end, "What period the report covers. It starts with \"since they joined\".", 210)
    covers:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, PAD, -16)
    local view = Btn("ViewBtn", "View", function(c) self:ViewMenu(c) end, "Every event one by one, or the items they took added up by item.", 170)
    view:SetAnchor(LEFT, covers, RIGHT, 10, 0)
    local guild = Btn("GuildBtn", "Guild", function(c) self:GuildMenu(c) end, "They have history in more than one of your guilds: pick which one this report is about.", 170)
    guild:SetAnchor(LEFT, view, RIGHT, 10, 0)
    local close = Btn("CloseBtn", "Close", function() self:Close() end, "Closes the report.", 100)
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -PAD, -16)
    local remove = Btn("RemoveBtn", "Kick or blacklist...", function(c) self:RemoveMenu(c) end,
        "Kick them, or add them to this guild's blacklist. A window asks first; nothing happens from this button alone.", 190)
    remove:SetAnchor(RIGHT, close, LEFT, -10, 0)
    local discord = Btn("DiscordBtn", "Copy for Discord", function() self:CopyDiscord() end,
        "A short post for Discord: the items added up, and times as Discord time codes, so every reader sees their own time. Under Discord's 2,000 characters; a longer one comes in parts.", 180)
    discord:SetAnchor(RIGHT, remove, LEFT, -10, 0)
    local copy = Btn("CopyBtn", "Copy report", function() self:CopyReport() end,
        "The whole report as text for a ZOS ticket, another guild leader or a spreadsheet: every event with your time and UTC, columns split by tabs.", 150)
    copy:SetAnchor(RIGHT, discord, LEFT, -10, 0)
end

function BR:Close()
    if self.win and not self.win:IsHidden() then SCENE_MANAGER:HideTopLevel(self.win) end
    GT.Report.HideTip()
end

function BR:Scroll(delta)
    local total = self.data and #self:ListRows() or 0
    self.offset = zo_clamp((self.offset or 0) + delta, 0, math.max(0, total - ROWS))
    self:DrawRows()
end

function BR:ListRows()
    if self.view == "items" then return self.data.items end
    return self.data.rows
end

local function Colored(color, text) return color:Colorize(text) end

function BR:DrawHeads()
    local cols = COLS[self.view] or COLS.events
    local inner = W - 2 * PAD - 14
    local fixed = 0
    for _, c in ipairs(cols) do fixed = fixed + c[2] end
    local x = 0
    self.colX = {}
    for i, c in ipairs(cols) do
        local width = c[2] > 0 and c[2] or (inner - fixed)
        self.colX[i] = { x = x, w = width, right = c[3] }
        local h = self.heads[i]
        h:ClearAnchors()
        h:SetAnchor(BOTTOMLEFT, self.win, TOPLEFT, PAD + x + (c[3] and 0 or 6), LIST_TOP - 4)
        h:SetDimensions(width - 12, 24)
        h:SetHorizontalAlignment(c[3] and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        local text = c[1]
        if i == 1 and self.view ~= "items" then text = "Time (" .. ZoneText(GetTimeStamp()) .. ")" end
        h:SetText(text)
        h:SetHidden(false)
        x = x + width
    end
    for i = #cols + 1, 5 do self.heads[i]:SetHidden(true) end
    for _, row in ipairs(self.rows) do
        for i, cell in ipairs(row.cells) do
            local col = self.colX[i]
            cell:ClearAnchors()
            if col then
                cell:SetAnchor(TOPLEFT, row, TOPLEFT, col.x + (col.right and 0 or 6), 0)
                cell:SetDimensions(col.w - 12, ROW_H)
                cell:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
                cell:SetHidden(false)
            else
                cell:SetHidden(true)
            end
        end
    end
end

function BR:DrawRows()
    local Th = T()
    local r = self.data
    local list = self:ListRows()
    local total = #list
    self.offset = zo_clamp(self.offset or 0, 0, math.max(0, total - ROWS))
    for i, row in ipairs(self.rows) do
        local item = list[self.offset + i]
        row:SetHidden(item == nil)
        row.tip = nil
        if item then
            local c = row.cells
            if self.view == "items" then
                c[1]:SetText(item.name)
                c[2]:SetText(Num(item.stacks))
                c[3]:SetText(Num(item.taken))
                c[4]:SetText(Num(item.back))
                c[5]:SetText(Num(item.taken - item.back))
                for k = 1, 5 do c[k]:SetColor(Th.TEXT:UnpackRGBA()) end
                c[1]:SetColor(Th.ORANGE:UnpackRGBA())
                row.tip = string.format("%s\nTaken: %s in %d stacks\nPut back: %s\nKept: %s", item.name, Num(item.taken), item.stacks,
                    Num(item.back), Num(item.taken - item.back))
            else
                local e = item
                local what = WHAT[e.t] or e.t
                local count = Count(e)
                c[1]:SetText(Th.DateTime(e.ts))
                c[2]:SetText(what)
                c[3]:SetText(Detail(e))
                c[4]:SetText(count and ((e.t == "gold_out" or e.t == "gold_in") and (Num(count) .. "g") or Num(count)) or "")
                c[5]:SetText(e.t == "item_out" and (BackText(r, e)) or "")
                local color = Th.SUB
                if e.t == "item_out" or e.t == "gold_out" then color = Th.ORANGE
                elseif e.t == "item_in" or e.t == "gold_in" then color = Th.GOOD end
                c[1]:SetColor(Th.SUB:UnpackRGBA())
                c[2]:SetColor(color:UnpackRGBA())
                c[3]:SetColor(Th.TEXT:UnpackRGBA())
                c[4]:SetColor(Th.TEXT:UnpackRGBA())
                c[5]:SetColor(Th.SUB:UnpackRGBA())
                row.tip = string.format("%s: %s\n%s\nYour time %s, UTC %s", what, Detail(e),
                    count and ("Count: " .. Num(count)) or "", LocalStamp(e.ts), UtcStamp(e.ts))
            end
        end
    end
    -- Scroll bar: the thumb's size and place show where the list is.
    if total > ROWS then
        local height = ROWS * ROW_H
        local size = math.max(24, math.floor(height * ROWS / total))
        local top = math.floor((height - size) * self.offset / (total - ROWS))
        self.thumb:ClearAnchors()
        self.thumb:SetAnchor(TOPRIGHT, self.list, TOPRIGHT, 0, top)
        self.thumb:SetHeight(size)
        self.thumb:SetHidden(false)
        self.track:SetHidden(false)
    else
        self.thumb:SetHidden(true)
        self.track:SetHidden(true)
    end
    local shown = total == 0 and "Nothing in this period."
        or string.format("Rows %d to %d of %d. Scroll the list with the mouse wheel; hover a row for more.",
            self.offset + 1, math.min(total, self.offset + ROWS), total)
    local source = LogOn() and "From the History log." or "From LibHistoire (the History log is off)."
    if self.loading then source = "Reading LibHistoire..." end
    if self.notes and #self.notes > 0 then source = source .. " " .. table.concat(self.notes, " ") end
    self.status:SetText(shown .. "  " .. source)
end

function BR:Draw()
    if not self.win then return end
    local Th = T()
    local r = self:Build()
    self.data = r
    Th.SetTitle(self.win, "Bank report: " .. r.name .. " in " .. r.guild, GT.version)

    local label = function(text) return Colored(Th.BLUE, text .. ":") .. " " end
    local zone = ZoneText(GetTimeStamp())
    local function Stamp(ts) return Th.DateTime(ts) end
    local inGuild = ""
    if r.join then
        local til = r.left and r.left.ts or GetTimeStamp()
        inGuild = string.format(" (%s in the guild)", Span(til - r.join.ts))
    end
    self.factsL:SetText(table.concat({
        label("Member") .. r.name .. (r.rank and ("  (rank: " .. r.rank .. ")") or ""),
        label("Joined") .. JoinText(r, Stamp),
        label("Covers") .. (r.coversText or ""),
    }, "\n"))
    self.factsR:SetText(table.concat({
        label("Guild") .. r.guild,
        label("Left") .. LeftText(r, Stamp) .. inGuild,
        label("Times") .. "your time (" .. zone .. "); Copy report adds UTC",
    }, "\n"))

    local s = r.sums
    local boxes = {
        { "Items taken", s.stacks .. (s.stacks == 1 and " stack" or " stacks"), Num(s.items) .. " items" },
        { "Put back", (s.wholeBack + s.partBack == 0) and "Nothing" or (Num(s.itemsBack) .. " items"),
            string.format("%d %s (%d whole, %d partly)", s.wholeBack + s.partBack, (s.wholeBack + s.partBack == 1) and "stack" or "stacks", s.wholeBack, s.partBack) },
        { "Gold taken", U.FormatGold(s.goldOut), s.goldOutCount .. (s.goldOutCount == 1 and " withdrawal" or " withdrawals") },
        { "Deposited", s.inStacks .. (s.inStacks == 1 and " stack" or " stacks"), Num(s.inItems) .. " items, " .. U.FormatGold(s.goldIn) },
    }
    for i, box in ipairs(boxes) do
        self.stats[i].a:SetText(box[1])
        self.stats[i].b:SetText(box[2])
        self.stats[i].c:SetText(box[3])
    end

    if s.first then
        local text = string.format("All taken between %s and %s (%s).", Th.DateTime(s.first), Th.DateTime(s.last), Span(s.last - s.first))
        if r.left and r.left.ts >= s.last then
            text = text .. string.format(" %s %s later.", r.left.t == "kick" and "Kicked" or "Left the guild", Span(r.left.ts - s.last))
        end
        self.span:SetText(text)
    else
        self.span:SetText("They took nothing from the bank in this period.")
    end

    local coversLabel = "Covers: since they joined"
    for _, c in ipairs(COVERS) do
        if c.id == r.covers then coversLabel = "Covers: " .. zo_strlower(c.label):gsub("%.%.%.$", "") end
    end
    if r.covers == "custom" then coversLabel = "Covers: your dates" end
    self.CoversBtn:SetText(coversLabel .. "")
    self.ViewBtn:SetText(self.view == "items" and "View: by item" or "View: every event")
    self.GuildBtn:SetHidden(#(self.guilds or {}) < 2)
    self.GuildBtn:SetText(r.guild .. "")
    local removable = #GT.Report.RemoveItems(r.name, { guildId = r.guildId }) > 0
    self.RemoveBtn:SetEnabled(removable)
    self.RemoveBtn:SetText(r.member and "Kick or blacklist..." or "Blacklist...")

    self:DrawHeads()
    self:DrawRows()
end

------------------------------------------------------------------------------
-- Menus
------------------------------------------------------------------------------

local function Menu(control, entries)
    ClearMenu()
    for _, entry in ipairs(entries) do
        AddCustomMenuItem(entry.label, entry.fn)
    end
    ShowMenu(control)
end

function BR:CoversMenu(control)
    local entries = {}
    for _, c in ipairs(COVERS) do
        local id = c.id
        entries[#entries + 1] = { label = GT.Report.Pick(c.label, self.covers == id or (id == "joined" and self.data and self.data.covers == "all" and self.covers == "joined")),
            fn = function()
                if id == "custom" then self:PickDates() return end
                self.covers, self.offset = id, 0
                self:Draw()
            end }
    end
    Menu(control, entries)
end

function BR:PickDates()
    local now = GetTimeStamp()
    GT.DatePicker:Open({
        title = "Bank report: from",
        what = "From",
        value = self.from or (now - 7 * 86400),
        check = function(ts) if ts > now then return "That's in the future. Pick an earlier start." end end,
        okText = "Next",
        okTip = "The report starts here. Next you pick where it ends.",
        onPick = function(from)
            GT.DatePicker:Open({
                title = "Bank report: until",
                what = "Until",
                value = math.max(self.to or now, from + 3600),
                min = from,
                check = function(ts) if ts <= from then return "That's before the start you picked. Pick a later time." end end,
                okText = "Show",
                okTip = "Shows what they did between the two times you picked (your local time).",
                onPick = function(to)
                    self.from, self.to, self.covers, self.offset = from, to, "custom", 0
                    self:Draw()
                    GT.Theme.OnTop(self.win)
                end,
            })
        end,
    })
end

function BR:ViewMenu(control)
    Menu(control, {
        { label = GT.Report.Pick("Every event", self.view ~= "items"), fn = function() self.view, self.offset = "events", 0; self:Draw() end },
        { label = GT.Report.Pick("By item (what they took, added up)", self.view == "items"), fn = function() self.view, self.offset = "items", 0; self:Draw() end },
    })
end

function BR:GuildMenu(control)
    local entries = {}
    for _, g in ipairs(self.guilds or {}) do
        local id = g
        entries[#entries + 1] = { label = GT.Report.Pick(U.GuildName(id), self.guildId == id), fn = function() self:Open(self.name, id) end }
    end
    Menu(control, entries)
end

function BR:RemoveMenu(control)
    local items = GT.Report.RemoveItems(self.name, { guildId = self.guildId, onDone = function() if self.win and not self.win:IsHidden() then self:Draw() end end })
    if #items == 0 then return end
    local entries = {}
    for _, item in ipairs(items) do entries[#entries + 1] = { label = item.label, fn = function() item.fn(control) end } end
    Menu(control, entries)
end

------------------------------------------------------------------------------
-- Copies
------------------------------------------------------------------------------

local function StealthStop()
    if LibFury:HidesGold() then
        U.Print("Stealth mode hides gold amounts, so the report can't be copied. Turn Stealth mode off first.")
        return true
    end
    return false
end

function BR:CopyReport()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts({ table.concat(self:ReportLines(self.data), "\n") }, "Copy report: " .. self.data.name,
        "For a ZOS ticket, another guild leader or a spreadsheet. The | marks are only on screen: press Select all, then Ctrl+C, and it is copied with tabs, so the columns stay apart.")
end

function BR:CopyDiscord()
    if not self.data or StealthStop() then return end
    GT.Report:ShowTextParts(self:DiscordParts(self.data), "Copy for Discord: " .. self.data.name,
        "One part is one Discord message (under 2,000 characters). The <t:...> codes show as dates and times in each reader's own time zone. The | marks are only on screen: Select all, then Ctrl+C copies tabs.")
end

------------------------------------------------------------------------------
-- Opening
------------------------------------------------------------------------------

-- Opens the report for displayName in guildId (nil or 0: the guild they last used the bank in).
function BR:Open(displayName, guildId)
    displayName = zo_strtrim(displayName or "")
    if displayName == "" then
        U.Print("Bank report: type an @name, for example /fgt report @Someone")
        return
    end
    if displayName:sub(1, 1) ~= "@" then displayName = "@" .. displayName end
    local key = Lower(displayName)

    -- Which guilds they have history in (the History log), plus the one asked for.
    local guilds = LogOn() and GuildsOf(LogModule().entries or {}, key) or {}
    if guildId and guildId ~= 0 then
        local found = false
        for _, g in ipairs(guilds) do if g == guildId then found = true end end
        if not found then table.insert(guilds, 1, guildId) end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if U.IsMember(g, displayName) and GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        for _, g in ipairs(U.GetGuildIds()) do
            if GT:IsAlertGuild(g) then guilds[#guilds + 1] = g end
        end
    end
    if #guilds == 0 then
        U.Print("Bank report: no guild is ticked under Guild Toolset settings > 1. Guilds to get alerts from, so there is no history to read.")
        return
    end
    if not guildId or guildId == 0 then guildId = guilds[1] end

    if self.name ~= displayName then self.covers, self.view, self.from, self.to = "joined", "events", nil, nil end
    self.name, self.guildId, self.guilds, self.offset = displayName, guildId, guilds, 0
    self.covers = self.covers or "joined"
    self.view = self.view or "events"
    if not self.win then self:BuildWindow() end
    self.notes, self.loading = nil, false

    if not LogOn() then
        if not GT:IsAlertGuild(guildId) then
            self.notes = { "This guild isn't ticked under Guild Toolset settings > 1. Guilds to get alerts from, so its history isn't read." }
        else
            self.loading = true
            local asked = guildId
            self:ReadLibHistoire(guildId, function()
                if self.guildId ~= asked then return end
                self.loading = false
                local cache = self.lhCache[tostring(asked)]
                self.notes = (cache and #cache.notes > 0) and cache.notes or nil
                if self.win and not self.win:IsHidden() then self:Draw() end
            end)
        end
    end
    self:Draw()
    U.ShowOnTop(self.win)
end

-- The "Bank report" line for a right-click menu.
function BR.MenuItem(displayName, guildId)
    return { label = "Bank report for " .. displayName,
        tip = "Everything they took from and put in the guild bank, with when they joined and left, in one window you can copy for a ZOS ticket, another guild leader or Discord.",
        fn = function() BR:Open(displayName, guildId) end }
end
