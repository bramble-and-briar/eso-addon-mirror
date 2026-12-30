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
local MAX_ENTRIES = 200 -- messages kept for scrolling back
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
        textScale = 100,            -- percent, scales only the words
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
        split = false,              -- one chat on top, everything else below
        splitTop = "group",
        splitShare = 50,            -- percent of the lines for the top part
        splitGrouped = false,       -- only split while in a group
        whispersEverywhere = true,
        pixelTyping = true,
        typingBar = true,           -- keep the typing bar on screen when not typing
        keepHistory = true,
        titleColor = { 0.976, 0.949, 0.647, 1 },
        background = { 0, 0, 0, 0.2 },
        shape = "Classic",
        border = { 0, 0, 0, 1 },
        pins = true,                -- messages that keep hovering
        pinWhispers = true,
        pinLFG = false,
        pinName = false,
        pinOfficer = false,
        pinWords = "",
        pinSeconds = 30,            -- 0 = until cleared
        pinMax = 3,
        pinPlace = "Above the chat",
        pinStyle = "One box",
        pinTimer = true,            -- a thin line that shrinks as the time runs out
        pinBack = { 0, 0, 0, 0.75 },
        corners = { 0.976, 0.949, 0.647, 1 },
        messageColor = { 1, 1, 1, 1 },
        messageStyle = "Whispers only",
        systemColor = { 1, 1, 1, 1 },
        systemTags = true,          -- says which add-on, or the game, printed a line
        hideNumbers = true,         -- drops lines from other add-ons that are only numbers
        newEffect = "Glow and slide",
        newColorFrom = "My own colour",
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
        nameCustom = { 1, 0.78, 0.35, 1 },
        myNameOn = false,           -- a separate colour for the player's own name
        myNameColor = { 0.45, 1, 0.75, 1 },
        allianceIcons = true,
        tags = "Names",
        nameStyle = "Game setting",
        timestamps = false,
        say = true, yell = true, zone = true, group = true, whisper = true, emote = true,
        guild1 = true, guild2 = true, guild3 = true, guild4 = true, guild5 = true,
        npc = false, system = true,
        groupNotes = true,          -- invites, joins and leaves
        pinInvites = true,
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

local function FallbackFont(scale)
    local face = IsInGamepadPreferredMode() and "$(GAMEPAD_MEDIUM_FONT)" or "$(CHAT_FONT)"
    return string.format("%s|%d|thick-outline", face, max(8, floor(9 * px * (scale or 1) + 0.5)))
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

-- Quick chat arrives as a number, |s0|s for the first phrase, and each player's game turns it
-- into words in their own language. The numbers start at 0 and the game's list starts at 1.
local function QuickChatWords(number)
    local index = tonumber(number) + 1
    local words
    if index <= GetNumDefaultQuickChats() then
        words = GetDefaultQuickChatMessage(index)
        if not words or words == "" or words:find("|s", 1, true) then words = GetDefaultQuickChatName(index) end
    end
    if not words or words == "" or words:find("|s", 1, true) then return "(quick chat)" end
    return zo_strformat("<<1>>", words)
end

function P.ReadQuickChat(text)
    if not text:find("|s", 1, true) then return text end
    return (text:gsub("|s(%d+)|s", QuickChatWords):gsub("|s(%d+)", QuickChatWords))
end

-- Reads the game's own markup: |cRRGGBB colours, |H links and |t pictures
function P.AddMarkup(words, text, color)
    text = P.ReadQuickChat(text)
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
            -- Spaced text, such as an amount of gold: |uleft:right:kind:the text|u
            local _, e, inside = text:find("^|u[^:|]*:[^:|]*:[^:|]*:([^|]*)|u", bar)
            if inside then AddText(words, inside, current) end
            i = (e or bar + 1) + 1
        elseif code == "a" then -- left, centre or right: |ac
            i = bar + (text:match("^[lcr]", bar + 2) and 3 or 2)
        elseif code == "L" then -- line style: |L0:0:0:45%:8%:ignore|lthe text|l
            local _, e = text:find("^|L[^|]*|l", bar)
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
        item.x = x -- the words are made fresh each time, so they can be placed directly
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
local box, inputHost
local solids = {}
local bar, barRow, barSpot, tagSpot, cursor
local entries = {}
local DrawBar, Animate
-- A pane is a list of messages. There is one, or two when the box is split.
local function NewPane() return { rows = {}, rowOfLine = {}, scroll = 0, count = 8, touched = 0 } end
local lower, upper = NewPane(), NewPane()
local splitOn = false
local ts = 1          -- text scale: one step in the words is ts font pixels of the box
local inner = 40      -- room inside the box, in the box's font pixels
local wrapLimit = 40  -- the same room, counted in the words' own pixels
local BAR = 15        -- typing bar height, grows with the words
local GAP, TOP = 2, 0 -- room between the box and the typing bar, and above the box, for some shapes
local EDGE = 5        -- how far coloured strips reach past the words
local barTall = 0     -- how tall the typing bar is right now
local typing, lastActivity = false, 0

local function Solid(key, parent)
    if not solids[key] then
        local t = WM:CreateControl(nil, parent or box, CT_TEXTURE)
        t:SetDrawLayer(DL_BACKGROUND)
        solids[key] = t
    end
    return solids[key]
end

local function PlaceSolid(key, x, y, w, h, c, hidden, parent, level)
    local t = Solid(key, parent)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, parent or box, TOPLEFT, x * px, y * px)
    t:SetDimensions(w * px, h * px)
    t:SetColor(c[1], c[2], c[3], c[4] or 1)
    t:SetDrawLevel(level or 1)
    t:SetHidden(hidden or false)
end

-- Box shapes. The numbers say how far each row steps in at the corners, starting from the edge.
local SHAPES = {
    ["Rounded"] = { big = { 8, 6, 4, 3, 2, 2, 1, 1 }, small = { 4, 2, 1, 1 } },
    ["Speech bubble"] = { big = { 8, 6, 4, 3, 2, 2, 1, 1 }, small = { 4, 2, 1, 1 }, tail = true },
    ["Cut corners"] = { big = { 9, 8, 7, 6, 5, 4, 3, 2, 1 }, small = { 5, 4, 3, 2, 1 } },
    ["Ticket"] = { big = { 5, 5, 5, 5, 5 }, small = { 3, 3, 3 } },
    ["Castle"] = { towers = true },
    ["Double line"] = { double = true },
    ["Top and bottom"] = { open = true },
    ["No frame"] = { none = true },
    ["Classic"] = { notches = true },
}
P.SHAPE_NAMES = { "Classic", "Rounded", "Cut corners", "Speech bubble", "Ticket", "Castle", "Double line", "Top and bottom", "No frame" }
local frameCount = {}

local function DrawFrame(name, parent, w, h, back, border, corner, small)
    local shape = SHAPES[P.sv.shape] or SHAPES.Classic
    local steps = (small and shape.small or not small and shape.big) or {}
    local n, used = #steps, 0
    local function Put(x, y, pw, ph, c, level)
        if pw <= 0 or ph <= 0 then return end
        used = used + 1
        PlaceSolid(name .. used, x, y, pw, ph, c, false, parent, level)
    end
    -- Background, row by row at the corners so it follows the shape
    Put(0, n, w, h - 2 * n, back, 0)
    for i = 1, n do
        Put(steps[i], i - 1, w - 2 * steps[i], 1, back, 0)
        Put(steps[i], h - i, w - 2 * steps[i], 1, back, 0)
    end
    if not shape.none then
        local first = steps[1] or 0
        Put(first, 0, w - 2 * first, 1, border)
        if shape.tail and not small then -- the bottom line opens into the bubble's tail
            Put(first, h - 1, 16 - first, 1, border)
            Put(25, h - 1, w - 25 - first, 1, border)
            for k = 0, 7 do
                if k > 0 then Put(17, h - 1 + k, 7 - k, 1, back, 0) end
                Put(16, h - 1 + k, 1, 1, border)
                Put(24 - k, h - 1 + k, 1, 1, border)
            end
        else
            Put(first, h - 1, w - 2 * first, 1, border)
        end
        if not shape.open then
            for i = 1, n do
                local x = steps[i + 1] or 0
                local pw = max(1, steps[i] - x)
                Put(x, i, pw, 1, corner, 2); Put(w - x - pw, i, pw, 1, corner, 2)
                Put(x, h - 1 - i, pw, 1, corner, 2); Put(w - x - pw, h - 1 - i, pw, 1, corner, 2)
            end
            local from = n > 0 and n + 1 or 0
            Put(0, from, 1, h - 2 * from, border)
            Put(w - 1, from, 1, h - 2 * from, border)
        end
        if shape.notches and not small then
            for i = 0, 2 do
                local c = 3 - i
                Put(0, i, c, 1, corner, 2); Put(w - c, i, c, 1, corner, 2)
                Put(0, h - 1 - i, c, 1, corner, 2); Put(w - c, h - 1 - i, c, 1, corner, 2)
            end
        end
        if shape.double and not small then
            Put(2, 2, w - 4, 1, corner); Put(2, h - 3, w - 4, 1, corner)
            Put(2, 3, 1, h - 6, corner); Put(w - 3, 3, 1, h - 6, corner)
        end
        if shape.towers and not small then
            local count = floor(w / 10)
            if count % 2 == 0 then count = count - 1 end
            for i = 0, count - 1, 2 do
                local x, x2 = floor(w * i / count), floor(w * (i + 1) / count)
                Put(x, -7, x2 - x, 7, back, 0)
                Put(x, -7, x2 - x, 1, corner)
                Put(x, -6, 1, 6, border); Put(x2 - 1, -6, 1, 6, border)
            end
        end
    end
    for i = used + 1, frameCount[name] or 0 do solids[name .. i]:SetHidden(true) end
    frameCount[name] = max(used, frameCount[name] or 0)
end

local function OnWheel(_, delta, ctrl, _, shift)
    if shift then -- Shift + mouse wheel changes only the words
        P.sv.textScale = max(P.MIN_TEXT, min(P.MAX_TEXT, P.sv.textScale + (delta > 0 and 5 or -5)))
        P.Layout()
    elseif ctrl then -- Ctrl + mouse wheel changes the size
        P.sv.size = max(P.MIN_SIZE, min(P.MAX_SIZE, P.sv.size + (delta > 0 and 5 or -5)))
        P.Layout()
    else
        P.Scroll(delta > 0 and 2 or -2, splitOn and MouseIsOver(upper.view) and upper or lower)
    end
end
P.MIN_SIZE, P.MAX_SIZE = 70, 160
P.MIN_TEXT, P.MAX_TEXT = 70, 200

local function StartTyping(channel, target)
    if IgnoreMouseDownEditFocusLoss then IgnoreMouseDownEditFocusLoss() end
    StartChatInput(nil, channel, target)
end

local function NewRow(parent)
    local row = WM:CreateControl(nil, parent, CT_CONTROL)
    row.tex, row.labels, row.spots, row.look = {}, {}, {}, {}
    row.texShown, row.labelsShown, row.spotsShown = 0, 0, 0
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
            l:SetFont(FallbackFont(scale))
            l:SetText(it.label)
            l:SetColor(it.c[1], it.c[2], it.c[3], 1)
            l:ClearAnchors()
            l:SetAnchor(LEFT, row, TOPLEFT, x * u, (top + 3.5 + (it.dy or 0)) * u)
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
            oy = oy + (it.dy or 0)
            local look = row.look[nt]
            if not look then look = {}; row.look[nt] = look end
            if look.file ~= file then t:SetTexture(file); look.file = file end
            if look.l ~= l or look.tp ~= tp or look.r ~= r then t:SetTextureCoords(l, r, tp, b); look.l, look.tp, look.r = l, tp, r end
            local pw, ph, ax, ay = w * u, h * u, (x + ox) * u, oy * u
            if look.w ~= pw or look.h ~= ph then t:SetDimensions(pw, ph); look.w, look.h = pw, ph end
            local c = it.c
            if look.cr ~= c[1] or look.cg ~= c[2] or look.cb ~= c[3] then t:SetColor(c[1], c[2], c[3], 1); look.cr, look.cg, look.cb = c[1], c[2], c[3] end
            if look.x ~= ax or look.y ~= ay then
                t:ClearAnchors()
                t:SetAnchor(TOPLEFT, row, TOPLEFT, ax, ay)
                look.x, look.y = ax, ay
            end
            if nt > row.texShown then t:SetHidden(false) end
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
                            if self.link.unpin then P.Unpin(self.link.unpin)
                            elseif self.link.tab then P.SelectTab(self.link.tab, true)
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
    for i = nt + 1, row.texShown do row.tex[i]:SetHidden(true) end
    for i = nl + 1, row.labelsShown do row.labels[i]:SetHidden(true) end
    for i = ns + 1, row.spotsShown do row.spots[i]:SetHidden(true); row.spots[i].link = nil end
    row.texShown, row.labelsShown, row.spotsShown = nt, nl, ns
    -- Colour behind the words: the player's own strip, and the glow on whispers sent to you
    local function Strip(name, level, c, x, w)
        local t = row[name]
        if not c then
            if t and row[name .. "On"] then t:SetHidden(true); row[name .. "On"] = false end
            return
        end
        if not t then
            t = WM:CreateControl(nil, row, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetDrawLevel(level)
            row[name] = t
        end
        t:ClearAnchors()
        t:SetAnchor(TOPLEFT, row, TOPLEFT, x, 0)
        t:SetDimensions(w, P.sv.lineHeight * u)
        t:SetColor(c[1], c[2], c[3], c[4] or 1)
        t:SetHidden(false)
        row[name .. "On"] = true
    end
    local first, last = line.items[1], line.items[#line.items]
    local style = line.entry and first and P.sv.textBack or "Off"
    if style == "Fit the words" then
        Strip("back", 3, P.sv.textBackColor, (first.x - 3) * u, (last.x + last.w - first.x + 5) * u)
    else
        Strip("back", 3, style == "Full width" and P.sv.textBackColor or nil, -EDGE * px, (inner + EDGE * 2) * px)
    end
    Strip("glow", 4, line.tint, -EDGE * px, (inner + EDGE * 2) * px)
    if row.fresh and row.freshLine then row.fresh:SetHidden(true) end
    row.freshLine = nil
    row.line = line
end

-- Turns a message into lines of letters. Only done for messages that are on screen.
local built = {} -- the messages that have their lines ready
local function LinesOf(entry)
    if not entry.lines then
        local words, tint = P.BUILD[entry.data.k](entry.data)
        entry.lines = P.Wrap(words, wrapLimit)
        for _, line in ipairs(entry.lines) do line.entry, line.tint = entry, tint end
        built[entry] = true
    end
    return entry.lines
end

-- Which tab a message belongs to
local LOCAL_CHAT = { say = true, yell = true, emote = true, npc = true, zone = true }
local function Belongs(tab, key)
    return key == tab or (tab == "zone" and LOCAL_CHAT[key] == true) or (tab == "group" and key == "groupNote")
end

-- The part of the box a message shows in, or nil when its chat isn't on screen
local function PaneOf(entry)
    local sv, key = P.sv, entry.data.key
    if splitOn and Belongs(sv.splitTop, key) then return upper end
    local tab = sv.tab
    if tab == "all" or (splitOn and tab == sv.splitTop) or Belongs(tab, key) or (key == "whisper" and sv.whispersEverywhere) then return lower end
end

-- The lines to show, newest first, found by walking back from the newest message
local shown, wanted, free, used = {}, {}, {}, {}
local function FindLines(pane)
    local passed, count = 0, 0
    for i = #entries, 1, -1 do
        local entry = entries[i]
        if PaneOf(entry) == pane then
            local list = LinesOf(entry)
            used[entry] = true
            for n = #list, 1, -1 do
                passed = passed + 1
                if passed > pane.scroll then count = count + 1; shown[count] = list[n] end
                if count == pane.count then return count, passed end
            end
        end
    end
    return count, passed
end

-- Puts the right lines on screen. Rows already showing a line are moved, not redrawn.
local needsDraw = false
local function DrawPane(pane)
    local view, rows, rowOfLine = pane.view, pane.rows, pane.rowOfLine
    local pitch = P.sv.lineHeight * ts
    local count, passed = FindLines(pane)
    if count < pane.count and pane.scroll > 0 then -- scrolled past the oldest message
        pane.scroll = max(0, passed - pane.count)
        count = FindLines(pane)
    end
    for k in pairs(wanted) do wanted[k] = nil end
    for i = 1, count do wanted[shown[i]] = true end
    local spare, fresh = 0, false
    for _, row in ipairs(rows) do
        if not (row.line and wanted[row.line]) then
            if row.line then rowOfLine[row.line] = nil; row.line = nil end
            if row.on then row:SetHidden(true); row.on = false end
            spare = spare + 1
            free[spare] = row
        end
    end
    local top = ceil((P.sv.lineHeight - 7) / 2)
    local rowW, rowH = inner * px, pitch * px
    for i = count, 1, -1 do
        local line = shown[i]
        local row = rowOfLine[line]
        if not row then
            row = free[spare]
            if row then
                spare = spare - 1
            else
                row = NewRow(view)
                rows[#rows + 1] = row
                row.on = true
            end
            FillRow(row, line, top, ts)
            rowOfLine[line] = row
        end
        local y = -(i - 1) * pitch * px
        if row.offsetY ~= y or row.slid then
            row.offsetY, row.slid = y, nil
            row:SetAlpha(1)
            row:ClearAnchors()
            row:SetAnchor(BOTTOMLEFT, view, BOTTOMLEFT, 0, y)
        end
        if row.rowW ~= rowW or row.rowH ~= rowH then row:SetDimensions(rowW, rowH); row.rowW, row.rowH = rowW, rowH end
        if not row.on then row:SetHidden(false); row.on = true end
        if line.entry.born then fresh = true end
    end
    return fresh, count
end

local function HidePane(pane)
    for _, row in ipairs(pane.rows) do
        row.line = nil
        if row.on then row:SetHidden(true); row.on = false end
    end
    pane.rowOfLine = {}
end

-- A quiet note in the top part while its chat is empty
local function DrawHint(show)
    if show and not upper.hint then upper.hint = NewRow(upper.view) end
    if not upper.hint then return end
    upper.hint:SetHidden(not show)
    if show then
        local words = {}
        AddText(words, "No messages here yet", { 0.5, 0.5, 0.5 })
        upper.hint:ClearAnchors()
        upper.hint:SetAnchor(BOTTOMLEFT, upper.view, BOTTOMLEFT, 0, 0)
        upper.hint:SetDimensions(inner * px, P.sv.lineHeight * ts * px)
        FillRow(upper.hint, P.Wrap(words, wrapLimit)[1], ceil((P.sv.lineHeight - 7) / 2), ts)
    end
end

local function Draw()
    if not box or not lower.view then return end
    if box:IsHidden() then needsDraw = true; return end -- nobody can see it, so wait
    needsDraw = false
    for k in pairs(used) do used[k] = nil end
    local fresh = DrawPane(lower)
    if splitOn then
        local freshTop, count = DrawPane(upper)
        fresh = fresh or freshTop
        DrawHint(count == 0)
    end
    -- Let go of messages that have scrolled away
    for entry in pairs(built) do
        if not used[entry] then entry.lines = nil; built[entry] = nil end
    end
    -- Start only once the new message is really on screen
    if fresh then
        if not P.animating then
            P.animating = true
            EM:RegisterForUpdate("PixelChatLogNew", 33, Animate)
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

function P.Scroll(amount, pane)
    pane = pane or lower
    pane.scroll = max(0, pane.scroll + amount)
    pane.touched = GetFrameTimeSeconds()
    lastActivity = pane.touched
    P.Wake()
    QueueDraw()
end

-- The newest message slides in and its glow fades away. Runs only while something is new.
-- The flash can be one colour, follow the message's chat, or run through the rainbow
function P.FlashColor(data, now)
    local sv, strength = P.sv, P.sv.newColor[4] or 1
    local c = sv.newColor
    if sv.newColorFrom == "Rainbow" then
        local h = (now * 0.6 % 1) * 6
        local function Part(shift) return max(0, min(1, math.abs((h + shift) % 6 - 3) - 1)) * 0.7 + 0.3 end
        c = { Part(0), Part(4), Part(2) }
    elseif sv.newColorFrom == "Match the chat" then
        if data.channel then c = P.ChannelColor(data.channel)
        elseif data.k == "kill" and not data.arena then c = ALLIANCE_COLOR[data.killerSide] or c
        elseif data.k == "system" then c = sv.systemColor end
    end
    return c[1], c[2], c[3], strength
end

local function AnimatePane(pane, sv, now)
    local view, rows, busy = pane.view, pane.rows, false
    local glow, slide = sv.newEffect:find("[Gg]low") ~= nil, sv.newEffect:find("[Ss]lide") ~= nil
    for _, row in ipairs(rows) do
        local line = row.line
        local entry = line and line.entry
        if entry and (entry.born or row.freshLine) then
            local age = entry.born and now - entry.born or sv.newSeconds
            local left = 1 - age / sv.newSeconds
            if left > 0 then busy = true end
            if glow and left > 0 then
                local t = row.fresh
                if not t then
                    t = WM:CreateControl(nil, row, CT_TEXTURE)
                    t:SetDrawLayer(DL_BACKGROUND)
                    t:SetDrawLevel(5)
                    row.fresh = t
                end
                if row.freshLine ~= line then -- placed once, then only its colour changes
                    row.freshLine = line
                    t:ClearAnchors()
                    t:SetAnchor(TOPLEFT, row, TOPLEFT, -EDGE * px, 0)
                    t:SetDimensions((inner + EDGE * 2) * px, sv.lineHeight * ts * px)
                    t:SetHidden(false)
                end
                local r, g, b, strength = P.FlashColor(entry.data, now)
                t:SetColor(r, g, b, strength * left)
            elseif row.freshLine then
                row.fresh:SetHidden(true)
                row.freshLine = nil
            end
            if slide and (age < 0.25 or row.slid) then
                local s = max(0, 1 - age / 0.25)
                row.slid = s > 0 or nil
                row:SetAlpha(1 - s * 0.8)
                row:ClearAnchors()
                row:SetAnchor(BOTTOMLEFT, view, BOTTOMLEFT, 12 * s * s * px * ts, row.offsetY or 0)
            end
        end
    end
    return busy
end

Animate = function()
    local sv, now = P.sv, GetFrameTimeSeconds()
    local busy = AnimatePane(lower, sv, now)
    if splitOn and AnimatePane(upper, sv, now) then busy = true end
    if not busy then
        for entry in pairs(built) do entry.born = nil end
        EM:UnregisterForUpdate("PixelChatLogNew")
        P.animating = nil
    end
end

-- Builds the lines on screen again, for a new size, colour or tab
local function Rewrap()
    for _, pane in ipairs({ lower, upper }) do
        for _, row in ipairs(pane.rows) do row.line, row.offsetY = nil, nil end
        pane.rowOfLine, pane.scroll = {}, 0
    end
    for entry in pairs(built) do entry.lines, built[entry] = nil, nil end
    if not splitOn then HidePane(upper); DrawHint(false) end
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
                built[old] = nil
                break
            end
        end
    end
    local pane = PaneOf(entry)
    if pane then
        if not old and P.sv.newEffect ~= "Off" and not box:IsHidden() then
            entry.born = GetFrameTimeSeconds()
        end
        if pane.scroll > 0 then pane.scroll = pane.scroll + #LinesOf(entry) end -- keep the view still while reading back
        lastActivity = GetFrameTimeSeconds()
        P.Wake()
        QueueDraw()
    else
        P.MarkUnread(data.key)
    end
end

function P.Clear()
    entries, keyCount = {}, {}
    lower.scroll, upper.scroll = 0, 0
    for entry in pairs(built) do built[entry] = nil end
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

function P.SplitColor()
    for _, tab in ipairs(TABS) do if tab.key == P.sv.splitTop then return P.TabColor(tab) end end
    return { 1, 1, 1 }
end

local tabsTop, tabsWide = 0, 0
local function DrawTabs()
    local sv = P.sv
    tabRow:SetHidden(not sv.showTabs)
    Solid("tabline"):SetHidden(not sv.showTabs)
    if not sv.showTabs then return end
    local shown = {}
    for _, tab in ipairs(TABS) do
        if splitOn and tab.key == sv.splitTop then
            -- already on screen above
        elseif tab.key == sv.tab or ((tab.key == "all" or sv[tab.key]) and (not tab.guild or (sv.guildTabs and tab.guild <= GetNumGuilds()))) then shown[#shown + 1] = tab end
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
        local c, active = P.TabColor(tab), tab.key == sv.tab or (tab.key == "all" and splitOn and sv.tab == sv.splitTop)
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
    if LOCAL_CHAT[key] then key = "zone" elseif key == "groupNote" then key = "group" end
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
    return title, sv.showTabs and 14 or 0, splitOn and 4 or 0
end

-- Sizes and places everything from the settings
function P.Layout()
    if not box then return end
    local sv = P.sv
    local ui = GetUIGlobalScale()
    local screenW, screenH = GuiRoot:GetDimensions()
    splitOn = sv.split and (not sv.splitGrouped or GetGroupSize() > 0)
    local titleH, tabsH, extra = HeaderHeights()
    local topRows = splitOn and max(1, min(sv.rows - 1, floor(sv.rows * sv.splitShare / 100 + 0.5))) or 0
    local upperH = splitOn and topRows * sv.lineHeight + extra or 0
    local headerH = titleH + upperH + tabsH
    local w = sv.letters * ADVANCE + MARGIN * 2
    local h = headerH + (sv.rows - topRows) * sv.lineHeight + 6
    ts = sv.textScale / 100
    BAR = ceil(15 * ts)
    GAP = sv.shape == "Speech bubble" and 9 or 2
    EDGE = SHAPES[sv.shape] and SHAPES[sv.shape].big and 2 or 5
    TOP = sv.shape == "Castle" and 7 or 0
    local tall = TOP + h + (sv.hideStandard and BAR + GAP or 0)
    -- 100% is the same comfortable size on every screen, and the box never outgrows the screen
    px = min(2 * screenH / 1080 * sv.size / 100, screenW * 0.95 / w, screenH * 0.95 / tall)
    -- Land on whole screen pixels when very close to them, for the sharpest letters
    local whole = floor(px * ui + 0.5)
    if whole > 0 and math.abs(px * ui - whole) < 0.04 then px = whole / ui end
    local wholeText = floor(px * ts * ui + 0.5)
    if wholeText > 0 and math.abs(px * ts * ui - wholeText) < 0.04 then ts = wholeText / ui / px end
    measure:SetFont(FallbackFont())
    P.mouse = not (IsConsoleUI() or IsInGamepadPreferredMode())

    box:SetDimensions(w * px, h * px)
    box:ClearAnchors()
    local snap = function(v) return floor(v * ui + 0.5) / ui end
    box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        snap((screenW - w * px) * sv.x / 100), snap((screenH - tall * px) * sv.y / 100 + TOP * px))
    box:SetMovable(sv.unlocked)
    box:SetResizeHandleSize(sv.unlocked and 12 or 0)
    box:SetMouseEnabled(P.mouse)
    box:SetDrawTier(sv.showInMenus and DT_MEDIUM or DT_LOW)
    bar:SetDrawTier(sv.showInMenus and DT_MEDIUM or DT_LOW)

    -- The box keeps its size. Bigger words mean fewer lines and letters fit in it.
    lower.count = max(1, floor((sv.rows - topRows) / ts + 0.02))
    upper.count = max(1, floor(topRows / ts + 0.02))
    inner = w - MARGIN * 2
    wrapLimit = floor(inner / ts)
    DrawFrame("f", box, w, h, sv.background, sv.border, sv.corners)
    local soft = { sv.border[1], sv.border[2], sv.border[3], (sv.border[4] or 1) * (sv.shape == "No frame" and 0 or 0.6) }
    PlaceSolid("divider", 1, titleH, w - 2, 1, soft, not sv.showTitle)
    -- The line between the two parts, in the top chat's colour
    local split = splitOn and P.SplitColor() or soft
    PlaceSolid("splitline", 1, titleH + upperH, w - 2, 1, { split[1], split[2], split[3], 0.8 }, not splitOn)
    PlaceSolid("divider2", 1, headerH, w - 2, 1, soft, not sv.showTabs)
    -- The typing bar sits just under the box
    bar:ClearAnchors()
    bar:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, GAP * px)
    barTall = 0 -- drawn again by DrawBar
    barRow:ClearAnchors()
    barRow:SetAnchor(TOPLEFT, bar, TOPLEFT, MARGIN * px, 0)
    barRow:SetDimensions(inner * px, BAR * px)
    barSpot:SetMouseEnabled(P.mouse)
    tagSpot:SetMouseEnabled(P.mouse)
    DrawTitle()
    tabsTop, tabsWide = titleH + upperH, inner
    DrawTabs()

    lower.view:ClearAnchors()
    lower.view:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, MARGIN * px, -3 * px)
    lower.view:SetDimensions(inner * px, (sv.rows - topRows) * sv.lineHeight * px)
    upper.view:ClearAnchors()
    upper.view:SetAnchor(TOPLEFT, box, TOPLEFT, MARGIN * px, (titleH + 2) * px)
    upper.view:SetDimensions(inner * px, max(1, topRows) * sv.lineHeight * px)
    upper.view:SetHidden(not splitOn)
    -- The game's own typing line, used as it is when the pixel one is off
    inputHost:ClearAnchors()
    inputHost:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, GAP * px)
    inputHost:SetDimensions(max(w * px, 300), 34)

    Rewrap()
    P.UpdateVisibility()
    DrawBar(true)
    P.DrawPins()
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
        bar:SetAlpha(a)
        if a == target then EM:UnregisterForUpdate("PixelChatLogFade") end
    end)
end

function P.Wake() SetAlphaSlowly(1) end

local function SlowTick() -- once a second
    local now = GetFrameTimeSeconds()
    if P.sv.history then P.sv.history.time = GetTimeStamp() end
    P.EnforceHidden()
    P.CheckSplit()
    P.PinTick()
    for _, pane in ipairs({ lower, upper }) do
        if pane.scroll > 0 and now - pane.touched > 20 then pane.scroll = 0; QueueDraw() end
    end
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
    if show and needsDraw then Draw() end
    -- With the pixel chat off, the typing bar still appears while typing
    bar:SetHidden(not (sv.hideStandard and sv.pixelTyping and (typing or (show and sv.typingBar))))
    inputHost:SetAlpha(typing and not sv.pixelTyping and 1 or 0)
    -- Hovering messages stay even when the chat is off or has faded
    if P.pinHost then
        P.pinHost:SetHidden(not (sv.pins and (typing or sv.showInMenus or HUD_FRAGMENT:IsShowing())))
        P.pinHost:SetDrawTier(DT_MEDIUM)
    end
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
    if blink ~= P.blinkOn then P.blinkOn = blink; cursor:SetHidden(not blink) end
    local k = barKey
    if k and not force and k[1] == text and k[2] == spot and k[3] == id and k[4] == target and k[5] == typing and k[6] == P.guildVersion then return end
    barKey = { text, spot, id, target, typing, P.guildVersion }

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
    -- A long name gets a line of its own, so there is always room to type
    local tagEnd, drop = tagW, 0
    if tagW > wrapLimit * 0.45 then tagW, drop = 0, 12 end
    local tallNow = BAR + ceil(drop * ts)
    if tallNow ~= barTall then
        barTall = tallNow
        local sv, wide = P.sv, inner + MARGIN * 2
        bar:SetDimensions(wide * px, barTall * px)
        DrawFrame("b", bar, wide, barTall, { sv.background[1], sv.background[2], sv.background[3], min(1, (sv.background[4] or 0) + 0.15) }, sv.border, sv.shape == "Classic" and sv.border or sv.corners, true)
        P.DrawPins()
    end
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
        if x >= 0 and x + it.w <= room + 1 then it.x, it.dy = x + tagW, drop; items[#items + 1] = it end
    end
    FillRow(barRow, { items = items }, 4, ts)
    cursor:ClearAnchors()
    cursor:SetAnchor(TOPLEFT, barRow, TOPLEFT, (tagW + cursorX - shift) * px * ts, (3 + drop) * px * ts)
    cursor:SetDimensions(px * ts, 9 * px * ts)
    tagSpot:ClearAnchors()
    tagSpot:SetAnchor(TOPLEFT, bar, TOPLEFT, 0, 0)
    tagSpot:SetDimensions((tagEnd * ts + MARGIN) * px, BAR * px)
end

local function SetTyping(on)
    typing = on
    EM:UnregisterForUpdate("PixelChatLogTyping")
    if on then
        EM:RegisterForUpdate("PixelChatLogTyping", 50, function() DrawBar() end)
        lastActivity = GetFrameTimeSeconds()
        P.Wake()
    end
    P.EnforceHidden()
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

-- The standard chat stays away until the player turns "Hide the standard chat" off.
-- Typing makes the game open its own window, so the window is blocked in three ways:
-- the game is told it should be hidden, it hides again if anything shows it, and it is see-through.
local function KeepHidden(control)
    if control.pixelHook then return end
    control.pixelHook = true
    control:SetHandler("OnEffectivelyShown", function(self)
        if P.sv.hideStandard then self:SetHidden(true) end
    end, "PixelChatLog")
end

local function BlockSystem(system)
    if not system.pixelBlocked then
        system.pixelBlocked = true
        local isHidden = system.IsHidden
        system.IsHidden = function(self, ...)
            if P.sv.hideStandard then return true end
            return isHidden(self, ...)
        end
    end
    KeepHidden(system.control)
    for _, container in pairs(system.containers) do KeepHidden(container.control) end
end

local function HideSystem(system)
    BlockSystem(system)
    if not system.control:IsControlHidden() then system.control:SetHidden(true) end
    if system.control:GetAlpha() ~= 0 then system.control:SetAlpha(0) end
    if system.chatBubble and not system.chatBubble:IsControlHidden() then system.chatBubble:SetHidden(true) end
    -- Extra chat windows are separate from the main one
    for _, container in pairs(system.containers) do
        if not container.control:IsControlHidden() then container.control:SetHidden(true) end
    end
end

-- Run once a second and whenever typing starts or stops, in case the game made a new window
function P.EnforceHidden()
    if not P.sv.hideStandard or not IsChatSystemAvailableForCurrentPlatform() then return end
    for _, system in ipairs(ChatSystems()) do HideSystem(system) end
end

function P.ApplyStandardChat()
    if not IsChatSystemAvailableForCurrentPlatform() then return end
    local hide = P.sv.hideStandard
    for _, system in ipairs(ChatSystems()) do
        if hide then
            MoveTypingLine(system)
            system.textEntry:GetControl():SetHidden(system ~= ZO_GetChatSystem())
            HideSystem(system)
        else
            ReturnTypingLine(system)
            system.control:SetAlpha(1)
            if system.chatBubble then system.chatBubble:SetHidden(false) end
            for _, container in pairs(system.containers) do
                if container.control ~= system.control then container.control:SetHidden(false) end
            end
            system:RefreshVisibility()
        end
    end
    if hide then SetTyping(false) else typing = false; P.UpdateVisibility() end
end

---------------------------------------------------------------------------
-- Who is on which alliance
---------------------------------------------------------------------------
local seenAlliance = {} -- learned from kills and from players you look at

local known, knownCount = {}, 0 -- names exactly as the game gives them, so repeats cost nothing
local function Learn(name, alliance)
    if not name or name == "" or known[name] == alliance or not ALLIANCE_ICON[alliance] then return end
    if knownCount > 2000 then known, knownCount, seenAlliance = {}, 0, {} end -- never grows without end
    if not known[name] then knownCount = knownCount + 1 end
    known[name] = alliance
    seenAlliance[zo_strlower(zo_strformat("<<1>>", name))] = alliance
end

local function LookUpAlliance(displayName, charName)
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

-- Remembers each answer for two minutes, instead of searching every guild for every message
local answers, answersUntil = {}, 0
function P.FindAlliance(displayName, charName)
    local key = displayName and displayName ~= "" and displayName or charName
    if not key then return nil end
    local now = GetFrameTimeSeconds()
    if now > answersUntil then answers, answersUntil = {}, now + 120 end
    if not answers[key] then answers[key] = LookUpAlliance(displayName, charName) end
    return answers[key]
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
local GUILD_SLOT, OFFICER_SLOT = {}, {}
for i = 1, 5 do
    GUILD_SLOT[_G["CHAT_CHANNEL_GUILD_" .. i]] = i
    OFFICER_SLOT[_G["CHAT_CHANNEL_OFFICER_" .. i]] = i
end

-- The guild behind /g1 to /g5, asked for by chat channel. This is the same name the game
-- puts on its own typing line, so it always matches where the message really goes.
local function GuildName(slot)
    local name = GetDynamicChatChannelName(_G["CHAT_CHANNEL_GUILD_" .. slot])
    if (not name or name == "") and slot <= GetNumGuilds() then name = GetGuildName(GetGuildId(slot)) end
    return name ~= "" and name or nil
end

local function GuildTag(channel, savedName)
    local slot = GUILD_SLOT[channel] or OFFICER_SLOT[channel]
    local name = slot and (savedName or GuildName(slot))
    if name then return OFFICER_SLOT[channel] and name .. " Officer Chat" or name end
end

-- ZONE, or Zone when small letters are on
local function Case(tag)
    if not tag or not P.sv.smallLetters then return tag end
    return (tag:gsub("(%a)(%a+)", function(a, b) return a .. b:lower() end))
end

-- The tag in the typing bar: the guild's real name, with Officer Chat after it for officers
function P.ChannelTag(channel)
    local info = CHANNEL[channel]
    if channel == CHAT_CHANNEL_EMOTE then return Case("EMOTE") end
    local slot = GUILD_SLOT[channel] or OFFICER_SLOT[channel]
    local name = slot and GuildName(slot)
    if name then
        local ending = OFFICER_SLOT[channel] and " Officer Chat" or " Guild Chat"
        -- Only shortened when it can't fit across the whole bar
        local letters, room = {}, floor(wrapLimit / ADVANCE) - 3
        for ch in name:gmatch("[\1-\127\194-\244][\128-\191]*") do letters[#letters + 1] = ch end
        if #letters + #ending > room then name = table.concat(letters, "", 1, max(1, room - #ending - 2)) .. ".." end
        return name .. ending
    end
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

function P.IsMe(m)
    if m.channel == CHAT_CHANNEL_WHISPER_SENT then return false end -- shows who it was sent to
    return (m.display and m.display ~= "" and m.display == GetDisplayName()) or zo_strformat("<<1>>", m.from) == GetUnitName("player")
end

-- Every player keeps the same colour each time they talk
local PLAYER_COLORS = {
    { 1.00, 0.55, 0.55 }, { 1.00, 0.70, 0.40 }, { 1.00, 0.87, 0.35 }, { 0.78, 0.93, 0.36 },
    { 0.45, 0.90, 0.50 }, { 0.36, 0.92, 0.78 }, { 0.42, 0.85, 1.00 }, { 0.52, 0.68, 1.00 },
    { 0.72, 0.60, 1.00 }, { 0.90, 0.58, 1.00 }, { 1.00, 0.55, 0.85 }, { 0.88, 0.72, 0.55 },
}
function P.PlayerColor(m)
    local name = zo_strlower(m.display and m.display ~= "" and m.display or zo_strformat("<<1>>", m.from))
    local sum = 7
    for i = 1, #name do sum = (sum * 31 + name:byte(i)) % 65521 end
    return PLAYER_COLORS[sum % #PLAYER_COLORS + 1]
end

-- Each kind of message knows how to turn its saved data into words
P.BUILD = {}

function P.NameColor(m, chan)
    local sv, color = P.sv, chan
    if sv.myNameOn and P.IsMe(m) then color = sv.myNameColor
    elseif sv.nameColor == "My own colour" then color = sv.nameCustom
    elseif sv.nameColor == "Each player" then color = P.PlayerColor(m)
    elseif m.key == "whisper" then color = chan
    elseif sv.nameColor == "White" then color = sv.messageColor
    elseif sv.nameColor == "Alliance" and m.alliance then color = ALLIANCE_COLOR[m.alliance] end
    return color
end

function P.NameOf(m)
    local sv, name = P.sv, zo_strformat("<<1>>", m.from)
    if m.display and m.display ~= "" and not IsDecoratedDisplayName(m.from) then
        if name == "" or sv.nameStyle == "@Name" or (sv.nameStyle == "Game setting" and ZO_ShouldPreferUserId()) then name = m.display end
    end
    return name
end

function P.BUILD.chat(m)
    local sv, info = P.sv, CHANNEL[m.channel]
    if not info then return {} end
    local npc, chan = m.key == "npc", P.ChannelColor(m.channel)
    local words = Start(m.stamp)

    local name = zo_strformat("<<1>>", m.from)
    if m.display and m.display ~= "" and not IsDecoratedDisplayName(m.from) then
        if sv.nameStyle == "@Name" or (sv.nameStyle == "Game setting" and ZO_ShouldPreferUserId()) then name = m.display end
    end
    local tag = sv.tags == "Names" and (GuildTag(m.channel, m.guild) or Case(info[2])) or sv.tags == "Full" and Case(info[2]) or sv.tags == "Short" and info[3]
    if not sv.guildTags and m.key:match("^guild") then tag = nil end
    if tag then
        -- Clicking the tag starts typing in that chat
        local link = not npc and { channel = m.key == "whisper" and CHAT_CHANNEL_WHISPER or m.channel, target = m.key == "whisper" and name or nil } or nil
        AddText(words, "[" .. tag .. "]", chan, link)
        AddText(words, "  ", chan)
    end
    if m.support then AddText(words, "[ZOS] ", { 0.976, 0.949, 0.647 }) end
    if m.alliance and sv.allianceIcons then AddIcon(words, ALLIANCE_ICON[m.alliance]) end
    local color = m.key == "npc" and chan or P.NameColor(m, chan)
    -- Clicking a name whispers that player; right-click opens the player menu
    -- PS5 and Xbox show account names without the @
    AddText(words, IsDecoratedDisplayName(name) and ZO_FormatUserFacingDisplayName(name) or name, color, not npc and ZO_LinkHandler_CreatePlayerLink(name) or nil)
    AddText(words, m.key == "emote" and " " or ": ", color)
    P.AddMarkup(words, m.text, MessageColor(m.key, chan))
    return words, m.channel == CHAT_CHANNEL_WHISPER and sv.whisperTint and sv.glowColor or nil
end

function P.BUILD.system(m)
    local words = Start(m.stamp)
    if P.sv.systemTags then AddText(words, "[" .. (m.source or "Game") .. "]  ", { 0.62, 0.62, 0.62 }) end
    P.AddMarkup(words, m.text, P.sv.systemColor)
    return words
end

-- "Luna has invited you to a group." and so on
local GROUP_TEXT = {
    invite = " has invited you to a group.", join = " has joined the group.", leave = " has left the group.",
    kick = " was removed from the group.", disband = "The group has disbanded.",
    myjoin = "You have joined a group.", myleave = "You have left the group.", mykick = "You were removed from the group.",
}
function P.BUILD.group(m)
    local sv, chan, words = P.sv, P.ChannelColor(CHAT_CHANNEL_PARTY), Start(m.stamp)
    if sv.tags ~= "Off" then
        AddText(words, "[" .. (sv.tags == "Short" and "P" or Case("GROUP")) .. "]  ", chan)
    end
    if m.from ~= "" then
        if m.alliance and sv.allianceIcons then AddIcon(words, ALLIANCE_ICON[m.alliance]) end
        local name = P.NameOf(m)
        AddText(words, IsDecoratedDisplayName(name) and ZO_FormatUserFacingDisplayName(name) or name, P.NameColor(m, chan), ZO_LinkHandler_CreatePlayerLink(name))
    end
    AddText(words, GROUP_TEXT[m.what] or "", sv.messageColor)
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

---------------------------------------------------------------------------
-- Messages that keep hovering
---------------------------------------------------------------------------
local pins, pinFrames, pinHost = {}, {}, nil

-- Lower case words with single spaces, so "LFG!!" and "lfg" match
local function Plain(text)
    text = text:gsub("|H.-|h(.-)|h", " %1 "):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return " " .. zo_strlower(text):gsub("[^%w\128-\255]+", " ") .. " "
end

local function HasWord(plain, word)
    word = Plain(word)
    return word:find("%S") ~= nil and plain:find(word, 1, true) ~= nil
end

function P.ShouldPin(m)
    local sv = P.sv
    if not sv.pins or m.k ~= "chat" or m.key == "npc" or m.channel == CHAT_CHANNEL_WHISPER_SENT then return false end
    if P.IsMe(m) then return false end
    if m.key == "whisper" and sv.pinWhispers then return true end
    if sv.pinOfficer and m.key:match("^guild") and CHANNEL[m.channel][2]:match("^OFFICER") then return true end
    local plain = Plain(m.text)
    if sv.pinLFG and (plain:find(" lfg ", 1, true) or plain:find(" lf%d*m? ") or plain:find(" looking for ", 1, true)) then return true end
    if sv.pinName and (HasWord(plain, GetUnitName("player")) or HasWord(plain, (GetDisplayName():gsub("^@", "")))) then return true end
    for word in sv.pinWords:gmatch("[^,]+") do
        if HasWord(plain, word) then return true end
    end
    return false
end

function P.Pin(m)
    if m.key ~= "whisper" then -- the same player repeating themselves takes one spot
        for i = #pins, 1, -1 do
            if pins[i].data.from == m.from and pins[i].data.key == m.key then table.remove(pins, i) end
        end
    end
    pins[#pins + 1] = { data = m, born = GetFrameTimeSeconds() }
    P.DrawPins()
end

-- Clears one hovering message, or all of them
function P.Unpin(pin)
    if not pin then pins = {} end
    for i = #pins, 1, -1 do if pins[i] == pin then table.remove(pins, i) end end
    P.DrawPins()
end

local function UnpinWhere(test)
    local changed
    for i = #pins, 1, -1 do if test(pins[i]) then table.remove(pins, i); changed = true end end
    if changed then P.DrawPins() end
end

-- The thin lines that show how much time each message has left
local function DrawTimers()
    local sv, now = P.sv, GetFrameTimeSeconds()
    for i, f in ipairs(pinFrames) do
        local pin = pins[i]
        local t = f.timer
        if pin and t then
            local left = sv.pinSeconds > 0 and max(0, 1 - (now - pin.born) / sv.pinSeconds) or 0
            t:SetHidden(not sv.pinTimer or left <= 0)
            t:SetDimensions(max(1, inner * left) * px, px)
        end
    end
end

function P.PinTick()
    local now, keep = GetFrameTimeSeconds(), P.sv.pinSeconds
    if keep > 0 then UnpinWhere(function(pin) return now - pin.born >= keep end) end
end

local function HideFrame(name)
    for i = 1, frameCount[name] or 0 do solids[name .. i]:SetHidden(true) end
end

function P.DrawPins()
    if not box then return end
    if not pinHost then
        pinHost = WM:CreateTopLevelWindow("PixelChatLogPins")
        pinHost:SetClampedToScreen(true)
        P.pinHost = pinHost
    end
    local sv = P.sv
    while #pins > sv.pinMax do table.remove(pins, 1) end
    if not sv.pins then pins = {} end
    P.UpdateVisibility()
    local wide, line = inner + MARGIN * 2, sv.lineHeight * ts
    local together = sv.pinStyle == "One box"
    local y = 0
    for i, pin in ipairs(pins) do
        local f = pinFrames[i]
        if not f then
            f = { control = WM:CreateControl(nil, pinHost, CT_CONTROL), rows = {} }
            f.close = NewRow(f.control)
            pinFrames[i] = f
        end
        local wrapped = P.Wrap(P.BUILD[pin.data.k](pin.data), wrapLimit - 10)
        local count = min(3, #wrapped)
        if #wrapped > count then -- say that there is more
            local items = wrapped[count].items
            while #items > 1 and items[#items].x > wrapLimit - 34 do items[#items] = nil end
            local last = items[#items]
            for n = 0, 2 do items[#items + 1] = { g = P.GLYPH["."], c = last.c, x = last.x + last.w + n * 4, w = 4 } end
        end
        local tall = ceil(count * line + 4)
        local color = P.ChannelColor(pin.data.channel)
        f.control:ClearAnchors()
        f.control:SetAnchor(TOPLEFT, pinHost, TOPLEFT, 0, y * px)
        f.control:SetDimensions(wide * px, tall * px)
        f.control:SetHidden(false)
        if together then
            HideFrame("p" .. i .. "_")
        else
            DrawFrame("p" .. i .. "_", f.control, wide, tall, sv.pinBack, color, color, true)
        end
        if not f.timer then
            f.timer = WM:CreateControl(nil, f.control, CT_TEXTURE)
            f.timer:SetDrawLayer(DL_BACKGROUND)
            f.timer:SetDrawLevel(6)
        end
        f.timer:ClearAnchors()
        f.timer:SetAnchor(TOPLEFT, f.control, TOPLEFT, MARGIN * px, (tall - (together and 1 or 2)) * px)
        f.timer:SetColor(color[1], color[2], color[3], 0.8)
        for n = 1, 3 do
            local row = f.rows[n]
            if n <= count then
                if not row then row = NewRow(f.control); f.rows[n] = row end
                row:ClearAnchors()
                row:SetAnchor(TOPLEFT, f.control, TOPLEFT, MARGIN * px, (2 + (n - 1) * line) * px)
                row:SetDimensions(inner * px, line * px)
                FillRow(row, wrapped[n], ceil((sv.lineHeight - 7) / 2), ts)
                row:SetHidden(false)
            elseif row then
                row:SetHidden(true)
            end
        end
        f.close:ClearAnchors()
        f.close:SetAnchor(TOPLEFT, f.control, TOPLEFT, (wide - MARGIN - 5 * ts) * px, 2 * px)
        f.close:SetDimensions(6 * ts * px, line * px)
        FillRow(f.close, { items = { { g = P.GLYPH["X"], c = color, x = 0, w = ADVANCE, link = { unpin = pin } } } }, ceil((sv.lineHeight - 7) / 2), ts)
        f.close:SetHidden(not P.mouse)
        y = y + tall + (together and 1 or 2)
    end
    for i = #pins + 1, #pinFrames do pinFrames[i].control:SetHidden(true) end
    if together and #pins > 0 then
        y = y + 1
        DrawFrame("pinbox", pinHost, wide, y, sv.pinBack, sv.border, sv.corners, true)
    else
        HideFrame("pinbox")
    end
    DrawTimers()
    -- The lines only need to move while something is hovering
    EM:UnregisterForUpdate("PixelChatLogPinTimer")
    if #pins > 0 and sv.pinSeconds > 0 then
        EM:RegisterForUpdate("PixelChatLogPinTimer", 200, function() P.PinTick(); DrawTimers() end)
    end

    local screenW, screenH = GuiRoot:GetDimensions()
    local place = sv.pinPlace
    if place == "Above the chat" and box:GetTop() - (TOP + y + 1) * px < 0 then place = "Below the chat" end
    pinHost:SetDimensions(wide * px, max(1, y) * px)
    pinHost:ClearAnchors()
    if place == "Above the chat" then
        pinHost:SetAnchor(BOTTOMLEFT, box, TOPLEFT, 0, -(TOP + 1) * px)
    elseif place == "Below the chat" then
        pinHost:SetAnchor(TOPLEFT, box, BOTTOMLEFT, 0, (GAP + (sv.hideStandard and max(BAR, barTall) + 2 or 0)) * px)
    else
        pinHost:SetAnchor(TOP, GuiRoot, TOP, 0, screenH * (place == "Top of the screen" and 0.08 or 0.3))
    end
end

function P.OnChat(_, channel, fromName, text, isSupport, displayName)
    local info = CHANNEL[channel]
    if not info then return end
    local npc = info[1] == "npc"
    local message = {
        k = "chat", key = info[1], channel = channel, from = fromName, display = displayName,
        text = npc and zo_strformat("<<1>>", text) or P.ReadQuickChat(text),
        guild = info[1]:match("^guild(%d)$") and GuildName(tonumber(info[1]:match("%d"))) or nil, support = isSupport or nil,
        alliance = not npc and P.FindAlliance(displayName, fromName) or nil, stamp = Stamp(),
    }
    -- An important message always goes in the chat log as well, even from a chat that is switched off
    local important = P.ShouldPin(message)
    if important or P.sv[info[1]] then P.AddEntry(message) end
    if important then
        P.Pin(message)
    elseif channel == CHAT_CHANNEL_WHISPER_SENT then -- answered, so it can stop hovering
        UnpinWhere(function(pin)
            local m = pin.data
            return m.key == "whisper" and (m.from == fromName or (m.display and m.display ~= "" and m.display == displayName))
        end)
    end
end

-- The name of the add-on that is printing right now, or nil when it is the game itself
local function PrintedBy()
    if not debug or not debug.traceback then return nil end
    local library
    for name in debug.traceback():gmatch("[Aa]dd[Oo]ns/([^/\n]+)/") do
        if name ~= P.name then
            if not name:find("^Lib") then return name end
            library = library or name
        end
    end
    return library
end

local function OnlyNumbers(text)
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return text:find("%d") ~= nil and text:find("^[%s%d%.,:;%+%-/%%%(%)]+$") ~= nil
end

-- Everything the game itself prints: loot add-ons, friends logging on, errors and so on
function P.OnFormatted(message, category, _, fromDisplayName, rawText, _, overrideColor)
    if not P.sv.system or not message or message == "" then return end
    if category ~= CHAT_CATEGORY_SYSTEM and (rawText or fromDisplayName) then return end -- player chat, handled above
    if category == CHAT_CATEGORY_SYSTEM and overrideColor and overrideColor == ZO_WHITE then return end -- kill feed, handled below
    message = tostring(message)
    local source = PrintedBy()
    if source and P.sv.hideNumbers and OnlyNumbers(message) then return end
    P.AddEntry({ k = "system", key = "system", text = message, category = category, source = source, stamp = Stamp() })
end

local quietUntil = 0
local function GroupNote(what, charName, displayName)
    if not P.sv.groupNotes then return end
    local note = {
        k = "group", key = "groupNote", channel = CHAT_CHANNEL_PARTY, what = what, from = charName or "", display = displayName,
        alliance = charName and P.FindAlliance(displayName, charName) or nil, stamp = Stamp(),
    }
    P.AddEntry(note)
    return note
end

local function ClearInvites()
    UnpinWhere(function(pin) return pin.data.what == "invite" end)
end

-- With "only while in a group" on, the box splits and joins up again by itself
function P.CheckSplit()
    local sv = P.sv
    if sv.split and sv.splitGrouped and splitOn ~= (GetGroupSize() > 0) then P.Layout() end
end

function P.OnGroupInvite(_, charName, displayName)
    local note = GroupNote("invite", charName, displayName)
    if note and P.sv.pins and P.sv.pinInvites then P.Pin(note) end
end

function P.OnGroupJoined(_, charName, displayName, isMe)
    local now = GetFrameTimeSeconds()
    if isMe then
        quietUntil = now + 3 -- the members already in the group are not news
        ClearInvites()
        GroupNote("myjoin")
    elseif now > quietUntil then
        GroupNote("join", charName, displayName)
    end
end

function P.OnGroupLeft(_, charName, reason, isMe, _, displayName, byVote)
    local now = GetFrameTimeSeconds()
    if reason == GROUP_LEAVE_REASON_DISBAND or reason == GROUP_LEAVE_REASON_DESTROYED then
        -- Everyone leaves at once, so say it once
        if now > quietUntil then GroupNote("disband") end
        quietUntil = now + 3
    elseif isMe then
        -- The game prints its own line when a vote removes you
        if not (reason == GROUP_LEAVE_REASON_KICKED and byVote) then
            GroupNote(reason == GROUP_LEAVE_REASON_KICKED and "mykick" or "myleave")
        end
        quietUntil = now + 3
    elseif now > quietUntil then
        GroupNote(reason == GROUP_LEAVE_REASON_KICKED and "kick" or "leave", charName, displayName)
    end
end

local recentKills = {}
function P.OnKill(_, place, killerDisplay, killerChar, killerSide, _, victimDisplay, victimChar, victimSide, _, isKillLocation)
    local arena = IsActiveWorldBattleground()
    if not arena then
        Learn(killerDisplay, killerSide); Learn(killerChar, killerSide)
        Learn(victimDisplay, victimSide); Learn(victimChar, victimSide)
    end
    if not P.sv.kills then return end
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

-- Plays the flash again on the newest message, to see a new colour straight away
function P.ReplayFlash()
    local last = entries[#entries]
    if not last then P.TestLines(); return end
    last.born = GetFrameTimeSeconds()
    P.Wake()
    Draw()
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
    if P.sv.pins then
        P.Pin({ k = "chat", key = "whisper", channel = CHAT_CHANNEL_WHISPER, from = "Fox", text = "Good fight at Bruma!", alliance = ALLIANCE_EBONHEART_PACT, stamp = Stamp() })
    end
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
        local titleH, tabsH, extra = HeaderHeights()
        -- Dragging an edge makes room for more words and lines. The letters keep their size.
        sv.letters = max(26, min(90, floor((w / px - MARGIN * 2) / ADVANCE + 0.5)))
        sv.rows = max(3, min(25, floor((h / px - titleH - tabsH - extra - 6) / sv.lineHeight + 0.5)))
        w = (sv.letters * ADVANCE + MARGIN * 2) * px
        h = (titleH + tabsH + extra + sv.rows * sv.lineHeight + 6 + TOP + (sv.hideStandard and BAR + GAP or 0)) * px
        local freeW, freeH = max(1, screenW - w), max(1, screenH - h)
        sv.x = max(0, min(100, floor(box:GetLeft() / freeW * 1000 + 0.5) / 10))
        sv.y = max(0, min(100, floor((box:GetTop() - TOP * px) / freeH * 1000 + 0.5) / 10))
        P.Layout()
    end
    box:SetHandler("OnMoveStop", Remember)
    box:SetHandler("OnResizeStop", Remember)
    P.box = box

    lower.view = WM:CreateControl("PixelChatLogView", box, CT_CONTROL)
    upper.view = WM:CreateControl("PixelChatLogTopView", box, CT_CONTROL)
    titleRow = NewRow(box)
    tabRow = NewRow(box)
    bar = WM:CreateTopLevelWindow("PixelChatLogBar") -- on its own, so it can show without the box
    bar:SetHidden(true)
    bar:SetClampedToScreen(true)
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

    -- 1.5: start from a hidden standard chat, since earlier versions could bring it back by themselves
    if P.sv.look < 15 then P.sv.hideStandard, P.sv.look = true, 15 end
    if P.sv.look < 20 then -- 2.0: the new, shorter starting time, unless the player had picked one
        if P.sv.pinSeconds == 120 then P.sv.pinSeconds = 30 end
        P.sv.look = 20
    end

    CreateBox()
    P.Layout()
    SetUpHistory()
    P.BuildSettings()
    P.ApplyStandardChat()

    EM:RegisterForEvent(P.name, EVENT_CHAT_MESSAGE_CHANNEL, P.OnChat)
    EM:RegisterForEvent(P.name, EVENT_PVP_KILL_FEED_DEATH, P.OnKill)
    EM:RegisterForEvent(P.name, EVENT_GROUP_UPDATE, P.CheckSplit)
    EM:RegisterForEvent(P.name, EVENT_GROUP_INVITE_RECEIVED, P.OnGroupInvite)
    EM:RegisterForEvent(P.name, EVENT_GROUP_INVITE_REMOVED, ClearInvites)
    EM:RegisterForEvent(P.name, EVENT_GROUP_MEMBER_JOINED, P.OnGroupJoined)
    EM:RegisterForEvent(P.name, EVENT_GROUP_MEMBER_LEFT, P.OnGroupLeft)
    CHAT_ROUTER:RegisterCallback("FormattedChatMessage", P.OnFormatted)
    EM:RegisterForEvent(P.name, EVENT_CHAT_CATEGORY_COLOR_CHANGED, function() Rewrap(); DrawTabs(); DrawBar(true) end)
    -- Guild names arrive a moment after logging in, and the order can change on joining or leaving one
    P.guildVersion = 0
    local function GuildsChanged()
        P.guildVersion = P.guildVersion + 1
        DrawTabs()
        Rewrap()
        DrawBar(true)
    end
    EM:RegisterForEvent(P.name, EVENT_GUILD_DATA_LOADED, GuildsChanged)
    EM:RegisterForEvent(P.name, EVENT_GUILD_SELF_JOINED_GUILD, GuildsChanged)
    EM:RegisterForEvent(P.name, EVENT_GUILD_SELF_LEFT_GUILD, GuildsChanged)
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
        elseif arg == "split" then sv.split = not sv.split; P.Layout()
        elseif arg == "test" then P.TestLines()
        elseif arg == "clear" then P.Clear()
        elseif arg == "unpin" then P.Unpin()
        elseif arg == "on" or arg == "off" then sv.enabled = arg == "on"; P.Layout(); P.ApplyStandardChat()
        elseif arg == "standard" then sv.hideStandard = not sv.hideStandard; P.Layout(); P.ApplyStandardChat()
        elseif arg == "reset" then P.Reset()
        elseif arg:match("^size %d+$") then
            sv.size = max(P.MIN_SIZE, min(P.MAX_SIZE, tonumber(arg:match("%d+")))); P.Layout()
        elseif arg:match("^text %d+$") then
            sv.textScale = max(P.MIN_TEXT, min(P.MAX_TEXT, tonumber(arg:match("%d+")))); P.Layout()
        elseif arg:match("^tab ") then P.SelectTab((arg:sub(5):gsub("^g(%d)$", "guild%1")), true)
        else CHAT_ROUTER:AddSystemMessage("/pixelchat split, unlock, lock, size 100, text 100, tab all, tab zone, tab group, tab whisper, tab g1, test, unpin, clear, on, off, standard, reset") end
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
