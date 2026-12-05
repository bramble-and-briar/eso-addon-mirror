local IAVT = {}
local ADDON = "IAVisionTracker"
local ICON, COLW, PAD = 40, 64, 4
local HEAD_H, PANEL_GAP = 36, 14                -- category header height, gap between you and your partner
local VICON, MAX_VERSES = 30, 3
local OPACITY_MIN, OPACITY_MAX = 0.1, 1.0
local SLIDER_X, SLIDER_BOTTOM, SLIDER_H = 80, 11, 4      -- where the opacity slider sits in the window
local SCAN_MAX, SCAN_CHUNK, SCAN_DELAY_MS = 450000, 5000, 5

local CATEGORIES = {
    { key = "offense", title = "Offensive" },
    { key = "defense", title = "Defensive" },
    { key = "utility", title = "Utility"   },
    { key = "other",   title = "Other"     },
}

local win, built, builtCount = nil, false, 0
local scanning = false
local leftDown = false                  -- left mouse button state, from the window's mouse events
local trackedVerses = {}                -- verses seen via the game's buff-change callback
local partner, sortedIds = {}, {}      -- duo partner's shared data / catalog ids in a fixed order

---------------------------------------------------------------- saved data
local function SV()
    IAVisionTrackerSV = IAVisionTrackerSV or {}
    local root = IAVisionTrackerSV
    local world = GetWorldName()            -- NA / EU megaserver: keep their settings apart
    if not root[world] then
        root[world] = {}
        -- carry over what older versions saved at the top level
        for _, key in ipairs({ "catalog", "pos", "scale", "mode", "layout", "names", "auto" }) do
            if root[key] ~= nil then
                root[world][key] = root[key]
                root[key] = nil
            end
        end
        root.partner, root.rawEvents, root.rawCallbacks, root.debug = nil, nil, nil, nil
    end
    local sv = root[world]
    sv.catalog = sv.catalog or {}           -- [abilityIdString] = { name, icon, bucket, avatar }
    return sv
end

---------------------------------------------------------------- helpers
local function BucketKey(bucket)
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_OFFENSE then return "offense" end
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_DEFENSE then return "defense" end
    if bucket == ENDLESS_DUNGEON_BUFF_BUCKET_TYPE_UTILITY then return "utility" end
    return "other"
end

-- Stacks of a vision in the CURRENT run (0 = not collected)
local function GetStacks(abilityId)
    return GetNumStacksForEndlessDungeonBuff(abilityId) or 0
end

---------------------------------------------------------------- window
local fragment
local runActive = false

local function Counter(counterType)
    return GetEndlessDungeonCounterValue(counterType)
end

local function GetThreads()
    return Counter(ENDLESS_DUNGEON_COUNTER_TYPE_WIPES_REMAINING)
end

local function Commas(n)
    return ZO_CommaDelimitNumber(n)
end

-- Verse(s) currently active. Several sources are combined, because the game does not document
-- which one is filled in for every situation (fresh pickup vs. after /reloadui). Sources 1 and 3
-- are undocumented calls, so they stay wrapped in pcall; 2 and 4 use documented behaviour.
local function GetActiveVerses()
    local set, list = {}, {}
    local function add(id)
        if type(id) == "number" and id > 0 and not set[id] then
            set[id] = true
            list[#list + 1] = id
        end
    end
    -- 1) the dedicated API
    pcall(function()
        local n = GetNumEndlessDungeonActiveVerses()
        for i = 1, n do add((GetEndlessDungeonActiveVerseAbility(i))) end
        if n > 0 and #list == 0 then
            for i = 0, n - 1 do add((GetEndlessDungeonActiveVerseAbility(i))) end
        end
    end)
    -- 2) verses appear as buffs on the player, and the game can say which abilities are verses
    for i = 1, GetNumBuffs("player") do
        local _, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", i)
        if id and GetAbilityEndlessDungeonBuffType(id) == ENDLESS_DUNGEON_BUFF_TYPE_VERSE then add(id) end
    end
    -- 3) the Endless Dungeon manager's table of buff stacks
    pcall(function()
        local t = ENDLESS_DUNGEON_MANAGER:GetAbilityStackCountTable()
        for id, n in pairs(t) do
            if type(n) == "number" and n > 0 and GetAbilityEndlessDungeonBuffType(id) == ENDLESS_DUNGEON_BUFF_TYPE_VERSE then
                add(id)
            end
        end
    end)
    -- 4) what we saw happen live
    for id, n in pairs(trackedVerses) do
        if n > 0 then add(id) end
    end
    return list
end

-- "Time ... Arc ..." on the first line, "Score ... Threads ..." on the second.
-- With a duo partner the window is wider, so all four go on one line.
local function BuildTitle(duo)
    local first = { "Time " .. IAVT.TimeText() }
    local arc = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_ARC)
    local cycle = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_CYCLE)
    local stage = Counter(ENDLESS_DUNGEON_COUNTER_TYPE_STAGE)
    if arc and cycle and stage then
        first[#first + 1] = string.format("Arc %d-%d-%d", arc, cycle, stage)
    end

    local second = {}
    local score = GetEndlessDungeonScore()
    if type(score) == "number" then second[#second + 1] = "Score: " .. Commas(score) end
    local threads = GetThreads()
    if threads then second[#second + 1] = "Threads: " .. threads end

    local sep = "     "
    local rankText = IAVT.RankText()
    local function WithRank(text)
        return text .. "\n" .. rankText
    end
    if duo then
        for _, text in ipairs(second) do first[#first + 1] = text end
        return WithRank(table.concat(first, sep))
    end
    local text = table.concat(first, sep)
    if #second > 0 then text = text .. "\n" .. table.concat(second, sep) end
    return WithRank(text)
end

-- "@Poppykap" -> "Poppykap"
local function ShortName(name)
    return (string.gsub(name, "^@", ""))
end

---------------------------------------------------------------- run timer
local function FormatTime(ms)
    local total = math.floor(ms / 1000)
    local h = math.floor(total / 3600)
    local m = math.floor((total % 3600) / 60)
    local sec = total % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, sec) end
    return string.format("%d:%02d", m, sec)
end

-- Elapsed run time in ms, taken only from the game's own run clock (survives /reloadui and relogging).
local function RunElapsedMs()
    if IsEndlessDungeonCompleted() then
        local final = GetEndlessDungeonFinalRunTimeMilliseconds()
        if final and final > 0 then return final end
    end

    local startMs = GetEndlessDungeonStartTimeMilliseconds()
    if startMs and startMs > 0 then
        -- the game does not say which clock this uses, so take whichever gives a believable time
        local candidates = { GetGameTimeMilliseconds() - startMs, GetTimeStamp() * 1000 - startMs }
        for _, e in ipairs(candidates) do
            if e >= 0 and e < 24 * 3600 * 1000 then return e end
        end
    end
    return nil
end

-- Window background opacity (0.1 - 1.0), set with the slider along the bottom edge.
function IAVT.SetOpacity(a)
    a = math.max(OPACITY_MIN, math.min(OPACITY_MAX, a))
    SV().alpha = a
    if not win then return end
    win.bg:SetCenterColor(0, 0, 0, a)
    win.slider.knob:ClearAnchors()
    win.slider.knob:SetAnchor(CENTER, win.slider.track, LEFT, (a - OPACITY_MIN) / (OPACITY_MAX - OPACITY_MIN) * (win.slider.w or 100), 0)
end

function IAVT.SetScale(v)
    v = math.max(0.5, math.min(2.0, v))
    SV().scale = v
    if win then win:SetScale(v) end
end

-- Put the window's top-left corner at (x, y), correcting for any scale-related offset error.
function IAVT.PlaceWindow(x, y)
    if not win then return end
    local ox, oy = x, y
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
    for i = 1, 3 do
        zo_callLater(function()
            local dx, dy = x - win:GetLeft(), y - win:GetTop()
            if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
                ox, oy = ox + dx, oy + dy
                win:ClearAnchors()
                win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
            end
        end, i * 50)
    end
end

function IAVT.UpdateTimer()
    IAVT.CheckRankGroup()
    if not win or win:IsHidden() or not win.title then return end
    win.title:SetText(BuildTitle(IAVT.lastDuo))
end

---------------------------------------------------------------- timer text
function IAVT.TimeText()
    local ms = RunElapsedMs()
    return ms and FormatTime(ms) or "--:--"
end

local function PartnerInGroup()
    if not partner.name then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetUnitDisplayName(tag) == partner.name then return true end
    end
    return false
end

-- Identifies the current run, so partner data left over from an OLD run is thrown away
local function CurrentRunKey()
    local v = GetEndlessDungeonStartTimeMilliseconds()
    if v and v > 0 then return v end
    return nil
end

local function ValidatePartner()
    local key = CurrentRunKey()
    if partner.runKey and key and partner.runKey ~= key then
        partner = {}
        SV().partner = partner
    end
end

-- Puts one player's name and verse(s) at (x, y). Returns the y just below them.
local function PlaceTop(panel, x, y, nameText, verseIds, width)
    panel.name:SetHidden(false)
    panel.name:SetWidth(width)
    panel.name:SetText(nameText)
    panel.name:ClearAnchors()
    panel.name:SetAnchor(TOPLEFT, win, TOPLEFT, x, y)
    local vy = y + math.max(panel.name:GetTextHeight(), 20) + 2

    panel.verseHeader:SetHidden(false)
    panel.verseHeader:SetText(#verseIds > 0 and "Verse:" or "Verse: none")
    panel.verseHeader:ClearAnchors()
    panel.verseHeader:SetAnchor(TOPLEFT, win, TOPLEFT, x, vy)
    vy = vy + 20

    for i, row in ipairs(panel.verses) do
        local id = verseIds[i]
        if id then
            row.icon:SetTexture(GetAbilityIcon(id))
            row.icon:SetHidden(false)
            row.icon:ClearAnchors()
            row.icon:SetAnchor(TOPLEFT, win, TOPLEFT, x, vy)
            row.label:SetText(GetAbilityName(id))
            row.label:SetWidth(width - VICON - 6)
            row.label:SetHidden(false)
            vy = vy + VICON + 4
        else
            row.icon:SetHidden(true)
            row.label:SetHidden(true)
        end
    end
    return vy
end

-- Puts one player's visions below, in a column per category (Offensive / Defensive / Utility).
-- stackOf(cell) says how many stacks that player has. Returns the bottom y used.
local function PlaceVisions(panel, x, y, stackOf, showAll)
    local bottom = y
    for ci, c in ipairs(panel.cats) do
        local cx = x + (ci - 1) * COLW
        local visible, got = {}, 0
        for _, cell in ipairs(c.cells) do
            local n = stackOf(cell)
            cell.stacks = n
            if n > 0 then got = got + 1 end
            if showAll or n > 0 then
                visible[#visible + 1] = cell
                cell.icon:SetHidden(false)
                if n > 0 then
                    cell.icon:SetDesaturation(0)
                    cell.icon:SetAlpha(1)
                    cell.count:SetText(n > 1 and ("x" .. n) or "")
                else
                    cell.icon:SetDesaturation(1)
                    cell.icon:SetAlpha(0.35)
                    cell.count:SetText("")
                end
            else
                cell.icon:SetHidden(true)
            end
        end

        c.header:SetHidden(false)
        c.header:SetText(string.format("%s\n%d/%d", c.title, got, #c.cells))
        c.header:ClearAnchors()
        c.header:SetAnchor(TOPLEFT, win, TOPLEFT, cx, y)
        for i, cell in ipairs(visible) do
            cell.icon:ClearAnchors()
            cell.icon:SetAnchor(TOPLEFT, win, TOPLEFT, cx + (COLW - ICON) / 2, y + HEAD_H + (i - 1) * (ICON + PAD))
        end
        bottom = math.max(bottom, y + HEAD_H + #visible * (ICON + PAD))
    end
    return bottom
end

local function HidePanel(panel)
    panel.name:SetHidden(true)
    panel.verseHeader:SetHidden(true)
    for _, row in ipairs(panel.verses) do
        row.icon:SetHidden(true)
        row.label:SetHidden(true)
    end
    for _, c in ipairs(panel.cats) do
        c.header:SetHidden(true)
        for _, cell in ipairs(c.cells) do cell.icon:SetHidden(true) end
    end
end

-- Layout, top to bottom:
--   Time / Arc / Score / Threads
--   your name              | your duo partner's name
--   verse                  | verse
--   Offensive Defensive Utility columns of visions, for each of you
function IAVT.Refresh()
    if not win or win:IsHidden() then return end
    local sv = SV()
    local showAll = (sv.mode == "all")

    -- Partner data is kept until a NEW run starts, so it survives them being kicked / relogging.
    ValidatePartner()
    local showPartner = sv.duo ~= false and partner.name ~= nil and partner.visions ~= nil

    IAVT.lastDuo = showPartner
    win.title:SetText(BuildTitle(showPartner))
    local y0 = 10 + math.max(win.title:GetTextHeight(), 18) + 8

    local panelW = #win.panels[1].cats * COLW
    local xMe = 6
    local xPartner = xMe + panelW + PANEL_GAP
    local width
    if showPartner then
        width = math.max(xPartner + panelW + 6, 380)
    else
        width = math.max(xMe + panelW + 6, 250)
    end

    local mine, theirs = win.panels[1], win.panels[2]
    local yVisions = PlaceTop(mine, xMe, y0, ShortName(GetDisplayName()), GetActiveVerses(), panelW)

    if showPartner then
        local label = ShortName(partner.name)
        if not PartnerInGroup() then label = label .. "  (offline)" end
        if partner.mismatch then label = label .. "\n(different vision list: /iascan)" end
        local yTheirs = PlaceTop(theirs, xPartner, y0, label, partner.verses or {}, panelW)
        yVisions = math.max(yVisions, yTheirs)
    else
        HidePanel(theirs)
    end
    yVisions = yVisions + 6

    local bottom = PlaceVisions(mine, xMe, yVisions, function(cell) return GetStacks(cell.id) end, showAll)
    if showPartner then
        local theirBottom = PlaceVisions(theirs, xPartner, yVisions,
            function(cell) return partner.visions[cell.id] or 0 end, showAll)
        bottom = math.max(bottom, theirBottom)
    end

    local height = bottom + 6 + 34 + 20   -- 34 = line showing the hovered vision's name, 20 = opacity slider
    win.localW, win.localH = width, height
    win.slider.w = math.max(width - 110, 40)
    win.slider.track:SetWidth(win.slider.w)
    IAVT.SetOpacity(sv.alpha or 0.65)
    win.hover:SetWidth(width - 44)
    win:SetWidth(width)
    win:SetHeight(height)
end

-- Show or hide the window. It lives in the HUD scenes so it stays on screen during play
-- and tucks away with menus, maps, etc.
local function SetActive(active)
    runActive = active
    if not win then return end
    if not fragment then
        fragment = ZO_SimpleSceneFragment:New(win)
        fragment:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWN then IAVT.Refresh() end
        end)
    end
    if active then
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    else
        HUD_SCENE:RemoveFragment(fragment)
        HUD_UI_SCENE:RemoveFragment(fragment)
    end
    IAVT.Refresh()
end

local function RunIsActive()
    return IsInstanceEndlessDungeon() and IsEndlessDungeonStarted() and not IsEndlessDungeonCompleted()
end

-- Called when a run starts / ends / you zone in. Shows the window while a run is going,
-- hides it when the run is over (no threads left) or you leave the Archive.
function IAVT.UpdateVisibility()
    if not win or SV().auto == false then return end
    SetActive(RunIsActive())
end

---------------------------------------------------------------- duo sharing (LibGroupBroadcast)
-- Optional: only active when the LibGroupBroadcast library is installed.
-- Handler "IAVisionTracker", protocol "IAVTShare", id 270 (block 270-279 reserved on the ESOUI wiki:
-- https://wiki.esoui.com/LibGroupBroadcast_IDs). 271-279 are kept free for future protocols.
local PROTOCOL_ID = 270
local MAX_SENT_VISIONS, MAX_SENT_VERSES = 15, 2    -- per message: keeps each message under the 32 byte limit
local protocol
local pendingSend = false
local sending, sendAgain = false, false      -- a series of messages is going out

-- Both players must number the visions the same way, so we sort the ids.
function IAVT.BuildIndex()
    sortedIds = {}
    for idStr in pairs(SV().catalog) do sortedIds[#sortedIds + 1] = tonumber(idStr) end
    table.sort(sortedIds)
end

-- Returns true if the sender is a real partner (not ourselves)
local function TouchPartner(unitTag)
    local name = GetUnitDisplayName(unitTag)
    if not name or name == "" or name == GetDisplayName() then return false end
    ValidatePartner()
    if partner.name ~= name then
        partner = { name = name }
        SV().partner = partner          -- saved with your settings, so it survives /reloadui
    end
    partner.unitTag = unitTag
    partner.runKey = CurrentRunKey() or partner.runKey
    return true
end

local function OnPartnerData(unitTag, data)
    if not TouchPartner(unitTag) then return end

    partner.mismatch = (data.catalog ~= math.min(#sortedIds, 255))

    -- Visions never disappear during a run, so only ever add or raise. This also stops a
    -- half-loaded partner (just logged back in) from wiping what we already know.
    partner.visions = partner.visions or {}
    for _, e in ipairs(data.entries or {}) do
        local idx, stacks = math.floor(e / 8), e % 8
        local id = sortedIds[idx]
        if id then partner.visions[id] = math.max(partner.visions[id] or 0, stacks) end
    end

    local verses = {}
    for _, id in ipairs(data.abilities or {}) do
        if id > 0 then verses[#verses + 1] = id end
    end
    -- an empty list while we already have one is most likely a partner who is still loading in
    if #verses > 0 or not (partner.verses and #partner.verses > 0) then partner.verses = verses end

    IAVT.Refresh()
end

local function SetupBroadcast()
    local LGB = LibGroupBroadcast       -- optional dependency: nil when the library is not installed
    if not LGB then return end
    -- The library is optional, so a problem on its side must never stop the rest of the addon.
    local ok, err = pcall(function()
        local handler = LGB:RegisterHandler(ADDON)
        handler:SetDisplayName("IA Vision Tracker")
        handler:SetDescription("Shares your Infinite Archive visions and verse with your duo partner.")

        protocol = handler:DeclareProtocol(PROTOCOL_ID, "IAVTShare")
        protocol:AddField(LGB.CreateNumericField("catalog", { minValue = 0, maxValue = 255 }))
        protocol:AddField(LGB.CreateArrayField(
            LGB.CreateNumericField("entries", { minValue = 0, maxValue = 2047 }),
            { maxLength = MAX_SENT_VISIONS }))
        protocol:AddField(LGB.CreateArrayField(
            LGB.CreateNumericField("abilities", { minValue = 0, maxValue = 524287 }),
            { maxLength = MAX_SENT_VERSES }))
        protocol:OnData(OnPartnerData)
        protocol:Finalize({ replaceQueuedMessages = true })
    end)
    if not ok then
        IAVT.lgbError = tostring(err)
        protocol = nil
    end
end

-- Your partner can only be sent a few visions per message, so the full list goes out in chunks,
-- one every 1.6 seconds. They add each chunk to what they already have.
local function SendChunk(chunks, i, verseIds)
    protocol:Send({ catalog = math.min(#sortedIds, 255), entries = chunks[i], abilities = verseIds })
    if chunks[i + 1] then
        zo_callLater(function() SendChunk(chunks, i + 1, verseIds) end, 1600)
    else
        sending = false
        if sendAgain then
            sendAgain = false
            IAVT.QueueBroadcast()
        end
    end
end

local function SendNow()
    pendingSend = false
    if not protocol or SV().duo == false then return end
    if not (IsUnitGrouped("player") and GetGroupSize() >= 2) then return end
    if not RunIsActive() then return end
    if sending then
        sendAgain = true
        return
    end

    local chunks, entries = {}, {}
    for idx, id in ipairs(sortedIds) do
        if idx > 255 then break end
        local n = GetStacks(id)
        if n > 0 then
            entries[#entries + 1] = idx * 8 + math.min(n, 7)
            if #entries >= MAX_SENT_VISIONS then
                chunks[#chunks + 1] = entries
                entries = {}
            end
        end
    end
    if #entries > 0 or #chunks == 0 then chunks[#chunks + 1] = entries end

    local verses, ids = GetActiveVerses(), {}
    for i = 1, math.min(#verses, MAX_SENT_VERSES) do
        if verses[i] <= 524287 then ids[#ids + 1] = verses[i] end
    end

    sending = true
    SendChunk(chunks, 1, ids)
end

-- Called whenever something changes; waits a moment so several changes go out as one message
function IAVT.QueueBroadcast()
    if pendingSend or not protocol then return end
    pendingSend = true
    zo_callLater(SendNow, 1500)
end

-- One player's controls: name, verse rows and a column of vision icons per category.
local function BuildPanel(groups)
    local panel = {}

    panel.name = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    panel.name:SetFont("ZoFontGameBold")
    panel.name:SetMouseEnabled(false)
    panel.name:SetHidden(true)

    panel.verseHeader = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    panel.verseHeader:SetFont("ZoFontGameBold")
    panel.verseHeader:SetMouseEnabled(false)
    panel.verseHeader:SetHidden(true)

    panel.verses = {}
    for i = 1, MAX_VERSES do
        local icon = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
        icon:SetDimensions(VICON, VICON)
        icon:SetHidden(true)
        local label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
        label:SetFont("ZoFontGameSmall")
        label:SetDimensions(120, VICON)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMouseEnabled(false)
        label:SetAnchor(LEFT, icon, RIGHT, 6, 0)
        label:SetHidden(true)
        panel.verses[i] = { icon = icon, label = label }
    end

    panel.cats = {}
    for _, c in ipairs(CATEGORIES) do
        local list = groups[c.key]
        if #list > 0 then
            table.sort(list, function(a, b) return a.name < b.name end)
            local header = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
            header:SetFont("ZoFontGameSmall")
            header:SetMouseEnabled(false)
            header:SetHidden(true)
            local entry = { key = c.key, title = c.title, header = header, cells = {} }
            for _, v in ipairs(list) do
                local icon = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
                icon:SetDimensions(ICON, ICON)
                icon:SetTexture(v.icon)
                icon:SetHidden(true)

                local count = WINDOW_MANAGER:CreateControl(nil, icon, CT_LABEL)
                count:SetMouseEnabled(false)
                count:SetFont("ZoFontGameBold")
                count:SetAnchor(BOTTOMRIGHT, icon, BOTTOMRIGHT, 0, 0)

                entry.cells[#entry.cells + 1] = { id = v.id, icon = icon, count = count,
                                                 name = v.name, catTitle = c.title }
            end
            panel.cats[#panel.cats + 1] = entry
        end
    end
    return panel
end

---------------------------------------------------------------- leaderboard ranking
-- Rank on the Infinite Archive leaderboards (overall and weekly) for the kind of run you are doing,
-- solo or duo (the window says which). The leaderboard ranks runs by score.
--   * In the lobby the addon reads the leaderboard and keeps that data for the whole run.
--   * The window always shows both ranks. During a run they follow your live score: each time it goes
--     up, the rank is worked out again against the lobby data.
--   * After the run the leaderboard is read again and the game's own (new) rank is shown.
local boards = {
    overall = { rank = nil, best = nil, entries = nil },
    weekly = { rank = nil, best = nil, entries = nil },
}
local rankGroupType, lastAnnounced
local snapshotTaken = false        -- true while the lobby data is being kept for a run
local initialRanks = {}            -- ranks from the lobby, to say what changed after the run

local function CurrentGroupType()
    if IsUnitGrouped("player") and GetGroupSize() >= 2 then return ENDLESS_DUNGEON_GROUP_TYPE_DUO end
    return ENDLESS_DUNGEON_GROUP_TYPE_SOLO
end

local function Positive(n)
    if type(n) == "number" and n > 0 then return n end
    return nil
end

local function Frozen()
    return snapshotTaken and RunIsActive()
end

-- the game's own numbers: your rank and the best score behind it
local function ReadPlayerRanks()
    if Frozen() then return end
    local groupType = CurrentGroupType()
    local rank, best = GetEndlessDungeonLeaderboardLocalPlayerInfo(groupType, DEFAULT_ENDLESS_DUNGEON_ID)
    boards.overall.rank, boards.overall.best = Positive(rank), Positive(best)
    rank, best = GetEndlessDungeonOfTheWeekLeaderboardLocalPlayerInfo(groupType)
    boards.weekly.rank, boards.weekly.best = Positive(rank), Positive(best)
    rankGroupType = groupType
end

local function Pack(...)
    return { n = select("#", ...), ... }
end

-- Reads the scores of the listed runs, highest first. The game does not document what these calls
-- return, so the score is taken to be the biggest number in each entry and the result is checked
-- (entry 1 must be rank 1, scores must not go up, and your own entry must show your best score).
-- Anything that does not check out is thrown away, so a wrong guess shows no rank instead of a wrong one.
local function ReadScores(getCount, getEntry, board)
    local scores = {}
    local count = getCount()
    for i = 1, count do
        local values = Pack(getEntry(i))
        local rankValue, score
        for k = 1, values.n do
            local v = values[k]
            if type(v) == "number" then
                if not rankValue then rankValue = v end
                if not score or v > score then score = v end
            end
        end
        if not score then return nil end
        if i == 1 and rankValue ~= 1 then return nil end
        if i > 1 and score > scores[i - 1] then return nil end
        scores[i] = score
    end
    if #scores == 0 then return nil end
    if board.rank and board.best and board.rank <= #scores and scores[board.rank] ~= board.best then return nil end
    return scores
end

local function LoadEntries()
    if Frozen() then return end
    local groupType = CurrentGroupType()
    local id = DEFAULT_ENDLESS_DUNGEON_ID
    local classId = GetUnitClassId("player")
    local readers
    if groupType == ENDLESS_DUNGEON_GROUP_TYPE_DUO then
        readers = {
            overall = { function() return GetNumEndlessDungeonDuoLeaderboardEntries(id) end,
                        function(i) return GetEndlessDungeonDuoLeaderboardEntryInfo(id, i) end },
            weekly = { function() return GetNumEndlessDungeonOfTheWeekDuoLeaderboardEntries() end,
                       function(i) return GetEndlessDungeonOfTheWeekDuoLeaderboardEntryInfo(i) end },
        }
    else
        readers = {
            overall = { function() return GetNumEndlessDungeonSoloLeaderboardEntries(id, classId) end,
                        function(i) return GetEndlessDungeonSoloLeaderboardEntryInfo(id, classId, i) end },
            weekly = { function() return GetNumEndlessDungeonOfTheWeekSoloLeaderboardEntries(classId) end,
                       function(i) return GetEndlessDungeonOfTheWeekSoloLeaderboardEntryInfo(classId, i) end },
        }
    end
    for name, board in pairs(boards) do
        -- pcall: the argument lists above are inferred from the game's own leaderboard code, not documented
        local ok, scores = pcall(ReadScores, readers[name][1], readers[name][2], board)
        board.entries = ok and scores or nil
    end
end

-- Where the run's current score would land on a board, using the lobby data.
local function ProjectedRank(board, score)
    local rank, best = board.rank, board.best
    if not score or score <= 0 or (best and score <= best) then return rank end
    local entries = board.entries
    if not entries then return rank end
    local better = 0
    for _, s in ipairs(entries) do
        if s > score then better = better + 1 else break end
    end
    if better >= #entries then return rank end          -- below every listed run: cannot tell
    local projected = better + 1
    if rank and projected > rank then projected = rank end
    return projected
end

local function RunKind()
    local groupType = rankGroupType or CurrentGroupType()
    return groupType == ENDLESS_DUNGEON_GROUP_TYPE_DUO and "duo" or "solo"
end

-- Text for the title: both ranks, with (solo) or (duo)
function IAVT.RankText()
    local score
    if RunIsActive() then score = GetEndlessDungeonScore() end      -- during a run the rank follows the score
    local kind = RunKind()
    return string.format("Ranking (%s) #%s\nWeekly Ranking (%s) #%s", kind,
        ProjectedRank(boards.overall, score) or "--", kind,
        ProjectedRank(boards.weekly, score) or "--")
end

local function RankWord(now, was)
    if not now then return "--" end
    if was and was ~= now then return string.format("#%d (was #%d)", now, was) end
    return "#" .. now
end

local function Announce(label)
    local finished = (label == "Run finished")
    local text = string.format("%s (%s): Ranking %s, Weekly Ranking %s", label, RunKind(),
        RankWord(boards.overall.rank, finished and initialRanks.overall or nil),
        RankWord(boards.weekly.rank, finished and initialRanks.weekly or nil))
    if text ~= lastAnnounced then
        lastAnnounced = text
        d("[IAVisionTracker] " .. text)
    end
end

-- Asks the game for fresh leaderboard data, then reads it a moment later. Used when you enter the
-- Archive (the lobby data), when you go solo <-> duo in the lobby, and after a run ends.
function IAVT.QueryRanks(label)
    ReadPlayerRanks()
    -- pcall: the argument of this call is not documented (the game's own screen passes the dungeon id)
    pcall(QueryEndlessDungeonLeaderboardData, DEFAULT_ENDLESS_DUNGEON_ID)
    zo_callLater(function()
        ReadPlayerRanks()
        LoadEntries()
        if RunIsActive() and not snapshotTaken then      -- the UI was reloaded in the middle of a run
            snapshotTaken = true
        end
        IAVT.Refresh()
        if label then Announce(label) end
    end, 2500)
end

-- the run starts: keep the lobby data for the whole run
function IAVT.OnRunStarted()
    snapshotTaken = true
    initialRanks = { overall = boards.overall.rank, weekly = boards.weekly.rank }
    IAVT.Refresh()
end

-- the run is over (threads ran out): read the leaderboard again, and once more a bit later
function IAVT.OnRunFinished()
    snapshotTaken = false
    zo_callLater(function() IAVT.QueryRanks("Run finished") end, 3000)
    zo_callLater(function() IAVT.QueryRanks("Run finished") end, 20000)
end

-- called once a second: you went solo <-> duo in the lobby, so the other leaderboard applies
function IAVT.CheckRankGroup()
    if rankGroupType and IsInstanceEndlessDungeon() and not RunIsActive() and CurrentGroupType() ~= rankGroupType then
        IAVT.QueryRanks()
    end
end

-- the game says new leaderboard data arrived
function IAVT.OnLeaderboardData()
    ReadPlayerRanks()
    LoadEntries()
    IAVT.Refresh()
end

-- /iarank : shows what the addon reads from the leaderboards (to check the numbers)
SLASH_COMMANDS["/iarank"] = function()
    ReadPlayerRanks()
    LoadEntries()
    local score = RunIsActive() and GetEndlessDungeonScore() or nil
    d(string.format("[IAVisionTracker] Leaderboard: %s run, score now %s, lobby data %s",
        RunKind(), tostring(GetEndlessDungeonScore()), Frozen() and "kept for this run" or "live"))
    for _, name in ipairs({ "overall", "weekly" }) do
        local b = boards[name]
        d(string.format("  %s: game rank %s, best score %s, listed runs read: %s, shown now: #%s", name,
            tostring(b.rank or "none"), tostring(b.best or "none"), b.entries and #b.entries or "none",
            tostring(ProjectedRank(b, score) or "--")))
        if b.entries then
            d(string.format("     top scores: %s, %s, %s", tostring(b.entries[1]), tostring(b.entries[2]), tostring(b.entries[3])))
        end
    end
end

local function BuildWindow()
    if built then return end
    local sv = SV()

    local groups = {}
    for _, c in ipairs(CATEGORIES) do groups[c.key] = {} end
    local total = 0
    for idStr, v in pairs(sv.catalog) do
        local g = groups[v.bucket] or groups.other
        g[#g + 1] = { id = tonumber(idStr), name = v.name, icon = v.icon }
        total = total + 1
    end
    if total == 0 then return end
    built, builtCount = true, total

    win = WINDOW_MANAGER:CreateTopLevelWindow("IAVT_Window")
    win:SetMovable(false)   -- moving and resizing are done by PollResize below (the engine's own move grabbed the corners too)
    win:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = true end
    end)
    win:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then leftDown = false end
    end)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetWidth(250)
    if sv.pos then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.pos.x, sv.pos.y)
    else
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 200)
    end
    win:SetScale(sv.scale or 1)
    -- Ctrl + mouse wheel over the window (cursor mode) resizes it
    win:SetHandler("OnMouseWheel", function(_, delta)
        if IsControlKeyDown() then IAVT.SetScale((SV().scale or 1) + delta * 0.05) end
    end)

    if sv.pos then IAVT.PlaceWindow(sv.pos.x, sv.pos.y) end

    local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0, 0, 0, sv.alpha or 0.65)
    win.bg = bg
    bg:SetEdgeColor(1, 1, 1, 0.3)
    bg:SetEdgeTexture("", 1, 1, 1)

    win.title = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.title:SetFont("ZoFontGameBold")
    win.title:SetAnchor(TOPLEFT, win, TOPLEFT, 6, 6)

    -- resize grips (bottom-left and bottom-right corners); drag them in cursor mode
    win.grips = {}
    for _, side in ipairs({ "left", "right" }) do
        local g = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
        g:SetDimensions(16, 16)
        g:SetCenterColor(1, 1, 1, 0.45)
        g:SetEdgeColor(1, 1, 1, 0.9)
        g:SetEdgeTexture("", 1, 1, 1)
        g:SetMouseEnabled(false)
        g:SetAnchor(side == "left" and BOTTOMLEFT or BOTTOMRIGHT, win, side == "left" and BOTTOMLEFT or BOTTOMRIGHT, 0, 0)
        win.grips[side] = g
    end

    win.hover = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.hover:SetFont("ZoFontGameSmall")
    win.hover:SetDimensions(120, 32)
    win.hover:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    win.hover:SetMouseEnabled(false)
    win.hover:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 22, -24)

    -- opacity slider along the bottom (drag the knob in cursor mode)
    win.slider = {}
    win.slider.label = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    win.slider.label:SetFont("ZoFontGameSmall")
    win.slider.label:SetText("Opacity")
    win.slider.label:SetMouseEnabled(false)
    win.slider.label:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 24, -5)
    win.slider.track = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    win.slider.track:SetDimensions(100, 4)
    win.slider.track:SetCenterColor(1, 1, 1, 0.35)
    win.slider.track:SetEdgeColor(1, 1, 1, 0.6)
    win.slider.track:SetEdgeTexture("", 1, 1, 1)
    win.slider.track:SetMouseEnabled(false)
    win.slider.track:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 80, -11)
    win.slider.knob = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
    win.slider.knob:SetDimensions(10, 16)
    win.slider.knob:SetCenterColor(1, 1, 1, 0.9)
    win.slider.knob:SetEdgeColor(0, 0, 0, 0.8)
    win.slider.knob:SetEdgeTexture("", 1, 1, 1)
    win.slider.knob:SetMouseEnabled(false)

    -- panel 1 is you, panel 2 is your duo partner (only shown when you have one)
    win.panels = { BuildPanel(groups), BuildPanel(groups) }
end

---------------------------------------------------------------- hover (cursor mode)
-- Press "." (UI/cursor mode) and move the mouse over an icon. Instead of relying on
-- per-control mouse events, we check the cursor position against each icon's box.
local hovered

local function ClearHover()
    hovered = nil
    if win and win.hover then win.hover:SetText("") end
    ZO_Tooltips_HideTextTooltip()
end

local function ShowHover(cell)
    hovered = cell
    local n = cell.stacks or GetStacks(cell.id)
    win.hover:SetText(string.format("%s (%s) x%d", cell.name, cell.catTitle, n))
    ZO_Tooltips_ShowTextTooltip(cell.icon, TOP,
        string.format("%s\n%s  |  Stacks: %d", cell.name, cell.catTitle, n))
end

local function PollHover()
    if not win or win:IsHidden() then
        if hovered then ClearHover() end
        return
    end
    local found
    if SCENE_MANAGER:IsShowing("hudui") then
        local mx, my = GetUIMousePosition()
        for _, panel in ipairs(win.panels) do
            for _, c in ipairs(panel.cats) do
                for _, cell in ipairs(c.cells) do
                    local ic = cell.icon
                    if not ic:IsHidden() then
                        if mx >= ic:GetLeft() and mx <= ic:GetRight() and my >= ic:GetTop() and my <= ic:GetBottom() then
                            found = cell
                        end
                    end
                end
            end
        end
    end
    if found ~= hovered then
        if found then ShowHover(found) else ClearHover() end
    end
end

---------------------------------------------------------------- move + resize (cursor mode)
-- Everything is done by checking the cursor against the window, like the hover code.
--   * drag anywhere on the window  -> move it
--   * drag a bottom corner square  -> resize (scale); the opposite top corner stays put
local rs, mv, sl, prevDown   -- active resize / move / opacity-slider drag, and last tick's mouse button state

-- The slider's on-screen box. The track is measured as width x window scale, so the knob reaches
-- both ends at any window size.
-- The slider's box on screen. Everything is worked out from the window's own screen size and the sizes
-- stored when the window was laid out, so it is right at any window scale.
local function SliderBounds()
    local left, top = win:GetLeft(), win:GetTop()
    local perUnit = (win:GetRight() - left) / math.max(win.localW or 1, 1)      -- screen pixels per window unit
    local x = left + SLIDER_X * perUnit
    local y = top + ((win.localH or 0) - SLIDER_BOTTOM - SLIDER_H) * perUnit
    return x, y, x + (win.slider.w or 100) * perUnit, y + SLIDER_H * perUnit
end

local function OverSlider(mx, my)
    local left, top, right, bottom = SliderBounds()
    return mx >= left - 8 and mx <= right + 8 and my >= top - 10 and my <= bottom + 10
end

local function SetOpacityFromMouse(mx)
    local left, _, right = SliderBounds()
    local frac = (mx - left) / math.max(right - left, 1)
    if frac > 0.97 then frac = 1 elseif frac < 0.03 then frac = 0 end     -- easy to reach both ends
    IAVT.SetOpacity(OPACITY_MIN + frac * (OPACITY_MAX - OPACITY_MIN))
end

local function LeftDown()
    return leftDown
end

local function Inside(c, mx, my, pad)
    pad = pad or 0
    return mx >= c:GetLeft() - pad and mx <= c:GetRight() + pad
        and my >= c:GetTop() - pad and my <= c:GetBottom() + pad
end

function IAVT.StartResize(side)
    if rs or mv or not win then return end
    local mx, my = GetUIMousePosition()
    rs = { side = side, scale = win:GetScale(), left = win:GetLeft(), top = win:GetTop(),
           right = win:GetRight(), mx = mx, my = my }
    win:ClearAnchors()
    if side == "right" then
        rs.ox, rs.oy = rs.left, rs.top
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox, rs.oy = rs.right, rs.top
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    end
end

local function StartMove(mx, my)
    mv = { dx = mx - win:GetLeft(), dy = my - win:GetTop() }
    mv.ox, mv.oy = win:GetLeft(), win:GetTop()
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
end

local function EndDrag()
    if not (rs or mv) then return end
    local sv = SV()
    sv.pos = { x = win:GetLeft(), y = win:GetTop() }
    rs, mv = nil, nil
    IAVT.PlaceWindow(sv.pos.x, sv.pos.y)   -- back to a normal top-left anchor
end

local function PollResize()
    if not win or win:IsHidden() then rs, mv, sl, prevDown = nil, nil, nil, false return end
    local down = LeftDown()
    local mx, my = GetUIMousePosition()
    local pressed = down and not prevDown     -- the moment the button goes down
    prevDown = down

    if not rs and not mv and not sl then
        if pressed then
            if SCENE_MANAGER:IsShowing("hudui") then
                local onGrip
                for side, g in pairs(win.grips) do
                    if Inside(g, mx, my, 2) then onGrip = side break end
                end
                if OverSlider(mx, my) then
                    sl = true
                    SetOpacityFromMouse(mx)
                elseif onGrip then
                    IAVT.StartResize(onGrip)
                elseif Inside(win, mx, my) then
                    StartMove(mx, my)
                end
            end
        end
        return
    end

    if not down then
        if sl then sl = nil else EndDrag() end
        return
    end

    if sl then SetOpacityFromMouse(mx) return end

    if mv then
        -- follow the cursor; correct for any scale-related offset error as we go
        mv.ox = mv.ox + ((mx - mv.dx) - win:GetLeft())
        mv.oy = mv.oy + ((my - mv.dy) - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mv.ox, mv.oy)
        return
    end

    local sx, sy
    if rs.side == "right" then
        sx = (mx - rs.left) / math.max(rs.mx - rs.left, 8)
    else
        sx = (rs.right - mx) / math.max(rs.right - rs.mx, 8)
    end
    sy = (my - rs.top) / math.max(rs.my - rs.top, 8)
    IAVT.SetScale(rs.scale * ((sx + sy) / 2))

    if rs.side == "right" then
        rs.ox = rs.ox + (rs.left - win:GetLeft())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    else
        rs.ox = rs.ox + (rs.right - win:GetRight())
        rs.oy = rs.oy + (rs.top - win:GetTop())
        win:ClearAnchors()
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, rs.ox, rs.oy)
    end
end

---------------------------------------------------------------- catalog scan
-- The game has no "list all visions" function, so we ask it about every ability id
-- and keep the ones it classifies as visions. Runs in small chunks, saved afterwards.
function IAVT.StartScan()
    if scanning then d("[IAVisionTracker] Scan already running.") return end
    scanning = true
    local sv = SV()
    local found, nextId = {}, 1
    d("[IAVisionTracker] Scanning ability list for visions (about 10-20 seconds)...")

    local function step()
        local last = math.min(nextId + SCAN_CHUNK - 1, SCAN_MAX)
        for id = nextId, last do
            local buffType, isAvatar = GetAbilityEndlessDungeonBuffType(id)
            if buffType == ENDLESS_DUNGEON_BUFF_TYPE_VISION then
                local bucket = GetAbilityEndlessDungeonBuffBucketType(id)
                found[tostring(id)] = {
                    name   = GetAbilityName(id),
                    icon   = GetAbilityIcon(id),
                    bucket = BucketKey(bucket),
                    avatar = isAvatar and true or false,
                }
            end
        end
        nextId = last + 1
        if nextId <= SCAN_MAX then
            zo_callLater(step, SCAN_DELAY_MS)
        else
            scanning = false
            local n = 0
            for _ in pairs(found) do n = n + 1 end
            if n == 0 then
                d("[IAVisionTracker] Scan finished but found no visions. Tell the addon author.")
                return
            end
            sv.catalog = found
            IAVT.BuildIndex()
            d(string.format("[IAVisionTracker] Scan done: %d visions found.", n))
            if not built then
                BuildWindow()
                IAVT.UpdateVisibility()
                d("[IAVisionTracker] Done. The window shows automatically during a run (or type /iavt).")
            elseif n ~= builtCount then
                d("[IAVisionTracker] Vision list changed. Type /reloadui to update the window.")
            end
        end
    end
    step()
end

---------------------------------------------------------------- commands
SLASH_COMMANDS["/iavt"] = function()
    if not win then
        d("[IAVisionTracker] No vision list yet. Type /iascan first.")
        return
    end
    SetActive(not runActive)
end

-- /iamode collected | all : compact view (only visions you hold) or full view (with missing ones)
SLASH_COMMANDS["/iamode"] = function(arg)
    local sv = SV()
    if arg == "all" or arg == "collected" then
        sv.mode = arg
    else
        sv.mode = (sv.mode == "all") and "collected" or "all"
    end
    d("[IAVisionTracker] View mode: " .. sv.mode)
    IAVT.Refresh()
end

-- /iaauto on | off : automatically show the window during a run
SLASH_COMMANDS["/iaauto"] = function(arg)
    local sv = SV()
    if arg == "on" then sv.auto = true
    elseif arg == "off" then sv.auto = false
    else sv.auto = not (sv.auto ~= false) end
    d("[IAVisionTracker] Auto show during runs: " .. ((sv.auto ~= false) and "ON" or "OFF"))
end

-- /iascale 0.5-2.0 : resize the whole window (you can also drag a bottom corner in cursor mode)
SLASH_COMMANDS["/iascale"] = function(arg)
    local v = tonumber(arg)
    if not v then
        d(string.format("[IAVisionTracker] Window scale is %.2f. Drag a bottom corner in cursor mode, use /iascale 0.5 to 2.0, or Ctrl+mouse wheel over the window.", SV().scale or 1))
        return
    end
    IAVT.SetScale(v)
    d(string.format("[IAVisionTracker] Window scale: %.2f", SV().scale))
end

-- /iaduo [on|off|clear] : share with / show your duo partner, and show status
SLASH_COMMANDS["/iaduo"] = function(arg)
    local sv = SV()
    if arg == "on" then
        sv.duo = true
    elseif arg == "off" then
        sv.duo = false
    elseif arg == "clear" then
        partner = {}
        sv.partner = partner
        d("[IAVisionTracker] Partner data cleared.")
    end
    d(string.format("[IAVisionTracker] Duo sharing: %s | LibGroupBroadcast: %s | partner: %s",
        (sv.duo ~= false) and "ON" or "OFF",
        LibGroupBroadcast and (protocol and "ready" or "found, but setup failed") or "NOT installed",
        partner.name or "none seen yet"))
    if IAVT.lgbError then d("[IAVisionTracker] setup error: " .. IAVT.lgbError) end
    IAVT.Refresh()
end

SLASH_COMMANDS["/iascan"] = IAVT.StartScan

SLASH_COMMANDS["/iaclear"] = function()
    SV().catalog = {}
    d("[IAVisionTracker] Vision list cleared. Type /reloadui, then /iascan.")
end

-- Prints what the addon currently knows, for troubleshooting
SLASH_COMMANDS["/iastatus"] = function()
    local sv = SV()
    local total, active = 0, 0
    for idStr, v in pairs(sv.catalog) do
        total = total + 1
        local n = GetStacks(tonumber(idStr))
        if n > 0 then
            active = active + 1
            d(string.format("%s | id=%s | stacks=%d | %s", v.name, idStr, n, v.bucket))
        end
    end
    d(string.format("[IAVisionTracker] %d visions in list, %d collected in this run.", total, active))
end

---------------------------------------------------------------- events
local function HookBuffCallback()
    -- arguments: buffType, abilityId, newStacks, previousStacks
    ENDLESS_DUNGEON_MANAGER:RegisterCallback("BuffStackCountChanged", function(buffType, abilityId, stacks)
        if buffType == ENDLESS_DUNGEON_BUFF_TYPE_VERSE and type(abilityId) == "number" then
            trackedVerses[abilityId] = (type(stacks) == "number" and stacks > 0) and stacks or nil
        end
        IAVT.Refresh()
        IAVT.QueueBroadcast()
    end)
end

-- Your partner's name and visions are only kept while the run lasts, then forgotten (privacy).
local function ClearPartner()
    partner = {}
    SV().partner = partner
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    local sv = SV()             -- creates this server's saved data (and migrates older saves)
    partner = sv.partner or {}
    sv.partner = partner
    IAVT.BuildIndex()
    BuildWindow()
    HookBuffCallback()
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_BUFF_STACK_COUNT_UPDATED, function()
        IAVT.Refresh()
        IAVT.QueueBroadcast()
    end)
    local function Later() zo_callLater(IAVT.UpdateVisibility, 500) end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_STARTED, function()
        trackedVerses = {}
        IAVT.OnRunStarted()
        Later()
        IAVT.QueueBroadcast()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_INITIALIZED, Later)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COMPLETED, function()
        ClearPartner()
        Later()
        IAVT.OnRunFinished()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_COUNTER_VALUE_CHANGED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_SCORE_UPDATED, IAVT.Refresh)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_LEADERBOARD_PLAYER_DATA_CHANGED, IAVT.OnLeaderboardData)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ENDLESS_DUNGEON_LEADERBOARD_DATA_RECEIVED, IAVT.OnLeaderboardData)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Hover", 50, PollHover)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Resize", 30, PollResize)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Timer", 1000, IAVT.UpdateTimer)
    EVENT_MANAGER:RegisterForUpdate(ADDON .. "Share", 15000, IAVT.QueueBroadcast)

    local announced = false
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
        if not announced then
            announced = true
            d("[IAVisionTracker] v0.31 loaded. Commands: /iarank  /iavt  /iamode  /iascale  /iaauto  /iaduo  /iascan  /iastatus  /iaclear")
            if next(SV().catalog) == nil then IAVT.StartScan() end
        end
        if IsInstanceEndlessDungeon() then
            IAVT.QueryRanks("In the Archive")                            -- lobby: current leaderboard ranks
        else
            ClearPartner()                                               -- not in the Archive any more
        end
        zo_callLater(IAVT.UpdateVisibility, 500)
        IAVT.QueueBroadcast()
    end)

    SetupBroadcast()            -- last, so nothing above depends on the optional library
end)
