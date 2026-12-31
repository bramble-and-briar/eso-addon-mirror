-- Pixel Mini Map : pixel font, icons and frames, all drawn from textures
local PMM = PixelMiniMap
local WM = GetWindowManager()
local TEX = "PixelMiniMap/textures/"
PMM.TEX = TEX
local P = {}
PMM.Pixel = P

local floor, max = math.floor, math.max
local uid = 0
local function NewControl(parent, ctype)
    uid = uid + 1
    return WM:CreateControl("PixelMiniMapCtl" .. uid, parent, ctype)
end
P.NewControl = NewControl

function P.Texture(parent, file, level)
    local t = NewControl(parent, CT_TEXTURE)
    t:SetTexture(TEX .. file)
    t:SetDrawLevel(level or 0)
    t:SetMouseEnabled(false)
    return t
end

---------------------------------------------------------------- icons
local ICONS = { "arrow", "dot", "crown", "shrine", "shard", "book", "delve", "dungeon", "boss", "event", "town", "place",
    "unknown", "mundus", "anvil", "quest", "flag", "rally", "keep", "outpost", "resource", "pointer", "north", "check", "shop" }
local iconUV = {}
for i, n in ipairs(ICONS) do
    local c, r = (i - 1) % 8, floor((i - 1) / 8)
    -- half a texel in from the edge so neighbours never bleed through
    iconUV[n] = { c / 8 + 0.5 / 512, (c + 1) / 8 - 0.5 / 512, r / 4 + 0.5 / 256, (r + 1) / 4 - 0.5 / 256 }
end
-- the alliance war icons sit on their own sheet, white so they can take the faction colour
local WAR = { "keep", "outpost", "mine", "lumber", "farm", "town_war", "hammer", "burst", "camp" }
local warUV = {}
for i, n in ipairs(WAR) do
    local c, r = (i - 1) % 4, floor((i - 1) / 4)
    warUV[n] = { c / 4 + 0.5 / 256, (c + 1) / 4 - 0.5 / 256, r / 4 + 0.5 / 256, (r + 1) / 4 - 0.5 / 256 }
end
-- fights come ready coloured, one alliance per sword
local FIGHT = { fight_ad_ep = 0, fight_ad_dc = 1, fight_ep_dc = 2, fight_all = 3 }
function P.SetIcon(tex, name)
    local f = FIGHT[name]
    if f then
        tex:SetTexture(TEX .. "fights.dds")
        tex:SetTextureCoords(f / 4 + 0.5 / 256, (f + 1) / 4 - 0.5 / 256, 0.5 / 64, 1 - 0.5 / 64)
        return
    end
    local w = warUV[name]
    if w then
        tex:SetTexture(TEX .. "cyro.dds")
        tex:SetTextureCoords(w[1], w[2], w[3], w[4])
        return
    end
    local uv = iconUV[name] or iconUV.unknown
    tex:SetTexture(TEX .. "icons.dds")
    tex:SetTextureCoords(uv[1], uv[2], uv[3], uv[4])
end

---------------------------------------------------------------- text
-- Accented letters fall back to their plain letter.
local ACCENT = {}
for plain, list in pairs({
    A = "ÀÁÂÃÄÅàáâãäå", C = "Çç", E = "ÈÉÊËèéêë", I = "ÌÍÎÏìíîï", N = "Ññ", O = "ÒÓÔÕÖØòóôõöø",
    U = "ÙÚÛÜùúûü", Y = "Ýýÿ", AE = "Ææ", OE = "Œœ", SS = "ß", ["'"] = "’‘", ['"'] = "“”", ["-"] = "–—", ["..."] = "…", [" "] = "\194\160",
}) do
    for ch in list:gmatch("[%z\1-\127\194-\244][\128-\191]*") do ACCENT[ch] = plain end
end
function P.Plain(s)
    s = tostring(s or "")
    if s:find("[\128-\255]") then
        s = s:gsub("[\194-\244][\128-\191]*", function(ch) return ACCENT[ch] or "" end)
    end
    return s:upper()
end

local Text = {}
Text.__index = Text
local allText = setmetatable({}, { __mode = "k" })

-- px is the size of one art pixel. Letters are 5 x 7 art pixels, 6 apart.
-- Every letter is two pictures: the edge (outline or shadow) and the letter on top, so both can be coloured.
function P.Text(parent, px, level, fixed)
    local o = setmetatable({ glyphs = {}, n = 0, px = px or 2, str = nil, level = level or 5, r = 1, g = 1, b = 1, a = 1, fixed = fixed }, Text)
    o.ctl = NewControl(parent, CT_CONTROL)
    o.ctl:SetDimensions(1, 7 * o.px)
    allText[o] = true
    return o
end

local function place(o, i, dy)
    local g, px = o.glyphs[i], o.px
    local x, y = ((i - 1) * 6 - 1) * px, -px + (dy or 0)
    g:SetDimensions(8 * px, 10 * px)
    g:SetSimpleAnchorParent(x, y)
    g.edge:SetDimensions(8 * px, 10 * px)
    g.edge:SetSimpleAnchorParent(x, y)
end

local function dress(o, g)
    local font = o.fixed and "OUTLINE" or PMM.sv.font
    g:SetColor(o.r, o.g, o.b, o.a)
    g.plain = font == "PLAIN"
    if not g.plain then
        g.edge:SetTexture(TEX .. (font == "SHADOW" and "font_shadow.dds" or "font_edge.dds"))
        if o.fixed then g.edge:SetColor(0, 0, 0, o.a) else
            local r, gg, b = PMM.Color("edge")
            g.edge:SetColor(r, gg, b, o.a)
        end
    end
end

function Text:Style()
    if self.fixed then return end
    for i, g in ipairs(self.glyphs) do
        dress(self, g)
        g.edge:SetHidden(g.plain or i > self.n)
    end
end
function P.StyleAll() for o in pairs(allText) do o:Style() end end

function Text:Set(str, plain)
    str = plain and str or P.Plain(str)
    if self.max then str = P.Fit(str, self.max, self.px) end
    if str == self.str then return self end
    self.str = str
    local len = #str
    for i = 1, len do
        local g = self.glyphs[i]
        if not g then
            g = P.Texture(self.ctl, "font.dds", self.level + 1)
            g.edge = P.Texture(self.ctl, "font_edge.dds", self.level)
            self.glyphs[i] = g
            dress(self, g)
            place(self, i)
        end
        local code = str:byte(i) - 32
        if code < 0 or code > 63 then code = 31 end
        if g.code ~= code then
            g.code = code
            local c, r = code % 16, floor(code / 16)
            local a1, a2, b1, b2 = (c * 32 + 0.5) / 512, (c * 32 + 31.5) / 512, (r * 40 + 0.5) / 256, (r * 40 + 39.5) / 256
            g:SetTextureCoords(a1, a2, b1, b2)
            g.edge:SetTextureCoords(a1, a2, b1, b2)
        end
        g:SetHidden(false)
        g.edge:SetHidden(g.plain)
    end
    for i = len + 1, self.n do
        self.glyphs[i]:SetHidden(true)
        self.glyphs[i].edge:SetHidden(true)
    end
    self.n = len
    self.ctl:SetDimensions(max(1, (len * 6 - 1) * self.px), 7 * self.px)
    return self
end

function Text:Color(r, g, b, a)
    a = a or 1
    if r == self.r and g == self.g and b == self.b and a == self.a then return self end
    self.r, self.g, self.b, self.a = r, g, b, a
    for _, t in ipairs(self.glyphs) do dress(self, t) end
    return self
end

function Text:Px(px)
    if px == self.px then return self end
    self.px = px
    for i = 1, #self.glyphs do place(self, i) end
    self.ctl:SetDimensions(max(1, (self.n * 6 - 1) * px), 7 * px)
    return self
end

-- moving effects, called every frame while one is switched on
function Text:Effect(kind, now)
    if kind == "NONE" then
        if self.fx then
            self.fx = nil
            for i, g in ipairs(self.glyphs) do dress(self, g) place(self, i) end
        end
        return
    end
    if self.fx and self.fx ~= kind then self:Effect("NONE") end
    self.fx = kind
    for i = 1, self.n do
        local g = self.glyphs[i]
        if kind == "RAINBOW" then
            local r, gg, b = PMM.Hue((now * 0.25 - i * 0.05) % 1)
            g:SetColor(r, gg, b, 1)
        elseif kind == "WAVE" then place(self, i, math.sin(now * 4 - i * 0.6) * self.px * 1.2)
        elseif kind == "PULSE" then g:SetColor(self.r, self.g, self.b, 0.65 + 0.35 * math.sin(now * 3))
        elseif kind == "SHINE" then
            local k = max(0, 1 - math.abs((now * 9) % (self.n + 14) - i) / 2.5)
            g:SetColor(self.r + (1 - self.r) * k, self.g + (1 - self.g) * k, self.b + (1 - self.b) * k, 1)
        end
    end
end

function Text:At(point, rel, relPoint, x, y)
    self.ctl:ClearAnchors()
    self.ctl:SetAnchor(point, rel, relPoint, x or 0, y or 0)
    return self
end
function Text:Hide(h) self.ctl:SetHidden(h) return self end

function P.Fit(str, width, px)
    local n = floor((width / px + 1) / 6)
    if #str <= n then return str end
    if n <= 2 then return str:sub(1, max(0, n)) end
    return (str:sub(1, n - 2):gsub("%s+$", "")) .. ".."
end

function P.Wrap(str, width, px, maxLines)
    str = P.Plain(str):gsub("%s+", " ")
    local n, lines, line = max(4, floor((width / px + 1) / 6)), {}, ""
    for word in str:gmatch("%S+") do
        local try = line == "" and word or (line .. " " .. word)
        if #try <= n then line = try
        else
            if line ~= "" then lines[#lines + 1] = line end
            line = word:sub(1, n)
        end
    end
    if line ~= "" then lines[#lines + 1] = line end
    if #lines > maxLines then
        local last = lines[maxLines]
        lines[maxLines] = last:sub(1, n - 2) .. ".."
        for i = #lines, maxLines + 1, -1 do lines[i] = nil end
    end
    return lines
end

---------------------------------------------------------------- frame
-- PIXEL  line with a black edge     DOUBLE  two lines      THIN  one bare line     DASHED  broken line
-- GLOW   thin line and a soft halo  SOFT    no line, the box itself fades out      NONE    nothing
local Frame = {}
Frame.__index = Frame

local function rect(t, x, y, w, h)
    t:SetSimpleAnchorParent(x, y)
    t:SetDimensions(max(0, w), max(0, h))
end

function P.Frame(parent, level)
    local o = setmetatable({ black = {}, line = {}, line2 = {}, corner = {}, skirt = {} }, Frame)
    local L = level or 0
    o.parent = parent
    for i = 1, 8 do o.skirt[i] = P.Texture(parent, "soft.dds", L) end
    o.bg = P.Texture(parent, "white.dds", L + 1)
    for i = 1, 4 do
        o.black[i] = P.Texture(parent, "white.dds", L + 2)
        o.line[i] = P.Texture(parent, "white.dds", L + 3)
        o.line2[i] = P.Texture(parent, "white.dds", L + 3)
        o.line[i]:SetAddressMode(TEX_MODE_WRAP)
    end
    for i = 1, 8 do o.corner[i] = P.Texture(parent, "white.dds", L + 4) end
    return o
end

-- four strips making a ring, starting `off` outside the box
local function band(p, w, h, off, t)
    rect(p[1], -off - t, -off - t, w + 2 * (off + t), t)
    rect(p[2], -off - t, h + off, w + 2 * (off + t), t)
    rect(p[3], -off - t, -off, t, h + 2 * off)
    rect(p[4], w + off, -off, t, h + 2 * off)
end
local function hideAll(list, h) for _, t in ipairs(list) do t:SetHidden(h) end end

function Frame:Layout(w, h, t, style, cornerStyle, outline, soft)
    style, cornerStyle = style or "PIXEL", cornerStyle or "PIXEL"
    if outline == nil then outline = true end
    if style == "THIN" then t = max(1, t / 2) end
    self.style = style
    local lined = style ~= "NONE" and style ~= "SOFT"
    rect(self.bg, 0, 0, w, h)
    hideAll(self.line, not lined)
    hideAll(self.line2, style ~= "DOUBLE")
    hideAll(self.black, not (lined and outline and (style == "PIXEL" or style == "DOUBLE")))
    local out = t
    if lined then
        band(self.line, w, h, 0, t)
        if style == "DOUBLE" then
            band(self.black, w, h, t, t)
            band(self.line2, w, h, 2 * t, t)
            out = 3 * t
        else band(self.black, w, h, t, t) end
        for i, l in ipairs(self.line) do
            l:SetTexture(TEX .. (style == "DASHED" and "dash.dds" or "white.dds"))
            if style == "DASHED" then
                local cell = 8 * max(t, 2)
                if i < 3 then l:SetTextureCoords(0, (w + 2 * t) / cell, 0, t / cell) else l:SetTextureCoords(0, t / cell, 0, h / cell) end
            else l:SetTextureCoords(0, 1, 0, 1) end
        end
    end

    -- soft skirt all round the box
    local s = self.skirt
    local on = style == "GLOW" or style == "SOFT"
    hideAll(s, not on)
    if on then
        local d = soft or 24
        rect(s[1], -d, -d, d, d) s[1]:SetTextureCoords(0, 0.5, 0, 0.5)
        rect(s[2], w, -d, d, d) s[2]:SetTextureCoords(0.5, 1, 0, 0.5)
        rect(s[3], -d, h, d, d) s[3]:SetTextureCoords(0, 0.5, 0.5, 1)
        rect(s[4], w, h, d, d) s[4]:SetTextureCoords(0.5, 1, 0.5, 1)
        rect(s[5], 0, -d, w, d) s[5]:SetTextureCoords(0.49, 0.51, 0, 0.5)
        rect(s[6], 0, h, w, d) s[6]:SetTextureCoords(0.49, 0.51, 0.5, 1)
        rect(s[7], -d, 0, d, h) s[7]:SetTextureCoords(0, 0.5, 0.49, 0.51)
        rect(s[8], w, 0, d, h) s[8]:SetTextureCoords(0.5, 1, 0.49, 0.51)
    end

    local k = self.corner
    hideAll(k, cornerStyle == "NONE")
    local ct = max(t, 2)
    local c = (cornerStyle == "LONG" and 10 or cornerStyle == "DOTS" and 2 or 4) * ct
    if cornerStyle == "DOTS" then ct = c end
    local o = lined and out or 0
    rect(k[1], -o, -o, c, ct)                 rect(k[2], -o, -o, ct, c)
    rect(k[3], w + o - c, -o, c, ct)          rect(k[4], w + o - ct, -o, ct, c)
    rect(k[5], -o, h + o - ct, c, ct)         rect(k[6], -o, h + o - c, ct, c)
    rect(k[7], w + o - c, h + o - ct, c, ct)  rect(k[8], w + o - ct, h + o - c, ct, c)
end

function Frame:Border(r, g, b, a)
    for i = 1, 4 do
        self.line[i]:SetColor(r, g, b, a)
        self.line2[i]:SetColor(r, g, b, a)
        self.black[i]:SetColor(0, 0, 0, a)
    end
    if self.style == "GLOW" then for _, t in ipairs(self.skirt) do t:SetColor(r, g, b, a) end end
end
-- colours are { r, g, b }
function Frame:Paint(border, corner, bg, bgAlpha, lineAlpha)
    lineAlpha = lineAlpha or 1
    self.bg:SetColor(bg[1], bg[2], bg[3], bgAlpha)
    for _, t in ipairs(self.skirt) do t:SetColor(bg[1], bg[2], bg[3], bgAlpha) end
    self:Border(border[1], border[2], border[3], lineAlpha)
    for _, t in ipairs(self.corner) do t:SetColor(corner[1], corner[2], corner[3], lineAlpha) end
end
function Frame:Hide()
    self.bg:SetHidden(true)
    for _, l in ipairs({ self.black, self.line, self.line2, self.corner, self.skirt }) do hideAll(l, true) end
end
-- border colour for this moment, for the moving border effects
function P.BorderFx(kind, c, now)
    if kind == "RAINBOW" then return PMM.Hue(now * 0.15 % 1) end
    local k = kind == "PULSE" and (0.7 + 0.3 * math.sin(now * 3)) or 1
    return c[1], c[2], c[3], k
end

---------------------------------------------------------------- striped bar, same look as the Cyro Log bars
local Bar = {}
Bar.__index = Bar
function P.Bar(parent, level)
    local L = level or 3
    local o = setmetatable({}, Bar)
    o.ctl = NewControl(parent, CT_CONTROL)
    o.edge = P.Texture(o.ctl, "white.dds", L)
    o.line = P.Texture(o.ctl, "white.dds", L + 1)
    o.back = P.Texture(o.ctl, "white.dds", L + 2)
    o.fill = P.Texture(o.ctl, "bar.dds", L + 3)
    o.fill:SetAddressMode(TEX_MODE_WRAP)
    o.edge:SetColor(0, 0, 0, 1)
    o.back:SetColor(0.17, 0.16, 0.22, 1)
    return o
end
function Bar:Size(w, h, t)
    self.w, self.h, self.t = w, h, t
    self.ctl:SetDimensions(w, h)
    rect(self.edge, 0, 0, w, h)
    rect(self.line, t, t, w - 2 * t, h - 2 * t)
    rect(self.back, 2 * t, 2 * t, w - 4 * t, h - 4 * t)
    self.fill:SetSimpleAnchorParent(2 * t, 2 * t)
    self:Value(self.v or 0, true)
end
function Bar:Color(r, g, b)
    self.line:SetColor(r, g, b, 1)
    self.fill:SetColor(r, g, b, 1)
end
function Bar:Value(v, force)
    v = zo_clamp(v, 0, 1)
    if v == self.v and not force then return end
    self.v = v
    local ih = self.h - 4 * self.t
    local fw = (self.w - 4 * self.t) * v
    self.fill:SetHidden(fw < 0.5)
    self.fill:SetDimensions(max(fw, 0.5), ih)
    self.fill:SetTextureCoords(0, fw / (ih * 2), 0, 1)
end
