-- Pixel text and pixel bars, drawn from two small textures.
local PGB = PixelGroupBuffs
local WM = WINDOW_MANAGER
local Pixel = {}
PGB.Pixel = Pixel

local ART = "PixelGroupBuffs/art/"
local FONT = PGB.FONT
local GLYPHS = {}
for i = 1, #FONT.order do
    local x, y, w = ((i - 1) % 12) * 40, math.floor((i - 1) / 12) * 48, FONT.widths[i]
    GLYPHS[FONT.order:sub(i, i)] = { w = w, x / 512, (x + (w + 2) * 4) / 512, y / 512, (y + 44) / 512 }
end
local SPACE = 3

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

function Pixel.Width(text)
    local width = 0
    for i = 1, #text do
        local glyph = GLYPHS[text:sub(i, i)]
        width = width + (glyph and glyph.w or SPACE) + 1
    end
    return width
end

-- Shortens text until it fits, in pixels.
function Pixel.Fit(text, width)
    while #text > 0 and Pixel.Width(text) > width do text = text:sub(1, -2) end
    return text
end

function Text:SetScale(scale)
    if self.scale == scale then return end
    self.scale = scale
    local text = self.text
    self.text = nil
    if text then self:Set(text) end
end

-- Text must already be cleaned (see Pixel.Clean).
function Text:Set(text)
    if self.text == text then return end
    self.text = text
    local x, s = 0, self.scale
    for i = 1, #text do
        local tex = self.chars[i]
        if not tex then
            tex = Pixel.NewTexture(self.control, "font.dds", self.level)
            self.chars[i] = tex
            if self.r then tex:SetColor(self.r, self.g, self.b, 1) end
        end
        local glyph = GLYPHS[text:sub(i, i)]
        if glyph then
            tex:SetTextureCoords(glyph[1], glyph[2], glyph[3], glyph[4])
            tex:ClearAnchors()
            tex:SetAnchor(TOPLEFT, self.control, TOPLEFT, x * s, 0)
            tex:SetDimensions((glyph.w + 2) * s, 11 * s)
        end
        tex:SetHidden(glyph == nil)
        x = x + (glyph and glyph.w or SPACE) + 1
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

-- Bar: striped fill inside a two-tone outline --------------------------------
local Bar = {}
Bar.__index = Bar

function Pixel.NewBar(parent, level)
    local bar = setmetatable({ rects = NewRects(parent, 13, level) }, Bar)
    for _, tex in ipairs(bar.rects) do tex:SetDrawLevel(level) end
    bar.solid = Pixel.NewTexture(parent, nil, level + 1)
    bar.fill = Pixel.NewTexture(parent, "stripe.dds", level + 2)
    bar.shine = Pixel.NewTexture(parent, nil, level + 3)
    return bar
end

function Bar:Layout(parent, y, w, h, s, tip, empty, pattern, drain)
    self.parent, self.y, self.w, self.h, self.scale = parent, y, w, h, s
    self.steps, self.height, self.step = w - 4, h - 4, nil
    self.empty, self.right = empty, drain == "right"
    self.fill:SetTexture(ART .. pattern .. ".dds")
    Ring(self.rects, 1, parent, s, 0, y, w, h, BLACK, 1, 1)
    self:SetDim(nil, tip)
end

-- Darkens the outline for members who are missing the buff (dim is 0 to 1, or nil).
function Bar:SetDim(dim, tip)
    local shade = dim or 1
    Ring(self.rects, 7, self.parent, self.scale, 1, self.y + 1, self.w - 2, self.h - 2, tip, shade, shade * 0.81)
end

-- The bar empties one pixel at a time.
function Bar:Set(fraction, r, g, b)
    local step = math.ceil(math.min(1, math.max(0, fraction)) * self.steps)
    if step ~= self.step then
        self.step = step
        self.solid:SetHidden(step == 0)
        self.fill:SetHidden(step == 0)
        self.shine:SetHidden(step == 0)
        -- The empty part only covers what the fill does not.
        self.rects[13]:SetHidden(step == self.steps)
        if step < self.steps then
            Pixel.Rect(self.rects[13], self.parent, self.scale, 2 + (self.right and 0 or step), self.y + 2, self.steps - step, self.height, self.empty)
        end
        if step > 0 then
            -- Use the bottom rows of the art so thin bars keep their shaded edge.
            local x = 2 + (self.right and self.steps - step or 0)
            self.fill:SetTextureCoords(0, step / 256, (16 - self.height) / 16, 1)
            -- Plain colour underneath, so the bar shows even if its pattern has not loaded.
            Pixel.Rect(self.solid, self.parent, self.scale, x, self.y + 2, step, self.height, WHITE)
            Pixel.Rect(self.fill, self.parent, self.scale, x, self.y + 2, step, self.height, WHITE)
            Pixel.Rect(self.shine, self.parent, self.scale, x, self.y + 2, step, 1, WHITE, 1, 0.35)
        end
    end
    self.solid:SetColor(r * 0.85, g * 0.85, b * 0.85, 1)
    self.fill:SetColor(r, g, b, 1)
end
