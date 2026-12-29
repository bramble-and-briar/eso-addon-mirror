-- Pixel Kills: pixel font and icons, drawn from plain coloured squares.
-- No image or font files are used, so nothing can fail to load on console.
PixelKills = PixelKills or {}
local PK = PixelKills

local FONT = {
A="01110 10001 10001 11111 10001 10001 10001", B="11110 10001 10001 11110 10001 10001 11110",
C="01111 10000 10000 10000 10000 10000 01111", D="11110 10001 10001 10001 10001 10001 11110",
E="11111 10000 10000 11110 10000 10000 11111", F="11111 10000 10000 11110 10000 10000 10000",
G="01111 10000 10000 10011 10001 10001 01111", H="10001 10001 10001 11111 10001 10001 10001",
I="111 010 010 010 010 010 111",               J="00111 00001 00001 00001 00001 10001 01110",
K="10001 10010 10100 11000 10100 10010 10001", L="10000 10000 10000 10000 10000 10000 11111",
M="10001 11011 10101 10101 10001 10001 10001", N="10001 11001 11001 10101 10011 10011 10001",
O="01110 10001 10001 10001 10001 10001 01110", P="11110 10001 10001 11110 10000 10000 10000",
Q="01110 10001 10001 10001 10101 10010 01101", R="11110 10001 10001 11110 10100 10010 10001",
S="01111 10000 10000 01110 00001 00001 11110", T="11111 00100 00100 00100 00100 00100 00100",
U="10001 10001 10001 10001 10001 10001 01110", V="10001 10001 10001 10001 10001 01010 00100",
W="10001 10001 10001 10101 10101 11011 10001", X="10001 10001 01010 00100 01010 10001 10001",
Y="10001 10001 01010 00100 00100 00100 00100", Z="11111 00001 00010 00100 01000 10000 11111",
["0"]="01110 10001 10011 10101 11001 10001 01110", ["1"]="010 110 010 010 010 010 111",
["2"]="01110 10001 00001 00110 01000 10000 11111", ["3"]="11110 00001 00001 01110 00001 00001 11110",
["4"]="10010 10010 10010 11111 00010 00010 00010", ["5"]="11111 10000 11110 00001 00001 10001 01110",
["6"]="01110 10000 10000 11110 10001 10001 01110", ["7"]="11111 00001 00010 00100 00100 01000 01000",
["8"]="01110 10001 10001 01110 10001 10001 01110", ["9"]="01110 10001 10001 01111 00001 00001 01110",
["!"]="1 1 1 1 1 0 1", ["?"]="01110 10001 00001 00110 00100 00000 00100",
["."]="0 0 0 0 0 0 1", [","]="00 00 00 00 00 01 10", ["'"]="1 1 0 0 0 0 0", [":"]="0 0 1 0 1 0 0",
["-"]="000 000 000 111 000 000 000", ["+"]="000 000 010 111 010 000 000",
["/"]="001 001 010 010 010 100 100", ["%"]="11001 11001 00010 00100 01000 10011 10011",
["&"]="01100 10010 10100 01000 10101 10010 01101",
[" "]="000 000 000 000 000 000 000",
}

PK.ICONS = {
    sword = "0000011 0000111 0001110 1011100 0111000 0110000 1101000",
    skull = "0111110 1111111 1001001 1001001 1111111 0111110 0101010",
    flame = "0001000 0011000 0011010 0111110 1110111 1100011 0111110",
}

-- Light at the top, darker at the bottom: the 32-bit look.
local BANDS = { { 0, 1 }, { 2, 2 }, { 3, 4 }, { 5, 6 } }

-- Cover a mask with as few rectangles as possible: { x, y, width, height }
local function Cover(mask, x0, y0, x1, y1, out, band)
    for y = y0, y1 do
        for x = x0, x1 do
            if mask[y][x] then
                local w, h = 1, 1
                while x + w <= x1 and mask[y][x + w] do w = w + 1 end
                local grow = true
                while grow and y + h <= y1 do
                    for i = x, x + w - 1 do if not mask[y + h][i] then grow = false break end end
                    if grow then h = h + 1 end
                end
                for yy = y, y + h - 1 do for xx = x, x + w - 1 do mask[yy][xx] = false end end
                out[#out + 1] = { x, y, w, h, band }
            end
        end
    end
end

-- Each letter is worked out once, then reused.
local cache = {}
local function Shape(bitmap)
    local g = cache[bitmap]
    if g then return g end
    g = { w = 0, fill = {}, edge = {} }
    local rows = {}
    for line in bitmap:gmatch("%S+") do rows[#rows + 1] = line g.w = #line end
    local fill, edge = {}, {}
    for y = -1, 7 do fill[y], edge[y] = {}, {} end
    for y = 0, 6 do
        for x = 0, g.w - 1 do
            if rows[y + 1]:sub(x + 1, x + 1) == "1" then
                fill[y][x] = true
                for dy = -1, 1 do for dx = -1, 1 do edge[y + dy][x + dx] = true end end
            end
        end
    end
    for b, r in ipairs(BANDS) do Cover(fill, 0, r[1], g.w - 1, r[2], g.fill, b) end
    Cover(edge, -1, -1, g.w, 7, g.edge)
    cache[bitmap] = g
    return g
end

-- Keep only letters the pixel font can draw.
function PK.CleanText(text)
    text = zo_strupper(text or ""):gsub(".", function(ch) return FONT[ch] and ch or "" end)
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function PK.TextWidth(text)
    local w = 0
    for i = 1, #text do
        w = w + Shape(FONT[text:sub(i, i)] or FONT["?"]).w + 1
    end
    return zo_max(w - 1, 0)
end

-- One "pixel" in UI units, snapped to whole screen pixels so edges stay sharp.
function PK.PixelSize(size)
    local g = GetUIGlobalScale()
    if not g or g <= 0 then g = 1 end
    return zo_max(zo_round(size * g), 1) / g
end

----------------------------------------------------------------------
-- Canvas: a pool of coloured rectangles living inside one control
----------------------------------------------------------------------
local Canvas = {}
Canvas.__index = Canvas

function PK.NewCanvas(parent, prepare)
    local c = setmetatable({ parent = parent, pool = {}, used = 0, px = 1 }, Canvas)
    -- Build the pieces during the loading screen, not in the middle of a fight.
    for i = 1, prepare or 0 do c:NewPiece() end
    return c
end

function Canvas:NewPiece()
    local t = WINDOW_MANAGER:CreateControl(nil, self.parent, CT_TEXTURE)
    t:SetHidden(true)
    local p = { t = t, shown = false }
    self.pool[#self.pool + 1] = p
    return p
end

function Canvas:Begin(px)
    self.px = px
    self.used = 0
end

function Canvas:Finish()
    for i = self.used + 1, #self.pool do
        local p = self.pool[i]
        if not p.shown then break end
        p.shown = false
        p.t:SetHidden(true)
    end
end

-- Only tells the game about things that actually changed.
function Canvas:Rect(x, y, w, h, r, g, b, a, level)
    self.used = self.used + 1
    local p = self.pool[self.used] or self:NewPiece()
    local t, px = p.t, self.px
    x, y, w, h = x * px, y * px, w * px, h * px
    if p.x ~= x or p.y ~= y then p.x, p.y = x, y t:SetSimpleAnchorParent(x, y) end
    if p.w ~= w or p.h ~= h then p.w, p.h = w, h t:SetDimensions(w, h) end
    if p.r ~= r or p.g ~= g or p.b ~= b or p.a ~= a then p.r, p.g, p.b, p.a = r, g, b, a t:SetColor(r, g, b, a) end
    if p.level ~= level then p.level = level t:SetDrawLevel(level) end
    if not p.shown then p.shown = true t:SetHidden(false) end
    return p
end

local function Shade(v, band)
    if band == 1 then v = v + (1 - v) * 0.45
    elseif band == 2 then v = v + (1 - v) * 0.18
    elseif band == 4 then v = v * 0.70 end
    return v < 0 and 0 or v > 1 and 1 or v
end

function Canvas:Bitmap(bitmap, x, y, color, outline)
    local g = Shape(bitmap)
    if outline then
        for i = 1, #g.edge do
            local e = g.edge[i]
            self:Rect(x + e[1], y + e[2], e[3], e[4], 0.03, 0.02, 0.06, 1, 2)
        end
    end
    local c1, c2, c3 = color[1], color[2], color[3]
    for i = 1, #g.fill do
        local e = g.fill[i]
        local b = e[5]
        self:Rect(x + e[1], y + e[2], e[3], e[4], Shade(c1, b), Shade(c2, b), Shade(c3, b), 1, 3)
    end
    return g.w
end

function Canvas:Text(text, x, y, color, outline)
    for i = 1, #text do
        x = x + self:Bitmap(FONT[text:sub(i, i)] or FONT["?"], x, y, color, outline) + 1
    end
    return x - 1
end
