-- The Bridge (1.0.17): the first tab of the Command Center window. One screen for "what needs
-- me, what is coming".
--   Vitals       gold, bag, bank, and the time left to the daily reset, the weekly reset and the
--                guild trader change, in words.
--   Needs you    every tile of every Fury addon that has something, most urgent first (Urgent,
--                To do: a word and an icon of its own each, never color alone), with a button
--                that does the next step. Under it, "Good to know": the tiles that only report.
--   Coming up    everything on a clock in the next 7 days, soonest first.
--   Since you last looked   one line at the bottom, from the inbox.
-- Nothing here is worked out while the window is closed. While it is open the numbers follow the
-- strip's count (every few seconds); research timers are read at most once a minute.
--
-- For Fury addons:
--   a tile may carry   action = { name = "Review", run = function() end, tip = "..." }
--                      the button on its Needs you row (default: "Open", the tile's own open;
--                      name may be a function returning the words; without run, the tile's open)
--   FurysCommandCenter:RegisterTimeline({ id, addon, list = function() return {
--       { at = <timestamp>, text = "Raffle ends", sub = "nUber", open = function() end }, ... } end })

local CC = FurysCommandCenter
local T = CC.Theme

local WEEK = 7 * 86400
local NEED_ROW, UP_ROW = 46, 44
local VITAL_H = 50
local LEVEL = {
    -- 1.0.19: ranked by weight, not by time (was Now, Soon, Note).
    bad  = { rank = 3, word = "Urgent", color = T.BAD,  icon = "EsoUI/Art/Miscellaneous/ESO_Icon_Warning.dds",
             tip = "Urgent: something is wrong, or someone is waiting on you." },
    warn = { rank = 2, word = "To do",  color = T.WARN, icon = "EsoUI/Art/Miscellaneous/timer_32.dds",
             tip = "To do: yours to do when you get to it." },
    good = { rank = 1, word = "",       color = T.SUB,  icon = "EsoUI/Art/Miscellaneous/help_icon.dds",
             tip = "Good to know: nothing is wrong and nothing is waiting." },
}

CC.LEVEL = LEVEL   -- the strip's hover list uses the same words and icons

------------------------------------------------------------------------------
-- Words for a length of time and for a moment
------------------------------------------------------------------------------
-- "12m", "3h 12m", "2d 4h"
function CC.Span(seconds)
    seconds = zo_max(0, zo_floor(seconds or 0))
    local d = zo_floor(seconds / 86400)
    local h = zo_floor(seconds % 86400 / 3600)
    local m = zo_floor(seconds % 3600 / 60)
    if d > 0 then return d .. "d " .. h .. "h" end
    if h > 0 then return h .. "h " .. m .. "m" end
    if m > 0 then return m .. "m" end
    return "under 1m"
end

-- "in 3h 12m" inside a day, else "Sat 6:00 PM"
local function WhenText(at, now)
    local left = at - now
    if left < 86400 then return "in " .. CC.Span(left) end
    return os.date("%a ", at) .. T.Time(at)
end

------------------------------------------------------------------------------
-- Vitals
------------------------------------------------------------------------------
-- The daily reset is 10:00 UTC on the NA megaserver and 03:00 UTC on the EU one.
local function NextDailyReset(now)
    local hour = 10
    if string.find(GetWorldName(), "EU", 1, true) then hour = 3 end
    local reset = now - now % 86400 + hour * 3600
    if reset <= now then reset = reset + 86400 end
    return reset
end

local function NextTraderChange()
    local _, endTime = GetGuildKioskCycleTimes()
    return endTime or 0
end

-- Seconds until the weekly endeavors start over (0: not known). 1.0.18: the game gives the
-- moment of the reset; a small number is taken as seconds left.
local function WeeklyLeft()
    local reset = GetTimedActivityTypeResetTimeS(TIMED_ACTIVITY_TYPE_WEEKLY) or 0
    if reset > 1000000000 then reset = reset - GetTimeStamp() end
    return zo_max(0, reset)
end

local function BankSlots()
    local used, size = GetNumBagUsedSlots(BAG_BANK), GetBagSize(BAG_BANK)
    if IsESOPlusSubscriber() then
        used = used + GetNumBagUsedSlots(BAG_SUBSCRIBER_BANK)
        size = size + GetBagSize(BAG_SUBSCRIBER_BANK)
    end
    return used, size
end

-- { { label, value, tip }, ... } in the order they are shown
function CC.BridgeVitals()
    local now = GetTimeStamp()
    local bagUsed, bagSize = GetNumBagUsedSlots(BAG_BACKPACK), GetBagSize(BAG_BACKPACK)
    local bankUsed, bankSize = BankSlots()
    local carried, banked = GetCurrentMoney(), GetBankedMoney()
    local weekly = WeeklyLeft()
    local trader = NextTraderChange()
    return {
        -- 1.0.30: ••• in Stealth mode (LibFury)
        { "Gold", T.Secret(T.Num(carried + banked)),
          "Gold on this character (" .. T.Secret(T.Num(carried)) .. ") and in your bank (" .. T.Secret(T.Num(banked)) .. ")." },
        { "Bag", bagUsed .. " of " .. bagSize, "Bag slots used on this character." },
        { "Bank", bankUsed .. " of " .. bankSize, "Bank slots used on this account." },
        { "Daily reset in", CC.Span(NextDailyReset(now) - now), "Time until writs, daily quests and daily endeavors start over." },
        { "Weekly reset in", weekly > 0 and CC.Span(weekly) or "-", "Time until the weekly endeavors start over." },
        { "Trader change in", trader > now and CC.Span(trader - now) or "-", "Time until the guild traders change hands." },
    }
end

------------------------------------------------------------------------------
-- Needs you
------------------------------------------------------------------------------
-- Every tile with something on it, most urgent first, then by addon name, then the tile's order.
-- { { tile, entry, n, level, text }, ... }
function CC.BridgeNeeds()
    local list = {}
    local position = 0
    for _, entry in ipairs(CC.AddonList()) do
        for _, tile in ipairs(CC.CardTiles(entry)) do
            local n, level = CC.CountOf(tile)
            if n > 0 then
                position = position + 1
                level = LEVEL[level] and level or "warn"
                list[#list + 1] = { tile = tile, entry = entry, n = n, level = level, text = CC.TileLine(tile), position = position }
            end
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = LEVEL[a.level].rank, LEVEL[b.level].rank
        if ra ~= rb then return ra > rb end
        return a.position < b.position
    end)
    return list
end

-- The words on a tile's button: its action's name (text, or a function returning text), else "Open".
function CC.ActionName(tile)
    local name = tile.action and tile.action.name
    if type(name) == "function" then name = name() end
    return name or "Open"
end

function CC.RunTile(tile)
    if tile.action and tile.action.run then
        tile.action.run()
    else
        CC.OpenTile(tile)
    end
end

------------------------------------------------------------------------------
-- Coming up
------------------------------------------------------------------------------
local timelines = {}   -- id -> { id, addon, list }
CC.timelines = timelines

function CC:RegisterTimeline(source)
    timelines[source.id] = source
    if CC.RefreshView then CC.RefreshView() end
end

-- Research on this character: read at most once a minute (a few hundred game calls).
local RESEARCH_EVERY = 60
local CRAFTS = { CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING }
local research = { at = 0, list = {} }

local function Research(now)
    if now - research.at < RESEARCH_EVERY then return research.list end
    local list = {}
    for _, craft in ipairs(CRAFTS) do
        for line = 1, GetNumSmithingResearchLines(craft) do
            local lineName, _, numTraits = GetSmithingResearchLineInfo(craft, line)
            for trait = 1, numTraits do
                local _, remaining = GetSmithingResearchLineTraitTimes(craft, line, trait)
                if remaining and remaining > 0 then
                    local traitType = GetSmithingResearchLineTraitInfo(craft, line, trait)
                    list[#list + 1] = { at = now + remaining,
                        text = "Research done: " .. zo_strformat("<<C:1>>", lineName),
                        sub = zo_strformat("<<C:1>>", GetString("SI_ITEMTRAITTYPE", traitType)) .. ", " .. zo_strformat("<<1>>", GetUnitName("player")) }
                end
            end
        end
    end
    research.at, research.list = now, list
    return list
end

local function BuiltinTimeline(now)
    local list = {}
    list[#list + 1] = { at = NextDailyReset(now), text = "Daily reset", sub = "Writs, daily quests, daily endeavors" }
    local weekly = WeeklyLeft()
    if weekly > 0 then list[#list + 1] = { at = now + weekly, text = "Weekly reset", sub = "Weekly endeavors" } end
    local trader = NextTraderChange()
    if trader > now then list[#list + 1] = { at = trader, text = "Guild traders change" } end
    -- 1.0.20: Fury's Character Tracker lists research and riding for every character; without
    -- it, the character you are on.
    if not FurysCharacterTracker then
        local riding = GetTimeUntilCanBeTrained() or 0
        if riding > 0 then
            list[#list + 1] = { at = now + zo_floor(riding / 1000), text = "Riding lesson ready", sub = zo_strformat("<<1>>", GetUnitName("player")) }
        end
        for _, item in ipairs(Research(now)) do list[#list + 1] = item end
    end
    return list
end

-- Everything on a clock in the next 7 days, soonest first.
function CC.BridgeTimeline()
    local now = GetTimeStamp()
    local list = BuiltinTimeline(now)
    for _, source in pairs(timelines) do
        -- 1.0.30: not the addons that hide in Stealth mode
        local items = not CC.Hidden(source.addon) and source.list()
        if type(items) == "table" then
            for _, item in ipairs(items) do
                if type(item) == "table" and type(item.at) == "number" and item.text then
                    list[#list + 1] = { at = item.at, text = T.Scrub(item.text), open = item.open,
                        sub = T.Scrub(item.sub and (source.addon .. ", " .. item.sub) or source.addon) }
                end
            end
        end
    end
    local soon = {}
    for _, item in ipairs(list) do
        if item.at > now and item.at - now <= WEEK then soon[#soon + 1] = item end
    end
    table.sort(soon, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.text < b.text
    end)
    return soon, now
end

------------------------------------------------------------------------------
-- Since you last looked
------------------------------------------------------------------------------
local lastLooked   -- when the window was last closed before this opening (nil: never)

function CC.BridgeOpened()
    lastLooked = CC.saved.bridgeSeen
end

function CC.BridgeClosed()
    CC.saved.bridgeSeen = GetTimeStamp()
end

function CC.BridgeSince()
    if not lastLooked then
        return "/fury opens this window. The Addons tab has a card for each of your Fury addons."
    end
    local head = "Since you last looked (" .. T.Ago(lastLooked) .. "): "
    if not CC.InboxOn() then
        return head .. "turn on the inbox in Settings > Addons > Fury's Command Center > Inbox to see here what happened while you were away."
    end
    local new, urgent = 0, 0
    for _, item in ipairs(CC.InboxList()) do
        if item.at > lastLooked then
            new = new + 1
            if item.level == "bad" then urgent = urgent + 1 end
        end
    end
    if new == 0 then return head .. "nothing new." end
    local text = head .. new .. (new == 1 and " new message" or " new messages")
    if urgent > 0 then text = text .. ", " .. urgent .. " urgent" end
    return text .. ". They are on the Inbox tab."
end

------------------------------------------------------------------------------
-- The tab
------------------------------------------------------------------------------
local body
local vitals, needRows, upRows = {}, {}, {}
local needHead, needCount, needNone, needMore, noteHead, noteMore, upHead, upNote, upNone, since, rule
local hideWindow   -- handed over by the window: puts it away before another screen opens

local function Label(name, parent, font, color, text)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font)
    T.Paint(label, color)
    label:SetText(text or "")
    return label
end

local function Set(label, text)
    if label.furyText ~= text then
        label.furyText = text
        label:SetText(text)
    end
end

local function Vital(i)
    local cell = vitals[i]
    if cell then return cell end
    cell = WINDOW_MANAGER:CreateControl("FurysCommandCenterVital" .. i, body, CT_CONTROL)
    cell:SetMouseEnabled(true)
    cell.furyLabel = Label("$(parent)Label", cell, T.FONT_SMALL, T.MUTED)
    cell.furyLabel:SetAnchor(TOPLEFT, cell, TOPLEFT, 0, 0)
    cell.furyValue = Label("$(parent)Value", cell, T.FONT_HEADER, T.TEXT)
    cell.furyValue:SetAnchor(TOPLEFT, cell, TOPLEFT, 0, 20)
    cell:SetHandler("OnMouseEnter", function(self) T.ShowTip(self, self.furyTip) end)
    cell:SetHandler("OnMouseExit", T.HideTip)
    if i > 1 then
        local bar = T.Rect("$(parent)Bar", cell, T.EDGE, DL_BACKGROUND, 2)
        bar:SetAnchor(TOPLEFT, cell, TOPLEFT, -10, 2)
        bar:SetDimensions(1, VITAL_H - 8)
    end
    vitals[i] = cell
    return cell
end

local function NeedClicked(self)
    local tile = self.furyTile or self:GetParent().furyTile
    hideWindow()
    CC.RunTile(tile)
end

local function NeedOpened(self)
    hideWindow()
    CC.OpenTile(self.furyTile)
end

local function NeedEntered(self)
    local tile = self.furyTile
    local tip = CC.TileTip(tile)
    T.ShowTip(self, tile.addon .. "\n" .. self.furyLine .. (tip and tip ~= "" and ("\n" .. tip) or "") .. "\n" .. LEVEL[self.furyLevel].tip .. "\nClick to open.")
end

local function ButtonEntered(self)
    local tile = self:GetParent().furyTile
    local action = tile.action
    T.ShowTip(self, action and action.tip or ("Opens " .. tile.name .. " in " .. tile.addon .. "."))
end

local function NeedRow(i)
    local row = needRows[i]
    if row then return row end
    row = WINDOW_MANAGER:CreateControl("FurysCommandCenterNeed" .. i, body, CT_BUTTON)
    local icon = WINDOW_MANAGER:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(22, 22)
    icon:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 4)
    local word = Label("$(parent)Word", row, T.FONT_SMALL, T.SUB)
    word:SetAnchor(LEFT, icon, RIGHT, 4, 0)
    local button = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Do", row, "ZO_DefaultButton"))
    button:SetDimensions(72, 28)   -- 1.0.19: narrower, the room goes to the words
    button:SetAnchor(RIGHT, row, RIGHT, 0, -4)
    button:SetHandler("OnClicked", NeedClicked)
    button:SetHandler("OnMouseEnter", ButtonEntered)
    button:SetHandler("OnMouseExit", T.HideTip)
    local text = Label("$(parent)Text", row, T.FONT_BODY, T.TEXT)
    text:SetAnchor(TOPLEFT, row, TOPLEFT, 76, 2)
    text:SetAnchor(TOPRIGHT, row, TOPRIGHT, -80, 2)   -- 80: the button and a gap
    text:SetMaxLineCount(1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    local sub = Label("$(parent)Sub", row, T.FONT_SMALL, T.MUTED)
    sub:SetAnchor(TOPLEFT, text, BOTTOMLEFT, 0, -2)
    sub:SetAnchor(TOPRIGHT, text, BOTTOMRIGHT, 0, -2)
    sub:SetMaxLineCount(1)
    sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    local line = T.Rect("$(parent)Line", row, T.EDGE, DL_BACKGROUND, 2)
    line:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
    line:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
    line:SetHeight(1)
    line:SetAlpha(0.35)
    row.furyIcon, row.furyWord, row.furyDo, row.furyTextLabel, row.furySub = icon, word, button, text, sub
    row:SetHandler("OnClicked", NeedOpened)
    row:SetHandler("OnMouseEnter", NeedEntered)
    row:SetHandler("OnMouseExit", T.HideTip)
    needRows[i] = row
    return row
end

local function UpClicked(self)
    if not self.furyOpen then return end
    hideWindow()
    self.furyOpen()
end

local function UpEntered(self)
    T.ShowTip(self, self.furyLine .. "\n" .. T.DateTime(self.furyAt) .. (self.furyOpen and "\nClick to open." or ""))
end

local function UpRow(i)
    local row = upRows[i]
    if row then return row end
    row = WINDOW_MANAGER:CreateControl("FurysCommandCenterUp" .. i, body, CT_BUTTON)
    local when = Label("$(parent)When", row, T.FONT_SMALL, T.SUB)
    when:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 4)
    when:SetWidth(96)
    when:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local text = Label("$(parent)Text", row, T.FONT_BODY, T.TEXT)
    text:SetAnchor(TOPLEFT, row, TOPLEFT, 106, 2)
    text:SetAnchor(TOPRIGHT, row, TOPRIGHT, 0, 2)
    text:SetMaxLineCount(1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    local sub = Label("$(parent)Sub", row, T.FONT_SMALL, T.MUTED)
    sub:SetAnchor(TOPLEFT, text, BOTTOMLEFT, 0, -2)
    sub:SetAnchor(TOPRIGHT, text, BOTTOMRIGHT, 0, -2)
    sub:SetMaxLineCount(1)
    sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.furyWhen, row.furyTextLabel, row.furySub = when, text, sub
    row:SetHandler("OnClicked", UpClicked)
    row:SetHandler("OnMouseEnter", UpEntered)
    row:SetHandler("OnMouseExit", T.HideTip)
    upRows[i] = row
    return row
end

local function Build(parent)
    body = WINDOW_MANAGER:CreateControl("FurysCommandCenterBridge", parent, CT_CONTROL)
    rule = T.Rect("$(parent)Rule", body, T.EDGE, DL_BACKGROUND, 2)
    rule:SetHeight(1)
    needHead = Label("$(parent)NeedHead", body, T.FONT_SECTION, T.BLUE, "Needs you")
    needCount = Label("$(parent)NeedCount", body, T.FONT_SMALL, T.MUTED)
    needNone = Label("$(parent)NeedNone", body, T.FONT_BODY, T.GOOD, "All clear. Nothing needs you right now.")
    needMore = Label("$(parent)NeedMore", body, T.FONT_SMALL, T.MUTED)
    noteHead = Label("$(parent)NoteHead", body, T.FONT_HEADER, T.BLUE, "Good to know")
    noteMore = Label("$(parent)NoteMore", body, T.FONT_SMALL, T.MUTED)
    upHead = Label("$(parent)UpHead", body, T.FONT_SECTION, T.BLUE, "Coming up")
    upNote = Label("$(parent)UpNote", body, T.FONT_SMALL, T.MUTED, "next 7 days")
    upNone = Label("$(parent)UpNone", body, T.FONT_BODY, T.SUB, "Nothing on the clock in the next 7 days.")
    since = Label("$(parent)Since", body, T.FONT_SMALL, T.SUB)
    since:SetMaxLineCount(2)
    return body
end

-- The numbers and words again; `width` and `height` are the room the tab has. Rows are made once
-- and reused, and a label is only sent to the screen when its words changed.
local roomW, roomH = 780, 540

local function Paint()
    local leftW = zo_floor(roomW * 0.56)
    local rightX = leftW + 24
    local rightW = roomW - rightX

    -- vitals
    local list = CC.BridgeVitals()
    local cellW = zo_floor(roomW / #list)
    for i, vital in ipairs(list) do
        local cell = Vital(i)
        cell:SetDimensions(cellW - 12, VITAL_H)
        cell:ClearAnchors()
        cell:SetAnchor(TOPLEFT, body, TOPLEFT, (i - 1) * cellW + (i > 1 and 10 or 0), 0)
        Set(cell.furyLabel, vital[1])
        Set(cell.furyValue, vital[2])
        cell.furyTip = vital[1] .. ": " .. vital[2] .. "\n" .. vital[3]
    end
    rule:ClearAnchors()
    rule:SetAnchor(TOPLEFT, body, TOPLEFT, 0, VITAL_H + 6)
    rule:SetWidth(roomW)

    local top = VITAL_H + 18
    local listTop = top + 34
    local room = roomH - listTop - 46   -- 46: the line at the bottom

    -- needs you
    needHead:ClearAnchors()
    needHead:SetAnchor(TOPLEFT, body, TOPLEFT, 0, top)
    needCount:ClearAnchors()
    needCount:SetAnchor(BOTTOMRIGHT, body, TOPLEFT, leftW, top + 26)
    -- 1.0.19: the lines that only report (level "good") get a block of their own, "Good to know",
    -- under the list; "Needs you" holds what is urgent or to do.
    local needs, notes = {}, {}
    for _, need in ipairs(CC.BridgeNeeds()) do
        if need.level == "good" then notes[#notes + 1] = need else needs[#needs + 1] = need end
    end
    local NOTE_HEAD = 34
    local fits = zo_max(1, zo_floor((room - (#notes > 0 and NOTE_HEAD or 0)) / NEED_ROW))
    local shown = zo_min(#needs, fits)
    if #needs > fits then shown = fits - 1 end   -- the last line says how many more
    local used = #needs > shown and (shown + 1) or zo_max(shown, 1)   -- lines taken by the list (or by "All clear")
    local noteShown = zo_min(#notes, zo_max(0, fits - used))
    if #notes > noteShown and noteShown > 0 then noteShown = noteShown - 1 end
    Set(needCount, #needs == 0 and "" or (#needs == 1 and "1 thing" or (#needs .. " things, most urgent first")))
    needNone:SetHidden(#needs > 0)
    needNone:ClearAnchors()
    needNone:SetAnchor(TOPLEFT, body, TOPLEFT, 0, listTop + 4)

    local function Place(i, need, y)
        local row = NeedRow(i)
        local level = LEVEL[need.level]
        row:SetDimensions(leftW, NEED_ROW)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, body, TOPLEFT, 0, y)
        row.furyTile, row.furyLine = need.tile, need.text
        if row.furyLevel ~= need.level then
            row.furyLevel = need.level
            row.furyIcon:SetTexture(level.icon)
            T.Paint(row.furyIcon, level.color)
            row.furyWord:SetText(level.word)
            T.Paint(row.furyWord, level.color)
        end
        Set(row.furyTextLabel, need.text)
        Set(row.furySub, need.tile.addon)
        Set(row.furyDo, CC.ActionName(need.tile))
        row:SetHidden(false)
    end

    for i = 1, shown do Place(i, needs[i], listTop + (i - 1) * NEED_ROW) end
    needMore:SetHidden(#needs <= shown)
    if #needs > shown then
        needMore:ClearAnchors()
        needMore:SetAnchor(TOPLEFT, body, TOPLEFT, 76, listTop + shown * NEED_ROW + 8)
        Set(needMore, "and " .. (#needs - shown) .. " more on the Addons tab")
    end

    local noteTop = listTop + used * NEED_ROW + 6
    noteHead:SetHidden(#notes == 0)
    noteHead:ClearAnchors()
    noteHead:SetAnchor(TOPLEFT, body, TOPLEFT, 0, noteTop)
    for i = 1, noteShown do Place(shown + i, notes[i], noteTop + NOTE_HEAD - 6 + (i - 1) * NEED_ROW) end
    noteMore:SetHidden(#notes <= noteShown)
    if #notes > noteShown then
        noteMore:ClearAnchors()
        if noteShown == 0 then
            noteMore:SetAnchor(LEFT, noteHead, RIGHT, 10, 2)
        else
            noteMore:SetAnchor(TOPLEFT, body, TOPLEFT, 76, noteTop + NOTE_HEAD - 6 + noteShown * NEED_ROW + 4)
        end
        Set(noteMore, (noteShown == 0 and "" or "and ") .. (#notes - noteShown) .. " more on the Addons tab")
    end
    for i = shown + noteShown + 1, #needRows do needRows[i]:SetHidden(true) end

    -- coming up
    upHead:ClearAnchors()
    upHead:SetAnchor(TOPLEFT, body, TOPLEFT, rightX, top)
    upNote:ClearAnchors()
    upNote:SetAnchor(BOTTOMRIGHT, body, TOPLEFT, roomW, top + 26)
    local soon, now = CC.BridgeTimeline()
    local upShown = zo_min(#soon, zo_max(1, zo_floor(room / UP_ROW)))
    upNone:SetHidden(#soon > 0)
    upNone:ClearAnchors()
    upNone:SetAnchor(TOPLEFT, body, TOPLEFT, rightX, listTop + 4)
    for i = 1, zo_max(upShown, #upRows) do
        local row = UpRow(i)
        local item = soon[i]
        if i > upShown then
            row:SetHidden(true)
        else
            row:SetDimensions(rightW, UP_ROW)
            row:ClearAnchors()
            row:SetAnchor(TOPLEFT, body, TOPLEFT, rightX, listTop + (i - 1) * UP_ROW)
            row.furyAt, row.furyOpen, row.furyLine = item.at, item.open, item.text
            Set(row.furyWhen, WhenText(item.at, now))
            Set(row.furyTextLabel, item.text)
            Set(row.furySub, item.sub or "")
            row:SetHidden(false)
        end
    end

    -- since you last looked
    since:ClearAnchors()
    since:SetAnchor(BOTTOMLEFT, body, TOPLEFT, 0, roomH)
    since:SetWidth(roomW)
    Set(since, CC.BridgeSince())
end

-- The window makes the tab once: `parent` is the window, `hide` puts the window away.
function CC.BuildBridge(parent, hide)
    hideWindow = hide
    return Build(parent)
end

-- Shows the tab in a room of `width` by `height` (the window calls this when the tab is picked
-- and when its size changes).
function CC.LayoutBridge(width, height)
    if not body then return end
    roomW, roomH = width, height
    Paint()
end

-- The numbers again, on the strip's count while the tab is on screen.
function CC.PaintBridge()
    if body and not body:IsHidden() then Paint() end
end
