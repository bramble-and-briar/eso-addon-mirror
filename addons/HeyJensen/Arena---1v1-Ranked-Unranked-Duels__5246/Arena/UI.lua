--[[
    Arena - UI

    * The Arena page in the Group menu (next to Battlegrounds), with four tabs:
      Queue, Leaderboard, History and Settings.
    * A small movable HUD that shows the queue / match status during gameplay.
]]

local A = ArenaAddon
local UI = {}
A.UI = UI

local WM = WINDOW_MANAGER
local W = 600               -- content width of the Arena page
local ROW_HEIGHT = 26

local function Now()
    return GetGameTimeMilliseconds() / 1000
end

---------------------------------------------------------------------------
-- Control helpers
---------------------------------------------------------------------------

local function SetHex(control, hex, alpha)
    local r, g, b = A.HexToRGB(hex)
    control:SetColor(r, g, b, alpha or 1)
end

local function Label(parent, suffix, font, hex, text)
    local label = WM:CreateControl(parent:GetName() .. suffix, parent, CT_LABEL)
    label:SetFont(font or "ZoFontGame")
    SetHex(label, hex or A.C.text)
    label:SetText(text or "")
    return label
end

local function Button(parent, suffix, text, width, onClick)
    local button = WM:CreateControlFromVirtual(parent:GetName() .. suffix, parent, "ZO_DefaultButton")
    button:SetDimensions(width or 180, 30)
    button:SetText(text)
    button:SetHandler("OnClicked", function()
        onClick()
    end)
    return button
end

local function Frame(parent, suffix, alpha)
    local frame = WM:CreateControl(parent:GetName() .. suffix, parent, CT_BACKDROP)
    frame:SetAnchorFill(parent)
    frame:SetDrawLayer(DL_BACKGROUND)
    frame:SetCenterColor(0.018, 0.014, 0.020, alpha or 0.84)
    frame:SetEdgeColor(0.72, 0.49, 0.18, 1)
    frame:SetEdgeTexture("", 1, 1, 1)
    return frame
end

local function Line(parent, suffix, width, alpha)
    local line = WM:CreateControl(parent:GetName() .. suffix, parent, CT_TEXTURE)
    line:SetDimensions(width or W, 1)
    SetHex(line, A.C.edge, alpha or 0.7)
    return line
end

local function Box(parent, suffix, x, y, width, height)
    local box = WM:CreateControl(parent:GetName() .. suffix, parent, CT_CONTROL)
    box:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    box:SetDimensions(width, height)
    return box
end

---------------------------------------------------------------------------
-- Lists (lobby, leaderboard, history)
---------------------------------------------------------------------------

local function SetupRow(control, data, columns)
    if not control.cells then
        local name = control:GetName()
        local bg = WM:CreateControl(name .. "Bg", control, CT_TEXTURE)
        bg:SetAnchorFill(control)
        bg:SetDrawLayer(DL_BACKGROUND)
        control.bg = bg
        control.cells = {}
        local x = 0
        for i, column in ipairs(columns) do
            local cell = WM:CreateControl(name .. "Cell" .. i, control, CT_LABEL)
            cell:SetFont(column.font or "ZoFontGame")
            cell:SetDimensions(column.width - 12, ROW_HEIGHT)
            cell:SetAnchor(LEFT, control, LEFT, x + 6, 0)
            cell:SetHorizontalAlignment(column.align or TEXT_ALIGN_LEFT)
            cell:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            cell:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            control.cells[i] = cell
            x = x + column.width
        end
        control:SetHandler("OnMouseEnter", function(self)
            SetHex(self.bg, self.bgHex, (self.bgAlpha or 0) + 0.10)
            if self.tooltip and self.tooltip ~= "" then
                ZO_Tooltips_ShowTextTooltip(self, RIGHT, self.tooltip)
            end
        end)
        control:SetHandler("OnMouseExit", function(self)
            SetHex(self.bg, self.bgHex, self.bgAlpha or 0)
            ZO_Tooltips_HideTextTooltip()
        end)
    end

    control.bgHex = data.highlight and A.C.gold or "FFFFFF"
    control.bgAlpha = data.highlight and 0.14 or (((data.rowIndex or 0) % 2 == 0) and 0.04 or 0)
    SetHex(control.bg, control.bgHex, control.bgAlpha)
    control.tooltip = data.tooltip

    for i, column in ipairs(columns) do
        local text, hex = column.get(data)
        local cell = control.cells[i]
        cell:SetText(text or "")
        SetHex(cell, hex or A.C.text)
    end
end

local function MakeList(page, suffix, columns, top, bottomPad)
    local header = WM:CreateControl(page:GetName() .. suffix .. "Header", page, CT_CONTROL)
    header:SetDimensions(W, 22)
    header:SetAnchor(TOPLEFT, page, TOPLEFT, 0, top)
    local x = 0
    local headers = {}
    for i, column in ipairs(columns) do
        local label = Label(header, "Col" .. i, "ZoFontGameSmall", A.C.muted, column.title)
        label:SetDimensions(column.width - 12, 22)
        label:SetAnchor(LEFT, header, LEFT, x + 6, 0)
        label:SetHorizontalAlignment(column.align or TEXT_ALIGN_LEFT)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        headers[i] = label
        x = x + column.width
    end
    local line = Line(page, suffix .. "HeaderLine", W, 0.6)
    line:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 0)

    local list = WM:CreateControlFromVirtual(page:GetName() .. suffix, page, "ZO_ScrollList")
    list:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 3)
    list:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, -(bottomPad or 0))
    list:SetWidth(W + 16)
    ZO_ScrollList_AddDataType(list, 1, "ArenaAddon_ListRow", ROW_HEIGHT, function(control, data)
        SetupRow(control, data, columns)
    end)

    local empty = Label(page, suffix .. "Empty", "ZoFontGame", A.C.muted, "")
    empty:SetAnchor(TOP, header, BOTTOM, 0, 24)
    list.arenaEmptyLabel = empty
    list.arenaHeaders = headers
    return list
end

-- rows must be fresh tables: the scroll list writes bookkeeping into each one.
local function FillList(list, rows, emptyText)
    ZO_ScrollList_Clear(list)
    local dataList = ZO_ScrollList_GetDataList(list)
    for i, row in ipairs(rows) do
        row.rowIndex = i
        dataList[#dataList + 1] = ZO_ScrollList_CreateDataEntry(1, row)
    end
    ZO_ScrollList_Commit(list)
    list.arenaEmptyLabel:SetText(#rows == 0 and (emptyText or "") or "")
end

local function Copy(source)
    local copy = {}
    for k, v in pairs(source) do
        copy[k] = v
    end
    return copy
end

---------------------------------------------------------------------------
-- Column definitions
---------------------------------------------------------------------------

local function TierOf(rating, wins, losses)
    return A.Rating.Tier(rating, (wins or 0) + (losses or 0))
end

local LOBBY_COLUMNS = {
    { title = "PLAYER", width = 220, get = function(l)
        return l.displayName, l.isMine and A.C.title or A.C.text
    end },
    { title = "MODE", width = 100, get = function(l)
        return A.ModeName(l.mode), l.mode == A.MODE_RANKED and A.C.gold or A.C.info
    end },
    { title = "RATING", width = 160, get = function(l)
        local tier, hex = TierOf(l.rating, l.wins, l.losses)
        return string.format("%d  %s", l.rating, tier), hex
    end },
    { title = "WAITING", width = 120, align = TEXT_ALIGN_RIGHT, get = function(l)
        return A.FormatClock(GetTimeStamp() - l.queuedAt), A.C.muted
    end },
}

local LADDER_COLUMNS = {
    { title = "#", width = 44, align = TEXT_ALIGN_RIGHT, get = function(r)
        if not r.rank then
            return "-", A.C.muted       -- official entry with only unranked matches
        end
        return tostring(r.rank), r.rank <= 3 and A.C.gold or A.C.muted
    end },
    { title = "PLAYER", width = 210, get = function(r)
        local hex = r.isMe and A.C.title or ((r.official or (r.played or 0) > 0) and A.C.text or "C8C1B0")
        return r.name, hex
    end },
    { title = "TIER", width = 110, get = function(r)
        return TierOf(r.rating, r.wins, r.losses)
    end },
    { title = "RATING", width = 70, align = TEXT_ALIGN_RIGHT, get = function(r)
        return tostring(math.floor(r.rating + 0.5)), A.C.title
    end },
    { title = "W - L", width = 80, align = TEXT_ALIGN_CENTER, get = function(r)
        return string.format("%d - %d", r.wins, r.losses)
    end },
    { title = "SEEN", width = 86, align = TEXT_ALIGN_RIGHT, get = function(r)
        if r.isMe and not r.official then
            return "you", A.C.muted
        end
        return A.FormatAgo(r.seen), A.C.muted
    end },
}

local HISTORY_COLUMNS = {
    { title = "WHEN", width = 90, get = function(h)
        return A.FormatAgo(h.t), A.C.muted
    end },
    { title = "OPPONENT", width = 160, get = function(h)
        return h.opp
    end },
    { title = "MODE", width = 76, get = function(h)
        return A.ModeName(h.mode), h.mode == A.MODE_RANKED and A.C.gold or A.C.info
    end },
    { title = "RESULT", width = 64, get = function(h)
        if h.won then
            return h.how and "Win*" or "Win", A.C.win
        end
        return h.how and "Loss*" or "Loss", A.C.loss
    end },
    { title = "SCORE", width = 56, align = TEXT_ALIGN_CENTER, get = function(h)
        return string.format("%d - %d", h.my or 0, h.their or 0)
    end },
    { title = "RATING", width = 70, align = TEXT_ALIGN_RIGHT, get = function(h)
        if h.mode ~= A.MODE_RANKED then
            return "-", A.C.muted
        end
        local delta = h.delta or 0
        return string.format("%+d", delta), delta >= 0 and A.C.win or A.C.loss
    end },
    { title = "OFFICIAL", width = 84, align = TEXT_ALIGN_CENTER, font = "ZoFontGameSmall", get = function(h)
        local status = A.Ladder.MatchStatus(h.id)
        if status == "confirmed" then
            return "verified", A.C.win
        elseif status == "disputed" then
            return "disputed", A.C.loss
        elseif status == "pending" then
            return "pending", A.C.gold
        end
        return "-", A.C.muted
    end },
}

---------------------------------------------------------------------------
-- Arena page: Queue tab
---------------------------------------------------------------------------

function UI.BuildQueuePage(page)
    local q = {}
    UI.q = q

    -- Rating card
    local card = Box(page, "Card", 0, 0, W, 104)
    Frame(card, "Bg", 0.55)
    q.rating = Label(card, "Rating", "ZoFontWinH1", A.C.title, "")
    q.rating:SetAnchor(TOPLEFT, card, TOPLEFT, 18, 12)
    q.tier = Label(card, "Tier", "ZoFontWinH3", A.C.gold, "")
    q.tier:SetAnchor(BOTTOMLEFT, q.rating, BOTTOMRIGHT, 12, -3)
    q.caption = Label(card, "Caption", "ZoFontGameSmall", A.C.muted, "RANKED RATING")
    q.caption:SetAnchor(TOPLEFT, q.rating, BOTTOMLEFT, 0, 2)
    q.peak = Label(card, "Peak", "ZoFontGameSmall", A.C.muted, "")
    q.peak:SetAnchor(TOPLEFT, q.caption, BOTTOMLEFT, 0, 2)

    q.line1 = Label(card, "Line1", "ZoFontGame", A.C.text, "")
    q.line1:SetAnchor(TOPLEFT, card, TOPLEFT, 290, 14)
    q.line2 = Label(card, "Line2", "ZoFontGame", A.C.text, "")
    q.line2:SetAnchor(TOPLEFT, q.line1, BOTTOMLEFT, 0, 6)
    q.line3 = Label(card, "Line3", "ZoFontGame", A.C.text, "")
    q.line3:SetAnchor(TOPLEFT, q.line2, BOTTOMLEFT, 0, 6)

    -- Queue buttons
    q.ranked = Button(page, "RankedButton", "Queue Ranked", 260, function()
        A.MM.StartQueue(A.MODE_RANKED)
    end)
    q.ranked:SetAnchor(TOPLEFT, page, TOPLEFT, 20, 120)
    q.unranked = Button(page, "UnrankedButton", "Queue Unranked", 260, function()
        A.MM.StartQueue(A.MODE_UNRANKED)
    end)
    q.unranked:SetAnchor(TOPLEFT, page, TOPLEFT, W - 280, 120)
    local rankedHint = Label(page, "RankedHint", "ZoFontGameSmall", A.C.muted, "Best of 3 - your rating is on the line")
    rankedHint:SetAnchor(TOP, q.ranked, BOTTOM, 0, 2)
    local unrankedHint = Label(page, "UnrankedHint", "ZoFontGameSmall", A.C.muted, "Best of 1 - practice, no rating change")
    unrankedHint:SetAnchor(TOP, q.unranked, BOTTOM, 0, 2)

    -- Status box (queue or match)
    local status = Box(page, "Status", 0, 186, W, 70)
    Frame(status, "Bg", 0.45)
    q.statusTitle = Label(status, "Title", "ZoFontWinH4", A.C.gold, "")
    q.statusTitle:SetAnchor(TOPLEFT, status, TOPLEFT, 14, 8)
    q.statusTimer = Label(status, "Timer", "ZoFontWinH4", A.C.title, "")
    q.statusTimer:SetAnchor(LEFT, q.statusTitle, RIGHT, 12, 0)
    q.statusText = Label(status, "Text", "ZoFontGame", A.C.text, "")
    q.statusText:SetAnchor(TOPLEFT, q.statusTitle, BOTTOMLEFT, 0, 4)
    q.statusText:SetDimensions(360, 24)
    q.statusText:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    q.statusButton1 = Button(status, "Button1", "", 120, function()
        UI.OnStatusButton(1)
    end)
    q.statusButton1:SetAnchor(RIGHT, status, RIGHT, -12, 0)
    q.statusButton2 = Button(status, "Button2", "", 110, function()
        UI.OnStatusButton(2)
    end)
    q.statusButton2:SetAnchor(RIGHT, q.statusButton1, LEFT, -8, 0)

    -- Open lobbies
    local lobbyTitle = Label(page, "LobbyTitle", "ZoFontWinH4", A.C.title, "OPEN LOBBIES")
    lobbyTitle:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 270)
    q.lobbyInfo = Label(page, "LobbyInfo", "ZoFontGameSmall", A.C.muted, "")
    q.lobbyInfo:SetAnchor(LEFT, lobbyTitle, RIGHT, 12, 2)
    q.refresh = Button(page, "RefreshButton", "Refresh", 110, function()
        if not A.MM.RequestSearch("browse") then
            A.Print("The Group Finder is busy, refreshing in a moment.")
        end
    end)
    q.refresh:SetAnchor(TOPRIGHT, page, TOPLEFT, W, 264)

    q.lobby = MakeList(page, "LobbyList", LOBBY_COLUMNS, 300, 58)

    local help = Label(page, "Help", "ZoFontGameSmall", A.C.muted,
        "Both players need Arena. When a match is found you travel to your opponent (or they travel to you), "
        .. "the duel starts automatically, and the result is recorded for both of you. Queue from an overland zone.")
    help:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, -6)
    help:SetWidth(W)
end

function UI.RefreshCard()
    local q, sv = UI.q, A.sv
    local played = sv.wins + sv.losses
    local tier, hex = A.Rating.Tier(sv.rating, played)
    q.rating:SetText(tostring(sv.rating))
    q.tier:SetText(tier)
    SetHex(q.tier, hex)
    local official = A.Ladder.OfficialEntry(GetDisplayName())
    local caption = "RANKED RATING"
    if official then
        local rank = tonumber(official.rank)
        if rank and rank > 0 then
            caption = string.format("%s  \194\183  OFFICIAL #%d (%d)", caption, rank, tonumber(official.rating) or 0)
        else
            caption = string.format("%s  \194\183  OFFICIAL %d", caption, tonumber(official.rating) or A.Rating.START)
        end
    end
    q.caption:SetText(caption)
    if played < A.Rating.PLACEMENT_MATCHES then
        q.peak:SetText(string.format("%d of %d placement matches played", played, A.Rating.PLACEMENT_MATCHES))
    else
        q.peak:SetText("Peak " .. sv.peak)
    end
    q.line1:SetText(string.format("Ranked:  |c%s%d W|r  -  |c%s%d L|r   (%s)",
        A.C.win, sv.wins, A.C.loss, sv.losses, A.WinRate(sv.wins, sv.losses)))
    q.line2:SetText(string.format("Unranked:  %d W  -  %d L   (%s)",
        sv.unrankedWins, sv.unrankedLosses, A.WinRate(sv.unrankedWins, sv.unrankedLosses)))
    local streak = "-"
    if sv.streak > 0 then
        streak = A.Colorize(A.C.win, sv.streak .. " win" .. (sv.streak == 1 and "" or "s"))
    elseif sv.streak < 0 then
        streak = A.Colorize(A.C.loss, (-sv.streak) .. " loss" .. (sv.streak == -1 and "" or "es"))
    end
    q.line3:SetText(string.format("Streak: %s     Rounds: %d - %d", streak, sv.roundsWon, sv.roundsLost))
end

function UI.RefreshStatus()
    local q = UI.q
    local MM, Match = A.MM, A.Match
    local busy = Match.IsActive() or MM.IsQueued()
    q.ranked:SetEnabled(not busy)
    q.unranked:SetEnabled(not busy)
    q.statusActions = {}

    if Match.IsActive() then
        local m = Match.m
        q.statusTitle:SetText(string.upper(A.ModeName(m.mode)) .. " MATCH  vs  " .. m.opponent.displayName)
        q.statusTimer:SetText(string.format("%d - %d", m.myScore, m.oppScore))
        q.statusText:SetText(Match.StatusText())
        q.statusActions[1] = { text = UI.ForfeitLabel(), fn = UI.ForfeitClicked }
        q.statusActions[2] = { text = "Travel", fn = function()
            Match.TravelToOpponent(false)
        end }
    elseif MM.IsQueued() then
        q.statusTitle:SetText("IN " .. string.upper(A.ModeName(MM.mode)) .. " QUEUE")
        q.statusTimer:SetText(A.FormatClock(MM.QueueTime()))
        q.statusText:SetText(MM.StatusText() .. "   " .. A.Colorize(A.C.muted, MM.DetailText()))
        q.statusActions[1] = { text = "Leave Queue", fn = function()
            MM.StopQueue()
        end }
    elseif Match.ResultVisible() then
        local r = Match.lastResult
        if r.cancelled then
            q.statusTitle:SetText("MATCH CANCELLED")
            q.statusText:SetText(r.message or "")
        else
            q.statusTitle:SetText(r.won and "VICTORY" or "DEFEAT")
            local text = string.format("%d - %d vs %s", r.my, r.their, r.opponent)
            if r.mode == A.MODE_RANKED then
                text = text .. string.format("   %+d rating (%d)", r.delta, r.rating)
            end
            q.statusText:SetText(text)
        end
        q.statusTimer:SetText("")
        q.statusActions[1] = { text = "Queue Again", fn = function()
            Match.DismissResult()
            MM.StartQueue(r.mode)
        end }
    else
        q.statusTitle:SetText("NOT IN QUEUE")
        q.statusTimer:SetText("")
        q.statusText:SetText("Pick a queue above. You'll be matched with another Arena player.")
    end

    for i = 1, 2 do
        local button = q["statusButton" .. i]
        local action = q.statusActions[i]
        button:SetHidden(action == nil)
        if action then
            button:SetText(action.text)
        end
    end
end

function UI.OnStatusButton(index)
    local action = UI.q.statusActions and UI.q.statusActions[index]
    if action and action.fn then
        action.fn()
    end
end

function UI.RefreshLobby()
    local q, MM = UI.q, A.MM
    local rows = {}
    for _, listing in ipairs(MM.lobby) do
        local row = Copy(listing)
        row.highlight = listing.isMine
        row.tooltip = listing.characterName ~= "" and listing.characterName or nil
        rows[#rows + 1] = row
    end
    FillList(q.lobby, rows, "No open Arena lobbies right now. Queue up and others will find yours.")
    if MM.lobbyTime > 0 then
        q.lobbyInfo:SetText("updated " .. A.FormatAgo(MM.lobbyTime))
    else
        q.lobbyInfo:SetText("")
    end
end

---------------------------------------------------------------------------
-- Arena page: Leaderboard tab
---------------------------------------------------------------------------

function UI.BuildLadderPage(page)
    local l = {}
    UI.l = l
    l.filter = A.Ladder.HasOfficial() and "official" or "all"
    l.filterLabels = {}
    local filters = {
        { key = "official", text = "Official" },
        { key = "all", text = "Seen in game" },
        { key = "played", text = "Played against" },
    }
    local prev
    for i, f in ipairs(filters) do
        local label = Label(page, "Filter" .. i, "ZoFontGameBold", A.C.muted, f.text)
        if prev then
            label:SetAnchor(LEFT, prev, RIGHT, 20, 0)
        else
            label:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 2)
        end
        label:SetMouseEnabled(true)
        label:SetHandler("OnMouseUp", function(_, button, upInside)
            if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                l.filter = f.key
                UI.RefreshLadder()
            end
        end)
        l.filterLabels[f.key] = label
        prev = label
    end
    l.summary = Label(page, "Summary", "ZoFontGameSmall", A.C.muted, "")
    l.summary:SetAnchor(TOPRIGHT, page, TOPLEFT, W, 4)

    l.list = MakeList(page, "LadderList", LADDER_COLUMNS, 30, 58)

    l.note = Label(page, "Note", "ZoFontGameSmall", A.C.muted, "")
    l.note:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, -6)
    l.note:SetWidth(W)
end

function UI.LadderTooltip(row)
    local parts = {}
    if row.char and row.char ~= "" then
        parts[#parts + 1] = row.char
    end
    parts[#parts + 1] = string.format("Ranked: %d - %d (%s)", row.wins, row.losses, A.WinRate(row.wins, row.losses))
    if row.official then
        if (row.unrankedWins or 0) + (row.unrankedLosses or 0) > 0 then
            parts[#parts + 1] = string.format("Unranked: %d - %d", row.unrankedWins, row.unrankedLosses)
        end
        if row.peak then
            parts[#parts + 1] = "Peak rating: " .. row.peak
        end
    elseif (row.played or 0) > 0 then
        parts[#parts + 1] = string.format("You played them %d time%s", row.played, row.played == 1 and "" or "s")
    end
    return table.concat(parts, "\n")
end

function UI.RefreshLadder()
    local l = UI.l
    for key, label in pairs(l.filterLabels) do
        SetHex(label, key == l.filter and A.C.title or A.C.muted)
    end
    local official = l.filter == "official"
    local rows = A.Ladder.Build(l.filter)
    local myRank
    for _, row in ipairs(rows) do
        row.highlight = row.isMe
        if row.isMe then
            myRank = row.rank
        end
        row.tooltip = UI.LadderTooltip(row)
    end
    l.list.arenaHeaders[6]:SetText(official and "LAST GAME" or "SEEN")

    if not official then
        l.summary:SetText(string.format("%d players  \194\183  you are #%d", #rows, myRank or 1))
        l.note:SetText("Seen in game: Arena players you've met in the queue or in matches. "
            .. "These ratings are reported by each player's own Arena addon.")
        FillList(l.list, rows, "Nobody here yet.")
        return
    end

    local info = A.Ladder.OfficialInfo()
    if info.downloaded > 0 then
        local summary = string.format("%d players  \194\183  synced %s", #rows, A.FormatAgo(info.downloaded))
        if myRank then
            summary = summary .. string.format("  \194\183  you are #%d", myRank)
        end
        l.summary:SetText(summary)
        l.note:SetText("Official ladder: the Arena website counts a match once both players' Arena Companion has "
            .. "reported it. Type /reloadui to load the newest copy."
            .. (info.site ~= "" and ("\nWebsite: " .. info.site) or ""))
        FillList(l.list, rows, "Nobody is on the official ladder for this megaserver yet.")
    else
        l.summary:SetText("")
        l.note:SetText("To get the official ladder, run Arena Companion while you play: open the folder "
            .. "AddOns\\Arena\\Companion and double-click \"Start Arena Companion\". Then type /reloadui.")
        FillList(l.list, rows, "The official ladder hasn't been downloaded yet.")
    end
end

---------------------------------------------------------------------------
-- Arena page: History tab
---------------------------------------------------------------------------

function UI.BuildHistoryPage(page)
    local h = {}
    UI.hist = h
    h.summary = Label(page, "Summary", "ZoFontGame", A.C.text, "")
    h.summary:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 2)
    h.list = MakeList(page, "HistoryList", HISTORY_COLUMNS, 30, 44)
    local note = Label(page, "Note", "ZoFontGameSmall", A.C.muted,
        "* decided by a forfeit, a disconnect or someone leaving the group.\n"
        .. "OFFICIAL: \"verified\" once both players' Arena Companion has reported the match to the website.")
    note:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, -6)
    note:SetWidth(W)
end

function UI.RefreshHistory()
    local h, sv = UI.hist, A.sv
    local rows = {}
    for _, entry in ipairs(sv.history) do
        local row = Copy(entry)
        local parts = {}
        if entry.char and entry.char ~= "" then
            parts[#parts + 1] = entry.char
        end
        if entry.oppRating then
            parts[#parts + 1] = "Their rating: " .. entry.oppRating
        end
        if entry.rating and entry.mode == A.MODE_RANKED then
            parts[#parts + 1] = "Your rating after: " .. entry.rating
        end
        if entry.how then
            parts[#parts + 1] = "Decided by: " .. entry.how
        end
        local status = A.Ladder.MatchStatus(entry.id)
        if status == "confirmed" then
            parts[#parts + 1] = "Official: verified - both players reported this match"
        elseif status == "pending" then
            parts[#parts + 1] = "Official: waiting for your opponent's Arena Companion to report it"
        elseif status == "disputed" then
            parts[#parts + 1] = "Official: the two reports don't agree, so it doesn't count"
        elseif not entry.id then
            parts[#parts + 1] = "Official: played on an older Arena version, so it can't be sent"
        end
        if entry.t then
            parts[#parts + 1] = GetDateStringFromTimestamp(entry.t)
        end
        row.tooltip = table.concat(parts, "\n")
        rows[#rows + 1] = row
    end
    h.summary:SetText(string.format("Ranked %d - %d   \194\183   Unranked %d - %d   \194\183   last %d matches",
        sv.wins, sv.losses, sv.unrankedWins, sv.unrankedLosses, #rows))
    FillList(h.list, rows, "No matches yet. Queue up from the Queue tab!")
end

---------------------------------------------------------------------------
-- Arena page: Settings tab
---------------------------------------------------------------------------

local SETTINGS = {
    { key = "autoTravel", text = "Travel to my opponent automatically when a match is found" },
    { key = "autoAcceptDuel", text = "Accept my opponent's duel challenge automatically" },
    { key = "autoChallenge", text = "Challenge my opponent automatically when we're close" },
    { key = "autoLeaveGroup", text = "Leave the group automatically after a match" },
    { key = "showHud", text = "Show the Arena HUD while queued or in a match" },
    { key = "hudLocked", text = "Lock the HUD in place" },
    { key = "announcements", text = "Show center-screen announcements" },
    { key = "sounds", text = "Play sounds" },
    { key = "debug", text = "Show debug messages in chat", root = true },
}

function UI.BuildSettingsPage(page)
    UI.checks = {}
    for i, setting in ipairs(SETTINGS) do
        local check = WM:CreateControlFromVirtual(page:GetName() .. "Check" .. i, page, "ZO_CheckButton")
        check:SetAnchor(TOPLEFT, page, TOPLEFT, 6, 8 + (i - 1) * 34)
        ZO_CheckButton_SetLabelText(check, setting.text)
        ZO_CheckButton_SetToggleFunction(check, function(_, checked)
            if setting.root then
                A.sv[setting.key] = checked
            else
                A.sv.settings[setting.key] = checked
            end
            UI.OnSettingChanged(setting.key)
        end)
        UI.checks[#UI.checks + 1] = { control = check, setting = setting }
    end

    local resetHud = Button(page, "ResetHud", "Reset HUD position", 220, function()
        UI.ResetHudPosition()
    end)
    resetHud:SetAnchor(TOPLEFT, page, TOPLEFT, 6, 8 + #SETTINGS * 34 + 10)
    local demo = Button(page, "Demo", "Preview HUD", 160, function()
        UI.RunDemo()
    end)
    demo:SetAnchor(LEFT, resetHud, RIGHT, 12, 0)

    local help = Label(page, "Help", "ZoFontGameSmall", A.C.muted,
        "Chat commands: /arena  \194\183  /arena ranked  \194\183  /arena unranked  \194\183  /arena leave  \194\183  /arena status  \194\183  /arena help")
    help:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, -6)
    help:SetWidth(W)

    UI.companionLabel = Label(page, "Companion", "ZoFontGameSmall", A.C.text, "")
    UI.companionLabel:SetAnchor(BOTTOMLEFT, help, TOPLEFT, 0, -10)
    UI.companionLabel:SetWidth(W)
end

function UI.RefreshSettings()
    local info = A.Ladder.OfficialInfo()
    if info.downloaded > 0 then
        UI.companionLabel:SetText(string.format("Official ladder: synced %s by Arena Companion.%s",
            A.FormatAgo(info.downloaded), info.site ~= "" and ("\nWebsite: " .. info.site) or ""))
    else
        UI.companionLabel:SetText("Official ladder: not synced yet. Run \"Start Arena Companion\" in "
            .. "AddOns\\Arena\\Companion while you play, then type /reloadui.")
    end
    for _, entry in ipairs(UI.checks) do
        local setting = entry.setting
        local value
        if setting.root then
            value = A.sv[setting.key]
        else
            value = A.sv.settings[setting.key]
        end
        ZO_CheckButton_SetCheckState(entry.control, value and true or false)
    end
end

function UI.OnSettingChanged(key)
    if key == "hudLocked" and UI.hud then
        UI.hud:SetMovable(not A.sv.settings.hudLocked)
    end
    if key == "showHud" then
        UI.UpdateHud()
    end
    if UI.IsPanelShowing() and UI.activeTab == "settings" then
        UI.RefreshSettings()
    end
end

---------------------------------------------------------------------------
-- Arena page: frame and tabs
---------------------------------------------------------------------------

local TABS = {
    { key = "queue", name = "Queue" },
    { key = "ladder", name = "Leaderboard" },
    { key = "history", name = "History" },
    { key = "settings", name = "Settings" },
}

function UI.BuildPanel()
    local panel = ArenaAddonPanel
    UI.panel = panel

    local title = Label(panel, "Title", "ZoFontWinH1", A.C.title, "ARENA")
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 0)
    local subtitle = Label(panel, "Subtitle", "ZoFontGameSmall", A.C.muted, "1v1 duels  \194\183  ranked & unranked")
    subtitle:SetAnchor(BOTTOMLEFT, title, BOTTOMRIGHT, 14, -4)

    UI.tabLabels = {}
    local prev
    for i, tab in ipairs(TABS) do
        local label = Label(panel, "Tab" .. i, "ZoFontWinH4", A.C.muted, tab.name)
        if prev then
            label:SetAnchor(LEFT, prev, RIGHT, 30, 0)
        else
            label:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 48)
        end
        label:SetMouseEnabled(true)
        label:SetHandler("OnMouseEnter", function()
            if UI.activeTab ~= tab.key then
                SetHex(label, A.C.text)
            end
        end)
        label:SetHandler("OnMouseExit", function()
            if UI.activeTab ~= tab.key then
                SetHex(label, A.C.muted)
            end
        end)
        label:SetHandler("OnMouseUp", function(_, button, upInside)
            if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                UI.SelectTab(tab.key)
            end
        end)
        UI.tabLabels[tab.key] = label
        prev = label
    end
    local divider = Line(panel, "TabLine", W, 0.8)
    divider:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 78)

    UI.pages = {}
    for _, tab in ipairs(TABS) do
        local page = WM:CreateControl(panel:GetName() .. "Page" .. tab.key, panel, CT_CONTROL)
        page:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 90)
        page:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
        page:SetHidden(true)
        UI.pages[tab.key] = page
    end
    UI.BuildQueuePage(UI.pages.queue)
    UI.BuildLadderPage(UI.pages.ladder)
    UI.BuildHistoryPage(UI.pages.history)
    UI.BuildSettingsPage(UI.pages.settings)
    UI.SelectTab("queue")
end

function UI.SelectTab(key)
    UI.activeTab = key
    for tabKey, page in pairs(UI.pages) do
        page:SetHidden(tabKey ~= key)
    end
    for tabKey, label in pairs(UI.tabLabels) do
        SetHex(label, tabKey == key and A.C.title or A.C.muted)
    end
    UI.Refresh()
end

function UI.IsPanelShowing()
    return UI.fragment ~= nil and UI.fragment:IsShowing()
end

-- Refresh whatever is visible on the Arena page.
function UI.Refresh()
    if not UI.IsPanelShowing() then
        return
    end
    local tab = UI.activeTab
    if tab == "queue" then
        UI.RefreshCard()
        UI.RefreshStatus()
        UI.RefreshLobby()
    elseif tab == "ladder" then
        UI.RefreshLadder()
    elseif tab == "history" then
        UI.RefreshHistory()
    elseif tab == "settings" then
        UI.RefreshSettings()
    end
end

function UI.ShowPanel()
    if IsInGamepadPreferredMode() then
        A.Print("The Arena page is in the keyboard Group menu. In gamepad mode, use /arena ranked or /arena unranked.")
        return
    end
    UI.EnsureCategory()
    if UI.categoryAdded then
        GROUP_MENU_KEYBOARD:ShowCategory(UI.fragment)
    end
end

function UI.EnsureCategory()
    if UI.categoryAdded or not GROUP_MENU_KEYBOARD or not UI.categoryData then
        return
    end
    UI.categoryAdded = true
    local ok, err = pcall(function()
        GROUP_MENU_KEYBOARD:AddCategory(UI.categoryData)
    end)
    if not ok then
        A.Print("Couldn't add the Arena page to the Group menu: " .. tostring(err))
    end
end

---------------------------------------------------------------------------
-- Forfeit needs two clicks
---------------------------------------------------------------------------

local forfeitArmedUntil = 0

function UI.ForfeitLabel()
    if Now() < forfeitArmedUntil then
        return "Sure?"
    end
    return A.Match.m and A.Match.m.dueled and "Forfeit" or "Cancel"
end

function UI.ForfeitClicked()
    if Now() < forfeitArmedUntil then
        forfeitArmedUntil = 0
        A.Match.Forfeit()
    else
        forfeitArmedUntil = Now() + 4
        PlaySound(SOUNDS.NEGATIVE_CLICK)
    end
    UI.UpdateHud()
    UI.Refresh()
end

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------

local HUD_WIDTH, HUD_HEIGHT = 340, 116

function UI.BuildHud()
    local hud = WM:CreateTopLevelWindow("ArenaAddonHud")
    UI.hud = hud
    hud:SetDimensions(HUD_WIDTH, HUD_HEIGHT)
    hud:SetClampedToScreen(true)
    hud:SetMouseEnabled(true)
    hud:SetMovable(not A.sv.settings.hudLocked)
    hud:SetHidden(true)
    UI.PlaceHud()
    hud:SetHandler("OnMoveStop", function(self)
        A.sv.hud = { x = self:GetLeft(), y = self:GetTop() }
    end)

    Frame(hud, "Bg", 0.86)
    local accent = WM:CreateControl("ArenaAddonHudAccent", hud, CT_TEXTURE)
    accent:SetAnchor(TOPLEFT, hud, TOPLEFT, 1, 1)
    accent:SetAnchor(TOPRIGHT, hud, TOPRIGHT, -1, 1)
    accent:SetHeight(2)
    SetHex(accent, A.C.gold, 0.9)

    local h = {}
    UI.h = h
    h.header = Label(hud, "Header", "ZoFontGameSmall", A.C.gold, "ARENA")
    h.header:SetAnchor(TOPLEFT, hud, TOPLEFT, 12, 8)
    h.timer = Label(hud, "Timer", "ZoFontGameBold", A.C.title, "")
    h.timer:SetAnchor(TOPRIGHT, hud, TOPRIGHT, -12, 6)
    h.main = Label(hud, "Main", "ZoFontWinH3", A.C.title, "")
    h.main:SetAnchor(TOPLEFT, hud, TOPLEFT, 12, 26)
    h.main:SetDimensions(HUD_WIDTH - 24, 30)
    h.main:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    h.sub = Label(hud, "Sub", "ZoFontGameSmall", A.C.text, "")
    h.sub:SetAnchor(TOPLEFT, hud, TOPLEFT, 12, 56)
    h.sub:SetDimensions(HUD_WIDTH - 24, 20)
    h.sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    h.button1 = Button(hud, "Button1", "", 110, function()
        UI.OnHudButton(1)
    end)
    h.button1:SetAnchor(BOTTOMRIGHT, hud, BOTTOMRIGHT, -10, -8)
    h.button2 = Button(hud, "Button2", "", 110, function()
        UI.OnHudButton(2)
    end)
    h.button2:SetAnchor(RIGHT, h.button1, LEFT, -8, 0)

    UI.hudFragment = ZO_HUDFadeSceneFragment:New(hud)
    HUD_SCENE:AddFragment(UI.hudFragment)
    HUD_UI_SCENE:AddFragment(UI.hudFragment)
    UI.hudVisible = false
    UI.hudFragment:SetHiddenForReason("inactive", true)
end

function UI.PlaceHud()
    local hud = UI.hud
    hud:ClearAnchors()
    local pos = A.sv.hud
    if type(pos) == "table" and pos.x and pos.y then
        hud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    else
        hud:SetAnchor(TOP, GuiRoot, TOP, 0, 110)
    end
end

function UI.ResetHudPosition()
    A.sv.hud = nil
    UI.PlaceHud()
    A.Print("HUD position reset.")
end

-- What the HUD should show right now, or nil to hide it.
function UI.HudContent()
    if UI.demo then
        return UI.demo
    end
    local MM, Match = A.MM, A.Match

    if Match.IsActive() then
        local m = Match.m
        local t = Match.t
        local content = {
            header = string.format("ARENA  \194\183  %s  \194\183  ROUND %d", string.upper(A.ModeName(m.mode)), m.round),
            main = "vs " .. m.opponent.displayName,
            sub = Match.StatusText(),
            timer = string.format("%d - %d", m.myScore, m.oppScore),
            b1 = { text = UI.ForfeitLabel(), fn = UI.ForfeitClicked },
        }
        if m.phase ~= Match.DUELING then
            if t.distance and t.distance < 150 then
                content.b2 = { text = "Duel", fn = Match.ChallengeNow }
            else
                content.b2 = { text = "Travel", fn = function()
                    Match.TravelToOpponent(false)
                end }
            end
        end
        return content
    end

    if Match.ResultVisible() then
        local r = Match.lastResult
        local content = {
            header = "ARENA  \194\183  " .. string.upper(A.ModeName(r.mode)) .. " RESULT",
            b1 = { text = "Close", fn = Match.DismissResult },
            b2 = { text = "Queue Again", fn = function()
                Match.DismissResult()
                MM.StartQueue(r.mode)
            end },
        }
        if r.cancelled then
            content.main = "MATCH CANCELLED"
            content.mainHex = A.C.muted
            content.sub = r.message
        else
            content.main = r.won and "VICTORY" or "DEFEAT"
            content.mainHex = r.won and A.C.win or A.C.loss
            if r.mode == A.MODE_RANKED then
                local tier = A.Rating.Tier(r.rating, A.sv.wins + A.sv.losses)
                content.timer = string.format("%+d", r.delta)
                content.sub = string.format("%d - %d vs %s  \194\183  now %d %s", r.my, r.their, r.opponent, r.rating, tier)
            else
                content.sub = string.format("%d - %d vs %s", r.my, r.their, r.opponent)
            end
        end
        return content
    end

    if MM.IsQueued() then
        return {
            header = "ARENA  \194\183  " .. string.upper(A.ModeName(MM.mode)) .. " QUEUE",
            main = MM.StatusText(),
            sub = MM.DetailText(),
            timer = A.FormatClock(MM.QueueTime()),
            b1 = { text = "Leave", fn = function()
                MM.StopQueue()
            end },
        }
    end
    return nil
end

local function SetHudButton(button, action)
    button:SetHidden(action == nil)
    if action then
        button:SetText(action.text)
    end
end

function UI.UpdateHud()
    if not UI.hud then
        return
    end
    local content = UI.HudContent()
    local visible = content ~= nil and (A.sv.settings.showHud or UI.demo ~= nil)
    if visible ~= UI.hudVisible then
        UI.hudVisible = visible
        UI.hudFragment:SetHiddenForReason("inactive", not visible)
    end
    UI.hudActions = content and { content.b1, content.b2 } or {}
    if not content then
        return
    end
    local h = UI.h
    h.header:SetText(content.header or "ARENA")
    h.main:SetText(content.main or "")
    SetHex(h.main, content.mainHex or A.C.title)
    h.sub:SetText(content.sub or "")
    h.timer:SetText(content.timer or "")
    SetHudButton(h.button1, content.b1)
    SetHudButton(h.button2, content.b2)
end

function UI.OnHudButton(index)
    local action = UI.hudActions and UI.hudActions[index]
    if action and action.fn then
        action.fn()
    end
    UI.UpdateHud()
end

---------------------------------------------------------------------------
-- Demo (/arena demo): shows the HUD and announcements without touching any data
---------------------------------------------------------------------------

function UI.RunDemo()
    if UI.demoRunning then
        return
    end
    UI.demoRunning = true
    A.Print("Demo: this is what a ranked match looks like. Nothing is queued or recorded.")
    if UI.IsPanelShowing() then
        A.Print("Close this window to watch the HUD.")
    end
    local function EndDemo()
        UI.demo = nil
        UI.demoRunning = false
        UI.UpdateHud()
    end
    local steps = {
        { 0, function()
            UI.demo = { header = "ARENA  \194\183  RANKED QUEUE", main = "Looking for an opponent...",
                sub = "Rating 1500, matching \194\177200  \194\183  2 other lobbies open", timer = "0:07",
                b1 = { text = "Leave", fn = EndDemo } }
        end },
        { 3000, function()
            A.Announce("MATCH FOUND", "vs @Opponent  \194\183  Best of 3  \194\183  1580 Gold", SOUNDS.DUEL_INVITE_RECEIVED)
            UI.demo = { header = "ARENA  \194\183  RANKED  \194\183  ROUND 1", main = "vs @Opponent",
                sub = "Travelling to your opponent in 3...", timer = "0 - 0",
                b1 = { text = "Cancel", fn = EndDemo }, b2 = { text = "Travel", fn = EndDemo } }
        end },
        { 6500, function()
            UI.demo.sub = "Round 2 - fight!"
            UI.demo.header = "ARENA  \194\183  RANKED  \194\183  ROUND 2"
            UI.demo.timer = "1 - 0"
            UI.demo.b1 = { text = "Forfeit", fn = EndDemo }
            UI.demo.b2 = nil
        end },
        { 10000, function()
            A.Announce("VICTORY", "2 - 1 vs @Opponent  \194\183  +22 rating (1522)", SOUNDS.BATTLEGROUND_MATCH_WON)
            UI.demo = { header = "ARENA  \194\183  RANKED RESULT", main = "VICTORY", mainHex = A.C.win,
                sub = "2 - 1 vs @Opponent  \194\183  now 1522 Gold", timer = "+22",
                b1 = { text = "Close", fn = EndDemo }, b2 = { text = "Queue Again", fn = EndDemo } }
        end },
        { 17000, function()
            if UI.demoRunning then
                EndDemo()
                A.Print("Demo finished.")
            end
        end },
    }
    for _, step in ipairs(steps) do
        zo_callLater(function()
            if UI.demoRunning or step[1] == 0 then
                step[2]()
                UI.UpdateHud()
            end
        end, step[1] + 10)
    end
end

---------------------------------------------------------------------------
-- Hooks used by the other files
---------------------------------------------------------------------------

function UI.OnQueueChanged()
    UI.UpdateHud()
    if UI.IsPanelShowing() and UI.activeTab == "queue" then
        UI.RefreshStatus()
    end
end

function UI.OnMatchChanged()
    UI.UpdateHud()
    UI.Refresh()
end

function UI.OnLobbyUpdated()
    if UI.IsPanelShowing() then
        if UI.activeTab == "queue" then
            UI.RefreshLobby()
            UI.RefreshStatus()
        elseif UI.activeTab == "ladder" then
            UI.RefreshLadder()
        end
    end
end

function UI.OnTick()
    UI.UpdateHud()
    if UI.IsPanelShowing() and UI.activeTab == "queue" then
        UI.RefreshStatus()
        if A.MM.lobbyTime > 0 then
            UI.q.lobbyInfo:SetText("updated " .. A.FormatAgo(A.MM.lobbyTime))
        end
    end
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------

function UI.Init()
    UI.BuildHud()
    UI.BuildPanel()

    UI.fragment = ZO_FadeSceneFragment:New(ArenaAddonPanel)
    UI.fragment:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            UI.Refresh()
            A.MM.OnPanelShown()
        end
    end)

    UI.categoryData = {
        name = "Arena",
        categoryFragment = UI.fragment,
        normalIcon = "EsoUI/Art/LFG/LFG_indexIcon_allianceWar_up.dds",
        pressedIcon = "EsoUI/Art/LFG/LFG_indexIcon_allianceWar_down.dds",
        mouseoverIcon = "EsoUI/Art/LFG/LFG_indexIcon_allianceWar_over.dds",
        priority = 710,     -- right after Battlegrounds
    }

    -- Same timing Better Scoreboard uses: add the page once the activity finder has its data.
    if ZO_ACTIVITY_FINDER_ROOT_MANAGER then
        local function OnLocationData()
            ZO_ACTIVITY_FINDER_ROOT_MANAGER:UnregisterCallback("OnUpdateLocationData", OnLocationData)
            UI.EnsureCategory()
        end
        ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnUpdateLocationData", OnLocationData)
    end

    EVENT_MANAGER:RegisterForUpdate("ArenaAddon_UITick", 1000, UI.OnTick)
end
