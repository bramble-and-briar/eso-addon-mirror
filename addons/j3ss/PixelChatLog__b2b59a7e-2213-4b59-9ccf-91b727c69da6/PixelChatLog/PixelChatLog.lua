-- Pixel Chat Log
-- Shows chat in a see-through pixel box and tucks the standard chat window away.
PixelChatLog = PixelChatLog or {}
local P = PixelChatLog
P.name = "PixelChatLog"

local FONT_TEX = "PixelChatLog/art/font.dds"
local ICON_TEX = "PixelChatLog/art/icons.dds"
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local ADVANCE = 6       -- font pixels from one letter to the next
local MARGIN = 7        -- font pixels between the border and the words
local INDENT = 8        -- wrapped lines step in by this much
local MAX_ENTRIES = 300 -- messages kept for scrolling back
local MAX_SAVED = 100   -- messages kept through a /reloadui

-- The colours and icons from the kill feed
local ALLIANCE_COLOR = {
    [ALLIANCE_ALDMERI_DOMINION] = { 1, 0.867, 0.149 },
    [ALLIANCE_EBONHEART_PACT] = { 1, 0.267, 0.220 },
    [ALLIANCE_DAGGERFALL_COVENANT] = { 0.251, 0.620, 1 },
}
local ALLIANCE_ICON = {
    [ALLIANCE_ALDMERI_DOMINION] = "EAGLE",
    [ALLIANCE_EBONHEART_PACT] = "DRAGON",
    [ALLIANCE_DAGGERFALL_COVENANT] = "LION",
}
local WHITE = { 1, 1, 1 }

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
local function BuildDefaults()
    local pad = IsConsoleUI() or IsInGamepadPreferredMode()
    return {
        enabled = true,
        hideStandard = true,
        showInMenus = not pad,
        unlocked = false,
        x = pad and 98 or 1,        -- percent across the free space
        y = pad and 72 or 88,       -- percent down the free space
        size = 100,                 -- percent, scales the whole box
        letters = 44,               -- how many letters fit on a line
        rows = 9,
        lineHeight = 14,
        fadeAfter = 0,              -- seconds, 0 = never
        showTitle = true,
        titleText = "CHAT",
        titleIcon = true,
        titleAlign = "Center",
        titleScale = 1,
        showTabs = true,
        tab = "all",
        whispersEverywhere = true,
        pixelTyping = true,
        typingBar = true,           -- keep the typing bar on screen when not typing
        keepHistory = true,
        titleColor = { 0.976, 0.949, 0.647, 1 },
        background = { 0, 0, 0, 0.2 },
        border = { 0, 0, 0, 1 },
        corners = { 0.976, 0.949, 0.647, 1 },
        messageColor = { 1, 1, 1, 1 },
        messageStyle = "Whispers only",
        systemColor = { 1, 1, 1, 1 },
        newEffect = "Glow and slide",
        newColor = { 0.976, 0.949, 0.647, 0.35 },
        newSeconds = 2,
        whisperColor = { 0.56, 0.84, 1, 1 },
        whisperTint = true,
        glowColor = { 0.56, 0.84, 1, 0.18 },
        textBack = "Off",           -- a strip behind each line of words
        textBackColor = { 0, 0, 0, 0.5 },
        smallLetters = false,
        guildTags = true,
        guildTabs = true,
        nameColor = "Alliance",
        allianceIcons = true,
        tags = "Names",
        nameStyle = "Game setting",
        timestamps = false,
        say = true, yell = true, zone = true, group = true, whisper = true, emote = true,
        guild1 = true, guild2 = true, guild3 = true, guild4 = true, guild5 = true,
        npc = false, system = true,
        -- kills, guildColor1-5 and chatColor_* are filled in later
    }
end

---------------------------------------------------------------------------
-- Turning text into pixel letters
---------------------------------------------------------------------------
local FOLD, SMALL = {}, {} -- SMALL is used on top of FOLD when small letters are on
do
    local groups = {
        A = "ÀÁÂÃÄÅĀĂĄàáâãäåāăą", C = "ÇĆČçćč", D = "ĎĐÐďđð", E = "ÈÉÊËĒĖĘĚèéêëēėęě",
        G = "ĞğĢģ", I = "ÌÍÎÏĪĮİìíîïīįı", K = "Ķķ", L = "ŁĻĽłļľ", N = "ÑŃŅŇñńņň",
        O = "ÒÓÔÕÖØŌŐòóôõöøōő", R = "ŔŘŕř", S = "ŚŞŠȘśşšș", T = "ŢŤȚţťț",
        U = "ÙÚÛÜŪŮŰŲùúûüūůűų", W = "Ŵŵ", Y = "ÝŸýÿ", Z = "ŹŻŽźżž",
        ["'"] = "’‘´ʼ", ['"'] = "“”„«»", ["-"] = "–—‐‑−", ["•"] = "·●", ["♥"] = "❤♡", ["★"] = "☆",
    }
    for to, list in pairs(groups) do
        local all = {}
        for ch in list:gmatch("[\194-\244][\128-\191]*") do FOLD[ch] = to; all[#all + 1] = ch end
        if to:match("%u") then -- the second half of each list is the small letters
            for i = #all / 2 + 1, #all do SMALL[all[i]] = to:lower() end
        end
    end
    FOLD["ß"] = "SS"; FOLD["ẞ"] = "SS"; FOLD["æ"] = "AE"; FOLD["Æ"] = "AE"
    FOLD["œ"] = "OE"; FOLD["Œ"] = "OE"; FOLD["…"] = "..."
    FOLD["\194\160"] = " "; FOLD["\t"] = " "; FOLD["\226\128\139"] = ""
    SMALL["ß"], SMALL["æ"], SMALL["œ"] = "ss", "ae", "oe"
    for i = 97, 122 do SMALL[string.char(i)] = string.char(i) end
    for i = 97, 122 do FOLD[string.char(i)] = string.char(i - 32) end
end

local px = 1            -- size of one font pixel in UI units
local measure           -- hidden label, measures words the pixel font has no letters for

local function FallbackFont()
    local face = IsInGamepadPreferredMode() and "$(GAMEPAD_MEDIUM_FONT)" or "$(CHAT_FONT)"
    return string.format("%s|%d|thick-outline", face, max(8, floor(9 * px + 0.5)))
end

-- Adds the text to a list of words. Each word holds letters and symbols that stay together.
local function AddText(words, text, color, link)
    local word = words[#words]
    local function NewWord() word = { w = 0 }; words[#words + 1] = word end
    if not word or word.space or word.newline then NewWord() end
    local pending, count = nil, 0
    local function Flush()
        if pending then
            measure:SetText(pending)
            local w = ceil(measure:GetTextWidth() / px) + 1
            word[#word + 1] = { label = pending, c = color, link = link, w = w }
            word.w = word.w + w
            pending, count = nil, 0
        end
    end
    for ch in text:gmatch("[\1-\127\194-\244][\128-\191]*") do
        local mapped = P.sv.smallLetters and SMALL[ch] or FOLD[ch] or ch
        if mapped == " " or mapped == "\n" then
            Flush()
            words[#words + 1] = mapped == " " and { space = true, w = ADVANCE, link = link } or { newline = true, w = 0 }
            NewWord()
        elseif P.GLYPH[mapped] then
            Flush()
            word[#word + 1] = { g = P.GLYPH[mapped], c = color, link = link, w = ADVANCE }
            word.w = word.w + ADVANCE
        elseif #mapped > 1 and mapped:byte(1) < 128 then -- AE, SS, ...
            Flush()
            for one in mapped:gmatch(".") do
                word[#word + 1] = { g = P.GLYPH[one], c = color, link = link, w = ADVANCE }
                word.w = word.w + ADVANCE
            end
        elseif mapped ~= "" and mapped:byte(1) >= 194 then
            -- Cyrillic, Chinese, Japanese and so on: drawn with the game's own font
            pending = (pending or "") .. ch
            count = count + 1
            if count >= 8 then Flush(); NewWord() end
        end
    end
    Flush()
end

local function AddIcon(words, key)
    local m = P.ICON[key]
    if not m then return end
    local word = words[#words]
    if not word or word.space or word.newline then word = { w = 0 }; words[#words + 1] = word end
    word[#word + 1] = { icon = key, c = WHITE, w = 15 }
    word.w = word.w + 15
end

local function AddTexture(words, path)
    local word = words[#words]
    if not word or word.space or word.newline then word = { w = 0 }; words[#words + 1] = word end
    word[#word + 1] = { tex = path, c = WHITE, w = 13 }
    word.w = word.w + 13
end

-- The name to show for a link when the message carries none
local function LinkText(link)
    local kind = link:match("^|H%d*:?(%a+)")
    local name
    if kind == "item" then
        name = GetItemLinkName(link)
    elseif kind == "achievement" then
        name = GetAchievementNameFromLink(link)
    elseif kind == "collectible" then
        name = GetCollectibleName(GetCollectibleIdFromLink(link) or 0)
    elseif kind == "quest_item" then
        name = GetQuestItemNameFromLink(link)
    end
    name = name and name ~= "" and zo_strformat("<<1>>", name) or "LINK"
    return "[" .. name .. "]", kind
end

local function LinkColor(link, kind, color)
    if kind == "item" then
        local def = GetItemQualityColor(GetItemLinkDisplayQuality(link))
        if def then return { def:UnpackRGB() } end
    elseif kind == "achievement" or kind == "collectible" or kind == "quest_item" then
        return { 0.976, 0.949, 0.647 }
    end
    return color
end

-- Reads the game's own markup: |cRRGGBB colours, |H links and |t pictures
function P.AddMarkup(words, text, color)
    local current, i, n = color, 1, #text
    while i <= n do
        local bar = text:find("|", i, true)
        if not bar then AddText(words, text:sub(i), current); return end
        if bar > i then AddText(words, text:sub(i, bar - 1), current) end
        local code = text:sub(bar + 1, bar + 1)
        if code == "c" and text:match("^%x%x%x%x%x%x", bar + 2) then
            local r, g, b = text:match("^(%x%x)(%x%x)(%x%x)", bar + 2)
            current = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
            i = bar + 8
        elseif code == "r" then
            current = color
            i = bar + 2
        elseif code == "H" then
            local s, e, inner = text:find("^|H.-|h(.-)|h", bar)
            if s then
                local link = text:sub(s, e)
                local shown, kind = LinkText(link)
                if inner ~= "" then shown = inner end
                AddText(words, shown, LinkColor(link, kind, current), link)
                i = e + 1
            else
                i = bar + 2
            end
        elseif code == "t" then
            local _, e, path = text:find("^|t[^:|]*:[^:|]*:([^:|]+)[^|]*|t", bar)
            if e then AddTexture(words, path); i = e + 1 else i = bar + 2 end
        elseif code == "u" then
            local _, e = text:find("^|u[^|]*|u", bar)
            i = (e or bar + 1) + 1
        elseif code == "|" then
            AddText(words, "|", current)
            i = bar + 2
        else
            i = bar + 2
        end
    end
end

-- Splits words into lines that fit
function P.Wrap(words, limit)
    local lines, line, x = {}, { items = {} }, 0
    local function Break()
        lines[#lines + 1] = line
        line, x = { items = {} }, INDENT
    end
    local function Put(item)
        item = { g = item.g, icon = item.icon, tex = item.tex, label = item.label, c = item.c, link = item.link, w = item.w, x = x }
        line.items[#line.items + 1] = item
        x = x + item.w
    end
    for _, word in ipairs(words) do
        if word.newline then
            Break()
        elseif word.space then
            if #line.items > 0 then x = x + ADVANCE end
        elseif #word > 0 then
            if x + word.w > limit and #line.items > 0 and (word.w <= limit - INDENT or x > limit / 2) then Break() end
            for _, item in ipairs(word) do
                if x + item.w > limit and #line.items > 0 then Break() end
                Put(item)
            end
        end
    end
    if #line.items > 0 or #lines == 0 then lines[#lines + 1] = line end
    return lines
end

---------------------------------------------------------------------------
-- The box
---------------------------------------------------------------------------
local box, view, header, inputHost
local solids = {}
local bar, barRow, barSpot, tagSpot, cursor
local entries, lines = {}, {}
local DrawBar, Animate
local rows, rowOfLine = {}, {}
local scroll, visibleRows, wrapLimit = 0, 8, 40
local typing, lastActivity, scrollTouched = false, 0, 0

local function Solid(key, parent)
    if not solids[key] then
        local t = WM:CreateControl(nil, parent or box, CT_TEXTURE)
        t:SetDrawLayer(DL_BACKGROUND)
        solids[key] = t
    end
    return solids[key]
end

local function PlaceSolid(key, x, y, w, h, c, hidden, parent)
    local t = Solid(key, parent)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, parent or box, TOPLEFT, x * px, y * px)
    t:SetDimensions(w * px, h * px)
    t:SetColor(c[1], c[2], c[3], c[4] or 1)
    t:SetHidden(hidden or false)
end

local function OnWheel(_, delta, ctrl)
    if ctrl then -- Ctrl + mouse wheel changes the size
        P.sv.size = max(P.MIN_SIZE, min(P.MAX_SIZE, P.sv.size + (delta > 0 and 5 or -5)))
        P.Layout()
    else
        P.Scroll(delta > 0 and 2 or -2)
    end
end
P.MIN_SIZE, P.MAX_SIZE = 70, 160

local function StartTyping(channel, target)
    if IgnoreMouseDownEditFocusLoss then IgnoreMouseDownEditFocusLoss() end
    StartChatInput(nil, channel, target)
end

local function NewRow(parent)
    local row = WM:CreateControl(nil, parent, CT_CONTROL)
    row.tex, row.labels, row.spots = {}, {}, {}
    return row
end

-- Draws one line of letters and symbols into a row
local function FillRow(row, line, top, scale)
    local u = px * (scale or 1)
    local nt, nl, ns = 0, 0, 0
    local spotLink, spot
    for _, it in ipairs(line.items) do
        local x = it.x
        if it.label then
            nl = nl + 1
            local l = row.labels[nl]
            if not l then
                l = WM:CreateControl(nil, row, CT_LABEL)
                l:SetDrawLayer(DL_TEXT)
                row.labels[nl] = l
            end
            l:SetFont(FallbackFont())
            l:SetText(it.label)
            l:SetColor(it.c[1], it.c[2], it.c[3], 1)
            l:ClearAnchors()
            l:SetAnchor(LEFT, row, TOPLEFT, x * u, (top + 3.5) * u)
            l:SetHidden(false)
        else
            nt = nt + 1
            local t = row.tex[nt]
            if not t then
                t = WM:CreateControl(nil, row, CT_TEXTURE)
                t:SetDrawLayer(DL_CONTROLS)
                t:SetPixelRoundingEnabled(false) -- keeps letters even at in-between sizes
                row.tex[nt] = t
            end
            local file, l, r, tp, b, w, h, ox, oy
            if it.g then
                local col, rw = it.g % 16, floor(it.g / 16)
                file = FONT_TEX
                l, tp = col * 32 / 512, rw * 48 / 512
                w, h = 7, 11
                r, b = l + 28 / 512, tp + 44 / 512
                ox, oy = -1, top - 1
            elseif it.icon then
                local m = P.ICON[it.icon]
                file = ICON_TEX
                l, tp, r, b = m[1] / 256, m[2] / 64, (m[1] + m[3]) / 256, (m[2] + m[4]) / 64
                w, h = m[3] / 4, m[4] / 4
                ox, oy = 0, floor(top + 3.5 - h / 2 + 0.5)
                ox = floor((13 - w) / 2)
            else
                file = it.tex
                l, r, tp, b, w, h = 0, 1, 0, 1, 11, 11
                ox, oy = 0, top - 2
            end
            if t.file ~= file then t:SetTexture(file); t.file = file end
            t:SetTextureCoords(l, r, tp, b)
            t:SetDimensions(w * u, h * u)
            t:SetColor(it.c[1], it.c[2], it.c[3], 1)
            t:ClearAnchors()
            t:SetAnchor(TOPLEFT, row, TOPLEFT, (x + ox) * u, oy * u)
            t:SetHidden(false)
        end
        -- A clickable patch over names and item links (mouse only)
        if it.link and P.mouse then
            if it.link ~= spotLink then
                ns = ns + 1
                spot = row.spots[ns]
                if not spot then
                    spot = WM:CreateControl(nil, row, CT_CONTROL)
                    spot:SetMouseEnabled(true)
                    spot:SetHandler("OnMouseWheel", OnWheel)
                    spot:SetHandler("OnMouseUp", function(self, button, inside)
                        if not inside or not self.link then return end
                        if type(self.link) == "table" then
                            if self.link.tab then P.SelectTab(self.link.tab, true)
                            else StartTyping(self.link.channel, self.link.target) end
                        else
                            ZO_LinkHandler_OnLinkMouseUp(self.link, button, self)
                        end
                    end)
                    row.spots[ns] = spot
                end
                spot.link, spot.x = it.link, x
                spot:ClearAnchors()
                spot:SetAnchor(TOPLEFT, row, TOPLEFT, x * u, (top - 2) * u)
                spot:SetHidden(false)
            end
            spot:SetDimensions((x + it.w - spot.x) * u, 11 * u)
        end
        spotLink = it.link
    end
    for i = nt + 1, #row.tex do row.tex[i]:SetHidden(true) end
    for i = nl + 1, #row.labels do row.labels[i]:SetHidden(true) end
    for i = ns + 1, #row.spots do row.spots[i]:SetHidden(true); row.spots[i].link = nil end
    -- Colour behind the words: the player's own strip, and the glow on whispers sent to you
    local function Strip(name, level, c, x, w)
        local t = row[name]
        if not c then
            if t then t:SetHidden(true) end
            return
        end
        if not t then
            t = WM:CreateControl(nil, row, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetDrawLevel(level)
            row[name] = t
        end
        t:ClearAnchors()
        t:SetAnchor(TOPLEFT, row, TOPLEFT, x * px, 0)
        t:SetDimensions(w * px, P.sv.lineHeight * px)
        t:SetColor(c[1], c[2], c[3], c[4] or 1)
        t:SetHidden(false)
    end
    local first, last = line.items[1], line.items[#line.items]
    local style = line.entry and first and P.sv.textBack or "Off"
    if style == "Fit the words" then
        Strip("back", 3, P.sv.textBackColor, first.x - 3, last.x + last.w - first.x + 5)
    else
        Strip("back", 3, style == "Full width" and P.sv.textBackColor or nil, -5, wrapLimit + 10)
    end
    Strip("glow", 4, line.tint, -5, wrapLimit + 10)
    if row.fresh then row.fresh:SetHidden(true) end
    row.line = line
end

-- Puts the right lines on screen. Rows already showing a line are moved, not redrawn.
local function Draw()
    if not box or not view then return end
    local pitch = P.sv.lineHeight
    scroll = max(0, min(scroll, max(0, #lines - visibleRows)))
    local last = #lines - scroll
    local first = max(1, last - visibleRows + 1)
    local wanted, free, fresh = {}, {}, false
    for i = first, last do wanted[lines[i]] = true end
    for _, row in ipairs(rows) do
        if not (row.line and wanted[row.line]) then
            if row.line then rowOfLine[row.line] = nil end
            row.line = nil
            row:SetHidden(true)
            free[#free + 1] = row
        end
    end
    local top = ceil((pitch - 7) / 2)
    for i = first, last do
        local line = lines[i]
        local row = rowOfLine[line]
        if not row then
            row = table.remove(free)
            if not row then
                row = NewRow(view)
                rows[#rows + 1] = row
            end
            FillRow(row, line, top)
            rowOfLine[line] = row
        end
        row.offsetY = -(last - i) * pitch * px
        row:SetAlpha(1)
        row:ClearAnchors()
        row:SetAnchor(BOTTOMLEFT, view, BOTTOMLEFT, 0, row.offsetY)
        row:SetDimensions(view:GetWidth(), pitch * px)
        row:SetHidden(false)
        if line.entry.born then fresh = true end
    end
    -- Start only once the new message is really on screen
    if fresh then
        if not P.animating then
            P.animating = true
            EM:RegisterForUpdate("PixelChatLogNew", 16, Animate)
        end
        Animate()
    end
end
P.Draw = Draw

local drawQueued = false
local function QueueDraw()
    if drawQueued then return end
    drawQueued = true
    EM:RegisterForUpdate("PixelChatLogDraw", 50, function()
        EM:UnregisterForUpdate("PixelChatLogDraw")
        drawQueued = false
        Draw()
    end)
end

function P.Scroll(amount)
    scroll = scroll + amount
    scrollTouched = GetFrameTimeSeconds()
    lastActivity = scrollTouched
    P.Wake()
    QueueDraw()
end

-- Which tab a message belongs to
local LOCAL_CHAT = { say = true, yell = true, emote = true, npc = true, zone = true }
local function InTab(entry)
    local tab, key = P.sv.tab, entry.data.key
    return tab == "all" or key == tab or (tab == "zone" and LOCAL_CHAT[key])
        or (key == "whisper" and P.sv.whispersEverywhere)
end

-- The newest message slides in and its glow fades away. Runs only while something is new.
Animate = function()
    local sv, now, busy = P.sv, GetFrameTimeSeconds(), false
    local glow, slide = sv.newEffect:find("[Gg]low") ~= nil, sv.newEffect:find("[Ss]lide") ~= nil
    for _, row in ipairs(rows) do
        local entry = row.line and row.line.entry
        if entry and entry.born then
            local age = now - entry.born
            local left = 1 - age / sv.newSeconds
            if left <= 0 then entry.born, left = nil, 0 else busy = true end
            if glow then
                local t = row.fresh
                if not t then
                    t = WM:CreateControl(nil, row, CT_TEXTURE)
                    t:SetDrawLayer(DL_BACKGROUND)
                    t:SetDrawLevel(5)
                    row.fresh = t
                end
                local c = sv.newColor
                t:ClearAnchors()
                t:SetAnchor(TOPLEFT, row, TOPLEFT, -5 * px, 0)
                t:SetDimensions((wrapLimit + 10) * px, sv.lineHeight * px)
                t:SetColor(c[1], c[2], c[3], (c[4] or 1) * left)
                t:SetHidden(left <= 0)
            end
            if slide then
                local s = max(0, 1 - age / 0.25)
                row:SetAlpha(1 - s * 0.8)
                row:ClearAnchors()
                row:SetAnchor(BOTTOMLEFT, view, BOTTOMLEFT, 12 * s * s * px, row.offsetY or 0)
            end
        end
    end
    if not busy then EM:UnregisterForUpdate("PixelChatLogNew"); P.animating = nil end
end

local function AppendLines(entry)
    local words, tint = P.BUILD[entry.data.k](entry.data)
    local new = P.Wrap(words, wrapLimit)
    for _, line in ipairs(new) do
        line.entry, line.tint = entry, tint
        lines[#lines + 1] = line
    end
    return #new
end

-- Builds every line again, for a new size, colour or tab
local function Rewrap()
    for _, row in ipairs(rows) do row.line = nil end
    lines, rowOfLine = {}, {}
    for _, entry in ipairs(entries) do
        if InTab(entry) then AppendLines(entry) end
    end
    scroll = 0
    Draw()
end
P.Rewrap = Rewrap

local keyCount = {}
local saved -- the messages that survive a /reloadui

-- data is plain text and numbers, so it can be saved and drawn again at any time
function P.AddEntry(data, dontSave, old)
    if not box then return end
    local entry = { data = data }
    entries[#entries + 1] = entry
    keyCount[data.key] = (keyCount[data.key] or 0) + 1
    if saved and not dontSave then
        saved[#saved + 1] = data
        if #saved > MAX_SAVED then table.remove(saved, 1) end
    end
    if #entries > MAX_ENTRIES then
        -- Drop the oldest message of the busiest chat, so zone spam never pushes out whispers
        local busiest
        for key, count in pairs(keyCount) do
            if not busiest or count > keyCount[busiest] then busiest = key end
        end
        for i, old in ipairs(entries) do
            if old.data.key == busiest then
                table.remove(entries, i)
                keyCount[busiest] = keyCount[busiest] - 1
                local keep = {}
                for _, line in ipairs(lines) do
                    if line.entry ~= old then keep[#keep + 1] = line end
                end
                lines = keep
                break
            end
        end
    end
    if InTab(entry) then
        local added = AppendLines(entry)
        if not old and P.sv.newEffect ~= "Off" then
            entry.born = GetFrameTimeSeconds()
        end
        if scroll > 0 then scroll = scroll + added end
        lastActivity = GetFrameTimeSeconds()
        P.Wake()
        QueueDraw()
    else
        P.MarkUnread(data.key)
    end
end

function P.Clear()
    entries, lines, scroll, keyCount = {}, {}, 0, {}
    if saved then for i = #saved, 1, -1 do saved[i] = nil end end
    Draw()
end

local function SetUpHistory()
    local sv = P.sv
    local me, old = GetCurrentCharacterId(), sv.history
    saved = {}
    if sv.keepHistory and type(old) == "table" and old.char == me and GetTimeStamp() - (old.time or 0) < 1800 then
        for _, data in ipairs(old.list or {}) do
            if P.BUILD[data.k] then P.AddEntry(data, false, true) end
        end
    end
    sv.history = { char = me, time = GetTimeStamp(), list = saved }
end

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------
local TABS = {
    { key = "all", long = "ALL", short = "ALL" },
    { key = "zone", long = "ZONE", short = "Z", channel = CHAT_CHANNEL_ZONE },
    { key = "group", long = "GROUP", short = "GRP", channel = CHAT_CHANNEL_PARTY },
    { key = "whisper", long = "WHISPER", short = "W" },
}
for i = 1, 5 do
    TABS[#TABS + 1] = { key = "guild" .. i, long = "G" .. i, short = "G" .. i, channel = _G["CHAT_CHANNEL_GUILD_" .. i], guild = i }
end
local unread = {}
local tabRow

function P.TabColor(tab)
    if tab.key == "all" then return { 1, 1, 1 } end
    if tab.key == "whisper" then return P.sv.whisperColor end
    return P.ChannelColor(tab.channel)
end

local tabsTop, tabsWide = 0, 0
local function DrawTabs()
    local sv = P.sv
    tabRow:SetHidden(not sv.showTabs)
    Solid("tabline"):SetHidden(not sv.showTabs)
    if not sv.showTabs then return end
    local shown = {}
    for _, tab in ipairs(TABS) do
        if tab.key == sv.tab or ((tab.key == "all" or sv[tab.key]) and (not tab.guild or (sv.guildTabs and tab.guild <= GetNumGuilds()))) then shown[#shown + 1] = tab end
    end
    local function Width(field)
        local w = 0
        for _, tab in ipairs(shown) do w = w + #tab[field] * ADVANCE end
        return w
    end
    local field = Width("long") + (#shown - 1) * 6 <= tabsWide and "long" or "short"
    local gap = max(4, min(10, floor((tabsWide - Width(field)) / max(1, #shown - 1))))
    local items, x = {}, 0
    for _, tab in ipairs(shown) do
        local c, active = P.TabColor(tab), tab.key == sv.tab
        if not active and not unread[tab.key] then c = { c[1] * 0.55, c[2] * 0.55, c[3] * 0.55 } end
        local link, start = { tab = tab.key }, x
        for ch in tab[field]:gmatch(".") do
            items[#items + 1] = { g = P.GLYPH[ch], c = c, x = x, w = ADVANCE, link = link }
            x = x + ADVANCE
        end
        if active then PlaceSolid("tabline", MARGIN + start, tabsTop + 11, x - start - 1, 1, c) end
        x = x + gap
    end
    tabRow:ClearAnchors()
    tabRow:SetAnchor(TOPLEFT, box, TOPLEFT, MARGIN * px, tabsTop * px)
    tabRow:SetDimensions(tabsWide * px, 12 * px)
    FillRow(tabRow, { items = items }, 3)
end
P.DrawTabs = DrawTabs

function P.MarkUnread(key)
    if LOCAL_CHAT[key] then key = "zone" end
    if unread[key] then return end
    unread[key] = true
    DrawTabs()
end

function P.SelectTab(key, setChannel)
    local found
    for _, tab in ipairs(TABS) do if tab.key == key then found = tab end end
    if not found then return end
    P.sv.tab = key
    if key == "all" then unread = {} else unread[key] = nil end
    DrawTabs()
    Rewrap()
    -- Clicking a chat's tab also gets the typing bar ready for that chat
    if setChannel and found.channel then ZO_GetChatSystem():SetChannel(found.channel) end
end

-- Title words, centred, left or right
local titleRow
local function DrawTitle()
    local sv = P.sv
    if not sv.showTitle then
        titleRow:SetHidden(true)
        return 0
    end
    local s = sv.titleScale
    local headerH = ceil(7 * s + 7)
    local words = {}
    AddText(words, sv.titleText ~= "" and sv.titleText or " ", sv.titleColor)
    local items, x = {}, 0
    if sv.titleIcon then
        items[1] = { icon = "BUBBLE", c = sv.titleColor, x = 0, w = 15 }
        x = 15
    end
    for _, word in ipairs(words) do
        for _, it in ipairs(word) do it.x = x; x = x + it.w; items[#items + 1] = it end
        if word.space then x = x + ADVANCE end
    end
    local wide = (x - 1) * s * px
    titleRow:ClearAnchors()
    if sv.titleAlign == "Left" then
        titleRow:SetAnchor(TOPLEFT, box, TOPLEFT, MARGIN * px, 0)
    elseif sv.titleAlign == "Right" then
        titleRow:SetAnchor(TOPRIGHT, box, TOPRIGHT, -MARGIN * px, 0)
    else
        titleRow:SetAnchor(TOPLEFT, box, TOPLEFT, floor((box:GetWidth() - wide) / 2 / px) * px, 0)
    end
    titleRow:SetDimensions(wide, headerH * px)
    FillRow(titleRow, { items = items }, 4 / s, s)
    titleRow:SetHidden(false)
    return headerH
end

-- How tall the title and tabs are, in font pixels
local function HeaderHeights()
    local sv = P.sv
    local title = sv.showTitle and ceil(7 * sv.titleScale + 7) or 0
    return title, sv.showTabs and 14 or 0
end
local BAR = 15 -- typing bar height

-- Sizes and places everything from the settings
function P.Layout()
    if not box then return end
    local sv = P.sv
    local ui = GetUIGlobalScale()
    local screenW, screenH = GuiRoot:GetDimensions()
    local titleH, tabsH = HeaderHeights()
    local headerH = titleH + tabsH
    local w = sv.letters * ADVANCE + MARGIN * 2
    local h = headerH + sv.rows * sv.lineHeight + 6
    local tall = h + (sv.hideStandard and BAR + 2 or 0)
    -- 100% is the same comfortable size on every screen, and the box never outgrows the screen
    px = min(2 * screenH / 1080 * sv.size / 100, screenW * 0.95 / w, screenH * 0.95 / tall)
    -- Land on whole screen pixels when very close to them, for the sharpest letters
    local whole = floor(px * ui + 0.5)
    if whole > 0 and math.abs(px * ui - whole) < 0.04 then px = whole / ui end
    measure:SetFont(FallbackFont())
    P.mouse = not (IsConsoleUI() or IsInGamepadPreferredMode())

    box:SetDimensions(w * px, h * px)
    box:ClearAnchors()
    local snap = function(v) return floor(v * ui + 0.5) / ui end
    box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        snap((screenW - w * px) * sv.x / 100), snap((screenH - tall * px) * sv.y / 100))
    box:SetMovable(sv.unlocked)
    box:SetResizeHandleSize(sv.unlocked and 12 or 0)
    box:SetMouseEnabled(P.mouse)
    box:SetDrawTier(sv.showInMenus and DT_MEDIUM or DT_LOW)

    visibleRows = sv.rows
    wrapLimit = w - MARGIN * 2
    PlaceSolid("bg", 0, 0, w, h, sv.background)
    PlaceSolid("top", 0, 0, w, 1, sv.border)
    PlaceSolid("bottom", 0, h - 1, w, 1, sv.border)
    PlaceSolid("left", 0, 0, 1, h, sv.border)
    PlaceSolid("right", w - 1, 0, 1, h, sv.border)
    local soft = { sv.border[1], sv.border[2], sv.border[3], (sv.border[4] or 1) * 0.6 }
    PlaceSolid("divider", 1, titleH, w - 2, 1, soft, not sv.showTitle)
    PlaceSolid("divider2", 1, headerH, w - 2, 1, soft, not sv.showTabs)
    for i = 0, 2 do
        local n = 3 - i
        PlaceSolid("tl" .. i, 0, i, n, 1, sv.corners)
        PlaceSolid("tr" .. i, w - n, i, n, 1, sv.corners)
        PlaceSolid("bl" .. i, 0, h - 1 - i, n, 1, sv.corners)
        PlaceSolid("br" .. i, w - n, h - 1 - i, n, 1, sv.corners)
    end
    -- The typing bar sits just under the box
    bar:ClearAnchors()
    bar:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, 2 * px)
    bar:SetDimensions(w * px, BAR * px)
    PlaceSolid("barbg", 0, 0, w, BAR, { sv.background[1], sv.background[2], sv.background[3], min(1, (sv.background[4] or 0) + 0.15) }, false, bar)
    PlaceSolid("bartop", 0, 0, w, 1, sv.border, false, bar)
    PlaceSolid("barbottom", 0, BAR - 1, w, 1, sv.border, false, bar)
    PlaceSolid("barleft", 0, 0, 1, BAR, sv.border, false, bar)
    PlaceSolid("barright", w - 1, 0, 1, BAR, sv.border, false, bar)
    barRow:ClearAnchors()
    barRow:SetAnchor(TOPLEFT, bar, TOPLEFT, MARGIN * px, 0)
    barRow:SetDimensions(wrapLimit * px, BAR * px)
    barSpot:SetMouseEnabled(P.mouse)
    tagSpot:SetMouseEnabled(P.mouse)
    for key, t in pairs(solids) do
        t:SetDrawLevel((key == "bg" or key == "barbg") and 0 or (key:match("^[tb][lr]%d$") and 2 or 1))
    end
    DrawTitle()
    tabsTop, tabsWide = titleH, wrapLimit
    DrawTabs()

    view:ClearAnchors()
    view:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, MARGIN * px, -3 * px)
    view:SetDimensions(wrapLimit * px, sv.rows * sv.lineHeight * px)
    -- The game's own typing line, used as it is when the pixel one is off
    inputHost:ClearAnchors()
    inputHost:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, 2 * px)
    inputHost:SetDimensions(max(w * px, 300), 34)

    Rewrap()
    P.UpdateVisibility()
    DrawBar(true)
end

---------------------------------------------------------------------------
-- Showing, hiding and fading
---------------------------------------------------------------------------
local function SetAlphaSlowly(target)
    if P.alphaTarget == target then return end
    P.alphaTarget = target
    EM:UnregisterForUpdate("PixelChatLogFade")
    EM:RegisterForUpdate("PixelChatLogFade", 33, function()
        local a = box:GetAlpha()
        a = target > a and min(target, a + 0.2) or max(target, a - 0.06)
        box:SetAlpha(a)
        if a == target then EM:UnregisterForUpdate("PixelChatLogFade") end
    end)
end

function P.Wake() SetAlphaSlowly(1) end

local function SlowTick() -- once a second
    local now = GetFrameTimeSeconds()
    if P.sv.history then P.sv.history.time = GetTimeStamp() end
    if scroll > 0 and now - scrollTouched > 20 then scroll = 0; QueueDraw() end
    local after = P.sv.fadeAfter
    if after > 0 and not typing and not P.sv.unlocked and now - lastActivity > after and not MouseIsOver(box) then
        SetAlphaSlowly(0)
    else
        SetAlphaSlowly(1)
    end
end

function P.UpdateVisibility()
    local sv = P.sv
    local show = sv.enabled and (typing or sv.showInMenus or HUD_FRAGMENT:IsShowing())
    box:SetHidden(not show)
    local pixel = show and sv.hideStandard and sv.pixelTyping
    bar:SetHidden(not (pixel and (typing or sv.typingBar)))
    inputHost:SetAlpha(typing and not sv.pixelTyping and 1 or 0)
end

---------------------------------------------------------------------------
-- The standard chat window
---------------------------------------------------------------------------
local function ChatSystems()
    local list = {}
    if KEYBOARD_CHAT_SYSTEM then list[1] = KEYBOARD_CHAT_SYSTEM end
    if GAMEPAD_CHAT_SYSTEM and GAMEPAD_CHAT_SYSTEM ~= KEYBOARD_CHAT_SYSTEM then list[#list + 1] = GAMEPAD_CHAT_SYSTEM end
    return list
end

-- What is being typed, in pixel letters. The game's own typing line does the real work unseen,
-- so commands, whispers, channel switches, history and links all behave as normal.
local barKey
DrawBar = function(force)
    if not barRow or bar:IsHidden() then barKey = nil; return end
    local system = ZO_GetChatSystem()
    local edit = system.textEntry:GetEditControl()
    local text = edit:GetText() or ""
    local spot = typing and edit:GetCursorPosition() or 0
    local data, target = CHAT_ROUTER:GetCurrentChannelData()
    local id = data and data.id or CHAT_CHANNEL_SAY
    local blink = typing and floor(GetFrameTimeSeconds() * 2) % 2 == 0
    cursor:SetHidden(not blink)
    local key = table.concat({ text, spot, id, tostring(target), tostring(typing), px }, "\1")
    if key == barKey and not force then return end
    barKey = key

    local color, name = P.ChannelColor(id), P.ChannelTag(id)
    if target and target ~= "" then
        name = (P.sv.smallLetters and "To " or "TO ") .. (IsDecoratedDisplayName(target) and ZO_FormatUserFacingDisplayName(target) or zo_strformat("<<1>>", target))
    end
    local function Flat(...)
        local words, items, x = {}, {}, 0
        for _, part in ipairs({ ... }) do P.AddMarkup(words, part[1], part[2]) end
        for _, word in ipairs(words) do
            for _, it in ipairs(word) do it.x, it.link = x, nil; x = x + it.w; items[#items + 1] = it end
            if word.space then x = x + ADVANCE end
        end
        return items, x
    end
    local items, tagW = Flat({ "[" .. name .. "]", color })
    tagW = tagW + ADVANCE
    local room = wrapLimit - tagW
    if text == "" and not typing then
        text = P.mouse and "Click to type" or ""
        color = { 0.5, 0.5, 0.5 }
    end
    local typed, wide = Flat({ text, color })
    -- Where the cursor stands
    local before, count = {}, 0
    for ch in text:gmatch("[\1-\127\194-\244][\128-\191]*") do
        if count >= spot then break end
        count = count + 1
        before[count] = ch
    end
    local _, cursorX = Flat({ table.concat(before), color })
    if text:find("|", 1, true) then cursorX = wide end
    local shift = max(0, cursorX - room + 2) -- long messages slide along as you type
    for _, it in ipairs(typed) do
        local x = it.x - shift
        if x >= 0 and x + it.w <= room + 1 then it.x = x + tagW; items[#items + 1] = it end
    end
    FillRow(barRow, { items = items }, 4)
    cursor:ClearAnchors()
    cursor:SetAnchor(TOPLEFT, barRow, TOPLEFT, (tagW + cursorX - shift) * px, 3 * px)
    cursor:SetDimensions(px, 9 * px)
    tagSpot:ClearAnchors()
    tagSpot:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    tagSpot:SetDimensions((tagW + MARGIN) * px, BAR * px)
end

local function SetTyping(on)
    typing = on
    EM:UnregisterForUpdate("PixelChatLogTyping")
    if on then
        EM:RegisterForUpdate("PixelChatLogTyping", 33, function() DrawBar() end)
        lastActivity = GetFrameTimeSeconds()
        P.Wake()
    end
    P.UpdateVisibility()
    DrawBar(true)
end

local function MoveTypingLine(system)
    local entry = system.textEntry
    if not entry then return end
    local control, edit = entry:GetControl(), entry:GetEditControl()
    if not entry.pixelMoved then
        entry.pixelMoved = { parent = control:GetParent() }
        for i = 0, 1 do
            local valid, point, rel, relPoint, x, y = control:GetAnchor(i)
            if valid then table.insert(entry.pixelMoved, { point, rel, relPoint, x, y }) end
        end
    end
    control:SetParent(inputHost)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, inputHost, TOPLEFT, 0, 0)
    control:SetAnchor(TOPRIGHT, inputHost, TOPRIGHT, 0, 0)
    -- Unseen, so it must not catch clicks. The pixel bar has its own click areas.
    edit:SetMouseEnabled(not P.sv.pixelTyping)
    entry.channelLabel:SetMouseEnabled(not P.sv.pixelTyping)
    if not entry.pixelHandlers then
        entry.pixelHandlers = true
        edit:SetHandler("OnFocusGained", function() if entry.pixelMoved then SetTyping(true) end end, "PixelChatLog")
        edit:SetHandler("OnFocusLost", function() if entry.pixelMoved then SetTyping(false) end end, "PixelChatLog")
    end
end

local function ReturnTypingLine(system)
    local entry = system.textEntry
    local was = entry and entry.pixelMoved
    if not was then return end
    local control = entry:GetControl()
    entry.pixelMoved = nil
    control:SetParent(was.parent)
    control:ClearAnchors()
    control:SetHidden(false)
    for _, a in ipairs(was) do control:SetAnchor(a[1], a[2], a[3], a[4], a[5]) end
    entry:GetEditControl():SetMouseEnabled(true)
    entry.channelLabel:SetMouseEnabled(true)
end

local function HideWhenShown(control)
    if control.pixelHook then return end
    control.pixelHook = true
    control:SetHandler("OnEffectivelyShown", function(self)
        if P.sv.enabled and P.sv.hideStandard then self:SetHidden(true) end
    end, "PixelChatLog")
end

function P.ApplyStandardChat()
    if not IsChatSystemAvailableForCurrentPlatform() then return end
    local hide = P.sv.enabled and P.sv.hideStandard
    for _, system in ipairs(ChatSystems()) do
        if hide then
            MoveTypingLine(system)
            system.textEntry:GetControl():SetHidden(system ~= ZO_GetChatSystem())
        else
            ReturnTypingLine(system)
        end
        if system == KEYBOARD_CHAT_SYSTEM then
            for _, container in pairs(system.containers) do
                HideWhenShown(container.control)
                if hide then container.control:SetHidden(true)
                elseif container.control ~= system.control then container.control:SetHidden(false) end
            end
            if hide then system.control:SetHidden(true) else system:RefreshVisibility() end
        else
            -- The controller chat keeps its own timers, so it is made see-through instead of switched off
            system.control:SetAlpha(hide and 0 or 1)
            if system.chatBubble then system.chatBubble:SetHidden(hide) end
        end
    end
    if hide then SetTyping(false) else typing = false; P.UpdateVisibility() end
end

---------------------------------------------------------------------------
-- Who is on which alliance
---------------------------------------------------------------------------
local seenAlliance = {} -- learned from kills and from players you look at

local function Learn(name, alliance)
    if name and name ~= "" and ALLIANCE_ICON[alliance] then seenAlliance[zo_strlower(zo_strformat("<<1>>", name))] = alliance end
end

function P.FindAlliance(displayName, charName)
    if displayName and displayName ~= "" then
        if displayName == GetDisplayName() then return GetUnitAlliance("player") end
        for i = 1, GetNumGuilds() do
            local guildId = GetGuildId(i)
            local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
            if index then
                local has, _, _, _, alliance = GetGuildMemberCharacterInfo(guildId, index)
                if has and ALLIANCE_ICON[alliance] then return alliance end
            end
        end
        if IsFriend(displayName) then
            for i = 1, GetNumFriends() do
                if GetFriendInfo(i) == displayName then
                    local has, _, _, _, alliance = GetFriendCharacterInfo(i)
                    if has and ALLIANCE_ICON[alliance] then return alliance end
                end
            end
        end
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and GetUnitDisplayName(tag) == displayName then return GetUnitAlliance(tag) end
        end
    end
    return (displayName and seenAlliance[zo_strlower(displayName)])
        or (charName and seenAlliance[zo_strlower(zo_strformat("<<1>>", charName))])
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------
local CHANNEL = {
    [CHAT_CHANNEL_SAY] = { "say", "SAY", "S" },
    [CHAT_CHANNEL_YELL] = { "yell", "YELL", "Y" },
    [CHAT_CHANNEL_ZONE] = { "zone", "ZONE", "Z" },
    [CHAT_CHANNEL_PARTY] = { "group", "GROUP", "P" },
    [CHAT_CHANNEL_WHISPER] = { "whisper", "FROM", "FROM" },
    [CHAT_CHANNEL_WHISPER_SENT] = { "whisper", "TO", "TO" },
    [CHAT_CHANNEL_EMOTE] = { "emote" },
    [CHAT_CHANNEL_MONSTER_SAY] = { "npc", "NPC", "N" },
    [CHAT_CHANNEL_MONSTER_YELL] = { "npc", "NPC", "N" },
    [CHAT_CHANNEL_MONSTER_WHISPER] = { "npc", "NPC", "N" },
    [CHAT_CHANNEL_MONSTER_EMOTE] = { "npc", "NPC", "N" },
}
for i = 1, 5 do
    CHANNEL[_G["CHAT_CHANNEL_GUILD_" .. i]] = { "guild" .. i, "GUILD " .. i, "G" .. i }
    CHANNEL[_G["CHAT_CHANNEL_OFFICER_" .. i]] = { "guild" .. i, "OFFICER " .. i, "O" .. i }
end
for i = 1, 7 do
    local id = _G["CHAT_CHANNEL_ZONE_LANGUAGE_" .. i]
    if id then CHANNEL[id] = { "zone", "ZONE", "Z" } end
end

local function CategoryColor(category)
    if category then
        local r, g, b = GetChatCategoryColor(category)
        if r then return { r, g, b } end
    end
    return WHITE
end

-- Used for guilds the player has not picked a colour for
local GUILD_COLOR = {
    { 0.40, 0.90, 0.45 }, { 1.00, 0.65, 0.30 }, { 1.00, 0.52, 0.76 }, { 0.72, 0.58, 1.00 }, { 0.82, 0.95, 0.38 },
}

-- The game starts all five guilds on one shared colour, so a colour that only one has was picked.
local function Picked(kind, i)
    local mine = CategoryColor(GetChannelCategoryFromChannel(_G["CHAT_CHANNEL_" .. kind .. "_" .. i]))
    for other = 1, 5 do
        if other ~= i then
            local c = CategoryColor(GetChannelCategoryFromChannel(_G["CHAT_CHANNEL_" .. kind .. "_" .. other]))
            if math.abs(c[1] - mine[1]) + math.abs(c[2] - mine[2]) + math.abs(c[3] - mine[3]) < 0.02 then return nil end
        end
    end
    return mine
end

-- A guild's colour: picked in this add-on, or in the game's social settings, or from the list above
function P.GuildColor(i)
    return P.sv["guildColor" .. i] or Picked("GUILD", i) or GUILD_COLOR[i]
end

-- Officer chat is a paler shade of its guild, unless it has its own colour in the game's settings
function P.OfficerColor(i)
    local own = Picked("OFFICER", i)
    if own then return own end
    local c = P.GuildColor(i)
    return { c[1] + (1 - c[1]) * 0.5, c[2] + (1 - c[2]) * 0.5, c[3] + (1 - c[3]) * 0.5 }
end

function P.ChannelColor(channel)
    local info = CHANNEL[channel]
    local key = info and info[1]
    if key == "whisper" then return P.sv.whisperColor end
    local guild = key and tonumber(key:match("^guild(%d)$"))
    if guild then
        return channel == _G["CHAT_CHANNEL_OFFICER_" .. guild] and P.OfficerColor(guild) or P.GuildColor(guild)
    end
    return key and P.sv["chatColor_" .. key] or CategoryColor(GetChannelCategoryFromChannel(channel))
end

-- "Zerglings R Us" for guild chat, "Zerglings R Us Officer Chat" for officer chat
local function GuildTag(channel)
    for i = 1, min(5, GetNumGuilds()) do
        local officer = channel == _G["CHAT_CHANNEL_OFFICER_" .. i]
        if officer or channel == _G["CHAT_CHANNEL_GUILD_" .. i] then
            local name = GetGuildName(GetGuildId(i))
            if name and name ~= "" then return officer and name .. " Officer Chat" or name end
        end
    end
end

-- ZONE, or Zone when small letters are on
local function Case(tag)
    if not tag or not P.sv.smallLetters then return tag end
    return (tag:gsub("(%a)(%a+)", function(a, b) return a .. b:lower() end))
end

-- The tag in the typing bar. Long guild names give way to the guild's number, to leave room to type.
function P.ChannelTag(channel)
    local info = CHANNEL[channel]
    if channel == CHAT_CHANNEL_EMOTE then return Case("EMOTE") end
    local guild = P.sv.tags == "Names" and GuildTag(channel)
    if guild and #guild <= P.sv.letters * 0.45 then return guild end
    return Case(info and info[2] or "CHAT")
end

local function MessageColor(key, chan)
    local style = P.sv.messageStyle
    if style == "All chats" or (style ~= "Nothing" and key == "whisper")
        or (style == "Guilds and whispers" and key:match("^guild")) then return chan end
    return P.sv.messageColor
end

local function Start(stamp)
    local words = {}
    if P.sv.timestamps and stamp then AddText(words, stamp .. " ", { 0.6, 0.6, 0.6 }) end
    return words
end
local function Stamp() return GetTimeString():sub(1, 5) end

-- Each kind of message knows how to turn its saved data into words
P.BUILD = {}

function P.BUILD.chat(m)
    local sv, info = P.sv, CHANNEL[m.channel]
    if not info then return {} end
    local npc, chan = m.key == "npc", P.ChannelColor(m.channel)
    local words = Start(m.stamp)

    local name = zo_strformat("<<1>>", m.from)
    if m.display and m.display ~= "" and not IsDecoratedDisplayName(m.from) then
        if sv.nameStyle == "@Name" or (sv.nameStyle == "Game setting" and ZO_ShouldPreferUserId()) then name = m.display end
    end
    local tag = sv.tags == "Names" and (GuildTag(m.channel) or Case(info[2])) or sv.tags == "Full" and Case(info[2]) or sv.tags == "Short" and info[3]
    if not sv.guildTags and m.key:match("^guild") then tag = nil end
    if tag then
        -- Clicking the tag starts typing in that chat
        local link = not npc and { channel = m.key == "whisper" and CHAT_CHANNEL_WHISPER or m.channel, target = m.key == "whisper" and name or nil } or nil
        AddText(words, "[" .. tag .. "]", chan, link)
        AddText(words, "  ", chan)
    end
    if m.support then AddText(words, "[ZOS] ", { 0.976, 0.949, 0.647 }) end
    if m.alliance and sv.allianceIcons then AddIcon(words, ALLIANCE_ICON[m.alliance]) end
    local color = chan
    if m.key ~= "whisper" then
        if sv.nameColor == "White" then color = sv.messageColor
        elseif sv.nameColor == "Alliance" and m.alliance then color = ALLIANCE_COLOR[m.alliance] end
    end
    -- Clicking a name whispers that player; right-click opens the player menu
    -- PS5 and Xbox show account names without the @
    AddText(words, IsDecoratedDisplayName(name) and ZO_FormatUserFacingDisplayName(name) or name, color, not npc and ZO_LinkHandler_CreatePlayerLink(name) or nil)
    AddText(words, m.key == "emote" and " " or ": ", color)
    P.AddMarkup(words, m.text, MessageColor(m.key, chan))
    return words, m.channel == CHAT_CHANNEL_WHISPER and sv.whisperTint and sv.glowColor or nil
end

function P.BUILD.system(m)
    local words = Start(m.stamp)
    P.AddMarkup(words, m.text, P.sv.systemColor)
    return words
end

function P.BUILD.kill(m)
    local words = Start(m.stamp)
    local function Who(display, char, side)
        local color
        if m.arena then
            color = { GetBattlegroundTeamColor(side):GetBright():UnpackRGB() }
        else
            color = ALLIANCE_COLOR[side] or WHITE
            if ALLIANCE_ICON[side] then AddIcon(words, ALLIANCE_ICON[side]) end
        end
        local name = ZO_GetPrimaryPlayerName(display, char)
        AddText(words, name, color, ZO_LinkHandler_CreatePlayerLink(name))
    end
    local hasPlace = m.place and m.place ~= ""
    -- The game's own sentence, in the player's language
    local text = zo_strformat(hasPlace and SI_PVP_KILL_FEED_DEATH_AND_LOCATION or SI_PVP_KILL_FEED_DEATH, "{K}", "", "{V}", "", m.place)
    if not text:find("{K}", 1, true) or not text:find("{V}", 1, true) then
        text = "{K} defeated {V}" .. (hasPlace and " near " .. m.place or "")
    end
    local i = 1
    while i <= #text do
        local s = text:find("{[KV]}", i)
        if s ~= i then AddText(words, text:sub(i, (s or #text + 1) - 1), P.sv.messageColor) end
        if not s then break end
        if text:sub(s, s + 2) == "{K}" then Who(m.killer, m.killerChar, m.killerSide) else Who(m.victim, m.victimChar, m.victimSide) end
        i = s + 3
    end
    return words
end

function P.OnChat(_, channel, fromName, text, isSupport, displayName)
    local info = CHANNEL[channel]
    if not info or not P.sv.enabled or not P.sv[info[1]] then return end
    local npc = info[1] == "npc"
    P.AddEntry({
        k = "chat", key = info[1], channel = channel, from = fromName, display = displayName,
        text = npc and zo_strformat("<<1>>", text) or text, support = isSupport or nil,
        alliance = not npc and P.FindAlliance(displayName, fromName) or nil, stamp = Stamp(),
    })
end

-- Everything the game itself prints: loot add-ons, friends logging on, errors and so on
function P.OnFormatted(message, category, _, fromDisplayName, rawText, _, overrideColor)
    if not P.sv.enabled or not P.sv.system or not message or message == "" then return end
    if category ~= CHAT_CATEGORY_SYSTEM and (rawText or fromDisplayName) then return end -- player chat, handled above
    if category == CHAT_CATEGORY_SYSTEM and overrideColor and overrideColor == ZO_WHITE then return end -- kill feed, handled below
    P.AddEntry({ k = "system", key = "system", text = tostring(message), category = category, stamp = Stamp() })
end

local recentKills = {}
function P.OnKill(_, place, killerDisplay, killerChar, killerSide, _, victimDisplay, victimChar, victimSide, _, isKillLocation)
    local arena = IsActiveWorldBattleground()
    if not arena then
        Learn(killerDisplay, killerSide); Learn(killerChar, killerSide)
        Learn(victimDisplay, victimSide); Learn(victimChar, victimSide)
    end
    if not P.sv.enabled or not P.sv.kills then return end
    if not GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_PVP_KILL_FEED_NOTIFICATIONS) then return end
    -- The game can report one kill twice: once locally and once from the kill location
    local now = GetFrameTimeSeconds()
    for k, v in pairs(recentKills) do if now - v.t > 10 then recentKills[k] = nil end end
    local key = tostring(killerDisplay) .. ">" .. tostring(victimDisplay)
    local old = recentKills[key]
    if old and old.from ~= isKillLocation then recentKills[key] = nil; return end
    recentKills[key] = { t = now, from = isKillLocation }
    P.AddEntry({
        k = "kill", key = "kills", place = place, arena = arena or nil, stamp = Stamp(),
        killer = killerDisplay, killerChar = killerChar, killerSide = killerSide,
        victim = victimDisplay, victimChar = victimChar, victimSide = victimSide,
    })
end

function P.TestLines()
    local function Line(channel, side, name, text)
        P.AddEntry({ k = "chat", key = CHANNEL[channel][1], channel = channel, from = name, text = text, alliance = side, stamp = Stamp() }, true)
    end
    Line(CHAT_CHANNEL_ZONE, ALLIANCE_DAGGERFALL_COVENANT, "Mate", "Anyone near Bleaker's? 3 trebs on the wall!")
    Line(CHAT_CHANNEL_PARTY, GetUnitAlliance("player"), GetUnitName("player"), "On my way")
    Line(CHAT_CHANNEL_GUILD_1, ALLIANCE_ALDMERI_DOMINION, "Bowbuddy", "GG everyone :)")
    Line(CHAT_CHANNEL_OFFICER_1, ALLIANCE_EBONHEART_PACT, "Luna", "Hi, anyone there?")
    Line(CHAT_CHANNEL_GUILD_2, ALLIANCE_DAGGERFALL_COVENANT, "Rook", "Trial tonight?")
    Line(CHAT_CHANNEL_WHISPER, ALLIANCE_EBONHEART_PACT, "Fox", "Good fight at Bruma!")
end

---------------------------------------------------------------------------
-- Starting up
---------------------------------------------------------------------------
local function CreateBox()
    box = WM:CreateTopLevelWindow("PixelChatLogBox")
    box:SetClampedToScreen(true)
    box:SetHidden(true)
    box:SetHandler("OnMouseWheel", OnWheel)
    box:SetHandler("OnMouseEnter", function() lastActivity = GetFrameTimeSeconds(); P.Wake() end)
    local function Remember()
        local sv = P.sv
        local screenW, screenH = GuiRoot:GetDimensions()
        local w, h = box:GetDimensions()
        local titleH, tabsH = HeaderHeights()
        -- Dragging an edge makes room for more words and lines. The letters keep their size.
        sv.letters = max(26, min(90, floor((w / px - MARGIN * 2) / ADVANCE + 0.5)))
        sv.rows = max(3, min(25, floor((h / px - titleH - tabsH - 6) / sv.lineHeight + 0.5)))
        w = (sv.letters * ADVANCE + MARGIN * 2) * px
        h = (titleH + tabsH + sv.rows * sv.lineHeight + 6 + (sv.hideStandard and BAR + 2 or 0)) * px
        local freeW, freeH = max(1, screenW - w), max(1, screenH - h)
        sv.x = max(0, min(100, floor(box:GetLeft() / freeW * 1000 + 0.5) / 10))
        sv.y = max(0, min(100, floor(box:GetTop() / freeH * 1000 + 0.5) / 10))
        P.Layout()
    end
    box:SetHandler("OnMoveStop", Remember)
    box:SetHandler("OnResizeStop", Remember)
    P.box = box

    view = WM:CreateControl("PixelChatLogView", box, CT_CONTROL)
    titleRow = NewRow(box)
    tabRow = NewRow(box)
    bar = WM:CreateControl("PixelChatLogBar", box, CT_CONTROL)
    barRow = NewRow(bar)
    cursor = WM:CreateControl(nil, barRow, CT_TEXTURE)
    cursor:SetDrawLayer(DL_CONTROLS)
    cursor:SetDrawLevel(2)
    cursor:SetColor(1, 1, 1, 1)
    cursor:SetHidden(true)
    barSpot = WM:CreateControl(nil, bar, CT_CONTROL)
    barSpot:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    barSpot:SetAnchor(BOTTOMRIGHT, bar, BOTTOMRIGHT, 0, 0)
    barSpot:SetHandler("OnMouseUp", function(_, _, inside) if inside then StartTyping() end end)
    tagSpot = WM:CreateControl(nil, bar, CT_CONTROL)
    tagSpot:SetDrawLevel(5)
    -- Clicking the channel name lists the chats to switch to, like the game's own typing line
    tagSpot:SetHandler("OnMouseUp", function(_, _, inside) if inside then ZO_GetChatSystem():ShowTextEntryMenu() end end)
    measure = WM:CreateControl("PixelChatLogMeasure", box, CT_LABEL)
    measure:SetHidden(true)

    inputHost = WM:CreateTopLevelWindow("PixelChatLogInput")
    inputHost:SetDrawTier(DT_MEDIUM)
    inputHost:SetAlpha(0)
end

local function OnLoaded(_, addon)
    if addon ~= P.name then return end
    EM:UnregisterForEvent(P.name, EVENT_ADD_ON_LOADED)
    P.defaults = BuildDefaults()
    P.sv = ZO_SavedVars:NewAccountWide("PixelChatLogSaved", 1, nil, P.defaults)
    -- Kills stay out of here when Kill Feed Separator is running
    P.defaults.kills = KillFeedSeparator == nil
    if P.sv.kills == nil then P.sv.kills = P.defaults.kills end

    -- Version 1.3 changed two starting choices, so bring older setups along once
    if not P.sv.look then
        P.sv.messageStyle, P.sv.tags, P.sv.look = "Whispers only", "Names", 13
    end

    CreateBox()
    P.Layout()
    SetUpHistory()
    P.BuildSettings()

    EM:RegisterForEvent(P.name, EVENT_CHAT_MESSAGE_CHANNEL, P.OnChat)
    EM:RegisterForEvent(P.name, EVENT_PVP_KILL_FEED_DEATH, P.OnKill)
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", P.OnFormatted)
    EM:RegisterForEvent(P.name, EVENT_CHAT_CATEGORY_COLOR_CHANGED, function() Rewrap(); DrawTabs(); DrawBar(true) end)
    EM:RegisterForEvent(P.name, EVENT_GUILD_SELF_JOINED_GUILD, function() DrawTabs() end)
    EM:RegisterForEvent(P.name, EVENT_GUILD_SELF_LEFT_GUILD, function() DrawTabs() end)
    CALLBACK_MANAGER:RegisterCallback("OnChatChannelUpdated", function() DrawBar(true) end)
    EM:RegisterForEvent(P.name, EVENT_RETICLE_TARGET_CHANGED, function()
        if IsUnitPlayer("reticleover") then
            local alliance = GetUnitAlliance("reticleover")
            Learn(GetUnitDisplayName("reticleover"), alliance)
            Learn(GetUnitName("reticleover"), alliance)
        end
    end)
    EM:RegisterForEvent(P.name, EVENT_ALL_GUI_SCREENS_RESIZED, P.Layout)
    EM:RegisterForEvent(P.name, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() P.Layout(); P.ApplyStandardChat() end)
    EM:RegisterForEvent(P.name, EVENT_PLAYER_ACTIVATED, function() P.Layout(); P.ApplyStandardChat() end)
    HUD_FRAGMENT:RegisterCallback("StateChange", P.UpdateVisibility)
    EM:RegisterForUpdate("PixelChatLogTick", 1000, SlowTick)

    SLASH_COMMANDS["/pixelchat"] = function(arg)
        arg = zo_strlower(arg or "")
        local sv = P.sv
        if arg == "unlock" or arg == "lock" then sv.unlocked = arg == "unlock"; P.Layout()
        elseif arg == "test" then P.TestLines()
        elseif arg == "clear" then P.Clear()
        elseif arg == "on" or arg == "off" then sv.enabled = arg == "on"; P.Layout(); P.ApplyStandardChat()
        elseif arg == "standard" then sv.hideStandard = not sv.hideStandard; P.ApplyStandardChat()
        elseif arg == "reset" then P.Reset()
        elseif arg:match("^size %d+$") then
            sv.size = max(P.MIN_SIZE, min(P.MAX_SIZE, tonumber(arg:match("%d+")))); P.Layout()
        elseif arg:match("^tab ") then P.SelectTab((arg:sub(5):gsub("^g(%d)$", "guild%1")), true)
        else CHAT_ROUTER:AddSystemMessage("/pixelchat unlock, lock, size 100, tab all, tab zone, tab group, tab whisper, tab g1, test, clear, on, off, standard, reset") end
    end
end

function P.Reset()
    for i = 1, 5 do P.sv["guildColor" .. i] = nil end
    for _, key in ipairs({ "say", "yell", "zone", "group", "emote", "npc" }) do P.sv["chatColor_" .. key] = nil end
    for k, v in pairs(P.defaults) do P.sv[k] = type(v) == "table" and ZO_ShallowTableCopy(v) or v end
    P.Layout()
    P.ApplyStandardChat()
end

EM:RegisterForEvent(P.name, EVENT_ADD_ON_LOADED, OnLoaded)
