-- Pixel text and pixel bars, drawn from two small textures.
local PGB = PixelGroupBuffs
local WM = WINDOW_MANAGER
local Pixel = {}
PGB.Pixel = Pixel

local ART = "PixelGroupBuffs/art/"
-- Every font picture uses the same grid: 10 letters a row, 12 x 13 pixels each.
local FONTS = {}
for _, font in ipairs(PGB.FONTS) do
    font.file, font.glyphs = "font_" .. font.key .. ".dds", {}
    for i = 1, #PGB.FONT_ORDER do
        local x, y, w = ((i - 1) % 10) * 48, math.floor((i - 1) / 10) * 52, font.widths[i]
        font.glyphs[PGB.FONT_ORDER:sub(i, i)] = { w = w, x / 512, (x + (w + 2) * 4) / 512, y / 512, (y + 52) / 512 }
    end
    FONTS[font.key] = font
end

function Pixel.Font(key)
    return FONTS[key] or FONTS.bold
end

-- Common accented letters, so character names stay readable.
local PLAIN = {}
for plain, list in pairs({
    A = "À Á Â Ã Ä Å à á â ã ä å Æ æ", C = "Ç ç", E = "È É Ê Ë è é ê ë", I = "Ì Í Î Ï ì í î ï",
    N = "Ñ ñ", O = "Ò Ó Ô Õ Ö Ø ò ó ô õ ö ø Œ œ", U = "Ù Ú Û Ü ù ú û ü", Y = "Ý ý ÿ", S = "ß",
}) do
    for letter in list:gmatch("%S+") do PLAIN[letter] = plain end
end

function Pixel.Clean(text)
    return (text:gsub("[\195-\244][\128-\191]+", function(c) return PLAIN[c] or "?" end))
end

function Pixel.NewTexture(parent, file, level)
    local tex = WM:CreateControl(nil, parent, CT_TEXTURE)
    if file then tex:SetTexture(ART .. file) end
    tex:SetPixelRoundingEnabled(true)
    tex:SetDrawLevel(level or 0)
    return tex
end

-- A solid rectangle, placed in pixels relative to its parent.
function Pixel.Rect(tex, parent, scale, x, y, w, h, color, shade, alpha)
    shade = shade or 1
    tex:ClearAnchors()
    tex:SetAnchor(TOPLEFT, parent, TOPLEFT, x * scale, y * scale)
    tex:SetDimensions(w * scale, h * scale)
    tex:SetColor(color[1] * shade, color[2] * shade, color[3] * shade, alpha or color[4] or 1)
end

local function NewRects(parent, count, level)
    local list = {}
    for i = 1, count do list[i] = Pixel.NewTexture(parent, nil, level + i - 1) end
    return list
end
local BLACK, WHITE = { 0, 0, 0 }, { 1, 1, 1 }

-- Text: each letter is its own texture, spaced by its own width -------------
local Text = {}
Text.__index = Text

function Pixel.NewText(parent, level)
    local control = WM:CreateControl(nil, parent, CT_CONTROL)
    return setmetatable({ control = control, level = level, chars = {}, shown = 0 }, Text)
end

function Pixel.Width(text, font)
    font = Pixel.Font(font)
    local width = 0
    for i = 1, #text do
        local glyph = font.glyphs[text:sub(i, i)]
        width = width + (glyph and glyph.w or font.space) + 1
    end
    return width
end

-- Shortens text until it fits, in pixels.
function Pixel.Fit(text, width, font)
    while #text > 0 and Pixel.Width(text, font) > width do text = text:sub(1, -2) end
    return text
end

function Text:SetStyle(scale, fontKey)
    local font = Pixel.Font(fontKey)
    if self.scale == scale and self.font == font then return end
    if self.font ~= font then
        for _, tex in ipairs(self.chars) do tex:SetTexture(ART .. font.file) end
    end
    self.scale, self.font = scale, font
    local text = self.text
    self.text = nil
    if text then self:Set(text) end
end

-- Text must already be cleaned (see Pixel.Clean).
function Text:Set(text)
    if self.text == text then return end
    self.text = text
    local x, s, font = 0, self.scale, self.font
    for i = 1, #text do
        local tex = self.chars[i]
        if not tex then
            tex = Pixel.NewTexture(self.control, font.file, self.level)
            self.chars[i] = tex
            if self.r then tex:SetColor(self.r, self.g, self.b, 1) end
        end
        local glyph = font.glyphs[text:sub(i, i)]
        if glyph then
            tex:SetTextureCoords(glyph[1], glyph[2], glyph[3], glyph[4])
            tex:ClearAnchors()
            tex:SetAnchor(TOPLEFT, self.control, TOPLEFT, x * s, font.dy * s)
            tex:SetDimensions((glyph.w + 2) * s, 13 * s)
        end
        tex:SetHidden(glyph == nil)
        x = x + (glyph and glyph.w or font.space) + 1
    end
    for i = #text + 1, self.shown do self.chars[i]:SetHidden(true) end
    self.shown = #text
    self.control:SetDimensions((x + 1) * s, 11 * s)
end

function Text:SetColor(r, g, b)
    if self.r == r and self.g == g and self.b == b then return end
    self.r, self.g, self.b = r, g, b
    for _, tex in ipairs(self.chars) do tex:SetColor(r, g, b, 1) end
end

-- Box: black outline, two-tone border, darker inner line, optional corner tips.
local Box = {}
Box.__index = Box

-- Edges never overlap, so the opacity setting fades everything evenly.
local function Ring(rects, first, parent, s, x, y, w, h, color, topShade, bottomShade)
    local half = math.floor(h / 2)
    Pixel.Rect(rects[first], parent, s, x + 1, y, w - 2, 1, color, topShade, 1)
    Pixel.Rect(rects[first + 1], parent, s, x + 1, y + h - 1, w - 2, 1, color, bottomShade, 1)
    Pixel.Rect(rects[first + 2], parent, s, x, y + 1, 1, half - 1, color, topShade, 1)
    Pixel.Rect(rects[first + 3], parent, s, x + w - 1, y + 1, 1, half - 1, color, topShade, 1)
    Pixel.Rect(rects[first + 4], parent, s, x, y + half, 1, h - half - 1, color, bottomShade, 1)
    Pixel.Rect(rects[first + 5], parent, s, x + w - 1, y + half, 1, h - half - 1, color, bottomShade, 1)
end

function Pixel.NewBox(parent, tips)
    local control = WM:CreateControl(nil, parent, CT_CONTROL)
    local box = setmetatable({ control = control, rects = NewRects(control, 23, 0), tips = {} }, Box)
    for _, tex in ipairs(box.rects) do tex:SetDrawLevel(1) end
    for i = 1, tips and 4 or 0 do box.tips[i] = Pixel.NewTexture(control, "tip.dds", 9) end
    return box
end

-- Recolours the border only. Cheap enough to animate.
function Box:Tint(r, g, b)
    for i = 7, 18 do
        local shade = i > 12 and 0.48 or ((i == 8 or i > 10) and 0.8 or 1)
        self.rects[i]:SetColor(r * shade, g * shade, b * shade, 1)
    end
end

function Box:Layout(x, y, w, h, s, trim, tip, fill)
    local c, r = self.control, self.rects
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT, c:GetParent(), TOPLEFT, x * s, y * s)
    c:SetDimensions(w * s, h * s)
    Ring(r, 1, c, s, 0, 0, w, h, BLACK, 1, 1)
    Ring(r, 7, c, s, 1, 1, w - 2, h - 2, trim, 1, 0.8)
    Ring(r, 13, c, s, 2, 2, w - 4, h - 4, trim, 0.48, 0.48)
    for i = 0, 3 do -- notched corners
        Pixel.Rect(r[19 + i], c, s, i % 2 == 0 and 1 or w - 2, i < 2 and 1 or h - 2, 1, 1, BLACK)
    end
    Pixel.Rect(r[23], c, s, 3, 3, w - 6, h - 6, fill)
    for i, tex in ipairs(self.tips) do
        local right, bottom = i % 2 == 0, i > 2
        Pixel.Rect(tex, c, s, right and w - 5 or 0, bottom and h - 5 or 0, 5, 5, tip, bottom and 0.81 or 1, 1)
        tex:SetTextureCoords(right and 0.625 or 0, right and 0 or 0.625, bottom and 0.625 or 0, bottom and 0 or 0.625)
    end
end

-- Bar ------------------------------------------------------------------------
-- Everything that moves hangs off the fill, so a frame only changes one width.
local Bar = {}
Bar.__index = Bar
local PATTERN = 16      -- bar art repeats every 16 pixels
local SPARK, SWEEP = 7, 18

function Pixel.NewBar(parent, level)
    local bar = setmetatable({ rects = NewRects(parent, 13, level) }, Bar)
    for _, tex in ipairs(bar.rects) do tex:SetDrawLevel(level) end
    bar.solid = Pixel.NewTexture(parent, nil, level + 1)
    bar.fill = Pixel.NewTexture(parent, nil, level + 2)
    bar.shine = Pixel.NewTexture(parent, nil, level + 3)
    bar.sweep = Pixel.NewTexture(parent, "sweep.dds", level + 4)
    bar.spark = Pixel.NewTexture(parent, "spark.dds", level + 5)
    bar.flash = Pixel.NewTexture(parent, nil, level + 6)
    bar.shine:SetColor(1, 1, 1, 0.35)
    bar.solid:SetAnchorFill(bar.fill)
    bar.flash:SetAnchorFill(bar.fill)
    for _, tex in ipairs({ bar.sweep, bar.spark, bar.flash }) do tex:SetHidden(true) end
    return bar
end

function Bar:Layout(parent, y, w, h, s, tip, empty, pattern, drain)
    self.parent, self.y, self.w, self.h, self.scale = parent, y, w, h, s
    self.steps, self.height = w - 4, h - 4
    self.right = drain == "right"
    self.px, self.offset, self.red, self.red2 = nil, nil, nil, nil
    self.fill:SetTexture(ART .. pattern .. ".dds")
    Ring(self.rects, 1, parent, s, 0, y, w, h, BLACK, 1, 1)
    self:SetDim(nil, tip)
    Pixel.Rect(self.rects[13], parent, s, 2, y + 2, self.steps, self.height, empty)

    local fill, side = self.fill, self.right and TOPRIGHT or TOPLEFT
    fill:ClearAnchors()
    fill:SetAnchor(side, parent, TOPLEFT, (self.right and w - 2 or 2) * s, (y + 2) * s)
    fill:SetDimensions(1, self.height * s)
    self.shine:ClearAnchors()
    self.shine:SetAnchor(TOPLEFT, fill, TOPLEFT, 0, 0)
    self.shine:SetAnchor(TOPRIGHT, fill, TOPRIGHT, 0, 0)
    self.shine:SetHeight(s)
    -- The spark rides on the moving end.
    local edge = self.right and TOPLEFT or TOPRIGHT
    self.spark:ClearAnchors()
    self.spark:SetAnchor(edge, fill, edge, 0, 0)
    self.spark:SetDimensions(SPARK * s, self.height * s)
    self.spark:SetTextureCoords(self.right and 1 or 0, self.right and 0 or 1, 0, 1)
    self.sweep:SetHeight(self.height * s)
    self:Hide()
end

-- Darkens the outline for members who are missing the buff (dim is 0 to 1, or nil).
function Bar:SetDim(dim, tip)
    local shade = dim or 1
    Ring(self.rects, 7, self.parent, self.scale, 1, self.y + 1, self.w - 2, self.h - 2, tip, shade, shade * 0.81)
end

function Bar:Show(shown)
    if self.shown == shown then return end
    self.shown = shown
    for _, tex in ipairs({ self.solid, self.fill, self.shine }) do tex:SetHidden(not shown) end
    if not shown then
        self:Spark(nil)
        self:Sweep(nil)
        self:Flash(nil)
    end
end

function Bar:Hide()
    self.shown = nil
    self:Show(false)
    self.px = 0
end

-- px: length of the bar in pixels, fractions allowed. offset: how far the
-- pattern has moved.
function Bar:SetLength(px, offset)
    if px < 0.05 then
        if self.shown then self:Hide() end
        return
    end
    self:Show(true)
    local longer = math.abs(px - (self.px or -1)) > 0.02
    if longer then self.fill:SetWidth(px * self.scale) end
    if longer or offset ~= self.offset then
        self.px, self.offset = px, offset
        -- The pattern stays put while the bar drains over it.
        local first = offset + (self.right and self.steps - px or 0)
        self.fill:SetTextureCoords(first / 256, (first + px) / 256, (PATTERN - self.height) / PATTERN, 1)
    end
end

local function Paint(tex, k, r, g, b, r2, g2, b2, wasFaded)
    if r2 then
        tex:SetGradientColors(ORIENTATION_HORIZONTAL, r * k, g * k, b * k, 1, r2 * k, g2 * k, b2 * k, 1)
    else
        if wasFaded then tex:ClearGradientColors() end
        tex:SetColor(r * k, g * k, b * k, 1)
    end
end

-- One colour, or a fade when a second colour is given.
function Bar:SetColor(r, g, b, r2, g2, b2)
    if self.red == r and self.green == g and self.blue == b and self.red2 == r2 and self.green2 == g2 and self.blue2 == b2 then return end
    self.red, self.green, self.blue, self.red2, self.green2, self.blue2 = r, g, b, r2, g2, b2
    Paint(self.solid, 0.85, r, g, b, r2, g2, b2, self.faded)
    Paint(self.fill, 1, r, g, b, r2, g2, b2, self.faded)
    self.faded = r2 ~= nil
end

local function Fade(bar, name, alpha)
    local tex, key = bar[name], name .. "On"
    local on = alpha ~= nil and alpha > 0.01
    if bar[key] ~= on then
        bar[key] = on
        tex:SetHidden(not on)
    end
    if on then tex:SetAlpha(alpha) end
    return on
end

function Bar:Spark(alpha)
    if Fade(self, "spark", alpha) then
        self.spark:SetWidth(math.min(SPARK, self.px) * self.scale)
    end
end

function Bar:Flash(alpha)
    Fade(self, "flash", alpha)
end

-- at: 0 to 1 across the bar, or nil. Clipped so it never leaves the fill.
function Bar:Sweep(at)
    local from = at and (self.steps + SWEEP) * at - SWEEP
    if from and self.right then from = from - (self.steps - self.px) end
    local left = from and math.max(0, from)
    local width = from and math.min(self.px, from + SWEEP) - left
    if Fade(self, "sweep", width and width > 0.1 and 0.55 or nil) then
        self.sweep:ClearAnchors()
        self.sweep:SetAnchor(TOPLEFT, self.fill, TOPLEFT, left * self.scale, 0)
        self.sweep:SetWidth(width * self.scale)
        self.sweep:SetTextureCoords((left - from) / SWEEP, (left - from + width) / SWEEP, 0, 1)
    end
end
