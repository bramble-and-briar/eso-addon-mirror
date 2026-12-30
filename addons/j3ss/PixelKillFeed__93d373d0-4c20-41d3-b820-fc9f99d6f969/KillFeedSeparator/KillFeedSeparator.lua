-- Kill Feed Separator
-- Removes the PvP kill feed from the game chat and shows it in its own pixel window.

KillFeedSeparator = KillFeedSeparator or {}
local KFS = KillFeedSeparator
KFS.name = "KillFeedSeparator"
KFS.version = "1.7.0"

KFS.defaults = {
    enabled = true,
    hideFromChat = true,      -- keep kill lines out of the normal chat
    pvpOnly = true,           -- only show the window in PvP areas
    showInCyrodiil = true,    -- Cyrodiil and Imperial City
    showInBattlegrounds = true,
    clearInBattlegrounds = true, -- start each match with an empty feed
    locked = false,
    filter = "all",           -- all | group | me

    dock = "above",           -- free | above | below | left | right
    x = 40, y = 300,
    width = 460, height = 240,
    scale = 100,              -- percent, resizes everything together

    showTitle = true,
    title = "KILL FEED",
    titleSize = 100,          -- percent
    titleAlign = "center",    -- left | center | right
    showSkull = true,
    skullColor = { 0.95, 0.92, 0.47, 1 },
    titleUnderline = true,
    titleColor = { 0.95, 0.92, 0.47, 1 },
    bgColor = { 0, 0, 0 },
    bgOpacity = 20,           -- percent, 0 = invisible, 100 = solid
    borderColor = { 0, 0, 0 },
    borderOpacity = 100,      -- percent, border and corners
    cornerColor = { 0.98, 0.95, 0.65, 1 },
    showBorder = true,

    textSize = 20,            -- 10 = one screen unit per font pixel
    textColor = { 1, 1, 1, 1 },
    icons = "symbol",         -- symbol | shield | none
    symbolSize = 14,          -- in font pixels (letters are 7 tall)
    adColor = { 1, 0.86, 0.15, 1 },
    epColor = { 1, 0.27, 0.22, 1 },
    dcColor = { 0.25, 0.62, 1, 1 },
    fireColor = { 1, 0.55, 0.15, 1 },
    pitColor = { 0.45, 0.87, 0.3, 1 },
    stormColor = { 0.75, 0.48, 1, 1 },
    showAt = false,           -- show the @ in front of account names
    showLocation = true,
    showTime = false,
    fadeAfter = 0,            -- seconds, 0 = never

    flickerNewest = true,     -- the latest kill
    flickerBombs = true,      -- several kills by one player almost at once
    bombCount = 3,
    bombTime = 2,             -- seconds
    flickerTime = 1,          -- seconds
}

local MIN_W, MIN_H, MAX_W, MAX_H = 100, 40, 1200, 900
local MAX_ENTRIES = 60
local GLYPH_H = 7         -- in font pixels
local TEX, TEX_W, TEX_H = "KillFeedSeparator/pixels.dds", 128, 64
-- Half a flicker. Kept at 3 flashes a second on purpose: faster flashing can
-- be unsafe for people with photosensitive epilepsy.
local FLICKER_MS = 170

local sv
local win, content, titleHolder, titleLine
local frame, cornerParts = {}, {}
local originalFormatter
local previewing = false
local tracker

local entries = {}                    -- kills, oldest first
local rows = {}                       -- wrapped lines made from the entries
local rowControls = {}
local rowSerial, scrollOffset = 0, 0
local dirty = false

---------------------------------------------------------------------------
-- Pixel text
---------------------------------------------------------------------------
local FOLD = {}
for to, list in pairs({
    A = "ÀÁÂÃÄÅàáâãäå", C = "Çç", E = "ÈÉÊËèéêë", I = "ÌÍÎÏìíîï", N = "Ññ",
    O = "ÒÓÔÕÖØòóôõöø", U = "ÙÚÛÜùúûü", Y = "Ýýÿ", SS = "ß", AE = "Ææ", OE = "Œœ",
    ["'"] = "‘’", ["-"] = "–—", [" "] = "\194\160",
}) do
    for char in list:gmatch("[%z\1-\127\194-\244][\128-\191]*") do FOLD[char] = to end
end

-- Returns upper case pixel text, or nil when a name has letters the pixel
-- font does not have (Cyrillic, Chinese, Japanese...)
local function ToPixelText(text)
    text = text:gsub("[\194-\244][\128-\191]*", FOLD):upper()
    for i = 1, #text do
        local c = text:sub(i, i)
        if c ~= " " and not KFS.GLYPHS[c] then return nil end
    end
    return text
end

local function Unit()
    return sv.textSize / 10 * sv.scale / 100
end

-- Size of the box on screen
local function BoxSize()
    return sv.width * sv.scale / 100, sv.height * sv.scale / 100
end

-- Row height grows when the symbols are taller than the letters
local function RowPx()
    if sv.icons == "symbol" then return zo_max(11, sv.symbolSize) end
    return 11
end

local function PixelWidth(text)
    local w = 0
    for i = 1, #text do
        local g = KFS.GLYPHS[text:sub(i, i)]
        w = w + (g and g[3] or 4) + 1
    end
    return w
end

local measureLabel
local function GameFont(scale)
    return string.format("$(BOLD_FONT)|%d|soft-shadow-thin", zo_round(8.5 * Unit() * (scale or 1)))
end

-- A holder owns a pool of glyph textures that get reused for new text
local function NewHolder(parent)
    local c = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    c:SetDimensions(1, 1)
    return { control = c, glyphs = {}, labels = {}, icons = {}, used = 0, usedLabels = 0, usedIcons = 0 }
end

local function DrawGlyph(holder, glyph, px, py, height, color, alpha)
    local u = Unit() * (holder.scale or 1)
    holder.used = holder.used + 1
    local t = holder.glyphs[holder.used]
    if not t then
        t = WINDOW_MANAGER:CreateControl(nil, holder.control, CT_TEXTURE)
        t:SetTexture(TEX)
        t:SetPixelRoundingEnabled(true)
        t:SetDrawLevel(3)
        holder.glyphs[holder.used] = t
    end
    -- one extra pixel on every side for the black outline
    local w, h = glyph[3] + 2, height + 2
    local left, top = glyph[1] - 1, glyph[2] - 1
    t:SetTextureCoords(left / TEX_W, (left + w) / TEX_W, top / TEX_H, (top + h) / TEX_H)
    t:SetDimensions(w * u, h * u)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, holder.control, TOPLEFT, (px - 1) * u, (py - 1) * u)
    t:SetColor(color[1], color[2], color[3], alpha or 1)
    t:SetHidden(false)
end

-- Alliance symbols: white pictures with a black outline, tinted to the faction colour
local function DrawSymbol(holder, path, px, py, size, color)
    local u = Unit()
    holder.usedIcons = holder.usedIcons + 1
    local t = holder.icons[holder.usedIcons]
    if not t then
        t = WINDOW_MANAGER:CreateControl(nil, holder.control, CT_TEXTURE)
        t:SetDrawLevel(3)
        holder.icons[holder.usedIcons] = t
    end
    t:SetTexture(path)
    t:SetDimensions(size * u, size * u)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, holder.control, TOPLEFT, px * u, py * u)
    t:SetColor(color[1], color[2], color[3], 1)
    t:SetHidden(false)
end

local function DrawText(holder, text, px, py, color)
    for i = 1, #text do
        local g = KFS.GLYPHS[text:sub(i, i)]
        if g then DrawGlyph(holder, g, px, py, GLYPH_H, color) end
        px = px + (g and g[3] or 4) + 1
    end
end

local function DrawLabel(holder, text, px, py, color)
    holder.usedLabels = holder.usedLabels + 1
    local l = holder.labels[holder.usedLabels]
    if not l then
        l = WINDOW_MANAGER:CreateControl(nil, holder.control, CT_LABEL)
        l:SetDrawLevel(3)
        holder.labels[holder.usedLabels] = l
    end
    local u = Unit() * (holder.scale or 1)
    l:SetFont(GameFont(holder.scale))
    l:SetText(text)
    l:SetColor(color[1], color[2], color[3], 1)
    l:ClearAnchors()
    l:SetAnchor(TOPLEFT, holder.control, TOPLEFT, px * u, (py - 1) * u)
    l:SetHidden(false)
end

local function BeginDraw(holder)
    holder.used, holder.usedLabels, holder.usedIcons = 0, 0, 0
end

local function EndDraw(holder)
    for i = holder.used + 1, #holder.glyphs do holder.glyphs[i]:SetHidden(true) end
    for i = holder.usedIcons + 1, #holder.icons do holder.icons[i]:SetHidden(true) end
    for i = holder.usedLabels + 1, #holder.labels do holder.labels[i]:SetHidden(true) end
end

---------------------------------------------------------------------------
-- Turning a kill into rows
---------------------------------------------------------------------------
-- Made again on every restyle, so settings also change lines already on screen
local BuildPieces

-- piece = { text=, color=, icon=, space= } ; pieces wrap to a new row when full
local function WrapEntry(entry)
    local u = Unit()
    local maxW = math.floor(BoxSize() / u - 14)
    local x, row = 0, nil
    local function NewRow(indent)
        rowSerial = rowSerial + 1
        row = { serial = rowSerial, entry = entry, pieces = {} }
        rows[#rows + 1] = row
        x = indent
    end
    NewRow(0)
    for _, p in ipairs(BuildPieces(entry)) do
        local pixel = p.text and ToPixelText(p.text)
        local iconW = 0
        if p.icon then iconW = KFS.GLYPHS[p.icon] and 13 or sv.symbolSize + 1 end
        local textW = 0
        if pixel then
            textW = PixelWidth(pixel)
        elseif p.text then
            measureLabel:SetFont(GameFont())
            measureLabel:SetText(p.text)
            textW = math.ceil(measureLabel:GetTextWidth() / u) + 2
        end
        if x > 0 and x + iconW + textW - 1 > maxW and #row.pieces > 0 then
            NewRow(p.icon and 0 or 8)
        end
        while pixel and #pixel > 1 and x + iconW + PixelWidth(pixel) - 1 > maxW do
            pixel = pixel:sub(1, -2) -- tiny window: cut the end off
        end
        row.pieces[#row.pieces + 1] = {
            x = x, icon = p.icon, iconColor = p.iconColor, iconW = iconW,
            pixel = pixel, text = p.text, color = p.color,
        }
        x = x + iconW + textW + 4
    end
end

local function DrawRow(rc, row)
    BeginDraw(rc)
    local mid = math.floor((RowPx() - 9) / 2) -- centres letters on the symbols
    for _, p in ipairs(row.pieces) do
        if p.icon and KFS.GLYPHS[p.icon] then
            DrawGlyph(rc, KFS.GLYPHS[p.icon], p.x, mid, 9, p.iconColor)
        elseif p.icon then
            DrawSymbol(rc, p.icon, p.x - 1, (RowPx() - sv.symbolSize) / 2, sv.symbolSize, p.iconColor)
        end
        if p.pixel then
            DrawText(rc, p.pixel, p.x + p.iconW, mid + 1, p.color)
        elseif p.text then
            DrawLabel(rc, p.text, p.x + p.iconW, mid + 1, p.color)
        end
    end
    EndDraw(rc)
    rc.serial = row.serial
    rc.row = row
end

-- Space for the title, in font pixels
local function HeaderPx()
    if not sv.showTitle then return 5 end
    return 5 + math.ceil(10 * sv.titleSize / 100) + 3
end

local function VisibleRows()
    return zo_max(1, math.floor((select(2, BoxSize()) / Unit() - HeaderPx() - 3) / RowPx()))
end

-- Rows keep their control while they move up, so a new kill only draws itself
local function Render()
    dirty = false
    local u, visible = Unit(), VisibleRows()
    scrollOffset = zo_clamp(scrollOffset, 0, zo_max(0, #rows - visible))
    local last = #rows - scrollOffset
    local first = zo_max(1, last - visible + 1)
    local shown = {}
    for i = first, last do
        local row = rows[i]
        local slot = row.serial % visible + 1
        local rc = rowControls[slot]
        if not rc then
            rc = NewHolder(content)
            rowControls[slot] = rc
        end
        if rc.serial ~= row.serial then DrawRow(rc, row) end
        rc.control:ClearAnchors()
        -- newest line sits at the bottom, like chat
        rc.control:SetAnchor(TOPLEFT, win, BOTTOMLEFT, 7 * u, -(3 + (last - i + 1) * RowPx()) * u)
        shown[slot] = true
    end
    for slot, rc in pairs(rowControls) do
        rc.control:SetHidden(not shown[slot])
        if not shown[slot] then rc.serial, rc.row = nil, nil end
    end
end

local function Rewrap()
    rows = {}
    for _, rc in pairs(rowControls) do rc.serial, rc.row = nil, nil end
    for _, entry in ipairs(entries) do WrapEntry(entry) end
    Render()
end

---------------------------------------------------------------------------
-- Flicker and fade
---------------------------------------------------------------------------
local ticking = false

local function SetBorderColor()
    local c, k, a = sv.borderColor, sv.cornerColor, sv.borderOpacity / 100
    for name, t in pairs(frame) do
        if name ~= "bg" then t:SetColor(c[1], c[2], c[3], a) end
    end
    titleLine:SetColor(c[1], c[2], c[3], a * 0.6)
    for _, t in ipairs(cornerParts) do t:SetColor(k[1], k[2], k[3], a) end
end

local function Tick()
    if dirty then Render() end
    local now = GetFrameTimeMilliseconds()
    local off = math.floor(now / FLICKER_MS) % 2 == 1
    local busy = false

    for _, rc in pairs(rowControls) do
        if rc.row then
            local e = rc.row.entry
            local alpha = 1
            if now < e.flickerEnd then
                busy = true
                if off then alpha = 0.2 end
            elseif sv.fadeAfter > 0 and scrollOffset == 0 and not previewing then
                local over = (now - e.time) / 1000 - sv.fadeAfter
                alpha = zo_clamp(1 - over / 2, 0, 1)
                if alpha > 0 then busy = true end
            end
            if rc.alpha ~= alpha then
                rc.alpha = alpha
                rc.control:SetAlpha(alpha)
            end
        end
    end

    if not busy then -- nothing moving: use no CPU at all
        ticking = false
        EVENT_MANAGER:UnregisterForUpdate(KFS.name .. "Tick")
    end
end

local function StartTicking()
    if ticking then return end
    ticking = true
    EVENT_MANAGER:RegisterForUpdate(KFS.name .. "Tick", 30, Tick)
end

---------------------------------------------------------------------------
-- Kills
---------------------------------------------------------------------------
local function IsMe(displayName)
    return displayName ~= nil and displayName ~= ""
        and UndecorateDisplayName(displayName) == UndecorateDisplayName(GetDisplayName())
end

local function IsInMyGroup(displayName)
    return displayName ~= nil and displayName ~= "" and IsPlayerInGroup(displayName)
end

-- The game reports some deaths twice (once from nearby, once from the map
-- marker). This is the same check the game uses so each death shows once.
local function IsDuplicate(killer, victim, isKillLocation)
    local key = killer .. "___" .. victim
    local mine, other = "L" .. key, "B" .. key
    if isKillLocation then
        mine, other = other, mine
    end
    if tracker:RemoveValue(other) ~= nil then
        return true
    end
    tracker:AddValue(mine)
    return false
end

local function GetName(displayName, characterName)
    local name = ZO_GetPrimaryPlayerName(displayName, characterName) or displayName
    if name then name = name:gsub("|t.-|t", "") end -- platform icons
    if name and not sv.showAt then name = name:gsub("^@", "") end
    return name ~= nil and name ~= "" and name or "?"
end

local SYMBOLS = {
    [ALLIANCE_ALDMERI_DOMINION] = "KillFeedSeparator/ad.dds",
    [ALLIANCE_EBONHEART_PACT] = "KillFeedSeparator/ep.dds",
    [ALLIANCE_DAGGERFALL_COVENANT] = "KillFeedSeparator/dc.dds",
}
local FACTION_COLOR_KEYS = {
    [ALLIANCE_ALDMERI_DOMINION] = "adColor",
    [ALLIANCE_EBONHEART_PACT] = "epColor",
    [ALLIANCE_DAGGERFALL_COVENANT] = "dcColor",
}

-- In Battlegrounds the game sends the team in place of the alliance
local TEAM_SYMBOLS = {
    [BATTLEGROUND_TEAM_FIRE_DRAKES] = "KillFeedSeparator/fire.dds",
    [BATTLEGROUND_TEAM_PIT_DAEMONS] = "KillFeedSeparator/pit.dds",
    [BATTLEGROUND_TEAM_STORM_LORDS] = "KillFeedSeparator/storm.dds",
}
local TEAM_COLOR_KEYS = {
    [BATTLEGROUND_TEAM_FIRE_DRAKES] = "fireColor",
    [BATTLEGROUND_TEAM_PIT_DAEMONS] = "pitColor",
    [BATTLEGROUND_TEAM_STORM_LORDS] = "stormColor",
}

local function GetSideIcon(side, inBattleground)
    if sv.icons == "none" then return nil end
    if sv.icons == "symbol" then
        return (inBattleground and TEAM_SYMBOLS or SYMBOLS)[side] or "shield"
    end
    return "shield"
end

local function GetSideColor(side, inBattleground)
    local key = (inBattleground and TEAM_COLOR_KEYS or FACTION_COLOR_KEYS)[side]
    if key then return sv[key] end
    return sv.textColor -- no team or alliance sent
end

-- Splits the game's sentence "<<1>><<X:2>> defeated <<3>><<X:4>> near <<5>>" into
-- 1 (killer), 3 (victim), plain words, and { words } for the ones before the location
local sentences = {}
local function GetSentence(hasLocation)
    if sentences[hasLocation] then return sentences[hasLocation] end
    local text = GetString(hasLocation and SI_PVP_KILL_FEED_DEATH_AND_LOCATION or SI_PVP_KILL_FEED_DEATH)
    local parts, words = {}, ""
    local function AddWords()
        local trimmed = words:match("^%s*(.-)%s*$")
        if trimmed ~= "" then parts[#parts + 1] = trimmed end
        words = ""
    end
    local position = 1
    while true do
        local first, last, number = text:find("<<[^>]-(%d)>>", position)
        words = words .. text:sub(position, (first or 0) - 1)
        if not first then break end
        number = tonumber(number)
        if number == 5 then
            parts[#parts + 1] = { (words:gsub("^%s+", "")) }
            words = ""
        elseif number == 1 or number == 3 then
            AddWords()
            parts[#parts + 1] = number
        end
        position = last + 1
    end
    AddWords()
    sentences[hasLocation] = parts
    return parts
end

function BuildPieces(e)
    local dim = { sv.textColor[1] * 0.6, sv.textColor[2] * 0.6, sv.textColor[3] * 0.6 }
    local pieces = {}
    local function AddName(name, char, side)
        local color = GetSideColor(side, e.inBattleground)
        pieces[#pieces + 1] = {
            text = GetName(name, char), color = color,
            icon = GetSideIcon(side, e.inBattleground), iconColor = color,
        }
    end

    if sv.showTime then
        pieces[#pieces + 1] = { text = e.clock, color = dim }
    end
    -- Built from the game's own kill feed sentence, so the wording always matches it
    local hasLocation = sv.showLocation and e.location ~= nil and e.location ~= ""
    for _, part in ipairs(GetSentence(hasLocation)) do
        if part == 1 then AddName(e.kName, e.kChar, e.kSide)
        elseif part == 3 then AddName(e.vName, e.vChar, e.vSide)
        elseif type(part) == "table" then -- the words that belong to the location ("near Bruma")
            pieces[#pieces + 1] = { text = part[1] .. zo_strformat("<<1>>", e.location), color = sv.textColor }
        else
            pieces[#pieces + 1] = { text = part, color = sv.textColor }
        end
    end
    return pieces
end

-- One kill in, one line out
local function AddKill(location, kName, kChar, kSide, vName, vChar, vSide, inBattleground)
    local mine = IsMe(kName) or IsMe(vName)
    if sv.filter == "me" and not mine then return end
    if sv.filter == "group" and not mine and not IsInMyGroup(kName) and not IsInMyGroup(vName) then return end

    local now = GetFrameTimeMilliseconds()
    local flickerEnd = now + sv.flickerTime * 1000
    local previous = entries[#entries]
    if previous and not previous.bomb then previous.flickerEnd = 0 end -- only the newest one flickers
    local entry = {
        location = location, inBattleground = inBattleground, clock = string.sub(GetTimeString(), 1, 5),
        kName = kName, kChar = kChar, kSide = kSide, vName = vName, vChar = vChar, vSide = vSide,
        time = now, flickerEnd = sv.flickerNewest and flickerEnd or 0,
        killer = kName ~= vName and kName or nil,
    }

    -- Bomb: one player gets several kills almost at once, so all of them flicker
    if sv.flickerBombs and entry.killer then
        local bomb = { entry }
        for i = #entries, 1, -1 do
            local e = entries[i]
            if now - e.time > sv.bombTime * 1000 then break end
            if e.killer == entry.killer then bomb[#bomb + 1] = e end
        end
        if #bomb >= sv.bombCount then
            for _, e in ipairs(bomb) do e.bomb, e.flickerEnd = true, flickerEnd end
        end
    end

    entries[#entries + 1] = entry
    local before = #rows
    WrapEntry(entry)
    if scrollOffset > 0 then scrollOffset = scrollOffset + #rows - before end -- keep my place
    if #entries > MAX_ENTRIES then
        local old = table.remove(entries, 1)
        while rows[1] and rows[1].entry == old do table.remove(rows, 1) end
    end
    -- Many kills in the same moment are drawn once
    dirty = true
    StartTicking()
end

-- Is the box in use where I am now? When it is not, kills stay in normal chat
local function IsBoxActiveHere()
    if not sv.enabled then return false end
    if IsActiveWorldBattleground() then return sv.showInBattlegrounds end
    if IsPlayerInAvAWorld() then return sv.showInCyrodiil end
    return not sv.pvpOnly
end

local function OnKillFeed(_, location, kName, kChar, kAlliance, _, vName, vChar, vAlliance, _, isKillLocation)
    if not IsBoxActiveHere() then return end
    if IsDuplicate(kName, vName, isKillLocation) then return end
    AddKill(location, kName, kChar, kAlliance, vName, vChar, vAlliance, IsActiveWorldBattleground())
end

function KFS.Test()
    local me, char, mine = GetDisplayName(), GetRawUnitName("player"), GetUnitAlliance("player")
    local AD, EP, DC = ALLIANCE_ALDMERI_DOMINION, ALLIANCE_EBONHEART_PACT, ALLIANCE_DAGGERFALL_COVENANT
    AddKill("Bruma", "@Luna", "Luna^Fx", EP, "@Fox", "Fox^Mx", AD, false)
    AddKill("", "@BallGroupBob", "Bob^Mx", EP, me, char, mine, false)
    AddKill("Bleaker's Outpost", me, char, mine, "@BigSiege", "BigSiege^Mx", EP, false)
end

function KFS.TestBomb()
    local names = { "@Fox", "@SneakyCat", "@BowBuddy", "@BigSiege" }
    for _, name in ipairs(names) do
        AddKill("Bruma", "@Luna", "Luna^Fx", ALLIANCE_EBONHEART_PACT, name, name, ALLIANCE_ALDMERI_DOMINION, false)
    end
end

function KFS.TestBattleground()
    local FIRE, PIT, STORM = BATTLEGROUND_TEAM_FIRE_DRAKES, BATTLEGROUND_TEAM_PIT_DAEMONS, BATTLEGROUND_TEAM_STORM_LORDS
    AddKill("", "@Luna", "Luna^Fx", FIRE, "@Fox", "Fox^Mx", PIT, true)
    AddKill("", "@SneakyCat", "SneakyCat^Fx", PIT, "@BigSiege", "BigSiege^Mx", STORM, true)
    AddKill("", "@PixelBlade", "PixelBlade^Mx", STORM, "@Luna", "Luna^Fx", FIRE, true)
end

function KFS.Clear()
    entries, scrollOffset = {}, 0
    Rewrap()
end

---------------------------------------------------------------------------
-- Taking the kill feed out of normal chat
---------------------------------------------------------------------------
local function HookChat()
    if originalFormatter or not CHAT_ROUTER or not CHAT_ROUTER.GetRegisteredMessageFormatters then return end
    local formatters = CHAT_ROUTER:GetRegisteredMessageFormatters()
    originalFormatter = formatters and formatters[EVENT_PVP_KILL_FEED_DEATH]
    if not originalFormatter then return end

    CHAT_ROUTER:RegisterMessageFormatter(EVENT_PVP_KILL_FEED_DEATH, function(...)
        if sv.hideFromChat and IsBoxActiveHere() then
            return nil -- no text = nothing is added to chat
        end
        return originalFormatter(...)
    end)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function NewBlock(level)
    local t = WINDOW_MANAGER:CreateControl(nil, win, CT_TEXTURE)
    t:SetPixelRoundingEnabled(true)
    t:SetDrawLevel(level)
    return t
end

local function CreateWindow()
    win = WINDOW_MANAGER:CreateTopLevelWindow("KillFeedSeparatorWindow")
    win:SetHidden(true)
    win:SetClampedToScreen(true)
    win:SetMouseEnabled(true)
    win:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)

    frame.bg = NewBlock(0)
    for _, name in ipairs({ "bottom", "right", "top", "left" }) do frame[name] = NewBlock(1) end
    titleLine = NewBlock(1)
    for i = 1, 12 do cornerParts[i] = NewBlock(2) end

    content = WINDOW_MANAGER:CreateControl(nil, win, CT_CONTROL)
    content:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    content:SetDimensions(1, 1)
    titleHolder = NewHolder(win)

    measureLabel = WINDOW_MANAGER:CreateControl(nil, win, CT_LABEL)
    measureLabel:SetHidden(true)

    win:SetHandler("OnMouseWheel", function(_, delta)
        scrollOffset = scrollOffset + delta
        Render()
        StartTicking()
    end)

    local function OnChanged()
        sv.dock = "free" -- moved by hand, so stop following the game chat
        sv.x, sv.y = zo_round(win:GetLeft()), zo_round(win:GetTop())
        local s = sv.scale / 100
        sv.width, sv.height = zo_round(win:GetWidth() / s), zo_round(win:GetHeight() / s)
        KFS.ApplyStyle()
    end
    win:SetHandler("OnMoveStop", OnChanged)
    win:SetHandler("OnResizeStop", OnChanged)
end

local function Stretch(t, p1, x1, y1, p2, x2, y2, w, h)
    t:ClearAnchors()
    t:SetAnchor(p1, win, p1, x1, y1)
    t:SetAnchor(p2, win, p2, x2, y2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
end

-- Evens the window out with the game chat: same size, lined up next to it
local function ReadDockPosition()
    if sv.dock == "free" then return end
    local system = ZO_GetChatSystem and ZO_GetChatSystem()
    local chat = system and system.control
    if not chat then return end

    local left, top, w, h = chat:GetLeft(), chat:GetTop(), chat:GetWidth(), chat:GetHeight()
    -- Chat is minimised off screen or not laid out yet: keep the last spot
    if not left or w < 50 or h < 50 or left < -5 or left + w > GuiRoot:GetWidth() + 5 then return end

    sv.width = zo_round(zo_clamp(w, MIN_W, MAX_W))
    sv.height = zo_round(zo_clamp(h, MIN_H, MAX_H))
    local boxW, boxH = BoxSize()
    local screenW, screenH = GuiRoot:GetWidth(), GuiRoot:GetHeight()

    local gapY = IsInGamepadPreferredMode() and 30 or 22
    local gapX = 14
    local x, y = left, top
    if sv.dock == "above" then y = top - boxH - gapY
    elseif sv.dock == "below" then y = top + h + gapY
    elseif sv.dock == "left" then x = left - boxW - gapX
    elseif sv.dock == "right" then x = left + w + gapX end

    -- No room on that side of the screen: go above the chat instead
    if x < 0 or x + boxW > screenW or y + boxH > screenH then
        x, y = left, top - boxH - gapY
    end
    sv.x = zo_round(zo_clamp(x, 0, zo_max(0, screenW - boxW)))
    sv.y = zo_round(zo_clamp(y, 0, zo_max(0, screenH - boxH)))
end

function KFS.ApplyLayout()
    local w, h = sv.width, sv.height
    ReadDockPosition()
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.x, sv.y)
    local s = sv.scale / 100
    win:SetDimensionConstraints(MIN_W * s, MIN_H * s, MAX_W * s, MAX_H * s)
    win:SetDimensions(BoxSize())
    if w ~= sv.width or h ~= sv.height or KFS.drawnW ~= sv.width or KFS.drawnH ~= sv.height or KFS.drawnScale ~= sv.scale then
        KFS.ApplyStyle()
    end
end

function KFS.ApplyStyle()
    KFS.drawnW, KFS.drawnH, KFS.drawnScale = sv.width, sv.height, sv.scale
    local u = Unit()

    Stretch(frame.bg, TOPLEFT, 0, 0, BOTTOMRIGHT, 0, 0)
    Stretch(frame.top, TOPLEFT, 0, 0, TOPRIGHT, 0, 0, nil, u)
    Stretch(frame.bottom, BOTTOMLEFT, 0, 0, BOTTOMRIGHT, 0, 0, nil, u)
    Stretch(frame.left, TOPLEFT, 0, 0, BOTTOMLEFT, 0, 0, u)
    Stretch(frame.right, TOPRIGHT, 0, 0, BOTTOMRIGHT, 0, 0, u)
    local lineY = (HeaderPx() - 4) * u
    Stretch(titleLine, TOPLEFT, u, lineY, TOPRIGHT, -u, lineY, nil, u)

    frame.bg:SetColor(sv.bgColor[1], sv.bgColor[2], sv.bgColor[3], sv.bgOpacity / 100)
    for name, t in pairs(frame) do
        if name ~= "bg" then t:SetHidden(not sv.showBorder) end
    end
    -- Small stepped triangle in each corner
    local i = 0
    for _, corner in ipairs({ TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT }) do
        for _, size in ipairs({ { 3, 1 }, { 2, 2 }, { 1, 3 } }) do
            i = i + 1
            local t = cornerParts[i]
            t:ClearAnchors()
            t:SetAnchor(corner, win, corner, 0, 0)
            t:SetDimensions(size[1] * u, size[2] * u)
            t:SetHidden(not sv.showBorder)
        end
    end
    titleLine:SetHidden(not (sv.showTitle and sv.titleUnderline))

    BeginDraw(titleHolder)
    if sv.showTitle then
        local scale = sv.titleSize / 100
        titleHolder.scale = scale
        local boxPx = BoxSize() / (u * scale)
        local margin = 7 / scale
        local skullW = sv.showSkull and 12 or 0
        local pixel = ToPixelText(sv.title)
        local textW
        if pixel then
            while #pixel > 0 and skullW + PixelWidth(pixel) - 1 > boxPx - margin * 2 do
                pixel = pixel:sub(1, -2) -- too long for the box: cut the end off
            end
            textW = PixelWidth(pixel) - 1
        else
            measureLabel:SetFont(GameFont(scale))
            measureLabel:SetText(sv.title)
            textW = measureLabel:GetTextWidth() / (u * scale)
        end
        local free = boxPx - skullW - textW
        local x = margin
        if sv.titleAlign == "center" then x = zo_max(margin, math.floor(free / 2))
        elseif sv.titleAlign == "right" then x = zo_max(margin, free - margin) end

        titleHolder.control:ClearAnchors()
        titleHolder.control:SetAnchor(TOPLEFT, win, TOPLEFT, x * u * scale, 4 * u)
        if sv.showSkull then DrawGlyph(titleHolder, KFS.GLYPHS.skull, 0, 0, 9, sv.skullColor) end
        if pixel then
            DrawText(titleHolder, pixel, skullW, 1, sv.titleColor)
        else
            DrawLabel(titleHolder, sv.title, skullW, 1, sv.titleColor)
        end
    end
    EndDraw(titleHolder)
    SetBorderColor()

    win:SetMovable(not sv.locked)
    win:SetResizeHandleSize(sv.locked and 0 or 8)
    Rewrap()
    StartTicking()
end

function KFS.UpdateVisibility()
    local show
    if previewing then
        show = true
    else
        local onHud = false
        for _, scene in ipairs(KFS.scenes) do
            if scene:IsShowing() then onHud = true end
        end
        show = onHud and IsBoxActiveHere()
    end
    win:SetDrawTier(previewing and DT_HIGH or DT_LOW)
    win:SetHidden(not show)
end

function KFS.SetPreview(on)
    previewing = on
    KFS.ApplyLayout()
    KFS.UpdateVisibility()
    if on and #entries == 0 then KFS.Test() end
    StartTicking() -- brings faded lines back while previewing
end

function KFS.IsPreviewing()
    return previewing
end

function KFS.GetSettings()
    return sv
end

function KFS.SetScale(percent)
    sv.scale = zo_clamp(zo_round(percent), 20, 300)
    KFS.ApplyLayout()
end

-- window = kill feed only in its own box, chat = only in zone chat, both = both
function KFS.GetMode()
    if not sv.enabled then return "chat" end
    return sv.hideFromChat and "window" or "both"
end

function KFS.SetMode(mode)
    sv.enabled = mode ~= "chat"
    sv.hideFromChat = mode ~= "both"
    KFS.UpdateVisibility()
end

function KFS.ResetPosition()
    sv.scale = KFS.defaults.scale
    sv.dock = KFS.defaults.dock
    sv.x, sv.y = KFS.defaults.x, KFS.defaults.y
    sv.width, sv.height = KFS.defaults.width, KFS.defaults.height
    KFS.ApplyLayout()
end

---------------------------------------------------------------------------
-- Start up
---------------------------------------------------------------------------
local function OnSceneChange(_, newState)
    if newState == SCENE_SHOWING then
        previewing = false
        KFS.ApplyLayout() -- the game chat may have been moved
        KFS.UpdateVisibility()
    elseif newState == SCENE_HIDDEN or newState == SCENE_HIDING then
        KFS.UpdateVisibility()
    end
end

local wasInBattleground = false
local function OnPlayerActivated()
    HookChat() -- done here so chat add-ons have finished loading
    local inBattleground = IsActiveWorldBattleground()
    if sv.clearInBattlegrounds and (inBattleground or wasInBattleground) then KFS.Clear() end
    wasInBattleground = inBattleground
    KFS.ApplyLayout()
    KFS.UpdateVisibility()
end

local function OnSlash(text)
    text = string.lower(text or "")
    if text == "test" then
        KFS.Test()
    elseif text == "bomb" then
        KFS.TestBomb()
    elseif text == "bg" then
        KFS.TestBattleground()
    elseif text == "lock" then
        sv.locked = not sv.locked
        KFS.ApplyStyle()
        CHAT_ROUTER:AddSystemMessage("Kill Feed Separator: " .. (sv.locked and "locked" or "unlocked"))
    elseif text == "clear" then
        KFS.Clear()
    elseif text == "show" then
        KFS.SetPreview(not previewing)
    elseif text:match("^size%s+%d+") then
        KFS.SetScale(tonumber(text:match("%d+")))
    elseif text:match("^opacity%s+%d+") then
        sv.bgOpacity = zo_clamp(tonumber(text:match("%d+")), 0, 100)
        KFS.ApplyStyle()
    elseif text == "window" or text == "chat" or text == "both" then
        KFS.SetMode(text)
    elseif text == "reset" then
        KFS.ResetPosition()
    else
        CHAT_ROUTER:AddSystemMessage("Kill Feed Separator: /killfeed show, test, bomb, bg, lock, clear, reset, size 60, opacity 40, window, chat or both")
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= KFS.name then return end
    EVENT_MANAGER:UnregisterForEvent(KFS.name, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("KillFeedSeparator_SV", 3, nil, KFS.defaults)
    tracker = ZO_RecurrenceTracker:New(10000, 10000)

    -- 1.6 and older kept the opacity inside the colours
    if not sv.opacityMoved then
        sv.opacityMoved = true
        sv.bgOpacity = zo_round((sv.bgColor[4] or KFS.defaults.bgOpacity / 100) * 100)
        sv.borderOpacity = zo_round((sv.borderColor[4] or 1) * 100)
    end

    -- Screens the box shows on. Siege weapons and looting have their own.
    KFS.scenes = {}
    for _, name in ipairs({ "HUD_SCENE", "HUD_UI_SCENE", "SIEGE_BAR_SCENE", "SIEGE_BAR_UI_SCENE", "LOOT_SCENE" }) do
        if _G[name] then KFS.scenes[#KFS.scenes + 1] = _G[name] end
    end

    CreateWindow()
    KFS.ApplyStyle()
    KFS.ApplyLayout()
    KFS.CreateSettings()

    for _, scene in ipairs(KFS.scenes) do
        scene:RegisterCallback("StateChange", OnSceneChange)
    end
    EVENT_MANAGER:RegisterForEvent(KFS.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(KFS.name, EVENT_PVP_KILL_FEED_DEATH, OnKillFeed)
    EVENT_MANAGER:RegisterForEvent(KFS.name, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        KFS.ApplyStyle()
        KFS.ApplyLayout()
    end)
    SLASH_COMMANDS["/killfeed"] = OnSlash
end

EVENT_MANAGER:RegisterForEvent(KFS.name, EVENT_ADD_ON_LOADED, OnLoaded)
