-- LibFury - chart kit (2026.12.21.08, .09: a text with a width stays on one line)
-- One way to draw a chart in every Fury addon: bars, lines, marks and labels on a canvas, in the
-- addon's own theme colors. A canvas keeps the controls it made and uses them again on the next
-- draw, so redrawing costs no new controls. Nothing here runs until an addon makes a canvas.
--
--   local chart = LibFury.Chart.New(name, parent, T)    T = the addon's theme (LibFury:New)
--   chart.control                                        the canvas; anchor and size it yourself
--   chart:Clear()                                        hide everything before a new draw
--   chart:Rect(x, y, w, h, color, alpha, tip)            a filled box; tip = hover text or nil
--   chart:Frame(x, y, w, h, color, alpha, tip)           an empty box (four thin sides)
--   chart:Line(x1, y1, x2, y2, color, thickness, alpha)  a straight line at any angle
--   chart:Text(x, y, text, opts)                         opts = { font, color, align, width, lines, tip }
--                                                        align "left" (default), "center", "right":
--                                                        which part of the text sits on x
--   chart:Mark(shape, x, y, size, color, tip)            centered on x, y. Shapes: "square", "open"
--                                                        (empty square), "up", "down" (triangles),
--                                                        "check"
--   chart:Grid(box, min, max, step, fmt, vertical)       value lines with labels; returns a function
--                                                        value -> pixel (y, or x when vertical)
--   chart:Columns(box, scale, items, opts)               upright bars: items = { { value, tick, label,
--                                                        sub, top, topColor, tip, alpha } }; tick draws a
--                                                        line across the bar at another value
--   chart:Rows(box, scale, items, opts)                  the same lying down, a row per item
--   chart:Path(points, color, thickness, dot, tips)      points = { { x, y }, ... } joined by lines,
--                                                        with a square of `dot` pixels on each
--   LibFury.Chart.Short(n)                               1,234,567 -> "1.23M", 285,004 -> "285k"
--
-- box = { x, y, w, h } inside the canvas. Colors are ZO_ColorDef (T.BLUE, T.GOOD ...).
-- Marks have different shapes on purpose: a chart must read without telling two colors apart.
--
-- Rule for this file: only add. Functions and fields that an addon uses are never changed or removed.

local LF = LibFury
local Chart = {}
LF.Chart = Chart

local TEX_UP = "EsoUI/Art/Miscellaneous/list_sortUp.dds"
local TEX_DOWN = "EsoUI/Art/Miscellaneous/list_sortDown.dds"
local TEX_CHECK = "EsoUI/Art/Cadwell/check.dds"

local Canvas = {}
Canvas.__index = Canvas

function Chart.New(name, parent, T)
    local self = setmetatable({}, Canvas)
    self.name = name
    self.T = T
    self.control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    self.pool = { rect = {}, line = {}, text = {}, tex = {} }
    self.used = { rect = 0, line = 0, text = 0, tex = 0 }
    self.level = 0
    return self
end

function Chart.Short(n)
    n = n or 0
    local a = math.abs(n)
    if a >= 1000000 then
        local s = string.format("%.2f", n / 1000000):gsub("0+$", ""):gsub("%.$", "")
        -- 2026.12.21.24: the decimal mark of the game's language
        return LibFury.Decimal(s) .. "M"
    end
    if a >= 1000 then return tostring(zo_round(n / 1000)) .. "k" end
    return tostring(zo_round(n))
end

function Canvas:Clear()
    for kind, list in pairs(self.pool) do
        for i = 1, self.used[kind] do list[i]:SetHidden(true) end
        self.used[kind] = 0
    end
    self.level = 0
end

-- The next control of a kind: one made before, or a new one.
function Canvas:Take(kind, controlType)
    local n = self.used[kind] + 1
    self.used[kind] = n
    local control = self.pool[kind][n]
    if not control then
        control = WINDOW_MANAGER:CreateControl(self.name .. kind .. n, self.control, controlType)
        self.pool[kind][n] = control
    end
    self.level = self.level + 1
    control:SetDrawLayer(DL_CONTROLS)
    control:SetDrawLevel(self.level)
    control:ClearAnchors()
    control:SetHidden(false)
    return control
end

function Canvas:SetTip(control, tip)
    if tip then
        control:SetMouseEnabled(true)
        self.T.Tip(control, tip)
    else
        control.libFuryTip = nil
        control:SetMouseEnabled(false)
    end
end

function Canvas:Rect(x, y, w, h, color, alpha, tip)
    local t = self:Take("rect", CT_TEXTURE)
    t:SetColor(color:UnpackRGB())
    t:SetAlpha(alpha or 1)
    t:SetAnchor(TOPLEFT, self.control, TOPLEFT, x, y)
    t:SetDimensions(zo_max(w, 1), zo_max(h, 1))
    self:SetTip(t, tip)
    return t
end

function Canvas:Frame(x, y, w, h, color, alpha, tip)
    self:Rect(x, y, w, 2, color, alpha)
    self:Rect(x, y + h - 2, w, 2, color, alpha)
    self:Rect(x, y, 2, h, color, alpha)
    self:Rect(x + w - 2, y, 2, h, color, alpha)
    if tip then self:Rect(x, y, w, h, color, 0, tip) end
end

function Canvas:Line(x1, y1, x2, y2, color, thickness, alpha)
    -- Level and upright lines as boxes: sharper than a drawn line.
    if y1 == y2 then return self:Rect(zo_min(x1, x2), y1 - (thickness or 2) / 2, math.abs(x2 - x1), thickness or 2, color, alpha) end
    if x1 == x2 then return self:Rect(x1 - (thickness or 2) / 2, zo_min(y1, y2), thickness or 2, math.abs(y2 - y1), color, alpha) end
    local line = self:Take("line", CT_LINE)
    line:SetThickness(thickness or 2)
    line:SetColor(color:UnpackRGB())
    line:SetAlpha(alpha or 1)
    line:SetAnchor(TOPLEFT, self.control, TOPLEFT, x1, y1)
    line:SetAnchor(BOTTOMRIGHT, self.control, TOPLEFT, x2, y2)
    return line
end

function Canvas:Text(x, y, text, opts)
    opts = opts or {}
    local T = self.T
    local label = self:Take("text", CT_LABEL)
    label:SetFont(T.Font(opts.font or LF.FONT_15))
    label:SetColor((opts.color or T.TEXT):UnpackRGB())
    label:SetAlpha(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDimensionConstraints(0, 0, opts.width or 0, 0)
    label:SetMaxLineCount(opts.width and (opts.lines or 1) or 0)   -- a width cuts the text with ... instead of wrapping
    label:SetText(text)
    local align = opts.align
    if align == "center" then
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetAnchor(TOP, self.control, TOPLEFT, x, y)
    elseif align == "right" then
        label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        label:SetAnchor(TOPRIGHT, self.control, TOPLEFT, x, y)
    else
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetAnchor(TOPLEFT, self.control, TOPLEFT, x, y)
    end
    self:SetTip(label, opts.tip)
    return label
end

function Canvas:Mark(shape, x, y, size, color, tip)
    size = size or 12
    if shape == "open" then
        local half = size / 2
        self:Frame(x - half, y - half, size, size, color, 1, tip)
        return
    end
    if shape == "square" then
        return self:Rect(x - size / 2, y - size / 2, size, size, color, 1, tip)
    end
    local t = self:Take("tex", CT_TEXTURE)
    t:SetTexture(shape == "check" and TEX_CHECK or (shape == "down" and TEX_DOWN or TEX_UP))
    t:SetColor(color:UnpackRGB())
    t:SetAlpha(1)
    t:SetDimensions(size, size)
    t:SetAnchor(CENTER, self.control, TOPLEFT, x, y)
    self:SetTip(t, tip)
    return t
end

-- Value lines across a box, with their numbers. Upright charts: lines run left to right and the
-- numbers sit left of the box. vertical = true: lines run top to bottom, numbers under the box.
function Canvas:Grid(box, min, max, step, fmt, vertical)
    local T = self.T
    fmt = fmt or Chart.Short
    local span = max - min
    -- 2026.12.21.23: an empty range or a step of 0 can never divide by zero or loop without end
    if span <= 0 then span = 1 end
    if not step or step <= 0 then step = span end
    local function Scale(value)
        if vertical then return box.x + (value - min) / span * box.w end
        return box.y + box.h - (value - min) / span * box.h
    end
    local value = min
    while value <= max + step / 1000 do
        local at = zo_round(Scale(value))
        if vertical then
            self:Rect(at, box.y, 1, box.h, T.EDGE, 0.5)
            self:Text(at, box.y + box.h + 4, fmt(value), { color = T.MUTED, align = "center" })
        else
            self:Rect(box.x, at, box.w, 1, T.EDGE, 0.5)
            self:Text(box.x - 8, at - 9, fmt(value), { color = T.MUTED, align = "right" })
        end
        value = value + step
    end
    return Scale
end

-- Upright bars. opts = { barWidth = 46, color = T.BLUE, tickColor = T.WARN, alpha = 0.85 }
function Canvas:Columns(box, scale, items, opts)
    local T = self.T
    opts = opts or {}
    local count = zo_max(#items, 1)
    local slot = box.w / count
    local barWidth = zo_min(opts.barWidth or 46, slot - 24)
    local base = box.y + box.h
    for i, item in ipairs(items) do
        local cx = zo_round(box.x + (i - 0.5) * slot)
        local top = base
        if item.value then
            top = zo_round(scale(item.value))
            self:Rect(cx - barWidth / 2, top, barWidth, base - top, item.color or opts.color or T.BLUE, item.alpha or opts.alpha or 0.85, item.tip)
        end
        if item.tick then
            local at = zo_round(scale(item.tick))
            self:Rect(cx - barWidth / 2 - 9, at - 1, barWidth + 18, 3, opts.tickColor or T.WARN, 1)
            top = zo_min(top, at)
        end
        if item.top then self:Text(cx, top - 22, item.top, { color = item.topColor, align = "center", font = LF.FONT_16 }) end
        if item.label then self:Text(cx, base + 6, item.label, { align = "center", font = LF.FONT_16, width = slot }) end
        if item.sub then self:Text(cx, base + 26, item.sub, { color = T.BLUE, align = "center", font = LF.FONT_14, width = slot }) end
    end
end

-- Lying bars, a row per item. opts = { rowHeight = 46, barHeight = 22, labelWidth = 200 }
-- The scale is one made by Grid(..., true). item.label and item.sub sit left of the bar,
-- item.top (a note such as "+42,706 a week") right of it.
function Canvas:Rows(box, scale, items, opts)
    local T = self.T
    opts = opts or {}
    local rowHeight, barHeight = opts.rowHeight or 46, opts.barHeight or 22
    local left = zo_round(scale(0))
    for i, item in ipairs(items) do
        local y = box.y + (i - 1) * rowHeight + 8
        local right = left
        if item.value then
            right = zo_round(scale(item.value))
            self:Rect(left, y, right - left, barHeight, item.color or opts.color or T.BLUE, item.alpha or opts.alpha or 0.85, item.tip)
        end
        if item.tick then
            local at = zo_round(scale(item.tick))
            self:Rect(at - 1, y - 7, 3, barHeight + 14, opts.tickColor or T.WARN, 1)
            right = zo_max(right, at)
        end
        if item.label then self:Text(left - 12, y - 4, item.label, { color = T.TEXT, align = "right", font = LF.FONT_17, width = opts.labelWidth or 200 }) end
        if item.sub then self:Text(left - 12, y + 16, item.sub, { color = T.MUTED, align = "right", font = LF.FONT_13, width = opts.labelWidth or 200 }) end
        if item.top then self:Text(right + 14, y, item.top, { color = item.topColor, font = LF.FONT_17 }) end
    end
end

function Canvas:Path(points, color, thickness, dot, tips)
    for i = 2, #points do
        self:Line(points[i - 1][1], points[i - 1][2], points[i][1], points[i][2], color, thickness or 2)
    end
    if dot then
        for i, p in ipairs(points) do self:Mark("square", p[1], p[2], dot, color, tips and tips[i]) end
    end
end
