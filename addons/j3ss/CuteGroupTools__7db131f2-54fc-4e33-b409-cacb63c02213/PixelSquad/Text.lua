-- Pixel text drawn from a texture sheet, so it can take any colour and any size.
local PS = PixelSquad
local chars = {}           -- reused for every text, so drawing leaves no garbage behind
local CHAR_PATTERN = "[%z\1-\127\194-\244][\128-\191]*"

local Text = {}
Text.__index = Text
PS.Text = Text

function Text:New(parent, level, font)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    control:SetDimensions(1, 1)
    return setmetatable({
        font = PS.FONTS[font or "chunky"],
        control = control, level = level, glyphs = {}, used = 0, width = 0, fullWidth = 0,
        x = 0, y = 0, align = LEFT, maxWidth = nil, px = 1, k = 1, str = nil,
        color = { 1, 1, 1, 1 }, edge = { 0, 0, 0, 1 },
    }, Text)
end

-- Width of a piece of text in the font's own units.
function Text.Width(fontName, str)
    local font, width = PS.FONTS[fontName], 0
    for ch in str:gmatch(CHAR_PATTERN) do
        local g = font.glyphs[ch]
        width = width + (g and g[5] or font.space)
    end
    return width
end

local function Retexture(self)
    local suffix = self.small and "_small.dds" or ".dds"
    for _, pair in ipairs(self.glyphs) do
        pair.edge:SetTexture(self.font.edge .. suffix)
        pair.fill:SetTexture(self.font.fill .. suffix)
    end
end

function Text:UseFont(name)
    local font = PS.FONTS[name] or PS.FONTS.chunky
    if font == self.font then return end
    self.font = font
    Retexture(self)
    self:Draw()
end

local function MakeGlyph(self)
    local function Layer(file, level, color)
        local t = WINDOW_MANAGER:CreateControl(nil, self.control, CT_TEXTURE)
        t:SetTexture(file)
        t:SetDrawLayer(DL_CONTROLS)
        t:SetDrawLevel(level)
        t:SetColor(unpack(color))
        return t
    end
    local suffix = self.small and "_small.dds" or ".dds"
    return { edge = Layer(self.font.edge .. suffix, self.level, self.edge), fill = Layer(self.font.fill .. suffix, self.level + 1, self.color) }
end

local function Measure(font, chars, count)
    local width = 0
    for i = 1, count do
        local g = font.glyphs[chars[i]]
        width = width + (g and g[5] or font.space)
    end
    return zo_max(0, width - 1)
end

local function HideFrom(self, first)
    for i = first, self.used do
        self.glyphs[i].edge:SetHidden(true)
        self.glyphs[i].fill:SetHidden(true)
    end
    self.used = first - 1
end

-- Names with letters the pixel sheet lacks (Cyrillic, Japanese...) use the game's font.
local function DrawFallback(self)
    if not self.label then
        local label = WINDOW_MANAGER:CreateControl(nil, self.control, CT_LABEL)
        label:SetDrawLayer(DL_CONTROLS)
        label:SetDrawLevel(self.level + 1)
        label:SetMaxLineCount(1)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        self.label = label
    end
    -- Letters here are sized to match the capital height of the pixel font.
    local label, px, k = self.label, self.px, self.k * self.font.capHeight / 10
    -- Every new size makes the game build a whole font, so sizes go in steps of four and only change when they must.
    local size = zo_clamp(zo_round(13 * px * k / 4) * 4, 8, 96)
    if self.labelSize ~= size then
        self.labelSize = size
        label:SetFont(string.format("$(GAMEPAD_BOLD_FONT)|%d|thick-outline", size))
    end
    label:SetColor(unpack(self.color))
    label:ClearAnchors()
    if self.maxWidth then
        label:SetDimensionConstraints(0, 0, self.maxWidth * px, 0)
    end
    label:SetText(self.str)
    label:SetHidden(false)
    self.width = zo_ceil(label:GetTextWidth() / px)
    self.fullWidth = self.width
    local left = self.x
    if self.align == RIGHT then left = left - self.width elseif self.align == CENTER then left = left - self.width / 2 end
    label:SetAnchor(TOPLEFT, self.control, TOPLEFT, left * px, (self.y - 3 * k) * px)
end

function Text:Draw()
    if not self.str then return end
    self.drawnX, self.drawnY = self.x, self.y
    PS.Move(self.control, self.control:GetParent(), 0, 0)
    local font = self.font
    local glyphs, cellW, cellH, sheet = font.glyphs, font.cellWidth, font.cellHeight, font.sheet
    local count, known = 0, true
    for ch in self.str:gmatch(CHAR_PATTERN) do
        count = count + 1
        chars[count] = ch
        if ch ~= " " and not glyphs[ch] then known = false end
    end
    if not known then
        HideFrom(self, 1)
        DrawFallback(self)
        return
    end
    if self.label then self.label:SetHidden(true) end

    local width = Measure(self.font, chars, count)
    self.fullWidth = width * self.k
    local limit = self.maxWidth and self.maxWidth / self.k
    if limit and width > limit then
        while count > 1 and width > limit do
            chars[count] = nil
            count = count - 1
            chars[count] = "."
            if count > 1 then chars[count - 1] = "." end
            width = Measure(self.font, chars, count)
        end
    end
    self.width = width * self.k

    -- x and y are in art pixels; letters have their own size, "k" times that.
    local px, pen, used = self.px * self.k, 0, 0
    -- Small letters use a softened half-size sheet, so thin strokes stay even at every size.
    local small = px * GetUIGlobalScale() < font.smallBelow
    if small ~= (self.small or false) then
        self.small = small
        Retexture(self)
    end
    if self.align == RIGHT then pen = -width elseif self.align == CENTER then pen = -zo_floor(width / 2) end
    local originX = self.x * self.px
    local top = self.y * self.px - font.capRow * px
    for i = 1, count do
        local g = glyphs[chars[i]]
        if g then
            used = used + 1
            local pair = self.glyphs[used]
            if not pair then
                pair = MakeGlyph(self)
                self.glyphs[used] = pair
            end
            local w = g[3] + font.pad * 2
            local l, t = g[1] * cellW, g[2] * cellH
            local left = originX + (pen + g[4] - font.pad) * px
            for layer = 1, 2 do
                local tex = layer == 1 and pair.edge or pair.fill
                tex:SetTextureCoords(l / sheet, (l + w) / sheet, t / sheet, (t + cellH) / sheet)
                PS.Size(tex, w * px, cellH * px)
                PS.Move(tex, self.control, left, top)
                tex:SetHidden(false)
            end
        end
        pen = pen + (g and g[5] or font.space)
    end
    local previous = self.used
    self.used = zo_max(previous, used)
    HideFrom(self, used + 1)
end

-- Makes letters ahead of time, so the first long word in a fight has nothing left to build.
function Text:Prepare(count)
    for i = #self.glyphs + 1, count do
        local pair = MakeGlyph(self)
        pair.edge:SetHidden(true)
        pair.fill:SetHidden(true)
        self.glyphs[i] = pair
    end
end

function Text:SetText(str)
    if str == self.str then return end
    self.str = str
    self:Draw()
end

function Text:Place(px, k, x, y, align, maxWidth)
    if self.px == px and self.k == k and self.x == x and self.y == y and self.align == align and self.maxWidth == maxWidth then return end
    local onlyMoved = self.px == px and self.k == k and self.align == align and self.maxWidth == maxWidth
    self.px, self.k, self.x, self.y, self.align, self.maxWidth = px, k, x, y, align, maxWidth
    if onlyMoved and self.str and self.used > 0 then
        -- Slide the whole word instead of rebuilding every letter.
        PS.Move(self.control, self.control:GetParent(), (x - self.drawnX) * px, (y - self.drawnY) * px)
        return
    end
    self:Draw()
end

-- How wide the text comes out at this size when it may take up to maxWidth. Redraws only when that is not known yet.
function Text:WidthWithin(px, k, maxWidth)
    self:Place(px, k, self.x, self.y, self.align, maxWidth)
    return self.width
end

function Text:SetColors(color, edge)
    local c, e = self.color, self.edge
    if c[1] == color[1] and c[2] == color[2] and c[3] == color[3] and c[4] == color[4]
        and e[1] == edge[1] and e[2] == edge[2] and e[3] == edge[3] and e[4] == edge[4] then return end
    for i = 1, 4 do c[i], e[i] = color[i], edge[i] end
    for _, pair in ipairs(self.glyphs) do
        pair.fill:SetColor(color[1], color[2], color[3], color[4])
        pair.edge:SetColor(edge[1], edge[2], edge[3], edge[4])
    end
    if self.label then self.label:SetColor(unpack(self.color)) end
end

function Text:SetHidden(hidden)
    self.control:SetHidden(hidden)
end
