-- Pixel font, icons and the painter that draws them from solid rectangles.
-- No image files are used, so every pixel can be any colour and stays sharp.
PixelAttributes = PixelAttributes or {}
local PA = PixelAttributes

local FONT = {
    A = ".###.|#...#|#...#|#####|#...#|#...#|#...#", B = "####.|#...#|#...#|####.|#...#|#...#|####.",
    C = ".####|#....|#....|#....|#....|#....|.####", D = "####.|#...#|#...#|#...#|#...#|#...#|####.",
    E = "#####|#....|#....|####.|#....|#....|#####", G = ".####|#....|#....|#..##|#...#|#...#|.####",
    H = "#...#|#...#|#...#|#####|#...#|#...#|#...#", I = "###|.#.|.#.|.#.|.#.|.#.|###",
    L = "#....|#....|#....|#....|#....|#....|#####", M = "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#",
    N = "#...#|##..#|#.#.#|#.#.#|#..##|#...#|#...#", O = ".###.|#...#|#...#|#...#|#...#|#...#|.###.",
    P = "####.|#...#|#...#|####.|#....|#....|#....", R = "####.|#...#|#...#|####.|#.#..|#..#.|#...#",
    S = ".####|#....|#....|.###.|....#|....#|####.", T = "#####|..#..|..#..|..#..|..#..|..#..|..#..",
    U = "#...#|#...#|#...#|#...#|#...#|#...#|.###.", W = "#...#|#...#|#...#|#.#.#|#.#.#|##.##|#...#",
    X = "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#",
    Y = "#...#|#...#|.#.#.|..#..|..#..|..#..|..#..",
    ["0"] = ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.", ["1"] = "..#..|.##..|..#..|..#..|..#..|..#..|.###.",
    ["2"] = ".###.|#...#|....#|...#.|..#..|.#...|#####", ["3"] = "####.|....#|....#|.###.|....#|....#|####.",
    ["4"] = "#..#.|#..#.|#..#.|#####|...#.|...#.|...#.", ["5"] = "#####|#....|####.|....#|....#|#...#|.###.",
    ["6"] = ".###.|#....|#....|####.|#...#|#...#|.###.", ["7"] = "#####|....#|...#.|..#..|..#..|..#..|..#..",
    ["8"] = ".###.|#...#|#...#|.###.|#...#|#...#|.###.", ["9"] = ".###.|#...#|#...#|.####|....#|....#|.###.",
    ["."] = ".|.|.|.|.|.|#", ["%"] = "##..#|##..#|...#.|..#..|.#...|#..##|#..##",
    [" "] = "...|...|...|...|...|...|...", ["-"] = "....|....|....|####|....|....|....",
}

-- 9x9 icons. 1 = dark shade, 2 = row colour, 3 = highlight.
local ICONS = {
    spellCrit  = "....3....|....3....|...232...|.22333221|332333222|.22333221|...222...|....2....|....1....",
    weaponCrit = "3.......3|23.....32|.23...32.|..23.32..|...232...|..32.23..|12.....21|.12...21.|1.1...1.1",
    spellDmg   = "....2....|...22....|...232...|..2232...|.223322..|.2333321.|.2333321.|.1233211.|..11111..",
    weaponDmg  = ".......33|......332|.....332.|....332..|1..332...|.1332....|..12.....|.11.1....|11.......",
    critRes    = "222222222|233232221|233222321|232223221|.2223221.|.2232221.|..22221..|...221...|....1....",
    spellRes   = "222222222|233333221|233222221|232232221|.2233321.|.2223221.|..22221..|...221...|....1....",
    spellPen   = "222...222|2.......2|2...3...2|...232...|..32223..|...232...|2...3...2|2.......2|222...222",
    physPen    = "....3....|...332...|..33222..|.3332222.|...322...|...321...|...321...|...321...|...111...",
    maxHealth  = ".22...22.|2332.2222|233222222|232222221|222222221|.2222221.|..22221..|...221...|....1....",
    maxMagicka = "....2....|...232...|..23222..|.2332222.|233222221|.2222211.|..22211..|...211...|....1....",
    maxStamina = "....3333.|...3322..|..3322...|.332222..|...3322..|..3322...|..322....|.322.....|.11......",
    healthRec  = ".22.22...|2322222..|2222221..|.22221...|..221..3.|...1...3.|.....3333|.......3.|.......3.",
    magickaRec = "...2.....|..232....|.23222...|2322221..|.22221.3.|..221..3.|...1.3333|.......3.|.......3.",
    staminaRec = "...333...|..332....|.33222...|...332...|..332..3.|..32...3.|.32..3333|.11....3.|.......3.",
    physRes    = "222222222|233312221|233312221|233312221|.1111111.|.2331221.|..23121..|...211...|....1....",
}

-- Turn a pixel map into as few rectangles as possible.
local function Compile(map)
    local rows = {}
    for row in string.gmatch(map .. "|", "([^|]*)|") do rows[#rows + 1] = row end
    local w, h, used, rects = #rows[1], #rows, {}, {}
    local function at(x, y) return string.sub(rows[y], x, x) end
    for y = 1, h do
        for x = 1, w do
            local c = at(x, y)
            if c ~= "." and not used[y * 100 + x] then
                local rw = 1
                while x + rw <= w and at(x + rw, y) == c and not used[y * 100 + x + rw] do rw = rw + 1 end
                local rh, ok = 1, true
                while ok and y + rh <= h do
                    for i = 0, rw - 1 do
                        if at(x + i, y + rh) ~= c or used[(y + rh) * 100 + x + i] then ok = false break end
                    end
                    if ok then rh = rh + 1 end
                end
                for yy = y, y + rh - 1 do for xx = x, x + rw - 1 do used[yy * 100 + xx] = true end end
                rects[#rects + 1] = { x = x - 1, y = y - 1, w = rw, h = rh, c = c }
            end
        end
    end
    return { w = w, h = h, rects = rects }
end

local glyphs, icons = {}, {}
for k, v in pairs(FONT) do glyphs[k] = Compile(v) end
for k, v in pairs(ICONS) do icons[k] = Compile(v) end

function PA.TextWidth(text)
    local w = 0
    for i = 1, #text do w = w + (glyphs[string.sub(text, i, i)] or glyphs[" "]).w + 1 end
    return math.max(0, w - 1)
end

-- Painter: a pool of solid textures drawn on a pixel grid.
local Painter = {}
Painter.__index = Painter

function PA.NewPainter(parent)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_CONTROL)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    return setmetatable({ control = control, pool = {}, used = 0, unit = 1, scale = 1 }, Painter)
end

-- unit: real screen pixels per art pixel (can be a fraction). scale: the game's UI scale.
function Painter:Begin(unit, scale)
    self.unit, self.scale, self.used = unit, scale, 0
end

function Painter:Rect(x, y, w, h, r, g, b, a, level)
    self.used = self.used + 1
    local t = self.pool[self.used]
    if not t then
        t = WINDOW_MANAGER:CreateControl(nil, self.control, CT_TEXTURE)
        self.pool[self.used] = t
    end
    -- Round every edge to a real screen pixel so in-between sizes stay sharp.
    local u, s = self.unit, self.scale
    local left, top = math.floor(x * u + 0.5), math.floor(y * u + 0.5)
    local right, bottom = math.floor((x + w) * u + 0.5), math.floor((y + h) * u + 0.5)
    t:ClearAnchors()
    t:SetAnchor(TOPLEFT, self.control, TOPLEFT, left / s, top / s)
    t:SetDimensions(math.max(1, right - left) / s, math.max(1, bottom - top) / s)
    t:SetColor(r, g, b, a or 1)
    t:SetDrawLevel(level or 1)
    t:SetHidden(false)
end

function Painter:Finish()
    for i = self.used + 1, #self.pool do self.pool[i]:SetHidden(true) end
end

function Painter:Text(text, x, y, color)
    for i = 1, #text do
        local g = glyphs[string.sub(text, i, i)] or glyphs[" "]
        for _, p in ipairs(g.rects) do
            self:Rect(x + p.x + 1, y + p.y + 1, p.w, p.h, 0, 0, 0, 0.85, 3)
            self:Rect(x + p.x, y + p.y, p.w, p.h, color[1], color[2], color[3], 1, 4)
        end
        x = x + g.w + 1
    end
end

function Painter:Icon(name, x, y, c)
    for _, p in ipairs(icons[name].rects) do
        local r, g, b = c[1], c[2], c[3]
        if p.c == "1" then
            r, g, b = r * 0.5, g * 0.5, b * 0.5
        elseif p.c == "3" then
            r, g, b = r + (1 - r) * 0.65, g + (1 - g) * 0.65, b + (1 - b) * 0.65
        end
        self:Rect(x + p.x, y + p.y, p.w, p.h, r, g, b, 1, 4)
    end
end
