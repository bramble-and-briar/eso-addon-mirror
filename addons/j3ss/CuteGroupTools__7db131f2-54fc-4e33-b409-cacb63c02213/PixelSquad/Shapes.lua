-- Building blocks: frames with square, pixel or round corners, and bars with round ends and gradients.
local PS = PixelSquad
local WHITE = "PixelSquad/textures/white.dds"
local CAPS = "PixelSquad/textures/caps.dds"        -- round bar ends, one per ratio of corner to height
local RINGS = "PixelSquad/textures/rings.dds"      -- quarter rings, one per radius
local CORNER = "PixelSquad/textures/corner.dds"

function PS.Tex(parent, level, file)
    local t = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(file or WHITE)
    t:SetDrawLayer(DL_CONTROLS)
    t:SetDrawLevel(level)
    return t
end
local Tex = PS.Tex

-- The game can only move so many pieces in one frame, so a piece that is already in place is left alone.
-- Where it is gets remembered on the piece itself. A piece always keeps the same parent.
function PS.Move(control, parent, x, y)
    if control.psX == x and control.psY == y then return end
    if x ~= x or y ~= y then return end                 -- not a number
    control.psX, control.psY = x, y
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
end

function PS.Size(control, w, h)
    if control.psW == w and control.psH == h then return end
    if w ~= w or h ~= h then return end
    w, h = zo_clamp(w, 0, 8000), zo_clamp(h, 0, 8000)
    control.psW, control.psH = w, h
    control:SetDimensions(w, h)
end

-- Every edge lands on a screen pixel, and shapes that share an edge round it the same way.
-- That keeps lines clean, with no gaps, at any size.
function PS.Put(control, parent, px, x, y, w, h)
    local left, top = PS.Snap(x * px), PS.Snap(y * px)
    local one = 1 / GetUIGlobalScale()
    PS.Move(control, parent, left, top)
    PS.Size(control, zo_max(one, PS.Snap((x + w) * px) - left), zo_max(one, PS.Snap((y + h) * px) - top))
end
local Put = PS.Put

function PS.Paint(texture, color)
    texture:SetColor(color[1], color[2], color[3], color[4])
end

-- shown: how much of the cap to use, from its outer edge, for a bar shorter than its own corner.
local function CapCoords(texture, radius, height, mirrored, shown)
    local k = zo_clamp(zo_round(radius / height * 32), 1, 16) - 1
    local left, top = (k % 8) * 40 + 2, zo_floor(k / 8) * 72 + 2
    if mirrored then
        texture:SetTextureCoords((left + 32) / 512, left / 512, top / 256, (top + 64) / 256)
    else
        texture:SetTextureCoords(left / 512, (left + 32 * (shown or 1)) / 512, top / 256, (top + 64) / 256)
    end
end

----------------------------------------------------------------------------------------------- Ring
local Ring = {}
Ring.__index = Ring

local function NewRing(parent, level)
    local ring = setmetatable({ parent = parent, level = level, color = { 1, 1, 1, 1 } }, Ring)
    for i = 1, 4 do ring[i] = Tex(parent, level) end
    return ring
end

function Ring:Set(px, x, y, w, h, radius, thick, cut)
    local p = self.parent
    local none = thick <= 0
    for i = 1, 4 do self[i]:SetHidden(none) end
    local round = radius > thick and not none
    if round and not self[5] then
        for i = 5, 8 do
            self[i] = Tex(p, self.level, RINGS)
            PS.Paint(self[i], self.color)
        end
    end
    if self[5] then for i = 5, 8 do self[i]:SetHidden(not round) end end
    if none then return end

    local side = round and radius or cut and thick or 0
    local down = zo_max(side, round and 0 or thick)
    Put(self[1], p, px, x + side, y, w - side * 2, thick)
    Put(self[2], p, px, x + side, y + h - thick, w - side * 2, thick)
    Put(self[3], p, px, x, y + down, thick, h - down * 2)
    Put(self[4], p, px, x + w - thick, y + down, thick, h - down * 2)
    if not round then return end

    local q = zo_clamp(zo_round(radius / thick), 1, 63)
    local n = zo_min(60, q * 4)
    local l, t = ((q - 1) % 8) * 64 + 2, zo_floor((q - 1) / 8) * 64 + 2
    local l1, l2, t1, t2 = l / 512, (l + n) / 512, t / 512, (t + n) / 512
    self[5]:SetTextureCoords(l1, l2, t1, t2)
    self[6]:SetTextureCoords(l2, l1, t1, t2)
    self[7]:SetTextureCoords(l1, l2, t2, t1)
    self[8]:SetTextureCoords(l2, l1, t2, t1)
    Put(self[5], p, px, x, y, radius, radius)
    Put(self[6], p, px, x + w - radius, y, radius, radius)
    Put(self[7], p, px, x, y + h - radius, radius, radius)
    Put(self[8], p, px, x + w - radius, y + h - radius, radius, radius)
end

function Ring:Paint(color) self:PaintRGB(color[1], color[2], color[3], color[4]) end

function Ring:PaintRGB(r, g, b, a)
    local c = self.color
    c[1], c[2], c[3], c[4] = r, g, b, a
    for i = 1, #self do self[i]:SetColor(r, g, b, a) end
end

---------------------------------------------------------------------------------------------- Frame
-- Background, outer outline, coloured border.
local Frame = {}
Frame.__index = Frame

function PS.NewFrame(parent, level)
    return setmetatable({
        parent = parent, level = level, back = Tex(parent, level),
        outer = NewRing(parent, level + 5), inner = NewRing(parent, level + 6),
    }, Frame)
end

function Frame:Set(sv, px, x, y, w, h, radius, o, b)
    local cut = sv.corners == "pixel"
    self.outer:Set(px, x, y, w, h, radius, o, cut)
    self.inner:Set(px, x + o, y + o, w - o * 2, h - o * 2, zo_max(0, radius - o), b, cut)
    -- The background stops inside the outline, under the border.
    local i = zo_max(o, (o + b) * 0.5)
    local bx, by, bw, bh, r = x + i, y + i, w - i * 2, h - i * 2, zo_max(0, radius - i)
    local round = r >= 1
    if round and not self.capL then
        self.capL, self.capR = Tex(self.parent, self.level, CAPS), Tex(self.parent, self.level, CAPS)
        if self.backColor then self:PaintBack(self.backColor, self.backAlpha) end
    end
    if self.capL then
        self.capL:SetHidden(not round)
        self.capR:SetHidden(not round)
    end
    if round then
        r = zo_min(r, bh / 2)
        CapCoords(self.capL, r, bh)
        CapCoords(self.capR, r, bh, true)
        Put(self.capL, self.parent, px, bx, by, r, bh)
        Put(self.capR, self.parent, px, bx + bw - r, by, r, bh)
        Put(self.back, self.parent, px, bx + r, by, bw - r * 2, bh)
    else
        Put(self.back, self.parent, px, bx, by, bw, bh)
    end
end

function Frame:PaintBack(color, alpha)
    self.backColor, self.backAlpha = color, alpha
    local a = color[4] * (alpha or 1)
    self.back:SetColor(color[1], color[2], color[3], a)
    if self.capL then
        self.capL:SetColor(color[1], color[2], color[3], a)
        self.capR:SetColor(color[1], color[2], color[3], a)
    end
end

-- Four little covers that round off a square icon sitting in a round frame.
function PS.NewIconCorners(parent, level)
    local corners = {}
    for i = 1, 4 do corners[i] = Tex(parent, level, CORNER) end
    corners[2]:SetTextureCoords(1, 0, 0, 1)
    corners[3]:SetTextureCoords(0, 1, 1, 0)
    corners[4]:SetTextureCoords(1, 0, 1, 0)
    return corners
end

function PS.PutIconCorners(corners, parent, px, x, y, w, h, r)
    Put(corners[1], parent, px, x, y, r, r)
    Put(corners[2], parent, px, x + w - r, y, r, r)
    Put(corners[3], parent, px, x, y + h - r, r, r)
    Put(corners[4], parent, px, x + w - r, y + h - r, r, r)
end

------------------------------------------------------------------------------------------ Gradients
-- A gradient is a list of colours spread evenly over the full length of the bar.
local function Wrap(t)      -- runs 0 to 1 and back again, so a moving gradient never jumps
    t = t % 2
    return t > 1 and 2 - t or t
end

function PS.ColorAt(stops, t)
    local n = #stops
    if n == 1 then return unpack(stops[1]) end
    local at = zo_clamp(t, 0, 1) * (n - 1)
    local i = zo_min(zo_floor(at), n - 2)
    local f, a, b = at - i, stops[i + 1], stops[i + 2]
    return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f, a[4] + (b[4] - a[4]) * f
end

----------------------------------------------------------------------------------------------- Pill
-- A bar of any width with round ends. Widths are in UI units, so it can move smoothly between pixels.
local Pill = {}
Pill.__index = Pill
local FLOW_PARTS = 6

function PS.NewPill(parent, level)
    return setmetatable({ parent = parent, level = level, parts = {}, used = 0 }, Pill)
end

-- squareLeft: the left end tucks under another bar.
function Pill:Shape(radius, height, squareLeft)
    self.radius, self.height, self.squareLeft, self.cropped = radius, height, squareLeft, false
    if radius <= 0 then return end
    for i = 1, 2 do
        local cap = i == 1 and "capL" or "capR"
        if not self[cap] then
            self[cap] = Tex(self.parent, self.level, CAPS)
            self[cap]:SetPixelRoundingEnabled(false)
        end
        CapCoords(self[cap], radius, height, i == 2)
    end
end

-- lap: reaches a hair under the next piece, so no seam can show between them.
local function Piece(self, control, from, to, stops, full, shift, lap)
    PS.Move(control, self.parent, self.x + from, self.y)
    PS.Size(control, to - from + (lap or 0), self.height)
    if #stops == 1 then
        local c = stops[1]
        control:SetColor(c[1], c[2], c[3], c[4])
    else
        local a, b = (self.start + from) / full, (self.start + to) / full
        if shift then a, b = Wrap(a + shift), Wrap(b + shift) end
        local r, g, b1, a1 = PS.ColorAt(stops, a)
        control:SetGradientColors(ORIENTATION_HORIZONTAL, r, g, b1, a1, PS.ColorAt(stops, b))
    end
    control:SetHidden(false)
end

local function Middle(self, from, to, stops, full, shift)
    if to - from < 0.01 then return end
    self.used = self.used + 1
    local part = self.parts[self.used]
    if not part then
        part = Tex(self.parent, self.level)
        part:SetPixelRoundingEnabled(false)
        self.parts[self.used] = part
    end
    Piece(self, part, from, to, stops, full, shift, zo_min(self.lap, zo_max(0, self.width - to) * 0.3))
end

-- x, y: top left. start: where this piece begins along the gradient. full: length of the whole gradient.
function Pill:Draw(x, y, width, stops, full, start, shift)
    local before = self.used
    self.used = 0
    local round = self.radius > 0
    if width < 0.5 then
        self:HideFrom(1, before)
        if self.capL then self.capL:SetHidden(true) self.capR:SetHidden(true) end
        return
    end
    self.x, self.y, self.start, self.width, self.lap = x, y, start or 0, width, stops[1][4] >= 1 and 1 / GetUIGlobalScale() or 0
    full = full or width
    -- The left end keeps its true curve, so a nearly empty bar never pokes out of its frame.
    local left = round and not self.squareLeft and zo_min(self.radius, width) or 0
    local r = round and zo_min(self.radius, width - left) or 0
    local right = width - r
    if round then
        if self.squareLeft then
            self.capL:SetHidden(true)
        else
            local cropped = left < self.radius
            if cropped or self.cropped then
                self.cropped = cropped
                CapCoords(self.capL, self.radius, self.height, false, left / self.radius)
            end
            Piece(self, self.capL, 0, left, stops, full, shift)
        end
        if r > 0.01 then Piece(self, self.capR, right, width, stops, full, shift) else self.capR:SetHidden(true) end
    elseif self.capL then
        self.capL:SetHidden(true)
        self.capR:SetHidden(true)
    end
    if #stops == 1 then
        Middle(self, left, right, stops, full)
    elseif shift then
        local step = (right - left) / FLOW_PARTS
        for i = 1, FLOW_PARTS do Middle(self, left + (i - 1) * step, left + i * step, stops, full, shift) end
    else
        -- One piece between each pair of colours.
        local from = left
        for i = 1, #stops - 1 do
            local to = zo_clamp(full * i / (#stops - 1) - self.start, from, right)
            if i == #stops - 1 then to = right end
            Middle(self, from, to, stops, full)
            from = zo_max(from, to)
        end
    end
    self:HideFrom(self.used + 1, before)
end

function Pill:HideFrom(first, last)
    for i = first, last do self.parts[i]:SetHidden(true) end
end

function Pill:Hide()
    self:HideFrom(1, self.used)
    self.used = 0
    if self.capL then self.capL:SetHidden(true) self.capR:SetHidden(true) end
end
