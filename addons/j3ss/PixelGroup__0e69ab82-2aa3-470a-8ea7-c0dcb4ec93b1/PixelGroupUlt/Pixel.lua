-- Drawing helpers. Every size is in art pixels and is multiplied by the "Pixel size" setting.
local PGU = PixelGroupUlt
local TEX = "PixelGroupUlt/textures/"
local WM = WINDOW_MANAGER
local floor = math.floor

local function Texture(parent, file, level)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(TEX .. file .. ".dds")
    t:SetDrawLevel(level)
    return t
end
PGU.Texture = Texture

local function Place(control, parent, x, y, w, h, scale)
    local px = scale or PGU.px
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x * px, y * px)
    control:SetDimensions(w * px, h * px)
end
PGU.Place = Place

function PGU.Tint(control, c, alpha)
    control:SetColor(c[1], c[2], c[3], (c[4] or 1) * (alpha or 1))
end

-- Background colours take their opacity from a slider, not from the colour itself.
function PGU.TintBack(control, c, percent)
    control:SetColor(c[1], c[2], c[3], percent / 100)
end

---------------------------------------------------------------- nine-slice frames
local Nine = {}
Nine.__index = Nine

-- Art is 16x16 with 6 pixel corners. The centre is never drawn.
function PGU.NewNine(parent, file, level, cornersOnly)
    local n = setmetatable({ parent = parent, parts = {} }, Nine)
    for row = 1, 3 do
        for col = 1, 3 do
            local corner = row ~= 2 and col ~= 2
            if corner or (not cornersOnly and not (row == 2 and col == 2)) then
                local t = Texture(parent, file, level)
                local u = { 0, 6 / 16, 10 / 16, 1 }
                t:SetTextureCoords(u[col], u[col + 1], u[row], u[row + 1])
                n.parts[#n.parts + 1] = { t = t, row = row, col = col }
            end
        end
    end
    return n
end

function Nine:Place(x, y, w, h, scale)
    local xs, ys = { x, x + 6, x + w - 6, x + w }, { y, y + 6, y + h - 6, y + h }
    for _, p in ipairs(self.parts) do
        local pw, ph = xs[p.col + 1] - xs[p.col], ys[p.row + 1] - ys[p.row]
        p.t:SetHidden(pw <= 0 or ph <= 0)
        Place(p.t, self.parent, xs[p.col], ys[p.row], zo_max(pw, 0), zo_max(ph, 0), scale)
    end
end

function Nine:Color(c)
    for _, p in ipairs(self.parts) do PGU.Tint(p.t, c) end
end

---------------------------------------------------------------- pixel text
local Text = {}
Text.__index = Text
local CELL_U, CELL_V = 48 / 512, 48 / 512
local ONE_U, ONE_V = 4 / 512, 4 / 512

function PGU.NewText(parent, level)
    return setmetatable({ parent = parent, level = level, glyphs = {}, text = "", x = 0, y = 0, align = 0, color = { 1, 1, 1, 1 } }, Text)
end

function PGU.TextWidth(s)
    local w = 0
    for i = 1, #s do
        local g = PGU.Glyphs[s:sub(i, i)]
        if g then w = w + g[3] + 1 end
    end
    return zo_max(w - 1, 0)
end

-- align: 0 = x is the left edge, 0.5 = centre, 1 = right edge
function Text:Place(x, y, align, maxWidth)
    self.x, self.y, self.align, self.maxWidth = x, y, align or 0, maxWidth
    self:Draw()
end

function Text:Set(s)
    if s ~= self.text then
        self.text = s
        self:Draw()
    end
end

function Text:Color(c)
    if c ~= self.color then
        self.color = c
        for _, t in ipairs(self.glyphs) do PGU.Tint(t, c) end
        if self.label then self.label:SetColor(c[1], c[2], c[3], c[4] or 1) end
    end
end

function Text:DrawFallback(s, show)
    -- Accented character names are not in the pixel font, so those use the game font.
    if not show then
        if self.label then self.label:SetHidden(true) end
        return
    end
    if not self.label then
        self.label = WM:CreateControl(nil, self.parent, CT_LABEL)
        self.label:SetDrawLevel(self.level)
        self.label:SetMaxLineCount(1)
    end
    local px, l = PGU.px, self.label
    l:SetFont(string.format("$(GAMEPAD_BOLD_FONT)|%d|thick-outline", zo_max(6, floor(10 * px * (self.factor or 1)))))
    l:ClearAnchors()
    l:SetAnchor(TOPLEFT, self.parent, TOPLEFT, self.x * px, (self.y - 2) * px)
    l:SetDimensions((self.maxWidth or 100) * px, 13 * px * (self.factor or 1))
    l:SetColor(self.color[1], self.color[2], self.color[3], self.color[4] or 1)
    l:SetText(s)
    l:SetHidden(false)
end

-- factor makes this text larger or smaller than the rest of the card.
function Text:Draw()
    local s, G, n = self.text, PGU.Glyphs, 0
    local f = self.factor or 1
    local px, y = (self.scale or PGU.px) * f, self.y / f
    local supported = true
    for i = 1, #s do
        if not G[s:sub(i, i)] then supported = false break end
    end
    self:DrawFallback(s, not supported)
    if supported then
        if self.maxWidth then
            while #s > 1 and PGU.TextWidth(s) * f > self.maxWidth do s = s:sub(1, -2) end
        end
        local x = floor(self.x / f - PGU.TextWidth(s) * self.align + .5)
        for i = 1, #s do
            local g = G[s:sub(i, i)]
            if not g[4] then
                n = n + 1
                local t = self.glyphs[n]
                if not t then
                    t = Texture(self.parent, "font", self.level)
                    PGU.Tint(t, self.color)
                    self.glyphs[n] = t
                end
                local u, v = g[1] * CELL_U + ONE_U, g[2] * CELL_V + ONE_V
                t:SetTextureCoords(u, u + (g[3] + 2) * ONE_U, v, v + 11 * ONE_V)
                Place(t, self.parent, x - 1, y - 1, g[3] + 2, 11, px)
                t:SetHidden(false)
            end
            x = x + g[3] + 1
        end
    end
    for i = n + 1, #self.glyphs do self.glyphs[i]:SetHidden(true) end
end
