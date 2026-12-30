local ME = AllinOne
local GF = ME.GroupFrames
local Shared = GF.share

--------------------------------------------------
-- Rounded Bars
--------------------------------------------------
local CORNER_TEXTURE = "LibUser562/Textures/boxfill.dds"
local CORNER_COORDS = {
    TopLeft     = { 0,    0.25, 0,    0.25 },
    BottomLeft  = { 0,    0.25, 0.75, 1    },
    BottomRight = { 0.75, 1,    0.75, 1    },
}
local CORNER_POINTS = {
    TopLeft     = TOPLEFT,
    BottomLeft  = BOTTOMLEFT,
    BottomRight = BOTTOMRIGHT,
}

local Bar = {}
Bar.__index = Bar

function Shared.RoundedBar(name, parent, level, color)
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local bar = setmetatable({
        control = control, name = name, level = level, corners = {},
        r = color[1], g = color[2], b = color[3], a = color[4] or 1,
    }, Bar)
    bar.body = Shared.Solid(name .. "Body", control, level, color)
    bar.left = Shared.Solid(name .. "Left", control, level, color)
    return bar
end

function Bar:Corner(key, shown, radius)
    local piece = self.corners[key]
    if not shown then
        if piece then piece:SetHidden(true) end
        return
    end
    if not piece then
        local c = CORNER_COORDS[key]
        piece = Shared.Texture(self.name .. key, self.control, self.level)
        piece:SetTexture(CORNER_TEXTURE)
        piece:SetTextureCoords(c[1], c[2], c[3], c[4])
        piece:SetColor(self.r, self.g, self.b, self.a)
        piece:SetAnchor(CORNER_POINTS[key], self.control, CORNER_POINTS[key], 0, 0)
        self.corners[key] = piece
    end
    piece:SetDimensions(radius, radius)
    piece:SetHidden(false)
end

function Bar:SetCorners(radius, topLeft, bottomLeft, bottomRight)
    if self.radius == radius and self.topLeft == topLeft and self.bottomLeft == bottomLeft and self.bottomRight == bottomRight then return end
    self.radius, self.topLeft, self.bottomLeft, self.bottomRight = radius, topLeft, bottomLeft, bottomRight
    local control = self.control
    self:Corner("TopLeft", topLeft, radius)
    self:Corner("BottomLeft", bottomLeft, radius)
    self:Corner("BottomRight", bottomRight, radius)

    self.left:ClearAnchors()
    self.left:SetAnchor(TOPLEFT, control, TOPLEFT, 0, topLeft and radius or 0)
    self.left:SetAnchor(BOTTOMRIGHT, control, BOTTOMLEFT, radius, bottomLeft and -radius or 0)

    self.body:ClearAnchors()
    self.body:SetAnchor(TOPLEFT, control, TOPLEFT, radius, 0)
    self.body:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, bottomRight and -radius or 0, 0)

    if bottomRight and not self.right then
        self.right = Shared.Solid(self.name .. "Right", control, self.level, { self.r, self.g, self.b, self.a })
        self.right:SetAnchor(TOPLEFT, control, TOPRIGHT, -radius, 0)
        self.right:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 0, -radius)
        self.rightRadius = radius
    elseif self.right then
        self.right:SetHidden(not bottomRight)
        if bottomRight and self.rightRadius ~= radius then
            self.right:ClearAnchors()
            self.right:SetAnchor(TOPLEFT, control, TOPRIGHT, -radius, 0)
            self.right:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 0, -radius)
            self.rightRadius = radius
        end
    end
end

function Bar:SetColor(r, g, b, a)
    a = a or 1
    if self.r == r and self.g == g and self.b == b and self.a == a then return end
    self.r, self.g, self.b, self.a = r, g, b, a
    self.body:SetCenterColor(r, g, b, a)
    self.left:SetCenterColor(r, g, b, a)
    if self.right then self.right:SetCenterColor(r, g, b, a) end
    for _, piece in pairs(self.corners) do piece:SetColor(r, g, b, a) end
end

function Bar:Place(x, y, width, height)
    width = zo_max(width, (self.radius or 0) + 1)
    if self.x ~= x or self.y ~= y then
        self.x, self.y = x, y
        self.control:ClearAnchors()
        self.control:SetAnchor(TOPLEFT, self.control:GetParent(), TOPLEFT, x, y)
    end
    if self.width ~= width or self.height ~= height then
        self.width, self.height = width, height
        self.control:SetDimensions(width, height)
    end
end

function Bar:SetBodyHidden(hidden)
    if self.bodyHidden == hidden then return end
    self.bodyHidden = hidden
    self.body:SetHidden(hidden)
end

function Bar:SetHidden(hidden)
    self.control:SetHidden(hidden)
end

--------------------------------------------------
-- Thin Lines
--------------------------------------------------
local Line = {}
Line.__index = Line

function Shared.ThinLine(name, parent, level, color)
    local line = setmetatable({ parent = parent, color = color }, Line)
    line.body = Shared.Solid(name, parent, level, color)
    line.cap = Shared.Texture(name .. "Cap", parent, level)
    line.cap:SetTexture(CORNER_TEXTURE)
    line.cap:SetColor(color[1], color[2], color[3], color[4])
    return line
end

function Line:Place(y, height, width, radius, cornerTop)
    self.y, self.height, self.width, self.radius = y, height, width, radius
    self.top = 0.75 + (y - cornerTop) / radius * 0.25
    self.bottom = 0.75 + (y + height - cornerTop) / radius * 0.25
    self.cap:ClearAnchors()
    self.cap:SetAnchor(TOPLEFT, self.parent, TOPLEFT, 0, y)
end

function Line:Fill(pct, visible, rounded)
    local width = visible and zo_floor(self.width * zo_clamp(pct, 0, 1)) or 0
    local cap = rounded and zo_min(width, self.radius) or 0
    self.cap:SetHidden(cap <= 0)
    if cap > 0 then
        self.cap:SetDimensions(cap, self.height)
        self.cap:SetTextureCoords(0, cap / self.radius * 0.25, self.top, self.bottom)
    end
    self.body:SetHidden(width <= cap)
    if width > cap then
        self.body:ClearAnchors()
        self.body:SetAnchor(TOPLEFT, self.parent, TOPLEFT, cap, self.y)
        self.body:SetDimensions(width - cap, self.height)
    end
end

--------------------------------------------------
-- Icons
--------------------------------------------------
local MASK_TOP   = "AllinOne/Textures/Group/masktop.dds"
local MASK_RIGHT = "AllinOne/Textures/Group/maskright.dds"

local Icon = {}
Icon.__index = Icon

function Shared.FrameIcon(name, parent)
    return setmetatable({
        base = Shared.Texture(name, parent, 2),
        fill = Shared.Texture(name .. "Fill", parent, 3),
    }, Icon)
end

local function SetMask(piece, file)
    if piece.maskFile == file then return end
    piece.maskFile = file
    if file then
        piece:SetMaskTexture(file)
        piece:SetMaskMode(CONTROL_MASK_MODE_BASIC)
    else
        piece:ClearMask()
    end
end

function Icon:Place(parent, x, size, glyph, radius, last, tall)
    self.parent, self.x, self.size, self.glyph, self.radius = parent, x, size, glyph, radius
    self.last, self.tall = last, tall
    self.shown = nil
end

function Icon:Fit(full)
    if self.shown == full then return end
    self.shown = full
    local size = full and self.size or self.glyph
    local inset = zo_floor((self.size - size) / 2)
    self.base:SetDimensions(size, size)
    self.base:ClearAnchors()
    self.base:SetAnchor(TOPLEFT, self.parent, TOPLEFT, self.x + inset, inset)
    self.fill:ClearAnchors()
    self.fill:SetAnchor(BOTTOMLEFT, self.base, BOTTOMLEFT, 0, 0)
    self.shownSize = size
end

function Icon:Set(texture, r, g, b, a, isUlt, pct)
    local base, fill = self.base, self.fill
    base:SetTexture(texture)
    base:SetHidden(texture == "")
    self:Fit(isUlt)
    local rounded = isUlt and self.last
    SetMask(base, rounded and (self.tall and MASK_TOP or MASK_RIGHT) or nil)
    if not pct or pct >= 1 or texture == "" then
        base:SetColor(r, g, b, a)
        fill:SetHidden(true)
        return
    end
    local dim = Shared.ICON_DIM
    base:SetColor(r * dim, g * dim, b * dim, a)
    local size = self.shownSize
    local height = zo_floor(size * pct + 0.5)
    fill:SetHidden(height <= 0)
    if height <= 0 then return end
    fill:SetTexture(texture)
    fill:SetTextureCoords(0, 1, 1 - height / size, 1)
    fill:SetDimensions(size, height)
    fill:SetColor(r, g, b, a)
    local mask
    if rounded then
        if not self.tall then mask = MASK_RIGHT elseif height > size - self.radius then mask = MASK_TOP end
    end
    SetMask(fill, mask)
end

function Icon:SetColor(r, g, b, a)
    self.base:SetColor(r, g, b, a)
end
